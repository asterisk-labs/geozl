#include "fuzzer.h"

#include "api/quant.h"
#include "codecs/quant_sqrt/decode_quant_sqrt_kernel.h"
#include "codecs/quant_sqrt/encode_quant_sqrt_kernel.h"
#include "codecs/quant_sqrt/quant_sqrt_dtype.h"
#include "codecs/quant_sqrt/quant_sqrt_half.h"
#include "codecs/quant_sqrt/quant_sqrt_spec.h"

#include <float.h>
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#define MAX_ELTS 4096

static unsigned char src[MAX_ELTS * 8];
static unsigned char idx[MAX_ELTS * 8];
static unsigned char back[MAX_ELTS * 8];

static double get(const void *b, int dt, size_t i) {
  switch (dt) {
  case QSQ_U8:
    return ((const uint8_t *)b)[i];
  case QSQ_U16:
    return ((const uint16_t *)b)[i];
  case QSQ_U32:
    return ((const uint32_t *)b)[i];
  case QSQ_U64:
    return (double)((const uint64_t *)b)[i];
  case QSQ_I8:
    return ((const int8_t *)b)[i];
  case QSQ_I16:
    return ((const int16_t *)b)[i];
  case QSQ_I32:
    return ((const int32_t *)b)[i];
  case QSQ_I64:
    return (double)((const int64_t *)b)[i];
  case QSQ_F16:
    return quant_sqrt_half_to_float(((const uint16_t *)b)[i]);
  case QSQ_F32:
    return ((const float *)b)[i];
  default:
    return ((const double *)b)[i];
  }
}

// A second copy of the curve on purpose, since checking quant_sqrt_bound against
// its own idea of the bound would agree with it however wrong it is. Signed x.
static double declared(const quant_sqrt_spec *sp, double x) {
  const double v = sp->a + sp->b * x;
  return v > 0.0 ? sp->k * sqrt(v) : 0.0;
}

static void mode_spec(const uint8_t *d, size_t n) {
  double kab[3];
  if (n < sizeof(kab))
    return;
  memcpy(kab, d, sizeof(kab));
  const quant_sqrt_spec sp = {kab[0], kab[1], kab[2]};

  char err[256];
  if (quant_sqrt_spec_refused(&sp, err, sizeof(err)))
    return;

  // A spec that passed has to be something the resolver can read.
  if (!(sp.k > 0.0) || !isfinite(sp.k) || !(sp.b > 0.0) || !(sp.a >= 0.0) ||
      !isfinite(sp.a) || !isfinite(sp.b))
    abort();

  quant_sqrt_stats sc;
  sc.lo = 0.0;
  sc.hi = 1e6;
  sc.anyNegative = 0;
  sc.anyNonFinite = 0;

  // A raster of zeros needs no levels, so the level count refuses nothing there
  // and the step alone has to satisfy the kernels.
  quant_sqrt_params p;
  for (int zeros = 0; zeros < 2; ++zeros) {
    sc.hi = zeros ? 0.0 : 1e6;
    for (int dt = QSQ_U8; dt <= QSQ_F64; ++dt) {
      if (quant_sqrt_resolve(&sp, dt, &sc, &p, err, sizeof(err)) != 0)
        continue;
      // Both kernels must accept resolved parameters.
      if (quant_sqrt_encode(idx, src, &p, dt, 8) != 0)
        abort();
      if (quant_sqrt_decode(back, idx, &p, dt, 8) != 0)
        abort();
    }
  }
}

