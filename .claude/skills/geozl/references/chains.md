# Chains, the codecs and their order

A chain is a list of codecs that a tile goes through in order. The rules live in
`core/src/api/chain.c`, the graph that a chain becomes in `core/src/api/chain_graph.c`, and
the Python classes in `bindings/python/geozl/_chain.py`.

## Contents

1. Rules
2. The codecs
3. Predictors and `axis`
4. The codecs that end a chain
5. Chains that become one codec, and GPUs
6. Reading a profile and picking a row
7. Heuristics

## 1. Rules

```python
from geozl import Nodata, Planar, QuantLinear, Transpose, Entropy, Zigzag

chain = geozl.chain(Nodata(-9999), QuantLinear(2), Planar(), Zigzag(), Transpose(), Entropy())
```

`geozl.chain` checks only what holds for every tile.

- 1 to 64 codecs, and the last one, and no other, ends the chain.
- `Nodata` goes first, because it looks for a value of the tile.
- A quantizer or an `Ec` codec goes first or right after `Nodata`, because its error is in
  units of the tile.
- The bounds are valid numbers.

Any other order builds, also with a codec twice. A chain without `Zigzag()` is another
graph and not an error, but its frames are larger, because small negative differences are
large unsigned numbers.

`geozl.compress` checks the rest against each tile, the axis, the sample width and the
bands of an `Ec` codec. A chain holds no state and does not depend on a tile. One chain
serves every tile whose shape and dtype its codecs accept.

## 2. The codecs

| Codec | What it does |
| --- | --- |
| `Nodata(value)` | masks the samples equal to `value` and fills their place, `nodata-and-bands.md`. `Nodata()` masks every NaN |
| `QuantLinear(2)`, `QuantLog("1%")`, `QuantSqrt(1, a=4, b=1)` | bound the error of each sample, `lossy.md` |
| `Tokenize()` | replaces each value by its index in a table sorted by unsigned bit pattern. The indices take 1, 2 or 4 bytes. It is OpenZL's own tokenize, it suits lossless data with few distinct values, and `profile` does not try it |
| `Delta()`, `Planar()`, `Med()`, `Average()`, `WpStatic()` | subtract a prediction, section 3 |
| `Zigzag()` | folds signed differences to unsigned numbers, 0, -1, 1, -2 to 0, 1, 2, 3 |
| `Transpose()` | puts the first byte of every sample together, then the second, and so on, low byte first. The rest of the chain takes each stream. It does not swap axes. Samples of 1 byte pass as they are |
| `Entropy()`, `Zstd()`, `FieldLz()`, `Categorical()`, `Sparse()`, `Pfor()`, `Lanes()` | end a chain, section 4 |
| `EcL1C(rmse=20)`, `EcL2A`, `EcLandsatL1`, `EcLandsatL2` | all the bands of a satellite image, end a chain, `lossy.md` section 9 |

## 3. Predictors and `axis`

`W` is the sample before in the row, `N` the one before along `axis`, `NW` the one before
both. A neighbour outside the tile counts as zero. The arithmetic wraps at the sample width,
so floats and signed integers round-trip bit for bit as integers.

| Codec | Subtracts | Good for |
| --- | --- | --- |
| `Planar()` | `W + N - NW` | smooth surfaces. A perfect plane becomes zeros |
| `Delta()` | the sample before along `axis`, by default `W` | data smooth in one direction |
| `Med()` | the median edge detector of JPEG-LS, `min(W,N)` if `NW >= max(W,N)`, `max(W,N)` if `NW <= min(W,N)`, else `W + N - NW` | sharp edges |
| `Average()` | `floor((W + N) / 2)` | noisy or textured surfaces |
| `WpStatic()` | `W + ((cN*N + cNW*NW + cNE*NE + cNN*NN + round) >> shift)`, with weights fitted once per tile and stored in the header | a dominant direction. It keeps the weights of `Planar` unless a fit lowers its estimate of the residual entropy |

`axis` counts the axes of the tile as NumPy does. It is -1 in `Delta` and -2, the row above,
in the others. On a `(bands, rows, columns)` tile `axis=0` takes the same pixel of the band
before. Along the last axis there is one neighbour, so use `Delta()` there. It is also the
one for a tile of one axis.

R and Julia count from 1 and in the order of their arrays. `Delta()` has `axis = 1`, the
others `axis = 2`, and `axis = 3` is the band before.

## 4. The codecs that end a chain

