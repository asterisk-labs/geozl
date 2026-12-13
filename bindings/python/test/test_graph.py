"""The graph handle. It exists so a compressor survives between tiles, so what
matters is that it does, and that the frames stay independent of each other.
"""
import copy
import pickle
from concurrent.futures import ThreadPoolExecutor

import numpy as np
import pytest

geozl = pytest.importorskip("geozl")

from geozl import _2d  # noqa: E402  after importorskip, on purpose

try:
    _2d._load_lib_full()
except OSError:  # pragma: no cover - depends on how the build was configured
    pytest.skip("libgeozl not built, rebuild with FULL=ON",
                allow_module_level=True)

GRAPH = "planar>zigzag>transpose>entropy"
GRAPH_1B = "planar>zigzag>entropy"
W = 32


def _tile(seed=0, shape=(W, W), dtype=np.int16):
    rng = np.random.default_rng(seed)
    y, x = np.indices(shape)
    return ((x * 3 + y * 5) % 400 + rng.integers(0, 40, shape)).astype(dtype)


def _back(frame, like):
    return geozl.decompress(frame).view(like.dtype).reshape(like.shape)


def test_a_graph_carries_what_it_was_built_with():
    arr = _tile()
    g = geozl.graph(arr, GRAPH)
    assert (g.method, g.width, g.dtype, g.itemsize) == (GRAPH, W, arr.dtype, 2)
    assert g.error is None


def test_a_graphs_dtype_is_read_only():
    g = geozl.graph(_tile(), GRAPH)
    with pytest.raises(AttributeError):
        g.dtype = np.dtype(np.uint16)


def test_one_graph_compresses_many_tiles():
    tiles = [_tile(seed) for seed in range(8)]
    g = geozl.graph(tiles[0], GRAPH)
    for t in tiles:
        assert np.array_equal(_back(geozl.compress(t, graph=g), t), t)


def test_frames_from_one_graph_are_independent_of_each_other():
    """The reason the graph exists is random access, so a frame has to decode
    without the ones written before it. If the context carried state across
    compressions the second frame would only read after the first."""
    a, b = _tile(1), _tile(2)
    g = geozl.graph(a, GRAPH)
    first = geozl.compress(a, graph=g)
    second = geozl.compress(b, graph=g)
    assert first == geozl.compress(a, graph=g)
    assert np.array_equal(_back(second, b), b)
    assert np.array_equal(_back(first, a), a)


def test_a_shared_graph_writes_what_a_fresh_one_would():
    """Byte for byte, or the graph is doing something a one-shot compress is
    not and the two paths have drifted."""
    for seed in range(4):
        t = _tile(seed)
        shared = geozl.graph(_tile(0), GRAPH)
        assert geozl.compress(t, graph=shared) == \
               geozl.compress(t, graph=geozl.graph(t, GRAPH))


@pytest.mark.parametrize("method, error, coeffs", [
    ("planar>zigzag>zstd", None, False),
    ("planar>zigzag>pfor", None, False),
    ("planar>zigzag>pfor", 2, False),
    ("planar>zigzag>pfor", None, True),
], ids=["zstd", "pfor", "lossy", "coeffs"])
def test_threads_sharing_a_graph_write_what_one_thread_would(method, error,
                                                              coeffs):
    """cffi drops the GIL inside compress and a graph holds one ZL_CCtx, so
    without the graph's lock two threads in it crash the process."""
    tiles = [_tile(seed, (128, 128), np.uint16) for seed in range(8)]
    g = geozl.graph(tiles[0], method, error=error)

    def frame(i):
        extra = {"coeffs": [[i]]} if coeffs else {}
        return geozl.compress(tiles[i % len(tiles)], g, **extra)

    jobs = range(4 * 64)
    serial = [frame(i) for i in jobs]
    with ThreadPoolExecutor(8) as pool:
        assert list(pool.map(frame, jobs)) == serial


_ONE_PER_WORKER = "build one graph per worker from the same raster and recipe"


@pytest.mark.parametrize("duplicate", [copy.copy, copy.deepcopy],
                         ids=["copy", "deepcopy"])
