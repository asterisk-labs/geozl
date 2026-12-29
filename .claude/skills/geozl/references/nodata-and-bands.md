# NoData, NaN, sentinels and bands

Sources are `core/src/codecs/nodata/` (codec and `spec.md`), `core/src/api/chain_graph.c`,
`bindings/python/geozl/_dtype.py` (`nodata_bits`) and `core/src/common/raster.h`.

## Contents

1. `Nodata` in a chain
2. What the nodata codec does
3. NoData with bounded error
4. Low-level `Nodata` node
5. Bands and `axis`
6. Geometry inside the frame

## 1. `Nodata` in a chain

`Nodata(value)` goes first. `profile(..., nodata=value)` puts it in front of every chain.

| You write | What is masked |
| --- | --- |
| `Nodata()`, `Nodata(float("nan"))` | every NaN of a float tile |
| `Nodata(-9999)` | the samples with that bit pattern at the dtype of the tile |
| nothing, lossless chain | nothing. A NaN is stored bit for bit as any other sample |
| nothing, chain with a quantizer | the NaNs of a tile that has them |

- The value must be one real number. A string, a bool or a complex raises `TypeError` when the
  codec is made. The chain does not know the dtype, so `compress` raises the `ValueError` for a
  value the dtype cannot hold, `Nodata(3.5)` or `Nodata()` on integers, `Nodata(-9999)` on
  `uint16`, `Nodata(1e300)` on `float32`.
- `Wavelet` has a sample without data of its own, 0 in `uint16` and -32768 in `int16`, and
  `Nodata` before it names another one (`lossy.md` section 9).
- `float16` has no sentinel support; NaN still works.
- The dtype must be one of the 11 geozl dtypes (not `bool`, not complex).
- `int64` and `uint64` sentinels above `2^53` work.
- Floats compare bits, so `-0.0` and `0.0` are different sentinels.

A sentinel that a lossless tile does not contain costs almost nothing. The mask is all valid and
codes to a few dozen bytes, so one chain can serve a whole product. After a quantizer, valid
samples within its reach of the sentinel write side codes into the mask, so a sentinel inside
the data range can add real size even when no sample equals it. A sentinel far outside the data
stays cheap.

## 2. What the nodata codec does

CTid `0x72D70C`. One numeric stream in, two out.

- `values`, the tile with every hole filled, sent down the rest of the chain.
- `mask`, one byte per sample, `0` for NoData, nonzero for valid, sent to OpenZL generic
  compression.
- The header holds the NoData bit pattern at the element width (plain form), or the pattern
  followed by its neighbour above, below and the other signed zero (guarded form,
  `4 * eltWidth` bytes). The length tells a reader which form it holds.

Fill rule, row by row: a hole takes the last valid sample to its left in the same row; a hole
that opens a row takes the (already filled) sample above; a hole that opens the first row takes
zero. Predictors therefore see a continuous surface instead of a cliff.

Decode: `out[i] = mask[i] == 0 ? pattern : values[i]`.

**Guarded form.** Sentinels use mask codes 1 (above), 2 (below) and 3 (the other signed zero).
When a quantized value matches the sentinel, the decoder uses the adjacent value named by the
mask. A chain records sides only within the reach of its quantizer, 0 for lossless, `V` for
`QuantLinear`, `p|S|/(1-p)` for `QuantLog`, and the corresponding root for `QuantSqrt`. The
low-level node records every side. NaN uses the plain form.

The header stores the first NaN pattern. In a lossless chain only NaNs with that payload are
masked; other payloads pass through the value stream, so every bit comes back exact. Before a
quantizer every NaN is masked, and all of them decode with the first payload.

Frames written before the lossless payload fix may have masked every NaN and restored them all
with the first payload. Their content checksum fails; `verify=False` reads the frame, but the
discarded payloads cannot be recovered. Re-encode from the source data.

`inf` and `-inf` are values, not holes, unless they are the sentinel.

The codec refuses an empty tile, so a chain leaves it out there.

## 3. NoData with bounded error

```python
import geozl

chain = geozl.chain(
    geozl.Nodata(-9999),
    geozl.QuantLinear(0.5),
    geozl.Planar(),
    geozl.openzl.Zigzag(),
    geozl.openzl.TransposeSplit(),
    geozl.openzl.Entropy(),
)
```

- The sentinel stays out of the grid and of the `QuantSqrt` fit, so a tile with holes gets the
  same grid as its valid samples. A tile made only of holes is quantized as zeros, the values
  that fill them.
- Hole positions decode exactly to the sentinel or NaN; the bound applies to valid samples.
- A float tile may have a sentinel and NaN at once. `Nodata(-9999)` marks one and the quantizer
  the other.
- Filled values stay inside the grid because the fill copies valid neighbours.

## 4. Low-level `Nodata` node

```python
import numpy as np
import openzl.ext as zl
import geozl

W = tile.shape[1]
c = zl.Compressor()
values = geozl.lossless.Planar(W)(c, zl.nodes.Zigzag()(c, zl.graphs.Compress()(c)))
start = geozl.lossless.Nodata(W, value=-9999.0, dtype=np.float32)(
    c, values, zl.graphs.Compress())          # (compressor, values_successor, mask_successor)
c.select_starting_graph(start)
```

- `Nodata(width, value=None, dtype=None)`: `value=None` is NaN mode; a sentinel needs `dtype`
  because its bit pattern depends on the type, and because the guard reads the samples at that
  type. A stream of another width is refused.
- Sentinels use the guarded form from section 2. A chain supplies its reach; the low-level node
  records every side.
- The two successors may be `GraphID`s or unbound graphs such as `zl.graphs.Compress()`.

## 5. Bands and `axis`

On a `(B, Y, X)` cube the predictors stay inside each band by default, and `axis=0` takes the
same pixel of the band before in place of the row above.

```python
inside = geozl.chain(
    geozl.Planar(),
    geozl.openzl.Zigzag(),
    geozl.openzl.Entropy(),
)
across = geozl.chain(
    geozl.Planar(axis=0),
    geozl.openzl.Zigzag(),
    geozl.openzl.Entropy(),
)
frames = [geozl.compress(band, inside) for band in cube]     # one frame per band
```

The band before helps when bands look alike sample for sample and hurts when they differ in
scale. `profile(cube)` tries both. `Delta(axis=0)` subtracts the band before alone. One frame
per band gives random access by band.

`(T, B, Y, X)` works the same way. `axis=0` is the time step before, `axis=1` the band before,
and the default restarts at every band of every step.

## 6. Geometry inside the frame

A predictor header carries a row width and, when it is above one, a plane count. For a shape `s`
and an axis `k`, the width is the product of `s[k+1:]` and there are as many planes as the
product of `s[:k]`. So `axis=0` on `(B, Y, X)` is one plane with rows of `Y * X` samples.

| Codec | Restarts |
| --- | --- |
| `planar`, `planar_zigzag_pfor`, `planar_zigzag_lanes`, `delta_n`, `average`, `med`, `wp_static` | at each plane. `wp_static` shares one set of weights across planes, `planar_zigzag_pfor` also restarts every 16 rows and at every strip edge |
| `delta_w` | at each row, and takes no plane count (`DeltaW(width, planes=2)` raises `TypeError`) |

`Delta(axis=k)` writes `delta_w` when the width is 1 and `delta_n` otherwise. Low-level C nodes
quietly treat an invalid plane layout as one plane, and store a row width of 0 or wider than the
stream as one row.
