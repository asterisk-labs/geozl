# Recipes: grammar, predictors, terminals

The recipe grammar lives in `core/src/2d/2d.c` (`candidate_name`, `build_candidate`,
`geozl_2d_grid_c`). Python only forwards the string.

## Contents

1. Grammar and the full pipeline
2. Predictors
3. Terminals
4. Which recipes run at which element width
5. Fused codecs behind recipe names
6. Reading a profile and picking a row
7. Heuristics

## 1. Grammar and the full pipeline

```text
<predictor>>zigzag><terminal>     predictor in delta_w, delta_n, planar, med, average, wp_static
delta_1d><terminal>               OpenZL integer delta, no zigzag
id><terminal>                     no predictor
tokenize><any of the above>       sorted value table first, then the recipe on the indices
```

`<terminal>` is one of `entropy`, `field_lz`, `zstd`, `categorical`,
`transpose>entropy`, `transpose>zstd`, `pfor`, `lanes`, `sparse`.

That gives 72 candidates before width filtering. A 1-byte grid offers 56, a
2-byte grid 72, and 4- and 8-byte grids 56. Anything else, such as
`planar>entropy`, `id>zigzag>entropy` or `planar_zigzag>entropy`, is
`unknown method`.

The graph `geozl.graph` builds around a recipe:

```text
[nodata] -> [quantizer] -> [tokenize] -> [predictor -> zigzag] -> terminal
   |                            |
   |                            +-> sorted table -> OpenZL numeric graph
   +-> validity mask -> OpenZL generic compression
```

- `tokenize` appears only when the recipe starts with `tokenize>`. It is OpenZL's
  numeric tokenize with a sorted table, so readers need no GeoZL decoder for it. The
  indices take 1 byte up to 256 distinct values, 2 up to 65536 and 4 beyond; the
  `transpose` terminals are refused at build, and `entropy` and `categorical` refuse a
  tile with more than 65536 values at compress. It is for lossless use: after a
  quantizer the values are already small integers. `profile` does not try it.

- `nodata` appears only when `nodata=` is set or NaN is detected.
- The quantizer appears only when `error=` is lossy. It runs **before** the predictor,
  so predictors and packers see small integer indices, not floats.
- Zigzag folds signed residuals to unsigned (`0, -1, 1, -2 -> 0, 1, 2, 3`).

## 2. Predictors

`W`, `N`, `NW`, `NE`, `NN` are reconstructed neighbours; missing neighbours are zero.
All arithmetic wraps at the element width, so floats and signed integers round-trip
bit for bit through their integer representation.

| Name | Prediction | Planes | Good for |
| --- | --- | --- | --- |
| `planar` | `W + N - NW` | yes | smooth 2-D gradients; a perfect plane becomes zeros |
| `delta_w` | `W` | no (reads left only) | fields smooth west to east |
| `delta_n` | `N` | yes | fields smooth north to south |
| `med` | JPEG-LS median edge detector: `min(W,N)` if `NW >= max(W,N)`, `max(W,N)` if `NW <= min(W,N)`, else `W + N - NW` | yes | rasters with sharp edges |
| `average` | `floor((W + N) / 2)` computed without overflow | yes | surfaces varying in both directions without strong edges |
| `wp_static` | `W + ((cN*N + cNW*NW + cNE*NE + cNN*NN + round) >> shift)`, four int16 weights and a shift fitted once per tile and stored in the header | yes (one weight set for all planes) | when a learned fixed predictor beats the simple ones; the trainer keeps the planar weights `(1, -1, 0, 0)` unless a fit lowers its residual entropy estimate |
| `delta_1d` | OpenZL `DELTA_INT` over the flat stream | n/a | 1-D-like data, fast decode |
| `id` | none | n/a | baseline, noise, data already decorrelated |

`profile(prior=...)` restricts the sweep to one predictor plus `id`.

## 3. Terminals

