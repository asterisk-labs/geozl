# Debugging

A library refusal raises `geozl.GeoZLError`, a `RuntimeError` whose `code` holds the
`ZL error code`. Codes 21 (parameter invalid) and 30 (graph invalid) raise a class that
is also a `ValueError`, printed as `geozl._error._InvalidError`. The numbers come from
OpenZL and may move; match on the class or the text (`python-api.md` section 11).

R and Julia follow the same split. R signals a condition of class `geozl_error` with a
`code` field, and Julia throws `GeoZLError(code, message)`. For bad arguments R raises a
plain error with no call, and for codes 21 and 30 a plain error that also has class
`geozl_invalid` and the `code` field; Julia throws an `ArgumentError` for both. A
refusal names the call, as `geozl_graph failed (method = "planar>entropy")` in R and
`GeoZL.graph failed (method = "planar>entropy")` in Julia.

## Contents

1. Error lookup
2. Unknown codec IDs in a frame
3. Library loading
4. SIMD paths
5. Checking results
6. Reproducing and reporting crashes

## 1. Error lookup

### Building a graph

`geozl.profile` raises the Python-side `ValueError` and `TypeError` rows below. A
recipe that fails in C (full recipe grammar, SQRT fit, grid limits, element width) is
skipped. When none survive, `profile` raises `GeoZLError` with the first reason, as
`geozl.profile failed: ...`.

| Message (excerpt) | Cause | Fix |
| --- | --- | --- |
| `ValueError: dtype >u2 is not native byte order` | big-endian array | `arr.astype(arr.dtype.newbyteorder("="))` |
| `ValueError: dtype complex128 is 16 bytes per element` | element width not 1, 2, 4 or 8 | view as components and use the low-level `Deinterleave` path |
| `ValueError: give width for a 1d raster` | 1-D input | pass `width=` |
| `ValueError: N planes do not split M elements into whole rows of W` | bad `planes` or `width` | fix the geometry |
| `TypeError: width must be a whole number` (or `planes`) | bool, float or string geometry | pass an `int` or NumPy integer |
| `ValueError: width must be from 1 to 4294967295` (or `planes`) | zero, negative or above `uint32` | fix the geometry |
| `ValueError: method must be a recipe name` | `method` is not a non-empty `str` | pass a recipe string |
| `ValueError: method must not contain a NUL character` | NUL inside `method` | pass the recipe without it |
| `geozl._error._InvalidError: geozl.graph failed (...): unknown method "planar>entropy"` | misspelled recipe | copy from `profile` rows; predictors need `>zigzag>`; `id` and `delta_1d` must not have it |
| `method "planar>zigzag>pfor" is now "planar_zigzag_pfor"` | old name of a single-codec recipe, also after `tokenize>` | pass the name the error gives |
| `geozl._error._InvalidError: ... does not apply to 1-byte elements; the transpose terminals need 2 to 8, categorical needs 1 or 2, and lanes needs 1, 2, 4 or 8` | terminal vs element width | choose another terminal (`recipes.md` section 4) |
| `ValueError: prior 'x' is not one of (...) or None` | bad `prior`, a NUL included | `planar med delta_w delta_n average wp_static delta_1d none` or `None` |
| `TypeError: reps must be a whole number` | `reps=1.5`, a bool or a string | pass an `int` |
| `ValueError: reps must be at least 1, got 0` | `reps=0` | use `reps >= 1` |
| `TypeError: verify must be a boolean` | `verify=1` and similar | pass `True` or `False` |
| `ValueError: the quantizers do not support dtype bool` | lossy on an unsupported dtype | cast to one of the 11 geozl dtypes |
| `ValueError: error must be a number, a percentage such as "10%", or a LINEAR, LOG, SQRT or WAVELET recipe, got '10'` | numeric string | pass `10` or `"LINEAR:MAX_ERROR=10"` |
| `geozl._error._InvalidError: ... method "ec-l2a" needs the error "WAVELET:RMSE=V"` | an `ec` method without its error | `error="WAVELET:RMSE=20"` |
| `geozl._error._InvalidError: ... does not take a WAVELET error, only the ec methods do` | WAVELET with a quantizer recipe or in `profile` | use an `ec` method in `graph` |
| `geozl._error._InvalidError: ... takes 12 planes, one for each band, and this raster has 13` | the wrong product for the method | stack the bands of that product (`lossy.md` section 10) |
| `ValueError: relative error must be between 0% and 100%` | `"100%"` or more | use a smaller percentage |
| `ValueError: error must not contain a NUL character` | NUL inside the recipe | pass the recipe without it |
| `geozl._error._InvalidError: ... MAX_ERROR takes one number ending in N` | SQRT recipe without `N` | `SQRT:MAX_ERROR=0.5N` |
| `geozl._error._InvalidError: ... A and B travel together` | only one of `A`, `B` | give both, or neither to fit |
| `geozl._error._InvalidError: ... the local variance does not grow with the signal, so this is not shot noise` | SQRT fit on data without signal-dependent noise | use LINEAR or LOG, or give `A` and `B` |
| `geozl._error._InvalidError: ... a shot bound is defined at or above -A/B, which is -4, and this raster reaches -10` | data below the SQRT model's domain | shift data or choose another family |
| `geozl._error._InvalidError: ... is at or below what this type rebuilds to, which bottoms out near ...%` | LOG bound finer than float precision | loosen the bound or go lossless |
| `TypeError: nodata must be a number` | string, bool or complex sentinel | pass a number or NaN |
| `ValueError: nodata does not fit the dtype` | sentinel outside the dtype | choose a representable sentinel |
| `ValueError: nodata 3.5 is not a whole number, it cannot be a sentinel on int16` | fractional sentinel on integers | use an integer sentinel |
| `ValueError: a uint16 raster cannot use NaN as nodata` | NaN sentinel on an integer dtype | use an integer sentinel |
| `ValueError: a half float carries no sentinel, NaN still works on one` | sentinel on `float16` | use NaN, or store as float32 |
| `ValueError: nodata needs a dtype geozl knows` | sentinel on `bool` and similar | cast first |

