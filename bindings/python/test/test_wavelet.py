"""The wavelet codec from Python, as a node with groups and as the Ec codecs."""
import typing

import numpy as np
import pytest

zl = pytest.importorskip("openzl.ext")
geozl = pytest.importorskip("geozl")

from geozl import (  # noqa: E402  after importorskip, on purpose
    EcL1C,
    EcL2A,
    EcLandsatL1,
    EcLandsatL2,
    Nodata,
    _2d,
)
from geozl.lossy import Group, Wavelet, WaveletDecoder  # noqa: E402

try:
    _2d._load_lib_full()
except OSError:  # pragma: no cover - depends on how the build was configured
    pytest.skip("libgeozl not built, rebuild with FULL=ON",
                allow_module_level=True)

_DISABLE = 2  # ZL_TernaryParam_disable

# Planes of each product that repeat their pixels, and how many times.
_PRODUCTS = {
    EcL1C: (13, {2: (4, 5, 6, 8, 11, 12), 6: (0, 9, 10)}),
    EcL2A: (12, {2: (4, 5, 6, 8, 10, 11), 6: (0, 9)}),
    EcLandsatL1: (11, {2: (0, 1, 2, 3, 4, 5, 6, 8, 9, 10)}),
    EcLandsatL2: (8, {}),
}


def _scene(planes, repeats, size=72):
    """Hills that every plane sees in its own way, noise and a hole."""
    rng = np.random.default_rng(5)
    y, x = np.indices((size, size)) / 9.0
    hills = [np.sin(y + k) * np.cos(1.3 * x - k) for k in range(3)]
    out = np.empty((planes, size, size), np.uint16)
    for b in range(planes):
        own = sum((1 + (b * k) % 5) * h for k, h in enumerate(hills, 1))
        out[b] = 2000 + 90 * own + rng.normal(0, 12, own.shape)
    for times, places in repeats.items():
        for b in places:
            few = out[b, ::times, ::times]
            out[b] = few.repeat(times, 0).repeat(times, 1)[:size, :size]
    out[:, 12:24, 36:60] = 0
    return out


def _l2a():
    return _scene(*_PRODUCTS[EcL2A])


def _l2a_groups(rmse=20):
    m10 = Group([1, 2, 3, 7], rmse=rmse)
    m20 = Group([4, 5, 6, 8, 10, 11], rmse=rmse, predicted_by=[m10])
    m60 = Group([0, 9], rmse=rmse, predicted_by=[m10, m20])
    return [m10, m20, m60]


def _signed(raster, nodata):
    """The same scene 1500 lower, with nodata in its hole."""
    return np.where(raster == 0, nodata, raster - 1500.0).astype(np.int16)


def _write(raster, groups, nodata=None):
    c = zl.Compressor()
    node = Wavelet(raster.shape[-1], raster.shape[0], groups, raster.dtype, nodata)
    c.select_starting_graph(node(c, zl.graphs.Store()))
    cc = zl.CCtx()
    cc.ref_compressor(c)
    cc.set_parameter(zl.CParam.FormatVersion, 27)
    cc.set_parameter(zl.CParam.ContentChecksum, _DISABLE)
    flat = np.ascontiguousarray(raster).reshape(-1)
    return bytes(cc.compress([zl.Input(zl.Type.Numeric, flat)]))


def _frame(raster, *codecs):
    return geozl.compress(raster, geozl.chain(*codecs))


def _read(frame, *decoders):
    d = zl.DCtx()
    for decoder in decoders:
        d.register_custom_decoder(decoder)
    geozl.register_decoders(d)
    return d.decompress(frame)[0].content.as_nparray().view(np.uint16)


def _rmse(a, b, nodata=0):
    valid = a != nodata
    return np.sqrt(np.mean((a[valid].astype(float) - b[valid]) ** 2))


@pytest.mark.parametrize("codec", _PRODUCTS)
def test_an_ec_codec_holds_its_error_and_keeps_the_zeros(codec):
    raster = _scene(*_PRODUCTS[codec])
    frame = _frame(raster, codec(rmse=20))
    assert len(frame) < raster.nbytes / 8
    back = geozl.decompress(frame).view(np.uint16).reshape(raster.shape)
    assert np.array_equal(raster == 0, back == 0)
    assert 10 < _rmse(raster, back) <= 20
    assert np.array_equal(_read(frame).reshape(raster.shape), back)


