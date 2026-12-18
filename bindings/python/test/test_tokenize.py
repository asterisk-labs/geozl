"""The tokenize step. A recipe that starts with "tokenize>" replaces each value
by its index in a sorted table of the values present, then carries on with the
rest of the recipe. It is OpenZL's own numeric tokenize, so the frame records
it and no decoder is registered here.
"""
import numpy as np
import pytest

geozl = pytest.importorskip("geozl")

from geozl import _2d  # noqa: E402  after importorskip, on purpose

try:
    _2d._load_lib_full()
except OSError:  # pragma: no cover - depends on how the build was configured
    pytest.skip("libgeozl not built, rebuild with FULL=ON",
                allow_module_level=True)

TOK = "tokenize>med>zigzag>lanes"


def _dequantized(dtype=np.float32, shape=(4, 96, 96)):
    """Floats that came from a smooth int8 field through a square root mapping,
    the way some embedding products ship. Few distinct values, but their bit
    patterns are far apart, so a plain float recipe sees noise."""
    y, x = np.mgrid[:shape[1], :shape[2]]
    planes = [np.sin(x / (9 + b)) * np.cos(y / (13 + b)) * 120 for b in range(shape[0])]
    q = np.round(np.stack(planes)).astype(np.int8)
    return (np.sign(q) * (q / 127.5) ** 2).astype(dtype)


def _roundtrip(arr, method=TOK, **kw):
    frame = geozl.compress(arr, graph=geozl.graph(arr, method, **kw))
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
    assert _roundtrip(arr)[1].tobytes() == arr.tobytes()


def test_beats_every_plain_recipe_on_dequantized_floats():
    arr = _dequantized()
    tokenized = len(_roundtrip(arr)[0])
    plain = min(row["bytes"] for row in geozl.profile(arr, prior=None, reps=1))
    assert tokenized < 0.75 * plain


def test_nan_holes_stay_holes():
    arr = _dequantized()
    arr[:, 10:30, 40:70] = np.nan
    assert np.array_equal(_roundtrip(arr)[1], arr, equal_nan=True)


def test_a_lossy_recipe_keeps_its_bound():
    arr = _dequantized()
    out = _roundtrip(arr, error=0.01)[1]
    assert np.abs(out.astype(np.float64) - arr).max() <= 0.01


@pytest.mark.parametrize("terminal", ["field_lz", "zstd", "pfor", "lanes", "sparse"])
def test_terminals_that_take_any_width_apply(terminal):
    arr = _dequantized()
    assert np.array_equal(_roundtrip(arr, f"tokenize>med>zigzag>{terminal}")[1], arr)


@pytest.mark.parametrize("terminal", ["entropy", "categorical"])
def test_entropy_and_categorical_stop_at_two_bytes(terminal):
    method = f"tokenize>med>zigzag>{terminal}"
    arr = _dequantized(np.float16)
    assert np.array_equal(_roundtrip(arr, method)[1], arr)
    with pytest.raises(ValueError, match="does not apply"):
        geozl.graph(_dequantized(), method)


@pytest.mark.parametrize("method", ["tokenize>med>zigzag>transpose>entropy",
                                    "tokenize>id>transpose>zstd"])
def test_transpose_is_refused(method):
    """Indices may be single bytes, which transpose cannot split."""
    with pytest.raises(ValueError, match="does not apply"):
        geozl.graph(_dequantized(), method)


@pytest.mark.parametrize("method", ["tokenize>tokenize>med>zigzag>entropy",
                                    "tokenize>", "tokenize", "med>zigzag>tokenize>entropy"])
def test_other_spellings_are_unknown(method):
    with pytest.raises(ValueError, match="unknown method"):
        geozl.graph(_dequantized(), method)


@pytest.mark.parametrize("terminal", ["field_lz", "lanes"])
def test_many_distinct_values_round_trip(terminal):
    arr = np.random.default_rng(0).integers(0, 70000, (4, 256, 256)).astype(np.float32)
    assert np.array_equal(_roundtrip(arr, f"tokenize>med>zigzag>{terminal}")[1], arr)
