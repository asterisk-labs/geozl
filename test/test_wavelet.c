#include "codecs/wavelet/decode/clouds.h"
#include "codecs/wavelet/decode/synth.h"
#include "codecs/wavelet/decode_wavelet_kernel.h"
#include "codecs/wavelet/encode_wavelet_kernel.h"
#include "codecs/wavelet/groups.h"
#include "common/endian.h"
#include "common/simd.h"
#include "geozl/dtype.h"

#include <math.h>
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

static uint64_t rng = UINT64_C(0x243f6a8885a308d3);
static uint32_t dice(uint32_t n) {
  rng ^= rng << 13;
  rng ^= rng >> 7;
  rng ^= rng << 17;
  return (uint32_t)((rng >> 32) * n >> 32);
}

// tensors

typedef struct {
  size_t planes, rows, cols;
  int numGroups;
  wavelet_group groups[WAVELET_MAX_GROUPS];
  int repeat[WAVELET_MAX_GROUPS]; // values along a side of a pixel
  double clouds;                  // how much brighter than the ground they are
  int straight;                   // set when they only move down the rows
  uint32_t noise;                 // how many values it has
  size_t squares;                 // side of the bright ones, 0 for none
  int dtype;                      // uint16 when it is 0
  uint16_t nodata;                // the sample without data
} tensor;

// A Sentinel-2 L1C tile, a Landsat one, a plane alone, pixels of three values,
// one that takes many bytes, one of four tiles, one of a single pixel, one with
// hard edges, one as low as a block of clouds, one with 16 references and one
// that takes more bytes than its pixels
// clang-format off
static const tensor scene = {
    13, 72, 132, 4,
    {{4, {1, 2, 3, 7}, 0, 60}, {6, {4, 5, 6, 8, 11, 12}, 1, 60},
     {2, {0, 9}, 3, 60}, {1, {10}, 0, 12}},
    {1, 2, 6, 6}, .clouds = 20000, .noise = 30};
static const tensor landsat = {
    11, 66, 94, 4,
    {{1, {7}, 0, 100}, {7, {0, 1, 2, 3, 4, 5, 6}, 1, 100},
     {1, {8}, 0, 20}, {2, {9, 10}, 0, 78}},
    {1, 2, 2, 2}, .clouds = 20000, .noise = 60};
static const tensor alone = {
    1, 71, 263, 1, {{1, {0}, 0, 3}}, {1}, .noise = 120};
static const tensor thirds = {
    3, 99, 65, 2, {{1, {2}, 0, 9}, {2, {0, 1}, 1, 27}}, {1, 3}, .noise = 10};
static const tensor dense = {
    5, 128, 128, 2, {{3, {0, 1, 2}, 0, 30}, {2, {3, 4}, 1, 30}}, {1, 2},
    .clouds = 20000, .noise = 900};
static const tensor tiled = {
    2, 514, 520, 2, {{1, {0}, 0, 15}, {1, {1}, 1, 15}}, {1, 2},
    .clouds = 8000, .noise = 40};
static const tensor one = {
    2, 1, 1, 2, {{1, {1}, 0, 1}, {1, {0}, 1, 1}}, {1, 1}, .noise = 50};
static const tensor edges = {
    2, 100, 130, 1, {{2, {0, 1}, 0, 40}}, {1}, .noise = 40, .squares = 24};
static const tensor low = {
    4, 64, 200, 1, {{4, {0, 1, 2, 3}, 0, 60}}, {1},
    .clouds = 20000, .straight = 1, .noise = 30};
static const tensor many = {
    18, 40, 50, 4,
    {{8, {0, 1, 2, 3, 4, 5, 6, 7}, 0, 4},
     {8, {8, 9, 10, 11, 12, 13, 14, 15}, 0, 4},
     {1, {16}, 3, 4}, {1, {17}, 3, 4}},
    {1, 1, 1, 1}, .noise = 4};
static const tensor noise = {
    1, 9, 11, 1, {{1, {0}, 0, .001}}, {1}, .noise = 65536};
// clang-format on

static size_t values(const tensor *t) { return t->planes * t->rows * t->cols; }

// Writes a pixel over the values that it fills, those that are in the plane
static void set_pixel(uint16_t *plane, const tensor *t, size_t row, size_t col,
                      size_t side, double v) {
  for (size_t y = row; y < row + side && y < t->rows; ++y)
    for (size_t x = col; x < col + side && x < t->cols; ++x)
      plane[y * t->cols + x] = (uint16_t)v;
}

