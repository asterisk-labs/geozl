// R bindings over the geozl_2d_* C API. R holds samples as double, integer or
// raw; pack and unpack move them to and from the native little-endian samples
// the codecs read, checking every value on the way in.

#define R_NO_REMAP
#include <R.h>
#include <Rinternals.h>
#include <R_ext/Rdynload.h>
#include <R_ext/Utils.h>

#include "geozl/geozl.h"

#include <math.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#define ERR_SIZE 256

// As in core/src/common/printf_attr.h, which is not on this include path.
#if defined(__MINGW32__) && !defined(__clang__)
#define GEOZL_PRINTF(fmt, first) __attribute__((format(gnu_printf, fmt, first)))
#elif defined(__GNUC__) || defined(__clang__)
#define GEOZL_PRINTF(fmt, first) __attribute__((format(printf, fmt, first)))
#else
#define GEOZL_PRINTF(fmt, first)
#endif

// Match stop(call. = FALSE) for invalid arguments.
#define fail(...) Rf_errorcall(R_NilValue, __VA_ARGS__)

// A corrupt frame can report any ZL code; it is never an invalid request.
enum { OTHER = 0, REQUEST = 1 };

// Invalid requests are plain errors that also carry the class geozl_invalid;
// other refusals are geozl_error. Both retain the ZL code.
static SEXP refusal(int what, int code, const char *msg) {
  int plain = what == REQUEST && (code == ZL_ErrorCode_parameter_invalid ||
                                  code == ZL_ErrorCode_graph_invalid);
  SEXP cond = PROTECT(Rf_allocVector(VECSXP, 3));
  SEXP names = PROTECT(Rf_allocVector(STRSXP, 3));
  SET_VECTOR_ELT(cond, 0, Rf_ScalarString(Rf_mkCharCE(msg, CE_UTF8)));
  SET_STRING_ELT(names, 0, Rf_mkChar("message"));
  SET_STRING_ELT(names, 1, Rf_mkChar("call"));
  SET_VECTOR_ELT(cond, 2, Rf_ScalarReal(code ? code : NA_REAL));
  SET_STRING_ELT(names, 2, Rf_mkChar("code"));
  Rf_setAttrib(cond, R_NamesSymbol, names);
  const char *const plainCls[] = {"geozl_invalid", "simpleError", "error",
                                  "condition"};
  const char *const frameCls[] = {"geozl_error", "error", "condition"};
  int k = plain ? 4 : 3;
  SEXP cls = PROTECT(Rf_allocVector(STRSXP, k));
  for (int i = 0; i < k; ++i)
    SET_STRING_ELT(cls, i, Rf_mkChar(plain ? plainCls[i] : frameCls[i]));
  Rf_setAttrib(cond, R_ClassSymbol, cls);
  UNPROTECT(3);
  return cond;
}

GEOZL_PRINTF(3, 4)
static void refuse(int what, int code, const char *fmt, ...) {
  char msg[ERR_SIZE + 64];
  va_list ap;
  va_start(ap, fmt);
  vsnprintf(msg, sizeof msg, fmt, ap);
  va_end(ap);
  SEXP cond = PROTECT(refusal(what, code, msg));
  SEXP call = PROTECT(Rf_lang2(Rf_install("stop"), cond));
  Rf_eval(call, R_BaseEnv);
  UNPROTECT(2);
}

// configure builds OpenZL to call this in place of abort(), so a failed
// internal check raises an R error instead of ending the session.
void geozl_r_abort(void) {
  refuse(OTHER, 0, "OpenZL failed an internal check");
}

static const size_t kWidth[] = {1, 2, 4, 8, 1, 2, 4, 8, 2, 4, 8};
static const char *const kName[] = {"uint8", "uint16", "uint32", "uint64",
                                    "int8", "int16", "int32", "int64",
                                    "float16", "float32", "float64"};

static int dtype_arg(SEXP s) {
  int d = Rf_asInteger(s);
  if (!GEOZL_DT_OK(d))
    fail("unknown dtype code %d", d);
  return d;
}

