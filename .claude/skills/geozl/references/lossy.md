# Bounded-error (near lossless) compression

Three quantizers turn a raster into integer grid indices under a declared per-sample
bound. Sources: `core/src/codecs/quant_*/spec.md`, `quant_*_spec.c`, `core/src/api/lossy_recipe.c`.

## Contents

1. The three families
2. Recipe grammar and the Python shorthand
3. What the stream stores
4. How each grid is cut
5. The domain frozen by `graph()`
6. Special values: zero, negatives, NaN, infinity
7. SQRT and the noise model (`fit_noise`)
8. Choosing a family and a budget
9. Verifying the bound
10. WAVELET, all the bands of a satellite image

## 1. The three families

| Family | Recipe | Guarantee for every finite sample | CTid | Typical data |
| --- | --- | --- | --- | --- |
| LINEAR | `LINEAR:MAX_ERROR=V` | `abs(x - x^) <= V` | `0x72D781` | elevation, temperature, anything with a tolerance in its own units |
| LOG | `LOG:MAX_ERROR=P%` | `abs(x - x^) <= (P / 100) * abs(x)` for normal (non-subnormal) values | `0x72D782` | values across decades: precipitation, humidity, linear SAR backscatter |
| SQRT | `SQRT:MAX_ERROR=KN[,A=a,B=b]` | `abs(x - x^) <= K * sqrt(a + b*x)` where `a + b*x > 0` | `0x72D783` | photon counting sensors with Poisson-Gaussian noise, optical radiance |

In a recipe graph the quantizer sits after `nodata` and before the predictor.
Lossy frames drop OpenZL's content checksum (the reconstruction is not the input);
the compressed checksum stays.

## 2. Recipe grammar and the Python shorthand

`FAMILY:KEY=VALUE[,KEY=VALUE...]`, keys in any order, numbers with a dot decimal.
Unknown keys, a trailing comma, or a repeated `MAX_ERROR` are refused.

| Family | Keys |
| --- | --- |
| LINEAR | `MAX_ERROR=V` (required, `> 0`) |
| LOG | `MAX_ERROR=P%` (required, `%` required, `0 < P < 100`) |
| SQRT | `MAX_ERROR=KN` (required, `N` required, `K > 0`), `A=a` (`>= 0`) and `B=b` (`> 0`) together or not at all |

Python shorthand for `error=` (`graph`, `profile`): a positive number is
`LINEAR:MAX_ERROR=<n>`, `"P%"` is `LOG:MAX_ERROR=P%`, zero in any form is lossless.
SQRT always needs the full recipe. Any other key is refused. A fourth family, WAVELET, is
not a quantizer and has its own section 10.

## 3. What the stream stores

The encoded stream is always integers, and the codec decides what they are. The
grid and the bound do not depend on it.

| Family | Integer input | Float input |
| --- | --- | --- |
| LINEAR | grid index | grid index |
| LOG | reconstructed value, rounded to a whole number at encode | grid index |
| SQRT | grid index, or the reconstructed value where the index would outgrow the element | grid index |

Indices are `step` times smaller than values, which bit packers (`pfor`) and
transposed entropy coders exploit; entropy on the untransposed stream sees no
change. A reader refuses a frame whose layout is not the one this table names.

## 4. How each grid is cut

### LINEAR

- Zero-anchored uniform grid, reconstruction `q * step`, clamped to the dtype (and to
  zero when the build raster had no negatives).
- Integers: `step = floor(2V)`, minimum 1. The real integer bound is `floor(step / 2)`:
  `error=2.7` gives step 5 and a worst error of 2; any `V < 0.5` gives step 1, which is
  lossless. Integers rebuild in integer arithmetic, exact up to `uint64` and `int64`.
