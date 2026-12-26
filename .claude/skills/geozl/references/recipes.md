# Recipes: grammar, predictors, terminals

The recipe grammar lives in `core/src/api/2d.c` (`candidate_name`, `build_candidate`,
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
pfor | lanes | planar_zigzag_pfor | planar_zigzag_lanes    one GeoZL codec
tokenize><any of the above>       sorted value table first, then the recipe on the indices
ec-l1c, ec-l2a, ec-landsat-l1, ec-landsat-l2
                                  all the bands of a satellite image, only with WAVELET:RMSE=V
```

The `ec` names are in `core/src/api/products.c` and `lossy.md` section 10 describes them.

`<terminal>` is one of `entropy`, `field_lz`, `zstd`, `categorical`,
`transpose>entropy`, `transpose>zstd`, `pfor`, `lanes`, `sparse`.
With `id` or `planar`, the `pfor` and `lanes` terminals are the four
single-codec names. An arrow means a graph, which decodes on the CPU.

That gives 72 candidates before width filtering. A 1-byte grid offers 56, a
2-byte grid 72, and 4- and 8-byte grids 56. Anything else, such as
`planar>entropy` or `id>zigzag>entropy` is `unknown method`.

The graph `geozl.graph` builds around a recipe:

```text
[nodata] -> [quantizer] -> [tokenize] -> [predictor -> zigzag] -> terminal
   |                            |
   |                            +-> sorted table -> OpenZL numeric graph
   +-> validity mask -> OpenZL generic compression
```

- `tokenize>` runs the recipe on indices into a table sorted by unsigned bit
  pattern. It uses OpenZL's own tokenize and adds no GeoZL codec, so a reader
  that decodes the rest of the recipe can decode these frames. Indices use 1,
  2 or 4 bytes. `graph` refuses `transpose` and, on 4- or 8-byte data,
  `entropy` and `categorical`. It suits lossless data with few distinct
  values. `profile` does not try it.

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
| `lanes` | split elements into byte lanes and code each lane with PivCo Huffman or byte PFOR, whichever is smaller | 1, 2, 4, 8 | writes CTid `0x72D713`; the layout does not depend on OpenZL selecting FSE, bit-pack or store; writes OpenZL format 27 |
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

The counts include the four single-codec recipes. For GPU decoding, the pfor
recipes take 1- or 2-byte samples and the lanes recipes take up to 4 bytes.
Wider samples decode on the CPU.

## 5. Single-codec recipes and graphs

Each single-codec recipe writes the codec with the same name. The two planar
codecs fuse prediction, Zigzag and the terminal.

| Recipe and codec | CTid |
| --- | --- |
| `pfor` | `0x72D70D` |
| `lanes` | `0x72D713` |
| `planar_zigzag_pfor` | `0x72D710` |
| `planar_zigzag_lanes` | `0x72D712` |

`planar_zigzag_pfor` has its own layout of 16-row bands cut into strips. Other
predictor and Zigzag recipes write separate nodes. A `tokenize>` prefix,
`nodata=` or `error=` adds a codec, so the frame decodes on the CPU. A GPU also
needs the frame to be one chunk. A reader needs the decoder for each CTid
(`compatibility.md`).

GPUs also decode the four lossy `ec-*` methods (`lossy.md`).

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
  a lot (on the project benchmark `planar_zigzag_pfor` went from 4.08x to 9.37x at
  `MAX_ERROR=100` when integer frames started storing indices).
- Categorical rasters (masks, classes) prefer `categorical`, `entropy` or `field_lz`
  over spatial prediction.
- Multi-byte floats without quantization rarely have repeated byte patterns; lane
  transposition helps because sign and exponent bytes are predictable.
- LZ terminals (`zstd`, `field_lz`) win when exact runs repeat (constant regions,
  filled NoData).
