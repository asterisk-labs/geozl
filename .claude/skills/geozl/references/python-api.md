# Python API

Sources: `bindings/python/geozl/_chain.py`, `_2d.py`, `_coeffs.py`, `_dtype.py`, `_gpu.py`,
`_gpu_array.py` and `_simd.py`.

## Contents

1. Install and runtime
2. `profile`
3. `chain` and `Chain`
4. `compress`
5. `decompress`, `GpuDecoder` and `GpuArray`
6. `coeffs`
7. `register_decoders` and `simd_info`
8. Supported dtypes
9. Patterns: tiling, metadata, parallelism, untrusted input
10. Errors

## 1. Install and runtime

```bash
pip install geozl
```

- Python 3.11 to 3.15. Runtime dependencies: `numpy>=1.24`, `cffi>=1.17`, and on
  Linux x86-64 and macOS arm64 `openzl>=0.3,<0.4`.
- Wheels exist for Linux x86-64 and arm64 (manylinux 2.28), macOS arm64 and Windows x86-64.
  Elsewhere, build from a checkout (`make python FULL=ON`, see `contributing.md`).
- Linux x86-64 wheels include CUDA, HIP and Vulkan GPU decode; Linux arm64 and
  Windows wheels include CUDA and Vulkan. macOS arm64 wheels include Metal.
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
geozl.profile(tile, *, full=False, error=None, nodata=None, reps=5,
              verify=False) -> geozl.ProfileResults
```

Compresses and decompresses the chains that suit `tile`, in C, and returns one row per
chain that succeeded, sorted by `ratio` descending.

| Argument | Meaning |
| --- | --- |
| `full` | `False` tries every end alone and after `Planar`, `True` adds the other predictors. A tile of one axis gets `Delta` in both. |
| `error` | puts a quantizer in front of every chain. `None` and `0` are lossless, a number is `QuantLinear`, a text such as `"1%"` is `QuantLog`, and any of the three classes goes as it is. |
| `nodata` | puts `Nodata(nodata)` in front of that. A NaN means every NaN. |
| `reps` | Timed round trips per chain; the fastest rep is reported. A whole number (`int` or NumPy integer). A float, bool or string raises `TypeError`, and a count out of range raises `ValueError`. |
| `verify` | Checksum verification during timed decode only. A `bool` or `numpy.bool_`; anything else raises `TypeError`. The benchmark writes the same checksums as `compress` (compressed checksum always, content checksum only for lossless), so `bytes` does not change. |

Each row is a `dict`:

| Key | Meaning |
| --- | --- |
| `chain` | the `Chain`, ready for `compress`, with the quantizer and `Nodata` in it |
| `bytes` | Exact size of the frame `compress` writes, including its configured checksum fields |
| `ratio` | `tile.nbytes / bytes` |
| `encode_mbps`, `decode_mbps` | Raw MB per second from the fastest rep; when a rep reads as zero time the mean over the run is used, and `inf` only when the whole run does. Encoding includes building the graph |
| `shannon_pct` | Order-0 byte entropy size of the raw tile over `bytes`, in percent. Above 100 means the chain found structure a byte histogram cannot see |
| `gpu` | whether `GpuDecoder` decodes its frames on the GPU |

`ProfileResults` is a `list` subclass with attributes `shape`, `dtype`, `raw_bytes` and
`reps`. Only `profile` makes one; `geozl.ProfileResults(...)` raises `TypeError`, and the
type is exported for `isinstance` and annotations. `print(rows)` renders them as a header
plus a table. The codecs that every chain shares go in the title:

```text
input
  shape    (256, 256)  [rows, columns]
  dtype    uint16  [2 bytes/sample]
  raw      0.13 MB
  profile  1 rep

chain  QuantLinear(2), ...                ratio  enc MB/s  dec MB/s  shan%  gpu
Planar(), openzl.Zigzag(), openzl.Entropy() ...
```

The table leaves out `geozl.` from every name. `print(rows[0]["chain"])` shows the full code
of a chain, which runs after `import geozl`.

Chains that fail on this tile are skipped. If every one fails, `profile` raises a
`GeoZLError` with the first reason (`geozl.profile failed: ...`). Speeds depend on the
machine and the SIMD path; compare rows from one run only.

## 3. `chain` and `Chain`

```text
geozl.chain(*codecs) -> geozl.Chain
```

```python
import geozl

