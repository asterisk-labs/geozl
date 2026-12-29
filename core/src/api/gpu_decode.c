#include "geozl/gpu.h"

#include "geozl/geozl.h"

#include "codec_list.h"
#include "legacy/legacy.h"
#include "openzl_error.h"
#include "runtime/codec.h"
#include "runtime/modules.h"
#include "runtime/platform.h"
#include "runtime/runtime_internal.h"

#include "openzl/decompress/decode_frameheader.h"
#include "openzl/zl_decompress.h"

#include <limits.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#define DECLARE_CODEC(NAME) extern const GeozlGpuCodec geozl_##NAME##_gpu_codec;
GEOZL_GPU_CODECS(DECLARE_CODEC)
#undef DECLARE_CODEC

#define LIST_CODEC(NAME) &geozl_##NAME##_gpu_codec,
static const GeozlGpuCodec *const codecs[] = {GEOZL_GPU_CODECS(LIST_CODEC)};
#undef LIST_CODEC

#define CODECS (sizeof(codecs) / sizeof(codecs[0]))

// A single-chunk frame ending in a GPU codec goes through capture. Its route
// is ROUTE_DEVICE plus the codec index. Other frames decode on the host before
// their samples are copied to the device.
// ROUTE_FAILED marks a frame that failed on the host when status was given.
enum { ROUTE_HOST, ROUTE_FALLBACK, ROUTE_FAILED, ROUTE_DEVICE };

enum { SOURCE_DEVICE, SOURCE_HOST, SOURCE_FALLBACK, SOURCES };

#define WIDTHS 5
// CUDA caps grid Y at 65535 and place covers four rows per group. Its threads
// step across a row 128 samples at a time, which must not wrap 32 bits.
#define PLACE_MAX_ROWS ((size_t)65535 * 4)
#define PLACE_MAX_WIDTH (UINT32_MAX - 128u)
// Only one group works on a row, so a single long row is cut at this width.
#define PLACE_ROW 1024u
// Device frames share 32-bit sample and byte offsets in their kernels.
#define DEVICE_BUDGET ((size_t)UINT32_MAX - 4096)
// Each host thread keeps a worker, so a huge count would use up the memory.
#define MAX_THREADS 1024

// check reads status after the batch finishes. Both are NULL when the batch has
// no kernel status to check.
typedef struct {
  GeozlGpuBatch *batch;
  int (*check)(const uint32_t *status, char *error, size_t errorCapacity);
  const uint32_t *status;
} Queued;

// Staging and queued device work for one call. Two waves let the host prepare
// the next call while CUDA or HIP runs the previous one on the same stream.
typedef struct {
  GeozlGpuArena staging;
  Queued *queued;
  size_t queuedCount;
  size_t queuedCapacity;
  GeozlGpuMemory *target;
} Wave;

typedef struct {
  ZL_DCtx *dctx;
  void *readers[CODECS];
  uint8_t *scratch;
  size_t scratchBytes;
  int ready;
} Worker;

struct GeozlGpu {
  GeozlGpuBackendId backend;
  int device;
  size_t threads;
  size_t maxDecodedBytes;
  int verify;
  GeozlGpuProgram *place[WIDTHS];
  GeozlGpuProgram *programs[CODECS][WIDTHS];
  GeozlGpuMemory *scratch;
  Worker *workers;
  Wave waves[2];
  size_t wave;
  void *stream;
  char refused[256];
  // Set while a decode or synchronize owns the waves and the refusal.
  atomic_int busy;
};

// Mirrors place_copy in runtime/slang/place.slang. Counts are samples.
typedef struct {
  uint32_t source;
  uint32_t sourceRow;
  uint32_t sourceStep;
  uint32_t destination;
  uint32_t destinationRow;
  uint32_t destinationStep;
  uint32_t width;
  uint32_t rows;
} PlaceCopy;

static const char *const placeKernels[] = {"place"};

static int backend_of(int deviceType, GeozlGpuBackendId *backend) {
  switch (deviceType) {
  case GEOZL_GPU_DEVICE_CUDA:
    *backend = GEOZL_GPU_BACKEND_CUDA;
    break;
  case GEOZL_GPU_DEVICE_METAL:
    *backend = GEOZL_GPU_BACKEND_METAL;
    break;
  case GEOZL_GPU_DEVICE_VULKAN:
    *backend = GEOZL_GPU_BACKEND_VULKAN;
    break;
  case GEOZL_GPU_DEVICE_HIP:
    *backend = GEOZL_GPU_BACKEND_HIP;
    break;
  case GEOZL_GPU_DEVICE_WEBGPU:
    *backend = GEOZL_GPU_BACKEND_WEBGPU;
    break;
  default:
    return 0;
  }
  return geozl_gpu_backend_available(*backend);
}

// CUDA and HIP queue work on the caller's stream and take device addresses.
static int has_streams(GeozlGpuBackendId backend) {
  return backend == GEOZL_GPU_BACKEND_CUDA || backend == GEOZL_GPU_BACKEND_HIP;
}

// Whether a call returns before its work ends. A page cannot wait for WebGPU.
static int returns_queued(GeozlGpuBackendId backend) {
  return has_streams(backend) || backend == GEOZL_GPU_BACKEND_WEBGPU;
}

// Whether kernels can write in the target. CUDA and HIP need its address
// aligned to 16 bytes, and Vulkan and WebGPU its offset.
static int writes_target(GeozlGpuBackendId backend,
                         const GeozlGpuTarget *target) {
  if (has_streams(backend))
    return ((uintptr_t)target->memory + target->offset) % 16 == 0;
  return backend != GEOZL_GPU_BACKEND_METAL && target->offset % 16 == 0;
}

static const GeozlGpuModule *find_module(GeozlGpuBackendId backend,
                                         const char *program, size_t width) {
  const char *kind = backend == GEOZL_GPU_BACKEND_CUDA     ? "ptx"
                     : backend == GEOZL_GPU_BACKEND_HIP    ? "hip"
                     : backend == GEOZL_GPU_BACKEND_VULKAN ? "spv"
                     : backend == GEOZL_GPU_BACKEND_WEBGPU ? "wgsl"
                                                           : "metal";
  char name[32];
  snprintf(name, sizeof(name), "%s%zu", program, width);
  for (size_t i = 0; i < geozl_gpu_module_count; ++i) {
    if (strcmp(geozl_gpu_modules[i].name, name) == 0 &&
        strcmp(geozl_gpu_modules[i].kind, kind) == 0)
      return &geozl_gpu_modules[i];
  }
  return NULL;
}

static int width_slot(size_t width) {
  switch (width) {
  case 1:
    return 0;
  case 2:
    return 1;
  case 4:
    return 2;
  case 8:
    return 3;
  case 16:
    return 4;
  default:
    return -1;
  }
}

// programs has one program per width, loaded on first use.
static GeozlGpuProgram *
load_program(GeozlGpu *gpu, GeozlGpuProgram *programs[WIDTHS], const char *name,
             size_t width, const char *const kernels[], size_t kernelCount,
             char *error, size_t errorCapacity) {
  GeozlGpuProgram **program = &programs[width_slot(width)];
  if (*program != NULL)
    return *program;
  const GeozlGpuModule *module = find_module(gpu->backend, name, width);
  if (module == NULL) {
    geozl_gpu_error(error, errorCapacity, "GPU kernels are missing");
    return NULL;
  }
  *program = geozl_gpu_program_create(gpu->backend, module->data, module->size,
                                      gpu->device, kernels, kernelCount, error,
                                      errorCapacity);
  return *program;
}

