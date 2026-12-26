"""Every codec is written twice, as encode_X_binding.c and in Python, and both
sides pack the same wire format. This is the guard that they agree. A frame from
one side reads on the other, byte for byte on a lossy frame.
"""
import inspect

import numpy as np
import pytest

zl = pytest.importorskip("openzl.ext")
geozl = pytest.importorskip("geozl")

from geozl import _2d  # noqa: E402  after importorskip, on purpose

try:
    _2d._load_lib_full()
except OSError:  # pragma: no cover - depends on how the build was configured
    pytest.skip("libgeozl not built, rebuild with FULL=ON",
                allow_module_level=True)

_W = 32
_B = 4

_PREDICTORS = [
    ("planar", geozl.lossless.Planar),
    ("delta_w", geozl.lossless.DeltaW),
    ("delta_n", geozl.lossless.DeltaN),
    ("med", geozl.lossless.Med),
    ("average", geozl.lossless.Average),
    ("wp_static", geozl.lossless.WpStatic),
]

# delta_w only reads to its left, so it carries no plane count on either side.
_STACKED = [(p, n) for p, n in _PREDICTORS if p != "delta_w"]

_DTYPES = ["int16", "uint16", "int32", "uint32", "int8", "uint8"]


def _tile(dtype="int16", shape=(_W, _W)):
    rng = np.random.default_rng(0)
    y, x = np.indices(shape)
    return ((x * 3 + y * 5) % 100 + rng.integers(0, 4, shape)).astype(dtype)


def _cube(dtype="int16"):
    return np.stack([_tile(dtype) + b for b in range(_B)]).astype(dtype)


def _method(predictor, dtype):
    # transpose wants 2 to 8 bytes per element
    tail = "zigzag>entropy" if np.dtype(dtype).itemsize == 1 \
        else "zigzag>transpose>entropy"
    return f"{predictor}>{tail}"


def _frame_from_c(arr, method, **kw):
    return geozl.compress(arr, graph=geozl.graph(arr, method=method, **kw))


def _read_with_python_decoders(frame):
    d = zl.DCtx()
    geozl.register_decoders(d)
    return d.decompress(frame)[0].content.as_nparray()


def _frame_from_python_node(node, arr):
    c = zl.Compressor()
    c.select_starting_graph(node(c, zl.graphs.Compress()(c)))
    cc = zl.CCtx()
    cc.ref_compressor(c)
    cc.set_parameter(zl.CParam.FormatVersion, zl.MAX_FORMAT_VERSION)
    return bytes(cc.compress(
        [zl.Input(zl.Type.Numeric, np.ascontiguousarray(arr).reshape(-1))]))


@pytest.mark.parametrize("dtype", _DTYPES)
@pytest.mark.parametrize("predictor,node", _PREDICTORS,
                         ids=[p for p, _ in _PREDICTORS])
def test_a_c_frame_reads_in_the_python_decoders(predictor, node, dtype):
    arr = _tile(dtype)
    frame = _frame_from_c(arr, _method(predictor, dtype))
    out = _read_with_python_decoders(frame).view(arr.dtype)
    assert np.array_equal(out.reshape(arr.shape), arr)


@pytest.mark.parametrize("dtype", _DTYPES)
@pytest.mark.parametrize("predictor,node", _PREDICTORS,
                         ids=[p for p, _ in _PREDICTORS])
def test_a_python_frame_reads_in_the_c_decoders(predictor, node, dtype):
    arr = _tile(dtype)
    frame = _frame_from_python_node(node(_W), arr)
    out = geozl.decompress(frame).view(dtype).reshape(-1, _W)
    assert np.array_equal(out, arr)


@pytest.mark.parametrize("predictor,node", _STACKED,
                         ids=[p for p, _ in _STACKED])
def test_a_stacked_c_frame_reads_in_the_python_decoders(predictor, node):
    arr = _cube()
    frame = _frame_from_c(arr, _method(predictor, "int16"))
    out = _read_with_python_decoders(frame).view(arr.dtype)
    assert np.array_equal(out.reshape(arr.shape), arr)


@pytest.mark.parametrize("predictor,node", _STACKED,
                         ids=[p for p, _ in _STACKED])
