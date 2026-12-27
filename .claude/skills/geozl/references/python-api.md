# Python API

Sources: `bindings/python/geozl/_2d.py`, `_coeffs.py`, `_dtype.py`, `_gpu.py` and `_simd.py`.

## Contents

1. Install and runtime
2. `profile`
3. `graph` and `Graph`
4. `compress`
5. `decompress` and `GpuDecoder`
6. `coeffs`
7. `register_decoders` and `simd_info`
8. Supported dtypes
9. The `error=` shorthand
10. Patterns: tiling, metadata, parallelism, untrusted input
11. Errors

## 1. Install and runtime

```bash
pip install geozl
```

- Python 3.11 to 3.15. Runtime dependencies: `numpy>=1.24`, `cffi>=1.17`, and on
  Linux x86-64 and macOS arm64 `openzl>=0.3,<0.4`.
- Wheels exist for Linux x86-64 and arm64 (manylinux 2.28), macOS arm64 and Windows x86-64.
  Elsewhere, build from a checkout (`make python FULL=ON`, see `contributing.md`).
- Linux x86-64 wheels include CUDA, HIP and Vulkan GPU decode; Linux arm64 wheels
  include CUDA and Vulkan. macOS arm64 wheels include Metal.
- Two native libraries ship inside the wheel under `geozl/_lib/`:
  `libgeozl_kernels` (pure C transforms, loaded at import) and `libgeozl` (links
  OpenZL, loaded lazily by the high-level functions).
- Override library discovery with `GEOZL_LIB` (kernels) and `GEOZL_FULL_LIB` (full
  library). `GEOZL_SIMD` caps the vector path (see `debugging.md`).
- Without the `openzl` package, importing `geozl.lossless` or a `geozl.lossy` node, or
  calling `register_decoders`, raises `ModuleNotFoundError` naming openzl. The high-level
  API, `geozl.lossy.fit_noise` and `Noise` still work, since they run on the bundled
  libraries.

## 2. `profile`

```text
geozl.profile(tile, *, prior="planar", width=None, planes=None, error=None,
              reps=5, nodata=None, verify=False) -> geozl.ProfileResults
```

Compresses and decompresses every applicable recipe on `tile`, in C, and returns
one row per recipe that succeeded, sorted by `ratio` descending.

| Argument | Meaning |
| --- | --- |
| `prior` | `"planar"` (default), `"med"`, `"delta_w"`, `"delta_n"`, `"average"`, `"wp_static"` or `"delta_1d"`: that predictor plus the `id` branch. `None`: all 8 predictors. `"none"` (or `"id"`): no predictor. Anything else raises `ValueError(... is not one of ...)`. |
| `width`, `planes`, `error`, `nodata` | Same as `graph`. Profile with the settings you will build with. |
| `reps` | Timed round trips per recipe; the fastest rep is reported. A whole number (`int` or NumPy integer). A float, bool or string raises `TypeError`, and `reps < 1` raises `ValueError`. |
| `verify` | Checksum verification during timed decode only. A `bool` or `numpy.bool_`; anything else raises `TypeError`. The benchmark writes the same checksums as `compress` (compressed checksum always, content checksum only for lossless), so `bytes` does not change. |

Each row is a `dict`:

| Key | Meaning |
| --- | --- |
| `graph` | Recipe name, valid as `method` for `graph()` |
| `bytes` | Exact size of the frame `compress` writes, including its configured checksum fields |
| `ratio` | `tile.nbytes / bytes` |
| `encode_mbps`, `decode_mbps` | Raw MB per second from the fastest rep; when a rep reads as zero time the mean over the run is used, and `inf` only when the whole run does |
| `shannon_pct` | Order-0 byte entropy size of the raw tile over `bytes`, in percent. Above 100 means the graph found structure a byte histogram cannot see |

`ProfileResults` is a `list` subclass with attributes `shape`, `dtype`, `raw_bytes`,
`width`, `planes`, `prior`, `reps`, `error` (normalized recipe or `None`). Only
`profile` makes one; `geozl.ProfileResults(...)` raises `TypeError`, and the type is
exported for `isinstance` and annotations.
`print(rows)` renders them as a header plus a table:

```text
input
  shape    (256, 256)  [rows, columns]
  dtype    uint16  [2 bytes/sample]
  raw      0.13 MB
  profile  1 plane · row width 256 · all predictors · 1 rep · lossless

graph                             ratio  enc MB/s  dec MB/s  shan%
...
```

