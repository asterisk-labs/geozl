// Decides which tiles share the device and in which order they run, and writes
// their arrays and the jobs of every kernel in one piece of memory.

#include "wavelet_plan.h"

#include "runtime/runtime.h" // GEOZL_GPU_MAX_KERNELS

#include "codecs/wavelet/layout.h"

#include <stdlib.h>
#include <string.h>

#define NONE WAVELET_GPU_NONE
#define PART WAVELET_GPU_PART

// A tile in its round. first says at which element its part of each array
// begins, and pairs, lows, samples and reduced say it for those that the
// kernels fill.
typedef struct {
  const WaveletGpuTile *tile;
  const WaveletGpuFrame *frame;
  size_t first[WAVELET_GPU_ARRAYS];
  size_t pairs, lows, samples, reduced;
} PlacedTile;

static size_t div_up(size_t n, size_t part) { return (n + part - 1) / part; }

static const GpuWaveletTile *tile_of(const PlacedTile *p) {
  return p->tile->arrays[WAVELET_GPU_TILES];
}

// ---- jobs

// What a kernel does for a tile, so many parts of each plane with a bit in
// planes. A plane is a component, a band or, for reduce, a reference.
typedef struct {
  uint32_t planes;
  size_t parts;
} JobSet;

static uint32_t low_bits(int n) { return (UINT32_C(1) << n) - 1; }

// From the levels of a tile to its components
static JobSet synth_jobs(const GpuWaveletTile *t, int kernel) {
  const int depth = wv_max(WAVELET_GPU_SYNTH_0 - kernel, 0);
  if (t->kind != WAVELET_GPU_CODED || depth >= t->depths)
    return (JobSet){0};
  return (JobSet){kernel == WAVELET_GPU_FILTER_OWN ? t->filtered[0]
                                                   : low_bits(t->components),
                  div_up((size_t)(t->paddedCols >> depth), WV_STRIP_COLS)};
}

// From there to the output
static JobSet band_jobs(const GpuWaveletTile *t, int kernel) {
  const int coded = t->kind == WAVELET_GPU_CODED;
  const int axis = kernel == WAVELET_GPU_ALIGN_ROWS;
  const size_t border = t->window / 2 * 2;
  const size_t rows = (size_t)t->rows, cols = (size_t)t->cols;
  const size_t paddedRows = (size_t)t->paddedRows;
  const size_t paddedCols = (size_t)t->paddedCols;
  uint32_t shifted = 0;
  switch (kernel) {
  case WAVELET_GPU_REDUCE:
    return (JobSet){low_bits((int)t->refs),
                    div_up((rows + border) * (cols + border), PART)};
  case WAVELET_GPU_MIX:
    return (JobSet){
        (uint32_t)coded,
        div_up((t->aligned ? paddedRows : rows) * paddedCols, PART)};
  case WAVELET_GPU_STORE: // what mix does not write
    return (JobSet){coded && !t->aligned ? 0 : low_bits(t->bands),
                    div_up(rows * cols, PART)};
  default:
    for (int b = 0; b < t->bands; ++b)
      shifted |= (uint32_t)(t->passes[b][axis] != 0) << b;
    return (JobSet){shifted, axis ? paddedRows / 64 : div_up(paddedCols, 128)};
  }
}

static JobSet jobs_of(const WaveletGpuStep *s, const PlacedTile *p,
                      int kernel) {
  const GpuWaveletTile *t = tile_of(p);
  const JobSet none = {0};
  if (kernel < WAVELET_GPU_SYNTH_COARSE) // they take strips
    return none;
  if (s->holes) {
    const size_t pixels = (size_t)t->rows * (size_t)t->cols;
    return kernel == WAVELET_GPU_STORE && t->holes != NONE
               ? (JobSet){low_bits(t->bands), div_up(pixels, PART)}
               : none;
  }
  if (kernel <= WAVELET_GPU_FILTER_OWN)
    return s->synth ? synth_jobs(t, kernel) : none;
  return p->tile->generation == s->generation ? band_jobs(t, kernel) : none;
}

static size_t count_jobs(JobSet jobs) {
  size_t n = 0;
  for (; jobs.planes != 0; jobs.planes &= jobs.planes - 1)
    n += jobs.parts;
  return n;
}

