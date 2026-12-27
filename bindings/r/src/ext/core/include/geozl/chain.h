#ifndef GEOZL_CHAIN_H
#define GEOZL_CHAIN_H

#include "geozl/export.h"

#include <stddef.h>
#include <stdint.h>

#if defined(__cplusplus)
extern "C" {
#endif

// A chain is an array of codecs that a tile goes through in order. The bindings
// have a copy of these numbers.
typedef enum {
  GEOZL_CODEC_NODATA = 0,

  GEOZL_CODEC_QUANT_LINEAR = 1, // |x - x^| <= error
  GEOZL_CODEC_QUANT_LOG = 2,    // |x - x^| <= error * |x|
  GEOZL_CODEC_QUANT_SQRT = 3,   // |x - x^| <= error * sqrt(a + b*x)

  GEOZL_CODEC_TOKENIZE = 4,
  GEOZL_CODEC_DELTA = 5,
  GEOZL_CODEC_PLANAR = 6,
  GEOZL_CODEC_MED = 7,
  GEOZL_CODEC_AVERAGE = 8,
  GEOZL_CODEC_WP_STATIC = 9,
  GEOZL_CODEC_ZIGZAG = 10,
  GEOZL_CODEC_TRANSPOSE = 11,

  // One of these ends the chain, and nothing goes after it.
  GEOZL_CODEC_ENTROPY = 12,
  GEOZL_CODEC_ZSTD = 13,
  GEOZL_CODEC_FIELD_LZ = 14,
  GEOZL_CODEC_CATEGORICAL = 15,
  GEOZL_CODEC_SPARSE = 16,
  GEOZL_CODEC_PFOR = 17,
  GEOZL_CODEC_LANES = 18,
  // These end it too. They take the bands of a satellite product and bound the
  // root mean square error of each wavelet block.
  GEOZL_CODEC_EC_L1C = 19,
  GEOZL_CODEC_EC_L2A = 20,
  GEOZL_CODEC_EC_LANDSAT_L1 = 21,
  GEOZL_CODEC_EC_LANDSAT_L2 = 22
} geozl_codec_kind;

#define GEOZL_CHAIN_MAX 64 // codecs in a chain

// A codec reads the fields that name it and no other. Set the rest to 0. axis
// has no default here, 0 is the first axis. The bindings use -1 for DELTA, the
// sample at the left, and -2 for the others, the row above.
typedef struct {
  int kind;        // geozl_codec_kind
  int axis;        // DELTA to WP_STATIC, from the last axis when negative
  double error;    // QUANT_LINEAR to QUANT_SQRT, or the rmse of an EC codec
  double a, b;     // QUANT_SQRT, both 0 to fit them to each tile
  uint64_t nodata; // NODATA, the bits of the sample. Any NaN means every NaN
} geozl_codec;

// Return nonzero, with the reason in errCtx, for a chain that no tile can use.
// NODATA goes first. A quantizer or an EC codec goes first or right after
// NODATA. The other codecs take any order and can repeat.
GEOZL_API int geozl_2d_chain_check_c(const geozl_codec *chain, size_t length,
                                     char *errCtx, size_t errCtxSize);

// Return nonzero when geozl_gpu_decode can open on the GPU what this chain
// writes for samples of dtype.
GEOZL_API int geozl_2d_chain_on_gpu_c(const geozl_codec *chain, size_t length,
                                      int dtype);

// Write one of the lossless chains worth a try on a tile, up to capacity codecs
// of it. index counts them from 0. Return the length of the chain, or 0 past the
// last one. full tries the other predictors too.
GEOZL_API size_t geozl_2d_candidate_c(size_t index, int full, int dtype,
                                      const size_t *shape, size_t ndim,
                                      geozl_codec *chain, size_t capacity);

#if defined(__cplusplus)
}
#endif

#endif // GEOZL_CHAIN_H
