// Watches the encoder while the tables are fitted. train.py builds the codec so
// that encode/trial.c and encode_wavelet_kernel.c call the functions of this
// file. They call the real ones and remember what went through. Every tile
// leaves a record with its levels and with some sums, which train.py reads.
//
// It works for one thread and ends the program when there is no memory.

#include "watch.h"

#include <stdlib.h>
#include <string.h>

#define DEPTHS 2 // with a constant filter, half of the size and a quarter

// By quantizer, by context over 4 and by size of the level, as wvt_offset
typedef double offset_sums[2][16][3];

// What train.py gets of a tile. Its class Record has the same fields.
typedef struct {
  wv_tile *tile;
  int32_t *levels;                    // components x paddedRows x paddedCols
  size_t tileBytes, size, levelsSize; // of tile, of all that is sent, of levels
  int components, depths, paddedRows, paddedCols;
  uint8_t scale[WV_MAX_BANDS][WV_MAX_SUBBANDS];
  // how far the coefficients are from their levels, and how many there are
  offset_sums sum, count;
  double filters[DEPTHS][WATCH_KINDS][WATCH_ACTIVITIES][WATCH_TAPS][WATCH_TAPS];
} record;

// What was seen last. The last trial of a tile is a full one, so at the end
// this is close to the tile that was kept.
static struct {
  const float *magnitudes; // of the last search
  const uint16_t *highLevels;
  const uint8_t *contexts;
  wv_tile tile;
  int32_t *levels;
  size_t levelsSize;
  offset_sums sum, count;
  // the components before the constant filters of every depth
  wv_tile filtered;
  int32_t *z[DEPTHS];
  float *target[DEPTHS];
  uint8_t *weight[DEPTHS];
  int hasWeight[DEPTHS]; // -1 when that depth has no filter
} seen;

static record *records[4096]; // of the tiles of one tensor
static int count;

static void *copy(void *old, const void *from, size_t bytes) {
  void *p = realloc(old, bytes);
  if (p == NULL)
    abort();
  memcpy(p, from, bytes);
  return p;
}

void watch_trellis(uint16_t *levels, uint8_t *quantizers,
                   const float *magnitudes, const wv_tile *tile, void *work) {
  wve_trellis(levels, quantizers, magnitudes, tile, work);
  seen.magnitudes = magnitudes;
}

void watch_contexts(uint8_t *contexts, const uint16_t *levels,
                    const wv_tile *tile, void *work) {
  wve_contexts(contexts, levels, tile, work);
  seen.contexts = contexts;
  seen.highLevels = levels;
}

int watch_constant_filters(int32_t *z, const float *target,
                           const uint8_t *weight, wv_tile *tile, int depth) {
  const size_t area =
      (size_t)(tile->paddedRows >> depth) * (size_t)(tile->paddedCols >> depth);
  const size_t all = (size_t)tile->components * area;
  const int i = depth - 1;
  seen.filtered = *tile;
  seen.z[i] = copy(seen.z[i], z, all * sizeof(*z));
  seen.target[i] = copy(seen.target[i], target, all * sizeof(*target));
  seen.hasWeight[i] = weight != NULL;
  if (weight != NULL)
    seen.weight[i] = copy(seen.weight[i], weight, area);
  return wve_choose_constant_filters(z, target, weight, tile, depth);
}

static void sum_offsets(const wv_tile *tile) {
  const size_t low = (size_t)(tile->paddedRows >> tile->depths) *
                     (size_t)(tile->paddedCols >> tile->depths);
  const size_t area = (size_t)tile->paddedRows * (size_t)tile->paddedCols;
  memset(seen.sum, 0, sizeof(seen.sum));
  memset(seen.count, 0, sizeof(seen.count));
  for (size_t i = 0; i < (size_t)tile->components * (area - low); ++i) {
    const int level = seen.highLevels[i], size = level < 3   ? 0
                                                 : level < 5 ? 1
                                                             : 2;
    const int k = (seen.contexts[i] & 63) >> 2, q = seen.contexts[i] >> 6 & 1;
    if (level == 0)
      continue;
    seen.sum[q][k][size] += (double)seen.magnitudes[i] - level;
    ++seen.count[q][k][size];
  }
}

int watch_levels_write(uint8_t *dst, size_t room, size_t *size,
                       const int32_t *levels, const wv_tile *tile) {
  const size_t all = (size_t)tile->components * (size_t)tile->paddedRows *
                     (size_t)tile->paddedCols;
  const int status = wve_levels_write(dst, room, size, levels, tile);
  seen.tile = *tile;
  seen.levels = copy(seen.levels, levels, all * sizeof(*levels));
  seen.levelsSize = *size;
  sum_offsets(tile);
  return status;
}

static void sum_filters(record *r) {
  const wv_tile *tile = &seen.filtered;
  for (int i = 0; i < DEPTHS; ++i) {
    const int depth = i + 1;
    const size_t area = (size_t)(tile->paddedRows >> depth) *
                        (size_t)(tile->paddedCols >> depth);
    for (int c = 0; c < tile->components && seen.hasWeight[i] >= 0; ++c)
      watch_filters(r->filters[i][wv_min(c, WATCH_KINDS - 1)],
                    seen.z[i] + (size_t)c * area,
                    seen.target[i] + (size_t)c * area,
                    seen.hasWeight[i] ? seen.weight[i] : NULL, tile, depth);
  }
}

int watch_encode(uint8_t *dst, size_t room, size_t *size, const uint16_t *x,
                 int bands, int rows, int cols, double rmse, const wv_ref *ref,
                 int refs) {
  record *r;
  int status;
  seen.hasWeight[0] = seen.hasWeight[1] = -1;
  status = wv_encode(dst, room, size, x, bands, rows, cols, rmse, ref, refs);
  if (status != WV_OK)
    return status;
  r = calloc(1, sizeof(*r));
  if (r == NULL || count == sizeof(records) / sizeof(*records))
    abort();
  r->tile = copy(NULL, &seen.tile, sizeof(seen.tile));
  r->levels = seen.levels;
  seen.levels = NULL;
  r->tileBytes = sizeof(seen.tile);
  r->size = *size;
  r->levelsSize = seen.levelsSize;
  r->components = seen.tile.components;
  r->depths = seen.tile.depths;
  r->paddedRows = seen.tile.paddedRows;
  r->paddedCols = seen.tile.paddedCols;
  memcpy(r->scale, seen.tile.scale, sizeof(r->scale));
  memcpy(r->sum, seen.sum, sizeof(seen.sum));
  memcpy(r->count, seen.count, sizeof(seen.count));
  sum_filters(r);
  records[count++] = r;
  return status;
}

int watch_count(void) { return count; }

size_t watch_record_bytes(void) { return sizeof(record); }

const record *watch_record(int i) { return records[i]; }

void watch_clear(void) {
  for (int i = 0; i < count; ++i) {
    free(records[i]->tile);
    free(records[i]->levels);
    free(records[i]);
  }
  count = 0;
}
