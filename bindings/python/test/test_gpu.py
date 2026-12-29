"""GpuDecoder against geozl.decompress, on whatever GPU the build reaches.

GEOZL_TEST_GPU=vulkan, cuda, hip or metal picks the backend and fails when it is
missing. Without it the test uses the first backend that opens and skips when
none does.
"""
import contextlib
import copy
import ctypes
import functools
import gc
import hashlib
import json
import os
import pickle
import subprocess
import sys
import threading
import types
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
    Group,
    Lanes,
    Nodata,
    Pfor,
    Planar,
    Wavelet,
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


@pytest.fixture(params=["card", "host"])
def placed(request, decoder, monkeypatch):
    """The decoder, then the same one with its pixels in host memory as on Vulkan."""
    if request.param == "host":
        monkeypatch.setattr(geozl._gpu, "_ON_CARD", frozenset())
    return decoder


class _SyclLibrary:
    """libgeozl with the card of the tests where a SYCL queue has its Intel GPU."""

    def __init__(self, decoder):
        self._lib = decoder._lib
        self._card = geozl._gpu._DEVICES[decoder.device]
        self.queues = []
        self.refusal = b""

    def __getattr__(self, name):
        return getattr(self._lib, name)

    def geozl_gpu_available(self, device):
        return 1

    def geozl_gpu_create(self, device, *rest):
        return self._lib.geozl_gpu_create(self._card, *rest)

    def geozl_gpu_sycl_device(self, queue, err, capacity):
        self.queues.append(int(_ffi.ffi.cast("uintptr_t", queue)))
        _ffi.ffi.memmove(err, self.refusal + b"\0", len(self.refusal) + 1)
        return -1 if self.refusal else 0

    def geozl_gpu_alloc_sycl(self, gpu, size, queue, pointer, err, capacity):
        self.queues.append(int(_ffi.ffi.cast("uintptr_t", queue)))
        return self._lib.geozl_gpu_alloc(gpu, size, err, capacity)


@pytest.fixture
def sycl(decoder, monkeypatch):
    lib = _SyclLibrary(decoder)
    monkeypatch.setattr(geozl._gpu, "_load_lib_full", lambda: lib)
    return lib


class _Card:
    """libgeozl with a card that only counts its memory, for what needs no GPU."""

    def __init__(self):
        self.capacity = 1 << 40
        self.blocks = {}  # The bytes of each allocation, by its number.
        self.taken = 0
        self.tensors = {}  # The number of the allocation that each one reads.
        self.waits = 0
        self.refusal = b""
        self._deleter = _ffi.ffi.callback("void(DLManagedTensor*)", self._delete)

    def __getattr__(self, name):
        return getattr(_ffi._load_lib_full(), name)

    def _delete(self, tensor):
        self.waits += self.tensors.pop(tensor) not in self.tensors.values()

    def geozl_gpu_available(self, device):
        return 1

    def geozl_gpu_create(self, *args):
        return _ffi.ffi.cast("GeozlGpu*", 1)

    def geozl_gpu_destroy(self, gpu):
        pass

    def geozl_gpu_alloc(self, gpu, size, err, capacity):
        if sum(self.blocks.values()) + size > self.capacity:
            return _ffi.ffi.NULL
        self.taken += 1
        self.blocks[self.taken] = size
        return _ffi.ffi.cast("GeozlGpuMemory*", self.taken)

    def geozl_gpu_free(self, memory):
        if memory != _ffi.ffi.NULL:
            del self.blocks[int(_ffi.ffi.cast("uintptr_t", memory))]

    def geozl_gpu_download(self, *args):
        return 0

    def geozl_gpu_pointer(self, memory):
        return _ffi.ffi.cast("void*", memory)

    def geozl_gpu_dlpack(self, memory, *args):
        tensor = _ffi.ffi.new("DLManagedTensor*", {"deleter": self._deleter})
        self.tensors[tensor] = int(_ffi.ffi.cast("uintptr_t", memory))
        return tensor

    def geozl_gpu_idle(self, memory):
        return int(_ffi.ffi.cast("uintptr_t", memory)) not in self.tensors.values()

    def geozl_gpu_decode(self, *args):
        _ffi.ffi.memmove(args[-2], self.refusal + b"\0", len(self.refusal) + 1)
        return bool(self.refusal)

    def geozl_gpu_synchronize(self, gpu, err, capacity):
        return 0