static const uint8_t *raw_arg(SEXP s, const char *name) {
  if (TYPEOF(s) != RAWSXP)
    fail("`%s` must be a raw vector", name);
  // R may return NULL for a zero-length raw vector, while OpenZL needs a
  // non-null pointer even when the numeric stream has no elements.
  static const uint64_t empty = 0;
  if (XLENGTH(s) == 0)
    return (const uint8_t *)&empty;
  return RAW(s);
}

static int is_int_type(int d) { return d <= GEOZL_DT_LAST_INT; }

// Smallest and largest value of an integer type, and its upper bound as an
// exclusive limit, since 2^64 - 1 and 2^63 - 1 round up as doubles.
static void int_range(int d, double *lo, double *hiExcl) {
  switch (d) {
  case GEOZL_DT_U8: *lo = 0; *hiExcl = 256.0; break;
  case GEOZL_DT_U16: *lo = 0; *hiExcl = 65536.0; break;
  case GEOZL_DT_U32: *lo = 0; *hiExcl = 4294967296.0; break;
  case GEOZL_DT_U64: *lo = 0; *hiExcl = 18446744073709551616.0; break;
  case GEOZL_DT_I8: *lo = -128.0; *hiExcl = 128.0; break;
  case GEOZL_DT_I16: *lo = -32768.0; *hiExcl = 32768.0; break;
  case GEOZL_DT_I32: *lo = -2147483648.0; *hiExcl = 2147483648.0; break;
  default: *lo = -9223372036854775808.0; *hiExcl = 9223372036854775808.0; break;
  }
}

static int int_fits(int d, double v) {
  double lo, hi;
  int_range(d, &lo, &hi);
  return R_FINITE(v) && v == floor(v) && v >= lo && v < hi;
}

// The limit is after rounding, as -3.4028235e+38 stands for the lowest float32.
static int f32_overflows(double v) { return R_FINITE(v) && isinf((float)v); }

// IEEE half, round to nearest even. Sets *overflow for finite values that round
// past 65504.
static uint16_t f64_to_f16(double v, int *overflow) {
  *overflow = 0;
  uint16_t sign = signbit(v) ? 0x8000u : 0;
  double a = fabs(v);
  if (ISNAN(v))
    return 0x7E00u;
  if (!R_FINITE(v))
    return sign | 0x7C00u;
  if (a < ldexp(1.0, -14)) // subnormal: units of 2^-24
    return sign | (uint16_t)nearbyint(ldexp(a, 24));
  int e;
  frexp(a, &e);
  e -= 1; // a = s * 2^e with s in [1, 2)
  double q = nearbyint(ldexp(a, 10 - e));
  if (q == 2048.0) {
    q = 1024.0;
    e += 1;
  }
  if (e > 15) {
    *overflow = 1;
    return sign | 0x7C00u;
  }
  return sign | (uint16_t)((e + 15) << 10) | (uint16_t)(q - 1024.0);
}

static double f16_to_f64(uint16_t h) {
  double sign = (h & 0x8000u) ? -1.0 : 1.0;
  int e = (h >> 10) & 0x1F;
  int m = h & 0x3FF;
  if (e == 0)
    return sign * ldexp((double)m, -24);
  if (e == 31)
    return m ? R_NaN : sign * R_PosInf;
  return sign * ldexp((double)(m + 1024), e - 25);
}

// Store v, already checked, as sample i of type d.
static void store(uint8_t *dst, R_xlen_t i, int d, double v) {
  uint8_t *p = dst + (size_t)i * kWidth[d];
  switch (d) {
  case GEOZL_DT_U8: *p = (uint8_t)v; break;
  case GEOZL_DT_I8: *(int8_t *)p = (int8_t)v; break;
  case GEOZL_DT_U16: { uint16_t t = (uint16_t)v; memcpy(p, &t, 2); break; }
  case GEOZL_DT_I16: { int16_t t = (int16_t)v; memcpy(p, &t, 2); break; }
  case GEOZL_DT_U32: { uint32_t t = (uint32_t)v; memcpy(p, &t, 4); break; }
  case GEOZL_DT_I32: { int32_t t = (int32_t)v; memcpy(p, &t, 4); break; }
  case GEOZL_DT_U64: { uint64_t t = (uint64_t)v; memcpy(p, &t, 8); break; }
  case GEOZL_DT_I64: { int64_t t = (int64_t)v; memcpy(p, &t, 8); break; }
  case GEOZL_DT_F16: { int o; uint16_t t = f64_to_f16(v, &o); memcpy(p, &t, 2); break; }
  case GEOZL_DT_F32: { float t = (float)v; memcpy(p, &t, 4); break; }
  default: memcpy(p, &v, 8); break;
  }
}