static GeozlGpuProgram *place_program(GeozlGpu *gpu, size_t sampleBytes,
                                      char *error, size_t errorCapacity) {
  return load_program(gpu, gpu->place, "place", sampleBytes, placeKernels, 1,
                      error, errorCapacity);
}

static void worker_destroy(Worker *worker) {
  ZL_DCtx_free(worker->dctx);
  for (size_t c = 0; c < CODECS; ++c) {
    if (worker->readers[c] != NULL)
      codecs[c]->reader_destroy(worker->readers[c]);
  }
  free(worker->scratch);
  *worker = (Worker){0};
}

// Without verification the compressed checksum is skipped as on the host.
static int worker_init(Worker *worker, int verify) {
  if (worker->ready)
    return 0;
  const ZL_TernaryParam check =
      verify ? ZL_TernaryParam_enable : ZL_TernaryParam_disable;
  int failed = 0;
  for (size_t c = 0; c < CODECS; ++c) {
    worker->readers[c] = codecs[c]->reader_create(verify);
    failed |= worker->readers[c] == NULL;
  }
  worker->dctx = ZL_DCtx_create();
  if (failed || worker->dctx == NULL ||
      ZL_isError(geozl_register_decoders(worker->dctx)) ||
      ZL_isError(
          ZL_DCtx_setParameter(worker->dctx, ZL_DParam_stickyParameters, 1)) ||
      ZL_isError(ZL_DCtx_setParameter(
          worker->dctx, ZL_DParam_checkCompressedChecksum, check)) ||
      ZL_isError(ZL_DCtx_setParameter(worker->dctx,
                                      ZL_DParam_checkContentChecksum, check))) {
    worker_destroy(worker);
    return 1;
  }
  worker->ready = 1;
  return 0;
}

int geozl_gpu_available(int deviceType) {
  GeozlGpuBackendId backend;
  return backend_of(deviceType, &backend);
}

