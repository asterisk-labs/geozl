// Reads the tiles of a frame, their headers into the arrays that the kernels
// read and their strips into the payload of the job. A thread takes the next
// tile until there are none.

#include "wavelet_frame.h"

#include "runtime/platform.h"

#include "codecs/wavelet/decode/clouds.h"
#include "codecs/wavelet/decode/synth.h"
#include "common/endian.h"

#include <stdatomic.h>
#include <stdlib.h>
#include <string.h>

#define NONE WAVELET_GPU_NONE
#define MIX_ROWS 16 // of a tile in MATRICES, 2 for each of 8 bands

const size_t wavelet_gpu_widths[WAVELET_GPU_ARRAYS] = {
    [WAVELET_GPU_TILES] = sizeof(GpuWaveletTile),
    [WAVELET_GPU_STRIPS] = sizeof(GpuWaveletStrip),
    [WAVELET_GPU_MATRICES] = sizeof(int32_t[4]),
    [WAVELET_GPU_TAPS] = sizeof(uint32_t),
    [WAVELET_GPU_MAPS] = sizeof(uint8_t),
    [WAVELET_GPU_REFS] = sizeof(GpuWaveletRef),
    [WAVELET_GPU_WEIGHTS] = sizeof(int16_t[8]),
    [WAVELET_GPU_HOLES] = sizeof(uint32_t),
};

// What is known of a tile before its header is read
typedef struct {
  const uint8_t *payload;
  uint32_t sizeWord; // its bytes and WAVELET_STORED_FLAG
  int group, index;  // its number in the grid of the group
} TileSource;

static size_t div_up(size_t n, size_t part) { return (n + part - 1) / part; }

// ---- the header of a tile

static void count_arrays(WaveletGpuTile *d, const wv_tile *tile) {
  const size_t rows = (size_t)tile->paddedRows, cols = (size_t)tile->paddedCols;
  const size_t refs = tile->window > 0 ? (size_t)tile->refs : 0;
  d->count[WAVELET_GPU_STRIPS] = div_up(cols, WV_STRIP_COLS);
  d->count[WAVELET_GPU_MATRICES] = MIX_ROWS;
  if (tile->hasClassMix) {
    d->count[WAVELET_GPU_MATRICES] += 32 * (size_t)tile->classes;
    d->count[WAVELET_GPU_MAPS] = (rows / 16) * (cols / 16);
  }
  if (tile->aligned)
    d->count[WAVELET_GPU_MAPS] += (rows / 64) * (cols / 64);
  for (int c = 0; c < tile->components; ++c)
    d->count[WAVELET_GPU_TAPS] +=
        9 * (size_t)wv_filter_activities(tile->filterKind[0][c]);
  d->count[WAVELET_GPU_REFS] = refs;
  d->count[WAVELET_GPU_WEIGHTS] =
      refs * (size_t)tile->window * (size_t)tile->window;
  if (tile->maskBytes > 0)
    d->count[WAVELET_GPU_HOLES] = div_up(
        (size_t)tile->bands * (size_t)tile->rows * (size_t)tile->cols, 32);
}

// One allocation has them all, and the tile begins it.
static int allocate_arrays(WaveletGpuTile *d) {
  size_t at[WAVELET_GPU_ARRAYS], bytes = 0;
  for (int i = 0; i < WAVELET_GPU_ARRAYS; ++i) {
    at[i] = bytes;
    bytes += div_up(d->count[i] * wavelet_gpu_widths[i], 16) * 16;
  }
  uint8_t *memory = calloc(1, bytes);
  if (memory == NULL)
    return WV_MEMORY;
  for (int i = 0; i < WAVELET_GPU_ARRAYS; ++i)
    d->arrays[i] = memory + at[i];
  return WV_OK;
}

// What the kernels multiply a level by, in the low 16 bits, and its shift
static uint32_t pack_step(wv_dequant_step s) {
  return s.mul | (uint32_t)s.shift << 16;
}

