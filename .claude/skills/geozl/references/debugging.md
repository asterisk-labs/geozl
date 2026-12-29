# Debugging

A library refusal raises `geozl.GeoZLError`, a `RuntimeError` whose `code` holds the
`ZL error code`. Codes 21 (parameter invalid) and 30 (graph invalid) raise a class that
is also a `ValueError`, printed as `geozl._error._InvalidError`. The numbers come from
OpenZL and may move; match on the class or the text (`python-api.md` section 10).

R and Julia follow the same split. R signals a condition of class `geozl_error` with a
`code` field, and Julia throws `GeoZLError(code, message)`. For bad arguments R raises a
plain error with no call, and for codes 21 and 30 a plain error that also has class
`geozl_invalid` and the `code` field; Julia throws an `ArgumentError` for both. A
refusal names the call, `geozl_compress failed: ...` in R and `GeoZL.compress failed: ...`
in Julia. The messages below are those of Python. The other two say nearly the same, with
the arguments between backticks.

## Contents

1. Error lookup
2. Unknown codec IDs in a frame
3. Library loading
4. SIMD paths
5. Checking results
6. Reproducing and reporting crashes

## 1. Error lookup

### Writing a chain

These come from the codec or from `geozl.chain`, before any tile. Bad arguments raise
`TypeError` and bad values or orders `ValueError`.

| Message (excerpt) | Cause | Fix |
| --- | --- | --- |
| `a chain takes the codecs of geozl and of geozl.openzl, such as geozl.Planar(), got 'zstd'` | a text or a class in the list | `geozl.openzl.Zstd()`, with its parentheses |
| `the chain has no codecs` | `geozl.chain()` | give at least a codec that ends it |
| `a chain cannot end with Planar. It needs a codec that stores the samples, such as Pfor of GeoZL or Entropy of OpenZL` | the last codec leaves numbers | add `Pfor()` or `openzl.Entropy()` |
| `Zstd ends a chain, and nothing goes after it` | a codec after the end | move it before or drop it |
| `Nodata looks for a value of the tile, so it goes first` | `Nodata` after another codec | put it first |
| `the error of QuantLinear is in units of the tile, so it goes first or right after Nodata` | a quantizer or `Wavelet` after another one | put it in front |
| `max_error must be a number, got '2'` | text in `QuantLinear` or `QuantSqrt` | pass a number |
| `max_error is a percentage of each sample, such as "1%", got 1` | a number in `QuantLog` | `QuantLog("1%")` |
| `divisor must be from 1 to 18446744073709551615, got 0` | zero in `DivideBy` | omit `divisor` to use the greatest common one |
| `divisor must be a whole number` | text or float in `DivideBy` | pass an integer |
| `sort must be a boolean`, `compression_level must be a whole number` | another type | pass `True` or `False`, or an `int` |
| `max_error must be above 0% and below 100%`, `max_error must be a positive number` | bound out of range | use a valid bound; for lossless leave the quantizer out |
| `QuantSqrt takes both a and b, or neither` | only one of them | take both from `geozl.lossy.fit_noise` |
| `axis must be a whole number` | float, bool or text | pass an `int` |
| `axis must be from -2147483648 to 2147483647, got ...`, `max_error does not fit a float64` | a number that C cannot hold | pass a smaller one |
| `Planar.__init__() takes 1 positional argument but 2 were given` | `Planar(0)` | `Planar(axis=0)` |
| `EcL2A() takes 0 positional arguments but 1 was given` | `EcL2A(20)` | `EcL2A(rmse=20)` |
| `Wavelet takes a list of geozl.Group, got ...` | something else in the list of groups | write each one as `geozl.Group(bands, rmse)` |
| `the 2nd band is in no group`, `the 2nd band is named twice` | the groups skip or repeat a band. The message counts from 1st, and Python counts bands from 0 | put every band of the tile in one group |
| `a group takes 1 to 8 bands, got 9`, `9 groups, the codec takes 1 to 8` | too many bands in a group, or too many groups | split the group, or join small ones |
| `the 1st group is predicted by one that does not come before it`, `predicted_by has a group that is not in the list` | the groups are out of order | put the ones that predict first |
| `the 3rd group is predicted by 17 bands, more than 16` | too many bands predict one group | leave out the group that looks least like it |
| `the 1st group has an rmse of 0, it must be over 0 and at most 65535` | the codec is always lossy | give it an error, or use a lossless chain |
| `nodata must be a number, got 'x'` | text, bool or complex | pass a number |
| `there is no codec 'Zigzag'` | `Chain.from_list` lacks the OpenZL prefix | use `openzl.Zigzag` |
| `there is no codec 'openzl.Planar'` | `Planar` belongs to GeoZL | use `Planar` |

### Compressing

`geozl.profile` skips the chains that a tile refuses. When none is left it raises the first
reason, as `geozl.profile failed: ...`. The rows below without a class are both
`GeoZLError` and `ValueError`, and read `geozl.compress failed: ... (ZL error code 30)`.