// Every plane sees the two kinds of ground in its own way, and the clouds some
// pixels away from where the last one had them. holes is 0 for none, 1 for a
// corner without data and 2 for loose pixels too.
static uint16_t *fill(const tensor *t, int holes) {
  uint16_t *x = calloc(values(t), sizeof(*x));
  for (int g = 0; g < t->numGroups; ++g) {
    const wavelet_group *group = &t->groups[g];
    const size_t side = (size_t)t->repeat[g];
    for (int k = 0; k < group->numPlanes; ++k) {
      uint16_t *plane = x + group->planes[k] * t->rows * t->cols;
      const double away = (double)side * k;
      for (size_t row = 0; row < t->rows; row += side)
        for (size_t col = 0; col < t->cols; col += side) {
          const double r = (double)row, c = (double)col;
          const int seen = col / 48 % 2 ? 1 + k % 3 : 3 - k % 3;
          const double ground = 900 + 40 * k + 300 * sin(.031 * r + .062 * c) +
                                10 * seen * sin(.9 * r) * cos(.7 * c);
          const double along = t->straight ? c : c - 2 * away;
          const double cloud = sin(.09 * (r + away)) * cos(.08 * along);
          const int empty = (holes > 0 && 3 * row + 2 * col < t->rows) ||
                            (holes > 1 && dice(97) == 0);
          const int bright =
              t->squares > 0 && (row / t->squares + col / t->squares) % 2;
          const double v = ground + t->clouds * fmax(cloud - .3, 0) +
                           60000 * bright + dice(t->noise);
          set_pixel(plane, t, row, col, side, empty ? 0 : fmin(v, 65535));
        }
    }
  }
  return x;
}

typedef struct {
  uint8_t header[WAVELET_HEADER_MAX];
  size_t headerSize;
  uint8_t *bytes; // no longer than size, so the sanitizers see its end
  size_t size;
} coded;

static int encode(coded *c, const tensor *t, const uint16_t *x) {
  uint8_t *b = malloc(wavelet_encode_bound(t->planes, t->rows, t->cols));
  const int e = wavelet_encode(b, &c->size, c->header, &c->headerSize, x,
                               t->planes, t->rows, t->cols, t->dtype, t->nodata,
                               t->groups, (size_t)t->numGroups);
  if (e != 0)
    c->size = c->headerSize = 0;
  c->bytes = malloc(c->size + 1);
  memcpy(c->bytes, b, c->size);
  free(b);
  return e;
}

// y has as many values as all, more than that is not read
static int decode(uint16_t *y, size_t all, const uint8_t *header,
                  size_t headerSize, const uint8_t *bytes, size_t size,
                  unsigned want) {
  size_t shape[3], room;
  if (wavelet_open(shape, &room, header, headerSize, bytes, size) != 0)
    return 1;
  if (shape[0] * shape[1] * shape[2] > all)
    return 2;
  void *scratch = malloc(room);
  const int e =
      wavelet_decode(y, header, headerSize, bytes, size, want, scratch);
  free(scratch);
  return e;
}

static int read_all(uint16_t *y, const tensor *t, const coded *c) {
  return decode(y, values(t), c->header, c->headerSize, c->bytes, c->size, ~0u);
}

// what comes back

// The error of a tile over its pixels with data
static double error_of(const tensor *t, const wavelet_grid *grid,
                       wavelet_area area, const uint16_t *x,
                       const uint16_t *y) {
  double sum = 0;
  size_t count = 0;
  for (int k = 0; k < grid->numPlanes; ++k)
    for (int row = area.row; row < area.row + area.rows; ++row)
      for (int col = area.col; col < area.col + area.cols; ++col) {
        const size_t at = (grid->planes[k] * t->rows +
                           (size_t)wavelet_pixel_start(grid, 0, row)) *
                              t->cols +
                          (size_t)wavelet_pixel_start(grid, 1, col);
        const double d = (double)x[at] - y[at];
        sum += x[at] != 0 ? d * d : 0;
        count += x[at] != 0;
      }
  return count > 0 ? sqrt(sum / (double)count) : 0;
}

// Every tile keeps its error, the pixels without data are the same ones, and
// all the values of a pixel come back equal
static void compare(const tensor *t, const coded *c, const uint16_t *x,
                    const uint16_t *y) {
  wavelet_layout layout;
  int zeros = 1, alike = 1;
  CHECK(wavelet_layout_read(&layout, c->header, c->headerSize) == 0);
  for (int g = 0; g < t->numGroups; ++g) {
    const wavelet_grid *grid = &layout.grid[g];
    const size_t side = (size_t)t->repeat[g];
    for (int i = 0; i < grid->tileRows * grid->tileCols; ++i)
      CHECK(error_of(t, grid, wavelet_tile_area(grid, i), x, y) <=
            t->groups[g].rmse * 1.0001);
    for (int k = 0; k < grid->numPlanes; ++k)
      for (size_t row = 0; row < t->rows; ++row)
        for (size_t col = 0; col < t->cols; ++col) {
          const size_t first = grid->planes[k] * t->rows * t->cols;
          const size_t at = first + row * t->cols + col;
          zeros &= (x[at] == 0) == (y[at] == 0);
          alike &= y[at] ==
                   y[first + row / side * side * t->cols + col / side * side];
        }
  }
  CHECK(zeros);
  CHECK(alike);
}

