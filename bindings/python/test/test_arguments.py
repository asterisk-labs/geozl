"""The argument rules the Python, R and Julia bindings share."""

from decimal import Decimal
from fractions import Fraction

import numpy as np
import pytest

geozl = pytest.importorskip("geozl")

from geozl import (  # noqa: E402  after importorskip, on purpose
    EcL2A,
    Nodata,
    Pfor,
    Planar,
    QuantLinear,
    QuantLog,
    QuantSqrt,
    _2d,
)
from geozl.openzl import (  # noqa: E402  after importorskip, on purpose
    FieldLz,
    Zigzag,
    Zstd,
)

try:
    _2d._load_lib_full()
except OSError:  # pragma: no cover - depends on how the build was configured
    pytest.skip("libgeozl not built, rebuild with FULL=ON",
                allow_module_level=True)

CHAIN = geozl.chain(Planar(), Zigzag(), Pfor())


def _tile(dtype=np.uint16):
    y, x = np.mgrid[0:32, 0:48]
    return (1000 + 3 * x + 2 * y).astype(dtype)


def _nodata_frame(tile, value):
    return geozl.compress(tile, geozl.chain(Nodata(value), *CHAIN))


def test_compress_takes_the_chain_by_position_or_by_name():
    tile = _tile()
    assert geozl.compress(tile, CHAIN) == geozl.compress(tile, chain=CHAIN)
    assert geozl.coeffs(geozl.compress(tile, CHAIN, coeffs=[[1]])) == ((1,),)
    with pytest.raises(TypeError):
        geozl.compress(tile, CHAIN, [[1]])


@pytest.mark.parametrize("value", ["5", b"5", True, np.False_, 1 + 2j, [5],
                                   np.array([5]), np.array(True), np.ma.masked])
def test_a_codec_takes_one_real_number(value):
    for codec in (Nodata, QuantLinear, QuantSqrt):
        with pytest.raises(TypeError, match="must be a number"):
            codec(value)
    with pytest.raises(TypeError, match="^a must be a number"):
        QuantSqrt(1, a=value, b=1)
    with pytest.raises(TypeError, match="^rmse must be a number"):
        EcL2A(rmse=value)


@pytest.mark.parametrize("value", [10**400, -10**400, Decimal(f"{10**400}.5"),
                                   Fraction(10**400, 3)],
                         ids=["int", "negative", "Decimal", "Fraction"])
def test_a_number_past_float64_is_a_value_error(value):
    for name, call in (("nodata", lambda: Nodata(value)),
                       ("max_error", lambda: QuantLinear(value)),
                       ("a", lambda: QuantSqrt(1, a=value, b=1)),
                       ("b", lambda: QuantSqrt(1, a=1, b=value)),
                       ("rmse", lambda: EcL2A(rmse=value)),
                       ("error", lambda: geozl.profile(_tile(), error=value))):
        with pytest.raises(ValueError, match=f"^{name} does not fit a float64$"):
            call()


@pytest.mark.parametrize("value", [2**31, -(2**31) - 1, 2**70, np.uint64(2**63)])
def test_an_axis_and_a_level_go_in_an_int32(value):
    for name, codec in (("axis", Planar), ("compression_level", Zstd),
                        ("compression_level", FieldLz)):
        with pytest.raises(ValueError, match=f"^{name} must be from -2147483648 to 2147483647, "):
            codec(**{name: value})


@pytest.mark.parametrize("value", [0, -1, float("nan"), float("inf")])
def test_an_error_is_a_positive_number(value):
    for codec in (QuantLinear(value), QuantSqrt(value)):
        with pytest.raises(ValueError, match="max_error"):
            geozl.chain(codec, *CHAIN)
    with pytest.raises(ValueError, match="rmse"):
        geozl.chain(EcL2A(rmse=value))


@pytest.mark.parametrize("value", ["0%", "-1%", "100%", "nan%", "one%", "1", 0.01])
def test_a_relative_error_is_a_percentage(value):
    with pytest.raises(ValueError, match="%"):
        geozl.chain(QuantLog(value), *CHAIN)