// Where the samples of a tile are, and what turns its levels into them
static void set_components(WaveletGpuTile *d, const wv_tile *tile) {
  GpuWaveletTile *t = d->arrays[WAVELET_GPU_TILES];
  const uint32_t area = (uint32_t)(tile->paddedRows * tile->paddedCols);
  const wv_dequant_step low = wv_low_step(tile);
  uint32_t at = (uint32_t)(tile->bands + tile->components) * area;
  t->components = tile->components;
  t->classes = tile->classes;
  t->depths = tile->depths;
  t->paddedRows = tile->paddedRows;
  t->paddedCols = tile->paddedCols;
  t->coefs = (uint32_t)tile->bands * area;
  for (int depth = 1; depth <= tile->depths; ++depth) {
    t->depthStart[depth] = at;
    at += (uint32_t)(tile->components * (tile->paddedRows >> depth) *
                     (tile->paddedCols >> depth));
  }
  d->samples = div_up(at, 64) * 64;
  memcpy(t->scale, tile->scale, sizeof(t->scale));
  t->lowStep = low.mul;
  t->lowShift = (uint32_t)low.shift;
  for (int depth = 0; depth < tile->depths; ++depth) {
    t->highStep[2 * depth] = pack_step(wv_high_step(tile, depth, 0));
    t->highStep[2 * depth + 1] = pack_step(wv_high_step(tile, depth, 1));
  }
  t->classMix = tile->hasClassMix ? MIX_ROWS : NONE;
  if (!tile->hasClassMix)
    return;
  int32_t *out = (int32_t *)d->arrays[WAVELET_GPU_MATRICES] + 4 * MIX_ROWS;
  for (int i = 0; i < 2 * tile->classes; ++i, out += 64)
    for (int j = 0; j < tile->components; ++j)
      for (int c = 0; c < tile->components; ++c)
        out[8 * c + j] =
            tile->classMix[i / tile->classes][i % tile->classes][j][c];
  memcpy(d->arrays[WAVELET_GPU_MAPS], tile->classMap,
         (size_t)(tile->paddedRows / 16) * (size_t)(tile->paddedCols / 16));
}

// The filters of depths 0 to 2 and the taps of those that the tile brings
static void set_filters(WaveletGpuTile *d, const wv_tile *tile) {
  GpuWaveletTile *t = d->arrays[WAVELET_GPU_TILES];
  uint8_t *taps = d->arrays[WAVELET_GPU_TAPS];
  uint32_t row = 0;
  for (int depth = 0; depth < 3 && depth < tile->depths; ++depth) {
    wv_filter_limits(t->limits[depth], tile, depth);
    for (int c = 0; c < tile->components; ++c)
      t->filtered[depth] |= tile->filterKind[depth][c] ? UINT32_C(1) << c : 0;
  }
  for (int c = 0; c < tile->components; ++c) {
    const int activities = wv_filter_activities(tile->filterKind[0][c]);
    int found = 0;
    if (activities == 0)
      continue;
    t->ownFilter[c] =
        (uint32_t)(activities | tile->crossPlanes << 4) | row << 20;
    for (int k = 0; k < tile->components && found < tile->crossPlanes; ++k)
      if (k != c && wv_has_levels(tile, k))
        t->ownFilter[c] |= (uint32_t)k << (8 + 4 * found++);
    for (int i = 0; i < activities; ++i, ++row, taps += 36)
      memcpy(taps, tile->filterTaps[c][i], WV_FILTER_TAPS);
  }
}

// What turns the components of a tile into its bands
static void set_bands(WaveletGpuTile *d, const wv_tile *tile) {
  GpuWaveletTile *t = d->arrays[WAVELET_GPU_TILES];
  int32_t *mix = d->arrays[WAVELET_GPU_MATRICES];
  int16_t *weights = d->arrays[WAVELET_GPU_WEIGHTS];
  uint8_t *maps = d->arrays[WAVELET_GPU_MAPS];
  const size_t taps = d->count[WAVELET_GPU_WEIGHTS];
  for (int k = 0; k < tile->bands; ++k) {
    t->mean[k] = (int32_t)((uint32_t)tile->mean[k] << wv_mean_shift(tile));
    for (int j = 0; j < tile->components; ++j)
      mix[8 * k + j] = tile->mix[j][k];
    for (size_t i = 0; i < taps; ++i)
      weights[8 * i + (size_t)k] = (int16_t)tile->refWeights[k][i];
  }
  t->pixelShift = wv_pixel_shift(tile);
  t->minPixel = tile->minPixel;
  t->maxPixel = tile->maxPixel;
  t->aligned = tile->aligned;
  if (!tile->aligned)
    return;
  const wv_heights h = wv_cloud_heights(tile);
  const size_t blocks = (size_t)h.rows * (size_t)h.cols;
  t->cloudHeight = (uint32_t)(d->count[WAVELET_GPU_MAPS] - blocks);
  memcpy(maps + t->cloudHeight, tile->cloudHeight, blocks);
  for (int k = 0; k < tile->bands; ++k)
    for (int axis = 0; axis < 2; ++axis) {
      const wv_passes passes = wv_shift_passes(tile->shift[k][axis], h.top);
      t->passes[k][axis] = passes.count;
      t->shift[k][axis] = passes.shift;
    }
}

