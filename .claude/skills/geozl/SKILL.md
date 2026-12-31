---
name: geozl
description: >-
  Use GeoZL or work on its codebase: compress numeric raster and Earth-observation
  tiles; choose or debug chains of codecs, NoData, bands, and bounded-error
  quantization; compose GeoZL codecs in OpenZL graphs; preserve CTid and frame
  compatibility; or edit GeoZL's C/Python codecs, tests, fuzzers, and docs. Do not
  use for generic OpenZL work that does not involve GeoZL.
---

# GeoZL

[OpenZL](https://github.com/facebook/openzl) represents compression as a graph of
small codecs and writes the resolved graph into every frame. A reader can rebuild
that graph when it has every codec used by the frame. GeoZL adds raster-aware
spatial predictors (`planar`, `med`, `wp_static`, ...), a NoData mask codec,
bounded-error quantizers (`quant_linear`, `quant_log`, `quant_sqrt`), a block
bit packer (`pfor`) and `wavelet`, which codes all the bands of a satellite image
with a root mean square error.
Chains also take 19 codecs of OpenZL through `geozl.openzl`, alongside GeoZL's 14.
OpenZL supplies `Zigzag`, `DeltaInt`, `DivideBy`, `RangePack`, `TransposeSplit`,
`TokenizeNumeric`, the three float deconstructors and the ten endings in
`references/chains.md` section 4.

This skill describes **geozl 0.41.0** (OpenZL `b7f498b`). Check `geozl.__version__`. Up to
0.38, GeoZL took text recipes and `geozl.graph`, and `docs/compatibility.md` has the table
from them to chains. If the version differs, trust the installed source and `CHANGELOG.md`
over this file.

## Mental model

- A tile enters as one flat numeric stream of 1, 2, 4 or 8 byte elements, and
  `decompress` gives back bytes only: **dtype and shape are yours to store**.
- A tile goes through a **chain** of codecs in the order you write them,
  `geozl.chain(geozl.Planar(), geozl.openzl.Zigzag(), geozl.openzl.Entropy())`. The
  first ones make the numbers small and repetitive, and the last one stores them.
  `Nodata` and a quantizer go in front.
- Python needs only `import geozl`. A codec of GeoZL is `geozl.Planar()` and one of
  OpenZL is `geozl.openzl.Zigzag()`. The tables here leave out `geozl.`.
- A chain is plain data. It holds no tile, no dtype and no state, so threads can share it and
  it serves every tile that its codecs accept. Rows, columns and bands come from the shape of
  each tile, and `axis` says where a predictor looks, as in NumPy.
- `profile` tries the usual chains on a tile, `compress` runs one, `decompress` returns flat
  `uint8`.
- Chains are for one codec after another. Graphs with branches need the nodes and
  `openzl.ext`.

## Canonical workflow

```python
import numpy as np
import geozl

rows = geozl.profile(sample, full=True, reps=3)    # every predictor, sorted by ratio
print(rows)                                        # input header + table
chain = rows[0]["chain"]                           # or pick on the ratio vs decode MB/s front

chain = geozl.chain(
    geozl.Planar(),
    geozl.openzl.Zigzag(),
    geozl.openzl.Entropy(),
)
frames = [geozl.compress(t, chain) for t in tiles]

back = geozl.decompress(frames[0]).view(tiles[0].dtype).reshape(tiles[0].shape)
```

For a bounded error put `QuantLinear(2)`, `QuantLog("1%")` or `QuantSqrt(1, a=.., b=..)` in
front, or pass `error=2` or `error="1%"` to `profile`, which gives chains that already have it.

## Choosing a chain

Use `profile` on representative data; it benchmarks actual frames but leaves out the chains
that fail. Treat these as starting points, not fixed recommendations.

| Data | Start with |
| --- | --- |
| Smooth 1 or 2 byte rasters (DEM, reflectance) | `Planar(), openzl.Zigzag(), openzl.Entropy()` |
| Decode speed matters most, or a GPU decodes | `Planar(), openzl.Zigzag(), Pfor()` |
| 4 or 8 byte ints and floats | `openzl.TransposeSplit()` before `openzl.Entropy()` or `openzl.Zstd()`, or end in `openzl.FieldLz()` or `Pfor()` |
| Masks, classes, land cover (1 or 2 bytes) | `Categorical()` |
| Few distinct values in wide samples | `openzl.TokenizeNumeric(sort=True)` in front |
| Every value is a multiple of one number | `openzl.DivideBy()` in front |
| blosc style baseline to beat | `openzl.TransposeSplit(), openzl.Zstd()` |
| `(B, Y, X)` cube | pass the cube. `Planar()` stays inside each band and `Planar(axis=0)` predicts from the band before |
| Absolute tolerance in data units | `QuantLinear(V)` |
| Values spanning decades | `QuantLog("P%")` |
| Photon counting sensors, variance `a + b*x` | `QuantSqrt(k, a=noise.a, b=noise.b)` with `noise = geozl.lossy.fit_noise(stack)` |
| All the bands of a satellite image for storage, lossy | `EcL1C`, `EcL2A`, `EcLandsatL1` or `EcLandsatL2` with an `rmse` for Sentinel-2 and Landsat 8 and 9, `Wavelet([Group(...), ...])` for another satellite |
| Complex SAR (`complex64`, `complex128`) | low-level `Deinterleave` over the component view |

## Invariants and pitfalls

- `decompress` returns flat `uint8`; dtype and shape are external metadata. Restore them
  with `.view(dtype).reshape(shape)` and do not guess either value.
- Give a tile with its shape. A flat one has no row above, so `Planar()` refuses it, and
  `tile.ravel()` with `Delta()` runs over the ends of the rows.
- Write `openzl.Zigzag()` after a predictor. A chain without it builds and gives larger frames.
- `openzl.Entropy()`, `openzl.Huffman()` and `Categorical()` take samples of 1 or 2
  bytes. Put `openzl.TransposeSplit()` before them for wider ones.
- A quantizer chooses its steps for each tile, so nothing is built from a first tile. It
  gives NaN back as NaN and refuses an infinity that `Nodata` does not mark. `QuantSqrt`
  without `a` and `b` fits every tile, which gives tiles of one product different steps.
- Released CTids are never reassigned, but nothing else is stable before 1.0: a release
  may drop a layout or a name outright. Upgrade readers before writers, and do not use
  frame-byte hashes as cross-version content identity.
- Low-level `openzl.ext` compression needs the current format version and must disable
  the content checksum for quantizers. `geozl.register_decoders` registers only codecs
  exposed by the Python packages; the high-level C-backed `geozl.decompress` also knows
  the C-only `planar_zigzag_lanes` and `lanes`.
- Keep checksum verification enabled and set `max_output_size` for untrusted frames.
- Bad arguments and bad chains raise `ValueError` or `TypeError`. A library refusal raises
  `geozl.GeoZLError`, a `RuntimeError` with the ZL error code in `.code`. Codes 21 and
  30, such as a tile that the chain does not take, raise a class that is also a
  `ValueError`.

## Reference map

Read only the reference relevant to the current task. Each one identifies its source
files in the repository.

| Task | Read |
| --- | --- |
| Python API: arguments, return values, dtypes, tiling, parallelism | [references/python-api.md](references/python-api.md) |
| The codecs of a chain, their order, `axis`, sample widths, reading `profile` | [references/chains.md](references/chains.md) |
| Bounded error: `QuantLinear`, `QuantLog`, `QuantSqrt`, what the stream stores, `fit_noise`, and `Wavelet` for satellite images | [references/lossy.md](references/lossy.md) |
| NoData, NaN, sentinels, bands and cubes | [references/nodata-and-bands.md](references/nodata-and-bands.md) |
| `openzl.ext` graphs with geozl nodes, complex rasters, raw PFOR | [references/low-level-graphs.md](references/low-level-graphs.md) |
| Codec catalog: CTids, streams, header layouts, retired CTids | [references/codecs.md](references/codecs.md) |
| C API (`geozl.h`), linking, compiled examples | [references/c-api.md](references/c-api.md) |
| Frame compatibility, golden frames, wire changes | [references/compatibility.md](references/compatibility.md) |
| Repository layout, build, tests, fuzzing, adding a codec, CI, release | [references/contributing.md](references/contributing.md) |
| Error message lookup, SIMD paths, library loading | [references/debugging.md](references/debugging.md) |