def test_an_ec_codec_writes_the_frame_of_its_groups():
    raster = _l2a()
    frame = _write(raster, _l2a_groups())
    assert _frame(raster, EcL2A(rmse=20)) == frame
    assert np.array_equal(geozl.decompress(frame).view(np.uint16), _read(frame))


def test_every_group_holds_its_own_error():
    raster = _l2a()
    groups = [Group([1, 2, 3, 7], 5), Group([4, 5, 6, 8, 10, 11], 30),
              Group([0, 9], 10)]
    back = _read(_write(raster, groups)).reshape(raster.shape)
    for group in groups:
        planes = list(group.planes)
        got = _rmse(raster[planes], back[planes])
        assert group.rmse / 2 < got <= group.rmse


@pytest.mark.parametrize("nodata", [0, -9999])
def test_the_decoder_reads_some_groups_and_leaves_the_rest_without_data(nodata):
    raster = _signed(_l2a(), nodata) if nodata else _l2a()
    frame = _write(raster, _l2a_groups(), nodata)
    whole = _read(frame).view(raster.dtype).reshape(raster.shape)
    for wanted, planes in ([0], [1, 2, 3, 7]), ([2], [0, 9]), ([], []):
        back = _read(frame, WaveletDecoder(wanted)).view(raster.dtype)
        expected = np.full_like(whole, nodata)
        expected[planes] = whole[planes]
        assert np.array_equal(back.reshape(raster.shape), expected)


def test_a_sentinel_other_than_0_comes_back():
    raster = _l2a()
    raster[:, 50:60, 3:20] = 65535
    back = geozl.decompress(_frame(raster, Nodata(65535), EcL2A(rmse=20)))
    back = back.view(np.uint16).reshape(raster.shape)
    for hole in 0, 65535:
        assert np.array_equal(raster == hole, back == hole)
    seen = np.where(raster == 65535, 0, raster)
    assert _rmse(seen, back) <= 20


def test_the_holes_of_a_sentinel_do_not_count_as_pixels():
    raster = _scene(12, _PRODUCTS[EcL2A][1], size=360)
    raster[:, :, 40:] = 65535
    back = geozl.decompress(_frame(raster, Nodata(65535), EcL2A(rmse=20)))
    back = back.view(np.uint16).reshape(raster.shape)
    assert np.array_equal(raster == 65535, back == 65535)
    assert _rmse(np.where(raster == 65535, 0, raster), back) <= 20


def test_a_sentinel_of_0_needs_no_mask_of_its_own():
    raster = _l2a()
    assert (_frame(raster, Nodata(0), EcL2A(rmse=20))
            == _frame(raster, EcL2A(rmse=20)))


def test_an_empty_stream_round_trips():
    empty = np.empty((12, 0, 72), np.uint16)
    frame = _write(empty, _l2a_groups())
    assert _read(frame).size == 0
    assert geozl.decompress(frame).size == 0


@pytest.mark.parametrize("tile,reason", [
    (np.ones((11, 64, 64), np.uint16), "EcL2A.*12 bands.*11"),
    (np.ones((12, 64, 64), np.int16), "EcL2A.*uint16"),
    (np.ones((12, 64, 64), np.float32), "EcL2A.*uint16"),
], ids=["bands", "int16", "float32"])
def test_an_ec_codec_refuses_a_tile_of_another_product(tile, reason):
    with pytest.raises(ValueError, match=reason):
        _frame(tile, EcL2A(rmse=20))


@pytest.mark.parametrize("groups,reason", [
    ([], "groups"),
    ([Group([0, 1], 20)], "the 3rd band is in no group"),
    ([Group([0, 1, 2], 20), Group([1], 20)], "the 2nd band is named twice"),
    ([Group([0, 1, 3], 20)], "names plane 3 and there are 3"),
    ([Group([0, 1, -1], 20)], "names plane -1 and there are 3"),
    ([Group([], 20), Group([0, 1, 2], 20)], "group 0 has 0 planes"),
    ([Group([0, 1, 2], 0)], "rmse of 0"),
    ([Group([0, 1, 2], float("nan"))], "rmse of"),
    ([Group([0, 1, 2], 65536)], "at most 65535"),
    ([Group([0], 20, predicted_by=[Group([1, 2], 20)]), Group([1, 2], 20)],
     "does not come before"),
])
def test_a_node_refuses_groups(groups, reason):
    with pytest.raises(ValueError, match=reason):
        Wavelet(64, 3, groups, "uint16")