static void write_jobs(const WaveletGpuPlan *plan, const WaveletGpuStep *s,
                       const PlacedTile *tiles) {
  uint32_t *out = (uint32_t *)(void *)(plan->memory + s->jobs);
  uint32_t at = WAVELET_GPU_KERNELS;
  for (int k = 0; k < WAVELET_GPU_KERNELS; ++k) {
    out[k] = at;
    for (size_t i = 0; i < s->tileCount; ++i) {
      const PlacedTile *p = &tiles[s->firstTile + i];
      const JobSet jobs = jobs_of(s, p, k);
      const uint32_t tile =
          (uint32_t)p->first[WAVELET_GPU_TILES] | (uint32_t)s->holes << 31;
      for (uint32_t plane = 0; jobs.planes >> plane != 0; ++plane)
        for (uint32_t part = 0;
             (jobs.planes >> plane & 1) != 0 && part < jobs.parts; ++part)
          out[at++] = tile | plane << 16 | part << 20;
    }
  }
  out[WAVELET_GPU_UNPACK] =
      (uint32_t)plan->rounds[s->round].arrays[WAVELET_GPU_STRIPS];
  out[WAVELET_GPU_DEQUANTIZE] =
      (uint32_t)tiles[s->firstTile].first[WAVELET_GPU_STRIPS];
}

// ---- rounds and steps

static size_t take_memory(WaveletGpuPlan *plan, size_t bytes) {
  const size_t at = plan->bytes;
  plan->bytes +=
      div_up(bytes, GEOZL_GPU_STAGING_ALIGNMENT) * GEOZL_GPU_STAGING_ALIGNMENT;
  return at;
}

// Appends a copy of a step with its jobs counted, unless there is nothing to do
// in it.
static int add_step(WaveletGpuPlan *plan, WaveletGpuStep s,
                    const PlacedTile *tiles) {
  size_t groups = 0;
  s.jobCount = WAVELET_GPU_KERNELS;
  for (size_t i = 0; i < s.tileCount; ++i) {
    const PlacedTile *p = &tiles[s.firstTile + i];
    for (int k = 0; k < WAVELET_GPU_KERNELS; ++k) {
      const size_t jobs = count_jobs(jobs_of(&s, p, k));
      s.groups[k] += jobs;
      s.jobCount += jobs;
      if (k == WAVELET_GPU_STORE && jobs != 0)
        s.payload |= tile_of(p)->kind == WAVELET_GPU_STORED;
    }
    if (s.synth)
      s.groups[WAVELET_GPU_DEQUANTIZE] += p->tile->count[WAVELET_GPU_STRIPS];
  }
  for (int k = 0; k < WAVELET_GPU_KERNELS; ++k)
    groups += s.groups[k];
  if (groups == 0)
    return 0;
  WaveletGpuStep *steps =
      realloc(plan->steps, (plan->stepCount + 1) * sizeof(*steps));
  if (steps == NULL)
    return 1;
  s.jobs = take_memory(plan, s.jobCount * sizeof(uint32_t));
  plan->steps = steps;
  steps[plan->stepCount++] = s;
  return 0;
}

// Those that predict others first, and then as in the frames
static int compare_tiles(const void *a, const void *b) {
  const PlacedTile *p = a, *q = b;
  if (p->tile->generation != q->tile->generation)
    return p->tile->generation - q->tile->generation;
  if (p->frame != q->frame)
    return p->frame < q->frame ? -1 : 1;
  return (p->tile > q->tile) - (p->tile < q->tile);
}

// Finds how many tiles fit in the next round and which piece of the payload
// they have.
static size_t cut_round(WaveletGpuRound *r, const PlacedTile *tiles,
                        size_t count, const WaveletGpuLimits *limits) {
  const size_t begin = tiles[0].frame->payloadOffset + 4 * tiles[0].tile->word;
  size_t n = 0, end = begin, levels = 0;
  for (; n < count && n < WAVELET_GPU_MAX_TILES; ++n) {
    const WaveletGpuTile *t = tiles[n].tile;
    levels += 6 * t->pairs + 4 * t->lows;
    if (n > 0 && levels > limits->levels)
      break;
    end = tiles[n].frame->payloadOffset + 4 * (t->word + t->words);
  }
  r->payload =
      begin / GEOZL_GPU_STAGING_ALIGNMENT * GEOZL_GPU_STAGING_ALIGNMENT;
  r->payloadBytes = end - r->payload;
  return n;
}