// How many tiles of the images of this test use each part of the codec. main
// wants some for every part, so an image that changes cannot leave one without
// a test.
static struct {
  const char *part;
  int tiles;
} uses[32];

static void use(const char *part, int used) {
  int i = 0;
  while (uses[i].part != NULL && strcmp(uses[i].part, part) != 0)
    ++i;
  uses[i].part = part;
  uses[i].tiles += used != 0;
}

static void count_uses(const wv_tile *tile, int lanes) {
  const int flat = wv_cloud_heights(tile).flat;
  int straight = 0;
  for (int b = 0; b < tile->bands; ++b)
    straight |= tile->shift[b][0] != 0 && tile->shift[b][1] == 0;
  use("clouds of one height", tile->aligned && flat);
  use("clouds of many heights", tile->aligned && !flat);
  use("clouds and references", tile->aligned && tile->refs > 0);
  use("clouds in one row of blocks", tile->aligned && tile->paddedRows == 64);
  use("clouds that only move down", tile->aligned && straight);
  use("a window in 16 references", tile->window > 0 && tile->refs == 16);
  use("classes", tile->classes > 1);
  use("matrices of the classes", tile->hasClassMix);
  use("fewer components than bands", tile->components < tile->bands);
  use("a window of 1 pixel", tile->window == 1);
  use("a window of 3 pixels", tile->window == 3);
  use("a window of 5 pixels", tile->window == 5);
  use("a filter for all the pixels", tile->filterKind[0][0] == 1);
  use("a filter for each activity", tile->filterKind[0][0] == 2);
  use("a filter with other components", tile->crossPlanes != 0);
  use("a filter at depth 1", tile->filterKind[1][0]);
  use("a filter at depth 2", tile->filterKind[2][0]);
  use("32 lanes", lanes == 32);
}

// The bytes of those tiles, and what they were when somebody last changed them
// on purpose. Another math library may give a few more.
static size_t written;
static const size_t usual = 118858;

static void look_inside(const coded *c) {
  static wv_tile tile;
  wavelet_layout layout;
  size_t at[WAVELET_MAX_GROUPS], pos;
  written += c->size;
  CHECK(wavelet_layout_read(&layout, c->header, c->headerSize) == 0);
  CHECK(wavelet_find_tiles(at, &layout, c->bytes, c->size) == 0);
  for (int g = 0; g < layout.numGroups; ++g) {
    const wavelet_grid *grid = &layout.grid[g];
    const int tiles = grid->tileRows * grid->tileCols;
    const uint8_t *src = c->bytes + at[g] + 4 * tiles;
    for (int i = 0; i < tiles; ++i) {
      const uint32_t word = geozl_ld_le32(c->bytes + at[g] + 4 * i);
      const uint32_t size = word & ~WAVELET_STORED_FLAG;
      const wavelet_area area = wavelet_tile_area(grid, i);
      if (word == size && size > 0) {
        CHECK(wv_tile_header_read(&tile, grid->numPlanes, area.rows, area.cols,
                                  wavelet_count_refs(&layout, g), src, size,
                                  &pos) == WV_OK);
        count_uses(&tile, 4 << (src[pos + tile.maskBytes + 3] >> 6));
      }
      src += size;
    }
  }
}

// Some groups give the planes that all of them give, and zeros in the others
static void read_some(const tensor *t, const coded *c, const uint16_t *all) {
  const size_t plane = t->rows * t->cols;
  uint16_t *y = malloc(values(t) * sizeof(*y));
  for (unsigned want = 0; want < 1u << t->numGroups; ++want) {
    int same = 1;
    memset(y, 0xab, values(t) * sizeof(*y));
    CHECK(decode(y, values(t), c->header, c->headerSize, c->bytes, c->size,
                 want) == 0);
    for (int g = 0; g < t->numGroups; ++g)
      for (int k = 0; k < t->groups[g].numPlanes; ++k) {
        const size_t at = t->groups[g].planes[k] * plane;
        for (size_t i = at; i < at + plane; ++i)
          same &= y[i] == (want >> g & 1 ? all[i] : 0);
      }
    CHECK(same);
  }
  free(y);
}

static void round_trip(const tensor *t, int holes) {
  uint16_t *x = fill(t, holes), *y = malloc(values(t) * sizeof(*y));
  uint8_t again[WAVELET_HEADER_MAX];
  wavelet_layout layout;
  coded c;
  CHECK(encode(&c, t, x) == 0);
  CHECK(c.size <= wavelet_encode_bound(t->planes, t->rows, t->cols));
  CHECK(wavelet_layout_read(&layout, c.header, c.headerSize) == 0);
  CHECK(wavelet_layout_write(again, &layout) == c.headerSize);
  CHECK(memcmp(again, c.header, c.headerSize) == 0);
  for (int g = 0; g < t->numGroups; ++g) {
    const wavelet_grid *grid = &layout.grid[g];
    CHECK(t->rows < 9 || grid->repeat == t->repeat[g]);
    CHECK(grid->tileRows == (grid->rows + 511) / 512); // no more than it takes
    CHECK(grid->tileCols == (grid->cols + 511) / 512);
  }
  CHECK(read_all(y, t, &c) == 0);
  compare(t, &c, x, y);
  look_inside(&c);
  read_some(t, &c, y);
  free(c.bytes);
  free(x);
  free(y);
}