static double load(const uint8_t *src, R_xlen_t i, int d) {
  const uint8_t *p = src + (size_t)i * kWidth[d];
  switch (d) {
  case GEOZL_DT_U8: return *p;
  case GEOZL_DT_I8: return *(const int8_t *)p;
  case GEOZL_DT_U16: { uint16_t t; memcpy(&t, p, 2); return t; }
  case GEOZL_DT_I16: { int16_t t; memcpy(&t, p, 2); return t; }
  case GEOZL_DT_U32: { uint32_t t; memcpy(&t, p, 4); return t; }
  case GEOZL_DT_I32: { int32_t t; memcpy(&t, p, 4); return t; }
  case GEOZL_DT_U64: { uint64_t t; memcpy(&t, p, 8); return (double)t; }
  case GEOZL_DT_I64: { int64_t t; memcpy(&t, p, 8); return (double)t; }
  case GEOZL_DT_F16: { uint16_t t; memcpy(&t, p, 2); return f16_to_f64(t); }
  case GEOZL_DT_F32: { float t; memcpy(&t, p, 4); return t; }
  default: { double t; memcpy(&t, p, 8); return t; }
  }
}

// Compare with the stored integer; a rounded double may cross the type limit.
static int exact(const uint8_t *src, R_xlen_t i, int d, double v) {
  const uint8_t *p = src + (size_t)i * kWidth[d];
  if (d == GEOZL_DT_U64) {
    uint64_t t;
    memcpy(&t, p, 8);
    return v < 18446744073709551616.0 && (uint64_t)v == t;
  }
  if (d == GEOZL_DT_I64) {
    int64_t t;
    memcpy(&t, p, 8);
    return v < 9223372036854775808.0 && (int64_t)v == t;
  }
  return 1;
}

// A sample's storage bits, zero-extended to the form the C API uses.
static uint64_t sample_bits(const uint8_t *src, R_xlen_t i, int d) {
  uint64_t bits = 0;
  memcpy(&bits, src + (size_t)i * kWidth[d], kWidth[d]);
  return bits;
}

// The bit pattern of a sentinel or a NaN at type d, in its low bytes.
static uint64_t nodata_bits(int d, double v) {
  if (ISNAN(v) && is_int_type(d))
    fail("a %s tile has no NaN, so nodata needs a value", kName[d]);
  if (!ISNAN(v) && d == GEOZL_DT_F16)
    fail("a half float carries no sentinel, NaN still works on one");
  if (is_int_type(d) ? !int_fits(d, v) : d == GEOZL_DT_F32 && f32_overflows(v))
    fail("nodata %.17g does not fit %s", v, kName[d]);
  uint8_t buf[8] = {0};
  store(buf, 0, d, v);
  return sample_bits(buf, 0, d);
}

// Fails unless v can be stored at type d. Floats round to nearest.
static void check_value(int d, double v, R_xlen_t i, const char *what) {
  if (is_int_type(d)) {
    if (!int_fits(d, v))
      fail("%s %.17g at position %.0f does not fit %s", what, v,
           (double)i + 1, kName[d]);
  } else if (d == GEOZL_DT_F32) {
    if (f32_overflows(v))
      fail("%s %.17g at position %.0f is outside the float32 range", what,
           v, (double)i + 1);
  } else if (d == GEOZL_DT_F16) {
    int overflow;
    f64_to_f16(v, &overflow);
    if (overflow)
      fail("%s %.17g at position %.0f is outside the float16 range", what,
           v, (double)i + 1);
  }
}

