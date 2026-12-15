// Reads damaged wavelet frames for the GPU and plans batches of them. The
// kernels trust the offsets of a plan, so all of them have to stay inside their
// arrays. No kernel runs here. The input is two bytes of settings and then the
// header and the payload of each frame, with their sizes in one byte and in
// two.

#include "fuzzer.h"

#include "codecs/wavelet/gpu/wavelet_plan.h"

#include "codecs/wavelet/decode/synth.h"
#include "codecs/wavelet/decode_wavelet_kernel.h"
#include "common/endian.h"
#include "runtime/runtime.h" // GEOZL_GPU_MAX_KERNELS

#include <stdlib.h>
#include <string.h>

#define MAX_FRAMES 4
#define MAX_SAMPLES ((size_t)1 << 31) // of a batch
#define MAX_DECODED ((size_t)1 << 17) // of a frame that the CPU also reads
#define NONE WAVELET_GPU_NONE

typedef struct {
  const uint8_t *header, *payload;
  size_t headerSize, payloadSize;
  wavelet_layout layout;
  WaveletGpuFrame gpu;
  size_t samples;
  size_t written[WAVELET_MAX_PLANES]; // the last step that writes a plane
} Frame;

typedef struct {
  void *memory;
  int fails;
} Tracker;

// A piece of memory that nothing else has
typedef struct {
  size_t begin, end;
} Piece;

static void check(int condition) {
  if (!condition)
    abort();
}

static void inside(size_t first, size_t count, size_t all) {
  check(first <= all && count <= all - first);
}

static size_t div_up(size_t n, size_t part) { return (n + part - 1) / part; }

// The memory of a plan comes in one piece.
static void *track(void *context, size_t bytes) {
  Tracker *t = context;
  check(t->memory == NULL);
  return t->fails ? NULL : (t->memory = malloc(bytes));
}

// Without slack, so that ASan sees a read past the end
static uint8_t *copy(const uint8_t **data, size_t *left, size_t *size) {
  *size = *size < *left ? *size : *left;
  uint8_t *out = malloc(*size + (*size == 0));
  check(out != NULL);
  memcpy(out, *data, *size);
  *data += *size;
  *left -= *size;
  return out;
}

static int compare_pieces(const void *a, const void *b) {
  const Piece *p = a, *q = b;
  return (p->begin > q->begin) - (p->begin < q->begin);
}

static void check_disjoint(Piece *pieces, size_t count, size_t all) {
  qsort(pieces, count, sizeof(*pieces), compare_pieces);
  for (size_t i = 0; i < count; ++i) {
    check(pieces[i].begin <= pieces[i].end && pieces[i].end <= all);
    check(i == 0 || pieces[i - 1].end <= pieces[i].begin);
  }
}

// ---- frames

// Whether a frame has a tile that is left to the CPU because its samples may
// pass 2^24
static int needs_wider_sums(const Frame *f) {
  const wavelet_layout *layout = &f->layout;
  size_t at[WAVELET_MAX_GROUPS], used;
  check(wavelet_find_tiles(at, layout, f->payload, f->payloadSize) == 0);
  for (int g = 0; g < layout->numGroups; ++g) {
    const int tiles = layout->grid[g].tileRows * layout->grid[g].tileCols;
    const uint8_t *words = f->payload + at[g], *src = words + 4 * tiles;
    for (int i = 0; i < tiles; ++i) {
      const uint32_t sizeWord = geozl_ld_le32(words + 4 * i);
      const wavelet_area area = wavelet_tile_area(&layout->grid[g], i);
      wv_tile tile;
      if (sizeWord != 0 && (sizeWord & WAVELET_STORED_FLAG) == 0) {
        check(wv_tile_header_read(&tile, layout->grid[g].numPlanes, area.rows,
                                  area.cols, wavelet_count_refs(layout, g), src,
                                  sizeWord, &used) == WV_OK);
        if (wv_pixel_shift(&tile) > 0 &&
            tile.maxPixel > (1 << 24) >> wv_pixel_shift(&tile))
          return 1;
      }
      src += sizeWord & ~WAVELET_STORED_FLAG;
    }
  }
  return 0;
}

