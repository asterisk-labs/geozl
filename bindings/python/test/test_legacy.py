"""Read frames of retired codecs and check their notices."""

import struct
import warnings

import numpy as np
import pytest

zl = pytest.importorskip("openzl.ext")
geozl = pytest.importorskip("geozl")

from geozl import _ffi  # noqa: E402  after importorskip, on purpose

try:
    _ffi._load_lib_full()
except OSError:  # pragma: no cover - depends on how the build was configured
    pytest.skip("libgeozl not built, rebuild with FULL=ON",
                allow_module_level=True)

CODECS = {"planar_zigzag": (0x72D70F, _ffi.lib.planar_encode),
          "med_zigzag": (0x72D711, _ffi.lib.med_encode)}


class _Encoder(zl.CustomEncoder):
    """Predict and zigzag in one codec, as the releases that wrote them did."""

    def __init__(self, codec, width, planes, header):
        super().__init__()
        ctid, self._predict = CODECS[codec]
        self._desc = zl.MultiInputCodecDescription(
            id=ctid, name=f"geozl.lossless.{codec}",
            input_types=[zl.Type.Numeric],
            singleton_output_types=[zl.Type.Numeric])
        self._width, self._planes, self._header = width, planes, header

    def multi_input_description(self):
        return self._desc

    def encode(self, state):
        samples = state.inputs[0].content.as_nparray()
        n, bits = samples.size, 8 * samples.itemsize
        out = state.create_output(0, n, samples.itemsize)
        residuals = out.mut_content.as_nparray()
        for plane, res in zip(samples.reshape(self._planes, -1),
                              residuals.reshape(self._planes, -1), strict=True):
            assert not self._predict(_ffi._ptr(res), _ffi._ptr(plane),
                                     self._width, plane.size, plane.itemsize)
        residuals[:] = (residuals << 1) ^ (0 - (residuals >> (bits - 1)))
        state.send_codec_header(self._header)
        out.commit(n)


def _frame(codec, tile, header=None):
    planes, _, width = tile.shape
    if header is None:
        header = struct.pack("<II", width, planes)[:4 if planes == 1 else 8]
    c = zl.Compressor()
    node = c.register_custom_encoder(_Encoder(codec, width, planes, header))
    c.select_starting_graph(c.build_static_graph(node, [zl.graphs.Zstd()(c)]))
    cc = zl.CCtx()
    cc.ref_compressor(c)
    cc.set_parameter(zl.CParam.FormatVersion, zl.MAX_FORMAT_VERSION)
    return bytes(cc.compress([zl.Input(zl.Type.Numeric, tile.reshape(-1))]))


def _tile(dtype, planes=1):
    top = np.iinfo(dtype).max
    walk = np.random.default_rng(7).integers(0, 9, (planes, 37, 53), np.uint64)
    tile = np.cumsum(walk, axis=-1, dtype=np.uint64).astype(dtype)
    tile[:, 5:9, 11:20] = top  # residuals that wrap
    return tile


def _low_level(frame):
    dctx = zl.DCtx()
    geozl.register_decoders(dctx)
    return dctx.decompress(frame)[0].content.as_nparray()


@pytest.mark.parametrize("read", [geozl.decompress, _low_level])
@pytest.mark.parametrize("planes", [1, 3])
@pytest.mark.parametrize("dtype", [np.uint8, np.uint16, np.uint32, np.uint64])
@pytest.mark.parametrize("codec", CODECS)
def test_reads_and_warns(codec, dtype, planes, read):
    tile = _tile(dtype, planes)
    frame = _frame(codec, tile)
    with pytest.warns(FutureWarning, match="GeoZL 1.0") as shown:
        out = read(frame)
    assert len(shown) == 1 and shown[0].filename == __file__
    np.testing.assert_array_equal(out.view(dtype).reshape(tile.shape), tile)


@pytest.mark.parametrize("codec", CODECS)
@pytest.mark.parametrize("header", [
    b"", struct.pack("<I", 0), struct.pack("<I", 7), struct.pack("<II", 53, 0),
    struct.pack("<II", 53, 2), struct.pack("<III", 53, 1, 0)])
def test_a_refused_header_leaves_no_notice(codec, header):
    tile = _tile(np.uint16)
    frame = _frame(codec, tile, header)
    with warnings.catch_warnings():
        warnings.simplefilter("error")
        with pytest.raises(geozl.GeoZLError):
            geozl.decompress(frame)
        geozl.decompress(geozl.compress(tile, geozl.graph(tile, "planar>zigzag>zstd")))


def test_no_recipe_writes_them():
    tile = _tile(np.uint16)
    for codec in CODECS:
        with pytest.raises(ValueError, match=codec):
            geozl.graph(tile, f"{codec}>zstd")
