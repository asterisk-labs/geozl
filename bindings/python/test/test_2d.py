import struct
from concurrent.futures import ThreadPoolExecutor

import numpy as np
import pytest

geozl = pytest.importorskip("geozl")

from geozl import (  # noqa: E402  after importorskip, on purpose
    Average,
    Delta,
    Lanes,
    Med,
    Nodata,
    Pfor,
    Planar,
    QuantLinear,
    QuantLog,
    QuantSqrt,
    Sparse,
    WpStatic,
    _2d,
)
from geozl.openzl import (  # noqa: E402  after importorskip, on purpose
    Entropy,
    TokenizeNumeric,
    TransposeSplit,
    Zigzag,
    Zstd,
)

# The 2d entries live in libgeozl, which a FULL=OFF build does not produce.
try:
    _2d._load_lib_full()
except OSError:  # pragma: no cover - depends on how the build was configured
    pytest.skip("libgeozl not built, rebuild with FULL=ON",
                allow_module_level=True)

# Wins on smooth integer rasters, and what the docs lead with.
CHAIN = geozl.chain(Planar(), Zigzag(), TransposeSplit(), Entropy())

PREDICTORS = [Delta, Planar, Med, Average, WpStatic]


def _tile(shape=(32, 32), dtype=np.int16):
    """A smooth ramp with a little noise: compressible, but not trivially so."""
    rng = np.random.default_rng(0)
    y, x = np.indices(shape)[-2:]
    return ((x * 3 + y * 5) % 400 + rng.integers(0, 4, shape)).astype(dtype)


def _ftile(shape=(32, 32), lo=1e-6, hi=1e6, dtype=np.float32):
    """Log spaced and positive, the shape the warped curves are for. A narrow
    tile would not tell a fixed tolerance from one that follows the value."""
    rng = np.random.default_rng(1)
    n = shape[0] * shape[1]
    v = 10.0 ** np.linspace(np.log10(lo), np.log10(hi), n)
    return (v * rng.uniform(0.9, 1.1, n)).reshape(shape).astype(dtype)


def _frame(arr, *codecs):
    return geozl.compress(arr, geozl.chain(*codecs))


def _roundtrip(arr, *codecs):
    return geozl.decompress(_frame(arr, *codecs)).view(arr.dtype).reshape(arr.shape)


def test_rejects_non_native_byte_order():
    with pytest.raises(ValueError, match="native byte order"):
        geozl.compress(_tile().astype(">i2"), CHAIN)


@pytest.mark.parametrize("raster", [
    [[1, None], [3, 4]],
    np.zeros((2, 2), dtype=[("a", object)]),
], ids=["object", "structured"])
def test_rejects_arrays_that_hold_references(raster):
    with pytest.raises(ValueError, match="references, not samples"):
        geozl.compress(raster, CHAIN)
    with pytest.raises(ValueError, match="references, not samples"):
        geozl.profile(raster, reps=1)


def test_rejects_an_element_width_openzl_cannot_stream():
    # complex128 is 16 bytes, a numeric stream is 1, 2, 4 or 8
    with pytest.raises(ValueError, match="bytes per element"):
        geozl.compress(np.zeros((4, 4), np.complex128), CHAIN)


def test_rejects_a_dtype_the_codec_cannot_read():
    mask = np.zeros((4, 4), np.bool_)
    with pytest.raises(ValueError, match="QuantLinear"):
        _frame(mask, QuantLinear(2), *CHAIN)
    with pytest.raises(ValueError, match="Nodata"):
        geozl.profile(mask, nodata=1)


@pytest.mark.parametrize("dtype", [
    np.uint8, np.int8, np.uint16, np.int16, np.uint32, np.int32,
    np.uint64, np.int64, np.float16, np.float32, np.float64, np.bool_, np.complex64,
])
def test_round_trip_is_bit_exact(dtype):
    arr = _tile().astype(dtype)
    assert np.array_equal(_roundtrip(arr, *CHAIN), arr)


