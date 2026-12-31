// A page cannot block for WebGPU. JavaScript queues work and the page awaits
// geozlWebgpu.settled before C checks its result.

#include "runtime_internal.h"

#include <stdint.h>
#include <stdlib.h>

#define NO_WAIT "a page cannot wait for its GPU, await geozlWebgpu.settled"

// JavaScript reads these fields. host requests a CPU readback when nonzero.
typedef struct {
  double number, offset, bytes, host;
} WebgpuBinding;

_Static_assert(sizeof(WebgpuBinding) == 32 && sizeof(GeozlGpuDispatch) == 16,
               "runtime_webgpu.js reads four fields of each");

typedef struct {
  GeozlGpuProgram base;
  int number;
} WebgpuProgram;

typedef struct {
  GeozlGpuStaging base;
  int number;
} WebgpuStaging;

typedef struct {
  GeozlGpuMemory base;
  int number;
  int owned;
} WebgpuMemory;

typedef struct {
  GeozlGpuBatch base;
  int number;                       // 0 before it is queued
  int owned[GEOZL_GPU_MAX_BUFFERS]; // memory of this batch, or 0
  WebgpuBinding bindings[GEOZL_GPU_MAX_BUFFERS];
} WebgpuBatch;

extern int geozl_webgpu_program(int device, const char *name, size_t nameSize,
                                const char *const kernels[], int kernelCount,
                                char *error, size_t errorCapacity);
extern double geozl_webgpu_limit(int device);
extern int geozl_webgpu_staging(int device, const void *data, double bytes);
extern int geozl_webgpu_memory(int device, double bytes);
extern double geozl_webgpu_memory_size(int device, int memory);
extern int geozl_webgpu_submit(int program, const WebgpuBinding bindings[],
                               int bindingCount,
                               const GeozlGpuDispatch dispatches[],
                               int dispatchCount);
extern int geozl_webgpu_result(int batch, char *error, size_t errorCapacity);
extern void geozl_webgpu_free(int number);

// WebGPU storage buffers use whole words.
static size_t whole_words(size_t bytes) {
  return bytes > SIZE_MAX - 3 ? SIZE_MAX : (bytes + 3) & ~(size_t)3;
}

static size_t buffer_limit(const GeozlGpuProgram *program) {
  const double limit = geozl_webgpu_limit(program->device);
  return limit < (double)SIZE_MAX ? (size_t)limit : SIZE_MAX;
}

static int buffer_fits(const GeozlGpuProgram *program, size_t bytes,
                       char *error, size_t errorCapacity) {
  const size_t limit = buffer_limit(program);
  if (bytes <= limit)
    return 1;
  geozl_gpu_error(error, errorCapacity,
                  "this needs a buffer of %zu bytes and the GPU has them of up "
                  "to %zu",
                  bytes, limit);
  return 0;
}