static int cpu_reads(const Frame *f) {
  size_t shape[3], room;
  if (wavelet_open(shape, &room, f->header, f->headerSize, f->payload,
                   f->payloadSize) != 0)
    return 0;
  uint16_t *out = malloc(f->samples * sizeof(*out));
  void *scratch = malloc(room);
  check(out != NULL && scratch != NULL);
  const int e = wavelet_decode(out, f->header, f->headerSize, f->payload,
                               f->payloadSize, UINT32_MAX, scratch);
  free(scratch);
  free(out);
  return e == 0;
}

// Reads a frame the way capture does. The tiles are copied to a buffer without
// slack too.
static int read_frame(Frame *f, size_t threads) {
  if (wavelet_layout_read(&f->layout, f->header, f->headerSize) != 0)
    return 1;
  f->samples = (size_t)f->layout.planes * (size_t)f->layout.rows *
               (size_t)f->layout.cols;
  uint32_t *out = malloc(f->payloadSize + (f->payloadSize == 0));
  check(out != NULL);
  const int refused = wavelet_gpu_frame_read(&f->gpu, &f->layout, f->payload,
                                             f->payloadSize, out, threads);
  free(out);
  if (refused && f->samples <= MAX_DECODED)
    check(!cpu_reads(f) || needs_wider_sums(f));
  return refused;
}

// ---- rounds

static Frame *frame_of(Frame frames[], size_t count, uint32_t plane,
                       size_t *k) {
  for (size_t i = 0; i < count; ++i) {
    Frame *f = &frames[i];
    const size_t area = (size_t)f->layout.rows * (size_t)f->layout.cols;
    if (plane < f->gpu.outputBase || plane - f->gpu.outputBase >= f->samples)
      continue;
    check((plane - f->gpu.outputBase) % area == 0);
    *k = (plane - f->gpu.outputBase) / area;
    return f;
  }
  abort();
}

// A piece of the payload that is in the slot of its frame
static Piece payload_piece(const WaveletGpuRound *r, const Frame *f,
                           size_t offset, size_t bytes) {
  const size_t begin = r->payload + offset;
  check(begin >= f->gpu.payloadOffset);
  inside(offset, bytes, r->payloadBytes);
  inside(begin - f->gpu.payloadOffset, bytes, f->payloadSize);
  return (Piece){begin, begin + bytes};
}

// The arrays of a round the way a kernel sees them, all from the same place
static const void *arrays_of(const WaveletGpuPlan *plan,
                             const WaveletGpuRound *r) {
  return plan->memory + r->memory;
}