GeozlGpu *geozl_gpu_create(int deviceType, int device, size_t threads,
                           size_t maxDecodedBytes, int verifyChecksums,
                           char *error, size_t errorCapacity) {
  if (error != NULL && errorCapacity != 0)
    error[0] = '\0';
  GeozlGpuBackendId backend;
  if (!backend_of(deviceType, &backend)) {
    geozl_gpu_error(error, errorCapacity, "GPU backend is not built in");
    return NULL;
  }
  if (device < 0) {
    geozl_gpu_error(error, errorCapacity, "invalid GPU device");
    return NULL;
  }
  if (maxDecodedBytes == 0) {
    geozl_gpu_error(error, errorCapacity, "invalid decoded byte limit");
    return NULL;
  }
  GeozlGpu *gpu = calloc(1, sizeof(*gpu));
  if (gpu == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  atomic_init(&gpu->busy, 0);
  gpu->backend = backend;
  gpu->device = device;
  gpu->threads = threads == 0            ? 1
                 : threads < MAX_THREADS ? threads
                                         : MAX_THREADS;
  gpu->maxDecodedBytes = maxDecodedBytes;
  gpu->verify = verifyChecksums != 0;
  gpu->workers = calloc(gpu->threads, sizeof(*gpu->workers));
  // The one-byte place program opens the device now, so a missing driver
  // fails here, and it owns the staging.
  GeozlGpuProgram *program =
      gpu->workers == NULL ? NULL : place_program(gpu, 1, error, errorCapacity);
  if (program == NULL) {
    if (gpu->workers == NULL)
      geozl_gpu_error(error, errorCapacity, "out of memory");
    geozl_gpu_destroy(gpu);
    return NULL;
  }
  geozl_gpu_arena_init(&gpu->waves[0].staging, program);
  geozl_gpu_arena_init(&gpu->waves[1].staging, program);
  return gpu;
}

// Finish a wave and retain a kernel error if this call already has one.
static int finish_wave(GeozlGpu *gpu, Wave *wave, int reported, char *error,
                       size_t errorCapacity) {
  char message[192] = "";
  int failed = 0;
  for (size_t i = 0; i < wave->queuedCount && !failed; ++i)
    failed = geozl_gpu_batch_wait(wave->queued[i].batch, message,
                                  sizeof(message)) != 0;
  for (size_t i = 0; i < wave->queuedCount && !failed; ++i) {
    const Queued *queued = &wave->queued[i];
    failed = queued->check != NULL &&
             queued->check(queued->status, message, sizeof(message)) != 0;
  }
  const int keep = failed && !reported && gpu->refused[0] == '\0';
  if (failed && (reported || keep))
    geozl_gpu_error(keep ? gpu->refused : error,
                    keep ? sizeof(gpu->refused) : errorCapacity, "%s", message);
  for (size_t i = 0; i < wave->queuedCount; ++i)
    geozl_gpu_batch_destroy(wave->queued[i].batch);
  wave->queuedCount = 0;
  geozl_gpu_memory_destroy(wave->target);
  wave->target = NULL;
  return failed;
}

static int finish_pending(GeozlGpu *gpu, int reported, char *error,
                          size_t errorCapacity) {
  const int failed =
      finish_wave(gpu, &gpu->waves[!gpu->wave], reported, error, errorCapacity);
  return finish_wave(gpu, &gpu->waves[gpu->wave], reported && !failed,
                     failed ? NULL : error, failed ? 0 : errorCapacity) ||
         failed;
}

static int take_refused(GeozlGpu *gpu, char *error, size_t errorCapacity) {
  if (gpu->refused[0] == '\0')
    return 0;
  geozl_gpu_error(error, errorCapacity, "%s", gpu->refused);
  gpu->refused[0] = '\0';
  return 1;
}

// A decode can find the failure of an earlier call, and has to say that it is
// not its own. synchronize and download report nothing else.
static int earlier_failure(char *error, size_t errorCapacity,
                           const char *message) {
  return geozl_gpu_error(error, errorCapacity, "in an earlier call, %s",
                         message);
}

// An overlapping call fails instead of sharing the waves. alloc and free touch
// no decoder state, so they stay outside.
static int enter(GeozlGpu *gpu, char *error, size_t errorCapacity) {
  if (atomic_exchange(&gpu->busy, 1) == 0)
    return 0;
  return geozl_gpu_error(error, errorCapacity,
                         "GPU decoder is serving another call");
}

static void leave(GeozlGpu *gpu) { atomic_store(&gpu->busy, 0); }

// Waves overlap only on one stream, which keeps them in order.
static int begin_wave(GeozlGpu *gpu, void *stream, char *error,
                      size_t errorCapacity) {
  if (take_refused(gpu, error, errorCapacity))
    return 1;
  const int overlap =
      has_streams(gpu->backend) &&
      (gpu->waves[gpu->wave].queuedCount == 0 || stream == gpu->stream);
  gpu->stream = stream;
  if (!overlap)
    return finish_pending(gpu, 1, error, errorCapacity);
  if (finish_wave(gpu, &gpu->waves[!gpu->wave], 1, error, errorCapacity) != 0) {
    finish_pending(gpu, 0, NULL, 0);
    return 1;
  }
  gpu->wave = !gpu->wave;
  return 0;
}

void geozl_gpu_destroy(GeozlGpu *gpu) {
  if (gpu == NULL)
    return;
  finish_pending(gpu, 0, NULL, 0);
  free(gpu->waves[0].queued);
  free(gpu->waves[1].queued);
  geozl_gpu_memory_destroy(gpu->scratch);
  if (gpu->place[0] != NULL) {
    geozl_gpu_arena_destroy(&gpu->waves[0].staging);
    geozl_gpu_arena_destroy(&gpu->waves[1].staging);
  }
  if (gpu->workers != NULL) {
    for (size_t i = 0; i < gpu->threads; ++i)
      worker_destroy(&gpu->workers[i]);
  }
  free(gpu->workers);
  for (size_t c = 0; c < CODECS; ++c) {
    for (size_t i = 0; i < WIDTHS; ++i)
      geozl_gpu_program_destroy(gpu->programs[c][i]);
  }
  for (size_t i = 0; i < WIDTHS; ++i)
    geozl_gpu_program_destroy(gpu->place[i]);
  free(gpu);
}

int geozl_gpu_synchronize(GeozlGpu *gpu, char *error, size_t errorCapacity) {
  if (error != NULL && errorCapacity != 0)
    error[0] = '\0';
  if (gpu == NULL)
    return geozl_gpu_error(error, errorCapacity, "invalid GPU decoder");
  if (enter(gpu, error, errorCapacity) != 0)
    return 1;
  int failed = 1;
  if (take_refused(gpu, error, errorCapacity))
    finish_pending(gpu, 0, NULL, 0);
  else
    failed = finish_pending(gpu, 1, error, errorCapacity);
  leave(gpu);
  return failed;
}

GeozlGpuMemory *geozl_gpu_alloc(GeozlGpu *gpu, size_t bytes, char *error,
                                size_t errorCapacity) {
  if (error != NULL && errorCapacity != 0)
    error[0] = '\0';
  if (gpu == NULL) {
    geozl_gpu_error(error, errorCapacity, "invalid GPU decoder");
    return NULL;
  }
  return geozl_gpu_memory_create(gpu->place[0], bytes, error, errorCapacity);
}

GeozlGpuMemory *geozl_gpu_alloc_export(GeozlGpu *gpu, size_t bytes,
                                       GeozlGpuExport *out, char *error,
                                       size_t errorCapacity) {
  if (out != NULL)
    *out = (GeozlGpuExport){.handle = -1};
  if (error != NULL && errorCapacity != 0)
    error[0] = '\0';
  if (gpu == NULL || out == NULL) {
    geozl_gpu_error(error, errorCapacity, "invalid GPU export");
    return NULL;
  }
  return geozl_gpu_memory_create_export(gpu->place[0], bytes, out, error,
                                        errorCapacity);
}

void *geozl_gpu_pointer(const GeozlGpuMemory *memory) {
  return geozl_gpu_memory_data(memory);
}

void geozl_gpu_free(GeozlGpuMemory *memory) {
  geozl_gpu_memory_destroy(memory);
}

int geozl_gpu_download(GeozlGpu *gpu, const GeozlGpuMemory *memory,
                       size_t offset, void *dst, size_t bytes, char *error,
                       size_t errorCapacity) {
  if (error != NULL && errorCapacity != 0)
    error[0] = '\0';
  if (memory == NULL || offset > memory->bytes ||
      bytes > memory->bytes - offset || (dst == NULL && bytes != 0))
    return geozl_gpu_error(error, errorCapacity, "invalid GPU download");
  if (gpu == NULL)
    return geozl_gpu_memory_download(memory, offset, dst, bytes, error,
                                     errorCapacity);
  if (memory->ops != gpu->place[0]->ops ||
      memory->device != gpu->place[0]->device)
    return geozl_gpu_error(error, errorCapacity,
                           "GPU memory belongs to another device");
  if (enter(gpu, error, errorCapacity) != 0)
    return 1;
  int failed = 1;
  if (take_refused(gpu, error, errorCapacity))
    finish_pending(gpu, 0, NULL, 0);
  else if (finish_pending(gpu, 1, error, errorCapacity) == 0)
    failed = geozl_gpu_memory_download(memory, offset, dst, bytes, error,
                                       errorCapacity) != 0;
  leave(gpu);
  return failed;
}

static int advance_within_frame(size_t *offset, size_t bytes,
                                size_t frameSize) {
  if (*offset > frameSize || bytes > frameSize - *offset)
    return 0;
  *offset += bytes;
  return 1;
}

static int first_chunk_is_last(const GeozlGpuFrame *frame,
                               const DFH_Struct *header, size_t chunkStart,
                               size_t chunkHeaderSize) {
  size_t end = chunkStart;
  if (!advance_within_frame(&end, chunkHeaderSize, frame->size) ||
      !advance_within_frame(&end, header->totalTHSize, frame->size))
    return 0;
  for (size_t i = 0; i < VECTOR_SIZE(header->storedStreamSizes); ++i) {
    if (!advance_within_frame(&end, VECTOR_AT(header->storedStreamSizes, i),
                              frame->size))
      return 0;
  }
  if ((FrameInfo_hasContentChecksum(header->frameinfo) &&
       !advance_within_frame(&end, 4, frame->size)) ||
      (FrameInfo_hasCompressedChecksum(header->frameinfo) &&
       !advance_within_frame(&end, 4, frame->size)))
    return 0;
  return end < frame->size && ((const uint8_t *)frame->data)[end] == 0;
}

static int has_kernels(size_t width) {
  unsigned widths = 0;
  for (size_t c = 0; c < CODECS; ++c)
    widths |= codecs[c]->widths;
  return (widths & width) != 0;
}

// The caller passes the same header for every frame.
static int route_of(DFH_Struct *header, const GeozlGpuFrame *frame,
                    size_t sampleBytes, GeozlGpuBackendId backend) {
  const ZL_Report frameHeader =
      DFH_decodeFrameHeader(header, frame->data, frame->size);
  if (ZL_isError(frameHeader) ||
      (size_t)ZL_validResult(frameHeader) > frame->size)
    return ROUTE_HOST;
  const size_t used = (size_t)ZL_validResult(frameHeader);
  const ZL_Report chunk = DFH_decodeChunkHeader(
      header, (const uint8_t *)frame->data + used, frame->size - used);
  if (ZL_isError(chunk) ||
      !first_chunk_is_last(frame, header, used, (size_t)ZL_validResult(chunk)))
    return ROUTE_HOST;
  // Codec headers follow the chunk header, which first_chunk_is_last bounded.
  const uint8_t *codecHeaders =
      (const uint8_t *)frame->data + used + (size_t)ZL_validResult(chunk);
  const size_t count = VECTOR_SIZE(header->nodes);
  if (count == 0)
    return ROUTE_HOST;
  // OpenZL lists the last codec applied on decode at the end.
  const DFH_NodeInfo *node = &VECTOR_AT(header->nodes, count - 1);
  if (node->trpid.trt != trt_custom)
    return ROUTE_HOST;
  size_t c = 0;
  while (c < CODECS && codecs[c]->ctid != node->trpid.trid)
    ++c;
  if (c == CODECS || (codecs[c]->widths & sampleBytes) == 0)
    return ROUTE_HOST;
  if (codecs[c]->needs_host != NULL && node->trhStart <= header->totalTHSize &&
      node->trhSize <= header->totalTHSize - node->trhStart &&
      codecs[c]->needs_host(codecHeaders + node->trhStart, node->trhSize,
                            sampleBytes, frame->decodedBytes, backend))
    return ROUTE_HOST;
  return ROUTE_DEVICE + (int)c;
}

static size_t round_up(size_t value, size_t to) {
  return value > SIZE_MAX - (to - 1) ? SIZE_MAX : (value + to - 1) / to * to;
}

static int add_size(size_t *total, size_t value) {
  if (value > SIZE_MAX - *total)
    return 1;
  *total += value;
  return 0;
}

// Last byte past a strided rectangle starting at offset, or SIZE_MAX.
static size_t span_end(size_t offset, size_t rows, size_t rowBytes,
                       size_t width, size_t stepBytes, size_t sampleBytes) {
  size_t end = offset;
  if ((rows > 1 && rowBytes > (SIZE_MAX - end) / (rows - 1)))
    return SIZE_MAX;
  end += rows > 1 ? (rows - 1) * rowBytes : 0;
  if (width > 1 && stepBytes > (SIZE_MAX - end) / (width - 1))
    return SIZE_MAX;
  end += width > 1 ? (width - 1) * stepBytes : 0;
  return end > SIZE_MAX - sampleBytes ? SIZE_MAX : end + sampleBytes;
}

static int copies_valid(const GeozlGpuFrame frames[], size_t frameCount,
                        const GeozlGpuCopy copies[], size_t copyCount,
                        size_t sampleBytes, size_t targetBytes) {
  for (size_t i = 0; i < copyCount; ++i) {
    const GeozlGpuCopy *copy = &copies[i];
    // place addresses the target in 32-bit samples.
    const size_t end =
        span_end(copy->destination, copy->rows, copy->destinationRow,
                 copy->width, copy->destinationStep, sampleBytes);
    if (copy->frame >= frameCount || copy->width == 0 || copy->rows == 0 ||
        copy->width > PLACE_MAX_WIDTH ||
        (copy->rows > 1 && copy->destinationRow == 0) ||
        (copy->width > 1 && copy->destinationStep == 0) ||
        copy->source % sampleBytes != 0 || copy->sourceRow % sampleBytes != 0 ||
        copy->sourceStep % sampleBytes != 0 ||
        copy->destination % sampleBytes != 0 ||
        copy->destinationRow % sampleBytes != 0 ||
        copy->destinationStep % sampleBytes != 0 ||
        span_end(copy->source, copy->rows, copy->sourceRow, copy->width,
                 copy->sourceStep,
                 sampleBytes) > frames[copy->frame].decodedBytes ||
        end > targetBytes || end / sampleBytes > UINT32_MAX)
      return 0;
  }
  return 1;
}

// bases gives each frame's byte offset in its decode buffer. members gives
// its slot in the codec job before host fallbacks remove frames.
typedef struct {
  const GeozlGpuFrame *frames;
  uint8_t *routes;
  const size_t *bases;
  const size_t *members;
  GeozlGpuJob *jobs;
  uint8_t *host;
  uint8_t *fallback;
  const size_t *list; // frames to run, or NULL for all
  size_t count;
  uint8_t *status;
  size_t elementBytes;
  size_t sampleBytes;
  atomic_size_t next;
  atomic_int failed;
  atomic_int legacy; // carry a worker's notice to the calling thread
  pthread_mutex_t lock;
  size_t errorFrame;
  char error[288];
} Pass;

typedef struct {
  Pass *pass;
  Worker *worker;
  int threaded;
} PassThread;

static int width_ok(size_t width, size_t elementBytes, size_t sampleBytes) {
  return width == elementBytes || width == sampleBytes;
}

static int host_decode(Worker *worker, const GeozlGpuFrame *frame, void *dst,
                       size_t elementBytes, size_t sampleBytes, char *error,
                       size_t errorCapacity) {
  ZL_OutputInfo info;
  const ZL_Report report = ZL_DCtx_decompressTyped(
      worker->dctx, &info, dst, frame->decodedBytes, frame->data, frame->size);
  if (ZL_isError(report)) {
    char reason[256];
    geozl_openzl_error(reason, sizeof(reason), report,
                       ZL_DCtx_getErrorContextString(worker->dctx, report));
    return geozl_gpu_error(error, errorCapacity, "OpenZL decode failed: %s",
                           reason);
  }
  if (info.type != ZL_Type_numeric ||
      !width_ok(info.fixedWidth, elementBytes, sampleBytes) ||
      info.decompressedByteSize != frame->decodedBytes)
    return geozl_gpu_error(error, errorCapacity,
                           "frame decodes to unexpected output");
  return 0;
}

static void fail_frame(Pass *pass, size_t frame, const char *message) {
  pthread_mutex_lock(&pass->lock);
  if (!atomic_load(&pass->failed) || frame < pass->errorFrame) {
    pass->errorFrame = frame;
    snprintf(pass->error, sizeof(pass->error), "%s", message);
  }
  atomic_store(&pass->failed, 1);
  pthread_mutex_unlock(&pass->lock);
}

// With status, a failed frame is marked and the other frames continue.
static void reject_frame(Pass *pass, size_t frame, const char *message) {
  if (pass->status == NULL) {
    fail_frame(pass, frame, message);
    return;
  }
  pass->status[frame] = 1;
  pass->routes[frame] = ROUTE_FAILED;
}

// The GPU decodes frames of a single codec. A frame with another one around it
// falls back to the host. An invalid capture is bad codec metadata and must not
// be handed to another decoder path.
static void capture_frame(Pass *pass, Worker *worker, size_t i) {
  const GeozlGpuFrame *frame = &pass->frames[i];
  if (worker->scratchBytes < frame->decodedBytes) {
    free(worker->scratch);
    worker->scratchBytes = 0;
    worker->scratch = malloc(frame->decodedBytes);
    if (worker->scratch == NULL) {
      fail_frame(pass, i, "out of memory");
      return;
    }
    worker->scratchBytes = frame->decodedBytes;
  }
  const size_t c = pass->routes[i] - ROUTE_DEVICE;
  const GeozlGpuCapture captured = codecs[c]->capture(
      &pass->jobs[c], pass->members[i], worker->readers[c], worker->scratch);
  if (captured == GEOZL_GPU_CAPTURE_HOST)
    pass->routes[i] = ROUTE_FALLBACK;
  else if (captured != GEOZL_GPU_CAPTURE_DEVICE)
    reject_frame(pass, i, "invalid compressed frame");
}

static void *run_pass(void *opaque) {
  PassThread *thread = opaque;
  Pass *pass = thread->pass;
  char message[sizeof(pass->error)];
  for (;;) {
    const size_t next = atomic_fetch_add(&pass->next, 1);
    if (next >= pass->count || atomic_load(&pass->failed))
      break;
    const size_t i = pass->list != NULL ? pass->list[next] : next;
    if (pass->routes[i] >= ROUTE_DEVICE) {
      capture_frame(pass, thread->worker, i);
      continue;
    }
    uint8_t *memory =
        pass->routes[i] == ROUTE_HOST ? pass->host : pass->fallback;
    if (host_decode(thread->worker, &pass->frames[i], memory + pass->bases[i],
                    pass->elementBytes, pass->sampleBytes, message,
                    sizeof(message)) != 0)
      reject_frame(pass, i, message);
  }
  if (geozl_legacy_notice() != NULL)
    atomic_store(&pass->legacy, 1);
  return NULL;
}

// Workers take frames in order from a shared counter, so slow host frames do
// not leave threads idle. A worker without a thread runs on this one.
static int run_frames(GeozlGpu *gpu, Pass *pass, char *error,
                      size_t errorCapacity) {
  size_t threads = gpu->threads < pass->count ? gpu->threads : pass->count;
  PassThread *workers = calloc(threads, sizeof(*workers));
  pthread_t *handles = calloc(threads, sizeof(*handles));
  if (workers == NULL || handles == NULL) {
    free(workers);
    free(handles);
    return geozl_gpu_error(error, errorCapacity, "out of memory");
  }
  for (size_t i = 0; i < threads; ++i) {
    if (worker_init(&gpu->workers[i], gpu->verify) != 0) {
      threads = i;
      break;
    }
  }
  if (threads == 0) {
    free(workers);
    free(handles);
    return geozl_gpu_error(error, errorCapacity,
                           "cannot create the frame decoders");
  }
  for (size_t i = 0; i < threads; ++i) {
    workers[i] = (PassThread){pass, &gpu->workers[i], 0};
    workers[i].threaded =
        i != 0 && pthread_create(&handles[i], NULL, run_pass, &workers[i]) == 0;
  }
  run_pass(&workers[0]);
  for (size_t i = 1; i < threads; ++i) {
    if (workers[i].threaded)
      pthread_join(handles[i], NULL);
    else
      run_pass(&workers[i]);
  }
  free(handles);
  free(workers);
  if (atomic_load(&pass->legacy))
    geozl_legacy_mark();
  if (atomic_load(&pass->failed))
    return geozl_gpu_error(error, errorCapacity, "frame %zu: %s",
                           pass->errorFrame, pass->error);
  return 0;
}

typedef struct {
  GeozlGpuMemory *memory;
  void *host;
  size_t offset;
  size_t bytes;
  PlaceCopy *copies;
  size_t copyCount;
  size_t rowsPerCopy; // a multiple of 4
} PlaceSource;

static int queue(Wave *wave, Queued queued, const GeozlGpuDispatch dispatches[],
                 size_t dispatchCount, void *stream, char *error,
                 size_t errorCapacity) {
  if (queued.batch == NULL)
    return 1;
  if (wave->queuedCount == wave->queuedCapacity) {
    const size_t capacity = 2 * wave->queuedCapacity + 8;
    Queued *grown = realloc(wave->queued, capacity * sizeof(*grown));
    if (grown == NULL) {
      geozl_gpu_batch_destroy(queued.batch);
      return geozl_gpu_error(error, errorCapacity, "out of memory");
    }
    wave->queued = grown;
    wave->queuedCapacity = capacity;
  }
  wave->queued[wave->queuedCount++] = queued;
  return geozl_gpu_batch_enqueue(queued.batch, dispatches, dispatchCount,
                                 stream, error, errorCapacity);
}

// Work that still uses the old scratch is already queued on stream, so a pool
// frees it and allocates the new one on that stream, without waiting.
static int ensure_scratch(GeozlGpu *gpu, size_t bytes, void *stream,
                          char *error, size_t errorCapacity) {
  if (gpu->scratch != NULL && gpu->scratch->bytes >= bytes)
    return 0;
  size_t grown = bytes <= SIZE_MAX - bytes / 4 ? bytes + bytes / 4 : bytes;
  const size_t limit = geozl_gpu_program_buffer_limit(gpu->place[0]);
  if (grown > limit)
    grown = bytes > limit ? bytes : limit;
  if (has_streams(gpu->backend) && geozl_gpu_memory_ordered(gpu->place[0])) {
    geozl_gpu_memory_destroy_on(gpu->scratch, stream);
    gpu->scratch = geozl_gpu_memory_create_on(gpu->place[0], grown, stream,
                                              error, errorCapacity);
    return gpu->scratch == NULL;
  }
  char earlier[192];
  if (finish_pending(gpu, 1, earlier, sizeof(earlier)) != 0)
    return earlier_failure(error, errorCapacity, earlier);
  geozl_gpu_memory_destroy(gpu->scratch);
  gpu->scratch =
      geozl_gpu_memory_create(gpu->place[0], grown, error, errorCapacity);
  return gpu->scratch == NULL;
}

static int is_long_row(const GeozlGpuCopy *copy) {
  return copy->rows == 1 && copy->width > PLACE_ROW;
}

// Converts a copy to samples. A long row becomes rows of PLACE_ROW samples and
// their rest, and copies taller than rowsPerCopy become several.
static int add_place_copies(PlaceSource *source, const GeozlGpuCopy *copy,
                            size_t frameBase, size_t sampleBytes) {
  const size_t from = frameBase + copy->source, to = copy->destination;
  const size_t fromEnd = span_end(from, copy->rows, copy->sourceRow,
                                  copy->width, copy->sourceStep, sampleBytes);
  const size_t toEnd =
      span_end(to, copy->rows, copy->destinationRow, copy->width,
               copy->destinationStep, sampleBytes);
  if (fromEnd / sampleBytes > UINT32_MAX || toEnd / sampleBytes > UINT32_MAX)
    return 1;
  PlaceCopy piece = {
      (uint32_t)(from / sampleBytes),
      copy->rows > 1 ? (uint32_t)(copy->sourceRow / sampleBytes) : 0,
      copy->width > 1 ? (uint32_t)(copy->sourceStep / sampleBytes) : 0,
      (uint32_t)(to / sampleBytes),
      copy->rows > 1 ? (uint32_t)(copy->destinationRow / sampleBytes) : 0,
      copy->width > 1 ? (uint32_t)(copy->destinationStep / sampleBytes) : 0,
      copy->width,
      copy->rows,
  };
  if (is_long_row(copy)) {
    PlaceCopy rest = piece;
    piece.sourceRow = PLACE_ROW * piece.sourceStep;
    piece.destinationRow = PLACE_ROW * piece.destinationStep;
    piece.width = PLACE_ROW;
    piece.rows = copy->width / PLACE_ROW;
    rest.source += piece.rows * piece.sourceRow;
    rest.destination += piece.rows * piece.destinationRow;
    rest.width = copy->width % PLACE_ROW;
    if (rest.width != 0)
      source->copies[source->copyCount++] = rest;
  }
  const uint32_t most = (uint32_t)source->rowsPerCopy;
  for (uint32_t left = piece.rows; left != 0; left -= piece.rows) {
    piece.rows = left < most ? left : most;
    source->copies[source->copyCount++] = piece;
    piece.source += piece.rows * piece.sourceRow;
    piece.destination += piece.rows * piece.destinationRow;
  }
  return 0;
}

typedef struct {
  size_t start;
  size_t end;
} DirectSpan;

static int direct_span_order(const void *a, const void *b) {
  const size_t x = ((const DirectSpan *)a)->start;
  const size_t y = ((const DirectSpan *)b)->start;
  return x < y ? -1 : x > y;
}

// Direct output needs one full, contiguous, non-overlapping copy per device
// frame, with target byte offsets that fit the kernels. Sets the destination
// of device frames only.
static int direct_targets(const GeozlGpuFrame frames[], size_t frameCount,
                          const uint8_t routes[], const GeozlGpuCopy copies[],
                          size_t copyCount, size_t sampleBytes,
                          size_t destinations[]) {
  DirectSpan *spans = malloc(copyCount * sizeof(*spans));
  if (spans == NULL)
    return 0;
  for (size_t i = 0; i < frameCount; ++i) {
    if (routes[i] >= ROUTE_DEVICE)
      destinations[i] = SIZE_MAX;
  }
  size_t used = 0;
  int direct = 1;
  for (size_t i = 0; direct && i < copyCount; ++i) {
    const GeozlGpuCopy *copy = &copies[i];
    if (routes[copy->frame] < ROUTE_DEVICE)
      continue;
    const size_t decoded = frames[copy->frame].decodedBytes;
    const size_t rowBytes = (size_t)copy->width * sampleBytes;
    direct = destinations[copy->frame] == SIZE_MAX && copy->source == 0 &&
             (copy->width == 1 || (copy->sourceStep == sampleBytes &&
                                   copy->destinationStep == sampleBytes)) &&
             (copy->rows == 1 || (copy->sourceRow == rowBytes &&
                                  copy->destinationRow == rowBytes)) &&
             copy->rows <= decoded / rowBytes &&
             rowBytes * copy->rows == decoded && decoded <= DEVICE_BUDGET &&
             copy->destination <= DEVICE_BUDGET - decoded;
    if (direct) {
      destinations[copy->frame] = copy->destination;
      spans[used++] =
          (DirectSpan){copy->destination, copy->destination + decoded};
    }
  }
  for (size_t i = 0; direct && i < frameCount; ++i)
    direct = routes[i] < ROUTE_DEVICE || destinations[i] != SIZE_MAX;
  if (direct) {
    qsort(spans, used, sizeof(*spans), direct_span_order);
    for (size_t i = 1; direct && i < used; ++i)
      direct = spans[i].start >= spans[i - 1].end;
  }
  free(spans);
  return direct;
}

// SOURCES when there is nothing to place, after a failure or direct output.
static int source_of(int route, int direct) {
  if (route == ROUTE_HOST)
    return SOURCE_HOST;
  if (route == ROUTE_FALLBACK)
    return SOURCE_FALLBACK;
  return route == ROUTE_FAILED || direct ? SOURCES : SOURCE_DEVICE;
}

// Packs the frames still on the device into their jobs, in call order. Each job
// writes its samples back to back, unless bases already holds direct targets.
static void pack_jobs(GeozlGpuJob jobs[], const GeozlGpuFrame frames[],
                      size_t frameCount, const uint8_t routes[],
                      const size_t members[], size_t bases[], int direct) {
  for (size_t c = 0; c < CODECS; ++c)
    jobs[c].frameCount = jobs[c].outputBytes = 0;
  for (size_t i = 0; i < frameCount; ++i) {
    if (routes[i] < ROUTE_DEVICE)
      continue;
    GeozlGpuJob *job = &jobs[routes[i] - ROUTE_DEVICE];
    if (!direct)
      bases[i] = job->outputBytes;
    job->outputBytes += frames[i].decodedBytes;
    GeozlGpuJobFrame frame = job->frames[members[i]];
    frame.outputBase = bases[i] / job->elementBytes;
    job->frameIds[job->frameCount] = i;
    job->frames[job->frameCount++] = frame;
  }
}

static GeozlGpuBuffer external(const GeozlGpuMemory *memory, size_t offset,
                               size_t bytes, size_t elementBytes) {
  return (GeozlGpuBuffer){.bytes = bytes,
                          .elementBytes = elementBytes,
                          .flags = GEOZL_GPU_EXTERNAL,
                          .alias = -1,
                          .memory = memory,
                          .memoryOffset = offset};
}

// The scratch that the samples of a job take, enough for each of its batches.
// Direct ones need it only for a codec's temporary space.
static size_t result_bytes(const GeozlGpuWork *work, int direct) {
  size_t bytes = 0;
  for (; work != NULL; work = work->next) {
    if ((!direct || work->temporary >= 0) && work->resultBytes > bytes)
      bytes = work->resultBytes;
  }
  return bytes;
}

// Gives memory to the buffers that the batches of a job share.
static void bind_shared(const GeozlGpuWork *work, const GeozlGpuMemory *memory,
                        size_t offset) {
  for (size_t i = 0; i < work->bufferCount; ++i) {
    GeozlGpuBuffer *buffer = &work->buffers[i];
    if ((buffer->flags & GEOZL_GPU_EXTERNAL) == 0 || buffer->memory != NULL)
      continue;
    buffer->memory = memory;
    buffer->memoryOffset += offset;
  }
}

// Arguments are checked before begin_wave, so an invalid call reports its own
// error and leaves earlier work and its failures to the next call.
static int decode(GeozlGpu *gpu, const GeozlGpuFrame frames[],
                  size_t frameCount, const GeozlGpuCopy copies[],
                  size_t copyCount, size_t sampleBytes, size_t elementBytes,
                  const GeozlGpuTarget *target, const uint8_t forceHost[],
                  uint8_t status[], char *error, size_t errorCapacity) {
  if (frames == NULL || frameCount == 0 || frameCount > UINT32_MAX ||
      (copies == NULL && copyCount != 0) || width_slot(sampleBytes) < 0 ||
      elementBytes == 0 || sampleBytes % elementBytes != 0 || target == NULL ||
      target->memory == NULL || target->bytes == 0 ||
      target->offset > SIZE_MAX - target->bytes)
    return geozl_gpu_error(error, errorCapacity, "invalid GPU decode input");
  // The target offset must also meet the backend's buffer alignment.
  int aligned =
      target->offset % sampleBytes == 0 &&
      target->offset % geozl_gpu_program_alignment(gpu->place[0]) == 0;
  if (has_streams(gpu->backend)) {
    const uintptr_t memory = (uintptr_t)target->memory;
    aligned = target->offset <= UINTPTR_MAX - memory &&
              (memory + target->offset) % sampleBytes == 0;
  }
  if (!aligned)
    return geozl_gpu_error(error, errorCapacity, "unaligned GPU target");
  size_t decodedBytes = 0;
  for (size_t i = 0; i < frameCount; ++i) {
    if (frames[i].data == NULL || frames[i].size == 0 ||
        frames[i].decodedBytes == 0 ||
        frames[i].decodedBytes % sampleBytes != 0)
      return geozl_gpu_error(error, errorCapacity, "invalid frame %zu", i);
    if (add_size(&decodedBytes, frames[i].decodedBytes) ||
        decodedBytes > gpu->maxDecodedBytes)
      return geozl_gpu_error(error, errorCapacity,
                             "decoded output exceeds the batch limit");
  }
  const size_t targetBytes = target->bytes / sampleBytes * sampleBytes;
  if (!copies_valid(frames, frameCount, copies, copyCount, sampleBytes,
                    targetBytes))
    return geozl_gpu_error(error, errorCapacity,
                           "a copy reaches outside its frame or the target, "
                           "or past 2^32 samples");
  char earlier[192];
  if (begin_wave(gpu, target->stream, earlier, sizeof(earlier)) != 0)
    return earlier_failure(error, errorCapacity, earlier);
  if (copyCount == 0) {
    if (status != NULL)
      memset(status, 0, frameCount);
    return 0;
  }

  GeozlGpuProgram *place =
      place_program(gpu, sampleBytes, error, errorCapacity);
  if (place == NULL)
    return 1;
  Wave *wave = &gpu->waves[gpu->wave];
  GeozlGpuArena *staging = &wave->staging;
  geozl_gpu_arena_reset(staging);

  int failed = 1;
  GeozlGpuJob jobs[CODECS];
  for (size_t c = 0; c < CODECS; ++c)
    jobs[c] = (GeozlGpuJob){.backend = gpu->backend,
                            .elementBytes = sampleBytes,
                            .threads = gpu->threads,
                            .staging = staging};
  PlaceSource sources[SOURCES] = {0};
  uint8_t *routes = calloc(frameCount, sizeof(*routes));
  size_t *members = calloc(frameCount, sizeof(*members));
  size_t *bases = calloc(frameCount, sizeof(*bases));
  GeozlGpuJobFrame *jobFrames = calloc(frameCount, CODECS * sizeof(*jobFrames));
  size_t *ids = calloc(frameCount, CODECS * sizeof(*ids));
  size_t *fallbackIds = NULL;
  Pass pass = {0};
  int locked = 0;
  if (routes == NULL || members == NULL || bases == NULL || jobFrames == NULL ||
      ids == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    goto done;
  }
  for (size_t c = 0; c < CODECS; ++c) {
    jobs[c].frames = jobFrames + c * frameCount;
    jobs[c].frameIds = ids + c * frameCount;
  }

  // Payload slots and host staging are laid out before any frame is touched, so
  // threads capture and decode into disjoint memory. Frames past the 32-bit
  // budget of the device kernels decode on the host. The budget leaves room for
  // codecs that pad each byte lane to 256.
  const int device = elementBytes == sampleBytes && has_kernels(sampleBytes);
  size_t hostBytes = 0, deviceOutput = 0;
  DFH_Struct header = {0};
  DFH_init(&header);
  for (size_t i = 0; i < frameCount; ++i) {
    const GeozlGpuFrame *frame = &frames[i];
    if (device && (forceHost == NULL || forceHost[i] == 0))
      routes[i] = (uint8_t)route_of(&header, frame, sampleBytes, gpu->backend);
    if (routes[i] != ROUTE_HOST) {
      GeozlGpuJob *job = &jobs[routes[i] - ROUTE_DEVICE];
      const size_t slot = round_up(frame->size, 16);
      const size_t output = frame->decodedBytes <= DEVICE_BUDGET
                                ? frame->decodedBytes + 256 * sampleBytes
                                : SIZE_MAX;
      if (slot <= DEVICE_BUDGET - job->payloadBytes &&
          output <= DEVICE_BUDGET - deviceOutput) {
        deviceOutput += output;
        members[i] = job->frameCount++;
        job->frames[members[i]] =
            (GeozlGpuJobFrame){.frame = frame,
                               .slot = members[i],
                               .payloadOffset = job->payloadBytes,
                               .payloadCapacity = slot};
        job->payloadBytes += slot;
        continue;
      }
      routes[i] = ROUTE_HOST;
    }
    bases[i] = hostBytes;
    hostBytes += frame->decodedBytes;
  }
  DFH_destroy(&header);
  int staged = 1;
  for (size_t c = 0; c < CODECS; ++c) {
    if (jobs[c].frameCount == 0)
      continue;
    jobs[c].payload = geozl_gpu_arena_alloc(
        staging, jobs[c].payloadBytes + GEOZL_GPU_PAYLOAD_PADDING);
    staged &= jobs[c].payload != NULL;
  }
  uint8_t *host =
      hostBytes == 0 ? NULL : geozl_gpu_arena_alloc(staging, hostBytes);
  if (!staged || (hostBytes != 0 && host == NULL)) {
    geozl_gpu_error(error, errorCapacity, "%s", geozl_gpu_arena_error(staging));
    goto done;
  }

  const int direct = writes_target(gpu->backend, target) &&
                     direct_targets(frames, frameCount, routes, copies,
                                    copyCount, sampleBytes, bases);
  // Codecs plan during capture, so the frames need their output now. If one
  // falls back to the host, the rest are packed and planned again.
  pack_jobs(jobs, frames, frameCount, routes, members, bases, direct);
  for (size_t c = 0; c < CODECS; ++c) {
    if (jobs[c].frameCount != 0 && codecs[c]->begin(&jobs[c]) != 0) {
      geozl_gpu_error(error, errorCapacity, "out of memory");
      goto done;
    }
  }

  // Cleared after routing, since status may be the same array as forceHost.
  if (status != NULL)
    memset(status, 0, frameCount);
  pass = (Pass){
      .frames = frames,
      .routes = routes,
      .bases = bases,
      .members = members,
      .jobs = jobs,
      .host = host,
      .count = frameCount,
      .status = status,
      .elementBytes = elementBytes,
      .sampleBytes = sampleBytes,
  };
  if (pthread_mutex_init(&pass.lock, NULL) != 0) {
    geozl_gpu_error(error, errorCapacity, "cannot create a lock");
    goto done;
  }
  locked = 1;
  if (run_frames(gpu, &pass, error, errorCapacity) != 0)
    goto done;

  pack_jobs(jobs, frames, frameCount, routes, members, bases, direct);
  size_t fallbackBytes = 0, fallbackCount = 0;
  for (size_t i = 0; i < frameCount; ++i) {
    if (routes[i] != ROUTE_FALLBACK)
      continue;
    bases[i] = fallbackBytes;
    fallbackBytes += frames[i].decodedBytes;
    ++fallbackCount;
  }
  uint8_t *fallback =
      fallbackBytes == 0 ? NULL : geozl_gpu_arena_alloc(staging, fallbackBytes);
  if (fallbackBytes != 0 && fallback == NULL) {
    geozl_gpu_error(error, errorCapacity, "%s", geozl_gpu_arena_error(staging));
    goto done;
  }
  // Fallback frames decode on the same workers as the first pass.
  if (fallbackCount != 0) {
    fallbackIds = malloc(fallbackCount * sizeof(*fallbackIds));
    if (fallbackIds == NULL) {
      geozl_gpu_error(error, errorCapacity, "out of memory");
      goto done;
    }
    size_t used = 0;
    for (size_t i = 0; i < frameCount; ++i) {
      if (routes[i] == ROUTE_FALLBACK)
        fallbackIds[used++] = i;
    }
    pass.fallback = fallback;
    pass.list = fallbackIds;
    pass.count = fallbackCount;
    atomic_store(&pass.next, 0);
    if (run_frames(gpu, &pass, error, errorCapacity) != 0)
      goto done;
  }

  // Jobs use separate regions of one scratch allocation.
  GeozlGpuProgram *programs[CODECS] = {NULL};
  size_t scratchOffsets[CODECS] = {0};
  size_t scratchBytes = 0;
  for (size_t c = 0; c < CODECS; ++c) {
    if (jobs[c].frameCount == 0)
      continue;
    programs[c] = load_program(gpu, gpu->programs[c], codecs[c]->program,
                               sampleBytes, codecs[c]->kernels,
                               codecs[c]->kernelCount, error, errorCapacity);
    if (programs[c] == NULL ||
        codecs[c]->build(&jobs[c], error, errorCapacity) != 0)
      goto done;
    const size_t resultBytes = result_bytes(&jobs[c].work, direct);
    if (resultBytes == 0)
      continue;
    scratchOffsets[c] = round_up(scratchBytes, GEOZL_GPU_STAGING_ALIGNMENT);
    scratchBytes = scratchOffsets[c] + resultBytes;
  }
  // What the batches of a job share goes after the samples of all of them.
  size_t sharedOffsets[CODECS] = {0};
  size_t deviceBytes = scratchBytes;
  for (size_t c = 0; c < CODECS; ++c) {
    if (jobs[c].scratchBytes == 0)
      continue;
    sharedOffsets[c] = round_up(deviceBytes, GEOZL_GPU_STAGING_ALIGNMENT);
    deviceBytes = sharedOffsets[c] + jobs[c].scratchBytes;
  }
  if (deviceBytes != 0 && ensure_scratch(gpu, deviceBytes, target->stream,
                                         error, errorCapacity) != 0)
    goto done;
  for (size_t i = 0; i < frameCount && !direct; ++i) {
    if (routes[i] >= ROUTE_DEVICE)
      bases[i] += scratchOffsets[routes[i] - ROUTE_DEVICE];
  }

  size_t counts[SOURCES] = {0}, rows[SOURCES] = {0};
  for (size_t i = 0; i < copyCount; ++i) {
    const int source = source_of(routes[copies[i].frame], direct);
    if (source == SOURCES)
      continue;
    ++counts[source];
    if (add_size(&rows[source], is_long_row(&copies[i])
                                    ? copies[i].width / PLACE_ROW
                                    : copies[i].rows)) {
      geozl_gpu_error(error, errorCapacity, "GPU batch is too large");
      goto done;
    }
  }
  sources[SOURCE_DEVICE] =
      (PlaceSource){.memory = gpu->scratch, .bytes = scratchBytes};
  sources[SOURCE_HOST] = (PlaceSource){.host = host, .bytes = hostBytes};
  sources[SOURCE_FALLBACK] =
      (PlaceSource){.host = fallback, .bytes = fallbackBytes};
  // place starts the same number of groups for every copy, and a short one
  // leaves most of them idle. So a copy covers the mean height, up to the limit
  // of a grid, and a taller one becomes several.
  for (size_t s = 0; s < SOURCES; ++s) {
    if (counts[s] == 0)
      continue;
    const size_t mean = (rows[s] - 1) / counts[s] + 1;
    sources[s].rowsPerCopy =
        mean < PLACE_MAX_ROWS ? round_up(mean, 4) : PLACE_MAX_ROWS;
    // Leave room for the short last piece of each copy and the rest of a long row.
    const size_t most = rows[s] / sources[s].rowsPerCopy + 2 * counts[s];
    sources[s].copies =
        most > SIZE_MAX / sizeof(PlaceCopy)
            ? NULL
            : geozl_gpu_arena_alloc(staging, most * sizeof(PlaceCopy));
    if (sources[s].copies == NULL) {
      geozl_gpu_error(error, errorCapacity, "%s",
                      geozl_gpu_arena_error(staging));
      goto done;
    }
  }
  for (size_t i = 0; i < copyCount; ++i) {
    const int source = source_of(routes[copies[i].frame], direct);
    if (source != SOURCES &&
        add_place_copies(&sources[source], &copies[i], bases[copies[i].frame],
                         sampleBytes) != 0) {
      geozl_gpu_error(error, errorCapacity, "GPU copy exceeds 2^32 samples");
      goto done;
    }
  }

  wave->target =
      geozl_gpu_memory_wrap(place, target->memory, target->offset + targetBytes,
                            error, errorCapacity);
  if (wave->target == NULL)
    goto done;
  for (size_t c = 0; c < CODECS; ++c) {
    if (jobs[c].frameCount == 0)
      continue;
    for (const GeozlGpuWork *work = &jobs[c].work; work != NULL;
         work = work->next) {
      GeozlGpuBuffer *buffers = work->buffers;
      bind_shared(work, gpu->scratch, sharedOffsets[c]);
      if (direct) {
        buffers[work->output] =
            external(wave->target, target->offset, targetBytes, sampleBytes);
        for (size_t b = 0; b < work->bufferCount; ++b) {
          if (buffers[b].alias == work->output)
            buffers[b].bytes = targetBytes;
        }
        if (work->temporary >= 0)
          buffers[work->temporary] =
              external(gpu->scratch, scratchOffsets[c], work->resultBytes,
                       buffers[work->temporary].elementBytes);
      } else {
        buffers[work->output] = external(gpu->scratch, scratchOffsets[c],
                                         work->resultBytes, sampleBytes);
      }
      const Queued queued = {
          geozl_gpu_batch_create(programs[c], buffers, work->bufferCount, error,
                                 errorCapacity),
          work->status != NULL ? codecs[c]->check : NULL, work->status};
      if (queue(wave, queued, work->dispatches, work->dispatchCount,
                target->stream, error, errorCapacity) != 0)
        goto done;
    }
  }
  for (size_t s = 0; s < SOURCES; ++s) {
    const PlaceSource *source = &sources[s];
    if (source->copyCount == 0)
      continue;
    const size_t sourceBytes = source->bytes / sampleBytes * sampleBytes;
    GeozlGpuBuffer buffers[3] = {
        source->memory != NULL
            ? external(source->memory, 0, sourceBytes, sampleBytes)
            : geozl_gpu_arena_input(staging, source->host,
                                    sourceBytes / sampleBytes, sampleBytes),
        geozl_gpu_arena_input(staging, source->copies, source->copyCount,
                              sizeof(PlaceCopy)),
        external(wave->target, target->offset, targetBytes, sampleBytes),
    };
    if (source->copyCount > UINT_MAX) {
      geozl_gpu_error(error, errorCapacity, "too many GPU copies");
      goto done;
    }
    const GeozlGpuDispatch dispatch = {0, (unsigned)source->copyCount,
                                       (unsigned)(source->rowsPerCopy / 4),
                                       128};
    const Queued queued = {
        geozl_gpu_batch_create(place, buffers, 3, error, errorCapacity), NULL,
        NULL};
    if (queue(wave, queued, &dispatch, 1, target->stream, error,
              errorCapacity) != 0)
      goto done;
  }
  // Metal and Vulkan finish here. The others report through a later wait.
  if (!returns_queued(gpu->backend) &&
      finish_wave(gpu, wave, 1, error, errorCapacity) != 0)
    goto done;
  failed = 0;

done:
  // A failed call still waits for the work it queued before returning. It
  // already reports a failure, so a refusal in its own wave is dropped, while
  // one in the previous call's wave stays for the next call.
  if (failed) {
    finish_wave(gpu, &gpu->waves[!gpu->wave], 0, NULL, 0);
    finish_wave(gpu, wave, 1, NULL, 0);
  }
  if (locked)
    pthread_mutex_destroy(&pass.lock);
  for (size_t c = 0; c < CODECS; ++c) {
    if (jobs[c].state != NULL)
      codecs[c]->end(&jobs[c]);
  }
  free(fallbackIds);
  free(ids);
  free(jobFrames);
  free(bases);
  free(members);
  free(routes);
  return failed;
}

int geozl_gpu_decode(GeozlGpu *gpu, const GeozlGpuFrame frames[],
                     size_t frameCount, const GeozlGpuCopy copies[],
                     size_t copyCount, size_t sampleBytes, size_t elementBytes,
                     const GeozlGpuTarget *target, const uint8_t forceHost[],
                     uint8_t status[], char *error, size_t errorCapacity) {
  if (error != NULL && errorCapacity != 0)
    error[0] = '\0';
  if (gpu == NULL)
    return geozl_gpu_error(error, errorCapacity, "invalid GPU decoder");
  if (enter(gpu, error, errorCapacity) != 0)
    return 1;
  const int failed =
      decode(gpu, frames, frameCount, copies, copyCount, sampleBytes,
             elementBytes, target, forceHost, status, error, errorCapacity);
  leave(gpu);
  return failed;
}
