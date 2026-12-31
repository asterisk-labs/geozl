# C API

Public headers live in `core/include/geozl/`. `geozl.h` includes all of them except
`gpu.h` (GPU batch decode, needs `GEOZL_BUILD_GPU=ON`), plus the OpenZL headers it needs.

## Contents

1. Stability
2. What `geozl.h` declares
3. Error conventions
4. Example: a chain
5. Example: geozl nodes inside your own OpenZL graph
6. Building and linking
7. The kernels library
8. GPU batch decode

## 1. Stability

- `geozl/geozl.h` and `geozl/gpu.h` are the supported C source API. **Nothing is stable
  before 1.0**: declarations may change or go in any release, with no alias left behind.
- Recompile C applications after updating GeoZL or OpenZL.

## 2. What `geozl.h` declares

Decoders, CTids and the version:

```c
ZL_Report geozl_register_decoders(ZL_DCtx *dctx);   // every geozl codec
const char *geozl_legacy_notice(void);
const char *geozl_version(void);   // VERSION the library was built from
int geozl_owns_ctid(uint32_t ctid);
int geozl_ctid_is_lossy(uint32_t ctid);
// A wavelet decoder that reads the groups in the mask, 0 for all of them. Call it
// before geozl_register_decoders.
ZL_Report geozl_register_wavelet(ZL_DCtx *dctx, uint32_t groups);
```

Call `geozl_legacy_notice` after each decode, including a failed one. It
returns and clears a notice on the calling thread when a frame uses a retired
codec that GeoZL 1.0 will not read, or returns `NULL`. Registered OpenZL
contexts and `geozl_gpu_decode` leave the notice there.

Node builders (return `ZL_NODE_ILLEGAL` on failure; `width` in samples, 0 or a width
above the stream's length is one row, and a predictor fails to encode a stream of partial
rows; planes that do not split into whole rows are one plane):

```c
ZL_NodeID geozl_node_delta_w(ZL_Compressor *c, uint32_t width);
ZL_NodeID geozl_node_delta_n(ZL_Compressor *c, uint32_t width, uint32_t planes);
ZL_NodeID geozl_node_planar(ZL_Compressor *c, uint32_t width, uint32_t planes);
ZL_NodeID geozl_node_planar_zigzag_pfor(ZL_Compressor *c, uint32_t width, uint32_t planes);
ZL_NodeID geozl_node_planar_zigzag_lanes(ZL_Compressor *c, uint32_t width, uint32_t planes);
ZL_NodeID geozl_node_lanes(ZL_Compressor *c);
ZL_NodeID geozl_node_med(ZL_Compressor *c, uint32_t width, uint32_t planes);
ZL_NodeID geozl_node_average(ZL_Compressor *c, uint32_t width, uint32_t planes);
ZL_NodeID geozl_node_wp_static(ZL_Compressor *c, uint32_t width, uint32_t planes);
ZL_NodeID geozl_node_deinterleave(ZL_Compressor *c);
ZL_NodeID geozl_node_pfor(ZL_Compressor *c);
// From resolved parameters, the fields a quantizer's codec header carries.
ZL_NodeID geozl_node_quant_linear(ZL_Compressor *c, const quant_linear_params *params, int dtype);
ZL_NodeID geozl_node_quant_log(ZL_Compressor *c, const quant_log_params *params, int dtype);
ZL_NodeID geozl_node_quant_sqrt(ZL_Compressor *c, const quant_sqrt_params *params, int dtype);
// From a bound and a tile, with the grid that geozl_2d_compress_c would cut for src.
// quant is one of the three quantizers of a chain. QUANT_SQRT without a and b fits them
// to src read as rows of width samples. Later tiles are not checked against src.
// nodataMode VALUE keeps the samples with nodataBits out of the fit and the grid. It fills
// no hole, NaN included, so put geozl_node_nodata in front. ZL_NODE_ILLEGAL on failure,
// with errCtx set.
ZL_NodeID geozl_node_quant(ZL_Compressor *c, const geozl_codec *quant, uint32_t width,
                           int dtype, int nodataMode, uint64_t nodataBits, const void *src,
                           size_t numElts, char *errCtx, size_t errCtxSize);
// uint16 or int16 planes in groups (geozl/wavelet_params.h), each with its error and a mask
// of the earlier groups that predict it. No sample can be below the one of nodataBits, which
// has no data. The successor is ZL_GRAPH_STORE.
ZL_NodeID geozl_node_wavelet(ZL_Compressor *c, uint32_t width, uint32_t planes,
                             const wavelet_group *groups, size_t numGroups,
                             int dtype, uint64_t nodataBits);

typedef enum { GEOZL_NODATA_NONE = 0, GEOZL_NODATA_NAN = 1, GEOZL_NODATA_VALUE = 2,
               GEOZL_NODATA_VALUE_LOWEST = 3 } geozl_nodata_mode;
// VALUE mode needs the sample dtype. The radius is the maximum error of the codecs after
// it: use 0 for lossless and INFINITY when it is unknown. In NAN mode, 0 keeps distinct
// NaN payloads and any other value masks every NaN. VALUE_LOWEST goes before
// geozl_node_wavelet. It is VALUE with the lowest value of the dtype in the holes.
ZL_NodeID geozl_node_nodata(ZL_Compressor *c, uint32_t width, geozl_nodata_mode mode, uint64_t valueBits, int dtype, double radius);
```

