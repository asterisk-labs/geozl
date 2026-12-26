#include "launch.h"

#include "runtime/modules.h"
#include "runtime/runtime_internal.h"

#include <string.h>

// Embedded by CMakeLists.txt in the same way as GeoZL's own modules.
extern const GeozlGpuModule geozl_blosc_modules[];
extern const size_t geozl_blosc_module_count;

GeozlGpuProgram *blosc_program_create(GeozlGpuBackendId backend, int device,
                                      const char *module,
                                      const char *const kernels[],
                                      size_t kernelCount, char *error,
                                      size_t errorCapacity) {
  const char *kind = backend == GEOZL_GPU_BACKEND_CUDA     ? "ptx"
                     : backend == GEOZL_GPU_BACKEND_HIP    ? "hip"
                     : backend == GEOZL_GPU_BACKEND_VULKAN ? "spv"
                                                           : "metal";
  for (size_t i = 0; i < geozl_blosc_module_count; ++i) {
    const GeozlGpuModule *found = &geozl_blosc_modules[i];
    if (strcmp(found->name, module) == 0 && strcmp(found->kind, kind) == 0)
      return geozl_gpu_program_create(backend, found->data, found->size, device,
                                      kernels, kernelCount, error,
                                      errorCapacity);
  }
  geozl_gpu_error(error, errorCapacity, "GPU kernels are missing");
  return NULL;
}

BloscResult blosc_memory_reserve(GeozlGpuProgram *program,
                                 GeozlGpuMemory **memory, size_t bytes,
                                 char *error, size_t errorCapacity) {
  if (*memory != NULL && geozl_gpu_memory_capacity(*memory) >= bytes)
    return BLOSC_DONE;
  geozl_gpu_memory_destroy(*memory);
  // Room for a quarter more, because the next call may need a little more.
  *memory = geozl_gpu_memory_create(program, bytes + bytes / 4, NULL, 0);
  if (*memory == NULL)
    *memory = geozl_gpu_memory_create(program, bytes, error, errorCapacity);
  return *memory == NULL ? BLOSC_NO_ROOM : BLOSC_DONE;
}

void blosc_queue_launch(BloscQueue *queue, GeozlGpuProgram *program,
                        const GeozlGpuBuffer buffers[], size_t bufferCount,
                        GeozlGpuDispatch dispatch) {
  if (queue->result != BLOSC_DONE)
    return;
  if (queue->count == BLOSC_QUEUE_LAUNCHES) {
    geozl_gpu_error(queue->error, queue->errorCapacity,
                    "too many GPU launches");
    queue->result = BLOSC_FAILED;
    return;
  }
  GeozlGpuBatch *batch = geozl_gpu_batch_create(
      program, buffers, bufferCount, queue->error, queue->errorCapacity);
  if (batch == NULL) {
    // Vulkan also refuses buffers longer than the card can bind.
    queue->result = BLOSC_NO_ROOM;
    return;
  }
  queue->batches[queue->count++] = batch;
  if (geozl_gpu_batch_enqueue(batch, &dispatch, 1, queue->stream, queue->error,
                              queue->errorCapacity) != 0)
    queue->result = BLOSC_FAILED;
}

BloscResult blosc_queue_finish(BloscQueue *queue) {
  for (size_t i = 0; i < queue->count; ++i) {
    if (queue->result == BLOSC_DONE &&
        geozl_gpu_batch_wait(queue->batches[i], queue->error,
                             queue->errorCapacity) != 0)
      queue->result = BLOSC_FAILED;
    geozl_gpu_batch_destroy(queue->batches[i]);
  }
  queue->count = 0;
  return queue->result;
}
