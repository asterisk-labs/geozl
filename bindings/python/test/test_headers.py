import struct

import numpy as np
import pytest

zl = pytest.importorskip("openzl.ext")
geozl = pytest.importorskip("geozl")

_DISABLE = 2  # ZL_TernaryParam_disable

# The Python decoders need only the kernels. geozl.decompress needs libgeozl,
# which a FULL=OFF build does not produce.
try:
    from geozl import _2d

    _2d._load_lib_full()
    _FULL = True
except OSError:  # pragma: no cover - depends on how the build was configured
    _FULL = False

def _frame(node, arr):
    c = zl.Compressor()
    c.select_starting_graph(node(c, zl.graphs.Compress()(c)))
    cc = zl.CCtx()
    cc.ref_compressor(c)
    cc.set_parameter(zl.CParam.FormatVersion, zl.MAX_FORMAT_VERSION)
    cc.set_parameter(zl.CParam.ContentChecksum, _DISABLE)
    cc.set_parameter(zl.CParam.CompressedChecksum, _DISABLE)
    flat = np.ascontiguousarray(arr).reshape(-1)
    return bytes(cc.compress([zl.Input(zl.Type.Numeric, flat)]))


def _decode(frame):
    d = zl.DCtx()
    d.set_parameter(zl.DParam.CheckCompressedChecksum, _DISABLE)
    d.set_parameter(zl.DParam.CheckContentChecksum, _DISABLE)
    geozl.register_decoders(d)
    return d.decompress(frame)


def _forge(build, anchor, offset, replacement, tries=64):
    """Rewrite part of a codec header in a real frame.

    anchor is a byte pattern from the header that has to appear exactly once,
    since corrupting the wrong copy would test nothing. offset is where the
    replacement goes relative to it. The payload moves with the tile, so a
    collision on one tile is gone on the next and build(i) just varies it.
    """
    for i in range(tries):
        frame = bytearray(build(i))
        at = frame.find(anchor)
        if at < 0 or frame.find(anchor, at + 1) >= 0:
            continue
        start = at + offset
        frame[start:start + len(replacement)] = replacement
        return bytes(frame)
    pytest.fail(f"no unique anchor for {anchor!r} in {tries} tiles")


def test_predictor_rejects_a_width_that_does_not_tile():
    # 200 samples cannot be laid out 7 wide
    with pytest.raises(Exception, match="does not tile"):
        _frame(geozl.lossless.Planar(7), np.arange(200, dtype=np.uint16))


def test_predictor_decoder_rejects_a_forged_row_width():
    # the header is one uint32 row width, and 7 does not tile 200, so the
    # decoder has to refuse what the encoder would never have written
    def build(i):
        return _frame(geozl.lossless.Planar(200),
                      np.arange(200, dtype=np.uint16) + i)

    frame = _forge(build, struct.pack("<I", 200), 0, struct.pack("<I", 7))
    with pytest.raises(Exception, match="bad row width"):
        _decode(frame)


@pytest.mark.parametrize("forged", [0, 7, 257, 10 ** 9, 2 ** 32 - 1],
                         ids=["zero", "does not tile", "one past", "huge",
                              "uint32 max"])
def test_the_row_width_guard_refuses_everything_an_encoder_would_not_write(
        forged):
    """At the kernel rather than through a forged frame. The anchor trick needs
    the width to appear once in the bytes, and a partial width leaves predicted
    residuals full of zeros, so every candidate collides."""
    from geozl._ffi import _ptr, lib

    n, width = 256, 16
    src = np.random.default_rng(0).integers(0, 60000, n).astype(np.uint16)
    enc = np.empty(n, np.uint16)
    assert lib.planar_encode(_ptr(enc), _ptr(src), width, n, 2) == 0

    out = np.empty(n, np.uint16)
    assert lib.planar_decode(_ptr(out), _ptr(enc), width, n, 2) == 0
    assert np.array_equal(out, src)
    assert lib.planar_decode(_ptr(out), _ptr(enc), forged, n, 2) != 0


def test_wp_static_rejects_a_width_that_does_not_tile():
    with pytest.raises(Exception, match="does not tile"):
        _frame(geozl.lossless.WpStatic(7), np.arange(200, dtype=np.uint16))


def _wp_build(i):
    # two rows keep the trainer on its planar default, so the coefficients stay
    # a known anchor and the rest of the header sits at a fixed offset from them
    arr = np.tile(np.arange(1, 101, dtype=np.uint16), (2, 1)) + i
    return _frame(geozl.lossless.WpStatic(100), arr)


# the header is <IB4h: row width, shift, then the four coefficients
_WP_COEFFS = struct.pack("<4h", 1, -1, 0, 0)


