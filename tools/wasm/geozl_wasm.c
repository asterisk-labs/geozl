#include "geozl/geozl.h"

#include <emscripten/emscripten.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>

// geozl_api.js writes the codecs of a chain at these offsets.
_Static_assert(sizeof(geozl_codec) == 56 && offsetof(geozl_codec, axis) == 4 &&
                   offsetof(geozl_codec, error) == 8 &&
                   offsetof(geozl_codec, a) == 16 &&
                   offsetof(geozl_codec, b) == 24 &&
                   offsetof(geozl_codec, nodata) == 32 &&
                   offsetof(geozl_codec, divisor) == 40 &&
                   offsetof(geozl_codec, level) == 48 &&
                   offsetof(geozl_codec, sort) == 52,
               "geozl_codec must match OFFSETS in geozl_api.js");

EMSCRIPTEN_KEEPALIVE void *geozl_wasm_malloc(size_t size) {
  return malloc(size == 0 ? 1 : size);
}

EMSCRIPTEN_KEEPALIVE void geozl_wasm_free(void *ptr) { free(ptr); }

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
