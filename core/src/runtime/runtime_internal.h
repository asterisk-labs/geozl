#ifndef GEOZL_GPU_RUNTIME_INTERNAL_H
#define GEOZL_GPU_RUNTIME_INTERNAL_H

#include "common/printf_attr.h"
#include "runtime.h"

#include <stdarg.h>
#include <stdatomic.h>
#include <stdio.h>
#include <string.h>

#define GEOZL_GPU_NO_EXPORT "GPU memory cannot be exported"

// Backends extend these headers by embedding them as their first member.
// runtime.c validates every call and keeps the shared state before it reaches
// a backend, so a backend checks only what is specific to its device.
typedef struct GeozlGpuBackendOps GeozlGpuBackendOps;

struct GeozlGpuProgram {
  const GeozlGpuBackendOps *ops;
  int device;
  size_t kernelCount;
};

struct GeozlGpuBatch {
  GeozlGpuProgram *program;
  GeozlGpuBuffer buffers[GEOZL_GPU_MAX_BUFFERS];
  size_t bufferCount;
  int completed;
  int detached;
  int queued;
};

// Exported memory as another API has it. release runs before the memory goes.
typedef struct GeozlGpuImport GeozlGpuImport;
struct GeozlGpuImport {
  void *pointer;
  void (*release)(GeozlGpuImport *import);
};

struct GeozlGpuMemory {
  const GeozlGpuBackendOps *ops;
  atomic_int references;
  atomic_int objects; // of geozl_gpu_dlpack
  atomic_int busy;    // the same, until the card finished what used them
  int device;
  size_t bytes;
  size_t elementBytes;
  GeozlGpuImport *import; // NULL for most memory
};

struct GeozlGpuStaging {
  GeozlGpuProgram *program;
  void *data;
  size_t bytes;
};

struct GeozlGpuBackendOps {
  const char *name;
  // DLPack's device type. 0 when no other library can read the memory.
  int dlpackDevice;
  // DLPack keeps the offset separate when memory_data is a handle.
  int dlpackHandle;
  GeozlGpuProgram *(*program_create)(const void *module, size_t moduleSize,
                                     int device, const char *const kernels[],
                                     size_t kernelCount, char *error,
                                     size_t errorCapacity);
  void (*program_destroy)(GeozlGpuProgram *program);
  const char *(*program_device)(const GeozlGpuProgram *program);
  // Optional. The index of the device with this uuid or LUID, or -1.
  int (*device_find)(const uint8_t uuid[16], const uint8_t luid[8], char *error,
                     size_t errorCapacity);
  // External buffer offset alignment. Defaults to 1 when absent.
  size_t (*binding_alignment)(const GeozlGpuProgram *program);
  // The largest buffer that a kernel can have. No limit when absent.
  size_t (*buffer_limit)(const GeozlGpuProgram *program);
  // Whether the device shares its memory with the CPU. Not when absent.
  int (*integrated)(const GeozlGpuProgram *program);
  // Returns staging with data set; runtime.c fills the other fields.
  GeozlGpuStaging *(*staging_create)(GeozlGpuProgram *program, size_t bytes,
                                     char *error, size_t errorCapacity);
  void (*staging_destroy)(GeozlGpuStaging *staging);
  GeozlGpuBatch *(*batch_create)(GeozlGpuProgram *program,
                                 const GeozlGpuBuffer buffers[],
                                 size_t bufferCount, char *error,
                                 size_t errorCapacity);
  void (*batch_destroy)(GeozlGpuBatch *batch);
  // Checks device limits before batch_run, so a rejected call leaves the
  // previous result in place.
  int (*dispatches_fit)(const GeozlGpuProgram *program,
                        const GeozlGpuDispatch dispatches[],
                        size_t dispatchCount, char *error,
                        size_t errorCapacity);
  int (*batch_run)(GeozlGpuBatch *batch, const GeozlGpuDispatch dispatches[],
                   size_t dispatchCount, GeozlGpuRunTimes *times, char *error,
                   size_t errorCapacity);
  int (*batch_enqueue)(GeozlGpuBatch *batch,
                       const GeozlGpuDispatch dispatches[],
                       size_t dispatchCount, void *stream, char *error,
                       size_t errorCapacity);
  int (*batch_wait)(GeozlGpuBatch *batch, char *error, size_t errorCapacity);
  int (*batch_download)(GeozlGpuBatch *batch, char *error,
                        size_t errorCapacity);
  // Returns the backend memory with only its own fields set.
  GeozlGpuMemory *(*batch_take)(GeozlGpuBatch *batch, size_t buffer,
                                char *error, size_t errorCapacity);
  GeozlGpuMemory *(*memory_create)(GeozlGpuProgram *program, size_t bytes,
                                   char *error, size_t errorCapacity);
  // Optional. Device memory for another API.
  GeozlGpuMemory *(*memory_create_export)(GeozlGpuProgram *program,
                                          size_t bytes, GeozlGpuExport *out,
                                          char *error, size_t errorCapacity);
  GeozlGpuMemory *(*memory_wrap)(GeozlGpuProgram *program, void *data,
                                 size_t bytes, char *error,
                                 size_t errorCapacity);
  void (*memory_destroy)(GeozlGpuMemory *memory);
  // Optional. Waits for all work of the device, as memory_destroy does.
  int (*memory_wait)(const GeozlGpuMemory *memory);
  // Optional. Device memory from the program's pool, ordered on a stream.
  int (*memory_ordered)(const GeozlGpuProgram *program);
  GeozlGpuMemory *(*memory_create_on)(GeozlGpuProgram *program, size_t bytes,
                                      void *stream, char *error,
                                      size_t errorCapacity);
  void (*memory_destroy_on)(GeozlGpuMemory *memory, void *stream);
  void *(*memory_data)(const GeozlGpuMemory *memory);
  int (*memory_download)(const GeozlGpuMemory *memory, size_t offset, void *dst,
                         size_t bytes, char *error, size_t errorCapacity);
};