### Compressing

| Message (excerpt) | Cause | Fix |
| --- | --- | --- |
| `TypeError: graph must be a geozl.Graph, got str` | recipe passed to `compress` | `compress(tile, geozl.graph(sample, recipe))` |
| `ValueError: this graph was built for dtype uint16, got int16` | dtype differs, even only in sign | build a graph per dtype or cast |
| `ValueError: ... does not apply to 4-byte elements; ... entropy needs 1 or 2 ...` at `graph()` | plain `entropy` terminal on 4 or 8 byte elements | pick a transpose, zstd, field_lz or pfor recipe |
| `geozl._error._InvalidError: geozl.compress failed (...): N samples do not divide into rows of W` (ZL error code 21) with a predictor recipe | tile sample count not a multiple of the graph's row width | build a graph with this tile's column count |
| `geozl._error._InvalidError: ... the lossy graph was built without negative samples, but this tile contains them; build the graph from the full product` | domain frozen at `graph()` | build from data spanning the product |
| `geozl._error._InvalidError: ... built for magnitudes up to A, but this tile reaches B` | float LINEAR domain | same |
| `geozl._error._InvalidError: ... built for values from lo to hi, but this tile reaches ...` | SQRT domain | same |
| `TypeError: coefficient is not an integer: 1.5` | float in `coeffs` | integers only |
| `ValueError: coeffs exceeds the 10000-byte limit` | too much metadata | fewer or shorter vectors |

Silent outcomes with no error, worth checking when results look wrong:

- NaN turned into `0.0`: lossy graph without NaN mode (pass `nodata=float("nan")`). SQRT
  gives `-A/B`, clamped to 0 without negatives in the build raster.
- `inf` turned into a large finite number: lossy graphs never treat infinity as a hole,
  NaN mode included; replace it with a declared sentinel.
- Lossy tiles with real negatives or out-of-range values accepted: the build raster
  contained the sentinel, which widened the domain; build from valid samples only.
- Poor ratio on edge tiles: the sample count was a multiple of a different row width, so
  the tile was predicted with the wrong rows. Tiles narrower than one graph row, and all
  `id` and `delta_1d` recipes, never trigger the width error at all.
- A `-1000` became `64536`: `.view` with the wrong dtype after `decompress`.
- A different NaN payload after lossy compression: a quantizer cannot carry NaN, so NaN
  mode restores every hole with the first payload found. Lossless graphs preserve each
  payload exactly.

### Decompressing