@pytest.mark.parametrize("chain", ["planar", (Planar(), Zigzag(), Pfor())])
def test_compress_takes_a_chain_and_nothing_else(chain):
    with pytest.raises(TypeError, match="geozl.chain"):
        geozl.compress(_tile(), chain)


@pytest.mark.parametrize("codecs", [
    (Planar(), Entropy()),
    (Zigzag(), Planar(), Zstd()),
    (Delta(axis=-2), Delta(), Zigzag(), Pfor()),
    (TransposeSplit(), Planar(), Zigzag(), Zstd()),
    (TokenizeNumeric(sort=True), TransposeSplit(), TokenizeNumeric(sort=True), Entropy()),
], ids=repr)
def test_the_codecs_take_any_order(codecs):
    arr = _tile()
    assert np.array_equal(_roundtrip(arr, *codecs), arr)


def test_one_chain_serves_every_tile_and_every_thread():
    # a quantizer cuts a grid for each tile, and none may reach another tile
    chain = geozl.chain(Nodata(0), QuantLinear(2), *CHAIN)
    tiles = [_tile(shape, dtype) for dtype in (np.uint8, np.int16, np.float32)
             for shape in [(96, 96), (96, 40), (3, 24, 32)]]
    frames = [geozl.compress(tile, chain) for tile in tiles]
    for tile, frame in zip(tiles, frames, strict=True):
        out = geozl.decompress(frame).view(tile.dtype).reshape(tile.shape)
        assert np.abs(out.astype(np.float64) - tile).max() <= 2
    with ThreadPoolExecutor(8) as pool:
        again = pool.map(lambda tile: geozl.compress(tile, chain), tiles * 16)
        assert list(again) == frames * 16


@pytest.mark.parametrize("predictor", PREDICTORS)
@pytest.mark.parametrize("shape", [(32, 48), (3, 16, 24), (2, 3, 8, 12), (2, 1, 16),
                                   (2, 16, 1)])
def test_a_predictor_takes_every_axis(predictor, shape):
    arr = _tile(shape)
    for axis in range(len(shape)):
        codecs = predictor(axis=axis), Zigzag(), Zstd()
        assert np.array_equal(_roundtrip(arr, *codecs), arr)
        from_the_end = predictor(axis=axis - len(shape)), Zigzag(), Zstd()
        assert _frame(arr, *codecs) == _frame(arr, *from_the_end)


@pytest.mark.parametrize("predictor", PREDICTORS)
def test_the_first_axis_of_a_cube_is_the_band_before(predictor):
    cube = _tile((4, 16, 24))
    # one band in each row, so the row above is the band before
    assert (_frame(cube, predictor(axis=0), Zigzag(), Zstd()) ==
            _frame(cube.reshape(4, -1), predictor(axis=-2), Zigzag(), Zstd()))


@pytest.mark.parametrize("predictor", [Planar, Med, Average, WpStatic])
def test_the_first_row_of_a_band_does_not_read_the_band_before(predictor):
    stripes = np.tile(np.random.default_rng(0).integers(0, 2**16, 256, np.uint16), (8, 1))
    cube = np.stack([stripes, np.zeros_like(stripes)])
    # in a single band the first row of zeros comes under a row of noise
    assert (len(_frame(cube, predictor(), Zigzag(), Zstd())) <
            len(_frame(cube.reshape(-1, 256), predictor(), Zigzag(), Zstd())))


def test_a_flat_tile_has_no_row_above():
    flat = _tile().reshape(-1)
    with pytest.raises(ValueError, match="Planar"):
        _frame(flat, Planar(), Zigzag(), Pfor())
    assert np.array_equal(_roundtrip(flat, Delta(), Zigzag(), Pfor()), flat)