// R values to native samples. A raw vector is taken as samples already. NA
// and NaN become nodata when one is given. Otherwise float64 keeps them, payload
// included, float32 and float16 store both as one NaN, and an integer type has
// no way to hold them.
SEXP geozl_r_pack(SEXP x, SEXP dtype_s, SEXP nodata_s) {
  int d = dtype_arg(dtype_s);
  size_t w = kWidth[d];
  if (TYPEOF(x) == RAWSXP) {
    if ((size_t)XLENGTH(x) % w != 0)
      fail("a raw vector of %s samples needs a length divisible by %d",
           kName[d], (int)w);
    return x;
  }
  if (TYPEOF(x) != INTSXP && TYPEOF(x) != REALSXP)
    fail("`x` must be a double, integer or raw vector, not %s",
         Rf_type2char(TYPEOF(x)));
  int hasNodata = !Rf_isNull(nodata_s);
  double nodata = hasNodata ? Rf_asReal(nodata_s) : 0.0;
  R_xlen_t n = XLENGTH(x);
  SEXP out = PROTECT(Rf_allocVector(RAWSXP, n * (R_xlen_t)w));
  uint8_t *dst = RAW(out);
  const int *ix = TYPEOF(x) == INTSXP ? INTEGER(x) : NULL;
  const double *dx = ix ? NULL : REAL(x);
  // bit64 holds an int64 in the bytes of each double, the smallest one as NA.
  int wide = dx != NULL && Rf_inherits(x, "integer64");
  for (R_xlen_t i = 0; i < n; ++i) {
    double v;
    int missing;
    if (ix) {
      missing = ix[i] == NA_INTEGER;
      v = missing ? NA_REAL : ix[i];
    } else if (wide) {
      int64_t t;
      memcpy(&t, &dx[i], 8);
      missing = t == INT64_MIN;
      v = missing ? NA_REAL : (double)t;
      // Past 2^53 the double lost digits.
      if (!missing && (d == GEOZL_DT_I64 || (d == GEOZL_DT_U64 && t >= 0))) {
        memcpy(dst + (size_t)i * w, &t, 8);
        continue;
      }
    } else {
      v = dx[i];
      missing = ISNAN(v);
    }
    if (missing) {
      if (hasNodata)
        v = nodata;
      else if (is_int_type(d))
        fail("`x` has NA at position %.0f, which %s cannot hold. Put "
             "Nodata(value) in the chain, or give `nodata` to geozl_profile()",
             (double)i + 1, kName[d]);
    }
    check_value(d, v, i, "value");
    store(dst, i, d, v);
  }
  UNPROTECT(1);
  return out;
}

// A NaN sentinel marks every NaN as NA.
SEXP geozl_r_unpack(SEXP bytes, SEXP dtype_s, SEXP as_s, SEXP nodata_s) {
  int d = dtype_arg(dtype_s);
  int as = Rf_asInteger(as_s);
  const uint8_t *src = raw_arg(bytes, "frame");
  size_t w = kWidth[d];
  if ((size_t)XLENGTH(bytes) % w != 0)
    fail("%.0f bytes do not hold whole %s samples",
         (double)XLENGTH(bytes), kName[d]);
  if (as == 0)
    return bytes;
  R_xlen_t n = XLENGTH(bytes) / (R_xlen_t)w;
  int hasNodata = !Rf_isNull(nodata_s);
  double nodata = hasNodata ? Rf_asReal(nodata_s) : 0.0;
  int nanMode = hasNodata && ISNAN(nodata);
  uint64_t sentinel = hasNodata ? nodata_bits(d, nodata) : 0;
  if (as == 1) {
    SEXP out = PROTECT(Rf_allocVector(REALSXP, n));
    double *o = REAL(out);
    R_xlen_t inexact = 0;
    for (R_xlen_t i = 0; i < n; ++i) {
      double v = load(src, i, d);
      if (nanMode ? ISNAN(v) : hasNodata && sample_bits(src, i, d) == sentinel) {
        o[i] = NA_REAL;
        continue;
      }
      inexact += !exact(src, i, d, v);
      o[i] = v;
    }
    if (inexact)
      Rf_warningcall(R_NilValue, "%.0f %s values lost precision as double",
                     (double)inexact, kName[d]);
    UNPROTECT(1);
    return out;
  }
  if (!is_int_type(d))
    fail("%s samples need as = \"double\"", kName[d]);
  SEXP out = PROTECT(Rf_allocVector(INTSXP, n));
  int *o = INTEGER(out);
  for (R_xlen_t i = 0; i < n; ++i) {
    double v = load(src, i, d);
    if (hasNodata && sample_bits(src, i, d) == sentinel) {
      o[i] = NA_INTEGER;
      continue;
    }
    // INT_MIN is R's integer NA.
    if (v < -2147483647.0 || v > 2147483647.0)
      fail("%s value %.17g at position %.0f does not fit an R integer; "
           "use as = \"double\"",
           kName[d], v, (double)i + 1);
    o[i] = (int)v;
  }
  UNPROTECT(1);
  return out;
}