Chains, `geozl/chain.h` (the bindings run the same code):

```c
typedef struct {
  int kind;        // geozl_codec_kind
  int axis;        // DELTA to WP_STATIC, from the last axis when negative
  double error;    // QUANT_LINEAR to QUANT_SQRT
  double a, b;     // QUANT_SQRT, both 0 to fit them to each tile
  uint64_t nodata; // NODATA, the bits of the sample. Any NaN means every NaN

  uint64_t divisor; // DIVIDE_BY, 0 for the greatest that divides every sample
                    // read as an unsigned number
  int level;        // ZSTD and FIELD_LZ, 0 for the default of OpenZL
  int sort;         // TOKENIZE_NUMERIC, nonzero to sort its table of values

  size_t numGroups; // WAVELET, which bands go together and their errors
  wavelet_group groups[WAVELET_MAX_GROUPS];
} geozl_codec;

const geozl_codec chain[] = {{.kind = GEOZL_CODEC_QUANT_LINEAR, .error = 2},
                             {.kind = GEOZL_CODEC_PLANAR, .axis = -2},
                             {.kind = GEOZL_OPENZL_ZIGZAG},
                             {.kind = GEOZL_CODEC_PFOR}};
```

A chain is an array that the caller owns. A codec reads only the fields that name it, and
the rest stay at 0. So a predictor without `.axis` works along the first axis, because C has
no default of -2. `QUANT_LOG` takes a fraction, `.error = 0.01` for 1 %. `chains.md` has the
rules of the order and `core/src/api/chain.c` the code.

| Function | Purpose |
| --- | --- |
| `geozl_2d_chain_check_c(chain, length, errCtx, errCtxSize)` | nonzero with the reason when the order, the numbers of a quantizer or the groups of `WAVELET` are wrong, before there is a tile |
| `geozl_2d_product_c(name, rmse, &codec)` | write a `WAVELET` with the groups of `"EcL1C"`, `"EcL2A"`, `"EcLandsatL1"` or `"EcLandsatL2"`; nonzero for another name |
| `geozl_2d_chain_on_gpu_c(chain, length, dtype)` | whether `geozl_gpu_decode` opens its frames on the GPU |
| `geozl_2d_candidate_c(index, full, dtype, shape, ndim, chain, capacity)` | the lossless chains `profile` tries, by number. Returns the length, 0 past the last |
| `geozl_2d_compress_c(chain, length, dtype, shape, ndim, src, coeffs, coeffsSize, dst, dstCapacity, &outSize, errCtx, errCtxSize)` | compress a tile. `shape` in C order, `coeffs` a `geozl_coeffs_pack` blob or `NULL` with 0 |
| `geozl_2d_bench_c(chain, length, dtype, shape, ndim, src, reps, checksum, verify, &compSize, &encSec, &decSec, errCtx, errCtxSize)` | time round trips of a tile |
| `geozl_2d_compress_bound_c(srcSize, coeffsSize)` | largest frame a compress call writes for `srcSize` bytes and a `coeffsSize` blob (0 for none); 0 on overflow |
| `geozl_2d_frame_dsize_c(frame, frameSize, &outSize)` | decompressed byte size into `outSize`; `0` on success (an empty frame gives size 0), a `ZL_ErrorCode` when unreadable |
| `geozl_2d_decompress_c(frame, frameSize, dst, dstCapacity, &outSize, verify, errCtx, errCtxSize)` | decode; `dst` must be aligned to the frame's element width (8 bytes always suffices), which the call cannot check; safe across threads; keeps up to 64 contexts for later calls |
| `geozl_2d_frame_coeffs_c(frame, frameSize, dst, dstCapacity, &outSize)` | copy the coefficient blob; `dst == NULL` queries the size; `-1` when absent |