// Every tile begins where the one before it ends. at says where that is in each
// array, and leaves with the end of this one.
static void check_tile(const WaveletGpuPlan *plan, const WaveletGpuRound *r,
                       const GpuWaveletTile *t, size_t at[WAVELET_GPU_ARRAYS],
                       Frame frames[], size_t frameCount) {
  const size_t pixels = (size_t)t->rows * (size_t)t->cols;
  const size_t area = (size_t)t->paddedRows * (size_t)t->paddedCols;
  size_t k;
  check(t->bands > 0 && t->bands <= 8 && pixels > 0 && t->rows <= 512 &&
        t->cols <= 512);
  for (int b = 0; b < t->bands; ++b) {
    const Frame *f = frame_of(frames, frameCount, t->plane[b], &k);
    check(t->tensorRows == f->layout.rows && t->tensorCols == f->layout.cols);
  }
  if (t->holes != NONE) {
    check(t->holes == at[WAVELET_GPU_HOLES]);
    at[WAVELET_GPU_HOLES] += div_up((size_t)t->bands * pixels, 32);
  }
  if (t->kind != WAVELET_GPU_CODED)
    return;
  check(t->components > 0 && t->components <= t->bands &&
        t->paddedRows >= t->rows && t->paddedCols >= t->cols);
  check(t->depths > 0 && t->depths < 8 && t->paddedRows % 64 == 0 &&
        t->paddedCols % 64 == 0);
  check(t->coefs >= (size_t)t->bands * area);
  inside(t->coefs, (size_t)t->components * area, r->samples);
  for (int depth = 1; depth <= t->depths; ++depth)
    inside(t->depthStart[depth], (size_t)t->components * (area >> 2 * depth),
           r->samples);
  check(t->mix == at[WAVELET_GPU_MATRICES]);
  at[WAVELET_GPU_MATRICES] += 16;
  if (t->classMix != NONE) {
    check(t->classMix == at[WAVELET_GPU_MATRICES]);
    check(t->classMap == at[WAVELET_GPU_MAPS]);
    at[WAVELET_GPU_MATRICES] += 32 * (size_t)t->classes;
    at[WAVELET_GPU_MAPS] += area / 256;
  }
  if (t->aligned) {
    check(t->cloudHeight == at[WAVELET_GPU_MAPS]);
    at[WAVELET_GPU_MAPS] += area / 4096;
  }
  check(t->ownTaps == at[WAVELET_GPU_TAPS]);
  for (int c = 0; c < t->components; ++c) {
    const uint32_t own = t->ownFilter[c];
    if (own == 0)
      continue;
    check(t->ownTaps + 9 * (size_t)(own >> 20) == at[WAVELET_GPU_TAPS]);
    at[WAVELET_GPU_TAPS] += 9 * (size_t)(own & 15);
    for (uint32_t i = 0; i < (own >> 4 & 15); ++i)
      check((own >> (8 + 4 * i) & 15) < (uint32_t)t->components);
  }
  check(t->refWeights == at[WAVELET_GPU_WEIGHTS]);
  at[WAVELET_GPU_WEIGHTS] += (size_t)t->refs * t->window * t->window;
  const size_t border = t->window / 2 * 2;
  const size_t each = ((size_t)t->rows + border) * ((size_t)t->cols + border);
  const GpuWaveletRef *refs = arrays_of(plan, r);
  inside(t->reduced, t->refs * each, r->reduced);
  check(t->firstRef == at[WAVELET_GPU_REFS]);
  at[WAVELET_GPU_REFS] += t->refs;
  for (size_t i = 0; i < t->refs; ++i) {
    const GpuWaveletRef *ref = &refs[t->firstRef + i];
    check(ref->repeat > 0 && ref->rows > 0 && ref->cols > 0 &&
          ref->reduced == t->reduced + i * each);
    check((size_t)ref->reducedRows * (size_t)ref->reducedCols == each);
  }
}

static int compare_pairs(const void *a, const void *b) {
  const uint32_t p = ((const GpuWaveletStrip *)a)->pair;
  const uint32_t q = ((const GpuWaveletStrip *)b)->pair;
  return (p > q) - (p < q);
}

// The strips of a round, and the payload that its tiles have
static void check_payload(const WaveletGpuPlan *plan, const WaveletGpuRound *r,
                          Frame frames[], size_t frameCount) {
  const size_t count = r->count[WAVELET_GPU_STRIPS];
  const size_t tileCount = r->count[WAVELET_GPU_TILES];
  const GpuWaveletTile *tiles = arrays_of(plan, r);
  const GpuWaveletStrip *all = arrays_of(plan, r);
  const uint32_t *status = (const uint32_t *)(plan->memory + r->status);
  GpuWaveletStrip *strips = malloc(count * sizeof(*strips) + 1);
  Piece *pieces = malloc((count + tileCount) * sizeof(*pieces));
  size_t pair = 0, low = 0, n = 0, k;
  check(strips != NULL && pieces != NULL && status[0] == count);
  memcpy(strips, all + r->arrays[WAVELET_GPU_STRIPS], count * sizeof(*strips));
  for (size_t i = 0; i < count; ++i) {
    const GpuWaveletStrip *s = &strips[i];
    const uint32_t id = status[1 + count + i];
    check(s->tile < tileCount && status[1 + i] == 0);
    check(id > 0 && id <= frameCount);
    const GpuWaveletTile *t = &tiles[s->tile];
    check(t->kind == WAVELET_GPU_CODED);
    check(&frames[id - 1] == frame_of(frames, frameCount, t->plane[0], &k));
    check(s->components == (uint32_t)t->components &&
          s->depths == (uint32_t)t->depths &&
          s->rows == (uint32_t)t->paddedRows && s->cols > 0 && s->cols <= 128 &&
          128 * s->index + s->cols <= (uint32_t)t->paddedCols);
    check(s->bytes >= 4 * s->lanes && s->parts > 0);
    pieces[n++] = payload_piece(r, &frames[id - 1], 4 * (size_t)s->word,
                                4 * div_up(s->bytes, 4));
  }
  for (size_t i = 0; i < tileCount; ++i)
    if (tiles[i].kind == WAVELET_GPU_STORED)
      pieces[n++] = payload_piece(
          r, frame_of(frames, frameCount, tiles[i].plane[0], &k),
          2 * (size_t)tiles[i].stored,
          2 * (size_t)(tiles[i].bands * tiles[i].rows * tiles[i].cols));
  check_disjoint(pieces, n, SIZE_MAX);
  qsort(strips, count, sizeof(*strips), compare_pairs);
  for (size_t i = 0; i < count; ++i) {
    const GpuWaveletStrip *s = &strips[i];
    check(s->pair == pair && s->low == low);
    low +=
        (size_t)s->components * (s->rows >> s->depths) * (s->cols >> s->depths);
    for (uint32_t b = 0; b <= 3 * s->depths; ++b) {
      const uint32_t halvings = b == 0 ? s->depths : (b + 2) / 3;
      pair += (size_t)s->components * (s->rows >> halvings) *
              (((s->cols >> halvings) + 1) / 2);
    }
  }
  check(pair == r->pairs && low == r->lows);
  free(pieces);
  free(strips);
}