// Takes the next path that this machine has, the first one when p is the plain
// one. Returns 0 after the last one.
static int take_path(int *p) {
  const unsigned have = geozl_simd_built() & geozl_simd_cpu();
  while (++*p <= GEOZL_SIMD_NEON)
    if (have & GEOZL_SIMD_BIT(*p)) {
      geozl_simd_path = *p;
      return 1;
    }
  return 0;
}

// Every path writes the same bytes and reads the same values
static void paths(const tensor *t, const uint16_t *x) {
  const int active = geozl_simd_active();
  uint16_t *y = malloc(values(t) * sizeof(*y));
  uint16_t *z = malloc(values(t) * sizeof(*z));
  coded first, c;
  geozl_simd_path = GEOZL_SIMD_SCALAR;
  CHECK(encode(&first, t, x) == 0);
  CHECK(read_all(y, t, &first) == 0);
  compare(t, &first, x, y);
  for (int p = GEOZL_SIMD_SCALAR; take_path(&p);) {
    CHECK(encode(&c, t, x) == 0);
    CHECK(c.headerSize == first.headerSize &&
          memcmp(c.header, first.header, c.headerSize) == 0);
    CHECK(c.size == first.size && memcmp(c.bytes, first.bytes, c.size) == 0);
    CHECK(read_all(z, t, &c) == 0);
    CHECK(memcmp(y, z, values(t) * sizeof(*y)) == 0);
    free(c.bytes);
  }
  geozl_simd_path = active;
  free(first.bytes);
  free(y);
  free(z);
}

static void filled_paths(const tensor *t) {
  uint16_t *x = fill(t, 2);
  paths(t, x);
  free(x);
}

// The detail of a reference, 30 times larger on a plane that is much darker.
// The weight that fits the detail makes a prediction far over any pixel, and
// its mean has no place in the header of a tile.
static void large_weights(void) {
  const tensor t = {2,      64,        64, 2, {{1, {0}, 0, .3}, {1, {1}, 1, 5}},
                    {1, 1}, .noise = 1};
  uint16_t *x = malloc(values(&t) * sizeof(*x));
  for (size_t i = 0; i < 64 * 64; ++i) {
    const uint32_t detail = dice(16);
    x[i] = (uint16_t)(60000 + detail);
    x[64 * 64 + i] = (uint16_t)(1000 + 30 * detail);
  }
  paths(&t, x);
  free(x);
}

// Planes of any brightness, with some of a detail that they share, noise of
// their own and pixels without data
static uint16_t *fill_wild(const tensor *t) {
  uint16_t *x = calloc(values(t), sizeof(*x));
  for (int g = 0; g < t->numGroups; ++g)
    for (int k = 0; k < t->groups[g].numPlanes; ++k) {
      uint16_t *plane = x + t->groups[g].planes[k] * t->rows * t->cols;
      const size_t side = (size_t)t->repeat[g];
      const double level = dice(65536), gain = (double)dice(80) - 40;
      const uint32_t noise = 1u << dice(17), holes = dice(3) ? 0 : dice(100);
      for (size_t row = 0; row < t->rows; row += side)
        for (size_t col = 0; col < t->cols; col += side) {
          const double shared = (double)((row * 7919 + col * 104729) % 61);
          const double v = level + gain * shared + dice(noise);
          const int empty = dice(100) < holes;
          set_pixel(plane, t, row, col, side,
                    empty ? 0 : fmin(fmax(v, 1), 65535));
        }
    }
  return x;
}

// A tensor of any shape with any groups can be coded
static void wild(void) {
  tensor t = {.rows = 1 + dice(dice(3) ? 80 : 8),
              .cols = 1 + dice(dice(3) ? 80 : 8),
              .numGroups = 1 + (int)dice(4)};
  for (int g = 0; g < t.numGroups; ++g) {
    wavelet_group *group = &t.groups[g];
    group->numPlanes = 1 + (int)dice(4);
    for (int k = 0; k < group->numPlanes; ++k)
      group->planes[k] = (unsigned char)t.planes++;
    group->predictedBy = (unsigned char)dice(1u << g);
    group->rmse = .3 * (1 << dice(12));
    t.repeat[g] = 1 + (int)dice(6);
  }
  uint16_t *x = fill_wild(&t);
  paths(&t, x);
  free(x);
}

// samples of any size, which the reader has to take although no image makes
// them

enum { SIDE = 64, COMPONENTS = 4, SAMPLES = COMPONENTS * SIDE * SIDE };