static void mode_block(const uint8_t *d, size_t n) {
  if (n < 18)
    return;
  const int dtype = d[0] % (QSQ_F64 + 1);

  quant_sqrt_params p;
  memset(&p, 0, sizeof(p));
  p.flags = d[1];
  memcpy(&p.step, d + 2, 8);
  memcpy(&p.offset, d + 10, 8);

  d += 18;
  n -= 18;
  const size_t w = quant_sqrt_width(dtype);
  size_t elts = n / w;
  if (elts == 0)
    return;
  if (elts > MAX_ELTS)
    elts = MAX_ELTS;
  memcpy(src, d, elts * w);
  memcpy(idx, d, elts * w);

  // A block one end takes and the other refuses is a frame written and unreadable.
  const int e = quant_sqrt_encode(back, src, &p, dtype, elts);
  const int r = quant_sqrt_decode(back, idx, &p, dtype, elts);
  if ((e == 0) != (r == 0))
    abort();
  if (r != 0)
    return;

  // Every sample inside the type it claims, whatever the stream held. A stored
  // integer reconstruction is the stream above its floor, so only the floor is
  // asserted, since the top of a 64 bit type does not survive a double.
  const int stored =
      dtype <= QSQ_LAST_INT && (p.flags & QUANT_SQRT_FLAG_STORE_VALUES) != 0;
  const double vhi = stored ? INFINITY : quant_sqrt_value_hi(dtype);
  const double vlo = (p.flags & QUANT_SQRT_FLAG_NONNEGATIVE) != 0
                         ? 0.0
                         : quant_sqrt_value_lo(dtype);
  for (size_t i = 0; i < elts; ++i) {
    const double y = get(back, dtype, i);
    if (!isfinite(y))
      abort();
    if (y < vlo || y > vhi)
      abort();
  }
}

// The library scans a tile with geozl_quant_scan and the nodes of Python with
// quant_sqrt_scan, so both have to give the same grid. A refusal has no p.
static void check_library_grid(const quant_sqrt_spec *sp, int dtype,
                               size_t elts, const quant_sqrt_params *p) {
  const geozl_codec quant = {
      .kind = GEOZL_CODEC_QUANT_SQRT, .error = sp->k, .a = sp->a, .b = sp->b};
  const geozl_samples in = {.src = src, .numElts = elts, .dtype = dtype};
  geozl_range range;
  geozl_quant_params lib;
  char err[256];
  if (geozl_quant_scan(&in, &range, err, sizeof(err)) != 0)
    return; // an infinity, which only the other scan passes over
  const int refused =
      geozl_quant_resolve(&quant, dtype, &range, &lib, err, sizeof(err)) != 0;
  if (refused != (p == NULL))
    abort();
  if (p != NULL &&
      !(p->flags == lib.as.sqrt.flags && p->step == lib.as.sqrt.step &&
        p->offset == lib.as.sqrt.offset))
    abort();
}

// The guarantee of a float type starts at its smallest normal value, because the
// gap between smaller ones is flat.
static double least_bound(int dt) {
  return dt == QSQ_F16   ? 0x1p-14
         : dt == QSQ_F32 ? FLT_MIN
         : dt == QSQ_F64 ? DBL_MIN
                         : 0.0;
}

// Two bytes to a number from 2^-64 to 2^64, small enough to mutate well.
static double scaled(const uint8_t *d) {
  return ldexp(1.0 + d[0] / 256.0, (int8_t)d[1] / 2);
}

