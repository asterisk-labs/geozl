"""The public surface the API page describes, past what the signatures show."""

import numpy as np
import pytest

geozl = pytest.importorskip("geozl")

from geozl import (  # noqa: E402  after importorskip, on purpose
    Delta,
    Lanes,
    Nodata,
    Pfor,
    Planar,
    QuantLinear,
    QuantLog,
    Sparse,
    _2d,
    _ffi,
)
from geozl.openzl import (  # noqa: E402  after importorskip, on purpose
    Entropy,
    TransposeSplit,
    Zigzag,
    Zstd,
)

try:
    _ffi._load_lib_full()
except OSError:  # pragma: no cover - depends on how the build was configured
    pytest.skip("libgeozl not built, rebuild with FULL=ON",
                allow_module_level=True)

_DTYPES = ["uint8", "int8", "uint16", "int16", "float16", "uint32", "int32",
           "float32", "uint64", "int64", "float64", "complex64"]


def _noise(dtype, n, seed=0):
    """Uniformly random bytes, so no codec finds anything to remove."""
    raw = np.random.default_rng(seed).integers(0, 256, n * np.dtype(dtype).itemsize,
                                               dtype=np.uint8)
    return raw.view(dtype)


def _bound(nbytes, coeffs=0):
    return int(_ffi._load_lib_full().geozl_2d_compress_bound_c(nbytes, coeffs))


@pytest.mark.parametrize("module", [geozl, geozl.openzl], ids=["geozl", "openzl"])
def test_only_public_names_appear_after_the_dot(module):
    assert dir(module) == sorted(module.__all__)


def test_profile_results_are_a_returned_type():
    rows = geozl.profile(np.arange(64, dtype=np.uint16).reshape(8, 8), reps=1)
    assert isinstance(rows, geozl.ProfileResults)
    assert (rows.shape, rows.dtype, rows.raw_bytes, rows.reps) == ((8, 8), "uint16", 128, 1)
    with pytest.raises(TypeError, match="returned by geozl.profile"):
        geozl.ProfileResults()


def test_an_empty_frame_and_an_unreadable_one_are_told_apart():
    lib = _ffi._load_lib_full()
    empty = geozl.compress(np.zeros(0, np.uint16), geozl.chain(Zstd()))
    size = _ffi.ffi.new("size_t*", 7)
    buf = np.frombuffer(empty, np.uint8)
    assert lib.geozl_2d_frame_dsize_c(_ffi._ptr(buf), buf.size, size) == 0
    assert size[0] == 0
    assert geozl.decompress(empty).size == 0

    junk = np.frombuffer(b"\x01\x02\x03\x04" * 4, np.uint8)
    size[0] = 7
    assert lib.geozl_2d_frame_dsize_c(_ffi._ptr(junk), junk.size, size) != 0
    assert size[0] == 0
    with pytest.raises(RuntimeError, match="unreadable frame"):
        geozl.decompress(junk.tobytes())


def test_the_bound_refuses_sizes_that_overflow():
    assert _bound(2**64 - 1) == 0
    assert _bound(0, 2**64 - 1) == 0
    assert _bound(0) > 0
    assert _bound(1000, 10) == _bound(1000) + 14


@pytest.mark.parametrize("dtype", _DTYPES)
def test_no_chain_writes_past_the_bound_on_noise(dtype):
    """Noise at every dtype and every chain that profile tries, the worst case
    for each ending, plus the sizes where fixed overhead dominates."""
    for n in (0, 1, 3, 255, 4096, 70_000):
        tile = _noise(dtype, n, seed=n).reshape(1, n)
        _, code = _2d._as_tile(tile, ())
        for codecs in _2d.candidates(True, code, tile.shape):
            frame = geozl.compress(tile, geozl.chain(*codecs))
            assert len(frame) <= _bound(tile.nbytes), (codecs, n)


@pytest.mark.parametrize("dtype", ["uint8", "int16", "uint16", "float32", "float64"])
@pytest.mark.parametrize("quantizer", [QuantLinear(2), QuantLog("1%")], ids=repr)
def test_lossy_and_nodata_frames_stay_inside_the_bound(dtype, quantizer):
    rng = np.random.default_rng(3)
    if np.dtype(dtype).kind == "f":
        tile = rng.uniform(0, 1000, (64, 64)).astype(dtype)
    else:
        tile = _noise(dtype, 64 * 64, seed=3).reshape(64, 64)
    for codecs in ((Planar(), Zigzag(), TransposeSplit(), Entropy()), (Zstd(),),
                   (Planar(), Zigzag(), Pfor()), (Lanes(),), (Delta(), Sparse())):
        chain = geozl.chain(Nodata(tile[0, 0]), quantizer, *codecs)
        assert len(geozl.compress(tile, chain)) <= _bound(tile.nbytes), chain


def test_coefficients_stay_inside_the_bound():
    tile = _noise("uint16", 4096, seed=5)
    coeffs = [list(range(-40, 40))] * 30
    blob = len(geozl._coeffs._pack_coeffs(coeffs))
    frame = geozl.compress(tile, geozl.chain(Zstd()), coeffs=coeffs)
    assert len(frame) <= _bound(tile.nbytes, blob)
    assert geozl.coeffs(frame) is not None