// JavaScript supplies WGSL, so C passes only the module name.
static GeozlGpuProgram *program_create(const void *module, size_t moduleSize,
                                       int device, const char *const kernels[],
                                       size_t kernelCount, char *error,
                                       size_t errorCapacity) {
  WebgpuProgram *program = calloc(1, sizeof(*program));
  if (program == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  program->number =
      geozl_webgpu_program(device, module, moduleSize, kernels,
                           (int)kernelCount, error, errorCapacity);
  if (program->number == 0) {
    free(program);
    return NULL;
  }
  return &program->base;
}

static void program_destroy(GeozlGpuProgram *base) {
  WebgpuProgram *program = (WebgpuProgram *)base;
  geozl_webgpu_free(program->number);
  free(program);
}

static const char *program_device(const GeozlGpuProgram *program) {
  (void)program;
  return "WebGPU";
}

static size_t binding_alignment(const GeozlGpuProgram *program) {
  (void)program;
  return GEOZL_GPU_STAGING_ALIGNMENT;
}

// Use short dispatches to avoid the browser's long-running work limit.
static int integrated(const GeozlGpuProgram *program) {
  (void)program;
  return 1;
}

static GeozlGpuStaging *staging_create(GeozlGpuProgram *program, size_t bytes,
                                       char *error, size_t errorCapacity) {
  const size_t size = (bytes + GEOZL_GPU_STAGING_ALIGNMENT - 1) /
                      GEOZL_GPU_STAGING_ALIGNMENT * GEOZL_GPU_STAGING_ALIGNMENT;
  if (!buffer_fits(program, size, error, errorCapacity))
    return NULL;
  WebgpuStaging *staging = calloc(1, sizeof(*staging));
  void *data = aligned_alloc(GEOZL_GPU_STAGING_ALIGNMENT, size);
  if (staging == NULL || data == NULL) {
    free(staging);
    free(data);
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  staging->base.data = data;
  staging->number = geozl_webgpu_staging(program->device, data, (double)size);
  return &staging->base;
}

static void staging_destroy(GeozlGpuStaging *base) {
  WebgpuStaging *staging = (WebgpuStaging *)base;
  geozl_webgpu_free(staging->number);
  free(base->data);
  free(staging);
}

static void batch_destroy(GeozlGpuBatch *base) {
  WebgpuBatch *batch = (WebgpuBatch *)base;
  if (batch->number != 0)
    geozl_webgpu_free(batch->number);
  for (size_t i = 0; i < base->bufferCount; ++i) {
    if (batch->owned[i] != 0)
      geozl_webgpu_free(batch->owned[i]);
  }
  free(batch);
}

static int bind_buffer(WebgpuBatch *batch, size_t i, char *error,
                       size_t errorCapacity) {
  const GeozlGpuBuffer *buffer = &batch->base.buffers[i];
  WebgpuBinding *binding = &batch->bindings[i];
  const size_t bytes = whole_words(buffer->bytes);
  if (!buffer_fits(batch->base.program, bytes, error, errorCapacity))
    return 1;
  if (buffer->alias >= 0) {
    *binding = batch->bindings[buffer->alias];
  } else if (buffer->memory != NULL) {
    binding->number = ((const WebgpuMemory *)buffer->memory)->number;
    binding->offset = (double)buffer->memoryOffset;
  } else if (buffer->staging != NULL) {
    binding->number = ((const WebgpuStaging *)buffer->staging)->number;
    binding->offset = (double)((const uint8_t *)buffer->host -
                               (const uint8_t *)buffer->staging->data);
    if ((buffer->flags & GEOZL_GPU_COPY_OUT) != 0)
      binding->host = (double)(uintptr_t)buffer->host;
  } else if (buffer->host != NULL) {
    return geozl_gpu_error(error, errorCapacity,
                           "WebGPU reads only the staging of the CPU");
  } else {
    batch->owned[i] =
        geozl_webgpu_memory(batch->base.program->device, (double)bytes);
    binding->number = batch->owned[i];
  }
  binding->bytes = (double)bytes;
  return 0;
}

static GeozlGpuBatch *batch_create(GeozlGpuProgram *program,
                                   const GeozlGpuBuffer buffers[],
                                   size_t bufferCount, char *error,
                                   size_t errorCapacity) {
  WebgpuBatch *batch = calloc(1, sizeof(*batch));
  if (batch == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  geozl_gpu_batch_init(&batch->base, program, buffers, bufferCount);
  for (size_t i = 0; i < bufferCount; ++i) {
    if (bind_buffer(batch, i, error, errorCapacity) != 0) {
      batch_destroy(&batch->base);
      return NULL;
    }
  }
  return &batch->base;
}

// Reject launches that exceed the parts JavaScript can submit.
static int dispatches_fit(const GeozlGpuProgram *program,
                          const GeozlGpuDispatch dispatches[],
                          size_t dispatchCount, char *error,
                          size_t errorCapacity) {
  (void)program;
  for (size_t i = 0; i < dispatchCount; ++i) {
    if (dispatches[i].groupsX > 65535u * 256 || dispatches[i].groupsY > 65535)
      return geozl_gpu_error(error, errorCapacity,
                             "GPU dispatch exceeds the limits of WebGPU");
  }
  return 0;
}

static int batch_enqueue(GeozlGpuBatch *base,
                         const GeozlGpuDispatch dispatches[],
                         size_t dispatchCount, void *stream, char *error,
                         size_t errorCapacity) {
  (void)stream, (void)error, (void)errorCapacity;
  WebgpuBatch *batch = (WebgpuBatch *)base;
  if (batch->number != 0)
    geozl_webgpu_free(batch->number);
  batch->number = geozl_webgpu_submit(
      ((const WebgpuProgram *)base->program)->number, batch->bindings,
      (int)base->bufferCount, dispatches, (int)dispatchCount);
  return 0;
}

static int batch_wait(GeozlGpuBatch *base, char *error, size_t errorCapacity) {
  return geozl_webgpu_result(((const WebgpuBatch *)base)->number, error,
                             errorCapacity);
}

static GeozlGpuMemory *new_memory(int number, int owned, char *error,
                                  size_t errorCapacity) {
  WebgpuMemory *memory = calloc(1, sizeof(*memory));
  if (memory == NULL) {
    if (owned)
      geozl_webgpu_free(number);
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  memory->number = number;
  memory->owned = owned;
  return &memory->base;
}

static GeozlGpuMemory *memory_create(GeozlGpuProgram *program, size_t bytes,
                                     char *error, size_t errorCapacity) {
  const size_t size = whole_words(bytes);
  if (!buffer_fits(program, size, error, errorCapacity))
    return NULL;
  return new_memory(geozl_webgpu_memory(program->device, (double)size), 1,
                    error, errorCapacity);
}

// WebAssembly passes GPUBuffer handles as integers.
static GeozlGpuMemory *memory_wrap(GeozlGpuProgram *program, void *data,
                                   size_t bytes, char *error,
                                   size_t errorCapacity) {
  const uintptr_t number = (uintptr_t)data;
  if (number > INT32_MAX ||
      geozl_webgpu_memory_size(program->device, (int)number) <
          (double)whole_words(bytes)) {
    geozl_gpu_error(error, errorCapacity,
                    "the target is not a buffer of this GPU with %zu bytes",
                    whole_words(bytes));
    return NULL;
  }
  return new_memory((int)number, 0, error, errorCapacity);
}

static void memory_destroy(GeozlGpuMemory *base) {
  WebgpuMemory *memory = (WebgpuMemory *)base;
  if (memory->owned)
    geozl_webgpu_free(memory->number);
  free(memory);
}

static void *memory_data(const GeozlGpuMemory *memory) {
  return (void *)(uintptr_t)((const WebgpuMemory *)memory)->number;
}

static int batch_run(GeozlGpuBatch *batch, const GeozlGpuDispatch dispatches[],
                     size_t dispatchCount, GeozlGpuRunTimes *times, char *error,
                     size_t errorCapacity) {
  (void)batch, (void)dispatches, (void)dispatchCount, (void)times;
  return geozl_gpu_error(error, errorCapacity, NO_WAIT);
}

static int batch_download(GeozlGpuBatch *batch, char *error,
                          size_t errorCapacity) {
  (void)batch;
  return geozl_gpu_error(error, errorCapacity, NO_WAIT);
}

static GeozlGpuMemory *batch_take(GeozlGpuBatch *batch, size_t buffer,
                                  char *error, size_t errorCapacity) {
  (void)batch, (void)buffer;
  geozl_gpu_error(error, errorCapacity, NO_WAIT);
  return NULL;
}

static int memory_download(const GeozlGpuMemory *memory, size_t offset,
                           void *dst, size_t bytes, char *error,
                           size_t errorCapacity) {
  (void)memory, (void)offset, (void)dst, (void)bytes;
  return geozl_gpu_error(error, errorCapacity, NO_WAIT);
}

const GeozlGpuBackendOps geozl_gpu_webgpu_ops = {
    .name = "webgpu",
    .program_create = program_create,
    .program_destroy = program_destroy,
    .program_device = program_device,
    .binding_alignment = binding_alignment,
    .buffer_limit = buffer_limit,
    .integrated = integrated,
    .staging_create = staging_create,
    .staging_destroy = staging_destroy,
    .batch_create = batch_create,
    .batch_destroy = batch_destroy,
    .dispatches_fit = dispatches_fit,
    .batch_run = batch_run,
    .batch_enqueue = batch_enqueue,
    .batch_wait = batch_wait,
    .batch_download = batch_download,
    .batch_take = batch_take,
    .memory_create = memory_create,
    .memory_wrap = memory_wrap,
    .memory_destroy = memory_destroy,
    .memory_data = memory_data,
    .memory_download = memory_download,
};
