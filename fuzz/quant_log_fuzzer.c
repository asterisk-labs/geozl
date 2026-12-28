#include "fuzzer.h"

#include "api/quant.h"
#include "codecs/quant_log/decode_quant_log_kernel.h"
#include "codecs/quant_log/encode_quant_log_kernel.h"
#include "codecs/quant_log/quant_log_dtype.h"
#include "codecs/quant_log/quant_log_half.h"
#include "codecs/quant_log/quant_log_spec.h"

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
  case QLOG_U8:
    return ((const uint8_t *)b)[i];
  case QLOG_U16:
    return ((const uint16_t *)b)[i];
  case QLOG_U32:
    return ((const uint32_t *)b)[i];
  case QLOG_U64:
    return (double)((const uint64_t *)b)[i];
  case QLOG_I8:
    return ((const int8_t *)b)[i];
  case QLOG_I16:
    return ((const int16_t *)b)[i];
  case QLOG_I32:
    return ((const int32_t *)b)[i];
  case QLOG_I64:
    return (double)((const int64_t *)b)[i];
  case QLOG_F16:
    return quant_log_half_to_float(((const uint16_t *)b)[i]);
  case QLOG_F32:
    return ((const float *)b)[i];
  default:
    return ((const double *)b)[i];
  }
}

static void mode_spec(const uint8_t *d, size_t n) {
  quant_log_spec sp;
  if (n < sizeof(sp.rel_err))
    return;
  memcpy(&sp.rel_err, d, sizeof(sp.rel_err));

  char err[256];
  if (quant_log_spec_refused(&sp, err, sizeof(err)))
    return;

  // A spec that passed has to be something the resolver can read.
  if (!(sp.rel_err > 0.0) || !(sp.rel_err < 1.0))
    abort();

  const quant_log_stats sc = {1.0e4, 1.0e4, 0, 0};
  quant_log_params p;
  for (int dt = QLOG_U8; dt <= QLOG_F64; ++dt) {
    if (quant_log_resolve(&sp, dt, &sc, &p, err, sizeof(err)) != 0)
      continue;
    // Both kernels must accept resolved parameters.
    if (quant_log_encode(idx, src, &p, dt, 8) != 0)
      abort();
    if (quant_log_decode(back, idx, &p, dt, 8) != 0)
      abort();
  }
}

static void mode_block(const uint8_t *d, size_t n) {
  if (n < 10)
    return;
  const int dtype = d[0] % (QLOG_F64 + 1);

  quant_log_params p;
  memset(&p, 0, sizeof(p));
  p.flags = d[1];
  memcpy(&p.step, d + 2, 8);

  d += 10;
  n -= 10;
  const size_t w = quant_log_width(dtype);
  size_t elts = n / w;
  if (elts == 0)
    return;
  if (elts > MAX_ELTS)
    elts = MAX_ELTS;
  memcpy(src, d, elts * w);
  memcpy(idx, d, elts * w);

  // Neither end is told anything the other is not, so a block one takes and the
  // other refuses means the frame does not round trip.
  const int e = quant_log_encode(back, src, &p, dtype, elts);
  const int r = quant_log_decode(back, idx, &p, dtype, elts);
  if ((e == 0) != (r == 0))
    abort();
  if (r != 0)
    return;

  // A block that decoded has to leave every sample inside the type it claims,
  // whatever the stream held. An integer stream is the output, so it does by
  // construction.
  if (dtype <= QLOG_LAST_INT)
    return;
  const double vhi = quant_log_value_hi(dtype);
  const double vlo = (p.flags & QUANT_LOG_FLAG_NONNEGATIVE) != 0
                         ? 0.0
                         : quant_log_value_lo(dtype);
  for (size_t i = 0; i < elts; ++i) {
    const double y = get(back, dtype, i);
    if (!isfinite(y))
      abort();
    if (y < vlo || y > vhi)
      abort();
  }
}

// The library scans a tile with geozl_quant_scan and the nodes of Python with
// quant_log_scan, so both have to give the same grid. A refusal has no p.
static void check_library_grid(const quant_log_spec *sp, int dtype, size_t elts,
                               const quant_log_params *p) {
  const geozl_codec quant = {.kind = GEOZL_CODEC_QUANT_LOG,
                             .error = sp->rel_err};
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
      !(p->flags == lib.as.log.flags && p->step == lib.as.log.step))
    abort();
}

