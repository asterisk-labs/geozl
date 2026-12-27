#include "api/quant.h"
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

#define SIDE 256
#define N (SIDE * SIDE)

static float raster[N];
static char err[256];

static const geozl_codec quants[] = {
    {.kind = GEOZL_CODEC_QUANT_LINEAR, .error = 0.5},
    {.kind = GEOZL_CODEC_QUANT_LOG, .error = 0.01},
    {.kind = GEOZL_CODEC_QUANT_SQRT, .error = 0.5, .a = 100, .b = 1},
};
#define QUANTS (sizeof(quants) / sizeof(quants[0]))

static const geozl_codec blind = {.kind = GEOZL_CODEC_QUANT_SQRT, .error = 0.5};

// A ramp with noise scaled the way a sensor scales it, so the blind fit has a
// curve to find. 256 on a side because the fit wants a few hundred blocks.
static void build_raster(void) {
  unsigned s = 1;
  for (int i = 0; i < N; ++i) {
    const double mu = 50.0 + 3950.0 * ((double)i / N);
    double u = 0.0;
    // Four uniforms sum to variance 1/3, so sqrt(3V) scales them to variance V.
    for (int k = 0; k < 4; ++k)
      u += (double)((s = s * 1103515245u + 12345u) >> 16 & 0xFFFF) / 65535.0 -
           0.5;
    raster[i] = (float)(mu + u * sqrt(3.0 * (100.0 + mu)));
  }
}

// A sample of 0x01 bytes and one of 0xFF, which is the largest, -1 or a NaN.
static void test_scan_every_dtype(void) {
  static const struct {
    int dtype;
    double lo, hi;
  } cases[] = {
      {GEOZL_DT_U8, 1, UINT8_MAX},
      {GEOZL_DT_U16, 0x0101, UINT16_MAX},
      {GEOZL_DT_U32, 0x01010101, UINT32_MAX},
      {GEOZL_DT_U64, (double)0x0101010101010101, (double)UINT64_MAX},
      {GEOZL_DT_I8, -1, 1},
      {GEOZL_DT_I16, -1, 0x0101},
      {GEOZL_DT_I32, -1, 0x01010101},
      {GEOZL_DT_I64, -1, (double)0x0101010101010101},
      {GEOZL_DT_F16, 0x1.01p-16, 0x1.01p-16},
      {GEOZL_DT_F32, 0x1.020202p-125, 0x1.020202p-125},
      {GEOZL_DT_F64, 0x1.1010101010101p-1007, 0x1.1010101010101p-1007},
  };
  for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
    const size_t width = geozl_dtype_width(cases[i].dtype);
    uint64_t tile[2];
    memset(tile, 0x01, width);
    memset((char *)tile + width, 0xFF, width);
    geozl_samples in = {tile, 2, cases[i].dtype, 0, 0};
    geozl_range range;
    CHECK(geozl_quant_scan(&in, &range, err, sizeof(err)) == 0);
    CHECK(range.lo == cases[i].lo && range.hi == cases[i].hi);
    CHECK(range.anyNumber && range.anyNan == (in.dtype >= GEOZL_DT_F16));

    in.skipValue = 1;
    in.value = UINT64_MAX;
    CHECK(geozl_quant_scan(&in, &range, err, sizeof(err)) == 0);
    CHECK(range.lo == range.hi && range.lo > 0.0 && !range.anyNan);
  }
}

// An infinity that marks holes never reaches the quantizer.
static void test_scan_infinity(void) {
  const float tile[] = {-INFINITY, 25.0f, NAN};
  uint32_t bits;
  memcpy(&bits, tile, sizeof(bits));
  geozl_samples in = {tile, 3, GEOZL_DT_F32, 0, 0};
  geozl_range range;
  CHECK(geozl_quant_scan(&in, &range, err, sizeof(err)) != 0);
  in.skipValue = 1;
  in.value = bits;
  CHECK(geozl_quant_scan(&in, &range, err, sizeof(err)) == 0);
  CHECK(range.lo == 25.0 && range.hi == 25.0 && range.anyNan);
}

