# Bounded-error (near lossless) compression

Three quantizers turn a tile into integer grid indices under a declared bound per sample.
Sources are `core/src/codecs/quant_*/spec.md`, `quant_*_spec.c` and `core/src/api/quant.c`.

## Contents

1. The three quantizers
2. Where they go, and the shorthand of `profile`
3. What the stream stores
4. How each grid is cut
5. What depends on the tile
6. Zero, negatives, NaN, infinity
7. `QuantSqrt` and the noise model (`fit_noise`)
8. Choosing a quantizer, and verifying the bound
9. `Wavelet`, all the bands of a satellite image

## 1. The three quantizers

| Codec | Guarantee for every finite sample | CTid | Typical data |
| --- | --- | --- | --- |
| `QuantLinear(V)` | `abs(x - x^) <= V` | `0x72D781` | elevation, temperature, anything with a tolerance in its own units |
| `QuantLog("P%")` | `abs(x - x^) <= (P / 100) * abs(x)` for normal (non-subnormal) values | `0x72D782` | values across decades, such as precipitation, humidity, linear SAR backscatter |
| `QuantSqrt(K, a=a, b=b)` | `abs(x - x^) <= K * sqrt(a + b*x)` where `a + b*x > 0` | `0x72D783` | photon counting sensors with Poisson-Gaussian noise, optical radiance |

`V > 0`, `0 < P < 100`, `K > 0`, `a >= 0`, `b > 0`. `a` and `b` go together or not at all.
C takes the percentage as a fraction, `.error = 0.01`, and leaves `a` and `b` at 0 to fit them.

## 2. Where they go, and the shorthand of `profile`

```python
import geozl

chain = geozl.chain(
    geozl.QuantLinear(2),
    geozl.Planar(),
    geozl.openzl.Zigzag(),
    geozl.openzl.TransposeSplit(),
    geozl.openzl.Entropy(),
)
rows = geozl.profile(tile, error=2)           # every chain starts with QuantLinear(2)
rows = geozl.profile(tile, error="1%")        # QuantLog("1%")
rows = geozl.profile(tile, error=geozl.QuantSqrt(1, a=4, b=1))
```

A quantizer goes first or right after `Nodata`, because its bound is in units of the tile. The
codecs after it see small integers, floats included. `error=None` and `error=0` are lossless.
Lossy frames drop OpenZL's content checksum, because the reconstruction is not the input. The
compressed checksum stays.

## 3. What the stream stores

The encoded stream is always integers, and the codec decides what they are.

| Codec | Integer input | Float input |
| --- | --- | --- |
| `QuantLinear` | grid index | grid index |
| `QuantLog` | reconstructed value, rounded to a whole number at encode | grid index |
| `QuantSqrt` | grid index, or the reconstructed value where the index would outgrow the element | grid index |

Indices are `step` times smaller than values, which `Pfor()` and endings after
`openzl.TransposeSplit()` exploit. `openzl.Entropy()` on whole samples sees no
change. A reader refuses a frame whose layout is
not the one this table names.

## 4. How each grid is cut

### `QuantLinear`

- Zero-anchored uniform grid, reconstruction `q * step`, clamped to the dtype, and to zero when
  the tile has no negatives.
- Integers: `step = floor(2V)`, minimum 1. The real integer bound is `floor(step / 2)`, so 2.7
  gives step 5 and a worst error of 2, and any `V < 0.5` gives step 1, which is lossless.
  Integers rebuild in integer arithmetic, exact up to `uint64` and `int64`.
- Floats: `step = 2 * (V - 2 * eps * maxAbs - sub)`, with `eps` of `2^-11`, `2^-24`, `2^-53`
  for f16, f32, f64, and `sub` of `2^-25`, `2^-150`, 0 for the flat rounding of subnormals.
  `maxAbs` is the largest magnitude of the tile. Refused when the step is not positive, which
  is a `V` below the type's rounding at that magnitude, or when the index would overflow.

### `QuantLog`

- Levels a constant ratio apart; `step` is the gap in log2 units.
- Floats: the grid covers the whole floating-point type, anchored by the type (`2^-24`,
  `2^-149`, `2^-1074` for f16, f32, f64) and the bound. It never reads the tile, so cutting a
  product into other tiles never changes a reconstruction. Refused when `P` is finer than the
  type can hold or the index needs more levels than the element holds.
- Integers: grid anchored at one with levels rounded to whole numbers; the budget is split
  between the grid and the rounding. Where adjacent levels are closer than one, the rounding
  lands back on the sample, so tight bounds on small integers become lossless rather than wrong.

