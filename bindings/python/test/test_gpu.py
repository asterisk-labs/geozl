"""GpuDecoder against geozl.decompress, on whatever GPU the build reaches.

GEOZL_TEST_GPU=vulkan, cuda, hip or metal picks the backend and fails when it is
missing. Without it the test uses the first backend that opens and skips when
none does.
"""
import copy
import hashlib
import json
import os
import pickle
import warnings
from pathlib import Path

import numpy as np
import pytest

geozl = pytest.importorskip("geozl")

from geozl import (  # noqa: E402  after importorskip, on purpose
    EcL1C,
    EcL2A,
    EcLandsatL1,
    EcLandsatL2,
    Lanes,
    Pfor,
    Planar,
    _ffi,
)
from geozl.openzl import Zigzag, Zstd  # noqa: E402  after importorskip, on purpose

try:
    _ffi._load_lib_full()
except OSError:  # pragma: no cover - depends on how the build was configured
    pytest.skip("libgeozl not built, rebuild with FULL=ON",
                allow_module_level=True)

_WANTED = os.environ.get("GEOZL_TEST_GPU")
GOLDEN = Path(__file__).resolve().parent / "golden"

CHAIN = Planar(), Zigzag(), Pfor()


def _open(device):
    try:
        return geozl.GpuDecoder(device)
    except geozl.GeoZLError:
        return None


@pytest.fixture(scope="module")
def decoder():
    if _WANTED:
        gpu = geozl.GpuDecoder(_WANTED)
    else:
        gpu = next(filter(None, map(_open, ("metal", "cuda", "hip", "vulkan"))), None)
        if gpu is None:
            pytest.skip("no GPU backend opens in this build")
    yield gpu
    gpu.close()


def _frame(raster, *codecs):
    return geozl.compress(raster, geozl.chain(*codecs))


