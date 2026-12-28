// What runtime/codec.h asks of this codec. This is the first file to read here.
//
//   1. capture takes a frame from OpenZL in wavelet_capture.c. The CPU reads
//      the headers of its tiles in wavelet_frame.c.
//   2. build decides in wavelet_plan.c in which order the tiles of all the
//      frames run, and makes here a batch of each step.
//   3. The kernels of wavelet.slang go from the strips to levels in
//      wavelet_unpack.slang, to components in wavelet_synth.slang and to pixels
//      in wavelet_bands.slang.
//   4. check says whether the strips were read well.
//
// ../spec.md has the format.

#include "wavelet_capture.h"
#include "wavelet_plan.h"

#include "runtime/codec.h"
#include "runtime/runtime_internal.h"

#include "geozl/ctids.h"

#include "codecs/wavelet/decode/levels.h"

#include <stdlib.h>
#include <string.h>

// What the kernels keep on the device at once, for the levels and for the
// samples. wavelet_plan.c splits a job that needs more.
#define LEVEL_BYTES ((size_t)1 << 29)
#define SAMPLE_BYTES ((size_t)1 << 29)
// What a strip keeps between two dispatches, STATE_WORDS of
// wavelet_unpack.slang
#define STATE_WORDS (32 + 2 + 8 * 22)

// The tables of the codec, whose fields are at the same bytes as in struct
// wavelet_tables of wavelet.slang. ../decode/tables.h explains those that are
// only copied.
typedef struct {
  // By depth 1 and 2, component and activity, 12 taps for the differences and
  // 12 for the clipped ones. The kernels read them four at a time.
  _Alignas(16) float filterTaps[2][3][8][24];
  wv_bucket buckets[WV_HIGH_CONTEXTS * WV_BUCKETS];
  uint32_t weights[10][29];
  uint8_t offsets[2][16][4]; // the fourth one is not used
  uint16_t symbols[320][16], flags[64], right[32], inverse[64];
  int8_t signs[4][3][21];
} GpuWaveletTables;

// The arrays that the kernels fill
enum {
  STATES, // of the strips, between two dispatches
  LEVELS,
  CONTEXTS,
  LOWS,
  SAMPLES,
  REDUCED,
  FILLED_COUNT
};

// Buffers of wavelet.slang after the ones every codec has.
enum {
  WORDS = GEOZL_GPU_OWN_BUFFERS, // the payload in 16 bits
  ARRAYS,
  JOBS = ARRAYS + WAVELET_GPU_ARRAYS,
  STATUS,
  TABLES,
  FILLED,
  SHARED_SAMPLES = FILLED + FILLED_COUNT,
  SAMPLES4, // four samples in each element
  BUFFERS
};

static const char *const kernels[WAVELET_GPU_KERNELS] = {
    [WAVELET_GPU_UNPACK] = "unpack",
    [WAVELET_GPU_DEQUANTIZE] = "dequantize",
    [WAVELET_GPU_SYNTH_COARSE] = "synth_coarse",
    [WAVELET_GPU_SYNTH_2] = "synth_2",
    [WAVELET_GPU_SYNTH_1] = "synth_1",
    [WAVELET_GPU_SYNTH_0] = "synth_0",
    [WAVELET_GPU_FILTER_OWN] = "filter_own",
    [WAVELET_GPU_REDUCE] = "reduce",
    [WAVELET_GPU_MIX] = "mix",
    [WAVELET_GPU_ALIGN_COLS] = "align_cols",
    [WAVELET_GPU_ALIGN_ROWS] = "align_rows",
    [WAVELET_GPU_STORE] = "store",
};

// [numthreads] of each kernel
static const unsigned groupThreads[WAVELET_GPU_KERNELS] = {
    [WAVELET_GPU_UNPACK] = 32,       [WAVELET_GPU_DEQUANTIZE] = 256,
    [WAVELET_GPU_SYNTH_COARSE] = 96, [WAVELET_GPU_SYNTH_2] = 160,
    [WAVELET_GPU_SYNTH_1] = 160,     [WAVELET_GPU_SYNTH_0] = 160,
    [WAVELET_GPU_FILTER_OWN] = 160,  [WAVELET_GPU_REDUCE] = 256,
    [WAVELET_GPU_MIX] = 256,         [WAVELET_GPU_ALIGN_COLS] = 128,
    [WAVELET_GPU_ALIGN_ROWS] = 64,   [WAVELET_GPU_STORE] = 256,
};