// Small numbers, and now and then the largest ones of bits bits
static void fill_samples(int32_t *x, size_t n, int bits) {
  const int64_t top = INT64_C(1) << bits;
  const uint32_t usual = 2u << dice((uint32_t)bits), often = 2u << dice(12);
  for (size_t i = 0; i < n; ++i) {
    const int64_t largest = dice(2) ? top - 1 : -top;
    x[i] = (int32_t)(dice(often) ? (int64_t)dice(usual) - usual / 2 : largest);
  }
}

static void wild_wavelet(void) {
  static int32_t in[SAMPLES], out[2][SAMPLES];
  const int active = geozl_simd_active();
  const int rows = 1 + (int)dice(SIDE / 2), cols = 8 << dice(3);
  const size_t n = (size_t)rows * (size_t)cols;
  const int32_t *high[3] = {in + n, in + 2 * n, in + 3 * n};
  uint32_t largest[3] = {0};
  const uint32_t *peak[3] = {&largest[0], &largest[1], &largest[2]};
  const int finest = (int)dice(2);
  void *work = malloc(wv_wave_work(rows, cols));
  fill_samples(in, n, (int)dice(32));
  for (int k = 0; k < 3; ++k) {
    fill_samples(in + (size_t)(k + 1) * n, n, (int)dice(32));
    for (size_t i = 0; i < n; ++i)
      if (wv_abs(high[k][i]) > largest[k])
        largest[k] = wv_abs(high[k][i]);
  }
  geozl_simd_path = GEOZL_SIMD_SCALAR;
  wv_wave_up(out[0], in, high, peak, rows, rows, cols, finest, work);
  for (int p = GEOZL_SIMD_SCALAR; take_path(&p);) {
    wv_wave_up(out[1], in, high, peak, rows, rows, cols, finest, work);
    CHECK(memcmp(out[0], out[1], 4 * n * sizeof(**out)) == 0);
  }
  geozl_simd_path = active;
  free(work);
}

static void wild_filter(void) {
  static int32_t in[SAMPLES], out[2][SAMPLES];
  static wv_tile tile = {.paddedRows = SIDE,
                         .paddedCols = SIDE,
                         .components = COMPONENTS,
                         .depths = 1};
  const int active = geozl_simd_active();
  void *work = malloc(wv_filter_work(&tile));
  tile.stepIndex = (int)dice(1 << 14);
  tile.crossPlanes = (int)dice(COMPONENTS);
  for (int c = 0; c < COMPONENTS; ++c) {
    tile.scale[c][1] = 1;
    tile.filterKind[0][c] = (uint8_t)dice(3);
    for (int i = 0; i < 8 * WV_FILTER_TAPS; ++i)
      tile.filterTaps[c][i / WV_FILTER_TAPS][i % WV_FILTER_TAPS] =
          (int8_t)(dice(255) - 127);
    fill_samples(in + c * SIDE * SIDE, SIDE * SIDE, (int)dice(32));
  }
  geozl_simd_path = GEOZL_SIMD_SCALAR;
  memcpy(out[0], in, sizeof(in));
  wv_filter(out[0], &tile, 0, work);
  for (int p = GEOZL_SIMD_SCALAR; take_path(&p);) {
    memcpy(out[1], in, sizeof(in));
    wv_filter(out[1], &tile, 0, work);
    CHECK(memcmp(out[0], out[1], sizeof(in)) == 0);
  }
  geozl_simd_path = active;
  free(work);
}

// damaged input

// A reader may refuse it or give other values, the same ones on every path. The
// sanitizers see that it never leaves its memory.
static void damaged(const tensor *t, int holes, int tries) {
  const int active = geozl_simd_active();
  uint16_t *x = fill(t, holes), *y = malloc(values(t) * sizeof(*y));
  uint16_t *z = malloc(values(t) * sizeof(*z));
  coded c;
  int refused = 0;
  CHECK(encode(&c, t, x) == 0);
  for (int i = 0; i < tries; ++i) {
    const int kind = (int)dice(8);
    const size_t n = kind == 0 ? dice((uint32_t)c.size) : c.size;
    uint8_t *b = malloc(n + 1);
    memcpy(b, c.bytes, n);
    for (int k = (int)dice(4); k >= 0 && n > 0; --k) {
      const size_t at = dice((uint32_t)(kind < 5 && n > 300 ? 300 : n));
      b[at] = (uint8_t)(kind % 2 ? b[at] ^ 1u << dice(8) : dice(256));
    }
    const unsigned want = dice(4) ? ~0u : dice(16);
    const int e = decode(y, values(t), c.header, c.headerSize, b, n, want);
    geozl_simd_path = GEOZL_SIMD_SCALAR;
    CHECK(decode(z, values(t), c.header, c.headerSize, b, n, want) == e);
    CHECK(e != 0 || memcmp(y, z, values(t) * sizeof(*y)) == 0);
    geozl_simd_path = active;
    refused += e != 0;
    free(b);
  }
  CHECK(refused > tries / 4);
  uint8_t *longer = calloc(c.size + 1, 1);
  memcpy(longer, c.bytes, c.size);
  c.size -= 1;
  CHECK(read_all(y, t, &c) != 0);
  free(c.bytes);
  c.bytes = longer;
  c.size += 2;
  CHECK(read_all(y, t, &c) != 0);
  free(c.bytes);
  free(x);
  free(y);
  free(z);
}