- Floats: `step = 2 * (V - 2 * eps * maxAbs - sub)`, with `eps` of `2^-11`, `2^-24`,
  `2^-53` for f16, f32, f64, and `sub` of `2^-25`, `2^-150`, 0 for the flat rounding of
  subnormals. The step depends on the largest magnitude of the build
  raster, so graphs built from different rasters can land on different grids (each
  still within the bound). Refused when the step is not positive (`V` below the type's
  rounding at that magnitude) or the index would overflow the stream.

### LOG

- Levels a constant ratio apart; `step` is the gap in log2 units.
- Floats: the grid covers the whole floating-point type, anchored by the type
  (`2^-24`, `2^-149`, `2^-1074` for f16, f32, f64) and the requested bound only. It never
  reads the tile, so cutting a product into different tiles never changes a
  reconstruction. Refused when `P` is finer than the type rebuilds
  (`... at or below what this type rebuilds to ...`) or the index needs more levels
  than the element holds.
- Integers: grid anchored at one with levels rounded to whole numbers; the budget is split
  between the grid and the rounding. Where adjacent levels are closer than
  one, the rounding lands back on the sample, so tight bounds on small integers become
  lossless rather than wrong.

### SQRT

- Substituting `u = sqrt(x + offset)` makes the grid uniform again:
  `c = K * sqrt(b)`, `offset = a / b`, `x^ = (q * step)^2 - offset`. The header carries
  `step` and `offset`; `a` and `b` cannot be recovered from a frame.
- Integers: `step = c / 2`, independent of the raster.
- Floats: `step` is `c` minus rounding charges measured over the raster range;
  f32 may decode in binary32 arithmetic when that costs at most a quarter of the budget;
  f16 always does, and the resolver charges it.
- Refused when the raster reaches below `-A/B` (`a shot bound is defined at or above
  -A/B ...`) or needs more levels than the arithmetic or element can resolve.

## 5. The domain frozen by `graph()`

`geozl.graph(raster, method, error=...)` resolves the grid from `raster` and records
its statistics. `compress` then refuses tiles outside that domain, raising
`GeoZLError` with `... build the graph from the full product`. Its ZL error code is 21,
so it is also a `ValueError`:

| Family and mode | A later tile is refused when |
| --- | --- |
| LINEAR and LOG | the build raster had no negative sample and the tile has one (`built without negative samples`) |
| LINEAR, float | the tile's largest magnitude exceeds the build raster's (`built for magnitudes up to ...`) |
| LINEAR, integer | only the negativity rule |
| LOG | only the negativity rule |
| SQRT | any finite value leaves the build raster's `[min, max]` (`built for values from ... to ...`) |

Integer LINEAR and every LOG grid span the whole dtype, so a tile of any magnitude
keeps its bound there and only the sign can leave the grid. The check refuses exactly
the tiles the grid cannot hold to its bound.

A declared sentinel (`nodata=value`) is left out both when the plan is resolved (and a
SQRT curve fitted) from the build raster and by the check in later tiles, so a build
raster with holes gives the same grid as its valid samples (`nodata-and-planes.md`
section 3). Non-finite values are ignored by the check too (only LOG counts `-inf` as
a negative), and that is the NaN trap in section 6.

Build patterns that satisfy the domain:

```python
# the whole product in memory
g = geozl.graph(product, best, width=tile_cols, planes=1, error=0.5)

# a stack of scenes, compressed later as separate 2-D tiles (recipe carries A and B)
g = geozl.graph(stack, best, width=stack.shape[-1], planes=1, error=recipe)
```

Passing `planes=1` with an explicit `width` keeps the graph geometry equal to the 2-D
tiles you compress, while the domain covers all the data. A SQRT recipe without `A` and
`B` is fitted over rows of `width` across the whole build raster, so these patterns need
`A` and `B` from `fit_noise` (otherwise `N samples do not divide into rows of W`, or a
curve fitted on misaligned rows).

## 6. Special values