chain = geozl.chain(
    geozl.Nodata(-9999),
    geozl.QuantLinear(2),
    geozl.Planar(),
    geozl.openzl.Zigzag(),
    geozl.Pfor(),
)
print(chain)               # the code that builds it, ready to paste
chain[1].max_error         # 2
```

`chains.md` lists the codecs and the rules of their order.

- `Chain` is a `tuple` of codecs, and the codecs are frozen dataclasses. Both compare by
  value, hash, pickle and cross threads and processes.
- `chain.to_list()` returns what JSON can hold,
  `[{"name": "Nodata", "value": -9999}, ..., {"name": "Planar", "axis": -2}, ...]`, and
  `geozl.Chain.from_list(items)` reads it. JSON has no NaN and no infinity. `Nodata()` leaves
  its value out, and an infinite one is the text `"Infinity"` or `"-Infinity"`. JavaScript
  takes the same list. R and Julia count `axis` from 1, so theirs differs.
- OpenZL codec names in that list start with `openzl.`, such as
  `{"name": "openzl.Zigzag"}`. `from_list` requires that prefix for OpenZL codecs.
- `geozl.openzl` has the 19 OpenZL codecs that a chain takes. The separate `openzl`
  Python package is needed for low-level graphs only. Write `geozl.openzl.Zigzag()` in
  full, because `from geozl import openzl` hides that package.
- A text in place of a codec raises `TypeError`, and a chain in the wrong order raises
  `ValueError`. Codecs check their own arguments, `QuantLinear("2")` is a `TypeError` and
  `QuantLog(1)` a `ValueError`. Whether a chain can take a tile is up to `compress`.
- Bounds, `a`, `b`, `rmse` and `axis` accept NumPy scalars and keep plain Python numbers.

## 4. `compress`

```text
geozl.compress(tile, chain, *, coeffs=None) -> bytes
```

- `tile` is array-like, converted with `np.ascontiguousarray`, in native byte order with 1,
  2, 4 or 8 bytes per element. Its shape gives the rows, columns and bands.
- A masked array with masked samples, alone or in a list, raises `ValueError`, because a
  frame does not keep the mask.
  `geozl.compress(tile.filled(-9999), geozl.chain(geozl.Nodata(-9999), ...))` stores the
  holes. `profile` does the same.
- `chain` goes by position or by name and must be a `Chain`. A list of codecs raises
  `TypeError`. `coeffs` is keyword only.
- Everything that depends on the tile is decided here, its geometry, the grid of a quantizer
  and the holes. Any shape and any dtype that the codecs take is fine, and no tile changes how
  the next one is written.
- A quantizer masks NaN by itself and refuses an infinity that `Nodata` does not mark
  (`lossy.md` section 6).
- Output is deterministic for the same tile and chain, and every frame decodes on its own.
- The output buffer is sized by `geozl_2d_compress_bound_c`, a true upper bound for every
  frame, incompressible data and coefficients included.
- `coeffs` attaches integer metadata to this frame only (section 6).

## 5. `decompress`, `GpuDecoder` and `GpuArray`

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
  GeoZL and OpenZL codecs may still request more memory while decoding.
- Errors: `GeoZLError("geozl.decompress: unreadable frame (ZL error code N)")` when the
  size cannot be read, `GeoZLError("geozl.decompress failed: ...")` for corruption,
  checksum failures or unknown codecs. They are a plain `GeoZLError`, also for an
  unknown codec, whose ZL error code is 30. A frame that decodes to fewer bytes than it
  declares raises `GeoZLError("geozl.decompress: the frame held N bytes, not M")` with
  `code` `None`, instead of returning the short array.

### `GpuDecoder` and `GpuArray`

`geozl.GpuDecoder(device=None, index=0, *, threads=1,
max_batch_bytes=268435456, verify=True, sycl_queue=None)` needs a GPU-enabled
`libgeozl` and a device it can open. Choose `"vulkan"`, `"cuda"`, `"hip"` or `"metal"`;
`None` is `"metal"` on a Mac and `"vulkan"` elsewhere, and
`"hip"` needs ROCm 7 or later at run time. Its `decompress(frames, dtype)`
returns one flat `geozl.GpuArray` per frame in input order, once their decode has
finished. Frames without a GPU path decode through OpenZL on up to `threads` host
threads before their samples go to the device.
Frames with empty output decode on the host, where checksum verification runs
when enabled.
Frames of a retired codec decode on the CPU and give the same `FutureWarning`.

```python
with geozl.GpuDecoder("cuda") as gpu:
    arrays = gpu.decompress(frames, np.uint16)