typedef struct {
  GeozlGpuWork work;
  GeozlGpuBuffer buffers[BUFFERS];
  GeozlGpuDispatch dispatches[GEOZL_GPU_MAX_KERNELS];
} WaveletBatch;

typedef struct {
  WaveletGpuFrame *frames;
  size_t frameCount; // of the job before host fallbacks
  WaveletGpuPlan plan;
  WaveletBatch *batches; // one for each step of the plan
} WaveletJob;

// ---- the job

static int begin(GeozlGpuJob *job) {
  WaveletJob *wavelet = calloc(1, sizeof(*wavelet));
  job->state = wavelet;
  if (wavelet == NULL)
    return 1;
  wavelet->frameCount = job->frameCount;
  wavelet->frames = calloc(job->frameCount, sizeof(*wavelet->frames));
  return wavelet->frames == NULL;
}

static void end(GeozlGpuJob *job) {
  WaveletJob *wavelet = job->state;
  for (size_t i = 0; wavelet->frames != NULL && i < wavelet->frameCount; ++i)
    wavelet_gpu_frame_free(&wavelet->frames[i]);
  free(wavelet->frames);
  wavelet_gpu_plan_free(&wavelet->plan);
  free(wavelet->batches);
  free(wavelet);
}

static GeozlGpuCapture capture(GeozlGpuJob *job, size_t i, void *reader,
                               void *scratch) {
  WaveletJob *wavelet = job->state;
  return wavelet_capture_job_frame(reader, job, i, scratch,
                                   &wavelet->frames[i]);
}

static int plan_frames(GeozlGpuJob *job, char *error, size_t errorCapacity) {
  WaveletJob *wavelet = job->state;
  const GeozlGpuHostAlloc alloc = geozl_gpu_arena_allocator(job->staging);
  // WebGPU shares one limited buffer across levels, samples, output and states.
  const size_t room = geozl_gpu_program_buffer_limit(job->staging->program) / 4;
  // Vulkan drivers stop a long dispatch on an integrated GPU, so there each one
  // reads one part of every strip. 32 is all the parts of a strip with 8
  // components.
  const WaveletGpuLimits limits = {
      room < LEVEL_BYTES ? room : LEVEL_BYTES,
      room < SAMPLE_BYTES ? room : SAMPLE_BYTES,
      geozl_gpu_program_integrated(job->staging->program) ? 1 : 32};
  for (size_t i = 0; i < job->frameCount; ++i) {
    // The frames that are still on the device move to the front, as they did in
    // the job. The swap leaves the others behind them, where end frees them.
    WaveletGpuFrame *slot = &wavelet->frames[job->frames[i].slot];
    const WaveletGpuFrame frame = *slot;
    *slot = wavelet->frames[i];
    wavelet->frames[i] = frame;
    wavelet->frames[i].payloadOffset = job->frames[i].payloadOffset;
    wavelet->frames[i].outputBase = job->frames[i].outputBase;
    wavelet->frames[i].id = (uint32_t)job->frameIds[i];
  }
  if (wavelet_gpu_plan_build(&wavelet->plan, wavelet->frames, job->frameCount,
                             &limits, &alloc) != 0)
    return geozl_gpu_error(error, errorCapacity, "%s",
                           geozl_gpu_arena_error(job->staging));
  return 0;
}

static GpuWaveletTables *make_tables(GeozlGpuArena *staging) {
  const GeozlGpuHostAlloc alloc = geozl_gpu_arena_allocator(staging);
  GpuWaveletTables *t = geozl_gpu_host_calloc(&alloc, 1, sizeof(*t));
  if (t == NULL)
    return NULL;
  for (int depth = 0; depth < 2; ++depth)
    for (int c = 0; c < 3; ++c)
      for (int i = 0; i < 8; ++i)
        for (int k = 0; k < 24; ++k)
          t->filterTaps[depth][c][i][k] = wvt_filter[depth][c][i][k];
  wv_build_buckets(t->buckets);
  memcpy(t->weights, wvt_weight, sizeof(wvt_weight));
  for (int i = 0; i < 32; ++i)
    memcpy(t->offsets[i / 16][i % 16], wvt_offset[i / 16][i % 16], 3);
  memcpy(t->symbols, wvt_freq, sizeof(wvt_freq));
  memcpy(t->flags, wvt_flag, sizeof(wvt_flag));
  memcpy(t->right, wvt_right, sizeof(wvt_right));
  memcpy(t->inverse, wvt_inverse, sizeof(wvt_inverse));
  memcpy(t->signs, wvt_sign, sizeof(wvt_sign));
  return t;
}