| Message (excerpt) | Cause | Fix |
| --- | --- | --- |
| `TypeError: chain must come from geozl.chain, got [geozl.openzl.Zstd()]` | a list or a text | `geozl.chain(...)` |
| `ValueError: the array has masked samples, and geozl does not read the mask` | a NumPy masked array | `tile.filled(value)`, with `Nodata(value)` first in the chain |
| `ValueError: dtype >u2 is not native byte order` | big-endian array | `arr.astype(arr.dtype.newbyteorder("="))` |
| `ValueError: dtype complex128 is 16 bytes per element` | element width not 1, 2, 4 or 8 | view as components and use the low-level `Deinterleave` path |
| `Planar works along an axis that a tile of 1 axis does not have. Reshape the tile or change the axis` | a flat tile, or an `axis` past the last one | give the tile with its shape, or another `axis` |
| `Entropy takes samples of 1 or 2 bytes, and these have 4. Put TransposeSplit before it` | wide samples in `Entropy`, `Huffman` or `Categorical` | `openzl.TransposeSplit()` in front, or another ending |
| `Constant takes samples that are all the same` | the tile has differing samples | choose another ending |
| `DivideBy has a divisor that does not divide every sample, read as an unsigned number` | the divisor does not fit this tile, or the tile has negative samples and the divisor is not a power of two | omit it or choose another divisor |
| `Float32Deconstruct takes samples of 4 bytes, and these have 2` | wrong sample width | use a float32 tile or another codec |
| `Planar needs every sample of the tile, and DeltaInt leaves out the first one` | `DeltaInt()` before a predictor on several rows | use `Delta()` |
| `Entropy takes samples of 1 or 2 bytes, and this tile leaves wider ones` | `RangePack()` or `TokenizeNumeric()` left wide samples | put `openzl.TransposeSplit()` before the ending |
| `the tile has an infinity, and a quantizer cannot keep it. Mark it with Nodata or replace it` | `inf` under a quantizer | `Nodata(float("inf"))`, or clean the tile |
| `ValueError: QuantLinear does not take samples of dtype bool` | a codec that reads values on `bool`, complex and similar | cast to one of the 11 geozl dtypes |
| `a max_error of 1e-07% is finer than samples of this type can hold, which is about 5.96048e-06%` | `QuantLog` bound below float precision | loosen the bound or go lossless |
| `a max_error of 1e-06 is finer than a sample of this type can hold at 1000` | `QuantLinear` bound below float precision at the largest magnitude | same |
| `QuantSqrt takes samples from -a/b up, which is -4, and this tile reaches -10` | data below the domain of the noise model | shift the data or choose another quantizer |
| `QuantSqrt could not fit a and b to this tile, because the local variance does not grow with the signal, so this is not shot noise. Give it both` | a fit on data without signal-dependent noise | give `a` and `b`, or use another quantizer |
| `Wavelet takes a tile with the 12 bands of its groups, and this one has 13` | the wrong product, or groups for another tile | stack the bands that the groups name (`lossy.md` section 9) |
| `Wavelet takes uint16 or int16 samples` | another dtype | cast |
| `Wavelet takes a tile with rows and columns. Reshape it` | a flat tile | give it as `(bands, rows, columns)` |
| `a sample is under the one without data` | the node `geozl.lossy.Wavelet` with a `nodata` that is not the lowest | use a chain, which sends those tiles to a mask |
| `ValueError: nodata does not fit the dtype` | sentinel outside the dtype | choose a representable sentinel |
| `ValueError: nodata 3.5 is not a whole number, it cannot be a sentinel on int16` | fractional sentinel on integers | use an integer sentinel |
| `ValueError: a uint16 tile has no NaN, so nodata needs a value` | `Nodata()` on an integer dtype | drop it, or give the sentinel |
| `ValueError: a half float carries no sentinel, NaN still works on one` | sentinel on `float16` | use NaN, or store as float32 |
| `ValueError: Nodata does not take samples of dtype complex64` | a dtype geozl has no code for | cast first |
| `TypeError: coefficient is not an integer: 1.5` | float in `coeffs` | integers only |
| `ValueError: coeffs exceeds the 10000-byte limit` | too much metadata | fewer or shorter vectors |

In `profile`, `TypeError: reps must be a whole number`, `ValueError: reps must be from 1 to
2147483647, got 0` and `TypeError: full must be a boolean` (or `verify`) name the argument.

Silent outcomes with no error, worth checking when results look wrong:

- A poor ratio after a predictor: `openzl.Zigzag()` is missing, or the tile went in flat with
  `Delta()`, which then runs over the ends of the rows.
- `Planar()` on `(Y, X, B)` samples: the last axis is the band there, so `W` is another band.
  Move the bands first.
- A `-1000` became `64536`: `.view` with the wrong dtype after `decompress`.
- A different NaN payload after lossy compression: a quantizer cannot carry NaN, so the mask
  restores every hole with the first payload found. Lossless chains preserve each payload.
- `0` came back as `1.25` under `QuantSqrt`: its grid does not hold zero.
- The same value differs between two tiles of a product: each tile cuts its own grid
  (`lossy.md` section 5).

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
| `ValueError: geozl.lossy.quant_linear: the stream holds ...` | a stream without a finite sample has no grid to cut |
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
| `OSError: libgeozl not found, set GEOZL_FULL_LIB to its path` | `FULL=OFF` build or missing full library; low-level nodes work, `geozl.compress` and friends do not |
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

def frame_matches_profile(tile, row):
    return len(geozl.compress(tile, row["chain"])) == row["bytes"]   # True, the size is exact
```

For bounded error, see the check in `lossy.md` section 8.

## 6. Reproducing and reporting crashes

- Inside the repository: `make test-san` (ASan and UBSan), `make fuzz-replay` for saved
  inputs, `make fuzz FUZZ_TIME=600` for a campaign; findings land in `fuzz/out/`.
- Save the offending frame bytes; for decode crashes that is the whole reproducer.
- Crashes, hangs or unbounded allocations on malformed frames are security issues: email
  `hello@asterisk.coop` with `[geozl security]`, not a public issue.