def test_wp_static_decoder_rejects_a_forged_row_width():
    frame = _forge(_wp_build, _WP_COEFFS, -5, struct.pack("<I", 7))
    with pytest.raises(Exception, match="bad row width"):
        _decode(frame)


def test_wp_static_decoder_rejects_a_shift_past_the_accumulator():
    frame = _forge(_wp_build, _WP_COEFFS, -1, bytes([200]))
    with pytest.raises(Exception, match="shift"):
        _decode(frame)


def test_the_dtype_width_table_matches_the_one_in_c():
    """A quant header carries a dtype code and the decoder sizes its output
    against this table. The same one is written out in quant_linear_dtype.h,
    quant_log_dtype.h and quant_sqrt_dtype.h, none of them reachable from here,
    so the literal is what anchors the four copies together."""
    from geozl._dtype import dtype_width
    assert [dtype_width(c) for c in range(11)] == [1, 2, 4, 8, 1, 2, 4, 8,
                                                   2, 4, 8]
    assert dtype_width(11) is None
    assert dtype_width(255) is None


def _codec_header(decoder_cls, frame):
    """The header bytes the encoder wrote, read back through its own decoder.
    A step copied from the resolver here would rot into a test that forges the
    payload instead."""
    seen = []

    class Spy(decoder_cls):
        def decode(self, state):
            seen.append(bytes(state.codec_header))
            super().decode(state)

    d = zl.DCtx()
    d.set_parameter(zl.DParam.CheckCompressedChecksum, _DISABLE)
    d.set_parameter(zl.DParam.CheckContentChecksum, _DISABLE)
    d.register_custom_decoder(Spy())
    d.decompress(frame)
    return seen[0]


# uint16 keeps every curve off the raster, so one recipe writes one header.
_QUANTIZERS = [
    ("quant_linear",
     lambda: geozl.lossy.QuantLinear("LINEAR:MAX_ERROR=0.5", np.uint16),
     geozl.lossy.QuantLinearDecoder),
    ("quant_log",
     lambda: geozl.lossy.QuantLog("LOG:MAX_ERROR=5%", np.uint16),
     geozl.lossy.QuantLogDecoder),
    ("quant_sqrt",
     lambda: geozl.lossy.QuantSqrt("SQRT:MAX_ERROR=0.5N,A=100,B=1", np.uint16),
     geozl.lossy.QuantSqrtDecoder),
]
_QUANT_ARGS = [(m, d) for _, m, d in _QUANTIZERS]
_QUANT_IDS = [n for n, _, _ in _QUANTIZERS]


def _quant_build(make):
    def build(i):
        return _frame(make(), np.arange(256, dtype=np.uint16) + i)

    return build


@pytest.mark.parametrize("make,decoder", _QUANT_ARGS, ids=_QUANT_IDS)
def test_quantizer_decoder_rejects_a_dtype_of_another_width(make, decoder):
    # float64 over a two byte stream, the one fault that reaches past the end
    # of the output the decoder sized
    build = _quant_build(make)
    frame = _forge(build, _codec_header(decoder, build(0)), 0, bytes([10]))
    with pytest.raises(Exception, match="bad dtype"):
        _decode(frame)


@pytest.mark.parametrize("make,decoder", _QUANT_ARGS, ids=_QUANT_IDS)
def test_quantizer_decoder_rejects_an_unknown_flag(make, decoder):
    build = _quant_build(make)
    header = _codec_header(decoder, build(0))
    frame = _forge(build, header, 1, bytes([header[1] | 0x80]))
    with pytest.raises(Exception, match="refused this codec header"):
        _decode(frame)


@pytest.mark.parametrize("make,decoder", _QUANT_ARGS, ids=_QUANT_IDS)
def test_quantizer_decoder_rejects_a_step_of_zero(make, decoder):
    # every index folds onto one level unless the kernel refuses
    build = _quant_build(make)
    frame = _forge(build, _codec_header(decoder, build(0)), 2,
                   struct.pack("<d", 0.0))
    with pytest.raises(Exception, match="refused this codec header"):
        _decode(frame)


def test_quant_sqrt_decoder_rejects_a_negative_offset():
    # the curve anchor, which the other two headers do not carry
    make, decoder = _QUANT_ARGS[2]
    build = _quant_build(make)
    frame = _forge(build, _codec_header(decoder, build(0)), 10,
                   struct.pack("<d", -1.0))
    with pytest.raises(Exception, match="refused this codec header"):
        _decode(frame)


# Sentinel, neighbour above, neighbour below and other signed zero.
_S = 0x1234
_GUARDED = struct.pack("<4H", _S, _S + 1, _S - 1, _S)


def _guarded_build(i):
    arr = (np.arange(256, dtype=np.uint16) * 7 + i) % 64 + (_S - 32)
    arr[::9] = _S
    node = geozl.lossless.Nodata(16, value=_S, dtype=np.uint16)
    return _frame(lambda c, g: node(c, g, g), arr)