// The fit end to end, on a raster large enough that the curve it finds sits
// near the one that was drawn.
static void test_fit(void) {
  const geozl_samples in = {raster, N, GEOZL_DT_F32, 0, 0};
  geozl_range range;
  CHECK(geozl_quant_scan(&in, &range, err, sizeof(err)) == 0);

  // Not a rectangle, so there is nothing to measure blocks on.
  geozl_codec quant = blind;
  CHECK(geozl_quant_fit(&quant, &in, &range, 0, err, sizeof(err)) != 0);
  CHECK(geozl_quant_fit(&quant, &in, &range, 7, err, sizeof(err)) != 0);
  CHECK(quant.a == 0.0 && quant.b == 0.0);

  if (geozl_quant_fit(&quant, &in, &range, SIDE, err, sizeof(err)) != 0) {
    printf("  FAIL the fit found no curve: %s\n", err);
    ++failures;
    return;
  }
  CHECK(quant.b > 0.5 && quant.b < 2.0); // the raster was drawn at 1.0
  CHECK(isfinite(quant.a) && quant.a >= 0.0);

  // A quantizer that has its curve, or needs none, is left alone.
  for (size_t i = 0; i < QUANTS; ++i) {
    quant = quants[i];
    CHECK(geozl_quant_fit(&quant, &in, &range, SIDE, err, sizeof(err)) == 0);
    CHECK(memcmp(&quant, &quants[i], sizeof(quant)) == 0);
  }
}

static void test_resolve(void) {
  const geozl_samples in = {raster, N, GEOZL_DT_F32, 0, 0};
  geozl_range range;
  geozl_quant_params p;
  CHECK(geozl_quant_scan(&in, &range, err, sizeof(err)) == 0);
  for (size_t i = 0; i < QUANTS; ++i) {
    if (geozl_quant_resolve(&quants[i], GEOZL_DT_F32, &range, &p, err,
                            sizeof(err)) != 0) {
      printf("  FAIL resolve refused quantizer %zu: %s\n", i, err);
      ++failures;
      continue;
    }
    CHECK(p.kind == quants[i].kind);
    const double step = p.kind == GEOZL_CODEC_QUANT_LINEAR ? p.as.linear.step
                        : p.kind == GEOZL_CODEC_QUANT_LOG  ? p.as.log.step
                                                           : p.as.sqrt.step;
    CHECK(isfinite(step) && step > 0.0);
  }
  // A grid needs the fitted curve.
  CHECK(geozl_quant_resolve(&blind, GEOZL_DT_F32, &range, &p, err,
                            sizeof(err)) != 0);
}

// The holes go around the quantizer, so neither the fit nor the grid may see
// them.
static void test_holes(void) {
  static float holed[N], filled[N], nan[N];
  const float s = -9999.0f;
  uint32_t bits;
  memcpy(&bits, &s, sizeof(bits));
  for (int i = 0; i < N; ++i) {
    const int hole = i % 997 == 500;
    holed[i] = hole ? s : raster[i];
    filled[i] = hole ? raster[i - 1] : raster[i]; // same valid samples
    nan[i] = hole ? NAN : raster[i];
  }
  const geozl_samples value = {holed, N, GEOZL_DT_F32, 1, bits};
  const geozl_samples whole = {filled, N, GEOZL_DT_F32, 0, 0};
  const geozl_samples nans = {nan, N, GEOZL_DT_F32, 0, 0};
  geozl_range range, want;
  CHECK(geozl_quant_scan(&whole, &want, err, sizeof(err)) == 0);
  CHECK(geozl_quant_scan(&nans, &range, err, sizeof(err)) == 0);
  CHECK(range.lo == want.lo && range.hi == want.hi);
  CHECK(geozl_quant_scan(&value, &range, err, sizeof(err)) == 0);
  CHECK(range.lo == want.lo && range.hi == want.hi);

  // The fit skips a block that a hole reaches as it skips one with a NaN.
  geozl_codec a = blind, b = blind;
  CHECK(geozl_quant_fit(&a, &value, &range, SIDE, err, sizeof(err)) == 0);
  CHECK(geozl_quant_fit(&b, &nans, &range, SIDE, err, sizeof(err)) == 0);
  CHECK(a.b > 0.0 && a.a == b.a && a.b == b.b);

  // A tile of nothing but holes reaches the quantizer as zeros.
  const float none[4] = {s, s, s, s};
  const geozl_samples empty = {none, 4, GEOZL_DT_F32, 1, bits};
  CHECK(geozl_quant_scan(&empty, &range, err, sizeof(err)) == 0);
  CHECK(!range.anyNumber && range.lo == 0.0 && range.hi == 0.0);
  for (size_t i = 0; i <= QUANTS; ++i) {
    geozl_codec quant = i < QUANTS ? quants[i] : blind;
    geozl_quant_params p;
    CHECK(geozl_quant_fit(&quant, &empty, &range, 4, err, sizeof(err)) == 0);
    CHECK(geozl_quant_resolve(&quant, GEOZL_DT_F32, &range, &p, err,
                              sizeof(err)) == 0);
  }
}