`dtype` is a `geozl_dtype` code (`dtype.h`). There is no handle to open or close, and calls
on different threads are independent. Building the graph takes a few tens of microseconds in
each compress call.

Coefficient blobs (`coeffs.h`, no OpenZL dependency): `geozl_coeffs_size`,
`geozl_coeffs_pack`, `geozl_coeffs_parse` (returns 0 success, 1 absent or not geozl,
-1 invalid, -2 buffers too small: neither is touched, but `*outVecs` and `*outValues` are
set so a caller can size and retry).

## 3. Error conventions

- `geozl_2d_*` return `0` on success or a positive `ZL_ErrorCode`, with a one-line
  message in `errCtx`: GeoZL's reason, or OpenZL's code text with its reason and node
  name, without the transform id or the stack trace. Codes with OpenZL 0.3: `21` invalid
  parameter (a NULL, misaligned or overflowing argument, a bad coefficient blob), `30` graph
  invalid (a bad chain, or one that this tile does not take). Match on the message, not the
  number.
  The Python, R and Julia bindings carry the code on their error and treat 21 and 30 as
  an invalid request (a Python `ValueError`, a plain R error of class `geozl_invalid`, a
  Julia `ArgumentError`).
- After a failure `*outSize` is 0. `src` must be aligned to its samples and may be `NULL`
  only for an empty tile.
- Node builders return `ZL_NODE_ILLEGAL`; check with `ZL_NodeID_isValid`.
- OpenZL calls return `ZL_Report`; check `ZL_isError`, read details with
  `ZL_CCtx_getErrorContextString` or `ZL_DCtx_getErrorContextString`.

## 4. Example: a chain

```c
#include "geozl/geozl.h"

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

int main(void) {
  enum { H = 256, W = 256 };
  static uint16_t tile[H * W];
  for (int y = 0; y < H; ++y)
    for (int x = 0; x < W; ++x)
      tile[y * W + x] = (uint16_t)(2000 + 8 * y + 5 * x);

  const geozl_codec chain[] = {{.kind = GEOZL_CODEC_QUANT_LINEAR, .error = 2},
                               {.kind = GEOZL_CODEC_PLANAR, .axis = -2},
                               {.kind = GEOZL_OPENZL_ZIGZAG},
                               {.kind = GEOZL_CODEC_PFOR}};
  const size_t length = sizeof(chain) / sizeof(chain[0]);
  const size_t shape[] = {H, W};
  char err[256];

  size_t cap = geozl_2d_compress_bound_c(sizeof(tile), 0);
  void *frame = malloc(cap);
  size_t fsize = 0;
  int rc = geozl_2d_compress_c(chain, length, GEOZL_DT_U16, shape, 2, tile, NULL, 0,
                               frame, cap, &fsize, err, sizeof(err));
  if (rc != 0) { fprintf(stderr, "compress: %s (code %d)\n", err, rc); return 2; }

  size_t dsize = 0;
  rc = geozl_2d_frame_dsize_c(frame, fsize, &dsize);
  if (rc != 0) { fprintf(stderr, "unreadable frame (code %d)\n", rc); return 3; }
  uint16_t *back = malloc(dsize ? dsize : 1);   // malloc memory is suitably aligned
  size_t outSize = 0;
  rc = geozl_2d_decompress_c(frame, fsize, back, dsize, &outSize, 1, err, sizeof(err));
  if (rc != 0) { fprintf(stderr, "decompress: %s (code %d)\n", err, rc); return 4; }

  printf("frame %zu bytes, decoded %zu bytes\n", fsize, outSize);
  free(back);
  free(frame);
  return 0;
}
```

This links against `libgeozl` alone; the compiler still needs the OpenZL include
directory because `geozl.h` includes OpenZL headers.

## 5. Example: geozl nodes inside your own OpenZL graph