// Gives the tiles of a round their part of its arrays.
static void place_tiles(WaveletGpuRound *r, PlacedTile *tiles, size_t count,
                        unsigned parts) {
  size_t next[WAVELET_GPU_ARRAYS];
  qsort(tiles, count, sizeof(*tiles), compare_tiles);
  for (size_t i = 0; i < count; ++i)
    for (int k = 0; k < WAVELET_GPU_ARRAYS; ++k)
      r->count[k] += tiles[i].tile->count[k];
  for (int k = 0; k < WAVELET_GPU_ARRAYS; ++k) {
    next[k] = r->arrays[k] = div_up(r->bytes, wavelet_gpu_widths[k]);
    r->bytes = (next[k] + r->count[k]) * wavelet_gpu_widths[k];
  }
  for (size_t i = 0; i < count; ++i) {
    PlacedTile *p = &tiles[i];
    const size_t turns = div_up(4 * (size_t)tile_of(p)->components, parts);
    r->turns = turns > r->turns ? turns : r->turns;
    for (int k = 0; k < WAVELET_GPU_ARRAYS; ++k) {
      p->first[k] = next[k];
      next[k] += p->tile->count[k];
    }
    p->pairs = r->pairs;
    p->lows = r->lows;
    r->pairs += p->tile->pairs;
    r->lows += p->tile->lows;
  }
}

// Places as many tiles of a round as fit with their samples, and returns how
// many they are.
static size_t fill_load(WaveletGpuRound *r, PlacedTile *tiles, size_t count,
                        size_t limit) {
  size_t n = 0, samples = 0, reduced = 0;
  for (; n < count; ++n) {
    const WaveletGpuTile *t = tiles[n].tile;
    if (n > 0 &&
        4 * (samples + t->samples) + 2 * (reduced + t->reduced) > limit)
      break;
    tiles[n].samples = samples;
    tiles[n].reduced = reduced;
    samples += t->samples;
    reduced += t->reduced;
  }
  r->samples = samples > r->samples ? samples : r->samples;
  r->reduced = reduced > r->reduced ? reduced : r->reduced;
  return n;
}

// Makes the next round, which begins at tile first, with its steps.
static int add_round(WaveletGpuPlan *plan, PlacedTile *tiles, size_t first,
                     size_t count, const WaveletGpuLimits *limits) {
  WaveletGpuRound *rounds =
      realloc(plan->rounds, (plan->roundCount + 1) * sizeof(*rounds));
  if (rounds == NULL)
    return 1;
  plan->rounds = rounds;
  const size_t round = plan->roundCount++;
  WaveletGpuRound *r = &rounds[round];
  *r = (WaveletGpuRound){.firstTile = first};
  const size_t end = first + cut_round(r, tiles + first, count - first, limits);
  place_tiles(r, tiles + first, end - first, limits->parts);
  const size_t strips = r->count[WAVELET_GPU_STRIPS];
  r->memory = take_memory(plan, r->bytes + sizeof(GpuWaveletTile));
  r->status = take_memory(plan, (1 + 2 * strips) * sizeof(uint32_t));
  // A step has room for GEOZL_GPU_MAX_KERNELS dispatches. The next one goes on
  // with the strips where they were left.
  for (size_t left = r->turns; left > 0;) {
    WaveletGpuStep read = {.round = round, .payload = 1, .turns = left};
    if (read.turns > GEOZL_GPU_MAX_KERNELS)
      read.turns = GEOZL_GPU_MAX_KERNELS;
    read.groups[WAVELET_GPU_UNPACK] = strips;
    if (add_step(plan, read, tiles) != 0)
      return 1;
    left -= read.turns;
  }
  for (size_t at = first; at < end;) {
    WaveletGpuStep s = {.round = round, .firstTile = at, .synth = 1};
    s.tileCount = fill_load(r, tiles + at, end - at, limits->samples);
    at += s.tileCount;
    // The first step undoes the wavelet of all these tiles. Then each one takes
    // the tiles of a generation to the output, where the next one reads them.
    for (; s.generation < WAVELET_MAX_GROUPS; ++s.generation, s.synth = 0)
      if (add_step(plan, s, tiles) != 0)
        return 1;
  }
  return 0;
}

