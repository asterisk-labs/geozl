#include "geozl/geozl.h"
#include "geozl/gpu.h"

#include <emscripten/emscripten.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

// geozl_api.js writes the codecs of a chain at these offsets.
_Static_assert(sizeof(geozl_codec) == 256 && offsetof(geozl_codec, axis) == 4 &&
                   offsetof(geozl_codec, error) == 8 &&
                   offsetof(geozl_codec, a) == 16 &&
                   offsetof(geozl_codec, b) == 24 &&
                   offsetof(geozl_codec, nodata) == 32 &&
                   offsetof(geozl_codec, divisor) == 40 &&
                   offsetof(geozl_codec, level) == 48 &&
                   offsetof(geozl_codec, sort) == 52 &&
                   offsetof(geozl_codec, numGroups) == 56 &&
                   offsetof(geozl_codec, groups) == 64,
               "geozl_codec must match OFFSETS in geozl_api.js");
_Static_assert(sizeof(wavelet_group) == 24 &&
                   offsetof(wavelet_group, planes) == 1 &&
                   offsetof(wavelet_group, predictedBy) == 9 &&
                   offsetof(wavelet_group, rmse) == 16,
               "wavelet_group must match packGroups in geozl_api.js");

_Static_assert(sizeof(GeozlGpuFrame) == 3 * sizeof(size_t),
               "GeozlGpuFrame has another size");

EMSCRIPTEN_KEEPALIVE int geozl_wasm_word_bytes(void) { return sizeof(size_t); }

EMSCRIPTEN_KEEPALIVE void *geozl_wasm_malloc(size_t size) {
  return malloc(size == 0 ? 1 : size);
}

EMSCRIPTEN_KEEPALIVE void geozl_wasm_free(void *ptr) { free(ptr); }

EMSCRIPTEN_KEEPALIVE int geozl_wasm_product(const char *name, double rmse,
                                            geozl_codec *codec) {
  return geozl_2d_product_c(name, rmse, codec);
}

EMSCRIPTEN_KEEPALIVE int geozl_wasm_compress(
    const geozl_codec *chain, size_t length, int dtype, const size_t *shape,
    size_t ndim, const void *src, void *dst, size_t dstCapacity,
    size_t *outSize, char *errCtx, size_t errCtxSize) {
  return geozl_2d_compress_c(chain, length, dtype, shape, ndim, src, NULL, 0,
                             dst, dstCapacity, outSize, errCtx, errCtxSize);
}

EMSCRIPTEN_KEEPALIVE int geozl_wasm_frame_dsize(const void *frame,
                                                size_t frameSize,
                                                size_t *outSize) {
  return geozl_2d_frame_dsize_c(frame, frameSize, outSize);
}

EMSCRIPTEN_KEEPALIVE size_t geozl_wasm_compress_bound(size_t srcSize) {
  return geozl_2d_compress_bound_c(srcSize, 0);
}

EMSCRIPTEN_KEEPALIVE const char *geozl_wasm_legacy_notice(void) {
  return geozl_legacy_notice();
}

EMSCRIPTEN_KEEPALIVE int geozl_wasm_decompress(
    const void *frame, size_t frameSize, void *dst, size_t dstCapacity,
    size_t *outSize, int verify, char *errCtx, size_t errCtxSize) {
  return geozl_2d_decompress_c(frame, frameSize, dst, dstCapacity, outSize,
                               verify, errCtx, errCtxSize);
}

EMSCRIPTEN_KEEPALIVE GeozlGpu *geozl_wasm_gpu_create(int device,
                                                     size_t maxDecodedBytes,
                                                     int verify, char *error,
                                                     size_t errorCapacity) {
  return geozl_gpu_create(GEOZL_GPU_DEVICE_WEBGPU, device, 1, maxDecodedBytes,
                          verify, error, errorCapacity);
}

EMSCRIPTEN_KEEPALIVE void geozl_wasm_gpu_destroy(GeozlGpu *gpu) {
  geozl_gpu_destroy(gpu);
}

EMSCRIPTEN_KEEPALIVE int
geozl_wasm_gpu_decode(GeozlGpu *gpu, const GeozlGpuFrame frames[],
                      const size_t offsets[], size_t frameCount, size_t width,
                      size_t target, size_t targetBytes, char *error,
                      size_t errorCapacity) {
  GeozlGpuCopy *copies = calloc(frameCount, sizeof(*copies));
  if (copies == NULL) {
    snprintf(error, errorCapacity, "out of memory");
    return 1;
  }
  for (size_t i = 0; i < frameCount; ++i)
    copies[i] = (GeozlGpuCopy){
        .frame = i,
        .sourceStep = width,
        .destination = offsets[i],
        .destinationStep = width,
        .width = (uint32_t)(frames[i].decodedBytes / width),
        .rows = 1,
    };
  const GeozlGpuTarget memory = {.memory = (void *)target,
                                 .bytes = targetBytes};
  const int failed =
      geozl_gpu_decode(gpu, frames, frameCount, copies, frameCount, width,
                       width, &memory, NULL, NULL, error, errorCapacity);
  free(copies);
  return failed;
}

EMSCRIPTEN_KEEPALIVE int geozl_wasm_gpu_synchronize(GeozlGpu *gpu, char *error,
                                                    size_t errorCapacity) {
  return geozl_gpu_synchronize(gpu, error, errorCapacity);
}