```c
#include "geozl/geozl.h"

#include "openzl/zl_compress.h"
#include "openzl/zl_compressor.h"
#include "openzl/zl_decompress.h"
#include "openzl/zl_input.h"
#include "openzl/zl_version.h"
#include "openzl/codecs/zl_entropy.h"
#include "openzl/codecs/zl_zigzag.h"

#include <stdint.h>
#include <stdlib.h>
#include <string.h>

// planar -> zigzag -> entropy on a uint16 raster; returns 0 when the round trip is exact
int roundtrip_u16(const uint16_t *tile, uint32_t width, size_t count) {
  ZL_Compressor *c = ZL_Compressor_create();
  ZL_NodeID planar = geozl_node_planar(c, width, 1);
  if (!ZL_NodeID_isValid(planar)) return 1;
  const ZL_NodeID nodes[2] = {planar, ZL_NODE_ZIGZAG};
  ZL_GraphID g = ZL_Compressor_registerStaticGraph_fromPipelineNodes1o(c, nodes, 2, ZL_GRAPH_ENTROPY);
  if (ZL_isError(ZL_Compressor_selectStartingGraphID(c, g))) return 2;

  ZL_CCtx *cctx = ZL_CCtx_create();
  if (ZL_isError(ZL_CCtx_refCompressor(cctx, c))) return 3;   // before setting parameters
  if (ZL_isError(ZL_CCtx_setParameter(cctx, ZL_CParam_formatVersion, ZL_MAX_FORMAT_VERSION))) return 4;
  // A lossy node also needs ZL_CParam_contentChecksum set to ZL_TernaryParam_disable.

  size_t cap = ZL_compressBound(count * sizeof(uint16_t));   // one input, store on expansion
  void *frame = malloc(cap);
  ZL_TypedRef *in = ZL_TypedRef_createNumeric(tile, sizeof(uint16_t), count);
  ZL_Report r = ZL_CCtx_compressTypedRef(cctx, frame, cap, in);
  ZL_TypedRef_free(in);
  if (ZL_isError(r)) return 5;
  size_t fsize = ZL_validResult(r);

  ZL_DCtx *dctx = ZL_DCtx_create();
  if (ZL_isError(geozl_register_decoders(dctx))) return 6;
  ZL_Report ds = ZL_getDecompressedSize(frame, fsize);
  if (ZL_isError(ds)) return 7;
  uint16_t *back = malloc(ZL_validResult(ds));
  ZL_OutputInfo info;
  // geozl frames hold one numeric output, so use the typed call; dst must be aligned to the
  // element width
  r = ZL_DCtx_decompressTyped(dctx, &info, back, ZL_validResult(ds), frame, fsize);
  int rc = ZL_isError(r) || memcmp(back, tile, count * sizeof(uint16_t)) != 0;

  free(back);
  free(frame);
  ZL_DCtx_free(dctx);
  ZL_CCtx_free(cctx);
  ZL_Compressor_free(c);
  return rc;
}
```

This example calls OpenZL directly, so it must link OpenZL too: a shared `libgeozl`
hides its vendored copy. Through CMake, `geozl::geozl` brings OpenZL along. By hand from
a build tree, link `libgeozl` plus `core/build/openzl/libopenzl.a`,
`zstd_build/lib/libzstd.a`, `lz4_build/liblz4.a` and the C++ runtime (`-lc++` on macOS).

Useful OpenZL glue from `core/src/api/chain_graph.c`:
`ZL_NODE_CONVERT_NUM_TO_SERIAL` (before `ZL_GRAPH_ZSTD`),
`ZL_NODE_CONVERT_NUM_TO_STRUCT_LE` with `ZL_Compressor_registerTransposeSplitGraph(c, backend)`,
`ZL_GRAPH_FIELD_LZ`, `ZL_GRAPH_STORE` (after serial outputs such as `pfor`),
`ZL_Compressor_registerStaticGraph_fromNode(c, node, ZL_GRAPHLIST(a, b))` for two-output
nodes such as `nodata`.

## 6. Building and linking

CMake project `core/` (C11, CMake 3.21+). Options:

| Option | Default | Effect |
| --- | --- | --- |
| `GEOZL_BUILD_FULL` | `ON` | build `geozl` (links OpenZL); `OFF` builds only the kernels |
| `GEOZL_BUILD_KERNELS_SHARED` | `ON` | build `geozl_kernels` shared library (what Python loads) |
| `GEOZL_USE_SYSTEM_OPENZL` | `OFF` | `find_package(openzl)` instead of the `extern/openzl` submodule |
| `GEOZL_SANITIZE` | `OFF` | ASan and UBSan |
| `GEOZL_WERROR` | `OFF` | warnings as errors on geozl targets |
| `GEOZL_BUILD_FUZZERS` | `OFF` | libFuzzer harnesses (clang) |
| `GEOZL_BUILD_GPU` | `OFF` | Metal on macOS, CUDA, HIP and Vulkan on Linux, CUDA and Vulkan on Windows; requires `GEOZL_BUILD_FULL` |
| `GEOZL_GPU_VULKAN` | `ON` on Linux and Windows, `OFF` on macOS | Enable Vulkan in a GPU build; macOS uses MoltenVK |
| `GEOZL_GPU_HIP` | `ON` on x86-64 Linux, `OFF` elsewhere | Enable HIP in a GPU build; needs no ROCm to build |
| `GEOZL_BUILD_WASM` | `OFF` | wasm64 JavaScript module; needs an Emscripten toolchain and `GEOZL_BUILD_FULL` |
| `GEOZL_WASM32` | `OFF` | builds that module for wasm32; `GEOZL_OPENZL_DIR` has to be the patched copy that `make wasm` writes |

At run time, HIP loads `libamdhip64.so.7` and `libhiprtc.so.7` from ROCm 7 or
later, also looking in `/opt/rocm/lib`.

- Standalone builds produce a shared `geozl` and default to `Release`; a parent project
  that sets `BUILD_SHARED_LIBS=OFF` before `add_subdirectory` gets a static one. GeoZL
  leaves the parent's build type alone, but the bundled zstd sets an empty one to
  `Release`. Link the `geozl::geozl` target; OpenZL is a public dependency.
- Only `GEOZL_API` symbols are exported; the vendored OpenZL is hidden inside a shared
  `libgeozl`.
- `make install PREFIX=/opt/geozl` installs the library and `include/geozl`.
- Keep `-ffp-contract=off` on any code that compiles geozl kernels: quantizer
  reconstructions must be bit identical on arm64 and x86-64, and FMA contraction breaks that.

## 7. The kernels library

`libgeozl_kernels` holds the pure C transforms (`planar_encode`, `pfor_encode`,
`quant_linear_resolve`, `quant_sqrt_accum_push`, `geozl_coeffs_pack`, SIMD reporting, ...)
without OpenZL. The Python package calls it through cffi in ABI mode, which is why its
signatures are mirrored by hand in `bindings/python/geozl/_ffi.py` and checked by
`test_cdef.py`. Kernels return a nonzero `int` for geometry they refuse and validate
everything they compute on, because Python can call them without any frame or binding
in between.

## 8. GPU batch decode

`geozl/gpu.h` decodes frames into device memory. `GEOZL_GPU_DEVICE_HIP` is
DLPack's `kDLROCM` (10). CUDA and HIP queue work on
`target->stream` without waiting for completion. A later call on that stream
may report an earlier failure. Metal and Vulkan finish before returning and
ignore the stream. On HIP, `target->stream` is a `hipStream_t` and target memory
is a HIP device pointer. `forceHost` is
`NULL` for automatic routing, or one byte per frame where a nonzero byte decodes
that frame on the host. `status`, the argument before `error`, is `NULL` or one
byte per frame. With it, a frame that fails on the host gets a nonzero byte, its
copies are skipped and the call goes on; device failures still fail the call.

```c
int failed = geozl_gpu_decode(gpu, framesA, countA, copiesA, nA, 2, 2,
                              &targetA, NULL, NULL, error, sizeof(error));
if (!failed)
  failed = geozl_gpu_decode(gpu, framesB, countB, copiesB, nB, 2, 2,
                            &targetB, NULL, NULL, error, sizeof(error));
int synced = geozl_gpu_synchronize(gpu, error, sizeof(error));
if (failed || synced)
  return 1;
/* targetA and targetB can now be read, freed or reused. */
```

- Keep the target and stream alive until the queued work finishes. A later decode
  on the same stream need not wait for it. On CUDA the stream belongs to the
  device's primary context; on HIP it belongs to the device.
- Frames, the bytes they point to, copies and `forceHost` may be reused once the
  call returns. Invalid arguments fail a call before it waits on or reports
  earlier work. After a failure the target's contents are unspecified, and work
  queued by earlier calls may still write to it.
- A decoder serves one decode, synchronize or download at a time. An overlap
  fails with `GPU decoder is serving another call`. `geozl_gpu_alloc`,
  `geozl_gpu_pointer` and `geozl_gpu_free` may run on other threads meanwhile;
  `geozl_gpu_destroy` must not overlap any call.
