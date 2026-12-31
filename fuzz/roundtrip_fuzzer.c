// Turn bytes into a tile and a chain, compress the tile and check that it comes
// back as the chain promises.

#include "fuzzer.h"

#include "geozl/dtype.h"
#include "geozl/geozl.h"

#include "../core/src/common/half.h" // not installed

#include "openzl/zl_errors.h"

#include <float.h>
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#define MAX_ELTS 4096
#define MAX_AXES 3
#define MAX_CODECS 10

typedef struct {
  const uint8_t *p;
  size_t n, i;
} bits;

static uint64_t take(bits *b, size_t k) {
  uint64_t v = 0;
  for (size_t j = 0; j < k; ++j)
    v |= (uint64_t)(b->i < b->n ? b->p[b->i++] : 0) << (8 * j);
  return v;
}

// Eight random bytes are seldom an error that suits a tile, so a number is one
// byte of digits and one of scale.
static double take_number(bits *b) {
  const double digits = (double)take(b, 1);
  return ldexp(digits, (int)take(b, 1) % 48 - 40);
}

// A codec from first to last, or one of OpenZL from firstZl to lastZl.
static int take_kind(bits *b, int first, int last, int firstZl, int lastZl) {
  const int own = last - first + 1;
  const int at = (int)take(b, 1) % (own + lastZl - firstZl + 1);
  return at < own ? first + at : firstZl + at - own;
}

// The codecs come in the order that a chain asks for, or nearly every chain
// would be refused before its tile is read.
static size_t take_chain(bits *b, geozl_codec chain[MAX_CODECS]) {
  const unsigned head = (unsigned)take(b, 1);
  size_t length = 0;
  if (head & 1)
    chain[length++] =
        (geozl_codec){.kind = GEOZL_CODEC_NODATA, .nodata = take(b, 8)};
  const int quant = (int)(head >> 1) % 4; // 0 for none
  if (quant != 0) {
    geozl_codec *q = &chain[length++];
    *q = (geozl_codec){.kind = GEOZL_CODEC_QUANT_LINEAR + quant - 1,
                       .error = take_number(b)};
    if (quant == 3 && (head & 8)) {
      q->a = take_number(b);
      q->b = take_number(b);
    }
  }
  for (unsigned middle = head >> 4 & 7; middle > 0; --middle) {
    geozl_codec *codec = &chain[length++];
    *codec = (geozl_codec){.kind = take_kind(b, GEOZL_CODEC_DELTA,
                                             GEOZL_CODEC_WP_STATIC,
                                             GEOZL_OPENZL_ZIGZAG,
                                             GEOZL_OPENZL_FLOAT32_DECONSTRUCT)};
    const int option = (int)take(b, 1) % 8;
    codec->axis = option - 4;
    codec->divisor = (uint64_t)option;
    codec->sort = option & 1;
  }
  // The EC codecs stay out, their search takes seconds under the sanitizers.
  geozl_codec *ending = &chain[length++];
  *ending = (geozl_codec){
      .kind = take_kind(b, GEOZL_CODEC_CATEGORICAL, GEOZL_CODEC_LANES,
                        GEOZL_OPENZL_ENTROPY, GEOZL_OPENZL_STORE)};
  ending->level = (int)take(b, 1) % 8 - 2;
  return length;
}

// Random bits of a float are seldom numbers that one grid can hold, so plain
// takes them from 16-bit integers.
static void take_tile(bits *b, int dtype, int plain, size_t elts, void *out) {
  const size_t width = geozl_dtype_width(dtype);
  for (size_t i = 0; i < elts; ++i) {
    if (!plain || dtype < GEOZL_DT_F16) {
      const uint64_t v = take(b, width); // little endian, as the machines are
      memcpy((char *)out + i * width, &v, width);
      continue;
    }
    const uint16_t v = (uint16_t)take(b, 2);
    const float f = v == UINT16_MAX ? NAN : ((float)v - 32768.0f) / 8.0f;
    if (dtype == GEOZL_DT_F16)
      ((uint16_t *)out)[i] = geozl_float_to_half(f);
    else if (dtype == GEOZL_DT_F32)
      ((float *)out)[i] = f;
    else
      ((double *)out)[i] = f;
  }
}

static double value(const void *tile, int dtype, size_t i) {
  switch (dtype) {
  case GEOZL_DT_U8:
    return ((const uint8_t *)tile)[i];
  case GEOZL_DT_U16:
    return ((const uint16_t *)tile)[i];
  case GEOZL_DT_U32:
    return ((const uint32_t *)tile)[i];
  case GEOZL_DT_U64:
    return (double)((const uint64_t *)tile)[i];
  case GEOZL_DT_I8:
    return ((const int8_t *)tile)[i];
  case GEOZL_DT_I16:
    return ((const int16_t *)tile)[i];
  case GEOZL_DT_I32:
    return ((const int32_t *)tile)[i];
  case GEOZL_DT_I64:
    return (double)((const int64_t *)tile)[i];
  case GEOZL_DT_F16:
    return geozl_half_to_float(((const uint16_t *)tile)[i]);
  case GEOZL_DT_F32:
    return ((const float *)tile)[i];
  default:
    return ((const double *)tile)[i];
  }
}