static void set_refs(WaveletGpuTile *d, const wavelet_layout *layout, int group,
                     wavelet_area area, int window) {
  GpuWaveletTile *t = d->arrays[WAVELET_GPU_TILES];
  GpuWaveletRef *out = d->arrays[WAVELET_GPU_REFS];
  wv_ref from[WV_MAX_REFS];
  const int half = window / 2;
  t->refs = (uint32_t)d->count[WAVELET_GPU_REFS];
  t->window = t->refs == 0 ? 0 : (uint32_t)window;
  if (t->refs == 0)
    return;
  wavelet_refs(from, layout, group, NULL, area);
  for (size_t i = 0; i < t->refs; ++i) {
    const wv_ref *ref = &from[i];
    out[i] =
        (GpuWaveletRef){.plane = (uint32_t)((size_t)ref->plane *
                                            (size_t)layout->rows * ref->stride),
                        .stride = layout->cols,
                        .rows = ref->rows,
                        .cols = ref->cols,
                        .repeat = ref->repeat,
                        .top = -ref->offset[0],
                        .left = -ref->offset[1],
                        .ratio = ref->ratio,
                        .centerRow = ref->center[0] - 2 * half * ref->ratio,
                        .centerCol = ref->center[1] - 2 * half * ref->ratio,
                        .reduced = (uint32_t)d->reduced,
                        .reducedRows = area.rows + 2 * half,
                        .reducedCols = area.cols + 2 * half};
    d->reduced += (size_t)out[i].reducedRows * (size_t)out[i].reducedCols;
  }
}

// Turns the mask of a tile into a bit for each pixel of each band.
static int set_holes(WaveletGpuTile *d, const uint8_t *src, size_t size) {
  const GpuWaveletTile *t = d->arrays[WAVELET_GPU_TILES];
  uint8_t *out = d->arrays[WAVELET_GPU_HOLES];
  const size_t n = (size_t)t->bands * (size_t)t->rows * (size_t)t->cols;
  uint8_t *hole = calloc(div_up(n, 8), 8);
  if (hole == NULL)
    return WV_MEMORY;
  const int e = wv_mask_read(hole, t->bands, t->rows, t->cols, src, size);
  // The multiplication puts the lowest bits of eight bytes side by side in the
  // highest byte.
  for (size_t i = 0; i < n && e == WV_OK; i += 8)
    out[i / 8] =
        (uint8_t)(geozl_ld_le64(hole + i) * UINT64_C(0x0102040810204080) >> 56);
  free(hole);
  return e;
}

// ---- the strips of a tile

// Pairs of levels of a strip, a subband of one column takes a pair for a row
static size_t count_pairs(const GpuWaveletTile *t, int cols) {
  size_t n =
      (size_t)((t->paddedRows >> t->depths) * (((cols >> t->depths) + 1) / 2));
  for (int down = 1; down <= t->depths; ++down)
    n += 3 * (size_t)((t->paddedRows >> down) * (((cols >> down) + 1) / 2));
  return (size_t)t->components * n;
}

// Values of its low band
static size_t count_lows(const GpuWaveletTile *t, int cols) {
  return (size_t)(t->components * (t->paddedRows >> t->depths) *
                  (cols >> t->depths));
}