// ---- what the kernels read

// Words of the payload from the beginning of a round to a frame, modulo 2^32
// because the round may begin inside the frame
static uint32_t frame_word(const WaveletGpuRound *r, const PlacedTile *p) {
  return (uint32_t)(p->frame->payloadOffset / 4) - (uint32_t)(r->payload / 4);
}

// Copies the arrays of a tile to those of its round, with the offsets that they
// have there.
static void write_tile(const WaveletGpuPlan *plan, const WaveletGpuRound *r,
                       const PlacedTile *p) {
  uint8_t *out[WAVELET_GPU_ARRAYS];
  const size_t *first = p->first;
  GpuWaveletTile t = *tile_of(p);
  for (int i = 0; i < WAVELET_GPU_ARRAYS; ++i) {
    out[i] = plan->memory + r->memory + first[i] * wavelet_gpu_widths[i];
    if (i != WAVELET_GPU_TILES && i != WAVELET_GPU_STRIPS &&
        i != WAVELET_GPU_REFS)
      memcpy(out[i], p->tile->arrays[i],
             p->tile->count[i] * wavelet_gpu_widths[i]);
  }
  t.coefs += (uint32_t)p->samples;
  for (int depth = 0; depth < 8; ++depth)
    t.depthStart[depth] += (uint32_t)p->samples;
  if (t.classMix != NONE)
    t.classMix += (uint32_t)first[WAVELET_GPU_MATRICES];
  t.classMap += (uint32_t)first[WAVELET_GPU_MAPS];
  t.cloudHeight += (uint32_t)first[WAVELET_GPU_MAPS];
  t.ownTaps += (uint32_t)first[WAVELET_GPU_TAPS];
  t.mix += (uint32_t)first[WAVELET_GPU_MATRICES];
  t.firstRef += (uint32_t)first[WAVELET_GPU_REFS];
  t.refWeights += (uint32_t)first[WAVELET_GPU_WEIGHTS];
  t.reduced += (uint32_t)p->reduced;
  t.stored += 2 * frame_word(r, p);
  if (t.holes != NONE)
    t.holes += (uint32_t)first[WAVELET_GPU_HOLES];
  for (int b = 0; b < t.bands; ++b)
    t.plane[b] += (uint32_t)p->frame->outputBase;
  memcpy(out[WAVELET_GPU_TILES], &t, sizeof(t));
  for (size_t i = 0; i < p->tile->count[WAVELET_GPU_REFS]; ++i) {
    GpuWaveletRef ref =
        ((const GpuWaveletRef *)p->tile->arrays[WAVELET_GPU_REFS])[i];
    ref.plane += (uint32_t)p->frame->outputBase;
    ref.reduced += (uint32_t)p->reduced;
    memcpy(out[WAVELET_GPU_REFS] + i * sizeof(ref), &ref, sizeof(ref));
  }
}

// First the strips with more bytes for each rANS state, which take longer, so
// none of them is left alone at the end
static int compare_strips(const void *a, const void *b) {
  const GpuWaveletStrip *p = a, *q = b;
  const uint32_t m = p->bytes / p->lanes, n = q->bytes / q->lanes;
  return m != n ? (m < n) - (m > n) : (p->word > q->word) - (p->word < q->word);
}

// Writes the strips of a step in order. sorted has room for them.
static void write_strips(const WaveletGpuPlan *plan, const WaveletGpuStep *s,
                         const PlacedTile *tiles, unsigned parts,
                         GpuWaveletStrip *sorted) {
  const WaveletGpuRound *r = &plan->rounds[s->round];
  const size_t first = tiles[s->firstTile].first[WAVELET_GPU_STRIPS];
  uint32_t *status = (uint32_t *)(void *)(plan->memory + r->status);
  uint32_t *frames = status + 1 + r->count[WAVELET_GPU_STRIPS] + first -
                     r->arrays[WAVELET_GPU_STRIPS];
  size_t n = 0;
  for (size_t i = 0; i < s->tileCount; ++i) {
    const PlacedTile *p = &tiles[s->firstTile + i];
    const GpuWaveletStrip *strips = p->tile->arrays[WAVELET_GPU_STRIPS];
    for (size_t k = 0; k < p->tile->count[WAVELET_GPU_STRIPS]; ++k, ++n) {
      sorted[n] = strips[k];
      sorted[n].word += frame_word(r, p);
      sorted[n].pair += (uint32_t)p->pairs;
      sorted[n].low += (uint32_t)p->lows;
      sorted[n].tile = (uint32_t)p->first[WAVELET_GPU_TILES];
      sorted[n].parts = parts;
    }
  }
  qsort(sorted, n, sizeof(*sorted), compare_strips);
  if (n != 0)
    memcpy(plan->memory + r->memory + first * sizeof(*sorted), sorted,
           n * sizeof(*sorted));
  // The tiles are the first array of a round, so there they count from 0.
  for (size_t i = 0; i < n; ++i)
    frames[i] = tiles[r->firstTile + sorted[i].tile].frame->id;
}