// ---- batches

// The whole elements of a width that a buffer has
static GeozlGpuBuffer alias_of(const GeozlGpuBuffer buffers[], int buffer,
                               size_t width) {
  return (GeozlGpuBuffer){.bytes = buffers[buffer].bytes / width * width,
                          .elementBytes = width,
                          .alias = buffer};
}

// Binds the arrays that the kernels fill, one after the other in the device
// memory of the job, and returns how much of it they take.
static size_t bind_filled(GeozlGpuBuffer buffers[], const WaveletGpuRound *r) {
  const size_t strips = r->turns > 1 ? r->count[WAVELET_GPU_STRIPS] : 0;
  const struct {
    size_t count, width;
  } shapes[FILLED_COUNT] = {
      [STATES] = {strips * STATE_WORDS, sizeof(uint32_t)},
      [LEVELS] = {r->pairs, 2 * sizeof(uint16_t)},
      [CONTEXTS] = {r->pairs, 2 * sizeof(uint8_t)},
      [LOWS] = {r->lows, sizeof(int32_t)},
      [SAMPLES] = {r->samples, sizeof(int32_t)},
      [REDUCED] = {r->reduced, sizeof(uint16_t)},
  };
  const size_t mask = GEOZL_GPU_STAGING_ALIGNMENT - 1;
  size_t at = 0;
  for (int i = 0; i < FILLED_COUNT; ++i) {
    // Kernels need a bound buffer also when they skip it.
    const size_t count = shapes[i].count == 0 ? 1 : shapes[i].count;
    const size_t bytes = (count * shapes[i].width + mask) & ~mask;
    buffers[FILLED + i] = (GeozlGpuBuffer){.bytes = bytes,
                                           .elementBytes = shapes[i].width,
                                           .flags = GEOZL_GPU_EXTERNAL,
                                           .alias = -1,
                                           .memoryOffset = at};
    at += bytes;
  }
  return at;
}

// Binds what a step reads. The payload and the holes are large, so only a step
// with that flag uploads them. The holes are the last array of a round.
static int bind_step(GeozlGpuBuffer buffers[], GeozlGpuJob *job,
                     const WaveletGpuPlan *plan, const WaveletGpuStep *s,
                     const GpuWaveletTables *tables, char *error,
                     size_t errorCapacity) {
  const WaveletGpuRound *r = &plan->rounds[s->round];
  const size_t tile = sizeof(GpuWaveletTile);
  const size_t arrays =
      s->holes ? r->bytes : sizeof(uint32_t) * r->arrays[WAVELET_GPU_HOLES];
  if (geozl_gpu_job_buffers(job, job->outputBytes, buffers, error,
                            errorCapacity) != 0)
    return 1;
  buffers[GEOZL_GPU_PAYLOAD].host = job->payload + r->payload;
  buffers[GEOZL_GPU_PAYLOAD].bytes =
      s->payload ? r->payloadBytes : GEOZL_GPU_PAYLOAD_PADDING;
  buffers[WORDS] = alias_of(buffers, GEOZL_GPU_PAYLOAD, sizeof(uint16_t));
  // All the arrays go up as one, in whole elements of the first of them, the
  // tiles. That is why a round has room for one more tile at its end.
  buffers[ARRAYS] = geozl_gpu_arena_input(
      job->staging, plan->memory + r->memory, (arrays + tile - 1) / tile, tile);
  for (int i = 1; i < WAVELET_GPU_ARRAYS; ++i)
    buffers[ARRAYS + i] = alias_of(buffers, ARRAYS, wavelet_gpu_widths[i]);
  buffers[JOBS] = geozl_gpu_arena_input(job->staging, plan->memory + s->jobs,
                                        s->jobCount, sizeof(uint32_t));
  // The ids of the frames go after these words and only the CPU reads them.
  buffers[STATUS] =
      geozl_gpu_arena_input(job->staging, plan->memory + r->status,
                            1 + r->count[WAVELET_GPU_STRIPS], sizeof(uint32_t));
  if (s->turns != 0)
    buffers[STATUS].flags |= GEOZL_GPU_COPY_OUT;
  buffers[TABLES] =
      geozl_gpu_arena_input(job->staging, tables, 1, sizeof(*tables));
  const size_t bytes = bind_filled(buffers, r);
  if (bytes > job->scratchBytes)
    job->scratchBytes = bytes;
  buffers[SHARED_SAMPLES] =
      alias_of(buffers, FILLED + SAMPLES, sizeof(int32_t));
  buffers[SAMPLES4] = alias_of(buffers, FILLED + SAMPLES, sizeof(int32_t[4]));
  return 0;
}

