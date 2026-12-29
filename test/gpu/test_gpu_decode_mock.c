// The mock records batches instead of running kernels, and only place does its
// work. It checks deferred errors, failed waits, invalid calls and overlapping
// calls without a device.
// Every device type uses it. gpu_decode.c keeps CUDA and HIP batches queued
// until a later call.

#include "geozl/dtype.h"
#include "geozl/geozl.h"
#include "geozl/gpu.h"

#include "codecs/planar_zigzag_pfor/gpu/band_plan.h"
#include "codecs/wavelet/gpu/wavelet_plan.h"
#include "runtime/dlpack_api.h"
#include "runtime/modules.h"
#include "runtime/platform.h"
#include "runtime/runtime_internal.h"

#include "openzl/codecs/zl_store.h"
#include "openzl/zl_compress.h"
#include "openzl/zl_compressor.h"
#include "openzl/zl_version.h"

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#include <malloc.h>
typedef CONDITION_VARIABLE pthread_cond_t;
#define PTHREAD_COND_INITIALIZER CONDITION_VARIABLE_INIT
#define pthread_cond_broadcast WakeAllConditionVariable
#define pthread_cond_wait(cond, mutex)                                         \
  SleepConditionVariableSRW(cond, mutex, INFINITE, 0)
#define aligned_alloc(align, bytes) _aligned_malloc(bytes, align)
#define aligned_free _aligned_free
#else
#define aligned_free free
#endif

#define ROWS 32
#define WIDTH 32
#define FRAME_BYTES (ROWS * WIDTH * 2)

#define REFUSED "frame 0: invalid PFOR block header"
#define EARLIER "in an earlier call, " REFUSED
#define WAVELET_REFUSED "frame 0: invalid wavelet payload"
#define INVALID "invalid GPU decode input"
#define PLACE_FAILED "mock place batch failed"
#define WAIT_ERROR "mock wait failed"
#define BUSY "GPU decoder is serving another call"
#define OUTSIDE "a copy reaches outside its frame or the target"
#define NO_EXPORT "GPU memory cannot be exported"
#define INVALID_EXPORT "invalid GPU export"
#define NO_DLPACK "GPU memory cannot be exported to DLPack"
#define INVALID_DLPACK "invalid DLPack export"
#define OTHER_DEVICE "GPU memory belongs to another device"

enum { PLACE, PFOR, LANES, WAVELET };

typedef struct {
  GeozlGpuProgram base;
  int kind;
} MockProgram;

typedef struct {
  GeozlGpuBatch base;
  int failWait;
} MockBatch;

typedef struct {
  GeozlGpuMemory base;
  void *data;
  int owned;
} MockMemory;

// refuse makes PFOR and wavelet batches report frame 0. failPlace fails place
// batches. failWait marks new batches to fail on wait. hold parks the next PFOR
// batch until released is set. lanesBatches counts the batches of lanes, and
// memories the allocations that nobody freed yet.
static int refuse, failPlace, failWait, hold, held, released;
static size_t lanesBatches;
static atomic_int memories;
// What the place batches started, and the widest row that one group took.
static size_t placeGroups;
static unsigned placeHeight;
static uint32_t placeWidth;
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t moved = PTHREAD_COND_INITIALIZER;
static int failures;