def test_guarded_nodata_header_is_what_the_test_forges():
    from geozl.lossless.nodata import NodataDecoder
    assert _codec_header(NodataDecoder, _guarded_build(0)) == _GUARDED


@pytest.mark.parametrize("offset", [2, 4], ids=["above", "below"])
def test_guarded_nodata_refuses_a_neighbour_equal_to_the_sentinel(offset):
    frame = _forge(_guarded_build, _GUARDED, offset, struct.pack("<H", _S))
    with pytest.raises(Exception, match="never writes"):
        _decode(frame)


@pytest.mark.skipif(not _FULL, reason="libgeozl not built, rebuild with FULL=ON")
@pytest.mark.parametrize("offset", [2, 4], ids=["above", "below"])
def test_the_c_reader_refuses_that_frame_too(offset):
    frame = _forge(_guarded_build, _GUARDED, offset, struct.pack("<H", _S))
    with pytest.raises(RuntimeError, match="(?s)Corruption.*geozl.lossless.nodata"):
        geozl.decompress(frame, verify=False)


def _delta_w_with_a_plane_count():
    from geozl._codec import spatial_predictor

    node, _ = spatial_predictor(0x72D701, "geozl.lossless.delta_w",
                                "delta_w_encode", "delta_w_decode", "")
    return _frame(node(8, planes=2), np.arange(64, dtype=np.uint16))


def test_delta_w_decoder_rejects_a_header_with_a_plane_count():
    with pytest.raises(Exception, match="bad codec header"):
        _decode(_delta_w_with_a_plane_count())


@pytest.mark.skipif(not _FULL, reason="libgeozl not built, rebuild with FULL=ON")
def test_the_c_reader_rejects_a_delta_w_plane_count_too():
    with pytest.raises(RuntimeError, match="(?s)Corruption.*geozl.lossless.delta_w"):
        geozl.decompress(_delta_w_with_a_plane_count(), verify=False)


def _forged_lanes(dtype, n, n0, width1, header=b""):
    """Deinterleave's frame with lanes or a header its encoder never writes."""
    from geozl.lossless.deinterleave import _desc

    class Forged(zl.CustomEncoder):
        def multi_input_description(self):
            return _desc

        def encode(self, state):
            if header:
                state.send_codec_header(header)
            inp = state.inputs[0]
            src = inp.content.as_nparray().view(np.uint8)
            cut = n0 * inp.elt_width
            lanes = ((n0, inp.elt_width, src[:cut]),
                     ((src.size - cut) // width1, width1, src[cut:]))
            for i, (count, width, part) in enumerate(lanes):
                out = state.create_output(i, count, width)
                out.mut_content.as_nparray().view(np.uint8)[:] = \
                    part[:count * width]
                out.commit(count)

    def node(compressor, successor):
        return compressor.build_static_graph(
            compressor.register_custom_encoder(Forged()),
            [successor, successor], name="forged")

    return _frame(node, np.arange(n, dtype=dtype))


_LANES = [
    pytest.param(np.uint8, 4096, 2, 1, id="short then long"),
    pytest.param(np.uint8, 4096, 4094, 1, id="long then short"),
    pytest.param(np.uint32, 1024, 512, 2, id="two widths"),
]


@pytest.mark.parametrize("dtype,n,n0,width1", _LANES)
def test_deinterleave_decoder_rejects_lanes_the_encoder_never_writes(
        dtype, n, n0, width1):
    with pytest.raises(Exception, match="lanes differ"):
        _decode(_forged_lanes(dtype, n, n0, width1))


@pytest.mark.skipif(not _FULL, reason="libgeozl not built, rebuild with FULL=ON")
@pytest.mark.parametrize("dtype,n,n0,width1", _LANES)
def test_the_c_reader_rejects_those_lanes_too(dtype, n, n0, width1):
    with pytest.raises(RuntimeError, match="(?s)Corruption.*deinterleave"):
        geozl.decompress(_forged_lanes(dtype, n, n0, width1), verify=False)


def test_deinterleave_decoder_rejects_a_header():
    # the lanes are the encoder's own, only the header is extra
    frame = _forged_lanes(np.uint16, 1024, 512, 2, header=b"\x01")
    with pytest.raises(Exception, match="header where the encoder writes none"):
        _decode(frame)


@pytest.mark.skipif(not _FULL, reason="libgeozl not built, rebuild with FULL=ON")
def test_the_c_reader_rejects_that_header_too():
    frame = _forged_lanes(np.uint16, 1024, 512, 2, header=b"\x01")
    with pytest.raises(RuntimeError, match="header where the encoder writes none"):
        geozl.decompress(frame, verify=False)