// ---- jobs

// The bits of a job are those that wavelet_plan.h gives.
static void check_job(const WaveletGpuPlan *plan, const WaveletGpuStep *s,
                      int kernel, uint32_t job) {
  const WaveletGpuRound *r = &plan->rounds[s->round];
  const GpuWaveletTile *tiles = arrays_of(plan, r);
  const GpuWaveletRef *refs = arrays_of(plan, r);
  const uint32_t tile = job & 65535, plane = job >> 16 & 15;
  const size_t part = job >> 20 & 2047;
  check(tile < r->count[WAVELET_GPU_TILES]);
  const GpuWaveletTile *t = &tiles[tile];
  const size_t paddedCols = (size_t)t->paddedCols;
  check((job >> 31 != 0) == s->holes && (!s->holes || t->holes != NONE));
  if (kernel < WAVELET_GPU_REDUCE) {
    check(t->kind == WAVELET_GPU_CODED && plane < (uint32_t)t->components);
    check(128 * part < paddedCols);
    return;
  }
  if (kernel == WAVELET_GPU_REDUCE) {
    const GpuWaveletRef *ref = &refs[t->firstRef + plane];
    check(plane < t->refs && part * WAVELET_GPU_PART <
                                 (size_t)(ref->reducedRows * ref->reducedCols));
    return;
  }
  check(plane < (uint32_t)t->bands);
  if (kernel == WAVELET_GPU_MIX)
    check(t->kind == WAVELET_GPU_CODED && plane == 0 &&
          part * WAVELET_GPU_PART < (size_t)t->paddedRows * paddedCols);
  else if (kernel == WAVELET_GPU_STORE)
    check(part * WAVELET_GPU_PART < (size_t)t->rows * (size_t)t->cols &&
          (t->kind != WAVELET_GPU_STORED || s->payload));
  else if (kernel == WAVELET_GPU_ALIGN_COLS)
    check(128 * part < paddedCols);
  else
    check(64 * part < (size_t)t->paddedRows);
}