### `QuantSqrt`

- Substituting `u = sqrt(x + offset)` makes the grid uniform again. `c = K * sqrt(b)`,
  `offset = a / b`, `x^ = (q * step)^2 - offset`. The header carries `step` and `offset`; `a`
  and `b` cannot be recovered from a frame.
- For integers, `step` is `c / 2` minus a rounding charge. The charge depends on the
  type, so every tile uses the same grid.
- Floats: `step` is `c` minus rounding charges measured over the range of the tile. f32 may
  decode in binary32 arithmetic when that costs at most a quarter of the budget; f16 always
  does, and the resolver charges it.
- Refused when the tile reaches below `-a/b` or needs more levels than the arithmetic or the
  element can resolve.

## 5. What depends on the tile

Every `compress` cuts the grid for its own tile, so no tile falls outside of it and one chain
serves a product. Two tiles can still land on different grids, each within the bound.

| Codec | Changes from tile to tile |
| --- | --- |
| `QuantLinear` on integers, `QuantLog` | nothing but the clamp at zero |
| `QuantLinear` on floats | the step, with the largest magnitude |
| `QuantSqrt` on floats | the step, with the range |
| `QuantSqrt` without `a` and `b` | the curve, and the step with it |

The same value in two overlapping tiles may then come back slightly different. Give `a` and
`b` to `QuantSqrt` to avoid the largest of these differences.

## 6. Zero, negatives, NaN, infinity

- **Zero** reconstructs exactly in `QuantLinear` and `QuantLog`, which lose the sign of `-0.0`.
  `QuantSqrt` lands on the nearest level, within the bound but not necessarily zero (float32
  with `QuantSqrt(0.5, a=11, b=1)` rebuilds `0` near `1.25`).
- **Non-negative data** stays non-negative, because the decoder clamps at zero when the tile
  has no negatives.
- **NaN** goes to a mask by itself and comes back as NaN in its place. All of them take the
  payload of the first one, because a quantizer cannot carry it.
- **Infinity** is refused, `the tile has an infinity`. `Nodata(float("inf"))` marks the
  positive ones and no others, so a tile with both signs needs them replaced.
- **Subnormal floats** (`QuantLog`) are encoded, but no relative bound is guaranteed.
- **NoData sentinels** come back exactly and stay out of the grid and of the fit,
  `nodata-and-bands.md` section 3.

## 7. `QuantSqrt` and the noise model (`fit_noise`)

Without `a` and `b` each tile gets its own fit, which costs time, needs a tile large enough and
fails on data without signal-dependent noise. Fit once over a product instead.

```python
noise = geozl.lossy.fit_noise(stack)   # 2-D array, (N, H, W) stack, or a sequence of 2-D arrays
print(noise)       # sigma^2 = 11.02 + 0.9948*x  [900 blocks, 18/24 bins, range 6.4x, colin 2.2, resid 0.084]
chain = geozl.chain(
    geozl.QuantSqrt(1, a=noise.a, b=noise.b),
    geozl.Planar(),
    geozl.openzl.Zigzag(),
    geozl.openzl.Entropy(),
)
```

- Every raster must be 2-D, at least 10 x 10, and share one dtype of the 11 supported.
- The estimator measures local variance in 8 x 8 blocks (Immerkaer mask), takes a low quantile
  per intensity bin (24 bins), and fits `variance = a + b*x`, after Abramova et al. (2016) and
  the Poisson-Gaussian model of Foi et al. (2008). Negative intercepts are clamped to zero.
- `Noise` fields: `a`, `b`, `blocks` measured, `bins` that held enough blocks (needs at least 4
  with 12 blocks each), `range` (brightest bin mean over darkest), `colin` (larger means `a` and
  `b` are harder to separate), `resid` (relative RMS residual).
- `fit_noise` raises `geozl.GeoZLError` (a `RuntimeError`, `code` `None`) with the reason, for
  example `the local variance does not grow with the signal, so this is not shot noise`. The
  same reason comes from `compress` as `QuantSqrt could not fit a and b to this tile`.
- `max_error` counts standard deviations of the fitted noise.
- `fit_noise` and `Noise` run on the kernels alone and import from `geozl.lossy` even without
  the `openzl` package, where the quantizer nodes are missing.

## 8. Choosing a quantizer, and verifying the bound