// The error that a quantizer allows at x, worked out here because the codec
// would agree with its own idea of it however wrong it is.
static double bound(const geozl_codec *quant, int dtype, double x) {
  switch (quant->kind) {
  case GEOZL_CODEC_QUANT_LINEAR:
    return quant->error;
  case GEOZL_CODEC_QUANT_LOG: {
    // The gap between neighbours is flat below the smallest normal, and no grid
    // reaches down there.
    const double normal = dtype == GEOZL_DT_F16   ? 0x1p-14
                          : dtype == GEOZL_DT_F32 ? FLT_MIN
                          : dtype == GEOZL_DT_F64 ? DBL_MIN
                                                  : 0.0;
    return fabs(x) < normal ? INFINITY : quant->error * fabs(x);
  }
  default:
    if (quant->a == 0.0 && quant->b == 0.0)
      return INFINITY; // the curve came from a fit
    if (quant->a == 0.0)
      return quant->error * sqrt(quant->b) * sqrt(x); // b * x can underflow
    return quant->error * sqrt(quant->a + quant->b * x);
  }
}

static void check_quantized(const geozl_codec *chain, int dtype, size_t elts,
                            const void *src, const void *back) {
  const size_t width = geozl_dtype_width(dtype);
  const int marked = chain[0].kind == GEOZL_CODEC_NODATA;
  uint64_t hole = 0;
  memcpy(&hole, &chain[0].nodata, width);
  for (size_t i = 0; i < elts; ++i) {
    uint64_t in = 0, out = 0;
    memcpy(&in, (const char *)src + i * width, width);
    memcpy(&out, (const char *)back + i * width, width);
    const double x = value(src, dtype, i), y = value(back, dtype, i);
    if (isnan(x) != isnan(y))
      abort();
    if (isnan(x))
      continue;
    // A hole comes back with its bits, and no other sample turns into one.
    if (marked && (in == hole) != (out == hole))
      abort();
    // A double does not hold every integer past 2^53, so there the difference
    // would measure this harness.
    if (in == out || (width == 8 && dtype != GEOZL_DT_F64 &&
                      fmax(fabs(x), fabs(y)) > 0x1p53))
      continue;
    if (!(fabs(x - y) <= bound(&chain[marked], dtype, x)))
      abort();
  }
}

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
  bits b = {data, size, 0};
  const int dtype = (int)take(&b, 1) % (GEOZL_DT_F64 + 1);
  const unsigned flags = (unsigned)take(&b, 1);
  const size_t ndim = flags % (MAX_AXES + 1);
  size_t shape[MAX_AXES] = {0}, elts = 1;
  for (size_t k = 0; k < ndim; ++k) {
    shape[k] = take(&b, 2) % (MAX_ELTS / (elts ? elts : 1) + 1);
    elts *= shape[k];
  }
  geozl_codec chain[MAX_CODECS];
  const size_t length = take_chain(&b, chain);

  // Exact heap allocations let ASan catch reads past the tile.
  const size_t bytes = elts * geozl_dtype_width(dtype);
  const size_t cap = geozl_2d_compress_bound_c(bytes, 0);
  unsigned char *src = malloc(bytes), *back = malloc(bytes);
  unsigned char *frame = malloc(cap);
  take_tile(&b, dtype, flags & 4, elts, src);
  if (chain[0].kind == GEOZL_CODEC_NODATA && (flags & 8) && elts != 0) {
    const size_t at = chain[0].nodata % elts; // a value that the tile has
    memcpy(&chain[0].nodata, src + at * geozl_dtype_width(dtype),
           geozl_dtype_width(dtype));
  }

  char err[256];
  size_t frameSize = 0, got = 0;
  const int early = geozl_2d_chain_check_c(chain, length, err, sizeof err) != 0;
  const int rc =
      geozl_2d_compress_c(chain, length, dtype, shape, ndim, src, NULL, 0,
                          frame, cap, &frameSize, err, sizeof err);
  if (rc != 0) {
    // Every refusal has its own reason. OpenZL failing to build the graph means
    // that the API misses a check.
    if (rc != (int)(early ? ZL_ErrorCode_parameter_invalid
                          : ZL_ErrorCode_graph_invalid) ||
        frameSize != 0 || err[0] == '\0' ||
        strstr(err, "OpenZL could not build") != NULL)
      abort();
  } else {
    if (early ||
        geozl_2d_decompress_c(frame, frameSize, back, bytes, &got, 1, err,
                              sizeof err) != 0 ||
        got != bytes)
      abort();
    const int first = chain[chain[0].kind == GEOZL_CODEC_NODATA].kind;
    if (first >= GEOZL_CODEC_QUANT_LINEAR && first <= GEOZL_CODEC_QUANT_SQRT)
      check_quantized(chain, dtype, elts, src, back);
    else if (memcmp(back, src, bytes) != 0)
      abort();
  }
  free(frame);
  free(back);
  free(src);
  return 0;
}