@pytest.fixture
def card(monkeypatch):
    if not hasattr(_ffi._load_lib_full(), "geozl_gpu_capsule_destructor"):
        pytest.skip("no GPU backend in this build")
    card = _Card()
    geozl._gpu_array._capsule()  # This one stays for the other tests.
    for module in (geozl._gpu, geozl._gpu_array):
        monkeypatch.setattr(module, "_load_lib_full", lambda: card)
    return card


@pytest.fixture(scope="module")
def torch(decoder):
    torch = pytest.importorskip("torch", minversion="2.10")
    ready = {"metal": torch.backends.mps.is_available, "vulkan": lambda: True}
    if not ready.get(decoder.device, torch.cuda.is_available)():
        pytest.skip("this PyTorch does not reach the card")
    return torch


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
        want = geozl.decompress(frame).view(dtype)
        np.testing.assert_array_equal(out.numpy(), want)
        np.testing.assert_array_equal(out.numpy().reshape(raster.shape), raster)
        for name in ("dtype", "shape", "size", "nbytes"):
            assert getattr(out, name) == getattr(want, name)


def _scene(bands, shape=(150, 200)):
    y, x = np.mgrid[:shape[0], :shape[1]]
    noise = np.random.default_rng(bands).normal(0, 25, (bands, *shape))
    hill = 1500 + 900 * np.sin(x / 17) * np.cos(y / 23)
    scene = hill * np.linspace(0.6, 1.4, bands)[:, None, None] + noise
    scene[:, 120:, :40] = 0  # no data
    return np.clip(scene, 0, 65535).astype(np.uint16)


@functools.cache
def _satellite_frames():
    """One frame of each satellite and one of three pixel sizes, 4 times as large
    and 5. Several tests read them, and they take seconds to write."""
    frames = [_frame(_scene(bands), codec(rmse=20)) for codec, bands in (
        (EcL1C, 13), (EcL2A, 12), (EcLandsatL1, 11), (EcLandsatL2, 8))]
    scene = _scene(6)
    for bands, times in (slice(2, 4), 4), (slice(4, 6), 5):
        few = scene[bands, ::times, ::times]
        scene[bands] = few.repeat(times, 1).repeat(times, 2)[:, :150, :200]
    fine = Group([0, 1], rmse=20)
    groups = [fine, Group([2, 3], rmse=20, predicted_by=[fine]),
              Group([4, 5], rmse=20, predicted_by=[fine])]
    return [*frames, _frame(scene, Wavelet(groups))]


def test_satellite_codecs_match_the_cpu_decoder(decoder):
    frames = [_frame(_raster(np.uint16), *CHAIN), *_satellite_frames()]
    got = decoder.decompress(frames, np.uint16)
    for frame, out in zip(frames, got, strict=True):
        np.testing.assert_array_equal(out.numpy(),
                                      geozl.decompress(frame).view(np.uint16))


def test_int16_of_a_satellite_goes_to_the_cpu(decoder):
    scene = _scene(6)
    signed = np.where(scene == 0, -28672, scene - 1000.0).astype(np.int16)
    fine = Group([0, 1], rmse=20)
    codecs = Nodata(-28672), Wavelet([fine, Group([2, 3, 4, 5], rmse=20, predicted_by=[fine])])
    frames = [_frame(signed, *codecs), _frame(_raster(np.int16), *CHAIN)]
    for frame, out in zip(frames, decoder.decompress(frames, np.int16), strict=True):
        np.testing.assert_array_equal(out.numpy(), geozl.decompress(frame).view(np.int16))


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
            digest = hashlib.sha256(out.numpy()).hexdigest()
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
            assert [warning.filename for warning in shown] == [__file__]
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
    # The padding between the frames does not count, so two fit in each batch.
    assert rasters[0].nbytes % 256 != 0
    assert len({id(out._pixels) for out in got}) == 3
    for raster, out in zip(rasters, got, strict=True):
        np.testing.assert_array_equal(out.numpy().reshape(raster.shape), raster)


