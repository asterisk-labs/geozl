// What train.py counts in the levels of a tile that is already coded, with the
// tables that it tries. The levels are walked with the code of encode/levels.c,
// so what is counted is what the reader will see.
//
// watch_symbols counts the symbols, for the frequencies. watch_sizes and
// watch_signs take a sample of the levels with the numbers around them, for the
// weights of the contexts and of the sign guesses. All of them end the program
// when there is no memory.

#include "codecs/wavelet/decode/context_weights.h"
#include "codecs/wavelet/decode/levels.h"

// An octet whose expected sizes add up to less than this has a flag. With 0
// none has it.
static uint32_t flagLimit;
static const uint32_t usualLimit = WV_FLAG_LIMIT;
#undef WV_FLAG_LIMIT
#define WV_FLAG_LIMIT flagLimit

// The writer once more, because most of its functions are static. What other
// files call gets another name here, so the two do not clash.
#define wve_contexts_work own_contexts_work
#define wve_contexts own_contexts
#define wve_set_scales own_set_scales
#define wve_scale_of own_scale_of
#define wve_levels_write own_levels_write
#include "codecs/wavelet/encode/levels.c"

// The numbers around a level, the last five are levels of its own subband
#define NEIGHBOURS 22

static uint8_t *start(level_writer *w, const int32_t *levels,
                      const wv_tile *tile) {
  uint8_t *memory = start_writer(w, levels, tile);
  if (memory == NULL)
    abort();
  return memory;
}

// How often every interval comes. Without flags the levels of an empty octet
// count too.
void watch_symbols(const wv_tile *tile, const int32_t *levels, int flags,
                   uint32_t count[INTERVALS]) {
  level_writer w;
  uint8_t *memory = start(&w, levels, tile);
  flagLimit = flags ? usualLimit : 0;
  memset(count, 0, INTERVALS * sizeof(*count));
  for (int x = 0; x < tile->paddedCols; x += WV_STRIP_COLS) {
    uint32_t tag;
    write_strip(NULL, 0, &w, x, &tag); // no room, but the list is there
    for (size_t i = 0; i < w.listSize; ++i)
      ++count[w.list[i]];
  }
  free(memory);
}

// the walk over all the levels

// Half a row of a subband with its contexts in the scratch memory of the job
typedef struct {
  const wv_levels_job *job;
  const wv_subband *shape;
  const wv_sign_planes *signs; // not for the low band
  band_contexts band;
  const int32_t *level; // the next one is two further
  int y, odd, count;
} half_row;

typedef void visit(void *to, const half_row *row);

static void walk_subband(level_writer *w, int c, int s, visit *use, void *to) {
  wv_levels_job *job = &w->job;
  const wv_subband *shape = &job->subband[s];
  const int32_t *level = first_level(w->levels, shape, c);
  size_t stride = shape->levelStride;
  uint64_t sum = 0;
  wv_sign_planes signs;
  half_row row = {.job = job, .shape = shape, .signs = &signs};
  if (s == 0) {
    predict(w->low, &sum, level, shape);
    level = w->low;
    stride = (size_t)shape->cols;
  }
  fill_planes(job, level, stride, c, s);
  if (s > 0)
    wv_find_sign_planes(&signs, job, c, s);
  start_contexts(&row.band, job, c, s);
  for (row.y = 0; row.y < shape->rows; ++row.y, level += stride)
    for (row.odd = 0; row.odd < 2; ++row.odd) {
      row.level = level + row.odd;
      row.count = wv_half_cols(shape, row.odd);
      find_contexts(&row.band, job, row.y, row.odd, (const uint8_t *)wv_zeros);
      use(to, &row);
    }
}

static void walk(const wv_tile *tile, const int32_t *levels, visit *use,
                 void *to) {
  level_writer w;
  uint8_t *memory = start(&w, levels, tile);
  for (int x = 0; x < tile->paddedCols; x += WV_STRIP_COLS) {
    wv_set_subbands(w.job.subband, tile, x);
    wv_clear_edges(&w.job);
    for (int c = 0; c < tile->components; ++c)
      for (int s = 0; s < 1 + 3 * tile->depths; ++s)
        if (tile->scale[c][s] != 0)
          walk_subband(&w, c, s, use, to);
  }
  free(memory);
}

// A small generator that gives the same everywhere, from 0 to 1
static double chance(uint64_t *x) {
  *x ^= *x << 13;
  *x ^= *x >> 7;
  *x ^= *x << 17;
  return (double)(*x >> 11) / 9007199254740992.;
}

// the sizes

typedef struct {
  const double (*keep)[2];
  uint64_t seed;
  int room, count;
  float (*around)[NEIGHBOURS];
  int32_t *size;
  uint8_t *slot;
  uint8_t state[2][WV_STRIP_COLS]; // of the trellis
} size_samples;

// How much larger the levels of this subband are, 0 when the other is empty
static float ratio(int scale, int otherScale) {
  return otherScale ? (float)exp2((scale - otherScale) / 2.) : 0;
}