Rows whose recipe fails on this tile are skipped. The grid already leaves out the
recipes that a width cannot use, so a float32 profile with `prior=None` returns 56
rows and a uint16 one returns 72. If every recipe fails, `profile` raises a
`GeoZLError` with the first reason (`geozl.profile failed: ...`). Speeds depend on the
machine and the SIMD path; compare rows from one run only.

## 3. `graph` and `Graph`

```text
geozl.graph(raster, method, *, width=None, planes=None, error=None,
            nodata=None) -> geozl.Graph
```

| Argument | Meaning |
| --- | --- |
| `raster` | Array-like, converted with `np.ascontiguousarray`. Native byte order; 1, 2, 4 or 8 bytes per element. |
| `method` | Recipe string, exactly as `profile` spells it. Non-string, empty or holding a NUL raises `ValueError`; an unknown name raises `GeoZLError(... unknown method ...)`; a recipe the element width cannot run raises `GeoZLError(... does not apply to N-byte elements ...)`. Both refusals are also `ValueError` (section 11). The `ec-*` methods take a satellite image with all its bands (`lossy.md` section 10). |
| `width` | Row width in samples, a whole number from 1 to 4294967295 (`int` or NumPy integer). A bool, float or string raises `TypeError`, and a count out of range raises `ValueError`. Defaults to `raster.shape[-1]`; required for 1-D input. |
| `planes` | Number of stacked images whose row predictors restart at each boundary. The same whole-number rule as `width`. Defaults to `shape[0]` when `ndim >= 3`, else 1. Must split the size into whole rows. |
| `error` | `None` or `0` lossless; number, percentage string or full recipe (section 9, `lossy.md`). |
| `nodata` | `None`: NaN mode only if the raster is floating point **and contains NaN now**. A float NaN: NaN mode. Any other number: sentinel compared by bit pattern at the dtype. A string, bool or other non-number raises `TypeError`. See `nodata-and-planes.md`. |

What `graph()` fixes, and what it means later:

- **dtype.** `compress` refuses any other dtype, even at the same width
  (`uint16` graph, `int16` tile raises `ValueError`).
- **Row width and planes.** Encoded into predictor headers. `compress` does not check
  the tile shape against them (`nodata-and-planes.md` section 6).
- **Lossy plan.** The quantizer parameters are resolved from this raster, and the
  raster's statistics become the domain `compress` enforces (`lossy.md`).
- **NoData mode.** Decided here, not per tile.
- **Compressor state.** The handle owns an OpenZL compressor and compression context,
  freed by the garbage collector. Threads may share a graph: a lock serializes the
  `compress` calls on it, so build one graph per thread for parallel throughput.
  Pickling or copying it (`pickle`, `copy.copy`, `copy.deepcopy`) raises `TypeError`.

`Graph` attributes: `method`, `width`, `planes`, `dtype` (read-only), `itemsize`,
`error` (normalized recipe string or `None`), `nodata` (the argument you passed; it
stays `None` even when NaN mode was detected automatically). `repr(g)` shows
the codecs added by `nodata=` and `error=` before `method`, then the dtype,
geometry and error recipe. It also shows `nodata>` for detected NaNs.
`method` keeps the recipe as given. Without added codecs, the repr is
`<geozl.Graph planar_zigzag_pfor, uint16, row width 48, 1 plane, lossless>`.
Only `graph()` makes one; `geozl.Graph(...)` raises `TypeError`, and the type is
exported for `isinstance` and annotations.

## 4. `compress`

```text
geozl.compress(tile, graph, *, coeffs=None) -> bytes
```

- `graph` goes by position or by name (`compress(tile, g)` or `compress(tile, graph=g)`);
  `coeffs` is keyword only. `graph` must be a `Graph`; passing a recipe string raises
  `TypeError`.
- `tile.dtype` must equal `graph.dtype` exactly.
- Output is deterministic for the same tile and graph, and every frame decodes on
  its own: frames from one graph do not depend on each other.
- Lossy graphs check the tile against the build domain first and raise
  `GeoZLError(... build the graph from the full product)`, also a `ValueError` (ZL
  error code 21), when the grid cannot hold
  it to its bound. That is a negative sample when the raster had none, a float magnitude
  above the raster's under LINEAR, or a value outside the raster's range under SQRT. Integer
  LINEAR and every LOG grid span the whole dtype, so only the sign is checked there
  (`lossy.md` section 5). A declared sentinel is excluded from that check. NaN and
  infinity are not checked, apart from LOG refusing `-inf` on a graph built without
  negatives.
