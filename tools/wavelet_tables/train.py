#!/usr/bin/env python3
"""Fit the tables of the wavelet codec to images and write decode/tables.h.

    python tools/wavelet_tables/train.py DATA

README.md beside this file says what the tables are and which images go in DATA.
A round compresses every tensor at three errors, looks at the levels that come
out and fits the tables to them. Other tables lead to other levels, so the next
round compresses again with the new ones.

    python tools/wavelet_tables/train.py

Without DATA the numbers stay as they are and only the comments of the file are
written again.

The code goes from the watched codec to the samples, the fit of every table, the
file and the rounds. main() at the end is the best place to begin. It needs
numpy, scipy and a C compiler.
"""

import argparse
import ctypes as C
import math
import multiprocessing
import os
import pathlib
import pickle
import subprocess
import tempfile
import textwrap
from multiprocessing.pool import ThreadPool

import numpy as np
from scipy.optimize import minimize

HERE = pathlib.Path(__file__).resolve().parent
CORE = HERE.parents[1] / "core"
OUTPUT = CORE / "src/codecs/wavelet/decode/tables.h"

# The groups that core/src/api/products.c gives to the codec. This is a copy, so
# a change there has to come here too. First how many units make a reflectance of
# 1. Then every group has its planes, a bit for each group that predicts it and
# its share of the error.
PRODUCTS = {
    "EcL1C": (1e4, [("bcdh", 0, 1), ("efgilm", 1, 1), ("aj", 3, 1), ("k", 0, 0.2)]),
    "EcL2A": (1e4, [("bcdh", 0, 1), ("efgikl", 1, 1), ("aj", 3, 1)]),
    "EcLandsatL1": (5e4, [("h", 0, 1), ("abcdefg", 1, 1), ("i", 0, 0.2), ("jk", 0, 0.78)]),
    "EcLandsatL2": (1 / 2.75e-5, [("abcdefg", 0, 1), ("h", 0, 0.806)]),
}
# Of reflectance. A tensor is compressed at three errors, one between every two.
ERRORS = (0.0007, 0.0017, 0.0041, 0.010)

TABLES = {
    "freq": (np.uint16, (320, 16)),
    "flag": (np.uint16, (64,)),
    "weight": (np.uint32, (10, 29)),
    "scale": (np.uint16, (8, 16)),
    "sign": (np.int8, (4, 3, 21)),
    "inverse": (np.uint16, (64,)),
    "right": (np.uint16, (32,)),
    "offset": (np.int8, (2, 16, 3)),
    "filter": (np.int8, (2, 3, 8, 24)),
}
INTERVALS = 16 * 320 + 2 * 64 + 2 * 32  # as in encode/levels.c
SUBBANDS = 22  # WV_MAX_SUBBANDS
NEIGHBOURS = 22  # as in watch_levels.c
SIGN_TAPS = 21  # WVT_SIGN_TAPS
SHAPE = ("components", "depths", "padded_rows", "padded_cols")  # of the levels of a tile


# the watched codec


class Group(C.Structure):
    """wavelet_group"""

    _fields_ = [
        ("count", C.c_ubyte),
        ("planes", C.c_ubyte * 8),
        ("predicted_by", C.c_ubyte),
        ("rmse", C.c_double),
    ]


class Record(C.Structure):
    """The struct record of watch.c, what is left of a tile"""

    _fields_ = [
        ("tile", C.c_void_p),
        ("levels", C.POINTER(C.c_int32)),
        *[(name, C.c_size_t) for name in ("tile_bytes", "size", "levels_size")],
        *[(name, C.c_int) for name in SHAPE],
        ("scale", C.c_uint8 * SUBBANDS * 8),
        ("sum", C.c_double * 3 * 16 * 2),
        ("count", C.c_double * 3 * 16 * 2),
        ("filters", C.c_double * 25 * 25 * 8 * 3 * 2),
    ]