@pytest.mark.parametrize("noise", [{"a": 4}, {"b": 1}, {"a": 4, "b": 0}, {"a": 0, "b": 0},
                                   {"a": 4, "b": -1}, {"a": -4, "b": 1},
                                   {"a": float("nan"), "b": 1}], ids=repr)
def test_a_noise_needs_a_and_b(noise):
    with pytest.raises(ValueError):
        geozl.chain(QuantSqrt(1, **noise), *CHAIN)


@pytest.mark.parametrize("value, dtype", [
    (300, np.uint8), (-1, np.uint64), (2**64, np.uint64), (np.int64(-1), np.uint16),
    (float("inf"), np.int32), (1e300, np.float32), (10**300, np.float32),
    (Decimal("Infinity"), np.int32), (Decimal("1e300"), np.float32),
    (Fraction(10**300), np.float32), (Fraction(70000), np.uint16),
])
def test_a_sentinel_outside_the_dtype_is_a_value_error(value, dtype):
    with pytest.raises(ValueError, match="^nodata does not fit the dtype$") as caught:
        _nodata_frame(_tile(dtype), value)
    assert not isinstance(caught.value, ArithmeticError)


@pytest.mark.parametrize("value", [
    Fraction(1, 2), Decimal("0.5"), Decimal("-2.25"), 2.5, np.float32(0.5),
    np.float64(-1.5), np.longdouble(0.5), np.array(0.5),
])
def test_a_fractional_sentinel_of_any_type_is_refused_on_integers(value):
    with pytest.raises(ValueError, match="is not a whole number"):
        _nodata_frame(_tile(), value)


@pytest.mark.parametrize("value", [3.0, np.uint8(3), np.float32(3), np.array(3),
                                   Fraction(6, 2), Decimal("3"), Decimal("3.0")])
def test_a_whole_sentinel_of_any_type_writes_the_same_frame(value):
    tile = _tile()
    tile[0, :5] = 3
    assert _nodata_frame(tile, value) == _nodata_frame(tile, 3)


@pytest.mark.parametrize("nan", [
    float("nan"), np.float16("nan"), np.float64("nan"), np.array(np.nan),
    Decimal("NaN"), Decimal("-NaN"), Decimal("sNaN"),
])
def test_every_spelling_of_nan_is_the_same_nodata(nan):
    assert Nodata(nan) == Nodata()


@pytest.mark.parametrize("dtype", [np.uint16, np.int8, np.uint64])
def test_nan_cannot_be_the_sentinel_of_an_integer_raster(dtype):
    name = np.dtype(dtype).name
    with pytest.raises(ValueError, match=f"^a {name} tile has no NaN, so nodata needs a value$"):
        _nodata_frame(_tile(dtype), float("nan"))


_MASKED = np.ma.masked_less(_tile(), 1010)


class _Variable:
    """Gives NumPy a masked array, as a variable of a file can."""

    def __array__(self, dtype=None, copy=None):
        return _MASKED


@pytest.mark.parametrize("tile", [
    _MASKED,
    np.ma.masked_invalid(np.where(_tile() < 1010, np.nan, _tile(np.float32))),
    np.ma.array([(1, 2), (3, 4)], [("a", "u2"), ("b", "u2")], mask=[(0, 0), (0, 1)]),
    [_tile(), _MASKED],
    (_MASKED, _MASKED),
    [list(_MASKED), list(_MASKED)],
    [[1, 2], [3, np.ma.masked]],
    _Variable(),
    [_Variable(), _Variable()],
], ids=["uint16", "float32", "structured", "list", "tuple", "list of lists",
        "np.ma.masked", "object", "list of objects"])
def test_masked_samples_are_refused(tile):
    for call in (lambda: geozl.compress(tile, CHAIN), lambda: geozl.profile(tile)):
        with pytest.raises(ValueError, match=r"has masked samples.* put Nodata\(value\)"):
            call()


def test_a_masked_array_without_masked_samples_is_a_tile():
    tile = _tile()
    for masked in (np.ma.array(tile), np.ma.array(tile, mask=np.zeros(tile.shape, bool))):
        assert geozl.compress(masked, CHAIN) == geozl.compress(tile, CHAIN)
        assert geozl.compress([masked, masked], CHAIN) == geozl.compress([tile, tile], CHAIN)