// Before the strips there is a word for each one, with its size and its lanes.
// Copies only the strips, so each one can begin at a word of out.
static int read_strips(WaveletGpuTile *d, uint32_t *out, const uint8_t *src,
                       size_t size) {
  static const uint32_t lanes[4] = {1, 4, 16, 32};
  const GpuWaveletTile *t = d->arrays[WAVELET_GPU_TILES];
  GpuWaveletStrip *strips = d->arrays[WAVELET_GPU_STRIPS];
  const size_t count = d->count[WAVELET_GPU_STRIPS];
  size_t at = 4 * count;
  if (size < at)
    return WV_CORRUPT;
  for (size_t i = 0; i < count; ++i) {
    const uint32_t word = geozl_ld_le32(src + 4 * i);
    const uint32_t bytes = word & 0x3fffffff;
    const int cols =
        wv_min(t->paddedCols - (int)i * WV_STRIP_COLS, WV_STRIP_COLS);
    strips[i] = (GpuWaveletStrip){.word = (uint32_t)(d->word + d->words),
                                  .bytes = bytes,
                                  .lanes = lanes[word >> 30],
                                  .components = (uint32_t)t->components,
                                  .rows = (uint32_t)t->paddedRows,
                                  .cols = (uint32_t)cols,
                                  .depths = (uint32_t)t->depths,
                                  .pair = (uint32_t)d->pairs,
                                  .low = (uint32_t)d->lows,
                                  .index = (uint32_t)i};
    if (bytes < 4 * strips[i].lanes || bytes > size - at)
      return WV_CORRUPT;
    const size_t words = div_up(bytes, 4);
    out[d->words + words - 1] = 0;
    memcpy(out + d->words, src + at, bytes);
    at += bytes;
    d->words += words;
    d->pairs += count_pairs(t, cols);
    d->lows += count_lows(t, cols);
  }
  return at == size ? WV_OK : WV_CORRUPT;
}

// ---- a tile

// The kernels sum in 32 bits or in floats, which is exact while the samples
// stay under 2^25. A pixel is 2^shift samples, so this keeps every band under
// 2^24. A component mixes up to eight bands and can still pass 2^25 a little,
// and nothing here checks the levels of the frame.
static int needs_wider_sums(const wv_tile *tile) {
  const int shift = wv_pixel_shift(tile);
  return shift > 0 && tile->maxPixel > (1 << 24) >> shift;
}

static void set_place(WaveletGpuTile *d, const wavelet_layout *layout,
                      const wavelet_grid *grid, wavelet_area area) {
  GpuWaveletTile *t = d->arrays[WAVELET_GPU_TILES];
  t->bands = grid->numPlanes;
  t->rows = area.rows;
  t->cols = area.cols;
  t->repeat = grid->repeat;
  t->top = area.row * grid->repeat - grid->offset[0];
  t->left = area.col * grid->repeat - grid->offset[1];
  t->tensorRows = layout->rows;
  t->tensorCols = layout->cols;
  for (int k = 0; k < grid->numPlanes; ++k)
    t->plane[k] = (uint32_t)(grid->planes[k] * (size_t)layout->rows *
                             (size_t)layout->cols);
  t->holes = d->count[WAVELET_GPU_HOLES] != 0 ? 0 : NONE;
}

static int read_coded(WaveletGpuTile *d, const wavelet_layout *layout,
                      const TileSource *from, wavelet_area area,
                      uint32_t *out) {
  const wavelet_grid *grid = &layout->grid[from->group];
  const uint8_t *src = from->payload;
  wv_tile tile;
  size_t pos;
  if (wv_tile_header_read(&tile, grid->numPlanes, area.rows, area.cols,
                          wavelet_count_refs(layout, from->group), src,
                          from->sizeWord, &pos) != WV_OK ||
      needs_wider_sums(&tile))
    return WV_CORRUPT;
  count_arrays(d, &tile);
  if (allocate_arrays(d) != WV_OK)
    return WV_MEMORY;
  set_place(d, layout, grid, area);
  set_components(d, &tile);
  set_filters(d, &tile);
  set_bands(d, &tile);
  set_refs(d, layout, from->group, area, tile.window);
  if (tile.maskBytes > 0 && set_holes(d, src + pos, tile.maskBytes) != WV_OK)
    return WV_CORRUPT;
  pos += tile.maskBytes;
  return read_strips(d, out, src + pos, from->sizeWord - pos);
}

static int read_tile(WaveletGpuTile *d, const wavelet_layout *layout,
                     const TileSource *from, uint32_t *out) {
  const wavelet_grid *grid = &layout->grid[from->group];
  const wavelet_area area = wavelet_tile_area(grid, from->index);
  const size_t size = from->sizeWord & ~WAVELET_STORED_FLAG;
  d->count[WAVELET_GPU_TILES] = 1;
  if (size != 0 && size == from->sizeWord)
    return read_coded(d, layout, from, area, out + d->word);
  if (size != (from->sizeWord == 0 ? 0 : wavelet_stored_size(grid, area)))
    return WV_CORRUPT;
  if (allocate_arrays(d) != WV_OK)
    return WV_MEMORY;
  set_place(d, layout, grid, area);
  GpuWaveletTile *t = d->arrays[WAVELET_GPU_TILES];
  t->kind = size == 0 ? WAVELET_GPU_EMPTY : WAVELET_GPU_STORED;
  t->stored = (uint32_t)(2 * d->word);
  d->words = div_up(size, 4);
  memcpy(out + d->word, from->payload, size);
  return WV_OK;
}