def build(folder, jobs):
    """Builds the codec with its tables as variables and with the watchers in it"""
    watched = {  # what these files call goes to watch.c
        "trial.c": {
            "wve_trellis": "watch_trellis",
            "wve_contexts": "watch_contexts",
            "wve_choose_constant_filters": "watch_constant_filters",
            "wve_levels_write": "watch_levels_write",
        },
        "encode_wavelet_kernel.c": {"wv_encode": "watch_encode"},
    }
    codec = CORE / "src/codecs/wavelet"
    files = [CORE / "src/common/simd.c", codec / "groups.c", codec / "layout.c",
             *codec.glob("*_kernel.c")]
    files += [*codec.glob("decode/*.c"), *codec.glob("encode/*.c"), *HERE.glob("*.c")]
    compiler = os.environ.get("CC", "cc")
    flags = ["-std=c11", "-O3", "-fPIC", "-ffp-contract=off", "-fno-math-errno"]
    flags += [f"-I{CORE}/src", f"-I{CORE}/include", "-include", f"{HERE}/watch_tables.h"]
    objects, commands = [], []
    for i, file in enumerate(files):
        names = [f"-D{old}={new}" for old, new in watched.get(file.name, {}).items()]
        objects.append(f"{folder}/{i}.o")
        commands.append([compiler, *flags, *names, "-c", str(file), "-o", objects[-1]])
    with ThreadPool(jobs) as compilers:
        if any(compilers.map(subprocess.call, commands, chunksize=1)):
            raise SystemExit("the codec does not build")
    library = f"{folder}/watched.so"
    subprocess.run([compiler, "-shared", *objects, "-o", library, "-lm"], check=True)
    return library


def start(library, tables=None):
    """Loads the codec in this process with these tables and returns them"""
    global LIB
    LIB = C.CDLL(library)
    LIB.wavelet_encode_bound.restype = C.c_size_t
    LIB.watch_record_bytes.restype = C.c_size_t
    assert LIB.watch_record_bytes() == C.sizeof(Record), "not the record of watch.c"
    LIB.watch_record.restype = C.POINTER(Record)
    now = {}
    for name, (kind, shape) in TABLES.items():
        there = (np.ctypeslib.as_ctypes_type(kind) * math.prod(shape)).in_dll(LIB, "wvt_" + name)
        now[name] = np.ctypeslib.as_array(there).reshape(shape)
        if tables:
            now[name][:] = tables[name]
    return {name: table.copy() for name, table in now.items()}


def pointer(a):
    return a.ctypes.data_as(C.c_void_p)


def groups_of(product, rmse):
    groups = (Group * 8)()
    for g, (planes, predicted_by, share) in zip(groups, PRODUCTS[product][1], strict=False):
        g.count, g.predicted_by, g.rmse = len(planes), predicted_by, rmse * share
        g.planes[: len(planes)] = [ord(p) - ord("a") for p in planes]
    return groups


def compress(job):
    """Leaves a file for every tile and returns what the fit has to know of each one"""
    path, product, place, grade, rmse, out = job
    x = np.ascontiguousarray(np.load(path))
    if x.dtype != np.uint16 or x.ndim != 3:
        raise ValueError(f"{path} has no planes of uint16")
    shape = [C.c_size_t(n) for n in x.shape]
    frame = np.empty(LIB.wavelet_encode_bound(*shape), np.uint8)
    header, size, header_size = np.empty(256, np.uint8), C.c_size_t(), C.c_size_t()
    out_of = pointer(frame), C.byref(size), pointer(header), C.byref(header_size)
    groups, count = groups_of(product, rmse), C.c_size_t(len(PRODUCTS[product][1]))
    uint16 = C.c_int(1), C.c_uint16(0)  # its GEOZL_DT and its sample without data
    status = LIB.wavelet_encode(*out_of, pointer(x), *shape, *uint16, groups, count)
    if status:
        raise ValueError(f"{path} does not compress, status {status}")
    said = []
    for i in range(LIB.watch_count()):
        r = LIB.watch_record(i).contents
        levels = np.ctypeslib.as_array(r.levels, (r.components * r.padded_rows * r.padded_cols,))
        tile = {name: getattr(r, name) for name in SHAPE}
        tile["scale"] = np.array(r.scale)
        name = f"{out}/{i}.pkl"
        said.append({**tile, "file": name, "size": r.levels_size, "group": (product, grade)})
        for key in ("sum", "count", "filters"):
            tile[key] = np.array(getattr(r, key), np.float32)
        tile["tile"] = C.string_at(r.tile, r.tile_bytes)
        tile["levels"] = levels.astype(np.int16 if np.abs(levels).max() < 32768 else np.int32)
        with open(name, "wb") as f:
            pickle.dump(tile, f)
    LIB.watch_clear()
    return (product, place, grade), size.value, said