| Terminal | What it does | Element widths | Notes |
| --- | --- | --- | --- |
| `entropy` | OpenZL adaptive FSE or Huffman on the numeric stream | 1, 2 (refused above at build) | |
| `field_lz` | OpenZL field-aware LZ on the numeric stream | 1, 2, 4, 8 | catches repetition entropy misses |
| `zstd` | numeric to serial little endian, then Zstandard | 1, 2, 4, 8 | |
| `categorical` | one pass counts the dominant value's share: all equal goes to `constant`, above 0.95 to `field_lz`, else `entropy`; the frame records the arm | 1, 2 (refused above at build) | cloud masks sit near 0.97, land cover near 0.50 |
| `transpose>entropy` | split elements into byte lanes (low byte first), entropy per lane | 2, 4, 8 (refused at 1) | the byte shuffle of blosc |
| `transpose>zstd` | byte lanes, Zstandard per lane | 2, 4, 8 (refused at 1) | `id>transpose>zstd` is the blosc-style baseline |
| `lanes` | split elements into byte lanes and code each lane with PivCo Huffman or byte PFOR, whichever is smaller | 1, 2, 4, 8 | writes CTid `0x72D713`, except the fused planar recipe; the layout does not depend on OpenZL selecting FSE, bit-pack or store; writes OpenZL format 27 |
| `sparse` | `sparse_num` when one value has a strict majority; otherwise `entropy`, or the numeric graph above 2 bytes | 1, 2, 4, 8 | useful for class maps; writes OpenZL format 27 |
| `pfor` | blocks of 256 packed at the bit width with the smallest estimated size, overflowing values patched as exceptions | 1, 2, 4, 8 | very fast decode; cost grows with residual magnitude, so it pairs well with integer quantizer indices |

## 4. Which recipes run at which element width

| Element width | Names in the grid | Usable in `compress` | Excluded |
| --- | --- | --- | --- |
| 1 byte (`uint8`, `int8`, `bool`) | 56 | 56 | the three `transpose` terminals |
| 2 bytes (`uint16`, `int16`, `float16`) | 72 | 72 | none |
| 4 bytes (`uint32`, `int32`, `float32`) | 56 | 56 | `categorical` and plain `entropy`, both refused at build |
| 8 bytes (`uint64`, `int64`, `float64`) | 56 | 56 | same as 4 bytes |

With the default `prior="planar"` the sweep has 14, 18, 14 and 14 names
respectively.

## 5. Fused codecs behind recipe names

The planar recipes do not build separate `planar` and `zigzag` nodes:

| Recipe | Codec actually written |
| --- | --- |
| `planar>zigzag>pfor` | `planar_zigzag_pfor` (CTid `0x72D710`) into `store`; its own layout of 16-row bands cut into strips, not `planar_zigzag` then `pfor` |
| `planar>zigzag>lanes` | `planar_zigzag_lanes` (CTid `0x72D712`) |
| any non-planar recipe ending in `lanes` | its predictor nodes, then `lanes` (CTid `0x72D713`) |
| any other `planar>zigzag>...` | `planar_zigzag` (CTid `0x72D70F`) then the terminal |
| `med>zigzag>...` | `med_zigzag` (CTid `0x72D711`) then the terminal |
| every other predictor | predictor node, then OpenZL `zigzag`, then the terminal |

A reader needs the decoder for each of these CTids (`compatibility.md`).

## 6. Reading a profile and picking a row

```python
rows = geozl.profile(sample, prior=None, reps=5)
best_ratio = rows[0]["graph"]

def front(rows, speed="decode_mbps"):
    """Rows nothing else beats on both ratio and speed."""
    keep, fastest = [], 0.0
    for row in rows:                      # already sorted by ratio
        if row[speed] > fastest:
            keep.append(row)
            fastest = row[speed]
    return keep

for row in front(rows):
    print(f"{row['graph']:36} {row['ratio']:6.2f}x {row['decode_mbps']:8.0f} MB/s")
```

- Profile a representative tile: same dtype, same row width, same NoData and the
  same `error` you will build with. `bytes` is exact for that tile.
- Ranking is by ratio; the smallest frame is often not the fastest decode.
- Use `reps` of 3 to 5 and compare speeds within one run on one machine.
- Any row's `graph` string is valid for `geozl.graph`.
- Reference point from the project docs: a 512 x 512 int16 Copernicus GLO-30 tile
  (French Alps near Albertville) reaches 4.50x lossless with `planar>zigzag>transpose>entropy`, and
  11.12x with `error=4`.

## 7. Heuristics

These explain rankings; they do not replace `profile`.

- Continuous physical fields (elevation, temperature, reflectance) reward
  `planar`, `med`, `average` or `wp_static`. Noisy data narrows the gap to `id`.
- After a quantizer, integer indices are small, so `pfor` and transpose terminals gain
  a lot (on the project benchmark `planar>zigzag>pfor` went from 4.08x to 9.37x at
  `MAX_ERROR=100` when integer frames started storing indices).
- Categorical rasters (masks, classes) prefer `categorical`, `entropy` or `field_lz`
  over spatial prediction.
- Multi-byte floats without quantization rarely have repeated byte patterns; lane
  transposition helps because sign and exponent bytes are predictable.
- LZ terminals (`zstd`, `field_lz`) win when exact runs repeat (constant regions,
  filled NoData).