def test_a_stacked_python_frame_reads_in_the_c_decoders(predictor, node):
    arr = _cube()
    frame = _frame_from_python_node(node(_W, planes=_B), arr)
    out = geozl.decompress(frame).view(arr.dtype)
    assert np.array_equal(out.reshape(arr.shape), arr)


@pytest.mark.parametrize("predictor,decoder", [
    ("planar", geozl.lossless.PlanarDecoder),
    ("med", geozl.lossless.MedDecoder)], ids=["planar", "med"])
def test_a_recipe_frame_needs_only_its_predictor(predictor, decoder):
    """Only the predictor needs a GeoZL decoder."""
    fired = []

    class Spy(decoder):
        def decode(self, state):
            fired.append(1)
            super().decode(state)

    arr = _tile("uint16")
    frame = _frame_from_c(arr, f"{predictor}>zigzag>entropy")
    d = zl.DCtx()
    d.register_custom_decoder(Spy())
    out = d.decompress(frame)[0].content.as_nparray().view(arr.dtype)
    assert fired
    assert np.array_equal(out.reshape(arr.shape), arr)


@pytest.mark.parametrize("planes", [1, _B], ids=["single", "stacked"])
@pytest.mark.parametrize("node", [geozl.lossless.Planar, geozl.lossless.Med],
                         ids=["planar", "med"])
def test_a_python_zigzag_entropy_graph_reads_in_the_c_decoders(node, planes):
    arr = _tile("uint16") if planes == 1 else _cube("uint16")
    c = zl.Compressor()
    tail = zl.nodes.Zigzag()(c, zl.graphs.Entropy()(c))
    c.select_starting_graph(node(_W, planes=planes)(c, tail))
    cc = zl.CCtx()
    cc.ref_compressor(c)
    cc.set_parameter(zl.CParam.FormatVersion, zl.MAX_FORMAT_VERSION)
    frame = bytes(cc.compress([zl.Input(zl.Type.Numeric, arr.reshape(-1))]))
    out = geozl.decompress(frame).view(arr.dtype)
    assert np.array_equal(out.reshape(arr.shape), arr)


@pytest.mark.parametrize("predictor,node", _STACKED,
                         ids=[p for p, _ in _STACKED])
def test_planes_change_the_python_frame(predictor, node):
    arr = _cube()
    assert (_frame_from_python_node(node(_W, planes=_B), arr)
            != _frame_from_python_node(node(_W), arr))


# pfor is a terminal, so test it separately from the predictors above.
_PFOR_DTYPES = ["int8", "uint8", "int16", "uint16", "int32", "uint32",
                "int64", "uint64"]


@pytest.mark.parametrize("dtype", _PFOR_DTYPES)
@pytest.mark.parametrize("shape", [(_W, _W), (1, 129), (13, 17)],
                         ids=["square", "tail", "ragged"])
def test_a_c_pfor_frame_reads_in_the_python_decoders(dtype, shape):
    arr = _tile(dtype, shape)
    frame = _frame_from_c(arr, "planar>zigzag>pfor", width=shape[1])
    out = _read_with_python_decoders(frame).view(arr.dtype)
    assert np.array_equal(out.reshape(arr.shape), arr)


def test_the_high_level_planar_pfor_recipe_uses_the_fused_codec():
    fired = []

    class Spy(geozl.lossless.PlanarZigzagPforDecoder):
        def decode(self, state):
            fired.append(1)
            super().decode(state)

    arr = _tile("uint16")
    frame = _frame_from_c(arr, "planar>zigzag>pfor")
    d = zl.DCtx()
    d.register_custom_decoder(Spy())
    out = d.decompress(frame)[0].content.as_nparray().view(arr.dtype)
    assert fired
    assert np.array_equal(out.reshape(arr.shape), arr)


def _pfor_frame_from_python(arr, predictor=None):
    c = zl.Compressor()
    graph = geozl.lossless.Pfor()(c, zl.graphs.Store())
    if predictor is not None:
        graph = predictor(c, zl.nodes.Zigzag()(c, graph))
    c.select_starting_graph(graph)
    cc = zl.CCtx()
    cc.ref_compressor(c)
    cc.set_parameter(zl.CParam.FormatVersion, zl.MAX_FORMAT_VERSION)
    return bytes(cc.compress(
        [zl.Input(zl.Type.Numeric, np.ascontiguousarray(arr).reshape(-1))]))


