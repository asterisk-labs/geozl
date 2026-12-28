#include "runtime_internal.h"

#include <stdint.h>
#include <string.h>

static const GeozlGpuBackendOps *backend_ops(GeozlGpuBackendId backend) {
  switch (backend) {
#ifdef GEOZL_GPU_METAL
  case GEOZL_GPU_BACKEND_METAL:
    return &geozl_gpu_metal_ops;
#endif
#ifdef GEOZL_GPU_CUDA
  case GEOZL_GPU_BACKEND_CUDA:
    return &geozl_gpu_cuda_ops;
#endif
#ifdef GEOZL_GPU_VULKAN
  case GEOZL_GPU_BACKEND_VULKAN:
    return &geozl_gpu_vulkan_ops;
#endif
#ifdef GEOZL_GPU_HIP
  case GEOZL_GPU_BACKEND_HIP:
    return &geozl_gpu_hip_ops;
#endif
#ifdef GEOZL_GPU_WEBGPU
  case GEOZL_GPU_BACKEND_WEBGPU:
    return &geozl_gpu_webgpu_ops;
#endif
  default:
    return NULL;
  }
}

int geozl_gpu_backend_available(GeozlGpuBackendId backend) {
  return backend_ops(backend) != NULL;
}

int geozl_gpu_find_device(GeozlGpuBackendId backend, const uint8_t uuid[16],
                          const uint8_t luid[8], char *error,
                          size_t errorCapacity) {
  const GeozlGpuBackendOps *ops = backend_ops(backend);
  if (ops == NULL || ops->device_find == NULL) {
    geozl_gpu_error(error, errorCapacity,
                    "this GPU backend cannot look for a device");
    return -1;
  }
  return ops->device_find(uuid, luid, error, errorCapacity);
}

GeozlGpuProgram *geozl_gpu_program_create(GeozlGpuBackendId backend,
                                          const void *module, size_t moduleSize,
                                          int device,
                                          const char *const kernels[],
                                          size_t kernelCount, char *error,
                                          size_t errorCapacity) {
  const GeozlGpuBackendOps *ops = backend_ops(backend);
  if (ops == NULL) {
    geozl_gpu_error(error, errorCapacity, "GPU backend is not built in");
    return NULL;
  }
  if (module == NULL || moduleSize == 0 || device < 0 || kernels == NULL ||
      kernelCount == 0 || kernelCount > GEOZL_GPU_MAX_KERNELS) {
    geozl_gpu_error(error, errorCapacity, "invalid GPU program");
    return NULL;
  }
  for (size_t i = 0; i < kernelCount; ++i) {
    if (kernels[i] == NULL) {
      geozl_gpu_error(error, errorCapacity, "kernel %zu has no name", i);
      return NULL;
    }
  }
  GeozlGpuProgram *program = ops->program_create(
      module, moduleSize, device, kernels, kernelCount, error, errorCapacity);
  if (program != NULL) {
    program->ops = ops;
    program->device = device;
    program->kernelCount = kernelCount;
  }
  return program;
}

void geozl_gpu_program_destroy(GeozlGpuProgram *program) {
  if (program != NULL)
    program->ops->program_destroy(program);
}

const char *geozl_gpu_program_backend(const GeozlGpuProgram *program) {
  return program == NULL ? NULL : program->ops->name;
}

const char *geozl_gpu_program_device(const GeozlGpuProgram *program) {
  return program == NULL ? NULL : program->ops->program_device(program);
}

size_t geozl_gpu_program_alignment(const GeozlGpuProgram *program) {
  return program == NULL || program->ops->binding_alignment == NULL
             ? 1
             : program->ops->binding_alignment(program);
}

size_t geozl_gpu_program_buffer_limit(const GeozlGpuProgram *program) {
  return program == NULL || program->ops->buffer_limit == NULL
             ? SIZE_MAX
             : program->ops->buffer_limit(program);
}

int geozl_gpu_program_integrated(const GeozlGpuProgram *program) {
  return program != NULL && program->ops->integrated != NULL &&
         program->ops->integrated(program);
}