static void mode_roundtrip(const uint8_t *d, size_t n) {
  static const quant_sqrt_spec kSpecs[] = {
      {0.5, 100.0, 1.0},  {1.0, 100.0, 1.0}, {2.0, 25.0, 2.0},
      {0.25, 0.0, 1.0},   {1.0, 0.0, 1.0},   {0.1, 0.0, 1.0},
      {5.0, 1000.0, 0.5}, {3.0, 1.0, 1.0},   {1e-3, 1e6, 1.0},
      {100.0, 1.0, 1.0}};
  if (n < 10)
    return;
  const size_t pick = d[0] % (2 * sizeof(kSpecs) / sizeof(*kSpecs));
  const int fixed = pick < sizeof(kSpecs) / sizeof(*kSpecs);
  const quant_sqrt_spec sp =
      fixed ? kSpecs[pick]
            : (quant_sqrt_spec){scaled(d + 2), scaled(d + 4), scaled(d + 6)};
  const int dtype = d[1] % (QSQ_F64 + 1);
  d += fixed ? 2 : 8;
  n -= fixed ? 2 : 8;

  const size_t w = quant_sqrt_width(dtype);
  size_t elts = n / w;
  if (elts == 0)
    return;
  if (elts > MAX_ELTS)
    elts = MAX_ELTS;
  memcpy(src, d, elts * w);

  char err[256];
  quant_sqrt_params p;
  quant_sqrt_stats sc;
  if (quant_sqrt_scan(src, dtype, elts, &sc) != 0)
    return; // nothing finite in the tile
  const int refused =
      quant_sqrt_resolve(&sp, dtype, &sc, &p, err, sizeof(err)) != 0;
  check_library_grid(&sp, dtype, elts, refused ? NULL : &p);
  if (refused)
    return; // so there is nothing to measure

  if (quant_sqrt_encode(idx, src, &p, dtype, elts) != 0)
    abort(); // resolved parameters the kernels then reject
  if (quant_sqrt_decode(back, idx, &p, dtype, elts) != 0)
    abort();

  // The bound alone does not catch a crossing of zero, it is wide enough there.
  if ((sc.anyNegative == 0) !=
      ((p.flags & QUANT_SQRT_FLAG_NONNEGATIVE) != 0))
    abort();
  if ((p.flags & QUANT_SQRT_FLAG_DECODE_F32) != 0 && dtype != QSQ_F32)
    abort();

  const double vhi = quant_sqrt_value_hi(dtype);
  const double vlo = (p.flags & QUANT_SQRT_FLAG_NONNEGATIVE) != 0
                         ? 0.0
                         : quant_sqrt_value_lo(dtype);
  int underNormal = 0;
  for (size_t i = 0; i < elts; ++i) {
    const double x = get(src, dtype, i), y = get(back, dtype, i);
    if (!isfinite(x))
      continue; // non-finite samples belong to nodata
    // A 64 bit integer does not survive a double, so anything measured about one
    // past that point measures this harness rather than the codec.
    if ((dtype == QSQ_U64 || dtype == QSQ_I64) &&
        (fabs(x) > 9007199254740992.0 || fabs(y) > 9007199254740992.0))
      continue;
    if (y < vlo || y > vhi)
      abort(); // a reconstruction outside the type it is stored in
    if (x == y)
      continue; // exact is always inside any bound
    const double bound = declared(&sp, x);
    if (!(bound > 0.0))
      continue; // below -A/B the model has no bound, and resolve refused already
    if (bound < least_bound(dtype)) {
      underNormal = 1;
      continue;
    }
    if (fabs(x - y) > bound)
      abort();
  }

  // verify has to agree with the loop above, or it only confirms the encoder.
  double worst = -1.0;
  if (quant_sqrt_verify(src, back, &sp, dtype, elts, &worst) != 0)
    abort();
  if (!(worst <= 1.0) && !underNormal &&
      !(dtype == QSQ_U64 || dtype == QSQ_I64))
    abort();

  // Two frames that each hold the bound can still disagree by twice it. The float
  // path is excluded, its step reads the raster on purpose.
  if (dtype > QSQ_LAST_INT || elts < 4)
    return;
  const size_t half = elts / 2;
  for (size_t off = 0; off + half <= elts; off += half) {
    quant_sqrt_stats s2;
    quant_sqrt_params ph;
    if (quant_sqrt_scan((const char *)src + off * w, dtype, half, &s2) != 0)
      continue;
    if (quant_sqrt_resolve(&sp, dtype, &s2, &ph, err, sizeof(err)) != 0)
      continue; // a half the spec cannot serve says nothing about the grid
    if (ph.step != p.step || ph.offset != p.offset)
      abort(); // the grid moved because the tile did
  }
}

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
  if (size < 2)
    return 0;
  const uint8_t mode = data[0] % 3;
  ++data;
  --size;
  switch (mode) {
  case 0:
    mode_spec(data, size);
    break;
  case 1:
    mode_block(data, size);
    break;
  default:
    mode_roundtrip(data, size);
    break;
  }
  return 0;
}