// The one tile of a frame with fewer bytes than it had, or with one more
static void damaged_sizes(const tensor *t, uint32_t flag) {
  uint16_t *x = fill(t, 2), *y = malloc(values(t) * sizeof(*y));
  coded c;
  CHECK(encode(&c, t, x) == 0);
  CHECK(geozl_ld_le32(c.bytes) == (flag | (uint32_t)(c.size - 4)));
  c.bytes[c.size] = 0; // the one more
  for (size_t n = 1; n <= c.size - 3; ++n) {
    geozl_st_le32(c.bytes, flag | (uint32_t)n);
    const int e =
        decode(y, values(t), c.header, c.headerSize, c.bytes, 4 + n, ~0u);
    CHECK((e == 0) == (4 + n == c.size));
  }
  free(c.bytes);
  free(x);
  free(y);
}

static void damaged_masks(void) {
  uint8_t hole;
  CHECK(wv_mask_read(&hole, 1, 1, 1, (const uint8_t[]){1}, 1) == WV_OK);
  CHECK(wv_mask_read(&hole, 1, 1, 1, (const uint8_t[]){2}, 1) == WV_CORRUPT);
  CHECK(wv_mask_read(&hole, 1, 1, 1, NULL, 0) == WV_CORRUPT);
}

static void damaged_headers(void) {
  const size_t most = 1 << 18;
  uint16_t *x = fill(&thirds, 0), *y = malloc(most * sizeof(*y));
  uint8_t bad[WAVELET_HEADER_MAX] = {0};
  wavelet_layout layout;
  coded c;
  CHECK(encode(&c, &thirds, x) == 0);
  const size_t n = c.headerSize;
  CHECK(n == 10 + 5 + 1 + 5 + 2);
  for (size_t i = 0; i < n; ++i) // too short
    CHECK(wavelet_layout_read(&layout, c.header, i) != 0);
  memcpy(bad, c.header, n);
  for (size_t i = 1; i < 6; ++i) // too long
    CHECK((wavelet_layout_read(&layout, bad, n + i) == 0) == (i == 4));
  geozl_st_le16(bad + n + 2, UINT16_MAX); // a plain one does not write them
  CHECK(wavelet_layout_read(&layout, bad, n + 4) != 0);
  static const struct {
    uint8_t at, value;
  } wrong[] = {{0, 0},   {0, 2},  {0, 4},   {0, 65},   {1, 0},
               {4, 1},   {8, 1},  {9, 0},   {9, 1},    {9, 9},
               {10, 0},  {10, 9}, {11, 3},  {12, 0},   {12, 7},
               {12, 17}, {13, 1}, {13, 48}, {13, 192}, {14, 1},
               {15, 0},  {15, 9}, {17, 2},  {18, 0},   {21, 2}};
  for (size_t i = 0; i < sizeof(wrong) / sizeof(*wrong); ++i) {
    memcpy(bad, c.header, n);
    bad[wrong[i].at] = wrong[i].value;
    CHECK(wavelet_layout_read(&layout, bad, n) != 0);
    CHECK(wavelet_decode(y, bad, n, c.bytes, c.size, ~0u, NULL) != 0);
  }
  for (int axis = 0; axis < 2; ++axis) { // 2^20 rows or columns, and one more
    memcpy(bad, c.header, n);
    geozl_st_le32(bad + 1 + 4 * axis, 1 << 20);
    CHECK(wavelet_layout_read(&layout, bad, n) == 0);
    bad[1 + 4 * axis] = 1;
    CHECK(wavelet_layout_read(&layout, bad, n) != 0);
  }
  for (int i = 0; i < 20000; ++i) { // whatever passes is safe to use
    memcpy(bad, c.header, n);
    for (int k = (int)dice(3); k >= 0; --k)
      bad[dice((uint32_t)n)] = (uint8_t)dice(256);
    decode(y, most, bad, n, c.bytes, c.size, ~0u);
  }
  free(c.bytes);
  free(x);
  free(y);
}

// The last group has 16 references, and then one more
static void damaged_references(void) {
  uint16_t *x = fill(&many, 0);
  wavelet_layout layout;
  coded c;
  CHECK(encode(&c, &many, x) == 0);
  CHECK(wavelet_layout_read(&layout, c.header, c.headerSize) == 0);
  CHECK(wavelet_count_refs(&layout, 3) == WV_MAX_REFS);
  layout.grid[3].predictedBy = 7;
  wavelet_layout_write(c.header, &layout);
  CHECK(wavelet_layout_read(&layout, c.header, c.headerSize) != 0);
  free(c.bytes);
  free(x);
}