// A chain from the list that .fields() writes, nine numbers for each codec and
// eleven for each of its groups.
static const geozl_codec *chain_arg(SEXP s, int d, size_t *codecs) {
  *codecs = (size_t)XLENGTH(s);
  geozl_codec *chain = (geozl_codec *)R_alloc(*codecs, sizeof(geozl_codec));
  for (size_t i = 0; i < *codecs; ++i) {
    const SEXP fields = VECTOR_ELT(s, (R_xlen_t)i);
    const double *f = REAL(fields);
    chain[i] = (geozl_codec){
        .kind = (int)f[0],
        .axis = (int)f[1],
        .error = f[2],
        .a = f[3],
        .b = f[4],
        .nodata = f[0] == GEOZL_CODEC_NODATA ? nodata_bits(d, f[5]) : 0,
        .divisor = (uint64_t)f[6],
        .level = (int)f[7],
        .sort = (int)f[8],
        .numGroups = (size_t)(XLENGTH(fields) - 9) / 11,
    };
    f += 9;
    // The check of the chain refuses a longer list.
    for (size_t g = 0; g < chain[i].numGroups && g < WAVELET_MAX_GROUPS;
         ++g, f += 11) {
      wavelet_group *group = &chain[i].groups[g];
      group->numPlanes = (unsigned char)f[0];
      for (int k = 0; k < WAVELET_MAX_GROUP_PLANES; ++k)
        group->planes[k] = (unsigned char)f[1 + k];
      group->predictedBy = (unsigned char)f[9];
      group->rmse = f[10];
    }
  }
  return chain;
}

// The groups of a satellite in the numbers that chain_arg reads, one in each
// column.
SEXP geozl_r_product(SEXP name, SEXP rmse) {
  geozl_codec codec;
  if (geozl_2d_product_c(CHAR(STRING_ELT(name, 0)), Rf_asReal(rmse), &codec))
    fail("there is no satellite %s", CHAR(STRING_ELT(name, 0)));
  SEXP out = PROTECT(Rf_allocMatrix(REALSXP, 11, (int)codec.numGroups));
  double *f = REAL(out);
  for (size_t g = 0; g < codec.numGroups; ++g, f += 11) {
    const wavelet_group *group = &codec.groups[g];
    f[0] = group->numPlanes;
    for (int k = 0; k < WAVELET_MAX_GROUP_PLANES; ++k)
      f[1 + k] = group->planes[k];
    f[9] = group->predictedBy;
    f[10] = group->rmse;
  }
  UNPROTECT(1);
  return out;
}

// The dimensions of a tile in C order, the reverse of R's.
static const size_t *shape_arg(SEXP s, size_t *ndim) {
  *ndim = (size_t)XLENGTH(s);
  size_t *shape = (size_t *)R_alloc(*ndim, sizeof(size_t));
  for (size_t i = 0; i < *ndim; ++i)
    shape[i] = (size_t)REAL(s)[*ndim - 1 - i];
  return shape;
}

SEXP geozl_r_chain_check(SEXP chain_s) {
  size_t codecs;
  // The check does not look at the nodata, and a float64 holds any.
  const geozl_codec *chain = chain_arg(chain_s, GEOZL_DT_F64, &codecs);
  char err[ERR_SIZE] = {0};
  if (geozl_2d_chain_check_c(chain, codecs, err, sizeof err) != 0)
    fail("%s", err);
  return R_NilValue;
}