def test_empty_requests(placed):
    assert placed.decompress([], np.uint16) == []
    empty = _frame(np.zeros((1, 0), np.uint16), Pfor())
    raster = _raster(np.uint16)
    alone = placed.decompress([empty], np.uint16)
    first, middle, last = placed.decompress([empty, _frame(raster, *CHAIN), empty],
                                            np.uint16)
    np.testing.assert_array_equal(middle.numpy().reshape(raster.shape), raster)
    for out in (*alone, first, last):
        assert out.shape == out.numpy().shape == (0,)
        assert out.dtype == out.numpy().dtype == np.uint16
        out.__dlpack__(max_version=(1, 0))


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
    np.testing.assert_array_equal(out.numpy(), geozl.decompress(frame).view(np.uint16))


def test_an_error_gives_the_number_of_the_frame_in_the_request(decoder):
    raster = _raster(np.uint16)
    good, empty = _frame(raster, *CHAIN), _frame(np.zeros((1, 0), np.uint16), Pfor())
    bad = bytearray(good)
    bad[len(bad) // 2] ^= 0x5A
    for limit in (raster.nbytes, 4 * raster.nbytes):
        with geozl.GpuDecoder(decoder.device, max_batch_bytes=limit) as gpu:
            with pytest.raises(geozl.GeoZLError, match=r"\bframe 4\b"):
                gpu.decompress([good, empty, good, empty, bytes(bad), good], np.uint16)


@pytest.mark.parametrize("text, want", [
    (b"frame 1: invalid payload", "frame 6: invalid payload"),
    (b"malformed block in block 1 of frame 0", "malformed block in block 1 of frame 4"),
    (b"cuLaunchKernel: launch failed", "cuLaunchKernel: launch failed"),
])
def test_every_error_of_c_gives_that_number(card, text, want):
    raster = _raster(np.uint16)
    good, empty = _frame(raster, *CHAIN), _frame(np.zeros((1, 0), np.uint16), Pfor())
    with geozl.GpuDecoder("cuda", max_batch_bytes=2 * raster.nbytes) as gpu:
        decode = card.geozl_gpu_decode

        def second(*args):
            card.refusal = text if card.taken == 2 else b""
            return decode(*args)

        card.geozl_gpu_decode = second
        with pytest.raises(geozl.GeoZLError) as raised:
            gpu.decompress([good, empty, good, empty, good, empty, good], np.uint16)
    assert str(raised.value).endswith(f". {want}")


@pytest.mark.parametrize("system, want", [
    ("darwin", "metal"), ("linux", "vulkan"), ("win32", "vulkan")])
def test_the_default_device_is_one_that_the_system_has(card, monkeypatch, system, want):
    monkeypatch.setattr(geozl._gpu, "sys", types.SimpleNamespace(platform=system))
    with geozl.GpuDecoder() as gpu:
        assert gpu.device == want


def test_refuses_bad_arguments():
    with pytest.raises(ValueError, match="device"):
        geozl.GpuDecoder("opencl")
    with pytest.raises(TypeError, match="index"):
        geozl.GpuDecoder("vulkan", 1.5)
    with pytest.raises(ValueError, match="threads"):
        geozl.GpuDecoder("vulkan", threads=0)
    for name in ("index", "threads", "max_batch_bytes", "sycl_queue"):
        with pytest.raises(ValueError, match=name):
            geozl.GpuDecoder("vulkan", **{name: 2**70})
    with pytest.raises(TypeError, match="verify"):
        geozl.GpuDecoder("vulkan", verify=1)
    for bad in ({"device": "metal"}, {"index": 1}):
        with pytest.raises(ValueError, match="sycl_queue"):
            geozl.GpuDecoder(**bad, sycl_queue=4096)
    with pytest.raises(ValueError, match="sycl_queue"):
        geozl.GpuDecoder(sycl_queue=0)
    with pytest.raises(TypeError, match="sycl_queue"):
        geozl.GpuDecoder(sycl_queue="queue")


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


# DLPack's type of the devices whose memory a framework reads.
CARDS = {"cuda": 2, "metal": 8, "hip": 10}
NEW_NUMPY = np.lib.NumpyVersion(np.__version__) >= "2.1.0"


class _Managed(ctypes.Structure):
    """The start of DLManagedTensorVersioned."""

    _fields_ = [("version", ctypes.c_uint32 * 2), ("context", ctypes.c_void_p),
                ("deleter", ctypes.c_void_p), ("flags", ctypes.c_uint64)]


_DELETER = ctypes.CFUNCTYPE(None, ctypes.c_void_p)


_pointer = ctypes.PYFUNCTYPE(ctypes.c_void_p, ctypes.py_object, ctypes.c_char_p)(
    ("PyCapsule_GetPointer", ctypes.pythonapi))


def _managed(capsule):
    return _Managed.from_address(_pointer(capsule, b"dltensor_versioned"))


def _address(capsule):
    return _ffi.ffi.cast("DLManagedTensor*", _pointer(capsule, b"dltensor")).dl_tensor.data


def _watch(capsule):
    """Return a list that grows each time that somebody deletes the tensor."""
    managed, calls = _managed(capsule), []
    deleter = _DELETER(managed.deleter)

    @_DELETER
    def watch(tensor):
        calls.append(tensor)
        deleter(tensor)

    managed.deleter = ctypes.cast(watch, ctypes.c_void_p).value
    _watch.alive.append(watch)
    return calls


_watch.alive = []


class _Producer:
    """An array as NumPy and others saw it before DLPack 1.0."""

    def __init__(self, array):
        self.array = array

    def __dlpack_device__(self):
        return self.array.__dlpack_device__()

    def __dlpack__(self, stream=None):
        return self.array.__dlpack__(stream=stream)


def _arrays(gpu, count=3):
    """Arrays whose sizes are not a multiple of what DLPack aligns to."""
    rasters = [_raster(np.uint16, (1, 41, 73 + k), seed=k) for k in range(count)]
    got = gpu.decompress([_frame(r, *CHAIN) for r in rasters], np.uint16)
    return got, [r.ravel() for r in rasters]


def test_an_array_says_where_it_is(placed, request):
    (x, *_), _ = _arrays(placed)
    on_card = "host" not in request.node.name and placed.device in CARDS
    where = f"{placed.device}:0" if on_card else "cpu"
    assert x.device == where
    assert x.__dlpack_device__() == ((CARDS[placed.device], 0) if on_card else (1, 0))
    assert repr(x) == f"<geozl.GpuArray uint16 (2993,) on {where}>"


def test_a_later_batch_leaves_the_first_alone(placed):
    first, want = _arrays(placed)
    placed.decompress([_frame(np.zeros((1, 90, 90), np.uint16), *CHAIN)] * 3, np.uint16)
    for x, raster in zip(first, want, strict=True):
        np.testing.assert_array_equal(x.numpy(), raster)
    copied = first[0].numpy()
    copied[:] = 0
    np.testing.assert_array_equal(first[0].numpy(), want[0])


def test_a_batch_takes_the_memory_that_nobody_reads(decoder):
    if decoder.device not in ("cuda", "hip"):
        pytest.skip("GeoZL cannot know when this device has finished")
    rasters = [_raster(np.uint16, seed=s) for s in range(9)]
    frames = [_frame(r, *CHAIN) for r in rasters]
    with geozl.GpuDecoder(decoder.device) as gpu:
        places = []
        for frame in frames[:6]:
            x, = gpu.decompress([frame], np.uint16)
            capsule = x.__dlpack__()
            places.append(_address(capsule))
        assert places == places[:2] * 3  # The last batch is still there in each turn.
        del x
        got = [gpu.decompress([frame], np.uint16)[0] for frame in frames]
        held = [x.__dlpack__() for x in got]
        assert len({_address(tensor) for tensor in (capsule, *held)}) == 10
    for x, raster in zip(got, rasters, strict=True):
        np.testing.assert_array_equal(x.numpy(), raster.ravel())


def test_arrays_outlive_the_decoder(placed):
    with geozl.GpuDecoder(placed.device) as gpu:
        got, want = _arrays(gpu)
    capsule = got[0].__dlpack__(max_version=(1, 0))
    for x, raster in zip(got, want, strict=True):
        np.testing.assert_array_equal(x.numpy(), raster)
    del got, x, capsule


def test_a_capsule_deletes_only_what_nobody_took(placed):
    (x, *_), _ = _arrays(placed)
    for version, name in ((None, "dltensor"), ((0, 8), "dltensor"),
                          ((1, 0), "dltensor_versioned"), ((2, 1), "dltensor_versioned")):
        if NEW_NUMPY or x.device != "cpu":
            assert f'"{name}"' in repr(x.__dlpack__(max_version=version))
    if not NEW_NUMPY and x.device == "cpu":
        return
    capsule = x.__dlpack__(max_version=(1, 0))
    calls = _watch(capsule)
    del capsule
    assert len(calls) == 1
    capsule = x.__dlpack__(max_version=(1, 0))
    calls, deleter = _watch(capsule), _DELETER(_managed(capsule).deleter)
    tensor = ctypes.addressof(_managed(capsule))
    rename = ctypes.PYFUNCTYPE(ctypes.c_int, ctypes.py_object, ctypes.c_char_p)(
        ("PyCapsule_SetName", ctypes.pythonapi))
    rename(capsule, b"used_dltensor_versioned")
    del capsule
    assert not calls
    deleter(tensor)
    assert len(calls) == 1


def test_numpy_shares_host_pixels(placed):
    got, want = _arrays(placed)
    if got[0].device != "cpu":
        # Its own error has to get through, so the capsule may not touch it.
        with pytest.raises((RuntimeError, BufferError), match="device"):
            np.from_dlpack(got[0])
        return
    for x, raster in zip(got, want, strict=True):
        shared = np.from_dlpack(x)
        np.testing.assert_array_equal(shared, raster)
        np.testing.assert_array_equal(np.from_dlpack(_Producer(x)), raster)
        assert np.shares_memory(shared, np.from_dlpack(x))
        assert not np.shares_memory(shared, x.numpy())
        assert shared.ctypes.data % 256 == 0


def test_the_cpu_gets_a_copy(placed):
    got, want = _arrays(placed)
    for x, raster in zip(got, want, strict=True):
        for version in (None, (1, 0)):
            capsule = x.__dlpack__(max_version=version, dl_device=(1, 0), copy=True)
            if NEW_NUMPY and version:
                assert _managed(capsule).flags == 2  # DLPACK_FLAG_BITMASK_IS_COPIED
        if NEW_NUMPY:
            copied = np.from_dlpack(x, device="cpu", copy=True)
            copied[:] = 0
            np.testing.assert_array_equal(np.from_dlpack(x, device="cpu"), raster)


def test_refuses_what_it_cannot_export(placed):
    (x, *_), _ = _arrays(placed)
    with pytest.raises(BufferError, match="only be copied to the CPU"):
        x.__dlpack__(max_version=(1, 0), dl_device=(2, 3))
    if x.device == "cpu":
        x.__dlpack__(dl_device=(1, 0), copy=False)
        return
    with pytest.raises(BufferError, match="only be copied to the CPU"):
        x.__dlpack__(max_version=(1, 0), copy=True)
    with pytest.raises(BufferError, match="needs a copy"):
        x.__dlpack__(max_version=(1, 0), dl_device=(1, 0), copy=False)


def test_a_sycl_queue_keeps_the_pixels_on_the_card(sycl):
    raster = _raster(np.uint16)
    with geozl.GpuDecoder(sycl_queue=4096) as gpu:
        arrays = [gpu.decompress([_frame(raster, *CHAIN)], np.uint16)[0] for _ in range(2)]
        assert (gpu.device, gpu.index) == ("vulkan", 0)
    assert sycl.queues == [4096] * 3  # one to find the GPU and one for each batch
    for x in arrays:
        assert x.device == "vulkan:0"
        assert x.__dlpack_device__() == (14, 0)
        np.testing.assert_array_equal(x.numpy().reshape(raster.shape), raster)
        with pytest.raises(BufferError, match="can only be copied to the CPU"):
            x.__dlpack__(max_version=(1, 0), dl_device=(7, 0))


def test_a_sycl_library_may_number_the_devices_in_its_own_way(sycl, monkeypatch):
    asked = []
    monkeypatch.setattr(geozl._gpu_array.CardPixels, "share",
                        lambda self, *args: asked.append(self.device))
    with geozl.GpuDecoder(sycl_queue=4096) as gpu:
        x, = gpu.decompress([_frame(_raster(np.uint8), Pfor())], np.uint8)
    x.__dlpack__(max_version=(1, 0), dl_device=(14, 3))
    assert asked == [(14, 0)]


def test_says_why_a_sycl_queue_does_not_work(sycl):
    sycl.refusal = b"the SYCL queue does not use Level Zero"
    with pytest.raises(geozl.GeoZLError, match="the SYCL queue does not use Level Zero"):
        geozl.GpuDecoder(sycl_queue=4096)


def test_refuses_to_copy_in_silence(placed):
    (x, *_), _ = _arrays(placed)
    for convert in (np.asarray, np.array, lambda x: np.asarray([x, x]), np.sum):
        with pytest.raises(TypeError, match=r"numpy\(\)"):
            convert(x)
    for duplicate in (copy.copy, copy.deepcopy, pickle.dumps):
        with pytest.raises(TypeError, match="cannot be copied or pickled"):
            duplicate(x)


def test_other_threads_read_and_drop_the_arrays(placed):
    wrong = []

    def use(got, want):
        while got:
            x, raster = got.pop(), want.pop()
            x.__dlpack__(max_version=(1, 0))
            if not np.array_equal(x.numpy(), raster):
                wrong.append(raster)

    threads = []
    for _ in range(16):
        threads.append(threading.Thread(target=use, args=_arrays(placed)))
        threads[-1].start()
    for thread in threads:
        thread.join()
    assert not wrong


def _torch_type(x):
    return {"cpu": "cpu", "metal:0": "mps"}.get(x.device, "cuda")


@pytest.mark.parametrize("dtype", ["bool", "uint8", "int8", "uint16", "int16", "uint32",
                                   "int32", "uint64", "int64", "float16", "float32",
                                   "float64"])
def test_torch_reads_every_dtype(placed, torch, dtype):
    raster = _raster("int16").astype(dtype)
    codecs = [Pfor()] if raster.itemsize < 4 else [Lanes()]
    frames = [_frame(r, *codecs) for r in (raster, raster[:, :0], raster[1:])]
    for x, want in zip(placed.decompress(frames, dtype),
                       (raster, raster[:, :0], raster[1:]), strict=True):
        tensor = torch.from_dlpack(x)
        assert tensor.device.type == _torch_type(x)
        assert str(tensor.dtype) == f"torch.{dtype}"
        np.testing.assert_array_equal(tensor.cpu().numpy(), want.ravel())


def test_torch_reads_every_codec(placed, torch):
    frames = [_frame(_raster("uint16"), *codecs) for codecs, _ in CASES]
    frames += _satellite_frames()
    for frame, x in zip(frames, placed.decompress(frames, "uint16"), strict=True):
        want = geozl.decompress(frame).view("uint16")
        np.testing.assert_array_equal(torch.from_dlpack(x).cpu().numpy(), want)
        old = torch.utils.dlpack.from_dlpack(x.__dlpack__())
        np.testing.assert_array_equal(old.cpu().numpy(), want)
        np.testing.assert_array_equal(torch.from_dlpack(x, device="cpu").numpy(), want)


def test_torch_shares_the_pixels(placed, torch):
    with geozl.GpuDecoder(placed.device) as gpu:
        got, want = _arrays(gpu)
    x, other = got[1], torch.from_dlpack(got[2])
    tensor = torch.from_dlpack(x)
    tensor[5] = 7
    assert int(torch.from_dlpack(x)[5]) == 7
    if x.device != "cpu":  # numpy() does not wait for what PyTorch queued.
        getattr(torch, _torch_type(x)).synchronize()
    assert x.numpy()[5] == 7
    del got, x
    want[1][5] = 7
    np.testing.assert_array_equal(tensor.cpu().numpy(), want[1])
    np.testing.assert_array_equal(other.cpu().numpy(), want[2])


def test_queued_kernels_read_a_dropped_tensor(placed, torch):
    """A framework drops a tensor without waiting for the kernels that read it."""
    raster = _raster(np.uint16, (4, 512, 512))
    frame = _frame(raster, *CHAIN)
    other = _frame(np.zeros_like(raster), *CHAIN)
    streams = [contextlib.nullcontext()]
    if placed.device in ("cuda", "hip"):
        # GeoZL decodes on the default stream, which does not wait for another.
        streams.append(torch.cuda.stream(torch.cuda.Stream()))
        slow = torch.ones(4096, 4096, device="cuda")
    for turn in range(8 * len(streams)):
        with streams[turn % len(streams)]:
            tensor = torch.from_dlpack(placed.decompress([frame], np.uint16)[0])
            if len(streams) > 1:
                for _ in range(5):
                    slow = slow @ slow / 4096
            total = sum(tensor.to(torch.int32) for _ in range(21))
            del tensor
            placed.decompress([other], np.uint16)
            placed.decompress([other] * 2, np.uint16)
            np.testing.assert_array_equal(total.cpu().numpy(),
                                          21 * raster.ravel().astype(np.int32))


def test_a_loop_frees_its_batches(decoder, torch):
    if decoder.device not in CARDS:
        pytest.skip("PyTorch does not see the memory of Vulkan")

    def used():
        if decoder.device == "metal":
            return torch.mps.driver_allocated_memory()
        free, total = torch.cuda.mem_get_info()
        return total - free

    raster = _raster(np.uint16, (4, 1024, 1024))
    frame = _frame(raster, *CHAIN)
    for turn in range(40):
        (x,) = decoder.decompress([frame], np.uint16)
        x.__dlpack__(max_version=(1, 0))
        assert int(torch.from_dlpack(x)[-1]) == raster[-1, -1, -1]
        if turn == 4:
            before = used()
    assert used() < before + 8 * raster.nbytes


def test_a_loop_takes_turns_with_two_blocks(card):
    raster = _raster(np.uint16)
    batch = [_frame(raster, *CHAIN)] * 2
    with geozl.GpuDecoder("cuda", max_batch_bytes=2 * raster.nbytes) as gpu:
        for _ in range(5):
            x, y = gpu.decompress(batch, np.uint16)
        assert card.taken == 2
        capsule = y.__dlpack__()
        del x, y  # The tensor still reads its block.
        kept = [gpu.decompress(batch, np.uint16) for _ in range(2)]
        assert card.taken == 3
    del capsule
    assert len(card.blocks) == 2
    del kept
    assert not card.blocks


def test_a_batch_takes_the_smallest_block_where_it_fits(card):
    frame = _frame(_raster(np.uint16), *CHAIN)
    with geozl.GpuDecoder("cuda") as gpu:
        for order in ((3, 1, 2), (1, 2, 3)):
            kept = [gpu.decompress([frame] * count, np.uint16) for count in order]
            assert card.taken == 3
            del kept
        kept = [gpu.decompress([frame] * 2, np.uint16) for _ in range(3)]
        assert card.taken == 4  # The free block of one frame is too small.
        del kept


def test_a_batch_waits_for_the_card_once(card):
    """The wait of a tensor is for all that the card has to do, so a loop over the
    arrays of a batch cannot have one in each step."""
    frame = _frame(_raster(np.uint16), *CHAIN)
    with geozl.GpuDecoder("cuda") as gpu:
        arrays = gpu.decompress([frame] * 9, np.uint16)
        for x in arrays:
            x.__dlpack__()
        assert card.waits == 0
        del x, arrays
        assert card.waits == 1 and not card.tensors


@pytest.mark.parametrize("reused", [True, False])
def test_a_del_in_a_cycle_can_read_its_array(card, monkeypatch, reused):
    """The garbage collector calls each __del__ of a cycle before it takes it apart."""
    frame = _frame(_raster(np.uint16), *CHAIN)
    seen = []

    def block(x):
        return int(_ffi.ffi.cast("uintptr_t", x._pixels._memory))

    class Cycle:
        def __init__(self, x):
            self.x, self.me = x, self

        def __del__(self):
            other, = gpu.decompress([frame], np.uint16)
            seen.append((block(self.x) in card.blocks, block(self.x) != block(other)))

    if not reused:  # As on Metal, where only the arrays hold the memory.
        monkeypatch.setattr(card, "geozl_gpu_idle", lambda memory: 0)
    with geozl.GpuDecoder("cuda") as gpu:
        for exported in (False, True):
            x, = gpu.decompress([frame], np.uint16)
            if exported:
                x.__dlpack__()
            Cycle(x)
            del x
            gc.collect()
    assert seen == [(True, True)] * 2
    assert not card.blocks


def test_a_decoder_keeps_memory_for_two_batches(card):
    raster = _raster(np.uint16, (1, 256, 256))
    frame, small = _frame(raster, *CHAIN), _frame(raster[:, :8], *CHAIN)
    with geozl.GpuDecoder("cuda", max_batch_bytes=raster.nbytes) as gpu:
        arrays = gpu.decompress([frame] * 10, np.uint16)
        assert sum(card.blocks.values()) == 10 * raster.nbytes
        del arrays
        assert sum(card.blocks.values()) == 2 * raster.nbytes
        # An array that stays would hold all of its block, so a small one gets its own.
        kept = [gpu.decompress([small], np.uint16) for _ in range(100)]
        assert max(card.blocks.values()) == kept[0][0].nbytes
        assert len(gpu._blocks) <= 32
    del kept


def test_a_full_card_gets_the_free_blocks_back(card):
    raster = _raster(np.uint16, (1, 256, 256))
    with geozl.GpuDecoder("cuda") as gpu:
        gpu.decompress([_frame(raster, *CHAIN)], np.uint16)
        card.capacity = raster.nbytes
        x, = gpu.decompress([_frame(raster[:, :16], *CHAIN)], np.uint16)
        assert list(card.blocks.values()) == [x.nbytes]
        with pytest.raises(geozl.GeoZLError, match="could not allocate"):
            gpu.decompress([_frame(raster, *CHAIN)], np.uint16)


def test_ctrl_c_in_close_does_not_destroy_the_decoder_twice(card, monkeypatch):
    destroyed = []

    def destroy(gpu):
        destroyed.append(gpu)
        raise KeyboardInterrupt

    monkeypatch.setattr(card, "geozl_gpu_destroy", destroy)
    gpu = geozl.GpuDecoder("cuda")
    with pytest.raises(KeyboardInterrupt):
        gpu.close()
    gpu.close()
    assert len(destroyed) == 1


_ENDS_OPEN = """
import sys, threading
sys.path.insert(0, sys.argv[1])
from test_gpu import CHAIN, _Card, _frame, _raster, geozl

class Card(_Card):
    def geozl_gpu_destroy(self, gpu):
        print("closed with", len(self.blocks), "blocks", flush=True)

card = Card()
for module in geozl._gpu, geozl._gpu_array:
    module._load_lib_full = lambda: card
gpu = geozl.GpuDecoder("vulkan")
gpu.decompress([_frame(_raster("uint16"), *CHAIN)], "uint16")
if sys.argv[2] == "thread":
    threading.Thread(target=lambda gpu: threading.Event().wait(), args=[gpu],
                     daemon=True).start()
"""


@pytest.mark.parametrize("holder", ["module", "thread"])
def test_python_closes_the_vulkan_device_when_it_ends(card, holder):
    """An open Vulkan device can crash the NVIDIA driver at exit."""
    run = subprocess.run([sys.executable, "-c", _ENDS_OPEN,
                          str(Path(__file__).parent), holder],
                         capture_output=True, text=True)
    assert (run.returncode, run.stdout, run.stderr) == (0, "closed with 0 blocks\n", "")