@pytest.mark.parametrize("codecs, ctid", [
    ((Planar(), Zigzag(), Pfor()), 0x72D710),
    ((QuantLinear(2), Planar(axis=0), Zigzag(), Pfor()), 0x72D710),
    ((Planar(), Zigzag(), Lanes()), 0x72D712),
    ((Med(), Zigzag(), Lanes()), 0x72D713),
    ((Planar(), Lanes()), 0x72D713),
], ids=repr)
def test_planar_zigzag_and_a_gpu_ending_are_one_codec(codecs, ctid):
    # the header of a frame has the CTid of each codec in LEB128
    leb128 = bytes(ctid >> bits & 0x7F | 0x80 * (bits < 21) for bits in (0, 7, 14, 21))
    assert leb128 in _frame(_tile((64, 64)), *codecs)[:64]


def test_decompress_returns_flat_bytes():
    # the frame names its codecs but not the caller's type or shape, so
    # decompress hands back the bytes and the caller finishes the job
    arr = _tile()
    back = geozl.decompress(geozl.compress(arr, CHAIN))
    assert back.dtype == np.uint8
    assert back.ndim == 1
    assert back.nbytes == arr.nbytes
    assert np.array_equal(back.view(arr.dtype).reshape(arr.shape), arr)


@pytest.mark.parametrize("ending", [Entropy, Sparse, Lanes])
def test_frames_use_the_openzl_0_3_format(ending):
    # the magic number is a base plus the format version
    frame = _frame(_tile(), Planar(), Zigzag(), ending())
    assert int.from_bytes(frame[:4], "little") - 0xD7B1A5C0 == 27


def test_a_dominated_lane_stays_in_the_gpu_codec():
    rng = np.random.default_rng(1)
    arr = np.where(rng.random((256, 256)) < 0.1, rng.integers(1, 9, (256, 256)),
                   0).astype(np.int16)
    assert np.array_equal(_roundtrip(arr, Lanes()), arr)


@pytest.mark.parametrize(
    ("dtype", "fill"),
    [(np.uint8, 200), (np.int16, -1), (np.uint32, 70000), (np.float64, 0.5)],
)
def test_sparse_round_trips_a_tile_of_mostly_one_value(dtype, fill):
    rng = np.random.default_rng(2)
    arr = np.where(
        rng.random((64, 64)) < 0.1,
        rng.integers(1, 9, (64, 64)),
        fill,
    ).astype(dtype)
    assert np.array_equal(_roundtrip(arr, Sparse()), arr)


def test_sparse_leaves_a_stream_without_a_majority_to_entropy():
    arr = _tile()
    sparse = _frame(arr, Planar(), Zigzag(), Sparse())
    entropy = _frame(arr, Planar(), Zigzag(), Entropy())
    assert len(sparse) <= len(entropy) + 16


@pytest.mark.parametrize("junk", [b"not a frame at all", b""],
                         ids=["junk", "no bytes"])
def test_unreadable_frame_is_reported(junk):
    with pytest.raises(RuntimeError, match="unreadable frame"):
        geozl.decompress(junk)


@pytest.mark.parametrize("shape", [(0, 8), (8, 0), (2, 0, 8), (2, 8, 0)])
@pytest.mark.parametrize("front", [(), (Nodata(0), QuantLinear(2))], ids=repr)
def test_an_empty_raster_round_trips(shape, front):
    frame = _frame(np.zeros(shape, np.int16), *front, *CHAIN)
    for kw in ({}, {"verify": False}, {"max_output_size": 0}):
        out = geozl.decompress(frame, **kw)
        assert out.size == 0
        assert out.dtype == np.uint8


def test_max_output_size_refuses_before_allocating():
    # the declared size is the frame's word, so untrusted bytes need a ceiling
    arr = _tile()
    frame = geozl.compress(arr, CHAIN)
    with pytest.raises(ValueError, match="above the .* allowed"):
        geozl.decompress(frame, max_output_size=arr.nbytes - 1)
    assert geozl.decompress(frame, max_output_size=arr.nbytes).nbytes == arr.nbytes