def load(file):
    with open(file, "rb") as f:
        return pickle.load(f)


def symbols(tile, flags):
    """How often every interval of encode/levels.c comes"""
    count = np.zeros(INTERVALS, np.uint32)
    levels = tile["levels"].astype(np.int32)
    LIB.watch_symbols(tile["tile"], pointer(levels), flags, pointer(count))
    return count.astype(float)


def sample(function, tile, keep, seed, room, kinds):
    """A sample of the levels of a tile with what is around them"""
    out = [np.empty((room, *shape), kind) for kind, *shape in kinds]
    levels, seed = tile["levels"].astype(np.int32), C.c_uint64(seed | 1)
    n = function(tile["tile"], pointer(levels), keep, seed, room, *map(pointer, out))
    return [a[:n].copy() for a in out]


def weigh(tiles):
    """Every product and range of errors counts the same, and in it a tile by its size"""
    total = {}
    for t in tiles:
        total[t["group"]] = total.get(t["group"], 0) + t["size"]
    return np.array([1e6 / total[t["group"]] for t in tiles])


def files(tiles):
    return enumerate(t["file"] for t in tiles)


# wvt_weight, how much every neighbour counts in the size that a level is
# expected to have


ONE = 1 << 20  # of a weight
SAMPLES = 400  # of a tile, for a row of wvt_weight and half of a row of levels
MOST = 400_000  # samples for a row of wvt_weight
TOP = 2048  # sizes are under it in the fit


def raw_bits(context, low):
    """wv_low_band_raw_bits() and wv_raw_bits()"""
    return (0 if context < 41 else (context - 37) >> 2) if low else max(context - 41, 0) >> 2


def size_of(context):
    """The size in the middle of a context"""
    return 2.0 ** ((context + 0.5) / 4 - 9)