// ---- a frame

// Tiles that some threads share
typedef struct {
  const wavelet_layout *layout;
  const TileSource *sources;
  const WaveletGpuFrame *frame;
  uint32_t *out;
  atomic_size_t next;
  atomic_int failed;
} TileQueue;

static void *read_tiles(void *opaque) {
  TileQueue *q = opaque;
  size_t i;
  while (!atomic_load(&q->failed) &&
         (i = atomic_fetch_add(&q->next, 1)) < q->frame->count)
    if (read_tile(&q->frame->tiles[i], q->layout, &q->sources[i], q->out) !=
        WV_OK)
      atomic_store(&q->failed, 1);
  return NULL;
}

// A thread that does not start leaves its share to the others.
static int run_threads(TileQueue *q, size_t threads) {
  pthread_t helpers[64];
  size_t started = 0;
  while (started + 1 < threads && started + 1 < q->frame->count &&
         started < 64 &&
         pthread_create(&helpers[started], NULL, read_tiles, q) == 0)
    ++started;
  read_tiles(q);
  while (started > 0)
    pthread_join(helpers[--started], NULL);
  return atomic_load(&q->failed);
}

// Finds the tiles of a frame, whose groups begin at starts in the payload.
static void list_tiles(WaveletGpuTile *d, TileSource *out,
                       const wavelet_layout *layout, const size_t starts[],
                       const uint8_t *payload) {
  int generation[WAVELET_MAX_GROUPS] = {0};
  for (int g = 0; g < layout->numGroups; ++g) {
    const int tiles = layout->grid[g].tileRows * layout->grid[g].tileCols;
    const uint8_t *words = payload + starts[g];
    size_t at = starts[g] + 4 * (size_t)tiles;
    for (int k = 0; k < g; ++k)
      if (wavelet_predicts(layout, k, g))
        generation[g] = wv_max(generation[g], generation[k] + 1);
    for (int k = 0; k < tiles; ++k, ++d, ++out) {
      *out = (TileSource){payload + at, geozl_ld_le32(words + 4 * (size_t)k), g,
                          k};
      d->generation = generation[g];
      // The sizes are all at the front of the payload. Here it is as if each
      // stood right before its tile, and the tile begins in its place. The
      // sizes of the strips are not copied either, so there is room to begin
      // each strip at a multiple of four bytes.
      d->word = (at - 4 * (size_t)(tiles - k)) / 4;
      at += out->sizeWord & ~WAVELET_STORED_FLAG;
    }
  }
}

int wavelet_gpu_frame_read(WaveletGpuFrame *frame, const wavelet_layout *layout,
                           const uint8_t *payload, size_t size, uint32_t *out,
                           size_t threads) {
  size_t starts[WAVELET_MAX_GROUPS], count = 0;
  *frame = (WaveletGpuFrame){0};
  if (wavelet_find_tiles(starts, layout, payload, size) != 0)
    return 1;
  for (int g = 0; g < layout->numGroups; ++g)
    count +=
        (size_t)layout->grid[g].tileRows * (size_t)layout->grid[g].tileCols;
  if (count > WAVELET_GPU_MAX_TILES)
    return 1;
  TileSource *sources = calloc(count, sizeof(*sources));
  frame->tiles = calloc(count, sizeof(*frame->tiles));
  int failed = sources == NULL || frame->tiles == NULL;
  if (!failed) {
    TileQueue queue = {
        .layout = layout, .sources = sources, .frame = frame, .out = out};
    frame->count = count;
    list_tiles(frame->tiles, sources, layout, starts, payload);
    failed = run_threads(&queue, threads);
  }
  free(sources);
  if (failed)
    wavelet_gpu_frame_free(frame);
  return failed;
}

void wavelet_gpu_frame_free(WaveletGpuFrame *frame) {
  for (size_t i = 0; i < frame->count; ++i)
    free(frame->tiles[i].arrays[WAVELET_GPU_TILES]);
  free(frame->tiles);
  *frame = (WaveletGpuFrame){0};
}