// Notes which planes a step writes and, on the second pass, checks its jobs.
// made has the step that made the components of each tile of the plan, and
// last is the last one that made any.
static void check_step(const WaveletGpuPlan *plan, size_t number,
                       Frame frames[], size_t frameCount, size_t made[],
                       size_t *last, int writes) {
  const WaveletGpuStep *s = &plan->steps[number];
  const WaveletGpuRound *r = &plan->rounds[s->round];
  const GpuWaveletTile *tiles = arrays_of(plan, r);
  const GpuWaveletStrip *strips = arrays_of(plan, r);
  const GpuWaveletRef *refs = arrays_of(plan, r);
  const uint32_t *jobs = (const uint32_t *)(plan->memory + s->jobs);
  size_t at = WAVELET_GPU_KERNELS, dispatches = s->turns, k;
  check(jobs[WAVELET_GPU_UNPACK] == r->arrays[WAVELET_GPU_STRIPS]);
  if (s->groups[WAVELET_GPU_DEQUANTIZE] != 0) {
    inside(jobs[WAVELET_GPU_DEQUANTIZE] - r->arrays[WAVELET_GPU_STRIPS],
           s->groups[WAVELET_GPU_DEQUANTIZE], r->count[WAVELET_GPU_STRIPS]);
    *last = number;
    for (size_t i = 0; i < s->groups[WAVELET_GPU_DEQUANTIZE]; ++i)
      made[r->firstTile + strips[jobs[WAVELET_GPU_DEQUANTIZE] + i].tile] =
          number;
    ++dispatches;
  }
  for (int kernel = WAVELET_GPU_SYNTH_COARSE; kernel < WAVELET_GPU_KERNELS;
       ++kernel) {
    check(jobs[kernel] == at);
    dispatches += s->groups[kernel] != 0;
    for (size_t i = 0; i < s->groups[kernel]; ++i, ++at) {
      const uint32_t job = jobs[at];
      const GpuWaveletTile *t = &tiles[job & 65535];
      if (!writes) {
        check_job(plan, s, kernel, job);
        if (kernel == WAVELET_GPU_REDUCE) // what predicts others is there
          check(frame_of(frames, frameCount,
                         refs[t->firstRef + (job >> 16 & 15)].plane, &k)
                    ->written[k] < number);
        else if (!s->holes && t->kind == WAVELET_GPU_CODED)
          check(made[r->firstTile + (job & 65535)] == *last);
      } else if (kernel >= WAVELET_GPU_MIX && !s->holes) {
        for (int b = 0; b < t->bands; ++b) {
          Frame *f = frame_of(frames, frameCount, t->plane[b], &k);
          f->written[k] = number;
        }
      }
    }
  }
  check(at == s->jobCount);
  check(dispatches > 0 && dispatches <= GEOZL_GPU_MAX_KERNELS);
}

// ---- the plan

// No two arrays of a plan share memory. The pieces that the device binds begin
// where it can, and the arrays of a round have room for one more tile.
static void check_memory(const WaveletGpuPlan *plan) {
  const size_t most = 2 * plan->roundCount + plan->stepCount;
  Piece *pieces = malloc(most * sizeof(*pieces));
  size_t n = 0;
  check(pieces != NULL);
  for (size_t i = 0; i < plan->roundCount; ++i) {
    const WaveletGpuRound *r = &plan->rounds[i];
    size_t end = 0;
    for (int k = 0; k < WAVELET_GPU_ARRAYS; ++k) {
      check(r->arrays[k] * wavelet_gpu_widths[k] >= end);
      end = (r->arrays[k] + r->count[k]) * wavelet_gpu_widths[k];
    }
    check(end <= r->bytes);
    pieces[n++] =
        (Piece){r->memory, r->memory + r->bytes + sizeof(GpuWaveletTile)};
    pieces[n++] = (Piece){
        r->status, r->status + 4 * (1 + 2 * r->count[WAVELET_GPU_STRIPS])};
    check(r->payload % GEOZL_GPU_STAGING_ALIGNMENT == 0);
  }
  for (size_t i = 0; i < plan->stepCount; ++i)
    pieces[n++] = (Piece){plan->steps[i].jobs,
                          plan->steps[i].jobs + 4 * plan->steps[i].jobCount};
  for (size_t i = 0; i < n; ++i)
    check(pieces[i].begin % GEOZL_GPU_STAGING_ALIGNMENT == 0);
  check_disjoint(pieces, n, plan->bytes);
  free(pieces);
}