def sample_sizes(job):
    i, file = job
    tile = load(file)
    there = np.zeros((10, 2))  # levels for every row of wvt_weight and half of a row
    for s in range(1 + 3 * tile["depths"]):
        halvings = tile["depths"] - max(s - 1, 0) // 3
        depth = tile["depths"] - (s + 2) // 3
        row = 1 + (s - 1) % 3 * 3 + min(depth, 2) if s else 0
        filled = np.count_nonzero(tile["scale"][: tile["components"], s])
        rows = filled * (tile["padded_rows"] >> halvings)
        for x in range(0, tile["padded_cols"], 128):
            columns = min(tile["padded_cols"] - x, 128) >> halvings
            there[row] += rows * np.array([(columns + 1) // 2, columns // 2])
    keep = np.minimum(1, SAMPLES / np.maximum(there, 1))
    kinds = (np.float32, NEIGHBOURS), (np.int32,), (np.uint8,)
    room = 2 * keep.size * SAMPLES
    around, size, slot = sample(LIB.watch_sizes, tile, pointer(keep), i * 7919 + 13, room, kinds)
    return around, size, slot, (1 / keep).ravel()[slot >> 1].astype(np.float32)


def context_of(size):
    return np.clip(4 * np.log2(np.maximum(size, 1e-9)) + 36, 0, 63.999)


def prices(size, worth, context, low):
    """Bits of every size in every context. A geometric distribution helps where the sample has
    few"""
    bits, sizes = np.zeros((64, TOP)), np.arange(TOP)
    for c in range(64):
        raw = raw_bits(c, low)
        mean = max(size_of(c) / (1 if low else 2) / 2**raw, 0.02)
        usual = (mean / (1 + mean)) ** np.arange(16) / (1 + mean)
        here = context == c
        count = np.bincount(np.minimum(size[here] >> raw, 15), worth[here], minlength=16)
        count = count / max(worth[here].mean() if here.any() else 1, 1e-12)
        count += 30 * usual / usual.sum()
        symbol = np.minimum(sizes >> raw, 15)
        rest = 2 * np.floor(np.log2(np.maximum((sizes >> raw) - 14, 1))) + 1
        bits[c] = -np.log2(np.maximum(count / count.sum(), 1 / 4096))[symbol] + raw
        bits[c] += np.where(symbol == 15, rest, 0)
    return bits


def expect(w, around, odd):
    """The size that the weights expect, and the part of it that other subbands give"""
    own = np.where(odd[:, None], w[24:29], np.append(w[17:21], 0))
    other = around[:, 2:17] @ w[2:17] + around[:, :2] @ w[:2]
    size = np.where(odd, w[21] * other + around[:, :2] @ w[22:24], other)
    return size + (around[:, 17:] * own).sum(1), other


def find_least(cost, begin, most, args=(), bounds=None):
    """Where cost, which also gives its slope, is least after at most this many steps"""
    bounds = bounds or [(0, None)] * len(begin)
    options = {"maxiter": most}
    return minimize(cost, begin, args, "L-BFGS-B", jac=True, bounds=bounds, options=options).x


def first_guess(around, size, worth):
    """The weights if the sizes had a geometric distribution"""
    mean = np.average(around, 0, worth) + 1e-6
    around, worth = around / mean, worth / worth.sum()

    def cost(w):
        expected = around @ w + 1e-5
        p = 1 + expected
        bits = (worth * ((size + 1) * np.log(p) - size * np.log(expected))).sum()
        return bits, around.T @ (worth * ((size + 1) / p - size / expected))

    n = len(mean)
    w = find_least(cost, np.full(n, (worth * size).sum() / n + 1e-4), 200)
    return np.where(around.any(0), w / mean, 0)


def refine(w, around, size, slot, worth):
    """The weights that take the least bits, by turns with the prices that they lead to. Between two
    contexts the price goes in a line, or the search would have no slope to follow"""
    odd, quantizer, low = (slot >> 1 & 1) == 1, slot & 1, slot[0] < 4
    size = np.minimum(size if low else (size + 1) >> 1, TOP - 1)
    worth = worth / worth.sum()
    unit = np.maximum(w, 1e-3 * w.max())
    unit[21] = 1

    def cost(x, bits):
        w = x * unit
        mean, other = expect(w, around, odd)
        mean = mean + 1e-5
        at = np.clip(context_of(mean) - 0.5, 0, 62.999)
        c = at.astype(int)
        lo, hi = bits[quantizer, c, size], bits[quantizer, c + 1, size]
        slope = worth * (hi - lo) * 4 / np.log(2) / mean * ((at > 0) & (at < 62.9))
        grad = np.zeros(29)
        grad[:17] = around[:, :17].T @ (slope * np.where(odd, w[21], 1))
        grad[17:21] = around[:, 17:21].T @ (slope * ~odd)
        grad[21] = (slope * odd) @ other
        grad[22:24] = around[:, :2].T @ (slope * odd)
        grad[24:29] = around[:, 17:].T @ (slope * odd)
        return (worth * (lo + (at - c) * (hi - lo))).sum(), grad * unit

    bounds = [(0, None)] * 21 + [(0, 0.999)] + [(0, None)] * 7
    for _ in range(4):
        context = context_of(expect(w, around, odd)[0]).astype(int)
        of = [quantizer == q for q in (0, 1)]
        bits = np.stack([prices(size[q], worth[q], context[q], low) for q in of])
        w = find_least(cost, w / unit, 40, (bits,), bounds) * unit
    return w


def fit_weights(job):
    """A row of wvt_weight. Both halves of a row of levels see other subbands in the same way, up
    to a gain for the odd one"""
    around, size, slot, worth = job
    around, worth = around.astype(np.float64), worth.astype(np.float64)
    even, odd = (slot >> 1 & 1) == 0, (slot >> 1 & 1) == 1
    a = first_guess(around[even][:, :21], size[even].astype(np.float64), worth[even])
    x = around[odd]
    x = np.concatenate([(x[:, :17] @ a[:17])[:, None], x[:, :2], x[:, 17:]], 1)
    b = first_guess(x, size[odd].astype(np.float64), worth[odd])
    b[0] = min(b[0], 0.999)
    w = refine(np.concatenate([a, b]), around, size, slot, worth)
    return np.round(np.clip(w, 0, 1000) * ONE).astype(np.uint32)


def fit_all_weights(pool, tiles):
    parts = pool.map(sample_sizes, files(tiles), chunksize=8)
    own = np.repeat(np.arange(len(parts)), [len(p[1]) for p in parts])
    around, size, slot, worth = (np.concatenate([p[j] for p in parts]) for j in range(4))
    worth = worth * weigh(tiles)[own]
    jobs, chance = [], np.random.default_rng(0)
    for row in range(10):
        some = np.flatnonzero(slot // 4 == row)
        if len(np.unique(slot[some] >> 1)) < 2:  # both halves of the rows of levels
            raise SystemExit("these images are too few for the fit")
        some = np.sort(chance.choice(some, min(len(some), MOST), replace=False))
        jobs.append((around[some], size[some], slot[some], worth[some]))
    return np.stack(pool.map(fit_weights, jobs, chunksize=1))


# wvt_freq and wvt_flag, how often every symbol and every flag comes


BEHIND_FLAG = 29  # contexts that can come there, the one of WV_FLAG_LIMIT is 28


def count_symbols(file):
    """The search of the encoder asks for the prices of levels that a flag hides, so the rows
    without a flag count those too"""
    tile = load(file)
    count = symbols(tile, 1)
    count[: 128 * 16] += symbols(tile, 0)[: 128 * 16]
    return count


def round_shares(share):
    """Frequencies over 0 that add up to 2^12. What is missing goes where it costs the least"""
    f = np.maximum(1, np.floor(share * 4096 + 0.5)).astype(int)
    while f.sum() != 4096:
        d = -1 if f.sum() > 4096 else 1
        cost = -(share + 1e-9) * np.log2(np.maximum(f + d, 1) / f)
        f[np.argmin(np.where(f + d < 1, 1e300, cost))] += d
    return f


def frequencies(count):
    """A geometric distribution helps where the images have few"""
    levels, flags = count[:5120].reshape(320, 16), count[5120:5248].reshape(64, 2)
    scale = 1e8 / max(1, levels.sum())
    freq, flag = np.zeros((320, 16), int), np.zeros(64, int)
    for t in range(320):
        c, low = t % 64, t >= 256
        if 128 <= t < 256 and c >= BEHIND_FLAG:
            continue
        mean = size_of(c) / (1 if low else 2)
        mean = max(mean / 2 ** raw_bits(c, low), 0.02 if t < 128 or low else 0.3)
        usual = (mean / (1 + mean)) ** np.arange(16)
        usual /= usual.sum()
        p = levels[t] * scale + 30 * usual
        freq[t] = round_shares(p / p.sum())
    for c in range(64):
        empty = math.exp(-size_of(c))
        p = flags[c] * scale + 30 * np.array([empty, 1 - empty])
        flag[c] = min(4095, max(1, round(4096 * p[0] / p.sum())))
    return freq, flag


# the other tables, the filters, the offsets, the signs and the scales


def sample_rest(job):
    i, file = job
    tile = load(file)
    n = max(1, np.count_nonzero(tile["levels"]))
    kinds = (np.int8, SIGN_TAPS), (np.int32,), (np.uint8,), (np.uint8,)
    keep = C.c_double(min(1, 1200 / n))
    signs = sample(LIB.watch_signs, tile, keep, i * 7919 + 5, 4000, kinds)
    worth = np.full(len(signs[1]), max(1, n / 1200))
    return tile["filters"], tile["sum"], tile["count"], (*signs, worth)


def solve_taps(products, error):
    """The taps of least squares for every activity, close to 0 for one that has little to say"""
    size = np.trace(products, axis1=-2, axis2=-1) / 24
    products = products + (3e-3 * size + 1e-12)[..., None, None] * np.eye(24)
    taps = np.linalg.solve(products, error[..., None])[..., 0]
    return np.clip(np.round(taps * 256), -127, 127)


def fit_filters(products, share):
    """The products of every tile, which are divided by the error that is left in it"""
    taps = []
    for d in range(2):
        error = products[:, d, :, :, 24, 24].sum((1, 2))
        of = np.where(error > 0, share / np.maximum(error, 1e-9), 0)
        a, b = (np.tensordot(of, products[:, d, :, :, :24, at], 1) for at in (slice(24), 24))
        taps.append(solve_taps(a, b))
    return np.stack(taps)


def fit_offsets(far, count, share):
    """How far the coefficients are from their levels on average"""
    of = share / np.maximum(1, count.sum((1, 2, 3)))
    far, count = np.tensordot(of, far, 1), np.tensordot(of, count, 1)
    return np.round(np.clip(far / (count + 1e-6 * count.max()), -0.95, 0.95) * 64)


def fit_signs(around, strength, positive, worth):
    """The weights of the levels around a sign, by logistic regression"""
    x = around * (strength[:, None] / 16384.0) / 4
    worth = worth / max(worth.sum(), 1e-300)
    side = 2.0 * positive - 1

    def cost(w):
        z = side * (x @ w)
        wrong = 1 / (1 + np.exp(np.clip(z, -30, 30)))
        bits = (worth * np.logaddexp(0, -z)).sum() + 1e-7 * (w**2).sum()
        return bits, -(x.T @ (worth * side * wrong)) + 2e-7 * w

    w = find_least(cost, np.zeros(SIGN_TAPS), 200, bounds=[(None, None)] * SIGN_TAPS)
    return np.clip(np.round(w), -127, 127)


def how_often_right(sign, around, strength, positive, slot, worth):
    """For every strength of a guess, as wv_sign_strength() counts it. It never falls"""
    guess = (around * sign[slot]).sum(1)
    size = np.minimum(np.minimum(4 * np.abs(guess), 65535) * strength // 65536, 31).astype(int)
    n = np.bincount(size, worth, minlength=32)
    good = np.bincount(size, worth * ((guess >= 0) == (positive > 0)), minlength=32)
    n, good = n / n.sum() * 3e6, good / n.sum() * 3e6
    usual = 1 / (1 + np.exp(-(np.arange(32) + 0.5) / 4))
    share = np.maximum.accumulate((good + 200 * usual) / (n + 200))
    return np.clip(np.round(4096 * share), 2049, 4080)


def count_scales(tile):
    """How far the scales are from their guess, for every row of wvt_scale. The guess is the one of
    wv_guess_scale() and the row that of wv_scale_row()"""
    count, last = np.zeros((8, 16)), None
    for scale in tile["scale"][: tile["components"], : 1 + 3 * tile["depths"]].astype(int):
        count[7, int(scale.any())] += 1
        if not scale.any():
            continue
        for s, now in enumerate(scale):
            before = scale[s - 1] if s else 0
            same, old = (last[s], last[s - 1] if s else 0) if last is not None else (0, 0)
            step = int(3 * (before - old) / 4) if before and old else 0
            guess = min(63, max(1, same + step)) if same else before or 30
            depth = min(tile["depths"] - (s + 2) // 3, 4)
            row = 0 if last is None else 2 + depth if same else 1
            d = now - guess
            count[row, min(2 * d if d > 0 else 1 - 2 * d, 15) if now else 0] += 1
        last = scale
    return count


def scale_frequencies(count):
    out = np.zeros((8, 16), int)
    for k, n in enumerate((16,) * 7 + (2,)):
        share = count[k, :n] / max(count[k].sum(), 1e-300) + 2e-4
        c = np.maximum(1, np.round(share / share.sum() * 1e6)).astype(int)
        out[k, :n] = 1 + c * (65536 - n) // c.sum()
        out[k, np.argmax(c)] += 65536 - out[k].sum()
    return out


def fit_rest(pool, tiles):
    even = weigh(tiles)
    size = np.array([t["size"] for t in tiles])
    share = even * size / (even * size).sum()
    parts = pool.map(sample_rest, files(tiles), chunksize=8)
    products, far, count = (np.stack([p[j] for p in parts]).astype(np.float64) for j in range(3))
    signs = [np.concatenate([p[3][j] for p in parts]) for j in range(5)]
    signs[4] = signs[4] * np.repeat(even, [len(p[3][1]) for p in parts])
    around, strength, positive, slot, worth = signs
    around = around.astype(np.float64)
    each = [slot == s for s in range(12)]
    sign = np.stack([fit_signs(around[q], strength[q], positive[q], worth[q]) for q in each])
    scales = sum(count_scales(t) * w for t, w in zip(tiles, even, strict=True))
    return {
        "filter": fit_filters(products, share),
        "offset": fit_offsets(far, count, share),
        "sign": sign.reshape(4, 3, SIGN_TAPS),
        "right": how_often_right(sign, around, strength, positive, slot, worth),
        "scale": scale_frequencies(scales),
        "inverse": np.minimum(65535, np.round(2**14 / size_of(np.arange(64)))),
    }


# the file


HEAD = """\
// The numbers of the codec that were fitted to many satellite images. Most of
// them say how often a value comes, so that common values take few bits, as the
// common letters have the short signs in Morse code. The encoder and the
// decoder both read them here and no frame brings them along. They are part of
// the format, and a frame needs the numbers that it was written with.
//
// tools/wavelet_tables/train.py writes this file, so do not edit it. README.md
// there tells how the numbers were found.
//
// A context, 0 to 63, stands for the magnitude that a level is expected to
// have. Four contexts double it, and context 36 is for a magnitude of 1.

#ifndef GEOZL_WAVELET_DECODE_TABLES_H
#define GEOZL_WAVELET_DECODE_TABLES_H

#include <stdint.h>

#define WVT_LOW 256 // the first row of wvt_freq for the low band
#define WVT_SIGN_TAPS 21

"""
# What stands above every table, with lines of 77 columns at most
NOTES = {
    "freq": """
How often each of the 16 symbols of a magnitude comes, of 2^12. Outside the
low band a symbol is half the magnitude, rounded up. Symbol 15 is for 15 and
all above it. Large contexts leave the lowest bits out of the symbol, so it
is small again there. A level has the row of its context, plus

    0  when its quantizer has the even magnitudes
   64  when its quantizer has the odd magnitudes
  128  as 0, in an octet that has a flag
  192  as 64, in an octet that has a flag
  256  in the low band, and for the vectors of the tile header

An octet is eight levels of the even or of the odd columns of a row. Only one
that is expected to be almost empty has a flag. No context over 28 comes
there, so the rows after it are zeros.""",
    "flag": """
How often the flag of an octet says that all its levels are 0, of 2^12, by the
context of the sum of the eight magnitudes that are expected""",
    "weight": """
How much each neighbour counts in the magnitude that a level is expected to
have, in 2^-20. context_weights.h says which one has which column. Row 0 is
for the low band, 1 to 3 for HL, 4 to 6 for LH and 7 to 9 for HH. Every three
are for depth 0, depth 1 and all the others.""",
    "scale": """
How often a scale is this far from its guess, of 2^16. tile_header.c has the
guess. Symbol 0 is a subband without levels and 1 a right guess, 2 and 3 are
one more and one less, 4 and 5 two more and two less, and so on. Symbol 15 is
for any other scale. The row is

  0       when no component before has levels
  1       when the last one that has levels has none in this subband
  2 to 6  when it has some there, for depths 0, 1, 2, 3 and all the others
  7       for another question, whether a component has any levels, 0 or 1""",
    "sign": """
The weights of the 21 levels around that guess the sign of a level, in 1/64.
The first index is the depth, with 3 for all from there on. The second one is
for HL, LH and HH. wv_sign_input() of levels.h says which level has which
column.""",
    "inverse": """
One over the magnitude that a context stands for, in 2^-14. This one was not
fitted, it follows from what a context is.""",
    "right": """
How often the guess of a sign is right, of 2^12, by its strength. Strength s
is for odds of about e^(s / 4) to 1.""",
    "offset": """
What a coefficient has over its level on average, in 1/64, or under it when
negative. The first index is the quantizer, 0 for the even magnitudes. The
second one is the context over 4. The columns are for magnitudes 1 and 2, 3
and 4, and the larger ones.""",
    "filter": """
The taps of the constant filters, in 1/256. They correct a component when the
wavelet has put it together at half of its size, index 0, and at a quarter,
index 1. The second index is the component, with 2 for all from there on. The
third one is the activity. Each row has 12 taps for pairs of neighbours, and
12 for the same pairs with their differences clipped.""",
}
ROWS = [  # of wvt_freq, how many and what they are for
    (0, 64, "even magnitudes"),
    (64, 64, "odd magnitudes"),
    (128, BEHIND_FLAG, "even magnitudes, in an octet with a flag"),
    (192, BEHIND_FLAG, "odd magnitudes, in an octet with a flag"),
    (256, 64, "low band"),
]


def comment(text):
    return "".join(f"// {line}".rstrip() + "\n" for line in text.strip("\n").split("\n"))


def wrap(text, first, rest):
    return textwrap.fill(text, 80, initial_indent=first, subsequent_indent=rest)


def braces(a, pad):
    if a.ndim > 1:
        return pad + "{\n" + ",\n".join(braces(x, pad + " ") for x in a) + "}"
    return wrap("{" + ", ".join(map(str, a)) + "}", pad, pad + " ")


def numbers(name, a):
    """What goes between the braces of a table"""
    if name == "freq":  # the rows that are zeros stay out
        out = []
        for at, n, note in ROWS:
            rows = [braces(row, "") for row in a[at : at + n]]
            rows[0] = f"[{at}] = {rows[0]}"
            out.append(f"    // {note}\n" + "".join(f"    {row},\n" for row in rows))
        return "".join(out)
    if a.ndim == 1:
        return wrap(", ".join(map(str, a)), " " * 4, " " * 4)
    return ",\n".join(braces(x, " " * 4) for x in a)


def write(tables, path):
    out = [HEAD]
    for name, (kind, shape) in TABLES.items():
        size = "".join(f"[{n}]" for n in shape)
        out.append(comment(NOTES[name]))
        out.append(f"static const {kind.__name__}_t wvt_{name}{size} = {{\n")
        out.append(numbers(name, np.round(tables[name]).astype(int)) + "};\n\n")
    out.append("#endif // GEOZL_WAVELET_DECODE_TABLES_H\n")
    pathlib.Path(path).write_text("".join(out))


# rounds


def jobs_of(data, work):
    """The same tensors at the same errors in every round"""
    chance, jobs = np.random.default_rng(11), []
    paths = sorted(p for name in PRODUCTS for p in (data / name).glob("*/*.npy"))
    for path in paths:
        product, place = path.parts[-3:-1]
        for grade in range(3):
            error = math.exp(chance.uniform(*np.log(ERRORS[grade : grade + 2])))
            out = f"{work}/{len(jobs)}"
            os.makedirs(out)
            jobs.append((path, product, place, grade, error * PRODUCTS[product][0], out))
    if not jobs:
        raise SystemExit(f"no tensors in {data}/<product>/<place>/*.npy")
    return jobs


def apart(place):
    return sum(place.encode()) % 5 == 0


def report(said, turn, hold):
    """What the tensors take with these tables"""
    for held in (False, True) if hold else (False,):
        size = {}
        for (product, place, _), n, _ in said:
            if not hold or apart(place) == held:
                size[product] = size.get(product, 0) + n / 1e6
        note = f"after round {turn}" if turn else "before"
        note += ["", ", places of the fit", ", places apart"][hold + held]
        print(note, *[f"{k} {v:.3f} MB" for k, v in sorted(size.items())], flush=True)


def fit(tables, tiles, pool):
    """New tables from the levels that the ones there gave. The symbols come last, because the new
    weights change the contexts"""
    with pool(tables) as workers:
        rest = fit_rest(workers, tiles)
        tables = {**tables, "weight": fit_all_weights(workers, tiles)}
    with pool(tables) as workers:
        parts = workers.imap(count_symbols, [t["file"] for t in tiles], chunksize=4)
        count = sum(c * w for c, w in zip(parts, weigh(tiles), strict=True))
    freq, flag = frequencies(count)
    return {**tables, **rest, "freq": freq, "flag": flag}


def train(a, tables, library, work):
    jobs = jobs_of(a.data, work)

    def pool(tables):
        return multiprocessing.Pool(a.jobs, start, (library, tables))

    for turn in range(a.rounds + 1):
        with pool(tables) as workers:
            said = workers.map(compress, jobs, chunksize=1)
        report(said, turn, a.apart)
        if turn == a.rounds:
            return tables
        fitted = [more for (_, place, _), _, more in said if not (a.apart and apart(place))]
        tables = fit(tables, [t for more in fitted for t in more if t["size"] > 60], pool)


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("data", type=pathlib.Path, nargs="?", help="without it the numbers stay")
    p.add_argument("--rounds", type=int, default=3)
    p.add_argument("--jobs", type=int, default=os.cpu_count())
    p.add_argument("--apart", action="store_true", help="leave every fifth place out of the fit")
    p.add_argument("--work", help="folder for the levels, a few gigabytes for some hundred images")
    p.add_argument("--output", type=pathlib.Path, default=OUTPUT)
    a = p.parse_args()
    with tempfile.TemporaryDirectory(dir=a.work) as work:
        library = build(work, a.jobs)
        tables = start(library)
        if a.data:
            tables = train(a, tables, library, work)
    write(tables, a.output)


if __name__ == "__main__":
    main()