@pytest.mark.parametrize("dtype,nodata,reason", [
    ("float32", None, "takes uint16 or int16 samples, not float32"),
    ("uint16", -1, "nodata does not fit the dtype"),
    ("int16", 40000, "nodata does not fit the dtype"),
])
def test_a_node_refuses_a_type_or_its_sample_without_data(dtype, nodata, reason):
    with pytest.raises(ValueError, match=reason):
        Wavelet(64, 1, [Group([0], 20)], dtype, nodata)


@pytest.mark.parametrize("width", [0, 1 << 21])
def test_a_node_refuses_a_width(width):
    with pytest.raises(ValueError, match="a row has 1 to"):
        Wavelet(width, 1, [Group([0], 20)], "uint16")


def test_a_node_takes_the_longest_row():
    Wavelet(1 << 20, 1, [Group([0], 20)], "uint16")


@pytest.mark.parametrize("width,planes,name", [
    (64.5, 1, "width"),
    (64.0, 1, "width"),
    ("64", 1, "width"),
    (True, 1, "width"),
    (64, 1.5, "planes"),
])
def test_a_node_refuses_a_shape_that_is_not_whole(width, planes, name):
    with pytest.raises(TypeError, match=f"{name} must be a whole number"):
        Wavelet(width, planes, [Group([0], 20)], "uint16")


def test_a_node_names_a_number_that_c_cannot_hold():
    with pytest.raises(ValueError, match="^planes must be from 0 to 2147483647, got "):
        Wavelet(64, 2**64, [Group([0], 20)], "uint16")
    with pytest.raises(ValueError, match="^rmse does not fit a float64$"):
        Wavelet(64, 1, [Group([0], 10**400)], "uint16")


def test_a_node_takes_the_integers_of_numpy():
    Wavelet(np.int64(64), np.uint8(1), [Group([np.int8(0)], 20)], "uint16")


def test_a_decoder_takes_the_integers_of_numpy():
    frame = _write(_l2a()[:8], [Group([plane], 20) for plane in range(8)])
    last = _read(frame, WaveletDecoder([7]))
    for kind in (np.int8, np.uint8, np.int64):
        assert np.array_equal(_read(frame, WaveletDecoder([kind(7)])), last)


@pytest.mark.parametrize("call, name", [
    (Group, "planes"), (Wavelet.__init__, "width"), (Wavelet.__init__, "planes"),
    (WaveletDecoder.__init__, "groups"),
])
def test_the_hints_take_the_integers_of_numpy(call, name):
    assert "int | numpy.integer" in str(typing.get_type_hints(call)[name])


def test_a_decoder_refuses_a_group_that_no_frame_has():
    with pytest.raises(ValueError, match="no group 8"):
        WaveletDecoder([8])
    with pytest.raises(TypeError, match="^group must be a whole number$"):
        WaveletDecoder([1.0])


@pytest.mark.parametrize("raster,checksum,reason", [
    (np.ones((2, 40), np.uint16), None, "disable ContentChecksum"),
    (np.ones((2, 40), np.uint8), _DISABLE, "takes samples of 2 bytes, not 1"),
    (np.ones((3, 40), np.uint16), _DISABLE, "not 2 planes of rows of 40"),
])
def test_a_node_refuses_a_stream(raster, checksum, reason):
    c = zl.Compressor()
    node = Wavelet(40, 2, [Group([0, 1], 20)], "uint16")
    c.select_starting_graph(node(c, zl.graphs.Store()))
    cc = zl.CCtx()
    cc.ref_compressor(c)
    cc.set_parameter(zl.CParam.FormatVersion, 27)
    if checksum is not None:
        cc.set_parameter(zl.CParam.ContentChecksum, checksum)
    with pytest.raises(Exception, match=reason):
        cc.compress([zl.Input(zl.Type.Numeric, raster.reshape(-1))])


def test_a_damaged_frame_is_refused_or_read():
    raster = _l2a()[:, :36, :48]
    frame = bytearray(_write(raster, _l2a_groups()))
    rng = np.random.default_rng(1)
    refused = 0
    for _ in range(300):
        bad = bytearray(frame)
        for at in rng.integers(8, len(bad), 1 + int(rng.integers(3))):
            bad[at] ^= 1 << int(rng.integers(8))
        try:
            back = geozl.decompress(bytes(bad), verify=False,
                                    max_output_size=raster.nbytes)
        except (geozl.GeoZLError, ValueError):
            refused += 1
        else:
            assert back.size <= raster.nbytes
    assert refused > 150