static double bound_at(const geozl_codec *quant, double x) {
  switch (quant->kind) {
  case GEOZL_CODEC_QUANT_LINEAR:
    return quant->error;
  case GEOZL_CODEC_QUANT_LOG:
    return quant->error * fabs(x);
  default: {
    const double v = quant->a + quant->b * x;
    return v >= 0.0 ? quant->error * sqrt(v) : -1.0; // outside the domain
  }
  }
}

// Compare the reach of each quantizer directly with its mathematical bound.
static void test_reach(void) {
  static const geozl_codec cases[] = {
      {.kind = GEOZL_CODEC_QUANT_LINEAR, .error = 0.5},
      {.kind = GEOZL_CODEC_QUANT_LINEAR, .error = 100},
      {.kind = GEOZL_CODEC_QUANT_LOG, .error = 0.01},
      {.kind = GEOZL_CODEC_QUANT_LOG, .error = 0.4},
      {.kind = GEOZL_CODEC_QUANT_SQRT, .error = 1, .a = 1, .b = 1},
      {.kind = GEOZL_CODEC_QUANT_SQRT, .error = 2, .a = 11, .b = 1},
      {.kind = GEOZL_CODEC_QUANT_SQRT, .error = 0.5, .a = 0, .b = 3},
  };
  static const double sents[] = {-1000.0, -1.0, 0.0, 1.0, 100.0, 1e6};
  for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
    for (size_t j = 0; j < sizeof(sents) / sizeof(sents[0]); ++j) {
      const double s = sents[j];
      const double radius = geozl_quant_reach(&cases[i], s);
      CHECK(radius >= 0.0 && isfinite(radius));
      const double span = 4.0 * radius + 16.0;
      const int steps = 400000;
      double reach = 0.0;
      for (int k = -steps; k <= steps; ++k) {
        const double x = s + span * (double)k / (double)steps;
        const double b = bound_at(&cases[i], x);
        if (b >= 0.0 && fabs(x - s) <= b)
          reach = fmax(reach, fabs(x - s));
      }
      if (reach > radius ||
          radius > reach + 2.0 * span / (double)steps + 1e-9 * radius) {
        printf("  FAIL quantizer %zu, sentinel %g: radius %.9g, reach %.9g\n",
               i, s, radius, reach);
        ++failures;
      }
    }
  }
  CHECK(isinf(geozl_quant_reach(&quants[1], INFINITY)));
  CHECK(isinf(geozl_quant_reach(&quants[2], -INFINITY)));
}

int main(void) {
  build_raster();
  test_scan_every_dtype();
  test_scan_infinity();
  test_fit();
  test_resolve();
  test_holes();
  test_reach();

  if (failures) {
    printf("test_quant: %d failed\n", failures);
    return 1;
  }
  printf("test_quant: ok\n");
  return 0;
}
