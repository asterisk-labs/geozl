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

  GEOZL_CODEC_DELTA = 4,
  GEOZL_CODEC_PLANAR = 5,
  GEOZL_CODEC_MED = 6,
  GEOZL_CODEC_AVERAGE = 7,
  GEOZL_CODEC_WP_STATIC = 8,

  // One of these ends the chain, and nothing goes after it.
  GEOZL_CODEC_CATEGORICAL = 9,
  GEOZL_CODEC_SPARSE = 10,
  GEOZL_CODEC_PFOR = 11,
  GEOZL_CODEC_LANES = 12,
  // These end it too. They take the bands of a satellite product and bound the
  // root mean square error of each wavelet block.
  GEOZL_CODEC_EC_L1C = 13,
  GEOZL_CODEC_EC_L2A = 14,
  GEOZL_CODEC_EC_LANDSAT_L1 = 15,
  GEOZL_CODEC_EC_LANDSAT_L2 = 16,

  // The codecs of OpenZL that fit in a chain, named as in its Python package.
  GEOZL_OPENZL_ZIGZAG = 100,
  GEOZL_OPENZL_DELTA_INT = 101,
  GEOZL_OPENZL_DIVIDE_BY = 102,
  GEOZL_OPENZL_RANGE_PACK = 103,
  GEOZL_OPENZL_TRANSPOSE_SPLIT = 104,
  GEOZL_OPENZL_TOKENIZE_NUMERIC = 105,
  GEOZL_OPENZL_FLOAT16_DECONSTRUCT = 106,
  GEOZL_OPENZL_BFLOAT16_DECONSTRUCT = 107,
  GEOZL_OPENZL_FLOAT32_DECONSTRUCT = 108,
  // These end the chain.
  GEOZL_OPENZL_ENTROPY = 109,
  GEOZL_OPENZL_HUFFMAN = 110,
  GEOZL_OPENZL_FSE = 111,
  GEOZL_OPENZL_ZSTD = 112,
  GEOZL_OPENZL_FIELD_LZ = 113,
  GEOZL_OPENZL_BITPACK = 114,
  GEOZL_OPENZL_FLATPACK = 115,
  GEOZL_OPENZL_CONSTANT = 116,
  GEOZL_OPENZL_COMPRESS = 117,
  GEOZL_OPENZL_STORE = 118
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

  uint64_t divisor; // DIVIDE_BY, 0 for the greatest that divides every sample
                    // read as an unsigned number
  int level;        // ZSTD and FIELD_LZ, 0 for the default of OpenZL
  int sort;         // TOKENIZE_NUMERIC, nonzero to sort its table of values
} geozl_codec;

// Check the order of the codecs and the numbers of a quantizer or an EC codec,
// before there is a tile. Return nonzero, with the reason in errCtx, when one
// is wrong. NODATA goes first, a quantizer or an EC codec first or right after
// it, and the codec that ends the chain last. The others take any order and can
// repeat. geozl_2d_compress_c also refuses what depends on the tile, such as an
// axis that it lacks.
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