- **Zero** reconstructs exactly in LINEAR and LOG (LOG loses the sign of `-0.0`). SQRT has
  no special case for zero: it lands on the nearest level, within the bound but not
  necessarily zero (float32 with `SQRT:MAX_ERROR=0.5N,A=11,B=1` rebuilds `0` near `1.25`;
  the zero clamp for non-negative rasters only removes negative reconstructions).
- **Non-negative data** stays non-negative: when the build raster has no negatives the
  decoder clamps at zero (the SQRT grid is anchored at `-offset` and would otherwise dip
  below zero near the bottom).
- **NaN** is outside every guarantee. A later tile holding NaN or infinity under a lossy
  graph with no `nodata` stage is not refused. LINEAR and LOG reconstruct NaN as `0.0`;
  SQRT gives `-A/B`, clamped to 0 without negatives in the build raster. NaN handling is
  decided from the build raster: if it contained NaN the graph routes NaN through the
  mask automatically; if not, pass `nodata=float("nan")` explicitly.
- **Infinity** is not covered by NaN mode: `+inf` comes back as a large finite value in
  every family, the exact value depending on the recipe, and `-inf` comes back finite
  too. The one refusal is `-inf` under LOG on a graph built without negatives. Replace
  infinities with a sentinel declared as `nodata=`, or keep them out of lossy graphs.
- **Subnormal floats** (LOG): encoded, but no relative bound is guaranteed.
- **NoData sentinels** are protected from lossy collisions. See
  `nodata-and-planes.md` section 2.

## 7. SQRT and the noise model (`fit_noise`)

A recipe without `A` and `B` is fitted from the raster at `graph()` time, over rows of
`width` across the whole raster (planes are ignored, and `width` must divide the sample
count). That changes the grid per graph, and it fails on data that is not
signal-dependent noise. Fit once over a product instead:

```python
curve = geozl.lossy.fit_noise(stack)   # 2-D array, (N, H, W) stack, or a sequence of 2-D arrays
print(curve)       # sigma^2 = 11.02 + 0.9948*x  [900 blocks, 18/24 bins, range 6.4x, colin 2.2, resid 0.084]
recipe = curve.recipe(1.0)                  # "SQRT:MAX_ERROR=1N,A=...,B=..."
g = geozl.graph(stack, best, width=stack.shape[-1], planes=1, error=recipe)
```

- Every raster must be 2-D, at least 10 x 10, and share one dtype of the 11 supported.
- The estimator measures local variance in 8 x 8 blocks (Immerkaer mask), takes a low
  quantile per intensity bin (24 bins), and fits `variance = a + b*x`, after Abramova et
  al. (2016) and the Poisson-Gaussian model of Foi et al. (2008). Negative intercepts are
  clamped to zero.
- `Noise` fields: `a`, `b`, `blocks` measured, `bins` that held enough blocks (needs at
  least 4 with 12 blocks each), `range` (brightest bin mean over darkest), `colin`
  (larger means `a` and `b` are harder to separate), `resid` (relative RMS residual).
- `fit_noise` raises `geozl.GeoZLError` (a `RuntimeError`, `code` `None`) with the
  reason, for example
  `... not enough to fit a curve ...`, `only N intensity bins held enough blocks ...`,
  `the raster has no dynamic range to fit against`, or
  `the local variance does not grow with the signal, so this is not shot noise`.
- Units: `MAX_ERROR=KN` counts standard deviations of the fitted noise.
- `Noise.recipe(k)` takes a positive finite Python or NumPy number and raises
  `ValueError` for a bool, zero, a negative, NaN or infinity.
- `fit_noise` and `Noise` run on the kernels alone and import from `geozl.lossy` even
  without the `openzl` package, where the quantizer nodes are missing.

## 8. Choosing a family and a budget

1. Decide what "acceptable" means in the data's own terms: metres (LINEAR), percent of
   the value (LOG), or a fraction of sensor noise (SQRT).