// A list of whole numbers in int32 range to a coefficient blob. Memory comes
// from R_alloc, so an error anywhere leaks nothing.
static uint8_t *pack_coeffs(SEXP list, size_t *size) {
  if (TYPEOF(list) != VECSXP)
    fail("`coeffs` must be a list of integer vectors");
  R_xlen_t k = XLENGTH(list);
  if (k == 0)
    fail("`coeffs` must contain at least one vector");
  if (k > GEOZL_COEFFS_MAX_VECS)
    fail("`coeffs` supports at most %d vectors", GEOZL_COEFFS_MAX_VECS);
  uint32_t *counts = (uint32_t *)R_alloc((size_t)k, sizeof(uint32_t));
  const int32_t **vecs = (const int32_t **)R_alloc((size_t)k, sizeof(int32_t *));
  size_t used = 6;
  for (R_xlen_t j = 0; j < k; ++j) {
    SEXP v = VECTOR_ELT(list, j);
    if (TYPEOF(v) != INTSXP && TYPEOF(v) != REALSXP)
      fail("coeffs vector %.0f must be integer or double", (double)j + 1);
    R_xlen_t n = XLENGTH(v);
    if (n == 0)
      fail("coeffs vector %.0f is empty", (double)j + 1);
    used += 4 + 4 * (size_t)n;
    if (used > GEOZL_COEFFS_MAX_BYTES)
      fail("coeffs exceeds the %d-byte limit", GEOZL_COEFFS_MAX_BYTES);
    int32_t *vals = (int32_t *)R_alloc((size_t)n, sizeof(int32_t));
    for (R_xlen_t i = 0; i < n; ++i) {
      double x = TYPEOF(v) == INTSXP
                     ? (INTEGER(v)[i] == NA_INTEGER ? NA_REAL : INTEGER(v)[i])
                     : REAL(v)[i];
      if (!int_fits(GEOZL_DT_I32, x))
        fail("coefficient %.0f of vector %.0f is not a whole number in "
             "int32 range",
             (double)i + 1, (double)j + 1);
      vals[i] = (int32_t)x;
    }
    counts[j] = (uint32_t)n;
    vecs[j] = vals;
  }
  size_t need = geozl_coeffs_size(counts, (size_t)k);
  if (need == 0)
    fail("coeffs has an invalid shape");
  uint8_t *blob = (uint8_t *)R_alloc(need, 1);
  char err[ERR_SIZE] = {0};
  *size = geozl_coeffs_pack(blob, need, vecs, counts, (size_t)k, err, sizeof err);
  if (*size == 0)
    fail("%s", err[0] ? err : "coeffs could not be packed");
  return blob;
}

static SEXP shrink(SEXP raw, size_t size) {
  if ((size_t)XLENGTH(raw) == size)
    return raw;
  SEXP out = PROTECT(Rf_allocVector(RAWSXP, (R_xlen_t)size));
  if (size != 0)
    memcpy(RAW(out), RAW(raw), size);
  UNPROTECT(1);
  return out;
}

SEXP geozl_r_compress(SEXP bytes, SEXP dims_s, SEXP dtype_s, SEXP chain_s,
                      SEXP coeffs_s) {
  int d = dtype_arg(dtype_s);
  const uint8_t *src = raw_arg(bytes, "x");
  size_t len = (size_t)XLENGTH(bytes), ndim, codecs;
  const size_t *shape = shape_arg(dims_s, &ndim);
  const geozl_codec *chain = chain_arg(chain_s, d, &codecs);
  size_t blobSize = 0;
  const uint8_t *blob = Rf_isNull(coeffs_s) ? NULL : pack_coeffs(coeffs_s, &blobSize);
  size_t cap = geozl_2d_compress_bound_c(len, blobSize);
  if (cap == 0 || cap > (size_t)R_XLEN_T_MAX)
    fail("geozl_compress: a tile of %.0f bytes has no frame size bound",
         (double)len);
  SEXP dst = PROTECT(Rf_allocVector(RAWSXP, (R_xlen_t)cap));
  char err[ERR_SIZE] = {0};
  size_t outSize = 0;
  int rc = geozl_2d_compress_c(chain, codecs, d, shape, ndim, src, blob,
                               blobSize, RAW(dst), cap, &outSize, err,
                               sizeof err);
  if (rc != 0)
    refuse(REQUEST, rc, "geozl_compress failed: %s (ZL error code %d)", err,
           rc);
  SEXP out = shrink(dst, outSize);
  UNPROTECT(1);
  return out;
}

// Once per session, because R does not drop a repeated warning.
static void show_notice(const char *notice) {
  static int shown;
  if (notice == NULL || shown)
    return;
  shown = 1;
  Rf_warningcall(R_NilValue, "%s", notice);
}