GeozlGpuStaging *geozl_gpu_staging_create(GeozlGpuProgram *program,
                                          size_t bytes, char *error,
                                          size_t errorCapacity) {
  if (program == NULL || bytes == 0) {
    geozl_gpu_error(error, errorCapacity, "invalid GPU staging");
    return NULL;
  }
  GeozlGpuStaging *staging =
      program->ops->staging_create(program, bytes, error, errorCapacity);
  if (staging != NULL) {
    staging->program = program;
    staging->bytes = bytes;
  }
  return staging;
}

void geozl_gpu_staging_destroy(GeozlGpuStaging *staging) {
  if (staging != NULL)
    staging->program->ops->staging_destroy(staging);
}

void *geozl_gpu_staging_data(const GeozlGpuStaging *staging) {
  return staging == NULL ? NULL : staging->data;
}

size_t geozl_gpu_staging_capacity(const GeozlGpuStaging *staging) {
  return staging == NULL ? 0 : staging->bytes;
}

static int staging_valid(const GeozlGpuProgram *program,
                         const GeozlGpuBuffer *buffer) {
  const GeozlGpuStaging *staging = buffer->staging;
  if (staging == NULL)
    return 1;
  const uintptr_t start = (uintptr_t)staging->data;
  const uintptr_t host = (uintptr_t)buffer->host;
  return staging->program->ops == program->ops &&
         staging->program->device == program->device &&
         (buffer->flags & ~GEOZL_GPU_COPY_OUT) == GEOZL_GPU_COPY_IN &&
         host >= start && host - start <= staging->bytes &&
         (host - start) % GEOZL_GPU_STAGING_ALIGNMENT == 0 &&
         buffer->bytes <= staging->bytes - (host - start);
}

GeozlGpuBatch *geozl_gpu_batch_create(GeozlGpuProgram *program,
                                      const GeozlGpuBuffer buffers[],
                                      size_t bufferCount, char *error,
                                      size_t errorCapacity) {
  if (program == NULL || !geozl_gpu_buffers_valid(buffers, bufferCount)) {
    geozl_gpu_error(error, errorCapacity, "invalid GPU buffers");
    return NULL;
  }
  for (size_t i = 0; i < bufferCount; ++i) {
    if (!staging_valid(program, &buffers[i])) {
      geozl_gpu_error(error, errorCapacity, "GPU buffer %zu is outside staging",
                      i);
      return NULL;
    }
    const GeozlGpuMemory *memory = buffers[i].memory;
    if (memory != NULL &&
        (memory->ops != program->ops || memory->device != program->device)) {
      geozl_gpu_error(error, errorCapacity,
                      "GPU buffer %zu is on another device", i);
      return NULL;
    }
  }
  return program->ops->batch_create(program, buffers, bufferCount, error,
                                    errorCapacity);
}

// A queued batch may still be reading its buffers, so it finishes first.
void geozl_gpu_batch_destroy(GeozlGpuBatch *batch) {
  if (batch == NULL)
    return;
  if (batch->queued)
    batch->program->ops->batch_wait(batch, NULL, 0);
  batch->program->ops->batch_destroy(batch);
}

int geozl_gpu_batch_run(GeozlGpuBatch *batch,
                        const GeozlGpuDispatch dispatches[],
                        size_t dispatchCount, GeozlGpuRunTimes *times,
                        char *error, size_t errorCapacity) {
  if (batch == NULL)
    return geozl_gpu_error(error, errorCapacity, "invalid GPU batch");
  if (batch->detached || batch->queued)
    return geozl_gpu_error(error, errorCapacity,
                           "GPU batch is queued or detached");
  if (times == NULL || !geozl_gpu_dispatches_valid(dispatches, dispatchCount,
                                                   batch->program->kernelCount))
    return geozl_gpu_error(error, errorCapacity, "invalid GPU dispatches");
  if (batch->program->ops->dispatches_fit(
          batch->program, dispatches, dispatchCount, error, errorCapacity) != 0)
    return 1;
  batch->completed = 0;
  memset(times, 0, sizeof(*times));
  if (batch->program->ops->batch_run(batch, dispatches, dispatchCount, times,
                                     error, errorCapacity) != 0)
    return 1;
  batch->completed = 1;
  return 0;
}