2. Profile with the budget, because the best recipe changes when data turns into indices:

   ```python
   rows = geozl.profile(sample, prior=None, error=2.5, reps=3)
   best = rows[0]["graph"]
   g = geozl.graph(product, best, width=cols, planes=1, error=2.5)
   ```
3. Sweep a ladder of budgets per family and plot ratio against RMSE or max error; the
   project notebook compares the three families on one DEM this way. Integer rasters
   under LOG or SQRT tend to deliver about half their stated worst case because
   reconstruction rounds to whole numbers.

## 9. Verifying the bound

```python
def check_linear(tile, frame, v):
    back = geozl.decompress(frame).view(tile.dtype).reshape(tile.shape)
    finite = np.isfinite(tile) if tile.dtype.kind == "f" else np.ones(tile.shape, bool)
    err = np.abs(back.astype(np.float64) - tile.astype(np.float64))[finite]
    assert err.max() <= v, err.max()

def check_log(tile, frame, pct):
    back = geozl.decompress(frame).view(tile.dtype).reshape(tile.shape).astype(np.float64)
    x = tile.astype(np.float64)
    assert (np.abs(back - x) <= (pct / 100.0) * np.abs(x)).all()

def check_sqrt(tile, frame, k, a, b):
    back = geozl.decompress(frame).view(tile.dtype).reshape(tile.shape).astype(np.float64)
    x = tile.astype(np.float64)
    assert (np.abs(back - x) <= k * np.sqrt(a + b * x)).all()
```

Compute errors in float64 (or int64) to avoid wraparound in unsigned subtraction.

## 10. WAVELET, all the bands of a satellite image

`WAVELET:RMSE=V` holds a root mean square error, not a bound on each sample. `V` is in units
of the samples, positive and at most 65535, and every tile the codec cuts keeps it. It is
measured over the pixels of a group that have data, on the group's own grid, so a repeated
pixel counts once. It goes only with four methods, which take no other error. CTid `0x72D784`,
`core/src/codecs/wavelet/spec.md`.

| Method | Planes | Which bands predict which |
| --- | ---: | --- |
| `ec-l1c` | 13 | B02 B03 B04 B08 predict B05 B06 B07 B8A B11 B12, the ten predict B01 B09, B10 alone at 0.2 of `V` |
| `ec-l2a` | 12 | the same without B10 |
| `ec-landsat-l1` | 11 | B8 predicts B1 to B7, B9 alone at 0.2 of `V`, B10 with B11 at 0.78 |
| `ec-landsat-l2` | 8 | SR_B1 to SR_B7 together, ST_B10 alone at 0.806 |

```python
g = geozl.graph(bands, "ec-l2a", error="WAVELET:RMSE=20")   # (12, Y, X) uint16
```

- Planes go in the order of the band numbers, B8A after B08, all on the grid of the finest
  bands with the coarse pixels repeated. The codec finds the repeats and codes each band in
  its own pixels. `band.repeat(2, 0).repeat(2, 1)` repeats a 20 m band of Sentinel-2, and a
  60 m one takes 6. In Landsat Level-1 every band but B8 takes 2, which gives one row and
  one column more than B8 has, so the last ones go.
- An error of 0.002 in reflectance is 20 in Sentinel-2, 100 in Landsat Level-1 and 72.7 in
  Landsat Level-2.
- 0 means no data. It comes back as 0 and every other sample comes back as 1 or more. Another
  `nodata` sentinel goes through the `nodata` node first.
- For other sets of bands use `geozl.lossy.Wavelet` (`low-level-graphs.md`). Its
  `WaveletDecoder(groups=[0])` reads only some groups, `None` all of them and `[]` none. In C
  the mask 0 of `geozl_register_wavelet` means all.
- GPUs decode these frames (`geozl/gpu.h`, `GpuDecoder`), with the same pixels as the CPU.
- Compressing is slow by design. `profile` does not try these methods.