@pytest.mark.parametrize("limit", [float("nan"), float("inf"), -1, "1024", True, 10**400],
                         ids=str)
def test_max_output_size_rejects_invalid_limits(limit):
    with pytest.raises(ValueError, match="finite, non-negative"):
        geozl.decompress(geozl.compress(_tile(), CHAIN), max_output_size=limit)


def test_verification_off_still_round_trips():
    arr = _tile()
    out = geozl.decompress(geozl.compress(arr, CHAIN), verify=False)
    assert np.array_equal(out.view(arr.dtype).reshape(arr.shape), arr)


def test_verification_is_what_reads_the_checksums():
    """Both checksums sit in the frame tail. Every flip there is refused with
    verification on. With it off some come back untouched, which are the ones
    that landed on a checksum and nowhere else, and the rest come back holding a
    different raster with no error."""
    arr = _tile()
    frame = geozl.compress(arr, CHAIN)
    intact = quiet = 0
    for pos in range(2, 64):
        bad = bytearray(frame)
        bad[-pos] ^= 0xFF
        bad = bytes(bad)
        with pytest.raises(RuntimeError, match="decompress failed"):
            geozl.decompress(bad)
        try:
            out = geozl.decompress(bad, verify=False).view(arr.dtype)
        except RuntimeError:
            continue
        if np.array_equal(out.reshape(arr.shape), arr):
            intact += 1
        else:
            quiet += 1
    assert intact and quiet


def test_a_corrupt_plane_count_is_refused():
    """The count rides in the codec header, so a bad one is corruption rather
    than a caller mistake. Three planes do not split the stream, and verify=False
    leaves the refusal to the codec."""
    frame = bytearray(_frame(_tile((4, 16, 16)), Planar(), Zigzag(), Zstd()))
    anchor = struct.pack("<II", 16, 4)
    assert frame.count(anchor) == 1
    at = frame.find(anchor)
    frame[at + 4:at + 8] = struct.pack("<I", 3)
    with pytest.raises(RuntimeError, match="Corruption"):
        geozl.decompress(bytes(frame), verify=False)


def test_no_flipped_byte_decodes_to_different_data():
    arr = _tile((4, 16, 16))
    frame = _frame(arr, Planar(), Zigzag(), Zstd())
    for pos in range(len(frame)):
        bad = bytearray(frame)
        bad[pos] ^= 0xFF
        try:
            out = geozl.decompress(bytes(bad))
        except RuntimeError:
            continue
        assert out.tobytes() == arr.tobytes(), pos


def test_lossy_beats_lossless_on_size():
    arr = _tile()
    lossless = geozl.compress(arr, CHAIN)
    assert len(_frame(arr, QuantLinear(8), *CHAIN)) < len(lossless) < arr.nbytes


def test_profile_returns_one_row_per_chain_sorted_by_ratio():
    rows = geozl.profile(_tile(), reps=1)
    keys = {"chain", "bytes", "ratio", "encode_mbps", "decode_mbps", "shannon_pct", "gpu"}
    assert isinstance(rows, geozl.ProfileResults)
    assert rows and all(set(r) == keys for r in rows)
    ratios = [r["ratio"] for r in rows]
    assert ratios == sorted(ratios, reverse=True)
    assert len({r["chain"] for r in rows}) == len(rows)


def test_print_profile_includes_the_input():
    assert str(geozl.profile(_tile((3, 8, 8)), reps=1)).split("\n\n")[0].splitlines() == [
        "input",
        "  shape    (3, 8, 8)  [bands, rows, columns]",
        "  dtype    int16  [2 bytes/sample]",
        "  raw      0.00 MB",
        "  profile  1 rep",
    ]