static int refused(const wavelet_group *g, size_t numGroups, size_t planes,
                   const char *why) {
  char err[128] = "";
  uint8_t header[WAVELET_HEADER_MAX];
  size_t size, headerSize;
  const int e = wavelet_groups_refused(g, numGroups, planes, err, sizeof(err));
  if (strstr(err, why) == NULL)
    printf("  got \"%s\", not \"%s\"\n", err, why);
  return e != 0 && strstr(err, why) != NULL &&
         wavelet_groups_refused(g, numGroups, planes, NULL, 0) != 0 &&
         wavelet_encode(NULL, &size, header, &headerSize, NULL, planes, 1, 1,
                        GEOZL_DT_U16, 0, g, numGroups) != 0;
}

static void refusals(void) {
  static const struct {
    size_t planes;
    int numGroups;
    wavelet_group group[3];
    const char *why;
  } wrong[] = {
      {1, 0, {{0}}, "0 groups"},
      {1, 9, {{0}}, "9 groups"},
      {65, 1, {{0}}, "65 bands"},
      {1, 1, {{0, {0}, 0, 1}}, "the 1st group has 0 bands"},
      {1, 1, {{9, {0, 1, 2, 3, 4, 5, 6, 7}, 0, 1}}, "has 9 bands"},
      {2, 1, {{1, {0}, 0, 1}}, "the 2nd band is in no group"},
      {1, 1, {{1, {200}, 0, 1}}, "names the 201st band, and there are 1"},
      {2, 2, {{2, {0, 1}, 0, 1}, {1, {1}, 0, 1}}, "2nd band is named twice"},
      {13, 1, {{1, {12}, 0, 1}}, "the 1st band is in no group"},
      {1, 1, {{1, {0}, 1, 1}}, "does not come before"},
      {2, 2, {{1, {0}, 2, 1}, {1, {1}, 0, 1}}, "does not come before"},
      {1, 1, {{1, {0}, 0, 0}}, "rmse of 0"},
      {1, 1, {{1, {0}, 0, -1}}, "rmse of -1"},
      {1, 1, {{1, {0}, 0, 65536}}, "rmse of 65536"},
      {1, 1, {{1, {0}, 0, NAN}}, "rmse of"},
  };
  for (size_t i = 0; i < sizeof(wrong) / sizeof(*wrong); ++i)
    CHECK(refused(wrong[i].group, (size_t)wrong[i].numGroups, wrong[i].planes,
                  wrong[i].why));
  CHECK(refused(NULL, 1, 1, "groups"));
  CHECK(wavelet_groups_refused(scene.groups, 4, 13, NULL, 0) == 0);
  CHECK(wavelet_groups_planes(scene.groups, 4) == 13);
  CHECK(wavelet_groups_refused(&(wavelet_group){1, {0}, 0, 65535}, 1, 1, NULL,
                               0) == 0);

  wavelet_group many[4]; // 24 planes predict the last one
  for (int i = 0; i < 4; ++i) {
    many[i] = (wavelet_group){i < 3 ? 8 : 1, {0}, 0, 1};
    for (int k = 0; k < many[i].numPlanes; ++k)
      many[i].planes[k] = (unsigned char)(8 * i + k);
  }
  many[3].predictedBy = 3;
  CHECK(wavelet_groups_refused(many, 4, 25, NULL, 0) == 0);
  many[3].predictedBy = 7;
  CHECK(refused(many, 4, 25, "the 4th group is predicted by 24 bands"));

  CHECK(wavelet_encode_bound(1, 1 << 20, 1) != 0);
  CHECK(wavelet_encode_bound(1, 1, 1 << 20) != 0);
  CHECK(wavelet_encode_bound(1, 0, 1) == 0);
  CHECK(wavelet_encode_bound(0, 1, 1) == 0);
  CHECK(wavelet_encode_bound(1, (1 << 20) + 1, 1) == 0);
  CHECK(wavelet_encode_bound(1, 1, (1 << 20) + 1) == 0);
}

// Two planes that come as they are. The levels of the edges in plane 0 are over
// 15 bits with such an error, and the noise of plane 1 takes more bytes than
// its pixels.
static void stored(void) {
  // clang-format off
  const tensor t = {
      4, 70, 90, 3,
      {{1, {1}, 0, .001}, {2, {2, 3}, 1, 200}, {1, {0}, 0, .5}},
      {1, 2, 1}, .noise = 50, .squares = 24};
  // clang-format on
  uint16_t *x = fill(&t, 2), *y = malloc(values(&t) * sizeof(*y));
  const size_t plane = t.rows * t.cols;
  for (size_t i = plane; i < 2 * plane; ++i)
    x[i] = (uint16_t)dice(65536);
  const uint32_t whole = WAVELET_STORED_FLAG | 2 * 70 * 90;
  coded c;
  CHECK(encode(&c, &t, x) == 0);
  CHECK(geozl_ld_le32(c.bytes) == whole);
  CHECK(geozl_ld_le32(c.bytes + c.size - 2 * plane - 4) == whole);
  CHECK(read_all(y, &t, &c) == 0);
  CHECK(memcmp(x, y, 2 * plane * sizeof(*x)) == 0);
  compare(&t, &c, x, y);
  c.bytes[0] ^= 2; // its size, and so where everything else is
  CHECK(read_all(y, &t, &c) != 0);
  free(c.bytes);
  free(x);
  free(y);
}