Decide what is acceptable in the data's own terms, metres (`QuantLinear`), percent of the value
(`QuantLog`) or a fraction of the sensor noise (`QuantSqrt`). Profile with that error, because
the best chain changes when data turns into indices. Integer tiles under `QuantLog` or
`QuantSqrt` tend to deliver about half their stated worst case, because reconstruction rounds to
whole numbers.

```python
def worst_error(tile, frame):
    back = geozl.decompress(frame).view(tile.dtype).reshape(tile.shape)
    x, y = tile.astype(np.float64), back.astype(np.float64)
    finite = np.isfinite(x)
    return x[finite], np.abs(y - x)[finite]

x, err = worst_error(tile, frame)
assert (err <= 2).all()                              # QuantLinear(2)
assert (err <= 0.01 * np.abs(x)).all()               # QuantLog("1%")
assert (err <= 0.5 * np.sqrt(4 + x)).all()           # QuantSqrt(0.5, a=4, b=1)
```

Compute errors in float64 (or int64) to avoid wraparound in unsigned subtraction.

## 9. `Wavelet`, all the bands of a satellite image

It holds a root mean square error, not a bound on each sample. The bands go in groups, and each
group has its own `rmse`, in units of the samples, positive and at most 65535. Every tile that the
codec cuts keeps it, measured over the pixels of the group that have data, on the group's own
grid, so a repeated pixel counts once. CTid `0x72D784`, `core/src/codecs/wavelet/spec.md`.

Four products have a name, a function that returns the `Wavelet` with its groups, from
`core/src/api/products.c`.

| Codec | Bands | Which bands predict which |
| --- | ---: | --- |
| `EcL1C` | 13 | B02 B03 B04 B08 predict B05 B06 B07 B8A B11 B12, the ten predict B01 B09, B10 alone at 0.2 of the error |
| `EcL2A` | 12 | the same without B10 |
| `EcLandsatL1` | 11 | B8 predicts B1 to B7, B9 alone at 0.2 of the error, B10 with B11 at 0.78 |
| `EcLandsatL2` | 8 | SR_B1 to SR_B7 together, ST_B10 alone at 0.806 |

```python
# bands is a (12, Y, X) array of uint16
frame = geozl.compress(bands, geozl.chain(geozl.EcL2A(rmse=20)))
```

For another satellite write the groups, and a function gives them a name.

```python
def Modis(rmse):
    fine = geozl.Group([0, 1], rmse)                                  # 250 m
    coarse = geozl.Group([2, 3, 4, 5, 6], rmse, predicted_by=[fine])  # 500 m
    return geozl.Wavelet([fine, coarse])

chain = geozl.chain(geozl.Nodata(-28672), Modis(rmse=20))             # int16
```

- 1 to 64 bands in 1 to 8 groups, and every band in one. A group has 1 to 8 bands with pixels of
  the same size, and the groups before it that predict it have at most 16 bands in all.
- Bands that look alike compress better in one group. The smallest pixels go first, because they
  say the most about the others. One group whose pixels do not fit a whole number of times in
  those of another does not predict it.

- Bands go in the order of their numbers, B8A after B08, all on the grid of the finest bands with
  the coarse pixels repeated. The codec finds repeats of 2 to 6 and codes each band in its own
  pixels. Larger ones work and take more room.
  `band.repeat(2, 0).repeat(2, 1)` repeats a 20 m band of Sentinel-2, and a 60 m one takes 6. In
  Landsat Level-1 every band but B8 takes 2, which gives one row and one column more than B8 has,
  so the last ones go.
- An error of 0.002 in reflectance is 20 in Sentinel-2, 100 in Landsat Level-1 and 72.7 in
  Landsat Level-2.
- 0 has no data in `uint16` and -32768 in `int16`, also for the four functions with a name. Put
  `Nodata(value)` in front for another sentinel, it is the only codec that can go there. Those samples come back as they were, no
  other sample turns into one and they do not count in the error. In `int16` it costs 4 bytes
  while no sample is below it, because the codec counts from it. Otherwise, and in `uint16`, it
  costs a mask.
- GeoZL 0.39.0 counted those samples in the error when the sentinel was not 0, so its frames can
  have a larger error than the one asked for.
- The node `geozl.lossy.Wavelet` is in `low-level-graphs.md` and needs the dtype.
  `WaveletDecoder(groups=[0])` reads only some groups, `None` all of them and `[]` none. In C the
  mask 0 of `geozl_register_wavelet` means all.
- GPUs decode the frames of `uint16` samples, alone or after `Nodata(0)`, with the same pixels as
  the CPU. The others go to the CPU, also inside `GpuDecoder`.
- Compressing is slow by design. `profile` does not try it.