def _raster(dtype, shape=(3, 40, 72), seed=0):
    rng = np.random.default_rng(seed)
    info = np.iinfo(dtype) if np.dtype(dtype).kind in "iu" else None
    if info is None:
        return rng.normal(size=shape).astype(dtype)
    walk = np.cumsum(rng.integers(-3, 4, size=shape), axis=-1)
    return np.clip(walk + (info.min + info.max) // 2, info.min, info.max).astype(dtype)


# Frames that open on the GPU, then two that decode on the host before the copy.
CASES = [
    ((Pfor(),), "uint8"), ((Pfor(),), "uint16"),
    (CHAIN, "uint16"), (CHAIN, "int16"),
    ((Lanes(),), "uint32"), ((Planar(), Zigzag(), Lanes()), "float32"),
    ((Planar(), Zigzag(), Lanes()), "int32"), ((Planar(), Zigzag(), Zstd()), "uint16"),
    ((Planar(), Zigzag(), Lanes()), "float64"),
]


@pytest.mark.parametrize("codecs,dtype", CASES, ids=str)
def test_matches_the_cpu_decoder(decoder, codecs, dtype):
    rasters = [_raster(dtype, seed=s) for s in range(3)]
    frames = [_frame(r, *codecs) for r in rasters]
    got = decoder.decompress(frames, dtype)
    assert len(got) == len(frames)
    for frame, raster, out in zip(frames, rasters, got, strict=True):
        assert out.dtype == np.dtype(dtype)
        np.testing.assert_array_equal(out, geozl.decompress(frame).view(dtype))
        np.testing.assert_array_equal(out.reshape(raster.shape), raster)


def _scene(bands, shape=(150, 200)):
    y, x = np.mgrid[:shape[0], :shape[1]]
    noise = np.random.default_rng(bands).normal(0, 25, (bands, *shape))
    hill = 1500 + 900 * np.sin(x / 17) * np.cos(y / 23)
    scene = hill * np.linspace(0.6, 1.4, bands)[:, None, None] + noise
    scene[:, 120:, :40] = 0  # no data
    return np.clip(scene, 0, 65535).astype(np.uint16)


def test_satellite_codecs_match_the_cpu_decoder(decoder):
    frames = [_frame(_raster(np.uint16), *CHAIN)]
    for codec, bands in ((EcL1C, 13), (EcL2A, 12), (EcLandsatL1, 11), (EcLandsatL2, 8)):
        frames.append(_frame(_scene(bands), codec(rmse=20)))
    got = decoder.decompress(frames, np.uint16)
    for frame, out in zip(frames, got, strict=True):
        np.testing.assert_array_equal(out, geozl.decompress(frame).view(np.uint16))


def test_reads_the_golden_frames(decoder):
    """The wavelet ones have displaced clouds, classes, filters of their own and
    holes of a single band, which no other frame of these tests has."""
    entries = json.loads((GOLDEN / "manifest.json").read_text())["frames"]
    for dtype in sorted({entry["dtype"] for entry in entries}):
        same = [entry for entry in entries if entry["dtype"] == dtype]
        with warnings.catch_warnings(record=True) as shown:
            warnings.simplefilter("always")
            got = decoder.decompress([(GOLDEN / "frames" / entry["file"]).read_bytes()
                                      for entry in same], dtype)
        assert len(shown) == any(entry.get("legacy") for entry in same)
        for entry, out in zip(same, got, strict=True):
            digest = hashlib.sha256(out.tobytes()).hexdigest()
            assert digest == entry["sha256_decoded"], entry["name"]


def test_a_helper_thread_hands_its_notice_over(decoder):
    old = (GOLDEN / "frames" / "planar-zigzag-uint16.zl").read_bytes()
    new = _frame(_raster(np.uint16), Planar(), Zigzag(), Zstd())
    with geozl.GpuDecoder(decoder.device, threads=4) as gpu:
        for place in range(16):
            batch = [new] * 16
            batch[place] = old
            with pytest.warns(FutureWarning) as shown:
                gpu.decompress(batch, np.uint16)
            assert len(shown) == 1
            with warnings.catch_warnings():
                warnings.simplefilter("error")
                gpu.decompress([new] * 16, np.uint16)


def test_a_failed_batch_leaves_no_notice(decoder):
    old = (GOLDEN / "frames" / "planar-zigzag-uint16.zl").read_bytes()
    new = _frame(_raster(np.uint16), *CHAIN)
    bad = bytearray(new)
    bad[len(bad) // 2] ^= 0x5A
    with warnings.catch_warnings():
        warnings.simplefilter("error")
        with pytest.raises(geozl.GeoZLError):
            decoder.decompress([old, bytes(bad)], np.uint16)
        decoder.decompress([new], np.uint16)


def test_splits_requests_above_the_batch_limit():
    if _WANTED is None and not any(map(geozl._ffi._load_lib_full().geozl_gpu_available,
                                       (2, 7, 8, 10))):
        pytest.skip("no GPU backend in this build")
    device = _WANTED or next((d for d in ("metal", "cuda", "hip", "vulkan")
                              if _open(d)), None)
    if device is None:
        pytest.skip("no GPU backend opens in this build")
    rasters = [_raster(np.uint16, seed=s) for s in range(5)]
    frames = [_frame(r, *CHAIN) for r in rasters]
    with geozl.GpuDecoder(device, max_batch_bytes=2 * rasters[0].nbytes) as gpu:
        got = gpu.decompress(frames, np.uint16)
        with pytest.raises(ValueError, match="max_batch_bytes"):
            gpu.decompress([_frame(_raster(np.uint16, (8, 40, 72)), *CHAIN)],
                           np.uint16)
    for raster, out in zip(rasters, got, strict=True):
        np.testing.assert_array_equal(out.reshape(raster.shape), raster)


def test_empty_requests(decoder):
    assert decoder.decompress([], np.uint16) == []
    empty = _frame(np.zeros((1, 0), np.uint16), Pfor())
    (out,) = decoder.decompress([empty], np.uint16)
    assert out.size == 0 and out.dtype == np.uint16
    raster = _raster(np.uint16)
    frame = _frame(raster, *CHAIN)
    first, middle, last = decoder.decompress([empty, frame, empty], np.uint16)
    assert first.size == last.size == 0
    np.testing.assert_array_equal(middle.reshape(raster.shape), raster)


def test_checks_empty_frames(decoder):
    empty = bytearray(_frame(np.zeros((1, 0), np.uint16), Pfor()))
    empty[-1] ^= 0x5A
    with pytest.raises(geozl.GeoZLError):
        decoder.decompress([bytes(empty)], np.uint16)


def test_refuses_a_frame_past_the_sample_limit(decoder, monkeypatch):
    monkeypatch.setattr(geozl._gpu, "_SAMPLES", 100)
    frame = _frame(_raster(np.uint16), *CHAIN)
    with pytest.raises(ValueError, match="samples"):
        decoder.decompress([frame], np.uint16)


def test_refuses_bad_requests(decoder):
    frame = _frame(_raster(np.uint16), *CHAIN)
    with pytest.raises(ValueError, match="bytes per sample"):
        decoder.decompress([frame], np.dtype("V3"))
    with pytest.raises(ValueError, match="whole number"):
        decoder.decompress([_frame(_raster(np.uint8, (1, 1, 3)), Pfor())],
                           np.uint16)
    with pytest.raises(ValueError, match="native"):
        decoder.decompress([frame], np.dtype(np.uint16).newbyteorder())
    with pytest.raises(TypeError, match="sequence"):
        decoder.decompress(frame, np.uint16)
    with pytest.raises(geozl.GeoZLError, match="unreadable"):
        decoder.decompress([b"not a frame"], np.uint16)
    bad = bytearray(frame)
    bad[len(bad) // 2] ^= 0x5A
    with pytest.raises(geozl.GeoZLError):
        decoder.decompress([bytes(bad)], np.uint16)
    # The decoder still works after a refused call.
    (out,) = decoder.decompress([frame], np.uint16)
    np.testing.assert_array_equal(out, geozl.decompress(frame).view(np.uint16))


def test_refuses_bad_arguments():
    with pytest.raises(ValueError, match="device"):
        geozl.GpuDecoder("opencl")
    with pytest.raises(TypeError, match="index"):
        geozl.GpuDecoder("vulkan", 1.5)
    with pytest.raises(ValueError, match="threads"):
        geozl.GpuDecoder("vulkan", threads=0)
    with pytest.raises(TypeError, match="verify"):
        geozl.GpuDecoder("vulkan", verify=1)


def test_refuses_to_be_copied(decoder):
    for duplicate in (copy.copy, copy.deepcopy, pickle.dumps):
        with pytest.raises(TypeError, match="cannot be copied or pickled"):
            duplicate(decoder)


def test_close_is_final():
    device = _WANTED or next((d for d in ("metal", "cuda", "hip", "vulkan") if _open(d)),
                             None)
    if device is None:
        pytest.skip("no GPU backend opens in this build")
    gpu = geozl.GpuDecoder(device)
    gpu.close()
    gpu.close()
    assert "closed" in repr(gpu)
    with pytest.raises(ValueError, match="closed"):
        gpu.decompress([], np.uint16)