tiles = [torch.from_dlpack(x).reshape(shape) for x in arrays]
```

- A `GpuArray` has `dtype`, `shape`, `size`, `nbytes`, `device`, `numpy()` and the two
  methods of DLPack. Indexing, `reshape` and arithmetic are up to the framework.
- With CUDA, HIP and Metal the samples stay on the card. PyTorch cannot read the memory of
  Vulkan, so there they are in host memory. `x.device` is a string such as `"cuda:0"` or
  `"cpu"`.
- On an Intel card open `GpuDecoder(sycl_queue=torch.xpu.current_stream().sycl_queue)`.
  It decodes with Vulkan on the GPU of that queue and leaves the samples where
  `torch.from_dlpack(x)` gives an `xpu` tensor. The queue has to outlive the decoder.
- `x.numpy()` copies them to the host from any card. `np.asarray(x)` raises `TypeError`.
  `np.from_dlpack(x)` works when they are in host memory, and from a card it needs
  `device="cpu"` and NumPy 2.1, and copies.
- On Metal use PyTorch 2.10 or later. PyTorch 2.9 reads the first array of a batch in place
  of the others and raises no error.
- The arrays of a batch share one allocation, which stays while an array or a tensor uses
  it, even after `close()`. With CUDA and HIP the decoder then reuses it for its next
  batches. It keeps up to about twice `max_batch_bytes`, and always the memory of the last
  two batches. In a loop, make `max_batch_bytes` at least the size of a request and drop
  the arrays you do not need.
- With CUDA and HIP, dropping the last array or tensor of a batch waits for all work queued
  on the card.
- `copy.copy` and `pickle` of an array or of a decoder raise `TypeError`.

Use a native byte-order boolean, integer or floating-point dtype with 1, 2,
4 or 8 bytes per sample. The frame's decoded byte count must hold a whole
number of those samples. A nonempty frame whose element width differs can
still pass that size check, then fails during decoding with `GeoZLError`.
Requests split at frame boundaries to stay within `max_batch_bytes`. A frame
above the limit raises `ValueError`. `close()` waits for queued work before
freeing the decoder, and a `with` block calls it automatically. An unavailable
backend, unreadable frame or failed decode raises `GeoZLError`, and a DLPack request
that the array cannot serve raises `BufferError`.

## 6. `coeffs`

```python
frame = geozl.compress(tile, chain, coeffs=[[7, -3, 11], [2, 5]])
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
| A quantizer | `uint8 uint16 uint32 uint64 int8 int16 int32 int64 float16 float32 float64`; others raise `ValueError(QuantLinear does not take samples of dtype ...)` |
| `Nodata(value)` | the same 11 dtypes, except `float16` (NaN still works there) |
| `Wavelet` or an `Ec` product function | `uint16 int16` |
| Not accepted | non-native byte order, 16-byte elements such as `complex128` (use the low-level `Deinterleave` path) |

## 9. Patterns

### Tiling a large raster

One chain serves every tile, the narrow ones of the edge included.

```python
def tile_frames(product, chain, size):
    out = []
    for r in range(0, product.shape[0], size):
        for c in range(0, product.shape[1], size):
            tile = product[r:r + size, c:c + size]
            out.append(((r, c), tile.shape, geozl.compress(tile, chain)))
    return out
```

Give `QuantSqrt` its `a` and `b`, measured once on the product with
`geozl.lossy.fit_noise`. Without them every tile gets its own curve.

### Keeping dtype and shape

The frame will not tell you. Store `dtype.str` and `shape` beside each frame (in the
container index, a Zarr codec config, a manifest, or `coeffs` when a small integer
code is enough).

### Parallelism

Threads and processes can share a chain, and `compress` releases the GIL while C works.
Frames are independent, so tiles parallelize freely.

### Untrusted frames

```python
out = geozl.decompress(frame, max_output_size=expected_nbytes)
```

Keep `verify=True`. Report malformed frames that crash, hang or exhaust memory as
security issues (email `hello@asterisk.coop`, subject `[geozl security]`).

## 10. Errors

The classes live in `bindings/python/geozl/_error.py`.

- Invalid arguments raise a plain `ValueError` or `TypeError`, an exceeded
  `max_output_size` included.
- A library refusal raises `geozl.GeoZLError`, a `RuntimeError` subclass, so
  `except RuntimeError` still catches it. `code` holds the ZL error code as an `int`,
  or `None` when the refusal has none (the short frame in section 5).
- Codes 21 (`parameter_invalid`) and 30 (`graph_invalid`) from `compress` or `profile` mark
  an invalid request, such as a tile without the axis of a predictor, samples too wide for
  `Entropy` or a failed fit of `QuantSqrt`. They raise a class deriving from
  both `GeoZLError` and `ValueError`, so `except ValueError` catches a tile that the chain
  does not take as it catches a bad argument. It prints as `geozl._error._InvalidError`;
  catch it as `ValueError` or `GeoZLError`, not by that name.
- Other codes, and every code from a decode, stay a plain `GeoZLError`, for example 3 on a
  truncated frame, 13 on a checksum mismatch and 30 on a frame naming a codec the reader
  lacks.
- A refusal pickles with its class and code, so it crosses a process pool intact.
- `geozl.lossy.fit_noise` raises a plain `GeoZLError` with `code` `None` when the data
  supports no fit, and low-level `openzl.ext` calls raise OpenZL's own `RuntimeError`
  (`debugging.md` section 1).