def test_a_graph_cannot_be_copied(duplicate):
    """A copy would share the C handle and its one context."""
    with pytest.raises(TypeError, match=_ONE_PER_WORKER):
        duplicate(geozl.graph(_tile(), GRAPH))


@pytest.mark.parametrize("protocol", range(pickle.HIGHEST_PROTOCOL + 1))
def test_a_graph_cannot_be_pickled(protocol):
    """The handle cannot leave the process, so each worker builds its own."""
    with pytest.raises(TypeError, match=_ONE_PER_WORKER):
        pickle.dumps(geozl.graph(_tile(), GRAPH), protocol=protocol)


def test_a_shorter_tile_goes_through_the_same_graph():
    """Edge tiles get cut rather than padded, so the last tile of a row is
    shorter than the rest and still belongs to that graph."""
    full = _tile()
    edge = full[:, :W - 8].copy()
    g = geozl.graph(full, GRAPH)
    assert np.array_equal(_back(geozl.compress(edge, graph=g), edge), edge)


def test_compress_wants_a_graph_and_not_a_recipe():
    with pytest.raises(TypeError, match="geozl.Graph"):
        geozl.compress(_tile(), graph=GRAPH)


def test_compress_refuses_a_tile_of_another_element_width():
    g = geozl.graph(_tile(), GRAPH)
    with pytest.raises(ValueError, match="built for dtype int16, got int32"):
        geozl.compress(_tile().astype(np.int32), graph=g)


@pytest.mark.parametrize("dtype", [np.uint8, np.int16, np.uint32, np.float64],
                         ids=lambda dtype: np.dtype(dtype).name)
def test_compress_accepts_the_graphs_exact_dtype(dtype):
    tile = _tile(dtype=dtype)
    method = GRAPH_1B if tile.dtype.itemsize == 1 else GRAPH
    g = geozl.graph(tile, method)
    assert np.array_equal(_back(geozl.compress(tile, graph=g), tile), tile)


@pytest.mark.parametrize("expected,received", [
    (np.uint8, np.int8),
    (np.int16, np.uint16),
    (np.uint32, np.int32),
    (np.int64, np.uint64),
], ids=lambda dtype: np.dtype(dtype).name)
def test_compress_refuses_signedness_changes_at_the_same_width(expected, received):
    tile = _tile(dtype=expected)
    method = GRAPH_1B if tile.dtype.itemsize == 1 else GRAPH
    g = geozl.graph(tile, method)
    other = tile.astype(received)
    with pytest.raises(
            ValueError,
            match=rf"built for dtype {tile.dtype}, got {other.dtype}"):
        geozl.compress(other, graph=g)


@pytest.mark.parametrize("error", [
    "LINEAR:MAX_ERROR=2",
    "LOG:MAX_ERROR=1%",
    "SQRT:MAX_ERROR=0.5N,A=4,B=1",
])
def test_lossy_graph_refuses_another_dtype_with_the_same_width(error):
    tile = _tile(dtype=np.uint16)
    g = geozl.graph(tile, GRAPH, error=error)
    assert geozl.compress(tile, graph=g)
    with pytest.raises(ValueError, match="built for dtype uint16, got int16"):
        geozl.compress(tile.astype(np.int16), graph=g)


def test_a_lossy_graph_quantizes_every_tile_on_one_grid():
    """The plan is cut once, against the raster graph() was given, so two tiles
    of one product reconstruct the same value the same way."""
    rng = np.random.default_rng(3)
    product = rng.uniform(10.0, 400.0, (64, 64)).astype(np.float32)
    a, b = product[:32].copy(), product[32:].copy()
    a[0, 0] = b[0, 0] = np.float32(123.5)
    g = geozl.graph(product, GRAPH, error="LINEAR:MAX_ERROR=2")
    assert _back(geozl.compress(a, graph=g), a)[0, 0] == \
           _back(geozl.compress(b, graph=g), b)[0, 0]


@pytest.mark.parametrize("error", [
    "LINEAR:MAX_ERROR=1",
    "LOG:MAX_ERROR=1%",
])
def test_a_lossy_graph_refuses_negatives_outside_its_opening_domain(error):
    base = np.linspace(1, 100, W * W, dtype=np.float32).reshape(W, W)
    tile = np.linspace(-20, 20, W * W, dtype=np.float32).reshape(W, W)
    g = geozl.graph(base, "id>transpose>entropy", error=error)
    with pytest.raises(RuntimeError, match="without negative samples"):
        geozl.compress(tile, graph=g)