// What the weights of wvt_weight multiply, in the order of its columns. Another
// subband comes in the units of this one.
static void look_around(float v[NEIGHBOURS], const half_row *row, int i) {
  const wv_neighbours *r = &row->band.neighbours;
  const int c = row->band.component, s = row->band.subband, odd = row->odd;
  const int orientation = s ? (s - 1) % 3 : 0;
  const uint8_t(*scale)[WV_MAX_SUBBANDS] = row->job->scale;
  const int now = scale[c][s];
  const float parent = ratio(now, s > 3 ? scale[c][s - 3] : 0);
  const float before = ratio(now, c > 0 ? scale[c - 1][s] : 0);
  const float before2 = ratio(now, c > 1 ? scale[c - 2][s] : 0);
  const float sibling = ratio(now, orientation > 0 ? scale[c][s - 1] : 0);
  const float sibling2 = ratio(now, orientation > 1 ? scale[c][s - 2] : 0);
  const ptrdiff_t at = wv_same_column(r, odd) + i;
  const ptrdiff_t left = wv_left_column(r, odd) + i;
#define AT(row) ((float)(row)[at])
#define BESIDE(row) ((float)(row)[left] + (float)(row)[left + 1])
  memset(v, 0, NEIGHBOURS * sizeof(*v));
  v[0] = 1;
  v[1] = ratio(now, WV_SCALE_UNIT);
  if (parent > 0) {
    const uint16_t *const *rows =
        (const uint16_t *const *)row->job->scratch.parentRows;
    v[2] = parent * (float)rows[1][i];
    v[3] = parent * ((float)rows[1][i - 1] + (float)rows[1][i + 1] +
                     (float)rows[0][i] + (float)rows[2][i]);
    v[4] = parent *
           ((float)r->parentNear[i] + (float)r->parentBeside[i + 2 * odd]);
  }
  v[5] = before * AT(r->before[0]);
  v[6] = before * BESIDE(r->before[0]);
  v[7] = before * (AT(r->before[1]) + AT(r->before[2]));
  v[8] = before * (BESIDE(r->before[1]) + BESIDE(r->before[2]));
  v[9] = before2 * AT(r->before2[0]);
  v[10] =
      before2 * (BESIDE(r->before2[0]) + AT(r->before2[1]) + AT(r->before2[2]));
  v[11] = sibling * AT(r->sibling[0]);
  v[12] = sibling * BESIDE(r->sibling[0]);
  v[13] = sibling * (AT(r->sibling[1]) + AT(r->sibling[2]));
  v[14] = sibling2 * AT(r->sibling2[0]);
  v[15] = sibling2 * BESIDE(r->sibling2[0]);
  v[16] = sibling2 * (AT(r->sibling2[1]) + AT(r->sibling2[2]));
  v[17] = AT(r->above);
  v[18] = BESIDE(r->above);
  v[19] = AT(r->above2);
  v[20] = (float)r->above[at - 1] + (float)r->above[at + 1];
  v[21] = odd ? BESIDE(r->self) : 0;
#undef AT
#undef BESIDE
}

static void take_sizes(void *to, const half_row *row) {
  size_samples *t = to;
  const int s = row->band.subband, odd = row->odd;
  const int weightRow = wv_weight_row(s, row->job->tile->depths);
  uint8_t *state = t->state[odd];
  if (row->y == 0)
    memset(state, 0, WV_STRIP_COLS);
  for (int i = 0; i < row->count; ++i) {
    const uint32_t size = wv_abs(row->level[2 * i]);
    const int quantizer = s ? state[i] & 1 : 0;
    if (s > 0)
      state[i] = wv_next_state(state[i], (int)size);
    if (chance(&t->seed) >= t->keep[weightRow][odd] || t->count >= t->room)
      continue;
    look_around(t->around[t->count], row, i);
    t->size[t->count] = (int32_t)size;
    t->slot[t->count++] = (uint8_t)(4 * weightRow + 2 * odd + quantizer);
  }
}

// A sample of the levels and what is around them. keep is the share that goes
// out for every row of wvt_weight and half of a row of levels, slot says these
// two and the quantizer. Returns how many there are.
int watch_sizes(const wv_tile *tile, const int32_t *levels,
                const double keep[10][2], uint64_t seed, int room,
                float (*around)[NEIGHBOURS], int32_t *size, uint8_t *slot) {
  size_samples t = {keep, seed, room, 0, around, size, slot, {{0}}};
  walk(tile, levels, take_sizes, &t);
  return t.count;
}

// the signs

typedef struct {
  double keep;
  uint64_t seed;
  int room, count;
  int8_t (*around)[WVT_SIGN_TAPS];
  int32_t *worth;
  uint8_t *positive, *slot;
} sign_samples;

static void take_signs(void *to, const half_row *row) {
  sign_samples *t = to;
  const int s = row->band.subband;
  const int depth = row->job->tile->depths - (s + 2) / 3;
  const uint8_t *context = row->job->scratch.contexts[row->odd];
  const int8_t *near[WVT_SIGN_TAPS];
  if (s == 0)
    return;
  find_sign_rows(near, row->signs, row->shape, row->y, row->odd);
  for (int i = 0; i < row->count; ++i) {
    const int32_t v = row->level[2 * i];
    if (v == 0 || chance(&t->seed) >= t->keep || t->count >= t->room)
      continue;
    for (int j = 0; j < WVT_SIGN_TAPS; ++j)
      t->around[t->count][j] = near[j] ? near[j][i] : 0;
    t->worth[t->count] = (int32_t)worth_of(wv_abs(v), context[i]);
    t->positive[t->count] = v > 0;
    t->slot[t->count++] = (uint8_t)(3 * wv_min(depth, 3) + (s - 1) % 3);
  }
}

// A sample of the signs and the levels around them. worth is what a guess says
// for a level, slot is its depth and orientation. Returns how many there are.
int watch_signs(const wv_tile *tile, const int32_t *levels, double keep,
                uint64_t seed, int room, int8_t (*around)[WVT_SIGN_TAPS],
                int32_t *worth, uint8_t *positive, uint8_t *slot) {
  sign_samples t = {keep, seed, room, 0, around, worth, positive, slot};
  walk(tile, levels, take_signs, &t);
  return t.count;
}
