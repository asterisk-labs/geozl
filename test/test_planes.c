// The bindings call each predictor kernel separately for each plane. Check
// that these calls round trip and that plane boundaries affect only the first
// row's residuals. This test exercises the kernels and the geometry helpers,
// not the bindings.

#include "average/decode_average_kernel.h"
#include "average/encode_average_kernel.h"
#include "common/raster.h"
#include "delta_n/decode_delta_n_kernel.h"
#include "delta_n/encode_delta_n_kernel.h"
#include "med/decode_med_kernel.h"
#include "med/encode_med_kernel.h"
#include "planar/decode_planar_kernel.h"
#include "planar/encode_planar_kernel.h"
#include "planar_zigzag/decode_planar_zigzag_kernel.h"
#include "planar_zigzag/encode_planar_zigzag_kernel.h"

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

#define W 24
#define H 16
#define B 5
#define PER (W * H)
#define N (PER * B)

static uint16_t src[N], whole[N], piece[N], back[N];

typedef int (*enc_fn)(void *, const void *, size_t, size_t, size_t);
typedef int (*dec_fn)(void *, const void *, size_t, size_t, size_t);

static void fill(void) {
  uint32_t s = 0x1234567u;
  for (size_t i = 0; i < N; ++i) {
    s = s * 1664525u + 1013904223u;
    src[i] = (uint16_t)(s >> 13);
  }
}

// The loop the bindings run: each plane on its own, at its own offset.
static void per_plane(enc_fn f, void *dst, const void *s) {
  for (size_t p = 0; p < B; ++p)
    f((uint16_t *)dst + p * PER, (const uint16_t *)s + p * PER, W, PER,
      sizeof(uint16_t));
}

static void one_codec(const char *name, enc_fn enc, dec_fn dec) {
  memset(whole, 0, sizeof whole);
  memset(piece, 0, sizeof piece);
  memset(back, 0, sizeof back);

  // Encoding the whole stream allows a predictor to cross plane boundaries.
  enc(whole, src, W, N, sizeof(uint16_t));
  per_plane(enc, piece, src);
  CHECK(memcmp(whole, piece, sizeof whole) != 0);

  // Only the first row of each plane may have different residuals.
  for (size_t r = 0; r < N / W; ++r)
    if (memcmp(whole + r * W, piece + r * W, W * sizeof(uint16_t)) != 0)
      CHECK(r > 0 && r % H == 0);

  // Decoding per plane undoes encoding per plane, exactly.
  per_plane((enc_fn)dec, back, piece);
  CHECK(memcmp(back, src, sizeof back) == 0);

  printf("  %-10s ok\n", name);
}

// What an encoder writes in the header. Decoders reject width 0, so an empty
// stream declares 1. A stream shorter than its plane count has no whole plane.
static void declared_geometry(void) {
  CHECK(geozl_row_width_declared(0, 0) == 1);
  CHECK(geozl_row_width_declared(W, 0) == 1);
  CHECK(geozl_row_width_declared(0, PER) == PER);
  CHECK(geozl_row_width_declared(PER + 1, PER) == PER);
  CHECK(geozl_row_width_declared(W, PER) == W);
#if SIZE_MAX > UINT32_MAX
  // A row the uint32 header cannot hold declares 0, not its truncated length.
  CHECK(geozl_row_width_declared(0, (size_t)UINT32_MAX + 3) == 0);
  CHECK(geozl_row_width_declared(W, (size_t)UINT32_MAX + 3) == W);
#endif

  CHECK(geozl_planes_declared(B, 1, 0) == 1);
  CHECK(geozl_planes_declared(B, W, B - 1) == 1);
  CHECK(geozl_planes_declared(B, 1, B) == B);
  CHECK(geozl_planes_declared(B, W, N) == B);
}

int main(void) {
  fill();
  printf("test_planes\n");
  declared_geometry();
  one_codec("planar", planar_encode, planar_decode);
  one_codec("planar_zz", planar_zigzag_encode, planar_zigzag_decode);
  one_codec("delta_n", delta_n_encode, delta_n_decode);
  one_codec("average", average_encode, average_decode);
  one_codec("med", med_encode, med_decode);

  if (failures) {
    printf("test_planes: %d failures\n", failures);
    return 1;
  }
  printf("test_planes: ok\n");
  return 0;
}