| Message (excerpt) | Cause | Fix |
| --- | --- | --- |
| `geozl._error.GeoZLError: geozl.decompress: unreadable frame` | not an OpenZL frame, or the size field is unreadable | check the bytes and offsets you stored |
| `geozl._error.GeoZLError: geozl.decompress failed: Source size too small` | truncated frame | fix storage or range reads |
| `geozl._error.GeoZLError: geozl.decompress failed: Compressed checksum mismatch` on flipped bytes | checksum or corruption detection | the frame is damaged; `verify=False` will not repair it |
| `geozl._error.GeoZLError: geozl.decompress failed: Graph invalid: ... Custom decoder transform 7526160 not found!` | the reader lacks that codec | section 2 |
| `geozl._error.GeoZLError: geozl.decompress: the frame held N bytes, not M` | the frame decoded to fewer bytes than it declares | treat the frame as damaged |
| `ValueError: geozl.decompress: the frame declares N bytes of output, above the M allowed` | `max_output_size` guard | raise the limit only for trusted frames |
| `TypeError: verify must be a boolean` | `verify=1` and similar | pass `True` or `False` |

### Low-level `openzl.ext`

| Symptom | Cause |
| --- | --- |
| `RuntimeError: OpenZL error code: 61` on `compress` | `CParam.FormatVersion` not set |
| `RuntimeError: OpenZL error code: 1` with `disable ContentChecksum on the CCtx` in the traceback | quantizer under the default content checksum |
| `ValueError: geozl.lossy.quant_sqrt: recipe '...' has no A and B, which a node cannot fit, so use Noise.recipe` | `QuantSqrt` with a recipe without `A` and `B` |
| `RuntimeError: OpenZL error code: 30`, `Custom decoder transform ... not found!` | `geozl.register_decoders(dctx)` missing, a C-only codec (read it with `geozl.decompress`), or a retired CTid |
| `TypeError: ... got an unexpected keyword argument 'planes'` | `DeltaW(width, planes=...)` |

## 2. Unknown codec IDs in a frame

OpenZL prints CTids in decimal. Convert with `hex(7526160)` giving `0x72d710`, then look
it up in `codecs.md`:

- A geozl CTid the reader lacks means the reader is older than the writer. Upgrade the
  reader.
- `0x72D708` through `0x72D70B`, `0x72D70E` and `0x72D780` are retired and
  have no decoder. Retired `0x72D70F` (7526159) and `0x72D711` (7526161)
  still decode until GeoZL 1.0 and leave a notice. Compress those tiles again
  before moving to 1.0.
- An id outside `0x72D700` to `0x72D7FF` is not a geozl codec; the frame needs that
  other library's decoders.

## 3. Library loading

| Message | Meaning |
| --- | --- |
| `OSError: libgeozl_kernels not found, set GEOZL_LIB to its path` | source checkout without staged libraries: run `make python FULL=ON` or `make lib` |
| `OSError: libgeozl not found, set GEOZL_FULL_LIB to its path` | `FULL=OFF` build or missing full library; low-level nodes work, `geozl.graph` and friends do not |
| tests skipped with `libgeozl not built, rebuild with FULL=ON` | same cause, in pytest |

Lookup order: environment variable, then `geozl/_lib/` inside the package, then the
system library path. After changing C code, re-stage the libraries before testing.

## 4. SIMD paths

```python
geozl.simd_info()   # {'built': ['scalar', 'neon'], 'cpu': ['scalar', 'neon'], 'active': 'neon'}
```

- `built`: paths compiled into this binary; `cpu`: paths this machine supports; `active`:
  the one kernels use.
- `GEOZL_SIMD=scalar|sse2|avx2|neon`, set before the library loads (a fresh process),
  caps the active path; unknown values are ignored.
- A C build with `-DGEOZL_NO_SIMD` carries only `scalar`.
- Frames and reconstructions are identical on every path; only speed differs. A wheel
  whose `cpu` list has a path missing from `built` lost a fast path at build time.

## 5. Checking results

```python
import numpy as np

def assert_lossless(tile, frame):
    back = geozl.decompress(frame).view(tile.dtype).reshape(tile.shape)
    # compare bits so NaN payloads and -0.0 count
    bits = np.dtype(f"u{tile.dtype.itemsize}")
    assert np.array_equal(back.view(bits), tile.view(bits))

def frame_matches_profile(tile, row, **graph_kwargs):
    frame = geozl.compress(tile, graph=geozl.graph(tile, row["graph"], **graph_kwargs))
    return len(frame) == row["bytes"]      # True: profile reports the exact frame size
```

For bounded error, see the checks in `lossy.md` section 9.

## 6. Reproducing and reporting crashes

- Inside the repository: `make test-san` (ASan and UBSan), `make fuzz-replay` for saved
  inputs, `make fuzz FUZZ_TIME=600` for a campaign; findings land in `fuzz/out/`.
- Save the offending frame bytes; for decode crashes that is the whole reproducer.
- Crashes, hangs or unbounded allocations on malformed frames are security issues: email
  `hello@asterisk.coop` with `[geozl security]`, not a public issue.