static void check_plan(const WaveletGpuPlan *plan, size_t limit, Frame frames[],
                       size_t frameCount) {
  size_t tiles = 0, turns = 0, last = SIZE_MAX, left;
  int holes = 0;
  check_memory(plan);
  for (size_t i = 0; i < frameCount; ++i)
    tiles += frames[i].gpu.count;
  left = tiles;
  for (size_t i = 0; i < plan->roundCount; ++i) {
    const WaveletGpuRound *r = &plan->rounds[i];
    const GpuWaveletTile *t = arrays_of(plan, r);
    size_t at[WAVELET_GPU_ARRAYS];
    memcpy(at, r->arrays, sizeof(at));
    check(r->firstTile == tiles - left && r->count[WAVELET_GPU_TILES] <= left);
    check(r->count[WAVELET_GPU_TILES] == 1 ||
          6 * r->pairs + 4 * r->lows <= limit);
    left -= r->count[WAVELET_GPU_TILES];
    for (size_t k = 0; k < r->count[WAVELET_GPU_TILES]; ++k)
      check_tile(plan, r, &t[k], at, frames, frameCount);
    for (int k = WAVELET_GPU_MATRICES; k < WAVELET_GPU_ARRAYS; ++k)
      check(at[k] == r->arrays[k] + r->count[k]);
    check_payload(plan, r, frames, frameCount);
  }
  check(left == 0);
  size_t *made = calloc(tiles, sizeof(*made));
  check(made != NULL);
  for (size_t s = 0; s < plan->stepCount; ++s)
    check_step(plan, s, frames, frameCount, made, &last, 1);
  for (size_t s = 0; s < plan->stepCount; ++s) {
    const WaveletGpuStep *step = &plan->steps[s];
    check_step(plan, s, frames, frameCount, made, &last, 0);
    // The strips of a round are read to their end before its levels are used,
    // and the pixels without data go last.
    if (s == 0 || step->round != plan->steps[s - 1].round)
      turns = 0;
    turns += step->turns;
    if (step->synth && step->groups[WAVELET_GPU_DEQUANTIZE] != 0)
      check(turns == plan->rounds[step->round].turns);
    check(step->holes || !holes);
    holes |= step->holes;
  }
  free(made);
}

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
  static const size_t room[4] = {1, (size_t)1 << 16, (size_t)1 << 20,
                                 (size_t)1 << 29};
  static const WaveletGpuLimits wide = {(size_t)1 << 29, (size_t)1 << 29, 32};
  Frame frames[MAX_FRAMES];
  WaveletGpuFrame batch[MAX_FRAMES];
  WaveletGpuPlan plan;
  size_t count = 0, samples = 0, payload = 0;
  if (size < 2)
    return 0;
  const unsigned flags = data[0], more = data[1];
  const WaveletGpuLimits limits = {room[flags & 3], room[flags >> 2 & 3],
                                   1u << (more & 7)};
  const size_t threads = (flags >> 4 & 3) + 1;
  data += 2;
  size -= 2;

  for (int i = 0; i < MAX_FRAMES && size >= 3; ++i) {
    Frame *f = &frames[count];
    size_t headerSize = data[0], payloadSize = geozl_ld_le16(data + 1);
    data += 3;
    size -= 3;
    memset(f, 0, sizeof(*f));
    f->header = copy(&data, &size, &headerSize);
    f->payload = copy(&data, &size, &payloadSize);
    f->headerSize = headerSize;
    f->payloadSize = payloadSize;
    if (read_frame(f, threads) != 0 || f->samples > MAX_SAMPLES - samples) {
      wavelet_gpu_frame_free(&f->gpu);
      free((void *)(uintptr_t)f->header);
      free((void *)(uintptr_t)f->payload);
      continue;
    }
    f->gpu.payloadOffset = payload;
    f->gpu.outputBase = samples;
    f->gpu.id = (uint32_t)count + 1;
    payload += div_up(payloadSize, 16) * 16;
    samples += f->samples;
    batch[count++] = f->gpu;
  }

  for (size_t i = 0; i < count; ++i) {
    // A frame alone, which goes in one round
    Frame alone = frames[i];
    alone.gpu.payloadOffset = alone.gpu.outputBase = 0;
    alone.gpu.id = 1;
    check(wavelet_gpu_plan_build(&plan, &alone.gpu, 1, &wide, NULL) == 0);
    check_plan(&plan, wide.levels, &alone, 1);
    wavelet_gpu_plan_free(&plan);
  }
  if (count > 0) {
    Tracker tracker = {.fails = more >> 3 == 1};
    const GeozlGpuHostAlloc alloc = {track, &tracker};
    const int tracked = (flags & 64) != 0;
    const int failed = wavelet_gpu_plan_build(&plan, batch, count, &limits,
                                              tracked ? &alloc : NULL);
    check(failed == (tracked && tracker.fails));
    if (!failed)
      check_plan(&plan, limits.levels, frames, count);
    wavelet_gpu_plan_free(&plan);
    free(tracker.memory);
  }
  for (size_t i = 0; i < count; ++i) {
    wavelet_gpu_frame_free(&frames[i].gpu);
    free((void *)(uintptr_t)frames[i].header);
    free((void *)(uintptr_t)frames[i].payload);
  }
  return 0;
}