static int add_dispatch(WaveletBatch *batch, unsigned kernel, size_t groups,
                        char *error, size_t errorCapacity) {
  if (geozl_gpu_dispatch_add(batch->dispatches, &batch->work.dispatchCount,
                             kernel, groups, 1, error, errorCapacity) != 0)
    return 1;
  batch->dispatches[batch->work.dispatchCount - 1].threads =
      groupThreads[kernel];
  return 0;
}

static int build_batch(WaveletBatch *batch, GeozlGpuJob *job,
                       const WaveletGpuPlan *plan, const WaveletGpuStep *s,
                       const GpuWaveletTables *tables, char *error,
                       size_t errorCapacity) {
  if (bind_step(batch->buffers, job, plan, s, tables, error, errorCapacity) !=
      0)
    return 1;
  batch->work = (GeozlGpuWork){
      .buffers = batch->buffers,
      .bufferCount = BUFFERS,
      .dispatches = batch->dispatches,
      .output = GEOZL_GPU_OUTPUT,
      .temporary = -1,
      .resultBytes = job->outputBytes,
  };
  if (s->turns != 0)
    batch->work.status =
        (const uint32_t *)(void *)(plan->memory +
                                   plan->rounds[s->round].status);
  for (size_t i = 0; i < s->turns; ++i)
    if (add_dispatch(batch, WAVELET_GPU_UNPACK, s->groups[WAVELET_GPU_UNPACK],
                     error, errorCapacity) != 0)
      return 1;
  for (unsigned k = WAVELET_GPU_DEQUANTIZE; k < WAVELET_GPU_KERNELS; ++k)
    if (s->groups[k] != 0 &&
        add_dispatch(batch, k, s->groups[k], error, errorCapacity) != 0)
      return 1;
  return 0;
}

static int build(GeozlGpuJob *job, char *error, size_t errorCapacity) {
  WaveletJob *wavelet = job->state;
  if (plan_frames(job, error, errorCapacity) != 0)
    return 1;
  const GpuWaveletTables *tables = make_tables(job->staging);
  if (tables == NULL)
    return geozl_gpu_error(error, errorCapacity, "%s",
                           geozl_gpu_arena_error(job->staging));
  const WaveletGpuPlan *plan = &wavelet->plan;
  WaveletBatch *batches = calloc(plan->stepCount, sizeof(*batches));
  wavelet->batches = batches;
  if (batches == NULL)
    return geozl_gpu_error(error, errorCapacity, "out of memory");
  for (size_t i = 0; i < plan->stepCount; ++i) {
    if (build_batch(&batches[i], job, plan, &plan->steps[i], tables, error,
                    errorCapacity) != 0)
      return 1;
    if (i != 0)
      batches[i - 1].work.next = &batches[i].work;
  }
  job->work = batches[0].work;
  return 0;
}

static int check(const uint32_t *status, char *error, size_t errorCapacity) {
  const uint32_t strips = status[0];
  for (uint32_t i = 1; i <= strips; ++i)
    if (status[i] != WAVELET_GPU_GOOD)
      return geozl_gpu_error(error, errorCapacity,
                             "frame %u: invalid wavelet payload",
                             status[strips + i]);
  return 0;
}

const GeozlGpuCodec geozl_wavelet_gpu_codec = {
    .program = "wavelet",
    .ctid = GEOZL_CTID_WAVELET,
    .kernels = kernels,
    .kernelCount = WAVELET_GPU_KERNELS,
    .widths = 2,
    .reader_create = wavelet_capture_create,
    .reader_destroy = wavelet_capture_destroy,
    .begin = begin,
    .end = end,
    .capture = capture,
    .build = build,
    .check = check,
};