@pytest.mark.parametrize("dtype", _PFOR_DTYPES)
def test_a_python_pfor_frame_reads_in_the_c_decoders(dtype):
    arr = _tile(dtype)
    out = geozl.decompress(_pfor_frame_from_python(arr))
    assert np.array_equal(out.view(dtype).reshape(-1, _W), arr)


@pytest.mark.parametrize("dtype", _PFOR_DTYPES)
@pytest.mark.parametrize("shape", [(_W, _W), (1, 129), (13, 17), (_B, _W, _W)],
                         ids=["square", "tail", "ragged", "stacked"])
def test_a_python_planar_zigzag_pfor_graph_reads_in_the_c_decoders(dtype,
                                                                   shape):
    arr = _tile(dtype, shape) if len(shape) == 2 else _cube(dtype)
    planes = 1 if arr.ndim == 2 else _B
    node = geozl.lossless.Planar(shape[-1], planes=planes)
    out = geozl.decompress(_pfor_frame_from_python(arr, node))
    assert np.array_equal(out.view(dtype).reshape(shape), arr)


def test_pfor_can_regenerate_an_intermediate_larger_than_the_final_output():
    # Bitunpack expands each input byte to eight numeric elements before PFOR.
    # On decode PFOR therefore recreates 2400 bytes on the way to a 300-byte
    # final stream. Intermediate streams are not bounded by the frame output.
    src = bytes(300)
    c = zl.Compressor()
    tail = geozl.lossless.Pfor()(c, zl.graphs.Store())
    graph = zl.nodes.Bitunpack(1)(c, tail)
    c.select_starting_graph(graph)
    cc = zl.CCtx()
    cc.ref_compressor(c)
    cc.set_parameter(zl.CParam.FormatVersion, zl.MAX_FORMAT_VERSION)
    frame = bytes(cc.compress([zl.Input(zl.Type.Serial, src)]))

    assert geozl.decompress(frame).tobytes() == src


@pytest.mark.parametrize("n", [1, 255, 256, 257, 512, 4096])
def test_pfor_decodes_a_tile_that_packs_to_the_minimum(n):
    """The allocation guard accepts the minimum two-byte block encoding."""
    arr = np.zeros(n, dtype="uint16")
    frame = geozl.compress(arr, graph=geozl.graph(arr, "id>pfor", width=n))
    assert geozl.decompress(frame).view("uint16").tobytes() == arr.tobytes()


def test_c_and_python_pfor_bindings_write_the_same_bytes():
    for dtype in ("uint8", "uint16", "uint32", "uint64"):
        arr = _tile(dtype).reshape(-1)
        frame = _frame_from_c(arr, "id>pfor", width=arr.size)
        assert geozl.lossless.pfor_encode(arr) in frame


def test_delta_w_takes_no_plane_count():
    """The codec header carries no plane count, so the node has no parameter."""
    assert list(inspect.signature(geozl.lossless.DeltaW).parameters) == ["width"]
    with pytest.raises(TypeError):
        geozl.lossless.DeltaW(_W, planes=_B)


@pytest.mark.parametrize("error", [
    "LINEAR:MAX_ERROR=2",
    "LINEAR:MAX_ERROR=0.5",
    "LOG:MAX_ERROR=1%",
    "SQRT:MAX_ERROR=2N",
])
def test_both_decoders_return_the_same_bytes_on_a_lossy_frame(error):
    """The quantiser runs on encode, so a decoder that reconstructs differently
    read the header differently. A tolerance would hide it."""
    # SQRT fits its curve from the raster, which needs a few hundred blocks
    w = 256
    rng = np.random.default_rng(1)
    n = w * w
    arr = (10.0 ** np.linspace(-3, 4, n) * rng.uniform(0.9, 1.1, n)
           ).reshape(w, w).astype(np.float32)
    frame = _frame_from_c(arr, "planar>zigzag>transpose>entropy", error=error)
    from_c = geozl.decompress(frame).view(np.float32).reshape(w, w)
    from_py = _read_with_python_decoders(frame).view(np.float32)
    assert np.array_equal(from_py.reshape(from_c.shape).view(np.uint32),
                          from_c.view(np.uint32))