| Codec | What it does | Sample widths |
| --- | --- | --- |
| `Entropy()` | FSE or Huffman, whichever OpenZL picks | 1, 2 |
| `Zstd()` | Zstandard on the little-endian bytes | 1, 2, 4, 8 |
| `FieldLz()` | OpenZL's LZ over samples, for repetition that entropy misses | 1, 2, 4, 8 |
| `Categorical()` | one pass measures the share of the most frequent value. A constant tile goes to `constant`, a share above 0.95 to `FieldLz`, the rest to `Entropy` | 1, 2 |
| `Sparse()` | `sparse_num` when one value has more than half of the samples, else `Entropy`, or OpenZL's numeric graph above 2 bytes. Writes OpenZL format 27 | 1, 2, 4, 8 |
| `Pfor()` | blocks of 256 at the bit width with the smallest estimated size, with the values that overflow it patched | 1, 2, 4, 8 |
| `Lanes()` | byte lanes, each with PivCo Huffman or byte PFOR, whichever is smaller. Writes OpenZL format 27 | 1, 2, 4, 8 |

Put `Transpose()` before `Entropy()` or `Categorical()` for wider samples.
`Transpose(), Zstd()` is the baseline of blosc.

## 5. Chains that become one codec, and GPUs

A chain that ends in `Planar(), Zigzag(), Pfor()` or `Planar(), Zigzag(), Lanes()` is stored
with a joined codec, on any `axis`. Every other codec of a chain is a node of its own.

| End of the chain | Codec in the frame | CTid |
| --- | --- | --- |
| `Pfor()` | `pfor` | `0x72D70D` |
| `Lanes()` | `lanes` | `0x72D713` |
| `Planar(), Zigzag(), Pfor()` | `planar_zigzag_pfor` | `0x72D710` |
| `Planar(), Zigzag(), Lanes()` | `planar_zigzag_lanes` | `0x72D712` |
| an `Ec` codec | `wavelet` | `0x72D784` |

A GPU decodes a frame of one chunk with one of these five codecs and no other. So a
quantizer, `Nodata` or `Tokenize` in the chain sends its frames to the CPU. `Pfor` takes 1-
or 2-byte samples there and `Lanes` up to 4 bytes. The `gpu` key of a profile row and
`geozl_2d_chain_on_gpu_c` say it for a chain and a dtype. `Nodata(0)` before an `Ec` codec
adds nothing, because those codecs already give every 0 back.

A reader needs the decoder of each CTid, `compatibility.md`.

## 6. Reading a profile and picking a row

```python
rows = geozl.profile(sample, full=True, reps=5)
best_ratio = rows[0]["chain"]

def front(rows, speed="decode_mbps"):
    """Rows nothing else beats on both ratio and speed."""
    keep, fastest = [], 0.0
    for row in rows:                      # already sorted by ratio
        if row[speed] > fastest:
            keep.append(row)
            fastest = row[speed]
    return keep

for row in front(rows):
    print(f"{row['chain']!r:60} {row['ratio']:6.2f}x {row['decode_mbps']:8.0f} MB/s")
```

- By default it tries every end that takes the sample width, alone and after `Planar`, from
  the row above and from the band before. `full=True` adds the other predictors.
  A 2-D `uint16` tile gives 18 rows and 63 with `full`, other widths 14 and 49. Three axes
  give 27 and 108, and 21 and 84.
- Profile a representative tile with the `error` and `nodata` you will use. `bytes` is exact
  for that tile.
- The rows go by ratio, and the smallest frame is often not the fastest to decode. On a CPU
  `Lanes` and `Pfor` usually decode faster than `Entropy` for a somewhat larger frame. In
  WebAssembly `Lanes` is the slower one.
- Use `reps` of 3 to 5 and compare speeds within one run on one machine.
- A 512 x 512 int16 Copernicus GLO-30 tile of the French Alps near Albertville reaches 4.50x
  lossless with `Planar(), Zigzag(), Transpose(), Entropy()`, and 11.12x with `error=4`.

## 7. Heuristics

These explain rankings; they do not replace `profile`.

- Continuous fields such as elevation, temperature or reflectance reward `Planar`, `Med`,
  `Average` or `WpStatic`. Noise narrows the gap to no predictor at all.
- After a quantizer the indices are small, so `Pfor` and the ends with `Transpose` gain a lot.
- Masks and classes prefer `Categorical`, `Entropy` or `FieldLz` over a predictor.
- Floats without a quantizer rarely repeat byte patterns. `Transpose` helps because the sign
  and exponent bytes are predictable.
- `Zstd` and `FieldLz` win when exact runs repeat, as in constant regions and filled holes.
