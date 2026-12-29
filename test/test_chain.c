#include "api/chain.h"
#include "geozl/dtype.h"

#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

static int failures = 0;

#define CHECK(cond)                                                            \
  do {                                                                         \
    if (!(cond)) {                                                             \
      printf("  FAIL %s:%d  %s\n", __FILE__, __LINE__, #cond);                 \
      ++failures;                                                              \
    }                                                                          \
  } while (0)

#define CODEC(name)                                                            \
  { .kind = GEOZL_CODEC_##name }
#define OPENZL(name)                                                           \
  { .kind = GEOZL_OPENZL_##name }
#define BOUND(name, value)                                                     \
  { .kind = GEOZL_CODEC_##name, .error = value }
#define WAVELET(count, ...)                                                    \
  {                                                                            \
    .kind = GEOZL_CODEC_WAVELET, .numGroups = count, .groups = { __VA_ARGS__ } \
  }
// Three bands, where the first group predicts the other one.
#define BANDS(rmse) WAVELET(2, {2, {0, 2}, 0, rmse}, {1, {1}, 1, rmse})

static void test_rules(void) {
  static const struct {
    const char *refusal; // part of the message, NULL for a chain that runs
    size_t length;
    geozl_codec chain[5];
  } cases[] = {
      {NULL, 1, {OPENZL(ZSTD)}},
      {NULL,
       5,
       {CODEC(NODATA), BOUND(QUANT_LINEAR, 2), CODEC(PLANAR), OPENZL(ZIGZAG),
        CODEC(PFOR)}},
      {NULL,
       5,
       {CODEC(DELTA), OPENZL(ZIGZAG), OPENZL(TRANSPOSE_SPLIT), CODEC(DELTA),
        OPENZL(ENTROPY)}},
      {NULL, 2, {CODEC(NODATA), BANDS(9)}},
      {"no codecs", 0, {OPENZL(ZSTD)}},
      {"no codec -1", 1, {{.kind = -1}}},
      {"no codec", 1, {{.kind = GEOZL_CODEC_WAVELET + 1}}},
      {"no codec", 1, {{.kind = GEOZL_OPENZL_ZIGZAG - 1}}},
      {"no codec", 1, {{.kind = GEOZL_OPENZL_STORE + 1}}},
      {"Nodata", 3, {CODEC(PLANAR), CODEC(NODATA), OPENZL(ZSTD)}},
      {"QuantLinear", 3, {CODEC(PLANAR), BOUND(QUANT_LINEAR, 2), OPENZL(ZSTD)}},
      {"QuantLog",
       3,
       {BOUND(QUANT_LINEAR, 2), BOUND(QUANT_LOG, 0.01), OPENZL(ZSTD)}},
      {"Wavelet", 2, {OPENZL(ZIGZAG), BANDS(9)}},
      {"Pfor ends", 2, {CODEC(PFOR), OPENZL(ZSTD)}},
      {"Entropy ends", 2, {OPENZL(ENTROPY), CODEC(PFOR)}},
      {"end with Zigzag", 2, {CODEC(PLANAR), OPENZL(ZIGZAG)}},
      {"max_error", 2, {BOUND(QUANT_LINEAR, 0), OPENZL(ZSTD)}},
      {"max_error", 2, {BOUND(QUANT_LOG, 1), OPENZL(ZSTD)}},
      {"max_error", 2, {BOUND(QUANT_SQRT, NAN), OPENZL(ZSTD)}},
      {"rmse", 1, {BANDS(0)}},
      {"rmse", 1, {BANDS(65536)}},
      {"rmse", 1, {BANDS(NAN)}},
      {"0 groups", 1, {CODEC(WAVELET)}},
      {"9 groups", 1, {WAVELET(9, {1, {0}, 0, 9})}},
      {"the 1st group has 0 bands", 1, {WAVELET(1, {0, {0}, 0, 9})}},
      {"the 1st group has 9 bands", 1, {WAVELET(1, {9, {0}, 0, 9})}},
      {"the 2nd band is in no group", 1, {WAVELET(1, {2, {0, 2}, 0, 9})}},
      {"twice", 1, {WAVELET(1, {2, {0, 0}, 0, 9})}},
      {"before", 1, {WAVELET(2, {1, {0}, 2, 9}, {1, {1}, 0, 9})}},
  };
  for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
    const char *needle = cases[i].refusal;
    char err[256] = "?";
    const int refused = geozl_2d_chain_check_c(cases[i].chain, cases[i].length,
                                               err, sizeof(err));
    if (refused != (needle != NULL) ||
        (refused ? strstr(err, needle) == NULL : err[0] != '\0')) {
      printf("  FAIL chain %zu gave %d, \"%s\"\n", i, refused, err);
      ++failures;
    }
  }

  static geozl_codec longest[GEOZL_CHAIN_MAX + 1];
  for (size_t i = 0; i < GEOZL_CHAIN_MAX; ++i)
    longest[i].kind = GEOZL_OPENZL_ZIGZAG;
  longest[GEOZL_CHAIN_MAX].kind = GEOZL_OPENZL_ZSTD;
  CHECK(geozl_2d_chain_check_c(longest + 1, GEOZL_CHAIN_MAX, NULL, 0) == 0);
  CHECK(geozl_2d_chain_check_c(longest, GEOZL_CHAIN_MAX + 1, NULL, 0) != 0);
  CHECK(geozl_2d_chain_check_c(NULL, 1, NULL, 0) != 0);
}

static void test_axis(void) {
  static const struct {
    int axis;
    size_t ndim;
    geozl_axis want;
  } cases[] = {
      {-1, 3, {.length = 5, .width = 1, .planes = 12}},
      {-2, 3, {.length = 4, .width = 5, .planes = 3}},
      {-3, 3, {.length = 3, .width = 20, .planes = 1}},
      {0, 3, {.length = 3, .width = 20, .planes = 1}},
      {-2, 2, {.length = 3, .width = 4, .planes = 1}},
      {0, 1, {.length = 3, .width = 1, .planes = 1}},
      // Axes that the tile does not have.
      {3, 3, {0}},
      {-4, 3, {0}},
      {-2, 1, {0}},
      {-1, 0, {0}},
  };
  static const size_t shape[] = {3, 4, 5};
  for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
    const geozl_codec planar = {.kind = GEOZL_CODEC_PLANAR,
                                .axis = cases[i].axis};
    geozl_tile tile = {.numElts = 1, .shape = shape, .ndim = cases[i].ndim};
    for (size_t k = 0; k < tile.ndim; ++k)
      tile.numElts *= shape[k];
    geozl_axis got = {0};
    char err[256] = "";
    const int refused =
        geozl_axis_refused(&planar, &tile, &got, err, sizeof(err));
    if (memcmp(&got, &cases[i].want, sizeof(got)) != 0 ||
        refused != (got.length == 0) || refused != (err[0] != '\0')) {
      printf("  FAIL axis %d of %zu gave %u, %u, %u, \"%s\"\n", planar.axis,
             tile.ndim, got.length, got.width, got.planes, err);
      ++failures;
    }
  }

#if SIZE_MAX > UINT32_MAX
  // A frame keeps the geometry in 32 bits.
  const size_t wide[] = {2, (size_t)UINT32_MAX + 1};
  const geozl_tile tile = {.numElts = 2 * wide[1], .shape = wide, .ndim = 2};
  const geozl_codec above = {.kind = GEOZL_CODEC_DELTA, .axis = -2};
  geozl_axis got;
  CHECK(geozl_axis_refused(&above, &tile, &got, NULL, 0) != 0);
#endif
}

// Count the candidates of a tile. Each one runs, and no two are the same.
static size_t count_candidates(int full, int dtype, const size_t *shape,
                               size_t ndim) {
  enum { most = 256, longest = 4 };
  static geozl_codec chains[most][longest];
  memset(chains, 0, sizeof(chains));
  const geozl_tile tile = {.dtype = dtype, .shape = shape, .ndim = ndim};
  size_t count = 0, length;
  while (count < most &&
         (length = geozl_2d_candidate_c(count, full, dtype, shape, ndim,
                                        chains[count], longest)) != 0) {
    char err[256] = "";
    geozl_axis axis;
    CHECK(length <= longest);
    CHECK(geozl_2d_chain_check_c(chains[count], length, err, sizeof(err)) == 0);
    if (chains[count][0].kind <= GEOZL_CODEC_WP_STATIC)
      CHECK(geozl_axis_refused(&chains[count][0], &tile, &axis, err,
                               sizeof(err)) == 0);
    for (size_t i = 0; i < count; ++i)
      CHECK(memcmp(chains[i], chains[count], sizeof(chains[i])) != 0);
    ++count;
  }
  CHECK(count < most);
  return count;
}

static void test_candidates(void) {
  static const size_t shape[] = {2, 64, 64};
  static const size_t oneBand[] = {1, 64, 64};
  for (int dtype = GEOZL_DT_U8; dtype <= GEOZL_DT_F64; ++dtype)
    for (size_t ndim = 0; ndim <= 3; ++ndim) {
      const size_t some = count_candidates(0, dtype, shape, ndim);
      CHECK(some > 0 && some <= count_candidates(1, dtype, shape, ndim));
    }

  // The bands are tried only where there are two of them.
  const size_t flat = count_candidates(0, GEOZL_DT_U16, shape + 1, 2);
  CHECK(count_candidates(0, GEOZL_DT_U16, shape, 3) > flat);
  CHECK(count_candidates(0, GEOZL_DT_U16, oneBand, 3) == flat);
  CHECK(count_candidates(0, GEOZL_DT_F64 + 1, shape, 3) == 0);
  CHECK(count_candidates(0, GEOZL_DT_U16, NULL, 2) == 0);

  // The capacity limits what is written, not the length that comes back.
  geozl_codec first[2] = {{0}, {.kind = -1}};
  CHECK(geozl_2d_candidate_c(0, 0, GEOZL_DT_U16, shape, 3, first, 1) == 3);
  CHECK(first[0].kind == GEOZL_CODEC_PLANAR && first[1].kind == -1);
}

static void test_on_gpu(void) {
  static const struct {
    int want;
    int dtype;
    size_t length;
    geozl_codec chain[4];
  } cases[] = {
      {1, GEOZL_DT_U16, 1, {CODEC(PFOR)}},
      {0, GEOZL_DT_F32, 1, {CODEC(PFOR)}},
      {1, GEOZL_DT_F32, 1, {CODEC(LANES)}},
      {0, GEOZL_DT_F64, 1, {CODEC(LANES)}},
      {0, GEOZL_DT_F64 + 1, 1, {CODEC(LANES)}},
      {1, GEOZL_DT_U16, 3, {CODEC(PLANAR), OPENZL(ZIGZAG), CODEC(PFOR)}},
      {1, GEOZL_DT_U8, 3, {CODEC(PLANAR), OPENZL(ZIGZAG), CODEC(LANES)}},
      {0, GEOZL_DT_U16, 3, {CODEC(PLANAR), OPENZL(ZIGZAG), OPENZL(ZSTD)}},
      {0, GEOZL_DT_U16, 3, {CODEC(DELTA), OPENZL(ZIGZAG), CODEC(PFOR)}},
      {0, GEOZL_DT_U16, 2, {CODEC(PLANAR), OPENZL(ZIGZAG)}},
      {0, GEOZL_DT_U16, 2, {CODEC(NODATA), CODEC(PFOR)}},
      {0, GEOZL_DT_U16, 2, {BOUND(QUANT_LINEAR, 2), CODEC(PFOR)}},
      {1, GEOZL_DT_U16, 1, {BANDS(9)}},
      {0, GEOZL_DT_I16, 1, {BANDS(9)}},
      // The holes of WAVELET are its zeros.
      {1, GEOZL_DT_U16, 2, {CODEC(NODATA), BANDS(9)}},
      {0,
       GEOZL_DT_U16,
       2,
       {{.kind = GEOZL_CODEC_NODATA, .nodata = 7}, BANDS(9)}},
  };
  for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
    const int got = geozl_2d_chain_on_gpu_c(cases[i].chain, cases[i].length,
                                            cases[i].dtype);
    if ((got != 0) != cases[i].want) {
      printf("  FAIL chain %zu on a GPU gave %d\n", i, got);
      ++failures;
    }
  }
}

static void test_products(void) {
  static const struct {
    const char *name;
    int bands;
  } products[] = {
      {"EcL1C", 13}, {"EcL2A", 12}, {"EcLandsatL1", 11}, {"EcLandsatL2", 8}};
  for (size_t i = 0; i < sizeof(products) / sizeof(products[0]); ++i) {
    geozl_codec codec;
    int bands = 0;
    double most = 0;
    CHECK(geozl_2d_product_c(products[i].name, 20, &codec) == 0);
    CHECK(geozl_2d_chain_check_c(&codec, 1, NULL, 0) == 0);
    for (size_t g = 0; g < codec.numGroups; ++g) {
      bands += codec.groups[g].numPlanes;
      most = fmax(most, codec.groups[g].rmse);
    }
    CHECK(bands == products[i].bands && most == 20);
  }
  geozl_codec codec = {.kind = -1};
  CHECK(geozl_2d_product_c("EcL2", 20, &codec) != 0);
  CHECK(geozl_2d_product_c("", 20, &codec) != 0);
  CHECK(codec.kind == -1);
}

int main(void) {
  test_rules();
  test_products();
  test_axis();
  test_candidates();
  test_on_gpu();

  if (failures) {
    printf("test_chain: %d failed\n", failures);
    return 1;
  }
  printf("test_chain: ok\n");
  return 0;
}