int geozl_gpu_batch_enqueue(GeozlGpuBatch *batch,
                            const GeozlGpuDispatch dispatches[],
                            size_t dispatchCount, void *stream, char *error,
                            size_t errorCapacity) {
  if (batch == NULL)
    return geozl_gpu_error(error, errorCapacity, "invalid GPU batch");
  if (batch->detached || batch->queued)
    return geozl_gpu_error(error, errorCapacity,
                           "GPU batch is queued or detached");
  if (!geozl_gpu_dispatches_valid(dispatches, dispatchCount,
                                  batch->program->kernelCount))
    return geozl_gpu_error(error, errorCapacity, "invalid GPU dispatches");
  if (batch->program->ops->dispatches_fit(
          batch->program, dispatches, dispatchCount, error, errorCapacity) != 0)
    return 1;
  batch->completed = 0;
  if (batch->program->ops->batch_enqueue(batch, dispatches, dispatchCount,
                                         stream, error, errorCapacity) != 0)
    return 1;
  batch->queued = 1;
  return 0;
}

int geozl_gpu_batch_wait(GeozlGpuBatch *batch, char *error,
                         size_t errorCapacity) {
  if (batch == NULL || !batch->queued)
    return geozl_gpu_error(error, errorCapacity, "invalid GPU batch");
  if (batch->program->ops->batch_wait(batch, error, errorCapacity) != 0)
    return 1;
  batch->queued = 0;
  batch->completed = 1;
  return 0;
}

int geozl_gpu_batch_download(GeozlGpuBatch *batch, char *error,
                             size_t errorCapacity) {
  if (batch == NULL || !batch->completed || batch->detached)
    return geozl_gpu_error(error, errorCapacity, "invalid GPU batch");
  return batch->program->ops->batch_download(batch, error, errorCapacity);
}

static GeozlGpuMemory *memory_init(GeozlGpuMemory *memory,
                                   const GeozlGpuProgram *program,
                                   size_t bytes) {
  if (memory != NULL) {
    memory->ops = program->ops;
    atomic_init(&memory->references, 1);
    atomic_init(&memory->objects, 0);
    atomic_init(&memory->busy, 0);
    memory->device = program->device;
    memory->bytes = bytes;
    memory->elementBytes = 1;
  }
  return memory;
}

GeozlGpuMemory *geozl_gpu_batch_take(GeozlGpuBatch *batch, size_t bufferIndex,
                                     char *error, size_t errorCapacity) {
  if (batch == NULL || !batch->completed || batch->detached ||
      bufferIndex >= batch->bufferCount ||
      batch->buffers[bufferIndex].alias >= 0 ||
      batch->buffers[bufferIndex].host != NULL ||
      (batch->buffers[bufferIndex].flags & GEOZL_GPU_RESULT) == 0) {
    geozl_gpu_error(error, errorCapacity,
                    "GPU buffer cannot become an owned result");
    return NULL;
  }
  GeozlGpuMemory *memory = memory_init(
      batch->program->ops->batch_take(batch, bufferIndex, error, errorCapacity),
      batch->program, batch->buffers[bufferIndex].bytes);
  if (memory == NULL)
    return NULL;
  memory->elementBytes = batch->buffers[bufferIndex].elementBytes;
  batch->detached = 1;
  return memory;
}

GeozlGpuMemory *geozl_gpu_memory_create(GeozlGpuProgram *program, size_t bytes,
                                        char *error, size_t errorCapacity) {
  if (program == NULL || bytes == 0) {
    geozl_gpu_error(error, errorCapacity, "invalid GPU memory");
    return NULL;
  }
  return memory_init(
      program->ops->memory_create(program, bytes, error, errorCapacity),
      program, bytes);
}