static void mode_roundtrip(const uint8_t *d, size_t n) {
  static const double kErrors[] = {0.01,    0.005, 0.05, 0.001,
                                   0.00002, 0.25,  0.1};
  if (n < 4)
    return;
  const quant_log_spec sp = {
      kErrors[d[0] % (sizeof(kErrors) / sizeof(*kErrors))]};
  const int dtype = d[1] % (QLOG_F64 + 1);
  d += 2;
  n -= 2;

  const size_t w = quant_log_width(dtype);
  size_t elts = n / w;
  if (elts == 0)
    return;
  if (elts > MAX_ELTS)
    elts = MAX_ELTS;
  memcpy(src, d, elts * w);

  char err[256];
  quant_log_params p;
  quant_log_stats sc;
  quant_log_scan(src, dtype, elts, &sc);
  const int refused =
      quant_log_resolve(&sp, dtype, &sc, &p, err, sizeof(err)) != 0;
  check_library_grid(&sp, dtype, elts, refused ? NULL : &p);
  if (refused)
    return; // so there is nothing to measure

  if (quant_log_encode(idx, src, &p, dtype, elts) != 0)
    abort(); // resolved parameters the kernels then reject
  if (quant_log_decode(back, idx, &p, dtype, elts) != 0)
    abort();

  // A tile with nothing negative in it has to come back with nothing negative,
  // and the flag that says so has to match what the scan found.
  if ((sc.anyNegative == 0) != ((p.flags & QUANT_LOG_FLAG_NONNEGATIVE) != 0))
    abort();

  // Read the bound off the spec, not off the resolved parameters, which are what
  // is under test. Checking quant_log_verify against its own idea of the bound
  // would agree with it however wrong it is.
  const double nmin =
      dtype > QLOG_LAST_INT ? quant_log_normal_min(dtype) : 0.0;
  const double vhi = quant_log_value_hi(dtype);
  const double vlo = (p.flags & QUANT_LOG_FLAG_NONNEGATIVE) != 0
                         ? 0.0
                         : quant_log_value_lo(dtype);
  const int wide = dtype == QLOG_U64 || dtype == QLOG_I64;
  for (size_t i = 0; i < elts; ++i) {
    const double x = get(src, dtype, i), y = get(back, dtype, i);
    if (!isfinite(x))
      continue; // non-finite samples belong to nodata
    // A 64 bit integer does not survive a double, so anything measured about one
    // past that point measures this harness rather than the codec.
    if (wide && (fabs(x) > 9007199254740992.0 || fabs(y) > 9007199254740992.0))
      continue;
    if (y < vlo || y > vhi)
      abort(); // a reconstruction outside the type it is stored in
    if (x == y)
      continue; // exact is always inside any bound
    // Below the smallest normal the gap between neighbours is flat, and no grid
    // reaches down there.
    if (fabs(x) < nmin)
      continue;
    if (fabs(x - y) > sp.rel_err * fabs(x))
      abort();
  }

  // And what the codec says about itself has to match what the loop above just
  // found, or verify is only ever confirming the encoder.
  double worst = -1.0;
  size_t skipped = 0;
  if (quant_log_verify(src, back, &sp, dtype, elts, &worst, &skipped) != 0)
    abort();
  if (!wide && skipped == 0 && !(worst <= 1.0))
    abort();

  // Nothing about the grid comes from the tile, so the same spec on any part
  // of it cuts the same step. Two frames that each hold the bound can still
  // disagree by twice it, and no per-sample check sees that.
  if (elts < 4)
    return;
  const size_t half = elts / 2;
  for (size_t off = 0; off + half <= elts; off += half) {
    quant_log_stats s2;
    quant_log_params ph;
    quant_log_scan((const char *)src + off * w, dtype, half, &s2);
    if (quant_log_resolve(&sp, dtype, &s2, &ph, err, sizeof(err)) != 0)
      continue; // a half the spec cannot serve says nothing about the grid
    if (ph.step != p.step)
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