SEXP geozl_r_decompress(SEXP frame, SEXP verify_s, SEXP max_s) {
  const uint8_t *src = raw_arg(frame, "frame");
  size_t len = (size_t)XLENGTH(frame);
  size_t dsize = 0;
  int rc = geozl_2d_frame_dsize_c(src, len, &dsize);
  if (rc != 0)
    refuse(OTHER, rc, "geozl_decompress: unreadable frame (ZL error code %d)",
           rc);
  if (!Rf_isNull(max_s) && (double)dsize > Rf_asReal(max_s))
    fail("geozl_decompress: the frame declares %.0f bytes of output, above "
         "the %.15g allowed",
         (double)dsize, Rf_asReal(max_s));
  // Refused before the cast to R_xlen_t, which would turn it negative or
  // past the longest vector R allocates.
  if (dsize > (size_t)R_XLEN_T_MAX)
    refuse(OTHER, 0, "geozl_decompress: the frame declares %.0f bytes of "
                     "output, more than an R vector holds",
           (double)dsize);
  // An empty frame still gets a writable byte, so the pointer is never NULL.
  size_t capacity = dsize ? dsize : 1;
  SEXP out = PROTECT(Rf_allocVector(RAWSXP, (R_xlen_t)capacity));
  char err[ERR_SIZE] = {0};
  size_t outSize = 0;
  // Numeric output must be 8-byte aligned; R aligns vector data for double.
  rc = geozl_2d_decompress_c(src, len, RAW(out), capacity, &outSize,
                             Rf_asLogical(verify_s), err, sizeof err);
  const char *notice = geozl_legacy_notice();
  if (rc != 0)
    refuse(OTHER, rc, "geozl_decompress failed: %s (ZL error code %d)", err,
           rc);
  if (outSize != dsize)
    refuse(OTHER, 0, "geozl_decompress: the frame held %.0f bytes, not %.0f",
           (double)outSize, (double)dsize);
  SEXP result = PROTECT(shrink(out, outSize));
  show_notice(notice);
  UNPROTECT(2);
  return result;
}

// The kind and the axis of each codec of a candidate, or NULL past the last one.
SEXP geozl_r_candidate(SEXP index_s, SEXP full_s, SEXP dtype_s, SEXP dims_s) {
  geozl_codec chain[GEOZL_CHAIN_MAX];
  size_t ndim;
  const size_t *shape = shape_arg(dims_s, &ndim);
  size_t codecs = geozl_2d_candidate_c(
      (size_t)Rf_asInteger(index_s), Rf_asLogical(full_s), dtype_arg(dtype_s),
      shape, ndim, chain, GEOZL_CHAIN_MAX);
  if (codecs == 0)
    return R_NilValue;
  SEXP out = PROTECT(Rf_allocMatrix(INTSXP, 2, (int)codecs));
  for (size_t i = 0; i < codecs; ++i) {
    INTEGER(out)[2 * i] = chain[i].kind;
    INTEGER(out)[2 * i + 1] = chain[i].axis;
  }
  UNPROTECT(1);
  return out;
}

// The frame size, the seconds to encode and to decode, and whether a GPU opens
// the frame. A refusal is returned, for the caller to report if every chain
// fails.
SEXP geozl_r_bench(SEXP bytes, SEXP dims_s, SEXP dtype_s, SEXP chain_s,
                   SEXP reps_s, SEXP verify_s) {
  int d = dtype_arg(dtype_s);
  const uint8_t *src = raw_arg(bytes, "x");
  size_t ndim, codecs;
  const size_t *shape = shape_arg(dims_s, &ndim);
  const geozl_codec *chain = chain_arg(chain_s, d, &codecs);
  size_t comp = 0;
  double enc = 0, dec = 0;
  char err[ERR_SIZE] = {0};
  // Checksums on, so the size is the frame geozl_compress writes.
  R_CheckUserInterrupt();
  int rc = geozl_2d_bench_c(chain, codecs, d, shape, ndim, src,
                            (size_t)Rf_asReal(reps_s), 1,
                            Rf_asLogical(verify_s), &comp, &enc, &dec, err,
                            sizeof err);
  R_CheckUserInterrupt();
  if (rc != 0) {
    char msg[ERR_SIZE + 32];
    snprintf(msg, sizeof msg, "%s (ZL error code %d)", err, rc);
    return refusal(REQUEST, rc, msg);
  }
  SEXP out = PROTECT(Rf_allocVector(REALSXP, 4));
  REAL(out)[0] = (double)comp;
  REAL(out)[1] = enc;
  REAL(out)[2] = dec;
  REAL(out)[3] = geozl_2d_chain_on_gpu_c(chain, codecs, d);
  UNPROTECT(1);
  return out;
}

