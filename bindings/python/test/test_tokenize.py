"""TokenizeNumeric replaces each value by its index in a table of the values
present, and the rest of the chain takes the indices. A predictor needs the table
sorted.
"""
import numpy as np
import pytest

geozl = pytest.importorskip("geozl")

from geozl import (  # noqa: E402  after importorskip, on purpose
    Categorical,
    Lanes,
    Med,
    Nodata,
    Pfor,
    QuantLinear,
    Sparse,
    _2d,
)
from geozl.openzl import (  # noqa: E402  after importorskip, on purpose
    Entropy,
    FieldLz,
    TokenizeNumeric,
    TransposeSplit,
    Zigzag,
    Zstd,
)

try:
    _2d._load_lib_full()
except OSError:  # pragma: no cover - depends on how the build was configured
    pytest.skip("libgeozl not built, rebuild with FULL=ON",
                allow_module_level=True)

INDICES = TokenizeNumeric(sort=True), Med(), Zigzag()


def _dequantized(dtype=np.float32, shape=(4, 96, 96)):
    """Floats that came from a smooth int8 field through a square root mapping,
    the way some embedding products ship. Few distinct values, but their bit
    patterns are far apart, so a chain without the table sees noise."""
    y, x = np.mgrid[:shape[1], :shape[2]]
    planes = [np.sin(x / (9 + b)) * np.cos(y / (13 + b)) * 120 for b in range(shape[0])]
    q = np.round(np.stack(planes)).astype(np.int8)
    return (np.sign(q) * (q / 127.5) ** 2).astype(dtype)


def _roundtrip(arr, *codecs):
    frame = geozl.compress(arr, geozl.chain(*codecs))
    return frame, geozl.decompress(frame).view(arr.dtype).reshape(arr.shape)


@pytest.mark.parametrize("dtype", [np.float16, np.float32, np.float64, np.int16,
                                   np.uint16, np.int32, np.uint8],
                         ids=lambda d: np.dtype(d).name)
def test_round_trips_bit_for_bit(dtype):
    arr = _dequantized(np.float32)
    if np.dtype(dtype).kind != "f":
        arr = np.round(arr * 100).astype(dtype)
    else:
        arr = arr.astype(dtype)
        arr[:, 0, :8] = -0.0
    assert _roundtrip(arr, *INDICES, Lanes())[1].tobytes() == arr.tobytes()


def test_beats_every_other_chain_on_dequantized_floats():
    arr = _dequantized()
    tokenized = len(_roundtrip(arr, *INDICES, Lanes())[0])
    plain = min(row["bytes"] for row in geozl.profile(arr, full=True, reps=1))
    assert tokenized < 0.75 * plain


def test_nan_holes_stay_holes():
    arr = _dequantized()
    arr[:, 10:30, 40:70] = np.nan
    out = _roundtrip(arr, Nodata(), *INDICES, Lanes())[1]
    assert np.array_equal(out, arr, equal_nan=True)


def test_a_quantizer_keeps_its_bound():
    arr = _dequantized()
    out = _roundtrip(arr, QuantLinear(0.01), *INDICES, Lanes())[1]
    assert np.abs(out.astype(np.float64) - arr).max() <= 0.01


@pytest.mark.parametrize("ending", [FieldLz, Zstd, Pfor, Lanes, Sparse])
def test_endings_that_take_any_width_apply(ending):
    arr = _dequantized()
    assert np.array_equal(_roundtrip(arr, *INDICES, ending())[1], arr)


@pytest.mark.parametrize("ending", [Entropy, Categorical])
def test_entropy_and_categorical_take_a_table_of_up_to_65536_values(ending):
    arr = _dequantized()
    assert np.array_equal(_roundtrip(arr, *INDICES, ending())[1], arr)
    arr = np.random.default_rng(0).permutation(2**16 + 256).astype(np.float32)
    arr = arr.reshape(-1, 256)
    with pytest.raises(ValueError, match="Put TransposeSplit before it"):
        _roundtrip(arr, *INDICES, ending())
    assert np.array_equal(_roundtrip(arr, *INDICES, TransposeSplit(), ending())[1], arr)


@pytest.mark.parametrize("ending", [FieldLz, Lanes])
def test_many_distinct_values_round_trip(ending):
    arr = np.random.default_rng(0).integers(0, 70000, (4, 256, 256)).astype(np.float32)
    assert np.array_equal(_roundtrip(arr, *INDICES, ending())[1], arr)