def test_a_tile_past_an_odd_header_is_a_tile():
    tile = _tile()
    odd = np.frombuffer(b"x" + tile.tobytes(), tile.dtype, offset=1).reshape(tile.shape)
    assert not odd.flags.aligned
    assert geozl.compress(odd, CHAIN) == geozl.compress(tile, CHAIN)
    assert len(geozl.profile(odd, reps=1)) == len(geozl.profile(tile, reps=1))
    pairs = np.dtype([("a", tile.dtype), ("b", tile.dtype)])
    move = geozl.chain(geozl.openzl.Zstd())
    assert (geozl.compress(odd.view(pairs), move) ==
            geozl.compress(tile.view(pairs), move))


@pytest.mark.parametrize("value", [1, 0, None, "no", 1.0])
def test_a_flag_must_be_a_boolean(value):
    with pytest.raises(TypeError, match="^verify must be a boolean$"):
        geozl.decompress(geozl.compress(_tile(), CHAIN), verify=value)
    for name in ("full", "verify"):
        with pytest.raises(TypeError, match=f"^{name} must be a boolean$"):
            geozl.profile(_tile(), reps=1, **{name: value})


@pytest.mark.parametrize("value", [True, False, np.True_, np.False_])
def test_a_flag_takes_python_and_numpy_booleans(value):
    frame = geozl.compress(_tile(), CHAIN)
    assert geozl.decompress(frame, verify=value).size == _tile().nbytes
    assert geozl.profile(_tile(), reps=1, full=value, verify=value)


@pytest.mark.parametrize("value", [1.5, 1.0, "5", True, None])
def test_reps_must_be_a_whole_number(value):
    with pytest.raises(TypeError, match="^reps must be a whole number$"):
        geozl.profile(_tile(), reps=value)


@pytest.mark.parametrize("value", [0, -3, 2**31, 2**64, np.uint64(2**63)])
def test_reps_goes_from_one_to_int32(value):
    with pytest.raises(ValueError, match="^reps must be from 1 to 2147483647, got "):
        geozl.profile(_tile(), reps=value)


def test_reps_takes_a_numpy_integer():
    assert geozl.profile(_tile(), reps=np.int64(1)).reps == 1


_PADDED = [
    np.dtype({"names": ["a"], "formats": ["u1"], "offsets": [0], "itemsize": 4}),
    np.dtype([("a", "u1"), ("b", "<u2")], align=True),
    np.dtype([("a", np.dtype({"names": ["x"], "formats": ["u1"], "offsets": [0],
                              "itemsize": 2}))]),
    np.dtype([("a", np.dtype({"names": ["x"], "formats": ["u1"], "offsets": [0],
                              "itemsize": 2}), (2,))]),
]


@pytest.mark.parametrize("dtype", _PADDED, ids=["tail", "aligned", "nested", "subarray"])
def test_a_structured_dtype_with_padding_is_refused(dtype):
    tile = np.zeros((8, 8), dtype)
    with pytest.raises(ValueError, match="^a structured dtype must have no padding bytes$"):
        geozl.compress(tile, CHAIN)
    with pytest.raises(ValueError, match="no padding bytes"):
        geozl.profile(tile, reps=1)


@pytest.mark.parametrize("dtype", [
    np.dtype([("a", "u1"), ("b", "<u2"), ("c", "u1")]),
    np.dtype([("a", "u1", (4,))]),
    np.dtype([("a", [("x", "u1"), ("y", "u1")]), ("b", "<u2")]),
    np.dtype({"names": ["a", "b"], "formats": ["<u4", "<u2"], "offsets": [0, 0],
              "itemsize": 4}),
    np.dtype("V4"), np.dtype("bool"), np.dtype("complex64"), np.dtype("datetime64[s]"),
], ids=["packed", "subarray", "nested", "overlap", "void", "bool", "complex", "datetime"])
def test_dtypes_without_padding_still_round_trip(dtype):
    tile = np.frombuffer(np.arange(64 * dtype.itemsize, dtype=np.uint8).tobytes(), dtype)
    frame = geozl.compress(tile, geozl.chain(Zstd()))
    assert geozl.decompress(frame).tobytes() == tile.tobytes()