@pytest.mark.parametrize("kwargs, title", [
    ({}, "chain"),
    ({"error": 2}, "chain  QuantLinear(2), ..."),
    ({"error": "1%", "nodata": 0}, "chain  Nodata(0), QuantLog('1%'), ..."),
])
def test_print_profile_has_a_line_for_each_chain(kwargs, title):
    rows = geozl.profile(_tile(), reps=1, **kwargs)
    header, *lines = str(rows).split("\n\n")[1].splitlines()
    assert header.startswith(f"{title} ")
    assert header.endswith(" ratio  enc MB/s  dec MB/s  shan%  gpu")
    for row, line in zip(rows, lines, strict=True):
        # the title has the codecs that every chain starts with
        codecs = ", ".join(map(repr, row["chain"][len(kwargs):])).replace("geozl.", "")
        assert line.startswith(f"{codecs} ")
        assert line.endswith(" yes") is row["gpu"]


@pytest.mark.parametrize("other", [{}, {"error": 4}, {"error": 2, "nodata": 0}], ids=repr)
def test_print_profile_has_whole_chains_when_they_start_with_other_codecs(other):
    rows = geozl.profile(_tile(), reps=1, error=2)
    rows += geozl.profile(_tile(), reps=1, **other)
    header, *lines = str(rows).split("\n\n")[1].splitlines()
    assert header.startswith("chain ") and "..." not in header
    for row, line in zip(rows, lines, strict=True):
        codecs = ", ".join(map(repr, row["chain"])).replace("geozl.", "")
        assert line.startswith(f"{codecs} ")


def test_print_profile_says_when_no_rows_are_left():
    rows = geozl.profile(_tile(), reps=1)
    rows[:] = [row for row in rows if row["ratio"] > 1e6]
    assert str(rows).split("\n\n")[1] == "no rows"


@pytest.mark.parametrize("kwargs, front", [
    ({"error": 0}, ()),
    ({"error": 2}, (QuantLinear(2),)),
    ({"error": "1%"}, (QuantLog("1%"),)),
    ({"error": QuantSqrt(1, a=4, b=1)}, (QuantSqrt(1, a=4, b=1),)),
    ({"error": 2, "nodata": 0}, (Nodata(0), QuantLinear(2))),
], ids=repr)
def test_profile_puts_nodata_and_the_quantizer_in_front(kwargs, front):
    arr = _tile()
    rows = geozl.profile(arr, reps=1, **kwargs)
    assert {r["chain"] for r in rows} == {
        geozl.chain(*front, *r["chain"]) for r in geozl.profile(arr, reps=1)}
    for row in rows:
        assert len(geozl.compress(arr, row["chain"])) == row["bytes"], row["chain"]


@pytest.mark.parametrize("error", [
    -1, float("nan"), float("inf"), "10", "-1%", "100%", True, np.bool_(False),
])
def test_profile_rejects_an_invalid_error(error):
    with pytest.raises((TypeError, ValueError)):
        geozl.profile(_tile(), error=error)


@pytest.mark.parametrize("dtype, endings", [
    (np.uint8, 7), (np.int16, 9), (np.uint32, 7), (np.float64, 7),
])
def test_every_chain_of_the_full_profile_works_in_compress(dtype, endings):
    """profile keeps the content checksum on, so `bytes` matches compress."""
    arr = _tile(dtype=dtype)
    rows = geozl.profile(arr, full=True, reps=1)
    assert len(rows) == 7 * endings  # six predictors and none
    for row in rows:
        frame = geozl.compress(arr, row["chain"])
        assert len(frame) == row["bytes"], row["chain"]
        assert row["ratio"] == arr.nbytes / len(frame)
        back = geozl.decompress(frame).view(dtype).reshape(arr.shape)
        assert np.array_equal(back, arr), row["chain"]