#ifdef GEOZL_GPU_METAL
extern const GeozlGpuBackendOps geozl_gpu_metal_ops;
#endif
#ifdef GEOZL_GPU_CUDA
extern const GeozlGpuBackendOps geozl_gpu_cuda_ops;
#endif
#ifdef GEOZL_GPU_VULKAN
extern const GeozlGpuBackendOps geozl_gpu_vulkan_ops;
#endif
#ifdef GEOZL_GPU_HIP
extern const GeozlGpuBackendOps geozl_gpu_hip_ops;
#endif
#ifdef GEOZL_GPU_WEBGPU
extern const GeozlGpuBackendOps geozl_gpu_webgpu_ops;
#endif

// Backends call this first so their destroy path sees the buffer list.
static inline void geozl_gpu_batch_init(GeozlGpuBatch *batch,
                                        GeozlGpuProgram *program,
                                        const GeozlGpuBuffer buffers[],
                                        size_t bufferCount) {
  batch->program = program;
  memcpy(batch->buffers, buffers, bufferCount * sizeof(*buffers));
  batch->bufferCount = bufferCount;
}

GEOZL_PRINTF(3, 4)
static inline int geozl_gpu_error(char *error, size_t capacity,
                                  const char *format, ...) {
  if (error != NULL && capacity != 0) {
    va_list args;
    va_start(args, format);
    vsnprintf(error, capacity, format, args);
    va_end(args);
  }
  return 1;
}

// Whether two APIs give a GPU the same uuid or LUID. Drivers fill the ones that
// they lack with zeros, as the LUID on Linux.
static inline int geozl_gpu_same_id(const uint8_t *id, const uint8_t *other,
                                    size_t bytes) {
  static const uint8_t none[16];
  return memcmp(id, none, bytes) != 0 && memcmp(id, other, bytes) == 0;
}

static inline int geozl_gpu_external_valid(const GeozlGpuBuffer *buffer) {
  if ((buffer->flags & GEOZL_GPU_EXTERNAL) == 0)
    return buffer->memory == NULL && buffer->memoryOffset == 0;
  return buffer->flags == GEOZL_GPU_EXTERNAL && buffer->memory != NULL &&
         buffer->host == NULL && buffer->staging == NULL &&
         buffer->alias == -1 &&
         buffer->memoryOffset % buffer->elementBytes == 0 &&
         buffer->memoryOffset <= buffer->memory->bytes &&
         buffer->bytes <= buffer->memory->bytes - buffer->memoryOffset;
}

static inline int geozl_gpu_buffers_valid(const GeozlGpuBuffer buffers[],
                                          size_t count) {
  if (buffers == NULL || count == 0 || count > GEOZL_GPU_MAX_BUFFERS)
    return 0;
  for (size_t i = 0; i < count; ++i) {
    const GeozlGpuBuffer *buffer = &buffers[i];
    if (buffer->bytes == 0 || buffer->elementBytes == 0 ||
        buffer->bytes % buffer->elementBytes != 0 || buffer->alias < -1 ||
        buffer->alias >= (int)i || !geozl_gpu_external_valid(buffer) ||
        (buffer->flags & ~(GEOZL_GPU_COPY_IN | GEOZL_GPU_COPY_OUT |
                           GEOZL_GPU_RESULT | GEOZL_GPU_EXTERNAL)) != 0 ||
        ((buffer->flags & (GEOZL_GPU_COPY_IN | GEOZL_GPU_COPY_OUT)) != 0 &&
         buffer->host == NULL) ||
        (buffer->host != NULL &&
         (buffer->flags & (GEOZL_GPU_COPY_IN | GEOZL_GPU_COPY_OUT)) == 0) ||
        (buffer->alias >= 0 && (buffer->host != NULL || buffer->flags != 0 ||
                                buffer->bytes > buffers[buffer->alias].bytes)))
      return 0;
  }
  return 1;
}

static inline int
geozl_gpu_dispatches_valid(const GeozlGpuDispatch dispatches[], size_t count,
                           size_t kernelCount) {
  if (dispatches == NULL || count == 0 || count > GEOZL_GPU_MAX_KERNELS)
    return 0;
  for (size_t i = 0; i < count; ++i) {
    const GeozlGpuDispatch *dispatch = &dispatches[i];
    if (dispatch->kernel >= kernelCount || dispatch->groupsX == 0 ||
        dispatch->groupsY == 0 || dispatch->threads == 0)
      return 0;
  }
  return 1;
}

#endif // GEOZL_GPU_RUNTIME_INTERNAL_H