static GeozlGpuProgram *program_create(const void *module, size_t moduleSize,
                                       int device, const char *const kernels[],
                                       size_t kernelCount, char *error,
                                       size_t errorCapacity) {
  (void)module;
  (void)moduleSize;
  (void)device;
  (void)kernelCount;
  MockProgram *program = calloc(1, sizeof(*program));
  if (program == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  program->kind = strcmp(kernels[0], "place") == 0         ? PLACE
                  : strcmp(kernels[0], "size_chunks") == 0 ? PFOR
                  : strcmp(kernels[0], "unpack") == 0      ? WAVELET
                                                           : LANES;
  return &program->base;
}

static void program_destroy(GeozlGpuProgram *program) { free(program); }

static const char *program_device(const GeozlGpuProgram *program) {
  (void)program;
  return "mock";
}

static GeozlGpuStaging *staging_create(GeozlGpuProgram *program, size_t bytes,
                                       char *error, size_t errorCapacity) {
  (void)program;
  const size_t align = GEOZL_GPU_STAGING_ALIGNMENT;
  GeozlGpuStaging *staging = calloc(1, sizeof(*staging));
  if (staging != NULL)
    staging->data = aligned_alloc(align, (bytes + align - 1) / align * align);
  if (staging == NULL || staging->data == NULL) {
    free(staging);
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  return staging;
}

static void staging_destroy(GeozlGpuStaging *staging) {
  aligned_free(staging->data);
  free(staging);
}

static GeozlGpuBatch *batch_create(GeozlGpuProgram *program,
                                   const GeozlGpuBuffer buffers[],
                                   size_t bufferCount, char *error,
                                   size_t errorCapacity) {
  if (failPlace && ((MockProgram *)program)->kind == PLACE) {
    geozl_gpu_error(error, errorCapacity, PLACE_FAILED);
    return NULL;
  }
  MockBatch *batch = calloc(1, sizeof(*batch));
  if (batch == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  geozl_gpu_batch_init(&batch->base, program, buffers, bufferCount);
  batch->failWait = failWait;
  lanesBatches += ((MockProgram *)program)->kind == LANES;
  return &batch->base;
}

static void batch_destroy(GeozlGpuBatch *batch) { free(batch); }

static int dispatches_fit(const GeozlGpuProgram *program,
                          const GeozlGpuDispatch dispatches[],
                          size_t dispatchCount, char *error,
                          size_t errorCapacity) {
  (void)program;
  (void)dispatches;
  (void)dispatchCount;
  (void)error;
  (void)errorCapacity;
  return 0;
}

static int batch_run(GeozlGpuBatch *batch, const GeozlGpuDispatch dispatches[],
                     size_t dispatchCount, GeozlGpuRunTimes *times, char *error,
                     size_t errorCapacity) {
  (void)batch;
  (void)dispatches;
  (void)dispatchCount;
  (void)times;
  (void)error;
  (void)errorCapacity;
  return 0;
}

// The kernel of a wavelet batch reports on every strip, in the words after
// their count.
static void set_strip_status(const GeozlGpuBatch *batch) {
  for (size_t i = 0; i < batch->bufferCount; ++i) {
    const GeozlGpuBuffer *buffer = &batch->buffers[i];
    if ((buffer->flags & GEOZL_GPU_COPY_OUT) == 0)
      continue;
    uint32_t *status = buffer->host;
    for (size_t k = 1; k < buffer->bytes / sizeof(*status); ++k)
      status[k] = refuse ? 0 : WAVELET_GPU_GOOD;
  }
}

static uint8_t *buffer_data(const GeozlGpuBuffer *buffer) {
  if (buffer->memory == NULL)
    return buffer->host;
  return (uint8_t *)((const MockMemory *)buffer->memory)->data +
         buffer->memoryOffset;
}

// The kernel of place.slang, whose groups take four rows of a copy.
static void place(const GeozlGpuBatch *batch,
                  const GeozlGpuDispatch *dispatch) {
  const uint8_t *source = buffer_data(&batch->buffers[0]);
  const uint32_t *copy = batch->buffers[1].host;
  uint8_t *target = buffer_data(&batch->buffers[2]);
  const size_t bytes = batch->buffers[0].elementBytes;
  for (size_t i = 0; i < dispatch->groupsX; ++i, copy += 8) {
    const uint32_t width = copy[6], rows = copy[7];
    for (uint32_t r = 0; r < rows && r / 4 < dispatch->groupsY; ++r)
      for (uint32_t x = 0; x < width; ++x)
        memcpy(target + (copy[3] + r * copy[4] + x * copy[5]) * bytes,
               source + (copy[0] + r * copy[1] + x * copy[2]) * bytes, bytes);
    if (width > placeWidth)
      placeWidth = width;
  }
  if (dispatch->groupsY > placeHeight)
    placeHeight = dispatch->groupsY;
  placeGroups += (size_t)dispatch->groupsX * dispatch->groupsY;
}

// A refused PFOR batch writes the staged status as its kernel would.
static int batch_enqueue(GeozlGpuBatch *batch,
                         const GeozlGpuDispatch dispatches[],
                         size_t dispatchCount, void *stream, char *error,
                         size_t errorCapacity) {
  (void)dispatchCount;
  (void)stream;
  (void)error;
  (void)errorCapacity;
  const int kind = ((MockProgram *)batch->program)->kind;
  if (kind == WAVELET)
    set_strip_status(batch);
  if (kind == PLACE)
    place(batch, dispatches);
  if (kind != PFOR)
    return 0;
  pthread_mutex_lock(&lock);
  if (hold) {
    hold = 0;
    held = 1;
    pthread_cond_broadcast(&moved);
    while (!released)
      pthread_cond_wait(&moved, &lock);
  }
  pthread_mutex_unlock(&lock);
  if (refuse) {
    const GeozlGpuBuffer *buffer = batch->buffers;
    while ((buffer->flags & GEOZL_GPU_COPY_OUT) == 0)
      ++buffer;
    ((uint32_t *)buffer->host)[PFOR_GPU_STATUS_HEADER] = 0;
  }
  return 0;
}

static int batch_wait(GeozlGpuBatch *batch, char *error, size_t errorCapacity) {
  if (((MockBatch *)batch)->failWait)
    return geozl_gpu_error(error, errorCapacity, WAIT_ERROR);
  return 0;
}

static int batch_download(GeozlGpuBatch *batch, char *error,
                          size_t errorCapacity) {
  (void)batch;
  (void)error;
  (void)errorCapacity;
  return 0;
}

static GeozlGpuMemory *batch_take(GeozlGpuBatch *batch, size_t buffer,
                                  char *error, size_t errorCapacity) {
  (void)batch;
  (void)buffer;
  geozl_gpu_error(error, errorCapacity, "the mock keeps no results");
  return NULL;
}

static GeozlGpuMemory *new_memory(void *data, int owned, char *error,
                                  size_t errorCapacity) {
  MockMemory *memory = data == NULL ? NULL : calloc(1, sizeof(*memory));
  if (memory == NULL) {
    if (owned)
      free(data);
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  memory->data = data;
  memory->owned = owned;
  atomic_fetch_add(&memories, 1);
  return &memory->base;
}

static GeozlGpuMemory *memory_create(GeozlGpuProgram *program, size_t bytes,
                                     char *error, size_t errorCapacity) {
  (void)program;
  return new_memory(calloc(1, bytes), 1, error, errorCapacity);
}

static GeozlGpuMemory *memory_wrap(GeozlGpuProgram *program, void *data,
                                   size_t bytes, char *error,
                                   size_t errorCapacity) {
  (void)program;
  (void)bytes;
  return new_memory(data, 0, error, errorCapacity);
}

static void memory_destroy(GeozlGpuMemory *base) {
  MockMemory *memory = (MockMemory *)base;
  if (memory->owned)
    free(memory->data);
  free(memory);
  atomic_fetch_sub(&memories, 1);
}

static void *memory_data(const GeozlGpuMemory *memory) {
  return ((const MockMemory *)memory)->data;
}

static int memory_download(const GeozlGpuMemory *memory, size_t offset,
                           void *dst, size_t bytes, char *error,
                           size_t errorCapacity) {
  (void)error;
  (void)errorCapacity;
  memcpy(dst, (const uint8_t *)((const MockMemory *)memory)->data + offset,
         bytes);
  return 0;
}

#define MOCK_OPS(backend, dlpack, handle)                                      \
  {                                                                            \
    .name = backend, .dlpackDevice = dlpack, .dlpackHandle = handle,           \
    .program_create = program_create, .program_destroy = program_destroy,      \
    .program_device = program_device, .staging_create = staging_create,        \
    .staging_destroy = staging_destroy, .batch_create = batch_create,          \
    .batch_destroy = batch_destroy, .dispatches_fit = dispatches_fit,          \
    .batch_run = batch_run, .batch_enqueue = batch_enqueue,                    \
    .batch_wait = batch_wait, .batch_download = batch_download,                \
    .batch_take = batch_take, .memory_create = memory_create,                  \
    .memory_wrap = memory_wrap, .memory_destroy = memory_destroy,              \
    .memory_data = memory_data, .memory_download = memory_download,            \
  }

const GeozlGpuBackendOps geozl_gpu_cuda_ops = MOCK_OPS("cuda", kDLCUDA, 0);
const GeozlGpuBackendOps geozl_gpu_metal_ops = MOCK_OPS("metal", kDLMetal, 1);
const GeozlGpuBackendOps geozl_gpu_vulkan_ops = MOCK_OPS("vulkan", 0, 0);
const GeozlGpuBackendOps geozl_gpu_hip_ops = MOCK_OPS("hip", kDLROCM, 0);

static const unsigned char module[1] = {0};
#define MOCK_MODULES(kind)                                                     \
  {"place1", kind, module, 1}, {"place2", kind, module, 1},                    \
      {"place4", kind, module, 1}, {"place8", kind, module, 1},                \
      {"place16", kind, module, 1}, {"planar_zigzag_pfor2", kind, module, 1},  \
      {"wavelet2", kind, module, 1}, {                                         \
    "lanes4", kind, module, 1                                                  \
  }
const GeozlGpuModule geozl_gpu_modules[] = {
    MOCK_MODULES("ptx"), MOCK_MODULES("metal"), MOCK_MODULES("spv"),
    MOCK_MODULES("hip")};
const size_t geozl_gpu_module_count =
    sizeof(geozl_gpu_modules) / sizeof(geozl_gpu_modules[0]);

static uint8_t data[2][2 * FRAME_BYTES];
static GeozlGpuFrame frames[2];
static GeozlGpuCopy copies[2];
static uint8_t lanesData[2 * FRAME_BYTES];
static GeozlGpuFrame lanesFrame;
static uint8_t waveletData[2 * FRAME_BYTES];
static GeozlGpuFrame waveletFrame;

// A frame of planar_zigzag_pfor, or lanes for 4-byte samples, which routes to
// the device.
static size_t device_frame(uint8_t *dst, size_t capacity, const void *src,
                           size_t bytes, size_t count) {
  size_t written = 0;
  ZL_Compressor *compressor = ZL_Compressor_create();
  ZL_CCtx *context = ZL_CCtx_create();
  if (compressor != NULL && context != NULL) {
    const ZL_GraphID graph =
        bytes == 4 ? ZL_Compressor_registerStaticGraph_fromNode(
                         compressor, geozl_node_lanes(compressor),
                         ZL_GRAPHLIST(ZL_GRAPH_STORE, ZL_GRAPH_STORE))
                   : ZL_Compressor_registerStaticGraph_fromNode(
                         compressor,
                         geozl_node_planar_zigzag_pfor(compressor, WIDTH, 1),
                         ZL_GRAPHLIST(ZL_GRAPH_STORE));
    ZL_TypedRef *input = ZL_TypedRef_createNumeric(src, bytes, count);
    if (input != NULL && ZL_GraphID_isValid(graph) &&
        !ZL_isError(ZL_Compressor_selectStartingGraphID(compressor, graph)) &&
        !ZL_isError(ZL_CCtx_refCompressor(context, compressor)) &&
        !ZL_isError(ZL_CCtx_setParameter(context, ZL_CParam_formatVersion,
                                         ZL_MAX_FORMAT_VERSION))) {
      const ZL_Report report =
          ZL_CCtx_compressTypedRef(context, dst, capacity, input);
      if (!ZL_isError(report))
        written = ZL_validResult(report);
    }
    ZL_TypedRef_free(input);
  }
  ZL_CCtx_free(context);
  ZL_Compressor_free(compressor);
  return written;
}

typedef struct {
  const char *device;
  int type;
  int deferred;
  GeozlGpu *gpu;
  GeozlGpuTarget target;
} Run;

// want is NULL for success, or the start of the expected message.
static void check(const Run *run, const char *step, int status,
                  const char *error, const char *want) {
  if (want == NULL ? status == 0
                   : status != 0 && strncmp(error, want, strlen(want)) == 0)
    return;
  fprintf(stderr, "test_gpu_decode_mock: %s, %s: returned %d, \"%s\"\n",
          run->device, step, status, error);
  ++failures;
}

// A sample size of 3 makes the arguments invalid.
static void decode_expect(const Run *run, const char *step, size_t sampleBytes,
                          const char *want) {
  char error[256] = "";
  const int status =
      geozl_gpu_decode(run->gpu, frames, 2, copies, 2, sampleBytes, 2,
                       &run->target, NULL, NULL, error, sizeof(error));
  check(run, step, status, error, want);
}

static void synchronize_expect(const Run *run, const char *step,
                               const char *want) {
  char error[256] = "";
  check(run, step, geozl_gpu_synchronize(run->gpu, error, sizeof(error)), error,
        want);
}

static void download_expect(const Run *run, const char *step,
                            const char *want) {
  char error[256] = "";
  uint8_t byte;
  GeozlGpuMemory *memory = geozl_gpu_alloc(run->gpu, 64, error, sizeof(error));
  check(run, step,
        geozl_gpu_download(run->gpu, memory, 0, &byte, 1, error, sizeof(error)),
        error, want);
  geozl_gpu_free(memory);
}

// CUDA and HIP report a refusal two calls later, Metal and Vulkan in the same
// call. Each reports it once.
static void check_refusal(const Run *run) {
  refuse = 1;
  decode_expect(run, "a refused call", 2, run->deferred ? NULL : REFUSED);
  refuse = 0;
  decode_expect(run, "the next call", 2, NULL);
  decode_expect(run, "the call after", 2, run->deferred ? EARLIER : NULL);
  decode_expect(run, "a later call", 2, NULL);
  synchronize_expect(run, "synchronize", NULL);
}

// A failed wait is reported once. CUDA and HIP mark it as earlier in a later
// call.
static void check_failed_wait(const Run *run) {
  failWait = 1;
  decode_expect(run, "a call whose wait fails", 2,
                run->deferred ? NULL : WAIT_ERROR);
  failWait = 0;
  decode_expect(run, "the next call", 2, NULL);
  decode_expect(run, "the call after", 2,
                run->deferred ? "in an earlier call, " WAIT_ERROR : NULL);
  decode_expect(run, "a later call", 2, NULL);
  synchronize_expect(run, "synchronize", NULL);
}

// A call that fails after its own batch was refused leaves nothing behind.
static void check_failed_call(const Run *run) {
  refuse = failPlace = 1;
  decode_expect(run, "a refused call that fails", 2, PLACE_FAILED);
  refuse = failPlace = 0;
  decode_expect(run, "the call after a failure", 2, NULL);
  synchronize_expect(run, "synchronize after a failure", NULL);
}

// A failed call and an invalid one keep the refusal of the call before them.
static void keep_refusal(const Run *run) {
  refuse = 1;
  decode_expect(run, "a refused call", 2, run->deferred ? NULL : REFUSED);
  refuse = 0;
  failPlace = 1;
  decode_expect(run, "a failing call", 2, PLACE_FAILED);
  failPlace = 0;
  decode_expect(run, "an invalid call", 3, INVALID);
}

// Only a decode says that the refusal is of an earlier call. The other two
// report nothing else.
static void check_kept_refusal(const Run *run) {
  keep_refusal(run);
  decode_expect(run, "the next valid call", 2, run->deferred ? EARLIER : NULL);
  synchronize_expect(run, "synchronize", NULL);
  keep_refusal(run);
  synchronize_expect(run, "synchronize after a kept refusal",
                     run->deferred ? REFUSED : NULL);
  keep_refusal(run);
  download_expect(run, "a download after a kept refusal",
                  run->deferred ? REFUSED : NULL);
  synchronize_expect(run, "synchronize after the download", NULL);
}

// A call that needs more scratch waits for the one before it, so it finds the
// refusal a call sooner.
static void check_larger_call(const Run *run) {
  enum { MANY = 64 };
  GeozlGpuFrame many[MANY];
  GeozlGpuCopy each[MANY];
  for (size_t i = 0; i < MANY; ++i) {
    many[i] = frames[0];
    each[i] = copies[0];
    each[i].frame = i;
  }
  refuse = 1;
  decode_expect(run, "a refused call", 2, run->deferred ? NULL : REFUSED);
  refuse = 0;
  char error[256] = "";
  check(run, "a larger call",
        geozl_gpu_decode(run->gpu, many, MANY, each, MANY, 2, 2, &run->target,
                         NULL, NULL, error, sizeof(error)),
        error, run->deferred ? EARLIER : NULL);
  synchronize_expect(run, "synchronize after a larger call", NULL);
}

// An invalid call neither waits on nor reports queued work.
static void check_invalid_call(const Run *run) {
  refuse = 1;
  decode_expect(run, "a refused call", 2, run->deferred ? NULL : REFUSED);
  refuse = 0;
  decode_expect(run, "a call after it", 2, NULL);
  decode_expect(run, "an invalid call", 3, INVALID);
  synchronize_expect(run, "synchronize", run->deferred ? REFUSED : NULL);
  synchronize_expect(run, "synchronize again", NULL);
  refuse = 1;
  decode_expect(run, "a refused call", 2, run->deferred ? NULL : REFUSED);
  refuse = 0;
  download_expect(run, "a download", run->deferred ? REFUSED : NULL);
  download_expect(run, "a download again", NULL);
}

// A copy past 2^32 target samples is an invalid argument, refused before the
// call takes an earlier refusal.
static void check_wide_target(const Run *run) {
  refuse = 1;
  decode_expect(run, "a refused call", 2, run->deferred ? NULL : REFUSED);
  refuse = 0;
  decode_expect(run, "a call after it", 2, NULL);
  GeozlGpuCopy wide[2] = {copies[0], copies[1]};
  wide[1].destination = (size_t)1 << 33;
  GeozlGpuTarget big = run->target;
  big.bytes = ((size_t)1 << 33) + 4096;
  char error[256] = "";
  check(run, "a copy past 2^32 samples",
        geozl_gpu_decode(run->gpu, frames, 2, wide, 2, 2, 2, &big, NULL, NULL,
                         error, sizeof(error)),
        error, OUTSIDE);
  synchronize_expect(run, "synchronize", run->deferred ? REFUSED : NULL);
}

typedef struct {
  const Run *run;
  int status;
  char error[256];
} HeldCall;

static void *decode_held(void *opaque) {
  HeldCall *call = opaque;
  call->status = geozl_gpu_decode(call->run->gpu, frames, 2, copies, 2, 2, 2,
                                  &call->run->target, NULL, NULL, call->error,
                                  sizeof(call->error));
  // A decode that ends before the mock parks it still wakes the test.
  pthread_mutex_lock(&lock);
  hold = 0;
  held = 1;
  pthread_cond_broadcast(&moved);
  pthread_mutex_unlock(&lock);
  return NULL;
}

// Calls that overlap a decode fail at once, while alloc and free still work.
static void check_overlap(const Run *run) {
  HeldCall call = {run, 1, ""};
  pthread_mutex_lock(&lock);
  hold = 1;
  held = released = 0;
  pthread_mutex_unlock(&lock);
  pthread_t thread;
  if (pthread_create(&thread, NULL, decode_held, &call) != 0) {
    fprintf(stderr, "test_gpu_decode_mock: cannot start a thread\n");
    ++failures;
    return;
  }
  pthread_mutex_lock(&lock);
  while (!held)
    pthread_cond_wait(&moved, &lock);
  pthread_mutex_unlock(&lock);
  decode_expect(run, "an overlapping decode", 2, BUSY);
  synchronize_expect(run, "an overlapping synchronize", BUSY);
  char error[256] = "";
  GeozlGpuMemory *memory = geozl_gpu_alloc(run->gpu, 64, error, sizeof(error));
  check(run, "an alloc during a decode", memory == NULL, error, NULL);
  uint8_t byte;
  check(
      run, "a download during a decode",
      geozl_gpu_download(run->gpu, memory, 63, &byte, 1, error, sizeof(error)),
      error, BUSY);
  check(run, "a download without the decoder",
        geozl_gpu_download(NULL, memory, 63, &byte, 1, error, sizeof(error)),
        error, NULL);
  geozl_gpu_free(memory);
  pthread_mutex_lock(&lock);
  released = 1;
  pthread_cond_broadcast(&moved);
  pthread_mutex_unlock(&lock);
  pthread_join(thread, NULL);
  check(run, "the held decode", call.status, call.error, NULL);
  decode_expect(run, "a decode after it", 2, NULL);
  synchronize_expect(run, "synchronize after it", NULL);
}

// A 4-byte lanes frame is planned on the host and queued for its kernels.
static void check_lanes(const Run *run) {
  const size_t before = lanesBatches;
  const GeozlGpuCopy copy = {.frame = 0,
                             .sourceRow = FRAME_BYTES,
                             .sourceStep = 4,
                             .destinationRow = FRAME_BYTES,
                             .destinationStep = 4,
                             .width = FRAME_BYTES / 4,
                             .rows = 1};
  char error[256] = "";
  check(run, "a 4-byte lanes frame",
        geozl_gpu_decode(run->gpu, &lanesFrame, 1, &copy, 1, 4, 4, &run->target,
                         NULL, NULL, error, sizeof(error)),
        error, NULL);
  synchronize_expect(run, "synchronize after lanes", NULL);
  if (lanesBatches == before) {
    fprintf(stderr, "test_gpu_decode_mock: %s: lanes stayed on the host\n",
            run->device);
    ++failures;
  }
}

static void wavelet_expect(const Run *run, const char *step, const char *want) {
  const GeozlGpuCopy copy = {.frame = 0,
                             .sourceRow = FRAME_BYTES,
                             .sourceStep = 2,
                             .destinationRow = FRAME_BYTES,
                             .destinationStep = 2,
                             .width = FRAME_BYTES / 2,
                             .rows = 1};
  char error[256] = "";
  check(run, step,
        geozl_gpu_decode(run->gpu, &waveletFrame, 1, &copy, 1, 2, 2,
                         &run->target, NULL, NULL, error, sizeof(error)),
        error, want);
}

// The strips of a wavelet frame report when their round ends. No kernel runs
// here, test_gpu_decode.c compares the samples.
static void check_wavelet(const Run *run) {
  wavelet_expect(run, "a wavelet frame", NULL);
  synchronize_expect(run, "synchronize after wavelet", NULL);
  refuse = 1;
  wavelet_expect(run, "a refused wavelet frame",
                 run->deferred ? NULL : WAVELET_REFUSED);
  refuse = 0;
  wavelet_expect(run, "a wavelet frame after it", NULL);
  synchronize_expect(run, "synchronize after a refused wavelet frame",
                     run->deferred ? WAVELET_REFUSED : NULL);
  synchronize_expect(run, "synchronize again", NULL);
}

// A frame that only the CPU decodes. The caller frees its data.
static GeozlGpuFrame store_frame(const uint8_t *samples, size_t bytes,
                                 size_t count) {
  static const geozl_codec store = {.kind = GEOZL_OPENZL_STORE};
  const int dtype = bytes == 1   ? GEOZL_DT_U8
                    : bytes == 2 ? GEOZL_DT_U16
                    : bytes == 4 ? GEOZL_DT_U32
                                 : GEOZL_DT_U64;
  const size_t capacity = ZL_compressBound(count * bytes);
  GeozlGpuFrame frame = {malloc(capacity), 0, count * bytes};
  char error[256] = "out of memory";
  if (frame.data == NULL ||
      geozl_2d_compress_c(&store, 1, dtype, &count, 1, samples, NULL, 0,
                          (void *)frame.data, capacity, &frame.size, error,
                          sizeof(error)) != 0) {
    fprintf(stderr, "test_gpu_decode_mock: %s\n", error);
    exit(1);
  }
  return frame;
}

// Decodes on the CPU and compares every byte of the target with what the copies
// ask for. A row that one group takes has to be short, and most limits the
// groups, since a tall copy must not start idle ones for the others.
static void place_expect(const Run *run, const char *step, size_t bytes,
                         const GeozlGpuFrame *frames, size_t frameCount,
                         const uint8_t *const samples[],
                         const GeozlGpuCopy *copies, size_t copyCount,
                         size_t targetBytes, size_t most) {
  char error[256] = "";
  GeozlGpuMemory *memory =
      geozl_gpu_alloc(run->gpu, targetBytes, error, sizeof(error));
  uint8_t *want = calloc(1, targetBytes);
  if (memory == NULL || want == NULL) {
    fprintf(stderr, "test_gpu_decode_mock: out of memory\n");
    exit(1);
  }
  for (size_t i = 0; i < copyCount; ++i) {
    const GeozlGpuCopy *copy = &copies[i];
    for (size_t r = 0; r < copy->rows; ++r)
      for (size_t x = 0; x < copy->width; ++x)
        memcpy(want + copy->destination + r * copy->destinationRow +
                   x * copy->destinationStep,
               samples[copy->frame] + copy->source + r * copy->sourceRow +
                   x * copy->sourceStep,
               bytes);
  }
  const GeozlGpuTarget target = {geozl_gpu_pointer(memory), 0, targetBytes,
                                 NULL};
  placeGroups = placeHeight = placeWidth = 0;
  check(run, step,
        geozl_gpu_decode(run->gpu, frames, frameCount, copies, copyCount, bytes,
                         bytes == 16 ? 8 : bytes, &target, NULL, NULL, error,
                         sizeof(error)) != 0 ||
            geozl_gpu_synchronize(run->gpu, error, sizeof(error)) != 0,
        error, NULL);
  if (memcmp(target.memory, want, targetBytes) != 0 || placeWidth > 4096 ||
      placeHeight > 65535 || placeGroups > most) {
    fprintf(stderr,
            "test_gpu_decode_mock: %s, %s, %zu bytes: %s pixels, rows of %u, "
            "%u groups high, %zu groups\n",
            run->device, step, bytes,
            memcmp(target.memory, want, targetBytes) == 0 ? "right" : "wrong",
            (unsigned)placeWidth, placeHeight, placeGroups);
    ++failures;
  }
  free(want);
  geozl_gpu_free(memory);
}

// One row for each frame, as the bindings ask, around the width that is cut and
// with a sample between them so that nothing is aligned. Then copies with steps
// and with rows.
static void check_place(const Run *run, size_t bytes) {
  static const uint32_t sizes[] = {40001, 1, 1023, 1024, 1025, 2048, 9000, 16};
  enum { SIZES = sizeof(sizes) / sizeof(sizes[0]), SMALL = 250 };
  static uint8_t noise[40001 * 16 + SIZES * 16];
  for (size_t i = 0; i < sizeof(noise); ++i)
    noise[i] = (uint8_t)(i * 167 + i / 251);
  GeozlGpuFrame frames[SIZES - 1 + SMALL];
  const uint8_t *samples[SIZES - 1 + SMALL];
  GeozlGpuCopy copies[SIZES + SMALL];
  size_t count = 0, at = bytes;
  for (size_t f = 0; f < SIZES - 1 + SMALL; ++f) {
    const size_t k = f < SIZES ? f : SIZES - 1;
    samples[f] = noise + 16 * k;
    frames[f] = f == k ? store_frame(samples[f], bytes == 16 ? 8 : bytes,
                                     sizes[k] * (bytes == 16 ? 2 : 1))
                       : frames[k];
    copies[count++] = (GeozlGpuCopy){.frame = f,
                                     .sourceStep = bytes,
                                     .destination = at,
                                     .destinationStep = bytes,
                                     .width = sizes[k],
                                     .rows = 1};
    at += (sizes[k] + 1) * bytes;
  }
  // Every other sample of the frame of 9000 to every third one, and 37 columns
  // of the 90 rows that it has after them.
  copies[6].width = 4500;
  copies[6].sourceStep = 2 * bytes;
  copies[6].destinationStep = 3 * bytes;
  copies[6].destination = at;
  at += 3 * 4500 * bytes;
  copies[count++] = (GeozlGpuCopy){.frame = 6,
                                   .source = 5 * bytes,
                                   .sourceRow = 100 * bytes,
                                   .sourceStep = bytes,
                                   .destination = at,
                                   .destinationRow = 41 * bytes,
                                   .destinationStep = bytes,
                                   .width = 37,
                                   .rows = 90};
  at += 41 * 90 * bytes;
  place_expect(run, "rows and small frames", bytes, frames, SIZES - 1 + SMALL,
               samples, copies, count, at, 600);
  for (size_t k = 0; k < SIZES; ++k)
    free((void *)frames[k].data);
}

// A grid takes 65535 groups of four rows, so this copy needs two of them. The
// other one has two rows.
static void check_tall_copies(const Run *run) {
  enum { ROWS_OF_ONE = 300001 };
  static uint8_t noise[ROWS_OF_ONE];
  for (size_t i = 0; i < sizeof(noise); ++i)
    noise[i] = (uint8_t)(i * 167 + i / 251);
  const GeozlGpuFrame frame = store_frame(noise, 1, ROWS_OF_ONE);
  const uint8_t *const samples[] = {noise};
  const GeozlGpuCopy copies[] = {{.frame = 0,
                                  .sourceRow = 1,
                                  .sourceStep = 1,
                                  .destination = 5,
                                  .destinationRow = 2,
                                  .destinationStep = 1,
                                  .width = 1,
                                  .rows = ROWS_OF_ONE},
                                 {.frame = 0,
                                  .source = 3,
                                  .sourceRow = 7,
                                  .sourceStep = 1,
                                  .destination = 1,
                                  .destinationRow = 2,
                                  .destinationStep = 1,
                                  .width = 1,
                                  .rows = 2}};
  const size_t bytes = 5 + 2 * (size_t)ROWS_OF_ONE;
  place_expect(run, "a tall copy", 1, &frame, 1, samples, copies, 1, bytes,
               2 * 65535);
  place_expect(run, "a tall copy and a short one", 1, &frame, 1, samples,
               copies, 2, bytes, 2 * 75001);
  free((void *)frame.data);
}

// A frame that fails on the CPU says the same line as geozl_2d_decompress_c.
static void check_host_text(const Run *run) {
  const uint8_t samples[64] = {1, 2, 3};
  uint8_t decoded[64];
  GeozlGpuFrame frame = store_frame(samples, 1, sizeof(samples));
  frame.size -= 8;
  char reason[256] = "", want[300], error[512] = "";
  size_t size;
  check(run, "a cut frame on the CPU",
        geozl_2d_decompress_c(frame.data, frame.size, decoded, sizeof(decoded),
                              &size, 0, reason, sizeof(reason)) == 0,
        reason, NULL);
  snprintf(want, sizeof(want), "frame 0: OpenZL decode failed: %s", reason);
  const GeozlGpuCopy copy = {
      .sourceStep = 1, .destinationStep = 1, .width = 64, .rows = 1};
  check(run, "a cut frame",
        geozl_gpu_decode(run->gpu, &frame, 1, &copy, 1, 1, 1, &run->target,
                         NULL, NULL, error, sizeof(error)),
        error, want);
  check(run, "the whole text", strcmp(error, want) != 0, error, NULL);
  free((void *)frame.data);
}

// threads is a limit, so any number is good.
static void check_many_threads(const Run *run) {
  char error[256] = "";
  Run many = *run;
  many.gpu = geozl_gpu_create(run->type, 0, SIZE_MAX, 1 << 20, 0, error,
                              sizeof(error));
  check(run, "a decoder with every thread", many.gpu == NULL, error, NULL);
  if (many.gpu == NULL)
    return;
  decode_expect(&many, "a decode with every thread", 2, NULL);
  synchronize_expect(&many, "synchronize with every thread", NULL);
  geozl_gpu_destroy(many.gpu);
}

// A decoder downloads the memory of its own device and backend only.
static void check_other_devices(const Run *run) {
  const int other = run->type == GEOZL_GPU_DEVICE_CUDA ? GEOZL_GPU_DEVICE_HIP
                                                       : GEOZL_GPU_DEVICE_CUDA;
  const int devices[][2] = {{run->type, 1}, {other, 0}};
  for (size_t i = 0; i < 2; ++i) {
    char error[256] = "";
    GeozlGpu *gpu = geozl_gpu_create(devices[i][0], devices[i][1], 1, 1 << 20,
                                     0, error, sizeof(error));
    GeozlGpuMemory *memory =
        gpu == NULL ? NULL : geozl_gpu_alloc(gpu, 64, error, sizeof(error));
    check(run, "memory of another device", memory == NULL, error, NULL);
    if (memory == NULL) {
      geozl_gpu_destroy(gpu);
      return;
    }
    uint8_t byte;
    check(run, "a download from its device",
          geozl_gpu_download(gpu, memory, 63, &byte, 1, error, sizeof(error)),
          error, NULL);
    check(run, "a download from another device",
          geozl_gpu_download(run->gpu, memory, 63, &byte, 1, error,
                             sizeof(error)),
          error, OTHER_DEVICE);
    geozl_gpu_free(memory);
    geozl_gpu_destroy(gpu);
  }
}

// The mock backends cannot export.
static void check_export(const Run *run) {
  GeozlGpuExport out;
  const struct {
    GeozlGpu *gpu;
    GeozlGpuExport *out;
    const char *want;
  } calls[] = {{run->gpu, &out, NO_EXPORT},
               {NULL, &out, INVALID_EXPORT},
               {run->gpu, NULL, INVALID_EXPORT}};
  for (size_t i = 0; i < sizeof(calls) / sizeof(calls[0]); ++i) {
    char error[256] = "";
    out.handle = 0;
    GeozlGpuMemory *memory = geozl_gpu_alloc_export(
        calls[i].gpu, FRAME_BYTES, calls[i].out, error, sizeof(error));
    if (memory != NULL || strcmp(error, calls[i].want) != 0 ||
        (calls[i].out != NULL && out.handle != -1)) {
      fprintf(stderr,
              "test_gpu_decode_mock: %s, export %zu: memory %p, handle %d, "
              "\"%s\"\n",
              run->device, i, (void *)memory, (int)out.handle, error);
      ++failures;
    }
    geozl_gpu_free(memory);
  }
}

static void expect_memories(const Run *run, const char *step, int want) {
  const int got = atomic_load(&memories);
  if (got == want)
    return;
  fprintf(stderr, "test_gpu_decode_mock: %s, %s: %d allocations, want %d\n",
          run->device, step, got, want);
  ++failures;
}

// Metal gives a handle, so its offset stays apart. The others give addresses.
static void expect_tensor(const Run *run, const DLTensor *tensor, uint8_t *data,
                          size_t offset, int64_t count) {
  const int handle = run->type == GEOZL_GPU_DEVICE_METAL;
  if (count == 0)
    data = NULL, offset = 0;
  else if (!handle)
    data += offset;
  if (tensor->data == data &&
      tensor->byte_offset == (uint64_t)(handle ? offset : 0) &&
      tensor->device.device_type == run->type &&
      tensor->device.device_id == 1 && tensor->ndim == 1 &&
      tensor->shape[0] == count && tensor->strides[0] == 1 &&
      tensor->dtype.code == 1 && tensor->dtype.bits == 16 &&
      tensor->dtype.lanes == 1)
    return;
  fprintf(stderr, "test_gpu_decode_mock: %s: wrong tensor of %lld samples\n",
          run->device, (long long)count);
  ++failures;
}

static void *delete_versioned(void *object) {
  ((DLManagedTensorVersioned *)object)->deleter(object);
  return NULL;
}

// A consumer reads the pixels after the decoder and its caller are gone, and
// deletes from a thread of its own. Device 1 has to come out in the tensor.
static void check_dlpack(const Run *run) {
  const int before = atomic_load(&memories);
  char error[256] = "";
  GeozlGpu *gpu =
      geozl_gpu_create(run->type, 1, 1, 1 << 20, 0, error, sizeof(error));
  GeozlGpuMemory *memory =
      gpu == NULL ? NULL : geozl_gpu_alloc(gpu, 64, error, sizeof(error));
  check(run, "memory for DLPack", memory == NULL, error, NULL);
  if (memory == NULL) {
    geozl_gpu_destroy(gpu);
    return;
  }
  uint8_t *data = geozl_gpu_pointer(memory);
  data[16] = 42;
  DLManagedTensorVersioned *part =
      geozl_gpu_dlpack(memory, 16, 24, 1, 16, 1, error, sizeof(error));
  DLManagedTensor *whole =
      geozl_gpu_dlpack(memory, 0, 32, 1, 16, 0, error, sizeof(error));
  DLManagedTensorVersioned *empty =
      geozl_gpu_dlpack(memory, 64, 0, 1, 16, 1, error, sizeof(error));
  geozl_gpu_free(memory);
  geozl_gpu_destroy(gpu);
  if (run->type == GEOZL_GPU_DEVICE_VULKAN) {
    check(run, "Vulkan to DLPack", part || whole || empty, error, NULL);
    check(run, "Vulkan to DLPack", 1, error, NO_DLPACK);
    expect_memories(run, "after a refused export", before);
    return;
  }
  check(run, "three DLPack objects", !part || !whole || !empty, error, NULL);
  if (!part || !whole || !empty)
    return;
  expect_tensor(run, &part->dl_tensor, data, 16, 24);
  expect_tensor(run, &whole->dl_tensor, data, 0, 32);
  expect_tensor(run, &empty->dl_tensor, data, 64, 0);
  check(run, "the version",
        part->version.major != 1 || part->version.minor != 0 ||
            part->flags != 0,
        "", NULL);
  empty->deleter(empty);
  whole->deleter(whole);
  expect_memories(run, "with one object left", before + 1);
  check(run, "a sample after destroy", data[16] != 42, "", NULL);
  pthread_t thread;
  if (pthread_create(&thread, NULL, delete_versioned, part) != 0)
    delete_versioned(part);
  else
    pthread_join(thread, NULL);
  expect_memories(run, "after the last deleter", before);
}

enum { DELETERS = 4, OBJECTS = 256 };

static void *delete_all(void *objects) {
  for (size_t i = 0; i < OBJECTS; ++i)
    delete_versioned(((void **)objects)[i]);
  return NULL;
}

// The owner frees while consumers delete, and only the last one frees.
static void check_dlpack_threads(const Run *run) {
  if (run->type == GEOZL_GPU_DEVICE_VULKAN)
    return;
  const int before = atomic_load(&memories);
  static void *objects[DELETERS][OBJECTS];
  char error[256] = "";
  GeozlGpuMemory *memory = geozl_gpu_alloc(run->gpu, 64, error, sizeof(error));
  int failed = memory == NULL;
  for (size_t i = 0; i < DELETERS * OBJECTS && !failed; ++i) {
    void *object = geozl_gpu_dlpack(memory, 0, 64, 1, 8, 1, error, 256);
    objects[i / OBJECTS][i % OBJECTS] = object;
    failed = object == NULL;
  }
  check(run, "many DLPack objects", failed, error, NULL);
  if (failed)
    return;
  pthread_t threads[DELETERS];
  int started[DELETERS];
  for (size_t t = 0; t < DELETERS; ++t)
    started[t] = pthread_create(&threads[t], NULL, delete_all, objects[t]) == 0;
  geozl_gpu_free(memory);
  for (size_t t = 0; t < DELETERS; ++t) {
    if (started[t])
      pthread_join(threads[t], NULL);
    else
      delete_all(objects[t]);
  }
  expect_memories(run, "after every deleter", before);
}

// The largest count times two bytes wraps to two, which would fit.
static void check_dlpack_refusals(const Run *run) {
  char error[256] = "";
  GeozlGpuMemory *memory = geozl_gpu_alloc(run->gpu, 64, error, sizeof(error));
  const struct {
    GeozlGpuMemory *memory;
    size_t offset, count;
    uint8_t bits;
  } calls[] = {
      {NULL, 0, 1, 16},         {memory, 0, 1, 0},
      {memory, 0, 1, 12},       {memory, 1, 1, 16},
      {memory, 66, 0, 16},      {memory, 64, 1, 16},
      {memory, 0, 33, 16},      {memory, 2, SIZE_MAX / 2 + 2, 16},
      {memory, SIZE_MAX, 1, 8},
  };
  for (size_t i = 0; i < sizeof(calls) / sizeof(calls[0]); ++i) {
    const void *object =
        geozl_gpu_dlpack(calls[i].memory, calls[i].offset, calls[i].count, 1,
                         calls[i].bits, 1, error, sizeof(error));
    check(run, "an invalid DLPack export", object == NULL, error,
          INVALID_DLPACK);
  }
  geozl_gpu_free(memory);
}

// What the destructor needs from a PyCapsule.
typedef struct {
  const char *name;
  void *pointer;
} Capsule;

static int capsule_is_valid(void *capsule, const char *name) {
  return strcmp(((Capsule *)capsule)->name, name) == 0;
}

static void *capsule_get_pointer(void *capsule, const char *name) {
  (void)name;
  return ((Capsule *)capsule)->pointer;
}

// Only a capsule that nobody renamed still owns its object.
static void check_capsule(const Run *run) {
  if (run->type == GEOZL_GPU_DEVICE_VULKAN)
    return;
  int (*isValid)(void *, const char *) = capsule_is_valid;
  void *(*getPointer)(void *, const char *) = capsule_get_pointer;
  void *arguments[2];
  memcpy(&arguments[0], &isValid, sizeof(isValid));
  memcpy(&arguments[1], &getPointer, sizeof(getPointer));
  void *address = geozl_gpu_capsule_destructor(arguments[0], arguments[1]);
  void (*destroy)(void *);
  memcpy(&destroy, &address, sizeof(address));

  const int before = atomic_load(&memories);
  static const char *const names[] = {"dltensor", "dltensor_versioned"};
  for (int versioned = 0; versioned < 2; ++versioned) {
    for (int used = 0; used < 2; ++used) {
      char error[256] = "";
      GeozlGpuMemory *memory =
          geozl_gpu_alloc(run->gpu, 64, error, sizeof(error));
      void *object = geozl_gpu_dlpack(memory, 0, 64, 1, 8, versioned, error,
                                      sizeof(error));
      geozl_gpu_free(memory);
      check(run, "an object for a capsule", object == NULL, error, NULL);
      if (object == NULL)
        return;
      Capsule capsule = {used ? "used" : names[versioned], object};
      destroy(&capsule);
      expect_memories(run, "after the capsule", before + used);
      if (used && versioned)
        delete_versioned(object);
      else if (used)
        ((DLManagedTensor *)object)->deleter(object);
      expect_memories(run, "after its consumer", before);
    }
  }
}

int main(void) {
  uint16_t source[ROWS * WIDTH];
  for (size_t i = 0; i < ROWS * WIDTH; ++i)
    source[i] = (uint16_t)(1000 + i % 37);
  // Each frame sends its left half into one half of the target, so the copies
  // go through place.
  for (size_t f = 0; f < 2; ++f) {
    const size_t size =
        device_frame(data[f], sizeof(data[f]), source, 2, ROWS * WIDTH);
    if (size == 0) {
      fprintf(stderr, "test_gpu_decode_mock: cannot build a frame\n");
      return 1;
    }
    frames[f] = (GeozlGpuFrame){data[f], size, FRAME_BYTES};
    copies[f] = (GeozlGpuCopy){.frame = f,
                               .sourceRow = WIDTH * 2,
                               .sourceStep = 2,
                               .destination = f * WIDTH,
                               .destinationRow = WIDTH * 2,
                               .destinationStep = 2,
                               .width = WIDTH / 2,
                               .rows = ROWS};
  }
  uint32_t wide[FRAME_BYTES / 4];
  for (size_t i = 0; i < FRAME_BYTES / 4; ++i)
    wide[i] = (uint32_t)(1000 + i % 37);
  const size_t lanesSize =
      device_frame(lanesData, sizeof(lanesData), wide, 4, FRAME_BYTES / 4);
  if (lanesSize == 0) {
    fprintf(stderr, "test_gpu_decode_mock: cannot build a lanes frame\n");
    return 1;
  }
  lanesFrame = (GeozlGpuFrame){lanesData, lanesSize, FRAME_BYTES};
  const geozl_codec landsat = {.kind = GEOZL_CODEC_EC_LANDSAT_L2, .error = 9};
  const size_t shape[] = {8, ROWS * WIDTH / 64, 8};
  char problem[256];
  size_t waveletSize = 0;
  if (geozl_2d_compress_c(&landsat, 1, GEOZL_DT_U16, shape, 3, source, NULL, 0,
                          waveletData, sizeof(waveletData), &waveletSize,
                          problem, sizeof(problem)) != 0) {
    fprintf(stderr, "test_gpu_decode_mock: %s\n", problem);
    return 1;
  }
  waveletFrame = (GeozlGpuFrame){waveletData, waveletSize, FRAME_BYTES};

  static const struct {
    int type;
    const char *name;
    int deferred;
  } devices[] = {{GEOZL_GPU_DEVICE_CUDA, "cuda", 1},
                 {GEOZL_GPU_DEVICE_METAL, "metal", 0},
                 {GEOZL_GPU_DEVICE_VULKAN, "vulkan", 0},
                 {GEOZL_GPU_DEVICE_HIP, "hip", 1}};
  for (size_t d = 0; d < sizeof(devices) / sizeof(devices[0]); ++d) {
    char error[256] = "";
    Run run = {devices[d].name,
               devices[d].type,
               devices[d].deferred,
               geozl_gpu_create(devices[d].type, 0, 2, 1 << 20, 0, error,
                                sizeof(error)),
               {0}};
    GeozlGpuMemory *memory =
        run.gpu == NULL
            ? NULL
            : geozl_gpu_alloc(run.gpu, FRAME_BYTES, error, sizeof(error));
    if (memory == NULL) {
      fprintf(stderr, "test_gpu_decode_mock: %s: %s\n", run.device, error);
      geozl_gpu_destroy(run.gpu);
      return 1;
    }
    run.target =
        (GeozlGpuTarget){geozl_gpu_pointer(memory), 0, FRAME_BYTES, NULL};
    check_refusal(&run);
    check_failed_wait(&run);
    check_failed_call(&run);
    check_kept_refusal(&run);
    check_larger_call(&run);
    check_invalid_call(&run);
    check_wide_target(&run);
    check_overlap(&run);
    check_lanes(&run);
    check_wavelet(&run);
    for (size_t bytes = 1; bytes <= 16; bytes *= 2)
      check_place(&run, bytes);
    check_tall_copies(&run);
    check_host_text(&run);
    check_many_threads(&run);
    check_other_devices(&run);
    check_export(&run);
    check_dlpack(&run);
    check_dlpack_threads(&run);
    check_dlpack_refusals(&run);
    check_capsule(&run);
    geozl_gpu_free(memory);
    geozl_gpu_destroy(run.gpu);
    expect_memories(&run, "at the end", 0);
  }
  if (failures != 0)
    return 1;
  puts("test_gpu_decode_mock: ok");
  return 0;
}