def test_profile_tries_each_axis_of_a_predictor():
    def predictors(tile, **kwargs):
        rows = geozl.profile(tile, reps=1, **kwargs)
        return {r["chain"][0] for r in rows if Zigzag() in r["chain"]}

    cube = _tile((3, 16, 16))
    assert predictors(cube) == {Planar(), Planar(axis=0)}
    assert predictors(cube, full=True) == {Delta()} | {
        predictor(axis=axis) for predictor in PREDICTORS for axis in (-2, 0)}
    assert predictors(cube.reshape(-1)) == {Delta()}


@pytest.mark.parametrize("codecs", [(Lanes(),), (Planar(), Zigzag(), Lanes())], ids=repr)
def test_lanes_names_its_size_limit(codecs):
    # zeros stay unmapped: the encoder refuses before it reads a sample
    tile = np.zeros(((256 << 20) // 4096 + 1, 4096), np.uint8)
    with pytest.raises(RuntimeError, match="256 MiB"):
        _frame(tile, *codecs)


def test_verify_moves_the_clock_and_never_the_frame():
    arr = _tile()
    on = geozl.profile(arr, reps=1, verify=True)
    off = geozl.profile(arr, reps=1, verify=False)
    assert {r["chain"]: r["bytes"] for r in on} == \
           {r["chain"]: r["bytes"] for r in off}


def test_a_tile_too_small_to_time_still_profiles():
    """One rep over a kilobyte can finish inside a clock tick, and macOS ticks
    at a microsecond, so the rate has to survive a time of zero."""
    rows = geozl.profile(np.zeros((8, 8), np.uint8), full=True, reps=1)
    assert rows
    assert all(r["encode_mbps"] > 0 and r["decode_mbps"] > 0 for r in rows)


def test_profile_skips_a_chain_that_fails_on_this_tile(monkeypatch):
    # Lanes refuses a large tile, and the rest of the table is still useful
    monkeypatch.setattr(_2d, "candidates",
                        lambda *args: [(Planar(axis=2), Pfor()), (Pfor(),)])
    rows = geozl.profile(_tile(), reps=1)
    assert [r["chain"] for r in rows] == [geozl.chain(Pfor())]


def test_shannon_pct_passes_100_when_structure_is_found():
    # a smooth ramp gives a spatial predictor plenty, so the frame has to beat
    # the order-0 entropy of the raw bytes
    assert geozl.profile(_tile(), reps=1)[0]["shannon_pct"] > 100.0


def test_order0_bits_of_a_constant_tile_is_zero():
    assert _2d._order0_bits(np.zeros((8, 8), np.uint8)) == 0.0


@pytest.mark.parametrize("dtype,hole", [
    (np.int32, -9999),          # the ordinary one, and the control
    (np.int64, 2 ** 53 - 1),    # last sentinel a double still held
    (np.int64, 2 ** 53 + 1),    # first one it dropped, with no overflow to see
    (np.int64, 2 ** 63 - 1),    # the signed end
    (np.uint64, 2 ** 64 - 1),   # the unsigned end, and the cast that was UB
])
def test_a_wide_sentinel_reaches_the_codec(dtype, hole):
    """A sentinel scattered through a smooth raster is filled away when it
    matches and left as a cliff when it misses, so the two sizes are the
    witness. Carried through a double the wide ones would miss."""
    arr = _tile((128, 128)).astype(dtype)
    arr.reshape(-1)[::7] = dtype(hole)
    matched = _frame(arr, Nodata(hole), *CHAIN)
    # 1000 is past the ramp, so the miss really misses
    missed = _frame(arr, Nodata(1000), *CHAIN)
    assert len(matched) * 2 < len(missed)
    assert np.array_equal(
        geozl.decompress(matched).view(arr.dtype).reshape(arr.shape), arr)


# Through compress, which scans the whole raster to cut the grid. A node placed
# by hand is in test_codecs.py.


@pytest.mark.parametrize("bound", [1, 2.0, 7])
def test_linear_bound_holds_through_compress(bound):
    arr = _tile()
    out = _roundtrip(arr, QuantLinear(bound), *CHAIN)
    assert np.abs(out.astype(np.int64) - arr).max() <= bound


@pytest.mark.parametrize("pct", [0.5, 1.0, 10.71])
@pytest.mark.parametrize("dtype", [np.float32, np.float64])
def test_relative_bound_holds_through_compress(pct, dtype):
    arr = _ftile(dtype=dtype)
    out = _roundtrip(arr, QuantLog(f"{pct}%"), *CHAIN)
    x = arr.astype(np.float64)
    assert (np.abs(out.astype(np.float64) - x) <= (pct / 100.0) * x).all()


def test_relative_bound_does_not_anchor_on_the_tile():
    # The anchor comes from the type and the bound that was asked for, so adding
    # one sample below everything else must not move it. Anchoring on the
    # smallest magnitude present buys a shorter index, but every level of the log
    # grid is a multiple of the anchor, so one outlying sample would then change
    # the reconstruction of every other sample in the tile, and the same value
    # would stop reconstructing the same way once the raster is cut differently.
    arr = _ftile()
    low = arr.copy()
    low.reshape(-1)[0] = np.float32(1e-20)  # far under the rest of the tile
    a = _roundtrip(arr, QuantLog("1%"), *CHAIN).reshape(-1)
    b = _roundtrip(low, QuantLog("1%"), *CHAIN).reshape(-1)
    assert np.array_equal(a[1:], b[1:])


def test_a_non_negative_tile_decodes_to_nothing_negative():
    # The sqrt grid is anchored at -offset rather than at zero, so without the
    # floor a tile of non-negative data comes back holding small negatives, well
    # inside the bound and still wrong for a reflectance or a backscatter. The
    # bound alone does not catch it, since the bound at zero is wide enough to
    # cover the crossing.
    arr = _ftile(lo=1e-6, hi=1.0)
    arr.reshape(-1)[:16] = 0.0
    out = _roundtrip(arr, QuantSqrt(0.5, a=1e-12, b=1e-6), *CHAIN).reshape(-1)
    assert out.min() >= 0.0
    assert np.all(out[:16] == 0.0)  # and an exact zero comes back exact


def test_relative_bound_gives_zero_back_exactly():
    arr = _ftile()
    arr[0] = 0.0
    assert (_roundtrip(arr, QuantLog("1%"), *CHAIN)[0] == 0.0).all()


@pytest.mark.parametrize("front", [(), (Nodata(0),)], ids=repr)
@pytest.mark.parametrize("quantizer", [
    QuantLinear(10), QuantLog("1%"), QuantSqrt(1, a=4, b=1)], ids=repr)
def test_a_quantizer_takes_a_tile_with_no_range(quantizer, front):
    for arr in (np.zeros((32, 32), np.uint16), np.zeros((32, 32), np.float32),
                np.full((32, 32), np.nan, np.float32)):
        out = _roundtrip(arr, *front, quantizer, *CHAIN)
        assert np.array_equal(out, arr, equal_nan=True), arr[0, 0]


def test_shot_bound_holds_through_compress():
    arr = np.linspace(0.0, 10000.0, 1024, dtype=np.float32).reshape(32, 32)
    out = _roundtrip(arr, QuantSqrt(0.5, a=4, b=1), *CHAIN)
    x = arr.astype(np.float64)
    assert (np.abs(out.astype(np.float64) - x) <= 0.5 * np.sqrt(4.0 + x)).all()


# Optical reflectance arrives as unsigned integers, and near the bottom of the
# range the sqrt curve reconstructs below zero, which is where a missing clamp
# would wrap instead of saturating.
def test_shot_bound_holds_on_an_unsigned_raster():
    arr = (np.arange(1024, dtype=np.uint16) * 5).reshape(32, 32)
    out = _roundtrip(arr, QuantSqrt(0.5, a=100, b=1), *CHAIN)
    x = arr.astype(np.float64)
    assert (np.abs(out.astype(np.float64) - x) <= 0.5 * np.sqrt(100.0 + x)).all()


# A relative bound is symmetric, so the sign has to survive the trip.
def test_relative_bound_keeps_the_sign():
    arr = _ftile()
    arr[::3] *= -1.0
    out = _roundtrip(arr, QuantLog("1%"), *CHAIN)
    assert (np.sign(out) == np.sign(arr)).all()
    x = arr.astype(np.float64)
    assert (np.abs(out.astype(np.float64) - x) <= 0.01 * np.abs(x)).all()


# Wide enough that the index range leaves the reconstruction table and the
# decoder falls back to evaluating the curve per sample.
def test_relative_bound_beyond_the_reconstruction_table():
    arr = _ftile()
    out = _roundtrip(arr, QuantLog("0.01%"), *CHAIN)
    x = arr.astype(np.float64)
    assert (np.abs(out.astype(np.float64) - x) <= 0.0001 * x).all()


def test_shot_bound_fits_the_noise_of_a_tile_around_its_holes():
    mu = np.linspace(50, 4000, 256 * 256).reshape(256, 256)
    arr = (mu + np.random.default_rng(0).normal(0, np.sqrt(100 + mu))).astype(np.float32)
    noise = geozl.lossy.fit_noise(arr)
    assert (_frame(arr, QuantSqrt(1), *CHAIN) ==
            _frame(arr, QuantSqrt(1, a=noise.a, b=noise.b), *CHAIN))

    arr[3::37, 5::41] = -9999
    out = _roundtrip(arr, Nodata(-9999), QuantSqrt(1), *CHAIN)
    hole = arr == -9999
    assert (out[hole] == -9999).all()
    x = arr[~hole].astype(np.float64)
    # drawn at a=100, b=1; the fitted curve sits near it
    assert (np.abs(out[~hole] - x) <= 2 * np.sqrt(100 + x)).all()


def test_shot_refuses_a_raster_reaching_below_the_anchor():
    arr = _ftile()
    arr[0] = -10.0  # under the -a/b of -4 where the curve stops being defined
    with pytest.raises(ValueError, match="-10"):
        _frame(arr, QuantSqrt(0.5, a=4, b=1), *CHAIN)


def test_a_bound_finer_than_the_output_type_is_refused():
    with pytest.raises(ValueError, match="1e-07%"):
        _frame(_ftile(), QuantLog("0.0000001%"), *CHAIN)


def test_a_relative_bound_no_grid_can_serve_is_lossless_not_wrong():
    # On integers the representable values sit one apart, so below roughly 8/b
    # nothing but the sample itself is inside the bound and the codec carries
    # that range exactly. A tight bound on uint16 puts the whole type in there,
    # which costs ratio but never the bound.
    arr = _tile(dtype=np.uint16)
    assert np.array_equal(_roundtrip(arr, QuantLog("0.01%"), *CHAIN), arr)


# nodata runs in front of the quantizer but the scan it needs reads
# the tile before it, so what nodata substitutes has to already be inside the
# grid. It fills with the last valid sample of the row, or the one above, and
# falls back to zero only when the hole leads the first row. These are those.
@pytest.mark.parametrize("row", [0, 3], ids=["leading_row", "inner_row"])
def test_relative_bound_keeps_nodata_exact(row):
    arr = _ftile()
    arr[row, :] = -9999.0
    out = _roundtrip(arr, Nodata(-9999), QuantLog("1%"), *CHAIN)
    assert (out[row] == -9999.0).all()
    keep = np.ones(arr.shape, bool)
    keep[row] = False
    x = arr[keep].astype(np.float64)
    assert (np.abs(out[keep].astype(np.float64) - x) <= 0.01 * np.abs(x)).all()