GeozlGpuMemory *geozl_gpu_memory_create_export(GeozlGpuProgram *program,
                                               size_t bytes,
                                               GeozlGpuExport *out, char *error,
                                               size_t errorCapacity) {
  if (program == NULL || bytes == 0) {
    geozl_gpu_error(error, errorCapacity, "invalid GPU memory");
    return NULL;
  }
  if (program->ops->memory_create_export == NULL) {
    geozl_gpu_error(error, errorCapacity, GEOZL_GPU_NO_EXPORT);
    return NULL;
  }
  return memory_init(program->ops->memory_create_export(program, bytes, out,
                                                        error, errorCapacity),
                     program, bytes);
}

GeozlGpuMemory *geozl_gpu_memory_wrap(GeozlGpuProgram *program, void *data,
                                      size_t bytes, char *error,
                                      size_t errorCapacity) {
  if (program == NULL || data == NULL || bytes == 0) {
    geozl_gpu_error(error, errorCapacity, "invalid GPU memory");
    return NULL;
  }
  return memory_init(
      program->ops->memory_wrap(program, data, bytes, error, errorCapacity),
      program, bytes);
}

GeozlGpuMemory *geozl_gpu_memory_retain(GeozlGpuMemory *memory) {
  atomic_fetch_add(&memory->references, 1);
  return memory;
}

static int last_reference(GeozlGpuMemory *memory) {
  return memory != NULL && atomic_fetch_sub(&memory->references, 1) == 1;
}

void geozl_gpu_memory_destroy(GeozlGpuMemory *memory) {
  if (!last_reference(memory))
    return;
  if (memory->import != NULL)
    memory->import->release(memory->import);
  memory->ops->memory_destroy(memory);
}

int geozl_gpu_memory_ordered(const GeozlGpuProgram *program) {
  return program != NULL && program->ops->memory_ordered != NULL &&
         program->ops->memory_ordered(program);
}

GeozlGpuMemory *geozl_gpu_memory_create_on(GeozlGpuProgram *program,
                                           size_t bytes, void *stream,
                                           char *error, size_t errorCapacity) {
  if (!geozl_gpu_memory_ordered(program) || bytes == 0) {
    geozl_gpu_error(error, errorCapacity, "invalid GPU memory");
    return NULL;
  }
  return memory_init(program->ops->memory_create_on(program, bytes, stream,
                                                    error, errorCapacity),
                     program, bytes);
}

void geozl_gpu_memory_destroy_on(GeozlGpuMemory *memory, void *stream) {
  if (!last_reference(memory))
    return;
  if (memory->ops->memory_destroy_on != NULL)
    memory->ops->memory_destroy_on(memory, stream);
  else
    memory->ops->memory_destroy(memory);
}

const char *geozl_gpu_memory_backend(const GeozlGpuMemory *memory) {
  return memory == NULL ? NULL : memory->ops->name;
}

int geozl_gpu_memory_device(const GeozlGpuMemory *memory) {
  return memory == NULL ? -1 : memory->device;
}

void *geozl_gpu_memory_data(const GeozlGpuMemory *memory) {
  return memory == NULL ? NULL : memory->ops->memory_data(memory);
}

size_t geozl_gpu_memory_capacity(const GeozlGpuMemory *memory) {
  return memory == NULL ? 0 : memory->bytes;
}

size_t geozl_gpu_memory_element_size(const GeozlGpuMemory *memory) {
  return memory == NULL ? 0 : memory->elementBytes;
}

int geozl_gpu_memory_download(const GeozlGpuMemory *memory, size_t offset,
                              void *dst, size_t bytes, char *error,
                              size_t errorCapacity) {
  if (memory == NULL || offset > memory->bytes ||
      bytes > memory->bytes - offset || (dst == NULL && bytes != 0))
    return geozl_gpu_error(error, errorCapacity, "invalid GPU result download");
  if (bytes == 0)
    return 0;
  return memory->ops->memory_download(memory, offset, dst, bytes, error,
                                      errorCapacity);
}