def test_a_linear_graph_refuses_a_wider_float_domain():
    base = np.linspace(-100, 100, W * W, dtype=np.float32).reshape(W, W)
    tile = np.linspace(-120, 120, W * W, dtype=np.float32).reshape(W, W)
    g = geozl.graph(base, "id>transpose>entropy",
                    error="LINEAR:MAX_ERROR=1")
    with pytest.raises(RuntimeError, match="magnitudes up to 100"):
        geozl.compress(tile, graph=g)


def test_a_sqrt_graph_refuses_values_outside_its_opening_domain():
    base = np.linspace(1, 100, W * W, dtype=np.float32).reshape(W, W)
    tile = np.linspace(20, 120, W * W, dtype=np.float32).reshape(W, W)
    g = geozl.graph(base, "id>transpose>entropy",
                    error="SQRT:MAX_ERROR=0.5N,A=100,B=1")
    with pytest.raises(RuntimeError, match="values from 1 to 100"):
        geozl.compress(tile, graph=g)


def test_a_lossy_graph_accepts_a_subset_of_its_opening_domain():
    product = np.linspace(-100, 100, 2 * W * W,
                          dtype=np.float32).reshape(2 * W, W)
    tile = product[W // 2:W].copy()
    g = geozl.graph(product, "id>transpose>entropy",
                    error="LINEAR:MAX_ERROR=1")
    out = _back(geozl.compress(tile, graph=g), tile)
    assert np.abs(out - tile).max() <= 1


def test_a_declared_nodata_value_is_not_part_of_the_lossy_domain():
    base = np.linspace(1, 100, W * W, dtype=np.float32).reshape(W, W)
    tile = base.copy()
    tile[::5, ::7] = -9999
    g = geozl.graph(base, "id>transpose>entropy",
                    error="LINEAR:MAX_ERROR=1", nodata=-9999)
    out = _back(geozl.compress(tile, graph=g), tile)
    assert (out[tile == -9999] == -9999).all()
    assert np.abs(out[tile != -9999] - tile[tile != -9999]).max() <= 1


@pytest.mark.parametrize("error,sentinel", [
    ("LINEAR:MAX_ERROR=1", -9999.0),
    ("LINEAR:MAX_ERROR=0.01", float(np.finfo(np.float32).min)),
    ("LOG:MAX_ERROR=1%", -9999.0),
    ("SQRT:MAX_ERROR=1N,A=1,B=1", -9999.0),
])
def test_a_graph_opened_on_holes_cuts_the_grid_of_its_valid_samples(error, sentinel):
    base = np.linspace(1, 100, W * W, dtype=np.float32).reshape(W, W)
    tile = base.copy()
    tile[1::5, 1::7] = sentinel  # leaves the smallest and largest sample
    g = geozl.graph(tile, "id>transpose>entropy", error=error, nodata=sentinel)
    frame = geozl.compress(tile, graph=g)
    clean = geozl.graph(base, "id>transpose>entropy", error=error, nodata=sentinel)
    assert frame == geozl.compress(tile, graph=clean)
    out = _back(frame, tile)
    assert (out[tile == sentinel] == sentinel).all()


def test_a_fitted_graph_opened_on_holes_fits_around_them():
    rng = np.random.default_rng(0)
    mu = np.linspace(50, 4000, 256 * 256).reshape(256, 256)
    tile = (mu + rng.normal(0, np.sqrt(100 + mu))).astype(np.float32)
    tile[3::37, 5::41] = -9999
    g = geozl.graph(tile, "id>transpose>entropy", error="SQRT:MAX_ERROR=1N",
                    nodata=-9999)
    out = _back(geozl.compress(tile, graph=g), tile)
    hole = tile == -9999
    assert (out[hole] == -9999).all()
    x = tile[~hole].astype(np.float64)
    # drawn at a=100, b=1; the fitted curve sits near it
    assert (np.abs(out[~hole] - x) <= 2 * np.sqrt(100 + x)).all()