- `geozl_gpu_download(gpu, memory, offset, dst, bytes, error, errorCapacity)`
  waits for this decoder's queued work, then copies `bytes` bytes of `memory`,
  starting at `offset`, into host `dst`. GeoZL must have allocated it on
  the same device, and the range must fit it. Finish writes queued by another
  decoder first. Invalid arguments fail before the wait. The call returns 0
  on success and writes a failure reason to `error`. With a `NULL` decoder it
  copies without waiting, even during a decode or after `geozl_gpu_destroy`.
  Finish every write first.
- `geozl_gpu_dlpack(memory, offset, count, code, bits, versioned, error,
  errorCapacity)` describes CUDA, HIP or Metal samples as a 1D DLPack
  object that another library can read without a copy. It returns a
  `DLManagedTensorVersioned`, or a `DLManagedTensor` when `versioned` is 0. The
  object keeps memory alive until its deleter runs, even after `geozl_gpu_free`
  and `geozl_gpu_destroy`. Finish every write first. Vulkan memory fails with
  `GPU memory cannot be exported to DLPack`, unless it comes from
  `geozl_gpu_alloc_sycl`. That memory goes out as `kDLOneAPI` (14) with device 0.
- `geozl_gpu_idle(memory)` is nonzero when a decode may reuse shared memory. On CUDA and
  HIP the last DLPack deleter waits for all work queued on the card, and this call never
  waits. On Metal, Vulkan, SYCL and WebGPU it is always 0, because GeoZL cannot tell when
  another library has finished. It cannot see a decode that you queued.
- Changing streams waits for pending calls, and so does growing device scratch
  on CUDA without memory pools. The decoder keeps two pinned staging arenas
  until destruction. They grow with the compressed and host-decoded bytes of a
  call, so bound them by the batch size.
- On CUDA, HIP and Vulkan, whole-frame copies can decode straight into the target.
  Other copies use `place`.
- Frames that end in `pfor`, `lanes` or `wavelet` decode on the device when they have one
  chunk and elements of the width of the target samples, 1 or 2 bytes for `pfor`, up to 4
  for `lanes` and 2 for `wavelet`. The others decode with OpenZL on the CPU.
- Wavelet frames need up to about 1 GiB of device memory besides the target, which the
  decoder keeps.
- The GPU finds and checks the blocks of `planar_zigzag_pfor` frames and the strips of
  wavelet frames, so a malformed one fails the same call on Metal and Vulkan and, on CUDA
  and HIP, a later call or `geozl_gpu_synchronize`.
- `geozl_gpu_alloc_export` allocates a Vulkan target for another API such as Level
  Zero, or CUDA with Windows. `out->handle` is a `dma_buf` on Linux or an NT handle on
  Windows. The caller closes it unless a Linux import takes ownership. If the backend or
  driver cannot export it, the call fails with `GPU memory cannot be exported`. Use
  `geozl_gpu_alloc` and copy the samples then.
- `geozl_gpu_alloc_sycl` allocates a Vulkan target for PyTorch on Intel. `queue` is
  the address in `torch.xpu.current_stream().sycl_queue`, and `*pointer` receives the
  address for the queue's kernels. `geozl_gpu_sycl_device` gives the Vulkan device to
  pass to `geozl_gpu_create`. Wait for the stream before decoding into the same
  memory again; `geozl_gpu_free` waits for that queue and for no other. SYCL 8 or 9 and
  Level Zero must be in the process.
- Vulkan (`GEOZL_GPU_DEVICE_VULKAN`) opens its own `VkDevice`, so its targets
  must come from `geozl_gpu_alloc`, `geozl_gpu_alloc_export` or
  `geozl_gpu_alloc_sycl` on that device. Align `target->offset` for
  storage buffers. Device indices put non-CPU devices before CPU
  implementations, and devices without full 32-lane subgroups are rejected.
- WebGPU (`GEOZL_GPU_DEVICE_WEBGPU`, 15) is available through the JavaScript
  package. `geozl.createGpuDecoder({device, maxBatchBytes, verify})` opens it.
  `await decoder.decompress(frames, dtype)` gives a `GPUBuffer` region per frame as
  `{buffer, byteOffset, byteLength, dtype}`. The page must await
  `geozlWebgpu.settled` before `geozl_gpu_synchronize` and before it decodes again.
  `geozl_gpu_download` is unavailable on WebGPU.
