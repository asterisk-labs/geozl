// The test of geozl/geozl.h, and an example of how to call it. The first tests
// compress tiles with chains of codecs. The others build OpenZL graphs with the
// nodes of GeoZL and pass arguments that no binding can pass.

#include "api/dctx_pool.h"
#include "geozl/dtype.h"
#include "geozl/geozl.h"

#include "openzl/zl_compress.h"
#include "openzl/zl_compressor.h"
#include "openzl/zl_decompress.h"
#include "openzl/zl_errors.h"
#include "openzl/zl_input.h"
#include "openzl/codecs/zl_bitunpack.h"
#include "openzl/codecs/zl_entropy.h"
#include "openzl/codecs/zl_store.h"

#include <float.h>
#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int failures = 0;

#define CHECK(cond)                                                            \
  do {                                                                         \
    if (!(cond)) {                                                             \
      printf("  FAIL %s:%d  %s\n", __FILE__, __LINE__, #cond);                 \
      ++failures;                                                              \
    }                                                                          \
  } while (0)

#define LEN(array) (sizeof(array) / sizeof((array)[0]))

#define W 256
#define H 256
#define N (W * H)

static uint16_t src[N];
static uint16_t back[N];
static const size_t shape[] = {H, W};

// Guess each sample from the one at its left and the row above, turn the
// differences into small unsigned numbers and pack their bits.
static const geozl_codec planar[] = {{.kind = GEOZL_CODEC_PLANAR, .axis = -2},
                                     {.kind = GEOZL_OPENZL_ZIGZAG},
                                     {.kind = GEOZL_CODEC_PFOR}};
static const geozl_codec entropy[] = {{.kind = GEOZL_OPENZL_ENTROPY}};
static const geozl_codec zstd[] = {{.kind = GEOZL_OPENZL_ZSTD}};

// Counts with variance close to their mean over a wide range of means, the
// texture the SQRT fit needs.
static void fill(void) {
  uint32_t s = 0x2468aceu;
  for (size_t y = 0; y < H; ++y)
    for (size_t x = 0; x < W; ++x) {
      const double mean = 50.0 + 8.0 * (double)x + 2.0 * (double)y;
      double g = -6.0;
      for (int k = 0; k < 12; ++k) {
        s = s * 1664525u + 1013904223u;
        g += (double)(s >> 8) / 16777216.0;
      }
      src[y * W + x] = (uint16_t)lround(mean + g * sqrt(mean));
    }
}

// A refusal with its code and its reason in err.
#define REFUSED(rc, code, needle)                                              \
  do {                                                                         \
    CHECK((rc) == (code));                                                     \
    CHECK(strstr(err, (needle)) != NULL);                                      \
    if (strstr(err, (needle)) == NULL)                                         \
      printf("  wanted \"%s\", got \"%s\"\n", (needle), err);                  \
  } while (0)

// The shape tells a chain where the row above is, so one serves every tile.
static void one_chain_takes_any_shape(void) {
  static const struct {
    size_t ndim, shape[3];
  } tiles[] = {{2, {H, W}}, {2, {100, 30}}, {3, {4, H / 4, W}}};
  static unsigned char frame[2 * sizeof src];
  char err[256];
  for (size_t i = 0; i < LEN(tiles); ++i) {
    size_t bytes = sizeof(uint16_t), size = 0, got = 0;
    for (size_t k = 0; k < tiles[i].ndim; ++k)
      bytes *= tiles[i].shape[k];
    CHECK(geozl_2d_compress_c(planar, LEN(planar), GEOZL_DT_U16, tiles[i].shape,
                              tiles[i].ndim, src, NULL, 0, frame, sizeof frame,
                              &size, err, sizeof err) == 0);
    CHECK(size != 0 && size < bytes);
    CHECK(geozl_2d_decompress_c(frame, size, back, sizeof back, &got, 1, err,
                                sizeof err) == 0);
    CHECK(got == bytes && memcmp(back, src, bytes) == 0);
  }
}

// On a tile (bands, rows, columns) axis 0 is the band before.
static void axis_0_is_the_band_before(void) {
  enum { BANDS = 3 };
  static const size_t bands[] = {BANDS, H, W};
  static uint16_t tile[BANDS * N], out[BANDS * N];
  static unsigned char frame[2 * sizeof tile];
  for (size_t i = 0; i < BANDS * N; ++i)
    tile[i] = (uint16_t)(src[i % N] + i / N);
  size_t size[2] = {0};
  for (int k = 0; k < 2; ++k) {
    const geozl_codec chain[] = {
        {.kind = GEOZL_CODEC_DELTA, .axis = k == 0 ? 0 : -2},
        {.kind = GEOZL_OPENZL_ZIGZAG},
        {.kind = GEOZL_CODEC_PFOR}};
    char err[256];
    size_t got = 0;
    CHECK(geozl_2d_compress_c(chain, LEN(chain), GEOZL_DT_U16, bands, 3, tile,
                              NULL, 0, frame, sizeof frame, &size[k], err,
                              sizeof err) == 0);
    CHECK(geozl_2d_decompress_c(frame, size[k], out, sizeof out, &got, 1, err,
                                sizeof err) == 0);
    CHECK(got == sizeof tile && memcmp(out, tile, sizeof tile) == 0);
  }
  CHECK(size[0] < size[1]);
}

// Under a quantizer a NaN comes back as NaN. An infinity has to be marked,
// because no error is small beside it.
static void a_quantizer_meets_nan_and_infinity(void) {
  static float tile[N], out[N];
  static unsigned char frame[2 * sizeof tile];
  const float inf = INFINITY;
  uint32_t bits;
  memcpy(&bits, &inf, sizeof bits);
  const geozl_codec chain[] = {{.kind = GEOZL_CODEC_NODATA, .nodata = bits},
                               {.kind = GEOZL_CODEC_QUANT_LINEAR, .error = 0.5},
                               {.kind = GEOZL_CODEC_PLANAR, .axis = -2},
                               {.kind = GEOZL_OPENZL_ZIGZAG},
                               {.kind = GEOZL_OPENZL_TRANSPOSE_SPLIT},
                               {.kind = GEOZL_OPENZL_ENTROPY}};
  for (size_t i = 0; i < N; ++i)
    tile[i] = i % 97 == 0 ? NAN : (float)src[i] / 8;

  char err[256];
  for (int marked = 0; marked < 2; ++marked) {
    size_t size = 99, got = 0;
    if (marked) {
      tile[1] = INFINITY;
      const int rc = geozl_2d_compress_c(
          chain + 1, LEN(chain) - 1, GEOZL_DT_F32, shape, 2, tile, NULL, 0,
          frame, sizeof frame, &size, err, sizeof err);
      REFUSED(rc, ZL_ErrorCode_graph_invalid, "Nodata");
      CHECK(size == 0);
    }
    CHECK(geozl_2d_compress_c(chain + !marked, LEN(chain) - !marked,
                              GEOZL_DT_F32, shape, 2, tile, NULL, 0, frame,
                              sizeof frame, &size, err, sizeof err) == 0);
    CHECK(geozl_2d_decompress_c(frame, size, out, sizeof out, &got, 1, err,
                                sizeof err) == 0);
    CHECK(got == sizeof tile);
    size_t wrong = 0;
    for (size_t i = 0; i < N; ++i)
      wrong += isnan(tile[i])
                   ? !isnan(out[i])
                   : tile[i] != out[i] && !(fabsf(tile[i] - out[i]) <= 0.5f);
    CHECK(wrong == 0);
  }
}

// What depends on the tile is refused here, and geozl_2d_chain_check_c refuses
// the rest without a tile.
static void a_tile_can_refuse_its_chain(void) {
  static const geozl_codec oneBand = {
      .kind = GEOZL_CODEC_WAVELET, .numGroups = 1, .groups = {{1, {0}, 0, 20}}};
  static const size_t flat[] = {N}, few[] = {64};
  static const float wide[64];
  static unsigned char frame[2 * sizeof src];
  char err[256];
  size_t size = 99;
  // There is no row above in a flat tile.
  int rc =
      geozl_2d_compress_c(planar, LEN(planar), GEOZL_DT_U16, flat, 1, src, NULL,
                          0, frame, sizeof frame, &size, err, sizeof err);
  REFUSED(rc, ZL_ErrorCode_graph_invalid, "Planar");
  CHECK(size == 0);
  rc = geozl_2d_compress_c(entropy, 1, GEOZL_DT_F32, few, 1, wide, NULL, 0,
                           frame, sizeof frame, &size, err, sizeof err);
  REFUSED(rc, ZL_ErrorCode_graph_invalid, "Transpose");
  geozl_codec product;
  geozl_2d_product_c("EcL2A", 20, &product);
  rc = geozl_2d_compress_c(&product, 1, GEOZL_DT_U16, shape, 2, src, NULL, 0,
                           frame, sizeof frame, &size, err, sizeof err);
  REFUSED(rc, ZL_ErrorCode_graph_invalid, "12 bands");
  for (size_t ndim = 0; ndim < 2; ++ndim) {
    rc = geozl_2d_compress_c(&oneBand, 1, GEOZL_DT_U16, flat, ndim, src, NULL,
                             0, frame, sizeof frame, &size, err, sizeof err);
    REFUSED(rc, ZL_ErrorCode_graph_invalid, "rows and columns");
  }
  rc = geozl_2d_compress_c(planar, 2, GEOZL_DT_U16, shape, 2, src, NULL, 0,
                           frame, sizeof frame, &size, err, sizeof err);
  REFUSED(rc, ZL_ErrorCode_parameter_invalid, "cannot end with Zigzag");
}

// The codecs of OpenZL that fit in a chain. The float ones take one width.
static void openzl_codecs_give_the_tile_back(void) {
  static float tile[N], out[N];
  static unsigned char frame[2 * sizeof tile];
  static const float same[4] = {1.5f, 1.5f, 1.5f, 1.5f};
  static const size_t four[] = {2, 2};
  char err[256];
  for (size_t i = 0; i < N; ++i)
    tile[i] = (float)src[i] / 8;
  for (int kind = GEOZL_OPENZL_ZIGZAG; kind <= GEOZL_OPENZL_STORE; ++kind) {
    const int ends = kind >= GEOZL_OPENZL_ENTROPY;
    const int constant = kind == GEOZL_OPENZL_CONSTANT;
    const int half = kind == GEOZL_OPENZL_FLOAT16_DECONSTRUCT ||
                     kind == GEOZL_OPENZL_BFLOAT16_DECONSTRUCT;
    const geozl_codec chain[] = {
        {.kind = ends ? GEOZL_OPENZL_TRANSPOSE_SPLIT : kind},
        {.kind = ends ? kind : GEOZL_OPENZL_ZSTD}};
    const void *in = constant ? same : tile;
    const size_t bytes = constant ? sizeof same : sizeof tile / (half ? 2 : 1);
    size_t size = 0, got = 0;
    if (half)
      REFUSED(geozl_2d_compress_c(chain, LEN(chain), GEOZL_DT_F32, shape, 2, in,
                                  NULL, 0, frame, sizeof frame, &size, err,
                                  sizeof err),
              ZL_ErrorCode_graph_invalid, "samples of 2 bytes");
    const int rc = geozl_2d_compress_c(
        chain, LEN(chain), half ? GEOZL_DT_F16 : GEOZL_DT_F32,
        constant ? four : shape, 2, in, NULL, 0, frame, sizeof frame, &size,
        err, sizeof err);
    CHECK(rc == 0 &&
          geozl_2d_decompress_c(frame, size, out, sizeof out, &got, 1, err,
                                sizeof err) == 0 &&
          got == bytes && memcmp(out, in, bytes) == 0);
    if (rc != 0)
      printf("  codec %d: %s\n", kind, err);
  }
}

// Some codecs of OpenZL look at the values of a tile.
static void openzl_codecs_refuse_some_values(void) {
  static const struct {
    const char *needle;
    geozl_codec chain[2];
  } cases[] = {
      {"DivideBy has a divisor",
       {{.kind = GEOZL_OPENZL_DIVIDE_BY, .divisor = 7},
        {.kind = GEOZL_CODEC_PFOR}}},
      {"all the same",
       {{.kind = GEOZL_OPENZL_ZIGZAG}, {.kind = GEOZL_OPENZL_CONSTANT}}},
      {"Put TransposeSplit before it",
       {{.kind = GEOZL_OPENZL_RANGE_PACK}, {.kind = GEOZL_OPENZL_ENTROPY}}},
  };
  static const size_t few[] = {N / 2};
  static unsigned char frame[2 * sizeof src];
  char err[256];
  for (size_t i = 0; i < LEN(cases); ++i) {
    size_t size = 99;
    const int rc =
        geozl_2d_compress_c(cases[i].chain, 2, GEOZL_DT_U32, few, 1, src, NULL,
                            0, frame, sizeof frame, &size, err, sizeof err);
    REFUSED(rc, ZL_ErrorCode_graph_invalid, cases[i].needle);
    CHECK(size == 0);
  }
}

// The header of a frame holds vectors of integers that belong to the caller.
static void coefficients_travel_with_the_tile(void) {
  const int32_t values[] = {2, -7, 40};
  const int32_t *vecs[] = {values};
  const uint32_t counts[] = {LEN(values)};
  static const size_t small[] = {16, W};
  static unsigned char frame[4 * 16 * W];
  unsigned char blob[64], got[64];
  char err[256];
  const size_t blobSize =
      geozl_coeffs_pack(blob, sizeof blob, vecs, counts, 1, err, sizeof err);
  size_t size = 0, n = 0;
  CHECK(blobSize != 0);
  CHECK(geozl_2d_compress_c(planar, LEN(planar), GEOZL_DT_U16, small, 2, src,
                            blob, blobSize, frame, sizeof frame, &size, err,
                            sizeof err) == 0);
  CHECK(geozl_2d_frame_coeffs_c(frame, size, NULL, 0, &n) == 0);
  CHECK(n == blobSize);
  CHECK(geozl_2d_frame_coeffs_c(frame, size, got, n - 1, &n) ==
        ZL_ErrorCode_dstCapacity_tooSmall);
  CHECK(geozl_2d_frame_coeffs_c(frame, size, got, sizeof got, &n) == 0);
  CHECK(n == blobSize && memcmp(got, blob, n) == 0);
  CHECK(geozl_2d_decompress_c(frame, size, back, sizeof back, &n, 1, err,
                              sizeof err) == 0);
  CHECK(n == 2 * 16 * W && memcmp(back, src, n) == 0);

  const int rc = geozl_2d_compress_c(planar, LEN(planar), GEOZL_DT_U16, small,
                                     2, src, "not a blob", 10, frame,
                                     sizeof frame, &size, err, sizeof err);
  REFUSED(rc, ZL_ErrorCode_parameter_invalid, "not a valid blob");
  CHECK(geozl_2d_compress_c(planar, LEN(planar), GEOZL_DT_U16, small, 2, src,
                            NULL, 0, frame, sizeof frame, &size, err,
                            sizeof err) == 0);
  CHECK(geozl_2d_frame_coeffs_c(frame, size, NULL, 0, &n) == -1);
}

// Every candidate compresses its tile and gives it back.
static void candidates_give_the_tile_back(void) {
  static const size_t bands[] = {2, 16, 32};
  static uint64_t tile[2 * 16 * 32], out[2 * 16 * 32]; // aligned for any dtype
  static unsigned char frame[2 * sizeof tile];
  memcpy(tile, src, sizeof tile);
  for (int d = GEOZL_DT_U8; d <= GEOZL_DT_F64; ++d) {
    const size_t bytes = LEN(tile) * geozl_dtype_width(d);
    geozl_codec chain[4];
    size_t length, i = 0;
    while ((length = geozl_2d_candidate_c(i, 1, d, bands, 3, chain,
                                          LEN(chain))) != 0) {
      char err[256];
      size_t size = 0, got = 0;
      const int ok =
          geozl_2d_compress_c(chain, length, d, bands, 3, tile, NULL, 0, frame,
                              sizeof frame, &size, err, sizeof err) == 0 &&
          geozl_2d_decompress_c(frame, size, out, sizeof out, &got, 1, err,
                                sizeof err) == 0 &&
          got == bytes && memcmp(out, tile, bytes) == 0;
      CHECK(ok);
      if (!ok)
        printf("  dtype %d, candidate %zu: %s\n", d, i, err);
      ++i;
    }
    CHECK(i > 0);
  }
}

// The frame that a hand built graph with a lossy node writes. Frees c.
static size_t compress_start(ZL_Compressor *c, ZL_GraphID g, void *dst,
                             size_t cap) {
  CHECK(!ZL_isError(ZL_Compressor_selectStartingGraphID(c, g)));
  ZL_CCtx *cctx = ZL_CCtx_create();
  CHECK(!ZL_isError(ZL_CCtx_refCompressor(cctx, c)));
  CHECK(!ZL_isError(ZL_CCtx_setParameter(cctx, ZL_CParam_formatVersion, 27)));
  CHECK(!ZL_isError(ZL_CCtx_setParameter(cctx, ZL_CParam_contentChecksum,
                                         ZL_TernaryParam_disable)));
  ZL_TypedRef *in = ZL_TypedRef_createNumeric(src, sizeof(uint16_t), N);
  ZL_Report r = ZL_CCtx_compressTypedRef(cctx, dst, cap, in);
  ZL_TypedRef_free(in);
  ZL_CCtx_free(cctx);
  ZL_Compressor_free(c);
  CHECK(!ZL_isError(r));
  return ZL_isError(r) ? 0 : ZL_validResult(r);
}

static size_t compress_graph(ZL_Compressor *c, ZL_NodeID q, ZL_GraphID next,
                             void *dst, size_t cap) {
  return compress_start(
      c, ZL_Compressor_registerStaticGraph_fromNode1o(c, q, next), dst, cap);
}

static size_t compress_node(const geozl_codec *quant, int nodataMode,
                            uint64_t nodataBits, const uint16_t *grid,
                            size_t numElts, void *dst, size_t cap) {
  char err[256] = {0};
  ZL_Compressor *c = ZL_Compressor_create();
  ZL_NodeID q = geozl_node_quant(c, quant, W, GEOZL_DT_U16, nodataMode,
                                 nodataBits, grid, numElts, err, sizeof err);
  CHECK(ZL_NodeID_isValid(q));
  if (!ZL_NodeID_isValid(q)) {
    printf("  quantizer %d: %s\n", quant->kind, err);
    ZL_Compressor_free(c);
    return 0;
  }
  return compress_graph(c, q, ZL_GRAPH_ENTROPY, dst, cap);
}

// The error that a quantizer allows at x. A curve that comes from a fit is not
// known here.
static double bound_at(const geozl_codec *quant, double x) {
  switch (quant->kind) {
  case GEOZL_CODEC_QUANT_LINEAR:
    return quant->error;
  case GEOZL_CODEC_QUANT_LOG:
    return quant->error * x;
  default:
    return quant->b == 0.0 ? INFINITY
                           : quant->error * sqrt(quant->a + quant->b * x);
  }
}

static void node_quant_matches_the_chain(const geozl_codec *quant) {
  const geozl_codec chain[] = {*quant, {.kind = GEOZL_OPENZL_ENTROPY}};
  const size_t cap = geozl_2d_compress_bound_c(sizeof src, 0);
  unsigned char *a = malloc(cap), *b = malloc(cap);
  const size_t na = compress_node(quant, GEOZL_NODATA_NONE, 0, src, N, a, cap);
  char err[256] = {0};
  size_t nb = 0;
  CHECK(geozl_2d_compress_c(chain, LEN(chain), GEOZL_DT_U16, shape, 2, src,
                            NULL, 0, b, cap, &nb, err, sizeof err) == 0);
  if (err[0] != '\0')
    printf("  quantizer %d: %s\n", quant->kind, err);
  size_t dsize = 1;
  CHECK(na != 0 && geozl_2d_frame_dsize_c(a, na, &dsize) == 0 &&
        dsize == sizeof src);
  size_t got = 0;
  CHECK(geozl_2d_decompress_c(a, na, back, sizeof back, &got, 1, err,
                              sizeof err) == 0 &&
        got == sizeof src);
  size_t over = 0;
  for (size_t i = 0; i < N; ++i)
    over += fabs((double)src[i] - back[i]) > bound_at(quant, src[i]);
  CHECK(over == 0);
  static uint16_t other[N];
  CHECK(geozl_2d_decompress_c(b, nb, other, sizeof other, &got, 1, err,
                              sizeof err) == 0);
  CHECK(memcmp(other, back, sizeof back) == 0);
  free(a);
  free(b);
}

// Eight rows, so the SQRT fit sees a block of sentinels.
static void node_quant_fits_without_the_sentinel(void) {
  static uint16_t holes[N + 8 * W];
  memcpy(holes, src, sizeof src);
  for (size_t i = N; i < N + 8 * W; ++i)
    holes[i] = UINT16_MAX;
  const geozl_codec quant = {.kind = GEOZL_CODEC_QUANT_SQRT, .error = 1};
  const size_t cap = geozl_2d_compress_bound_c(sizeof src, 0);
  unsigned char *a = malloc(cap), *b = malloc(cap), *d = malloc(cap);
  const size_t na = compress_node(&quant, GEOZL_NODATA_VALUE, UINT16_MAX, holes,
                                  N + 8 * W, a, cap);
  const size_t nb = compress_node(&quant, GEOZL_NODATA_NONE, 0, src, N, b, cap);
  const size_t nd =
      compress_node(&quant, GEOZL_NODATA_NONE, 0, holes, N + 8 * W, d, cap);
  CHECK(na != 0 && na == nb && memcmp(a, b, na) == 0);
  CHECK(nd != 0 && (nd != nb || memcmp(d, b, nb) != 0));
  free(a);
  free(b);
  free(d);
}

// A float grid spans its samples, and -FLT_MAX leaves no step under the bound.
static void node_quant_cuts_a_float_grid_without_the_sentinel(void) {
  static float f[N];
  for (size_t i = 0; i < N; ++i)
    f[i] = i % 7 == 0 ? -FLT_MAX : (float)src[i];
  const float sentinel = -FLT_MAX;
  uint32_t bits;
  memcpy(&bits, &sentinel, sizeof bits);
  const geozl_codec quant = {.kind = GEOZL_CODEC_QUANT_LINEAR, .error = 2};
  char err[256] = {0};
  ZL_Compressor *c = ZL_Compressor_create();
  CHECK(!ZL_NodeID_isValid(geozl_node_quant(c, &quant, W, GEOZL_DT_F32,
                                            GEOZL_NODATA_NONE, 0, f, N, err,
                                            sizeof err)));
  CHECK(ZL_NodeID_isValid(geozl_node_quant(c, &quant, W, GEOZL_DT_F32,
                                           GEOZL_NODATA_VALUE, bits, f, N, err,
                                           sizeof err)));
  ZL_Compressor_free(c);
}

static void node_quant_refuses(const geozl_codec *quant, int dtype,
                               int nodataMode, const char *needle) {
  char err[256] = {0};
  ZL_Compressor *c = ZL_Compressor_create();
  ZL_NodeID q = geozl_node_quant(c, quant, W, dtype, nodataMode, 0, src, N, err,
                                 sizeof err);
  CHECK(!ZL_NodeID_isValid(q));
  CHECK(strstr(err, needle) != NULL);
  if (strstr(err, needle) == NULL)
    printf("  wanted \"%s\", got \"%s\"\n", needle, err);
  ZL_Compressor_free(c);
}

// Each on a fresh compressor, so one refusal cannot stand in for another.
static int builds_linear(unsigned char flags, double step, int dtype) {
  ZL_Compressor *c = ZL_Compressor_create();
  const quant_linear_params p = {.flags = flags, .step = step};
  const int ok = ZL_NodeID_isValid(geozl_node_quant_linear(c, &p, dtype));
  ZL_Compressor_free(c);
  return ok;
}

static int builds_log(unsigned char flags, double step, int dtype) {
  ZL_Compressor *c = ZL_Compressor_create();
  const quant_log_params p = {.flags = flags, .step = step};
  const int ok = ZL_NodeID_isValid(geozl_node_quant_log(c, &p, dtype));
  ZL_Compressor_free(c);
  return ok;
}

static int builds_sqrt(unsigned char flags, double step, double offset,
                       int dtype) {
  ZL_Compressor *c = ZL_Compressor_create();
  const quant_sqrt_params p = {.flags = flags, .step = step, .offset = offset};
  const int ok = ZL_NodeID_isValid(geozl_node_quant_sqrt(c, &p, dtype));
  ZL_Compressor_free(c);
  return ok;
}

// What the kernels would reject at compress time, refused by the builder.
static void quant_builders_refuse_bad_input(void) {
  const quant_linear_params lin = {.flags = 0, .step = 4.0};
  const quant_log_params lg = {.flags = QUANT_LOG_FLAG_STORE_VALUES,
                               .step = 0.02};
  const quant_sqrt_params sq = {.flags = 0, .step = 0.5, .offset = 0.0};
  ZL_Compressor *c = ZL_Compressor_create();
  CHECK(!ZL_NodeID_isValid(geozl_node_quant_linear(NULL, &lin, GEOZL_DT_U16)));
  CHECK(!ZL_NodeID_isValid(geozl_node_quant_linear(c, NULL, GEOZL_DT_U16)));
  CHECK(!ZL_NodeID_isValid(geozl_node_quant_log(NULL, &lg, GEOZL_DT_U16)));
  CHECK(!ZL_NodeID_isValid(geozl_node_quant_log(c, NULL, GEOZL_DT_U16)));
  CHECK(!ZL_NodeID_isValid(geozl_node_quant_sqrt(NULL, &sq, GEOZL_DT_U16)));
  CHECK(!ZL_NodeID_isValid(geozl_node_quant_sqrt(c, NULL, GEOZL_DT_U16)));
  ZL_Compressor_free(c);

  CHECK(builds_linear(0, 4.0, GEOZL_DT_U16));
  CHECK(builds_linear(0, 0.25, GEOZL_DT_F32));
  CHECK(!builds_linear(0, 0.0, GEOZL_DT_U16));
  CHECK(!builds_linear(0, NAN, GEOZL_DT_F32));
  CHECK(!builds_linear(0, 2.5, GEOZL_DT_U16)); // integer grids take whole steps
  CHECK(!builds_linear(0x80, 4.0, GEOZL_DT_U16));
  CHECK(!builds_linear(0, 4.0, 99));
  CHECK(!builds_linear(0, 4.0, -1));

  CHECK(builds_log(QUANT_LOG_FLAG_STORE_VALUES, 0.02, GEOZL_DT_U16));
  CHECK(builds_log(0, 0.02, GEOZL_DT_F32));
  CHECK(!builds_log(QUANT_LOG_FLAG_STORE_VALUES, 0.0, GEOZL_DT_U16));
  CHECK(!builds_log(QUANT_LOG_FLAG_STORE_VALUES, INFINITY, GEOZL_DT_U16));
  CHECK(!builds_log(0, 0.02, GEOZL_DT_U16)); // integers store values
  CHECK(!builds_log(QUANT_LOG_FLAG_STORE_VALUES, 0.02, GEOZL_DT_F32));
  CHECK(!builds_log(QUANT_LOG_FLAG_STORE_VALUES, 0.02, 99));

  CHECK(builds_sqrt(0, 0.5, 0.0, GEOZL_DT_U16));
  CHECK(builds_sqrt(QUANT_SQRT_FLAG_DECODE_F32, 0.5, 4.0, GEOZL_DT_F32));
  CHECK(!builds_sqrt(0, 0.0, 0.0, GEOZL_DT_U16));
  CHECK(!builds_sqrt(0, 1e-200, 0.0, GEOZL_DT_U16)); // squares to a subnormal
  CHECK(!builds_sqrt(0, 0.5, -1.0, GEOZL_DT_U16));
  CHECK(!builds_sqrt(QUANT_SQRT_FLAG_DECODE_F32, 0.5, 0.0, GEOZL_DT_U16));
  CHECK(!builds_sqrt(0, 0.5, 0.0, 99));
}

// OpenZL would dereference a NULL compressor, so every builder refuses one.
static void builders_refuse_a_null_compressor(void) {
  CHECK(!ZL_NodeID_isValid(geozl_node_delta_w(NULL, W)));
  CHECK(!ZL_NodeID_isValid(geozl_node_delta_n(NULL, W, 1)));
  CHECK(!ZL_NodeID_isValid(geozl_node_planar(NULL, W, 1)));
  CHECK(!ZL_NodeID_isValid(geozl_node_planar_zigzag_pfor(NULL, W, 1)));
  CHECK(!ZL_NodeID_isValid(geozl_node_planar_zigzag_lanes(NULL, W, 1)));
  CHECK(!ZL_NodeID_isValid(geozl_node_lanes(NULL)));
  CHECK(!ZL_NodeID_isValid(geozl_node_med(NULL, W, 1)));
  CHECK(!ZL_NodeID_isValid(geozl_node_average(NULL, W, 1)));
  CHECK(!ZL_NodeID_isValid(geozl_node_wp_static(NULL, W, 1)));
  CHECK(!ZL_NodeID_isValid(geozl_node_deinterleave(NULL)));
  CHECK(!ZL_NodeID_isValid(geozl_node_pfor(NULL)));
  CHECK(!ZL_NodeID_isValid(
      geozl_node_nodata(NULL, W, GEOZL_NODATA_NAN, 0, GEOZL_DT_F32, 0.0)));
}

// Compress src through q and decode it into back. Frees c.
static int decodes(ZL_Compressor *c, ZL_NodeID q) {
  if (!ZL_NodeID_isValid(q)) {
    ZL_Compressor_free(c);
    return 0;
  }
  const size_t cap = geozl_2d_compress_bound_c(sizeof src, 0);
  unsigned char *frame = malloc(cap);
  const size_t n = compress_graph(c, q, ZL_GRAPH_ENTROPY, frame, cap);
  char err[256] = {0};
  size_t got = 0;
  const int ok = n != 0 &&
                 geozl_2d_decompress_c(frame, n, back, sizeof back, &got, 1,
                                       err, sizeof err) == 0 &&
                 got == sizeof src;
  if (!ok)
    printf("  decode: %s\n", err);
  free(frame);
  return ok;
}

// back moved off src, so the node quantized, and by no more than
// a + b*x + c*sqrt(x + o), one level of the grid it was given.
static void moved_within(double a, double b, double c, double o) {
  int moved = 0;
  double over = 0.0;
  for (size_t i = 0; i < N; ++i) {
    const double x = src[i], d = fabs(x - back[i]);
    moved |= d != 0.0;
    over = fmax(over, d - (a + b * x + c * sqrt(x + o)));
  }
  CHECK(moved);
  CHECK(over <= 0.0);
}

// Parameters that pass build a node whose frame decodes on its grid.
static void quant_builders_take_valid_parameters(void) {
  const quant_linear_params lin = {.flags = 0, .step = 4.0};
  ZL_Compressor *c = ZL_Compressor_create();
  CHECK(decodes(c, geozl_node_quant_linear(c, &lin, GEOZL_DT_U16)));
  moved_within(0.5 * lin.step, 0.0, 0.0, 0.0);

  const quant_log_params lg = {.flags = QUANT_LOG_FLAG_STORE_VALUES,
                               .step = 0.02};
  c = ZL_Compressor_create();
  CHECK(decodes(c, geozl_node_quant_log(c, &lg, GEOZL_DT_U16)));
  moved_within(1.0, exp2(lg.step) - 1.0, 0.0, 0.0);

  const quant_sqrt_params sq = {.flags = 0, .step = 0.5, .offset = 4.0};
  c = ZL_Compressor_create();
  CHECK(decodes(c, geozl_node_quant_sqrt(c, &sq, GEOZL_DT_U16)));
  moved_within(sq.step * sq.step + 0.5, 0.0, sq.step, sq.offset);
}

// src as two planes of half its rows, the first one predicts the second.
static ZL_NodeID two_planes(ZL_Compressor *c, double rmse, unsigned char from) {
  const wavelet_group g[2] = {{1, {0}, 0, rmse}, {1, {1}, from, rmse}};
  return geozl_node_wavelet(c, W, 2, g, 2, GEOZL_DT_U16, 0);
}

// Decodes frame into back, only the wavelet groups whose bit is set, or all of
// them with 0.
static int reads_groups(const unsigned char *frame, size_t size,
                        uint32_t groups) {
  ZL_DCtx *dctx = ZL_DCtx_create();
  ZL_OutputInfo info;
  CHECK(!ZL_isError(geozl_register_wavelet(dctx, groups)));
  CHECK(!ZL_isError(geozl_register_decoders(dctx)));
  memset(back, 0x5A, sizeof back);
  const ZL_Report r =
      ZL_DCtx_decompressTyped(dctx, &info, back, sizeof back, frame, size);
  if (ZL_isError(r))
    printf("  decode: %s\n", ZL_DCtx_getErrorContextString(dctx, r));
  ZL_DCtx_free(dctx);
  return !ZL_isError(r) && info.decompressedByteSize == sizeof src;
}

static int close_to_src(int plane, double rmse) {
  double sum = 0.0;
  for (size_t i = plane * N / 2; i < (plane + 1) * N / 2; ++i)
    sum += ((double)src[i] - back[i]) * ((double)src[i] - back[i]);
  return sum > 0.0 && sqrt(sum / (N / 2)) <= rmse;
}

static int all_zero(int plane) {
  uint16_t any = 0;
  for (size_t i = plane * N / 2; i < (plane + 1) * N / 2; ++i)
    any |= back[i];
  return any == 0;
}

static void wavelet_reads_some_groups(void) {
  const size_t cap = geozl_2d_compress_bound_c(sizeof src, 0);
  unsigned char *frame = malloc(cap);
  ZL_Compressor *c = ZL_Compressor_create();
  const ZL_NodeID node = two_planes(c, 40.0, 1);
  CHECK(ZL_NodeID_isValid(node));
  const size_t n = compress_graph(c, node, ZL_GRAPH_STORE, frame, cap);
  CHECK(n > 0 && n < sizeof src / 8);
  CHECK(reads_groups(frame, n, 0) && close_to_src(0, 40.0) &&
        close_to_src(1, 40.0));
  CHECK(reads_groups(frame, n, 1) && close_to_src(0, 40.0) && all_zero(1));
  // the second group needs the first one, and there is no third
  CHECK(reads_groups(frame, n, 2) && all_zero(0) && close_to_src(1, 40.0));
  CHECK(reads_groups(frame, n, 4) && all_zero(0) && all_zero(1));
  free(frame);

  c = ZL_Compressor_create();
  CHECK(!ZL_NodeID_isValid(two_planes(NULL, 40.0, 1)));
  CHECK(!ZL_NodeID_isValid(two_planes(c, 0.0, 1)));
  CHECK(!ZL_NodeID_isValid(two_planes(c, NAN, 1)));
  CHECK(!ZL_NodeID_isValid(two_planes(c, 40.0, 2))); // predicted by itself
  CHECK(!ZL_NodeID_isValid(
      geozl_node_wavelet(c, W, 2, NULL, 2, GEOZL_DT_U16, 0)));
  ZL_Compressor_free(c);
}

// Fifteen of every sixteen samples are holes, so an error taken over all of
// them would let the others go four times further.
static void wavelet_takes_no_hole_for_a_pixel(void) {
  static unsigned char frame[2 * sizeof src];
  const wavelet_group group = {1, {0}, 0, 20};
  const uint16_t hole = UINT16_MAX;
  for (size_t i = 0; i < N; ++i)
    src[i] = i % 16 ? hole : src[i];
  ZL_Compressor *c = ZL_Compressor_create();
  const ZL_NodeID pixels =
      geozl_node_wavelet(c, W, 1, &group, 1, GEOZL_DT_U16, 0);
  const ZL_GraphID next[] = {
      ZL_Compressor_registerStaticGraph_fromNode1o(c, pixels, ZL_GRAPH_STORE),
      ZL_GRAPH_ZSTD};
  const ZL_NodeID holes = geozl_node_nodata(c, W, GEOZL_NODATA_VALUE_LOWEST,
                                            hole, GEOZL_DT_U16, INFINITY);
  const ZL_GraphID g =
      ZL_Compressor_registerStaticGraph_fromNode(c, holes, next, 2);
  CHECK(reads_groups(frame, compress_start(c, g, frame, sizeof frame), 0));
  double sum = 0;
  int kept = 1;
  for (size_t i = 0; i < N; ++i) {
    kept &= (src[i] == hole) == (back[i] == hole);
    sum += ((double)src[i] - back[i]) * ((double)src[i] - back[i]);
  }
  CHECK(kept && sum > 0 && sqrt(sum / (N / 16)) <= group.rmse);
  fill();
}

static void frame_dsize_tells_empty_from_unreadable(void) {
  static const size_t none[] = {0};
  unsigned char frame[256];
  char err[256] = {0};
  size_t n = 0;
  CHECK(geozl_2d_compress_c(entropy, 1, GEOZL_DT_U16, none, 1, src, NULL, 0,
                            frame, sizeof frame, &n, err, sizeof err) == 0);
  size_t dsize = 7;
  CHECK(geozl_2d_frame_dsize_c(frame, n, &dsize) == 0 && dsize == 0);
  const unsigned char junk[16] = {1, 2, 3, 4};
  dsize = 7;
  CHECK(geozl_2d_frame_dsize_c(junk, sizeof junk, &dsize) != 0 && dsize == 0);
  CHECK(geozl_2d_frame_dsize_c(junk, 0, NULL) != 0);
}

static void compress_bound_covers_noise(void) {
  CHECK(geozl_2d_compress_bound_c(SIZE_MAX, 0) == 0);
  CHECK(geozl_2d_compress_bound_c(0, SIZE_MAX) == 0);
  CHECK(geozl_2d_compress_bound_c(0, 0) > 0);
  CHECK(geozl_2d_compress_bound_c(100, 10) ==
        geozl_2d_compress_bound_c(100, 0) + 14);
  uint32_t s = 7;
  uint64_t *noise = malloc(N * sizeof(uint64_t));
  for (size_t i = 0; i < N; ++i) {
    s = s * 1664525u + 1013904223u;
    noise[i] = ((uint64_t)s << 32) ^ (s * 2654435761u);
  }
  const geozl_codec chain[] = {planar[0], planar[1], zstd[0]};
  const size_t cap = geozl_2d_compress_bound_c(N * sizeof(uint64_t), 0);
  unsigned char *dst = malloc(cap);
  char err[256] = {0};
  size_t n = 0;
  CHECK(geozl_2d_compress_c(chain, LEN(chain), GEOZL_DT_U64, shape, 2, noise,
                            NULL, 0, dst, cap, &n, err, sizeof err) == 0);
  CHECK(n <= cap);
  free(dst);
  free(noise);
}

// OpenZL would read the samples, or count past size_t, before refusing.
static void bad_arguments_are_refused(void) {
  static const size_t small[] = {16, 8};
  static const size_t huge[] = {SIZE_MAX / 2 + 1, 1};
  static unsigned char frame[4096];
  const struct {
    const char *needle;
    int dtype;
    const size_t *shape;
    const void *src;
    void *dst;
  } cases[] = {
      {"dtype 99", 99, small, src, frame},
      {"shape is NULL", GEOZL_DT_U16, NULL, src, frame},
      {"src is NULL", GEOZL_DT_U16, small, NULL, frame},
      {"overflow size_t", GEOZL_DT_U16, huge, src, frame},
      // OpenZL takes a misaligned stream for an allocation failure.
      {"not aligned", GEOZL_DT_U16, small, (const char *)src + 1, frame},
      {"dst is NULL", GEOZL_DT_U16, small, src, NULL},
  };
  char err[256];
  size_t n;
  int rc;
  for (size_t i = 0; i < LEN(cases); ++i) {
    n = 99;
    rc = geozl_2d_compress_c(zstd, 1, cases[i].dtype, cases[i].shape, 2,
                             cases[i].src, NULL, 0, cases[i].dst, sizeof frame,
                             &n, err, sizeof err);
    REFUSED(rc, ZL_ErrorCode_parameter_invalid, cases[i].needle);
    CHECK(n == 0);
  }
  rc = geozl_2d_bench_c(zstd, 1, GEOZL_DT_U16, small, 2, NULL, 1, 1, 1, NULL,
                        NULL, NULL, err, sizeof err);
  REFUSED(rc, ZL_ErrorCode_parameter_invalid, "src is NULL");
  rc = geozl_2d_bench_c(zstd, 1, GEOZL_DT_U16, small, 2, src, 0, 1, 1, NULL,
                        NULL, NULL, err, sizeof err);
  REFUSED(rc, ZL_ErrorCode_parameter_invalid, "reps is 0");

  // The message is cut to the buffer, and the buffer is optional.
  char cut[8];
  CHECK(geozl_2d_compress_c(NULL, 0, GEOZL_DT_U16, small, 2, src, NULL, 0,
                            frame, sizeof frame, &n, cut,
                            sizeof cut) == ZL_ErrorCode_parameter_invalid);
  CHECK(strcmp(cut, "the cha") == 0);
  CHECK(geozl_2d_compress_c(NULL, 0, GEOZL_DT_U16, small, 2, src, NULL, 0,
                            frame, sizeof frame, NULL, NULL,
                            0) == ZL_ErrorCode_parameter_invalid);

  n = 99;
  rc = geozl_2d_decompress_c(NULL, 5, back, sizeof back, &n, 1, err,
                             sizeof err);
  REFUSED(rc, ZL_ErrorCode_parameter_invalid, "frame is NULL");
  CHECK(n == 0);
  rc = geozl_2d_decompress_c(frame, sizeof frame, NULL, 5, &n, 1, err,
                             sizeof err);
  REFUSED(rc, ZL_ErrorCode_parameter_invalid, "dst is NULL");
  CHECK(geozl_2d_frame_dsize_c(NULL, 16, &n) == ZL_ErrorCode_parameter_invalid);
  CHECK(geozl_2d_frame_coeffs_c(NULL, 16, NULL, 0, &n) ==
        ZL_ErrorCode_parameter_invalid);

  // A byte frame needs no alignment.
  CHECK(geozl_2d_compress_c(zstd, 1, GEOZL_DT_U8, small, 2,
                            (const char *)src + 1, NULL, 0, frame, sizeof frame,
                            &n, err, sizeof err) == 0);
  CHECK(geozl_2d_decompress_c(frame, n, (char *)back + 1, 128, &n, 1, err,
                              sizeof err) == 0);
  CHECK(n == 128 && memcmp((char *)back + 1, (char *)src + 1, n) == 0);
}

// A NULL tile without samples writes the same frame as any other pointer.
static void an_empty_tile_needs_no_pointer(void) {
  static const size_t none[] = {0, 4}, small[] = {16, 8};
  static unsigned char a[4096], b[4096];
  const geozl_codec chain[] = {{.kind = GEOZL_CODEC_QUANT_LOG, .error = 0.01},
                               planar[0],
                               planar[1],
                               planar[2]};
  char err[256];
  size_t na, nb, got;
  for (int lossy = 0; lossy < 2; ++lossy) {
    const geozl_codec *start = chain + !lossy;
    const size_t length = LEN(chain) - !lossy;
    CHECK(geozl_2d_compress_c(start, length, GEOZL_DT_U16, none, 2, NULL, NULL,
                              0, a, sizeof a, &na, err, sizeof err) == 0);
    CHECK(geozl_2d_compress_c(start, length, GEOZL_DT_U16, none, 2, src, NULL,
                              0, b, sizeof b, &nb, err, sizeof err) == 0);
    CHECK(na != 0 && na == nb && memcmp(a, b, na) == 0);
    CHECK(geozl_2d_decompress_c(a, na, NULL, 0, &got, 1, err, sizeof err) ==
              0 &&
          got == 0);
  }
  CHECK(geozl_2d_bench_c(zstd, 1, GEOZL_DT_U16, none, 2, NULL, 1, 1, 1, NULL,
                         NULL, NULL, err, sizeof err) == 0);

  // It is empty wherever the 0 is, also after axes whose product overflows.
  const size_t big = SIZE_MAX / 4;
  const size_t last[] = {big, big, 0}, first[] = {0, big, big};
  CHECK(geozl_2d_compress_c(zstd, 1, GEOZL_DT_U16, last, 3, NULL, NULL, 0, a,
                            sizeof a, &na, err, sizeof err) == 0);
  CHECK(geozl_2d_compress_c(zstd, 1, GEOZL_DT_U16, first, 3, NULL, NULL, 0, b,
                            sizeof b, &nb, err, sizeof err) == 0);
  CHECK(na != 0 && na == nb && memcmp(a, b, na) == 0);

  // OpenZL decodes a NULL dst into a buffer of its own and drops it.
  CHECK(geozl_2d_compress_c(zstd, 1, GEOZL_DT_U16, small, 2, src, NULL, 0, a,
                            sizeof a, &na, err, sizeof err) == 0);
  CHECK(geozl_2d_decompress_c(a, na, NULL, 0, &got, 1, err, sizeof err) ==
            ZL_ErrorCode_dstCapacity_tooSmall &&
        got == 0);
}

static void one_line(int rc, const char *err) {
  const char *code = ZL_ErrorCode_toString((ZL_ErrorCode)rc);
  CHECK(strncmp(err, code, strlen(code)) == 0);
  CHECK(strpbrk(err, "\n\t%") == NULL);
  CHECK(strstr(err, "Stack Trace") == NULL);
  CHECK(strstr(err, "Transform ID") == NULL);
  CHECK(strstr(err, "openzl/src") == NULL);
  if (strncmp(err, code, strlen(code)) != 0 || strpbrk(err, "\n\t%") != NULL)
    printf("  rc %d: \"%s\"\n", rc, err);
}

// OpenZL's context holds a stack trace with build paths, but a message is the
// code, the reason and the node.
static void openzl_messages_are_one_line(void) {
  static const size_t small[] = {64, 64};
  static unsigned char frame[1 << 15], bad[1 << 15];
  char err[256];
  size_t n = 0;
  CHECK(geozl_2d_compress_c(planar, LEN(planar), GEOZL_DT_U16, small, 2, src,
                            NULL, 0, frame, sizeof frame, &n, err,
                            sizeof err) == 0);
  size_t got = 99;
  int rc = geozl_2d_decompress_c(frame, n - 3, back, sizeof back, &got, 1, err,
                                 sizeof err);
  CHECK(rc == ZL_ErrorCode_srcSize_tooSmall && got == 0);
  one_line(rc, err);
  rc = geozl_2d_decompress_c(frame, n, back, 10, &got, 1, err, sizeof err);
  CHECK(rc == ZL_ErrorCode_dstCapacity_tooSmall);
  one_line(rc, err);
  const unsigned char junk[64] = {1, 2, 3, 4};
  rc = geozl_2d_decompress_c(junk, sizeof junk, back, sizeof back, &got, 1, err,
                             sizeof err);
  CHECK(rc != 0);
  one_line(rc, err);
  got = 99;
  rc = geozl_2d_compress_c(entropy, 1, GEOZL_DT_U16, shape, 2, src, NULL, 0,
                           bad, 3, &got, err, sizeof err);
  CHECK(rc == ZL_ErrorCode_dstCapacity_tooSmall && got == 0);
  one_line(rc, err);

  // Damaged headers reach the codecs, whose refusals name their node.
  int named = 0;
  for (size_t at = 0; at < 64; ++at) {
    for (int bit = 0; bit < 8; bit += 2) {
      memcpy(bad, frame, n);
      bad[at] ^= (unsigned char)(1u << bit);
      rc = geozl_2d_decompress_c(bad, n, back, sizeof back, &got, 0, err,
                                 sizeof err);
      if (rc == 0)
        continue;
      one_line(rc, err);
      named |= strstr(err, "(node geozl.lossless.") != NULL;
    }
  }
  CHECK(named);
}

// Nearly constant tiles leave sparse streams empty or a few bytes long.
static void kept_contexts_read_empty_streams(void) {
  static const struct {
    int predictor;
    size_t ndim, shape[3];
  } CASES[2] = {{GEOZL_CODEC_DELTA, 2, {128, 128}},
                {GEOZL_CODEC_MED, 3, {4, 64, 64}}};
  static uint16_t tile[128 * 128];
  static unsigned char frame[2 * sizeof tile];
  char err[256];
  for (int c = 0; c < 2; ++c) {
    const geozl_codec chain[] = {{.kind = CASES[c].predictor, .axis = -2},
                                 {.kind = GEOZL_OPENZL_ZIGZAG},
                                 {.kind = GEOZL_CODEC_SPARSE}};
    memset(tile, 0, sizeof tile);
    for (size_t k = 0; k <= 200; ++k) {
      tile[k * 81] = (uint16_t)k;
      size_t size = 0, got = 0;
      CHECK(geozl_2d_compress_c(chain, LEN(chain), GEOZL_DT_U16, CASES[c].shape,
                                CASES[c].ndim, tile, NULL, 0, frame,
                                sizeof frame, &size, err, sizeof err) == 0);
      // A failed decode frees its context before the next read.
      CHECK(geozl_2d_decompress_c(frame, size / 2, back, sizeof back, &got, 1,
                                  err, sizeof err) != 0);
      for (int i = 0; i < 2; ++i) {
        memset(back, 0xff, sizeof tile);
        CHECK(geozl_2d_decompress_c(frame, size, back, sizeof back, &got, 1,
                                    err, sizeof err) == 0 &&
              got == sizeof tile && memcmp(back, tile, sizeof tile) == 0);
      }
    }
  }
}

// Exercise buffer reuse across separate and fused codecs.
static const int KEPT[3] = {GEOZL_OPENZL_ENTROPY, GEOZL_CODEC_PFOR,
                            GEOZL_CODEC_LANES};
static unsigned char keptFrame[3][3 * sizeof src];
static size_t keptSize[3];

static int reads_src(const unsigned char *frame, size_t size, int verify,
                     uint16_t *out) {
  size_t got = 0;
  memset(out, 0, sizeof src);
  return geozl_2d_decompress_c(frame, size, out, sizeof src, &got, verify, NULL,
                               0) == 0 &&
         got == sizeof src && memcmp(out, src, sizeof src) == 0;
}

static void *read_every_frame(void *arg) {
  uint16_t *out = malloc(sizeof src);
  int ok = out != NULL;
  for (int i = 0; ok && i < 96; ++i)
    ok = reads_src(keptFrame[i % 3], keptSize[i % 3], i & 1, out);
  free(out);
  *(int *)arg = ok;
  return NULL;
}

// Free and count pooled contexts.
static int drain(void) {
  int held = 0;
  for (ZL_DCtx *dctx; (dctx = geozl_dctx_take()) != NULL; ++held)
    ZL_DCtx_free(dctx);
  return held;
}

// Check that errors and checksum settings do not affect later calls.
static void kept_contexts_start_clean(void) {
  static unsigned char bad[3 * sizeof src];
  char err[256];
  for (int k = 0; k < 3; ++k) {
    const geozl_codec chain[] = {planar[0], planar[1], {.kind = KEPT[k]}};
    CHECK(geozl_2d_compress_c(chain, LEN(chain), GEOZL_DT_U16, shape, 2, src,
                              NULL, 0, keptFrame[k], sizeof keptFrame[k],
                              &keptSize[k], err, sizeof err) == 0);
  }

  // Only a verifying read must refuse a bad checksum.
  for (int k = 0; k < 3; ++k) {
    memcpy(bad, keptFrame[k], keptSize[k]);
    bad[keptSize[k] - 2] ^= 1;
    for (int i = 0; i < 3; ++i) {
      CHECK(reads_src(bad, keptSize[k], 0, back));
      CHECK(!reads_src(bad, keptSize[k], 1, back));
      CHECK(!reads_src(keptFrame[k], keptSize[k] / 2, 1, back));
      CHECK(drain() == 0);
      CHECK(reads_src(keptFrame[k], keptSize[k], 1, back));
    }
  }

  // Large tiles must not fill the pool.
  const geozl_codec chain[] = {planar[0], planar[1], zstd[0]};
  const size_t wide[] = {((size_t)16 << 20) / 2 / W + 1, W};
  const size_t samples = wide[0] * W;
  const size_t bytes = samples * sizeof(uint16_t);
  uint16_t *big = calloc(samples, sizeof *big), *out = malloc(bytes);
  size_t n = 0, got = 0;
  CHECK(big != NULL && out != NULL);
  if (big != NULL && out != NULL) {
    CHECK(geozl_2d_compress_c(chain, LEN(chain), GEOZL_DT_U16, wide, 2, big,
                              NULL, 0, bad, sizeof bad, &n, err,
                              sizeof err) == 0);
    CHECK(geozl_2d_decompress_c(bad, n, out, bytes, &got, 1, err, sizeof err) ==
              0 &&
          got == bytes && memcmp(out, big, bytes) == 0);
    CHECK(drain() == 0);
    CHECK(reads_src(keptFrame[0], keptSize[0], 1, back));
    CHECK(drain() == 1);
  }
  free(big);
  free(out);

  pthread_t threads[8];
  int ok[8] = {0}, started = 0;
  while (started < 8 && pthread_create(&threads[started], NULL,
                                       read_every_frame, &ok[started]) == 0)
    ++started;
  CHECK(started == 8);
  for (int i = 0; i < started; ++i) {
    CHECK(pthread_join(threads[i], NULL) == 0);
    CHECK(ok[i]);
  }
}

// Each step back through bitunpack makes a stream eight times smaller, so a
// small tile can come from a large one.
static void a_large_context_is_not_kept(void) {
  static unsigned char tile[256 << 10], out[sizeof tile], frame[1 << 16];
  size_t size = 0, got = 0;
  ZL_Compressor *c = ZL_Compressor_create();
  const ZL_NodeID bits = ZL_CREATENODE_BITUNPACK(c, 1);
  const ZL_GraphID graph = ZL_Compressor_registerStaticGraph_fromPipelineNodes1o(
      c,
      ZL_NODELIST(bits, ZL_NODE_CONVERT_NUM_TO_SERIAL, bits,
                  ZL_NODE_CONVERT_NUM_TO_SERIAL, bits),
      ZL_GRAPH_FIELD_LZ);
  ZL_CCtx *cc = ZL_CCtx_create();
  CHECK(!ZL_isError(ZL_CCtx_setParameter(cc, ZL_CParam_formatVersion,
                                         ZL_MAX_FORMAT_VERSION)));
  CHECK(!ZL_isError(ZL_CCtx_refCompressor(cc, c)));
  CHECK(!ZL_isError(ZL_CCtx_selectStartingGraphID(cc, c, graph, NULL)));
  const ZL_Report r =
      ZL_CCtx_compress(cc, frame, sizeof frame, tile, sizeof tile);
  CHECK(!ZL_isError(r));
  if (!ZL_isError(r))
    size = ZL_validResult(r);
  ZL_CCtx_free(cc);
  ZL_Compressor_free(c);

  // OpenZL sizes its buffer for the whole frame on the second read.
  drain();
  for (int i = 0; i < 2; ++i) {
    CHECK(geozl_2d_decompress_c(frame, size, out, sizeof out, &got, 1, NULL,
                                0) == 0 &&
          got == sizeof tile && memcmp(out, tile, sizeof tile) == 0);
  }
  CHECK(drain() == 0);
}

// A context without decoders fails the read that takes it.
// The pool keeps 64 contexts and frees the next one.
static void a_read_takes_a_kept_context(void) {
  drain();
  geozl_dctx_give(ZL_DCtx_create(), 0);
  CHECK(!reads_src(keptFrame[0], keptSize[0], 1, back));
  CHECK(drain() == 0);

  for (int i = 0; i < 65; ++i)
    geozl_dctx_give(ZL_DCtx_create(), 0);
  CHECK(drain() == 64);
}

// A failed frame must not poison a caller's context.
static void a_registered_context_decodes_frame_after_frame(void) {
  ZL_DCtx *dctx = ZL_DCtx_create();
  CHECK(!ZL_isError(geozl_register_decoders(dctx)));
  for (int i = 0; i < 9; ++i) {
    const unsigned char *frame = keptFrame[i % 3];
    const size_t size = keptSize[i % 3];
    memset(back, 0, sizeof back);
    ZL_OutputInfo info;
    ZL_Report r =
        ZL_DCtx_decompressTyped(dctx, &info, back, sizeof back, frame, size);
    CHECK(!ZL_isError(r) && info.decompressedByteSize == sizeof back &&
          memcmp(back, src, sizeof back) == 0);
    r = ZL_DCtx_decompressTyped(dctx, &info, back, sizeof back, frame,
                                size / 2);
    CHECK(ZL_isError(r));
  }
  ZL_DCtx_free(dctx);
}

// OpenZL keeps the size of each part of a frame in 32 bits, less one. The two
// tiles around that limit take 13 GB, so they wait for GEOZL_EXHAUSTIVE.
static void a_part_above_32_bits_is_refused(void) {
  if (getenv("GEOZL_EXHAUSTIVE") == NULL)
    return;
  static const geozl_codec store = {.kind = GEOZL_OPENZL_STORE};
  const size_t over = UINT32_MAX, fits = over - 1, bound = over + 4096;
  uint8_t *tile = calloc(over, 1), *frame = malloc(bound), *out = malloc(fits);
  CHECK(tile != NULL && frame != NULL && out != NULL);
  if (tile != NULL && frame != NULL && out != NULL) {
    char error[256] = "";
    size_t size = 0, bytes = 0;
    tile[fits - 1] = tile[fits] = 7;
    CHECK(geozl_2d_compress_c(&store, 1, GEOZL_DT_U8, &fits, 1, tile, NULL, 0,
                              frame, bound, &size, error, sizeof(error)) == 0);
    CHECK(geozl_2d_decompress_c(frame, size, out, fits, &bytes, 1, error,
                                sizeof(error)) == 0);
    CHECK(bytes == fits && memcmp(out, tile, fits) == 0);
    CHECK(geozl_2d_compress_c(&store, 1, GEOZL_DT_U8, &over, 1, tile, NULL, 0,
                              frame, bound, &size, error, sizeof(error)) != 0);
    CHECK(size == 0 && strstr(error, "takes 4 GiB") != NULL);
  }
  free(tile);
  free(frame);
  free(out);
}

int main(void) {
  fill();
  one_chain_takes_any_shape();
  axis_0_is_the_band_before();
  a_quantizer_meets_nan_and_infinity();
  a_tile_can_refuse_its_chain();
  openzl_codecs_give_the_tile_back();
  openzl_codecs_refuse_some_values();
  coefficients_travel_with_the_tile();
  candidates_give_the_tile_back();
  const geozl_codec quants[] = {
      {.kind = GEOZL_CODEC_QUANT_LINEAR, .error = 2},
      {.kind = GEOZL_CODEC_QUANT_LOG, .error = 0.01},
      {.kind = GEOZL_CODEC_QUANT_SQRT, .error = 1},
      {.kind = GEOZL_CODEC_QUANT_SQRT, .error = 1, .a = 4, .b = 1}};
  for (size_t i = 0; i < LEN(quants); ++i)
    node_quant_matches_the_chain(&quants[i]);
  node_quant_fits_without_the_sentinel();
  node_quant_cuts_a_float_grid_without_the_sentinel();
  node_quant_refuses(NULL, GEOZL_DT_U16, GEOZL_NODATA_NONE, "quantizer");
  node_quant_refuses(planar, GEOZL_DT_U16, GEOZL_NODATA_NONE,
                     "not a quantizer");
  node_quant_refuses(&(geozl_codec){.kind = GEOZL_CODEC_QUANT_LINEAR},
                     GEOZL_DT_U16, GEOZL_NODATA_NONE, "positive");
  node_quant_refuses(quants, 99, GEOZL_NODATA_NONE, "dtype 99");
  node_quant_refuses(quants, GEOZL_DT_U16, 7, "unknown nodata mode");
  quant_builders_refuse_bad_input();
  builders_refuse_a_null_compressor();
  quant_builders_take_valid_parameters();
  wavelet_reads_some_groups();
  wavelet_takes_no_hole_for_a_pixel();
  frame_dsize_tells_empty_from_unreadable();
  compress_bound_covers_noise();
  bad_arguments_are_refused();
  an_empty_tile_needs_no_pointer();
  openzl_messages_are_one_line();
  kept_contexts_read_empty_streams();
  kept_contexts_start_clean();
  a_large_context_is_not_kept();
  a_read_takes_a_kept_context();
  a_registered_context_decodes_frame_after_frame();
  a_part_above_32_bits_is_refused();
  if (failures != 0) {
    printf("test_c_api: %d failures\n", failures);
    return 1;
  }
  printf("test_c_api: ok\n");
  return 0;
}