SEXP geozl_r_coeffs(SEXP frame) {
  const uint8_t *src = raw_arg(frame, "frame");
  size_t len = (size_t)XLENGTH(frame), size = 0;
  int rc = geozl_2d_frame_coeffs_c(src, len, NULL, 0, &size);
  if (rc < 0)
    return R_NilValue;
  if (rc == (int)ZL_ErrorCode_formatVersion_unsupported)
    refuse(OTHER, rc, "geozl_coeffs: the frame predates OpenZL format %d, "
                      "which GeoZL does not read", GEOZL_COEFFS_FORMAT_MIN);
  if (rc != 0)
    refuse(OTHER, rc, "geozl_coeffs: unreadable frame (ZL error code %d)", rc);
  uint8_t *blob = (uint8_t *)R_alloc(size > 0 ? size : 1, 1);
  rc = geozl_2d_frame_coeffs_c(src, len, blob, size, &size);
  if (rc != 0)
    refuse(OTHER, rc, "geozl_coeffs: unreadable frame (ZL error code %d)", rc);
  size_t nv = 0, nvals = 0;
  rc = geozl_coeffs_parse(blob, size, NULL, 0, NULL, 0, &nv, &nvals);
  if (rc == 1)
    return R_NilValue;
  if (rc != 0)
    fail("invalid geozl coefficient blob (code %d)", rc);
  uint32_t *counts = (uint32_t *)R_alloc(nv > 0 ? nv : 1, sizeof(uint32_t));
  int32_t *vals = (int32_t *)R_alloc(nvals > 0 ? nvals : 1, sizeof(int32_t));
  rc = geozl_coeffs_parse(blob, size, vals, nvals, counts, nv, NULL, NULL);
  if (rc != 0)
    fail("invalid geozl coefficient blob (code %d)", rc);
  SEXP out = PROTECT(Rf_allocVector(VECSXP, (R_xlen_t)nv));
  size_t off = 0;
  for (size_t j = 0; j < nv; ++j) {
    // INT_MIN is R's integer NA.
    int wide = 0;
    for (uint32_t i = 0; i < counts[j]; ++i)
      wide |= vals[off + i] == NA_INTEGER;
    SEXP v = Rf_allocVector(wide ? REALSXP : INTSXP, (R_xlen_t)counts[j]);
    SET_VECTOR_ELT(out, (R_xlen_t)j, v);
    for (uint32_t i = 0; i < counts[j]; ++i) {
      if (wide)
        REAL(v)[i] = vals[off + i];
      else
        INTEGER(v)[i] = vals[off + i];
    }
    off += counts[j];
  }
  UNPROTECT(1);
  return out;
}

static const R_CallMethodDef methods[] = {
    {"geozl_r_pack", (DL_FUNC)&geozl_r_pack, 3},
    {"geozl_r_unpack", (DL_FUNC)&geozl_r_unpack, 4},
    {"geozl_r_product", (DL_FUNC)&geozl_r_product, 2},
    {"geozl_r_chain_check", (DL_FUNC)&geozl_r_chain_check, 1},
    {"geozl_r_compress", (DL_FUNC)&geozl_r_compress, 5},
    {"geozl_r_decompress", (DL_FUNC)&geozl_r_decompress, 3},
    {"geozl_r_candidate", (DL_FUNC)&geozl_r_candidate, 4},
    {"geozl_r_bench", (DL_FUNC)&geozl_r_bench, 6},
    {"geozl_r_coeffs", (DL_FUNC)&geozl_r_coeffs, 1},
    {NULL, NULL, 0}};

void R_init_geozl(DllInfo *dll) {
  R_registerRoutines(dll, NULL, methods, NULL, NULL);
  R_useDynamicSymbols(dll, FALSE);
  R_forceSymbols(dll, TRUE);
}