static void write_plan(const WaveletGpuPlan *plan, const PlacedTile *tiles,
                       unsigned parts, GpuWaveletStrip *strips) {
  for (size_t i = 0; i < plan->roundCount; ++i) {
    const WaveletGpuRound *r = &plan->rounds[i];
    for (size_t k = 0; k < r->count[WAVELET_GPU_TILES]; ++k)
      write_tile(plan, r, &tiles[r->firstTile + k]);
    *(uint32_t *)(void *)(plan->memory + r->status) =
        (uint32_t)r->count[WAVELET_GPU_STRIPS];
  }
  for (size_t i = 0; i < plan->stepCount; ++i) {
    const WaveletGpuStep *s = &plan->steps[i];
    write_jobs(plan, s, tiles);
    if (s->synth)
      write_strips(plan, s, tiles, parts, strips);
  }
}

// ---- the plan

// Decides the rounds and the steps. The zeros go after all of them, since the
// pixels without data predict others until the very end.
static int add_steps(WaveletGpuPlan *plan, PlacedTile *tiles, size_t count,
                     const WaveletGpuLimits *limits) {
  for (size_t at = 0; at < count;
       at += plan->rounds[plan->roundCount - 1].count[WAVELET_GPU_TILES])
    if (add_round(plan, tiles, at, count, limits) != 0)
      return 1;
  for (size_t i = 0; i < plan->roundCount; ++i) {
    const WaveletGpuRound *r = &plan->rounds[i];
    const WaveletGpuStep s = {.round = i,
                              .firstTile = r->firstTile,
                              .tileCount = r->count[WAVELET_GPU_TILES],
                              .holes = 1};
    if (add_step(plan, s, tiles) != 0)
      return 1;
  }
  return 0;
}

int wavelet_gpu_plan_build(WaveletGpuPlan *plan, const WaveletGpuFrame frames[],
                           size_t frameCount, const WaveletGpuLimits *limits,
                           const GeozlGpuHostAlloc *alloc) {
  size_t count = 0, strips = 0, n = 0;
  *plan = (WaveletGpuPlan){.borrowed = alloc != NULL};
  for (size_t i = 0; i < frameCount; ++i)
    for (size_t k = 0; k < frames[i].count; ++k, ++count)
      strips += frames[i].tiles[k].count[WAVELET_GPU_STRIPS];
  PlacedTile *tiles = calloc(count, sizeof(*tiles));
  GpuWaveletStrip *sorted = malloc((strips + 1) * sizeof(*sorted));
  int failed = tiles == NULL || sorted == NULL;
  for (size_t i = 0; i < frameCount && !failed; ++i)
    for (size_t k = 0; k < frames[i].count; ++k)
      tiles[n++] =
          (PlacedTile){.tile = &frames[i].tiles[k], .frame = &frames[i]};
  failed = failed || add_steps(plan, tiles, count, limits) != 0;
  if (!failed) {
    plan->memory = geozl_gpu_host_calloc(alloc, plan->bytes, 1);
    failed = plan->memory == NULL;
  }
  if (!failed)
    write_plan(plan, tiles, limits->parts, sorted);
  free(sorted);
  free(tiles);
  return failed;
}

void wavelet_gpu_plan_free(WaveletGpuPlan *plan) {
  if (!plan->borrowed)
    free(plan->memory);
  free(plan->rounds);
  free(plan->steps);
  *plan = (WaveletGpuPlan){0};
}
