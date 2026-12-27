import gc
import weakref

import numpy as np
import pytest

zl = pytest.importorskip("openzl.ext")
geozl = pytest.importorskip("geozl")

# Each node carries its own successor branch.
_NODES = [
    ("planar", lambda: geozl.lossless.Planar(8)),
    ("planar_zigzag_pfor", lambda: geozl.lossless.PlanarZigzagPfor(8)),
    ("delta_w", lambda: geozl.lossless.DeltaW(8)),
    ("med", lambda: geozl.lossless.Med(8)),
    ("wp_static", lambda: geozl.lossless.WpStatic(8)),
    ("deinterleave", lambda: geozl.lossless.Deinterleave()),
    ("quant_linear",
     lambda: geozl.lossy.QuantLinear("LINEAR:MAX_ERROR=0.5", np.float32)),
    ("quant_log", lambda: geozl.lossy.QuantLog("LOG:MAX_ERROR=1%", np.float32)),
    ("quant_sqrt",
     lambda: geozl.lossy.QuantSqrt("SQRT:MAX_ERROR=0.5N,A=4,B=1", np.float32)),
]
_MAKERS = [m for _, m in _NODES]
_IDS = [n for n, _ in _NODES]


def _frame(node, arr):
    c = zl.Compressor()
    c.select_starting_graph(node(c, zl.graphs.Compress()(c)))
    cc = zl.CCtx()
    cc.ref_compressor(c)
    cc.set_parameter(zl.CParam.FormatVersion, zl.MAX_FORMAT_VERSION)
    flat = np.ascontiguousarray(arr).reshape(-1)
    return bytes(cc.compress([zl.Input(zl.Type.Numeric, flat)]))


@pytest.mark.parametrize("make", _MAKERS, ids=_IDS)
def test_accepts_an_unbound_successor(make):
    # zl.graphs.Compress() has no compressor yet, so the node has to
    # parameterize it instead of assuming a GraphID
    c = zl.Compressor()
    assert isinstance(make()(c, zl.graphs.Compress()), zl.GraphID)


@pytest.mark.parametrize("make", _MAKERS, ids=_IDS)
def test_accepts_a_bound_successor(make):
    c = zl.Compressor()
    assert isinstance(make()(c, zl.graphs.Compress()(c)), zl.GraphID)


@pytest.mark.parametrize("width", [0, 9999],
                         ids=["zero means one row", "wider than the tile"])
def test_a_width_that_cannot_tile_folds_to_one_row(width):
    # both fold to "one row of n" rather than raising, and the round trip still
    # has to come back exact
    arr = np.arange(32, dtype=np.uint16)
    d = zl.DCtx()
    geozl.register_decoders(d)
    frame = _frame(geozl.lossless.Planar(width), arr)
    out = d.decompress(frame)[0].content.as_nparray()
    assert np.array_equal(out.view(arr.dtype), arr)


@pytest.mark.parametrize("dtype,component", [
    (np.complex64, np.float32),
    (np.complex128, np.float64),
])
def test_component_dtype_gives_the_real_component(dtype, component):
    assert geozl.lossless.component_dtype(dtype) == np.dtype(component)


def test_component_dtype_refuses_anything_but_complex():
    with pytest.raises(KeyError):
        geozl.lossless.component_dtype(np.uint16)


def test_no_decoder_sits_in_both_families():
    assert not set(geozl.lossless._DECODERS) & set(geozl.lossy._DECODERS)


def test_register_decoders_covers_both_families():
    seen = []

    class Spy(zl.DCtx):
        def register_custom_decoder(self, dec):
            seen.append(type(dec).__name__)
            return super().register_custom_decoder(dec)

    geozl.register_decoders(Spy())
    assert seen == [d.__name__ for d in geozl.lossless._DECODERS
                    + geozl.lossy._DECODERS]
    assert len(set(seen)) == len(seen)


def test_registered_decoders_outlive_a_context_that_drops_them():
    """A context still points at a decoder that it dropped, so none may die."""
    class Full:
        def register_custom_decoder(self, decoder):
            seen.append(weakref.ref(decoder))

    seen = []
    geozl.register_decoders(Full())
    gc.collect()
    assert seen and all(ref() is not None for ref in seen)


def test_an_empty_stream_declares_one_row():
    from geozl._codec import row_width_declared
    assert row_width_declared(8, 0) == 1
    assert row_width_declared(8, 16) == 8
    assert row_width_declared(0, 16) == 16