- The output buffer is sized by `geozl_2d_compress_bound_c`, a true upper bound for
  every frame, incompressible data and coefficients included.
- `coeffs` attaches integer metadata to this frame only (section 6).

## 5. `decompress` and `GpuDecoder`

```text
geozl.decompress(frame, *, verify=True, max_output_size=None) -> np.ndarray
```

- `frame` is any bytes-like object (`bytes`, `bytearray`, `memoryview`, uint8 array).
- Returns a **flat `uint8` array** backed by 8-byte aligned memory. Restore with
  `.view(dtype).reshape(shape)`; the frame does not record either.
- No decoder registration is needed; the C path registers every geozl codec.
- A frame of a retired codec decodes with a `FutureWarning` at the calling line, because
  GeoZL 1.0 will not read it. `warnings.simplefilter("error", FutureWarning)` finds those
  frames one by one, and `core/src/legacy/README.md` says how to compress them again.
- `verify=False` skips both frame checksums. A flipped payload bit may then decode into
  a different raster without error (codecs' own structural checks can still raise).
  `verify` must be a `bool` or `numpy.bool_`; anything else raises `TypeError`.
- `max_output_size` refuses a frame whose declared output exceeds it, before
  allocating (`ValueError`, not a `GeoZLError`). Use it for untrusted input.
- Errors: `GeoZLError("geozl.decompress: unreadable frame (ZL error code N)")` when the
  size cannot be read, `GeoZLError("geozl.decompress failed: ...")` for corruption,
  checksum failures or unknown codecs. An unknown codec carries ZL error code 30, so it
  is also a `ValueError`. A frame that decodes to fewer bytes than it declares raises
  `GeoZLError("geozl.decompress: the frame held N bytes, not M")` with `code` `None`,
  instead of returning the short array.

### `GpuDecoder`

`geozl.GpuDecoder(device="vulkan", index=0, *, threads=1,
max_batch_bytes=268435456, verify=True)` needs a GPU-enabled `libgeozl` and
a device it can open. Choose `"vulkan"`, `"cuda"`, `"hip"` or `"metal"`;
`"hip"` needs ROCm 7 or later at run time. Its `decompress(frames, dtype)`
returns one flat NumPy array per frame in input order. Frames without a GPU
path decode through OpenZL on up to `threads` host threads before their samples
go to the device.
Frames with empty output decode on the host, where checksum verification runs
when enabled. Both paths return their results in NumPy arrays.
Frames of a retired codec decode on the CPU and give the same `FutureWarning`.

Use a native byte-order boolean, integer or floating-point dtype with 1, 2,
4 or 8 bytes per sample. The frame's decoded byte count must hold a whole
number of those samples. A nonempty frame whose element width differs can
still pass that size check, then fails during decoding with `GeoZLError`.
Requests split at frame boundaries to stay within `max_batch_bytes`. A frame
above the limit raises `ValueError`. `close()` waits for queued work before
freeing the decoder, and a `with` block calls it automatically. An unavailable
backend, unreadable frame or failed decode raises `GeoZLError`.

## 6. `coeffs`

```python
frame = geozl.compress(tile, graph=g, coeffs=[[7, -3, 11], [2, 5]])
geozl.coeffs(frame)          # ((7, -3, 11), (2, 5)); None when absent
```

- Stored in the OpenZL frame header comment, read without decompressing the
  payload. geozl gives the numbers no meaning.
- A frame older than OpenZL format 22 has no header comment and raises
  `GeoZLError(... predates OpenZL format 22 ...)` with code 60. Any other unreadable
  frame raises `GeoZLError(... unreadable frame ...)`.
- 1 to 255 non-empty vectors of int32 values; floats, bools and strings raise
  `TypeError`, out-of-range values raise `ValueError`.
- Blob size is `6 + 4 * vectors + 4 * values` and must stay within 10000 bytes
  (at most 2497 values in a single vector).
- Typical uses: scale and offset codes, band ids, tile coordinates.

## 7. `register_decoders` and `simd_info`

- `geozl.register_decoders(dctx)` registers the Python decoders of every codec
  exposed in `geozl.lossless` and `geozl.lossy` on an `openzl.ext.DCtx`. Needed only
  for low-level decoding (`low-level-graphs.md`).
  The decoders of the retired `planar_zigzag` and `med_zigzag` are among them and warn.
- `geozl.simd_info()` returns `{"built": [...], "cpu": [...], "active": "neon"}`
  with names from `scalar`, `sse2`, `avx2`, `neon`. Frames are identical on every path.

## 8. Supported dtypes

| Use | dtypes |
| --- | --- |
| Lossless | any native dtype of 1, 2, 4 or 8 bytes (`bool`, `complex64` and friends included; the frame only sees bytes) |
| Lossy (`error=`) | `uint8 uint16 uint32 uint64 int8 int16 int32 int64 float16 float32 float64`; others raise `ValueError(the quantizers do not support dtype ...)` |
| Sentinel `nodata=` | the same 11 dtypes, except `float16` (NaN mode still works there) |
| Not accepted | non-native byte order, 16-byte elements such as `complex128` (use the low-level `Deinterleave` path) |

## 9. The `error=` shorthand

| You pass | Becomes |
| --- | --- |
| `None`, `0`, `0.0`, `"0%"`, `"LINEAR:MAX_ERROR=0"`, `"LOG:MAX_ERROR=0%"`, `"SQRT:MAX_ERROR=0N"` | lossless |
| positive `int` or `float` (numpy scalars too) | `"LINEAR:MAX_ERROR=<value>"` |
| `"P%"` with `0 < P < 100` | `"LOG:MAX_ERROR=P%"` |
| any string containing `:` | passed to C unchanged and validated there |
| `bool`, negative, NaN, inf, `"10"`, `"100%"`, `"-1%"`, a string holding a NUL | `ValueError` |

`Graph.error` and `ProfileResults.error` hold the normalized form.

## 10. Patterns

### Tiling a large raster

Only the column count and plane count matter to the predictors; row count is free.
Keep one graph per column count. For lossy graphs build every one from the whole
product so all tiles share one domain and one grid.

```python
import numpy as np
import geozl

def tile_frames(product, method, size, error=None):
    graphs = {}
    out = []
    for r in range(0, product.shape[0], size):
        for c in range(0, product.shape[1], size):
            tile = product[r:r + size, c:c + size]
            cols = tile.shape[1]
            if cols not in graphs:
                graphs[cols] = geozl.graph(product, method, width=cols, planes=1,
                                           error=error)
            out.append(((r, c), tile.shape, geozl.compress(tile, graph=graphs[cols])))
    return out
```

With a sentinel, build from the valid samples instead of `product`
(`nodata-and-planes.md` section 3); with SQRT, use a recipe that carries `A` and `B`,
because a fit needs `width` to divide the build raster.

### Keeping dtype and shape

The frame will not tell you. Store `dtype.str` and `shape` beside each frame (in the
container index, a Zarr codec config, a manifest, or `coeffs` when a small integer
code is enough).

### Parallelism

`Graph` wraps a C handle. Threads may share one, but its `compress` calls run one at
a time, so build a graph per thread to compress in parallel. It cannot be pickled, so
build one inside each worker process from the same recipe and the same build raster.
Fork only while no thread is compressing with a graph, since the child inherits its lock
as it was.
Frames are independent, so tiles parallelize freely.

### Untrusted frames

```python
out = geozl.decompress(frame, max_output_size=expected_nbytes)
```

Keep `verify=True`. Report malformed frames that crash, hang or exhaust memory as
security issues (email `hello@asterisk.coop`, subject `[geozl security]`).

## 11. Errors

The classes live in `bindings/python/geozl/_error.py`.

- Invalid arguments raise a plain `ValueError` or `TypeError`, an exceeded
  `max_output_size` included.
- A library refusal raises `geozl.GeoZLError`, a `RuntimeError` subclass, so
  `except RuntimeError` still catches it. `code` holds the ZL error code as an `int`,
  or `None` when the refusal has none (the short frame in section 5).
- Codes 21 (`parameter_invalid`) and 30 (`graph_invalid`) mark an invalid request, such
  as an unknown or width-refused recipe, a bad error recipe, a failed SQRT fit, a lossy
  tile outside the build domain or a frame naming a codec the reader lacks. They raise
  a class deriving from both `GeoZLError` and `ValueError`, so `except ValueError`
  catches a bad recipe as it catches a bad argument. It prints as
  `geozl._error._InvalidError`; catch it as `ValueError` or `GeoZLError`, not by that
  name.
- Other codes stay a plain `GeoZLError`, for example 3 on a truncated frame, 13 on a
  checksum mismatch and 55 on a node precondition.
- A refusal pickles with its class and code, so it crosses a process pool intact.
- `geozl.lossy.fit_noise` raises a plain `GeoZLError` with `code` `None` when the data
  supports no fit, and low-level `openzl.ext` calls raise OpenZL's own `RuntimeError`
  (`debugging.md` section 1).