// Samples counted from nodata, the last one last over it. The tiles are those
// of the same samples counted from 0, and all of them come back moved.
static void moved(int dtype, uint16_t nodata, uint16_t last) {
  tensor t = scene;
  const size_t n = values(&t);
  uint16_t *x = fill(&t, 2), *y = malloc(n * sizeof(*y));
  uint16_t *z = malloc(n * sizeof(*z));
  coded c, d;
  for (size_t i = 0; i < n; ++i)
    x[i] = x[i] < last ? x[i] : last;
  CHECK(encode(&c, &t, x) == 0);
  t.dtype = dtype;
  t.nodata = nodata;
  for (size_t i = 0; i < n; ++i)
    x[i] = (uint16_t)(x[i] + nodata);
  CHECK(encode(&d, &t, x) == 0);
  CHECK(d.headerSize == c.headerSize + 4 && d.size == c.size);
  CHECK(memcmp(d.header, c.header, c.headerSize) == 0);
  CHECK(memcmp(d.bytes, c.bytes, c.size) == 0);
  for (unsigned want = 0; want < 1u << t.numGroups; ++want) {
    int same = 1;
    CHECK(decode(y, n, c.header, c.headerSize, c.bytes, c.size, want) == 0);
    CHECK(decode(z, n, d.header, d.headerSize, d.bytes, d.size, want) == 0);
    for (size_t i = 0; i < n; ++i)
      same &= z[i] == (uint16_t)((y[i] < last ? y[i] : last) + nodata);
    CHECK(same);
  }
  free(d.bytes);
  x[n / 2] = (uint16_t)(nodata - 1);
  CHECK(encode(&d, &t, x) == (last < UINT16_MAX ? WV_ARGUMENT : 0));
  free(c.bytes);
  free(d.bytes);
  free(x);
  free(y);
  free(z);
}

// A tensor without any data takes four bytes a tile
static void empty(void) {
  uint16_t *x = calloc(values(&scene), sizeof(*x));
  uint16_t *y = malloc(values(&scene) * sizeof(*y));
  coded c;
  CHECK(encode(&c, &scene, x) == 0);
  CHECK(c.size == 4 * (size_t)scene.numGroups);
  CHECK(read_all(y, &scene, &c) == 0);
  CHECK(memcmp(x, y, values(&scene) * sizeof(*x)) == 0);
  free(c.bytes);
  free(x);
  free(y);
}

int main(void) {
  for (int holes = 0; holes < 3; ++holes) {
    round_trip(&scene, holes);
    round_trip(&landsat, holes);
    round_trip(&alone, holes);
    round_trip(&thirds, holes);
  }
  round_trip(&dense, 1);
  round_trip(&tiled, 2);
  round_trip(&one, 0);
  round_trip(&edges, 0);
  round_trip(&low, 0);
  round_trip(&many, 0);
  filled_paths(&scene);
  filled_paths(&landsat);
  filled_paths(&alone);
  filled_paths(&dense);
  filled_paths(&edges);
  large_weights();
  for (int i = 0; i < 16; ++i)
    wild();
  for (int i = 0; i < 500; ++i) {
    wild_wavelet();
    wild_filter();
  }
  damaged(&thirds, 2, 3000);
  damaged(&landsat, 2, 300);
  damaged(&low, 0, 1000);
  damaged_sizes(&low, 0);
  damaged_sizes(&noise, WAVELET_STORED_FLAG);
  damaged_masks();
  damaged_headers();
  damaged_references();
  refusals();
  stored();
  moved(GEOZL_DT_I16, 0x8000, UINT16_MAX);
  moved(GEOZL_DT_I16, 0, INT16_MAX);
  moved(GEOZL_DT_I16, 0x9000, 0x7FFF - 0x9000 + 0x10000);
  moved(GEOZL_DT_U16, 100, UINT16_MAX - 100);
  empty();
  for (int i = 0; uses[i].part != NULL; ++i) {
    if (uses[i].tiles == 0)
      printf("  no tile has %s\n", uses[i].part);
    CHECK(uses[i].tiles > 0);
  }
  if (written > usual + usual / 200)
    printf("  the images take %zu bytes, they took %zu\n", written, usual);
  CHECK(written <= usual + usual / 200);
  if (failures) {
    printf("test_wavelet: %d failures\n", failures);
    return 1;
  }
  printf("test_wavelet: ok\n");
  return 0;
}