@pytest.mark.parametrize("dtype,hole", [
    ("int32", -9999),
    ("int64", 2 ** 53 + 1),
    ("uint64", 2 ** 64 - 1),
    ("float32", np.nan),
])
def test_the_nodata_header_reads_in_both_directions(dtype, hole):
    arr = _tile("int32").astype(dtype)
    arr[4:12, 6:20] = np.array(hole).astype(dtype)
    kw = {} if dtype == "float32" else {"nodata": hole}
    frame = _frame_from_c(arr, "planar>zigzag>transpose>entropy", **kw)

    from_c = geozl.decompress(frame).view(np.dtype(dtype)).reshape(_W, _W)
    from_py = _read_with_python_decoders(frame).view(np.dtype(dtype))
    assert np.array_equal(from_py.reshape(arr.shape).view(f"u{arr.itemsize}"),
                          from_c.view(f"u{arr.itemsize}"))


def _guard_tile(dtype, hole, lo, hi):
    arr = np.random.default_rng(3).uniform(lo, hi, (_W, _W)).astype(dtype)
    arr[4:12, 6:20] = np.array(hole).astype(dtype)
    return arr


def _no_sample_on(out, arr, hole):
    s = np.array(hole, dtype=arr.dtype).view(f"u{arr.itemsize}")
    is_hole = arr.view(f"u{arr.itemsize}") == s
    got = out.reshape(arr.shape).view(f"u{arr.itemsize}")
    return (got[is_hole] == s).all() and not (got[~is_hole] == s).any()


@pytest.mark.parametrize("dtype,hole,error,lo,hi", [
    ("uint16", 0, "LINEAR:MAX_ERROR=5", 1, 12),
    ("int16", 0, "LINEAR:MAX_ERROR=5", -50, 50),
    ("float32", 0.0, "LINEAR:MAX_ERROR=0.5", -0.4, 0.4),
    ("float64", -9999.0, "LINEAR:MAX_ERROR=1", -10001, -9997),
])
def test_the_guarded_nodata_reads_in_both_directions(dtype, hole, error, lo, hi):
    arr = _guard_tile(dtype, hole, lo, hi)
    valid = arr[arr.view(f"u{arr.itemsize}")
                != np.array(hole, dtype=dtype).view(f"u{arr.itemsize}")]
    g = geozl.graph(valid, "planar>zigzag>transpose>entropy", width=_W,
                    planes=1, error=error, nodata=hole)
    frame = geozl.compress(arr, graph=g)

    from_c = geozl.decompress(frame).view(np.dtype(dtype)).reshape(_W, _W)
    from_py = _read_with_python_decoders(frame).view(np.dtype(dtype))
    assert np.array_equal(from_py.reshape(arr.shape).view(f"u{arr.itemsize}"),
                          from_c.view(f"u{arr.itemsize}"))
    assert _no_sample_on(from_c, arr, hole)


def test_a_python_guarded_nodata_frame_reads_in_c():
    arr = _guard_tile("uint16", 0, 1, 12)
    c = zl.Compressor()
    backend = zl.graphs.Compress()(c)
    q = geozl.lossy.QuantLinear("LINEAR:MAX_ERROR=5", np.uint16)(c, backend)
    node = geozl.lossless.Nodata(_W, value=0, dtype=np.uint16)
    c.select_starting_graph(node(c, q, backend))
    cc = zl.CCtx()
    cc.ref_compressor(c)
    cc.set_parameter(zl.CParam.FormatVersion, zl.MAX_FORMAT_VERSION)
    cc.set_parameter(zl.CParam.ContentChecksum, 2)  # disable, lossy
    frame = bytes(cc.compress(
        [zl.Input(zl.Type.Numeric, np.ascontiguousarray(arr).reshape(-1))]))

    from_c = geozl.decompress(frame).view(np.uint16)
    from_py = _read_with_python_decoders(frame).view(np.uint16)
    assert np.array_equal(from_c, from_py)
    assert _no_sample_on(from_c, arr, 0)
    assert (np.abs(from_c.astype(int) - arr.reshape(-1).astype(int)) <= 5).all()
