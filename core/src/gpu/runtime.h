#ifndef GEOZL_GPU_RUNTIME_H
#define GEOZL_GPU_RUNTIME_H

#include <stddef.h>

#define GEOZL_GPU_MAX_BUFFERS 16
#define GEOZL_GPU_MAX_KERNELS 8
// Buffers bound from staging start at multiples of this, which meets the
// offset rules of Metal, CUDA and Vulkan.
#define GEOZL_GPU_STAGING_ALIGNMENT 256

enum {
  GEOZL_GPU_COPY_IN = 1u,
  GEOZL_GPU_COPY_OUT = 2u,
  GEOZL_GPU_RESULT = 4u,
  GEOZL_GPU_EXTERNAL = 8u,
};

// Each backend compiles in only when its GEOZL_GPU_<NAME> macro is defined.
// New backends append here; the values are not stored anywhere.
typedef enum {
  GEOZL_GPU_BACKEND_METAL,
  GEOZL_GPU_BACKEND_CUDA,
  GEOZL_GPU_BACKEND_VULKAN,
} GeozlGpuBackendId;

typedef struct GeozlGpuProgram GeozlGpuProgram;
typedef struct GeozlGpuBatch GeozlGpuBatch;
typedef struct GeozlGpuMemory GeozlGpuMemory;
typedef struct GeozlGpuStaging GeozlGpuStaging;

typedef struct {
  // A staged COPY_IN binds in place. COPY_OUT returns it to the same staging
  // before the batch completes. EXTERNAL binds memory at memoryOffset.
  void *host;
  size_t bytes;
  size_t elementBytes;
  unsigned flags;
  int alias;
  GeozlGpuStaging *staging;
  const GeozlGpuMemory *memory;
  size_t memoryOffset;
} GeozlGpuBuffer;

typedef struct {
  unsigned kernel;
  unsigned groupsX;
  unsigned groupsY;
  unsigned threads;
} GeozlGpuDispatch;

typedef struct {
  double upload;
  double dispatch[GEOZL_GPU_MAX_KERNELS];
} GeozlGpuRunTimes;

// Programs own the backend device and compiled kernels. Batches own their
// device buffers and must be destroyed before their program. A program and its
// batches may be reused between calls, but are not safe to run concurrently.

int geozl_gpu_backend_available(GeozlGpuBackendId backend);

// module is Metal source for METAL, PTX for CUDA and SPIR-V for VULKAN,
// compiled by Slang from gpu/kernels. Returns NULL when the backend is not
// built in.
GeozlGpuProgram *geozl_gpu_program_create(GeozlGpuBackendId backend,
                                          const void *module, size_t moduleSize,
                                          int device,
                                          const char *const kernels[],
                                          size_t kernelCount, char *error,
                                          size_t errorCapacity);
void geozl_gpu_program_destroy(GeozlGpuProgram *program);

const char *geozl_gpu_program_backend(const GeozlGpuProgram *program);
const char *geozl_gpu_program_device(const GeozlGpuProgram *program);
// Byte offsets of external memory bound to a batch must be multiples of this.
size_t geozl_gpu_program_alignment(const GeozlGpuProgram *program);

// Host memory that uploads without a host copy, page-locked on CUDA, shared on
// Metal and mapped on Vulkan. Inputs written here skip the copy into a batch.
// Any program on the staging program's device may read it, and it must outlive
// those batches.
GeozlGpuStaging *geozl_gpu_staging_create(GeozlGpuProgram *program,
                                          size_t bytes, char *error,
                                          size_t errorCapacity);
void geozl_gpu_staging_destroy(GeozlGpuStaging *staging);
void *geozl_gpu_staging_data(const GeozlGpuStaging *staging);
size_t geozl_gpu_staging_capacity(const GeozlGpuStaging *staging);

GeozlGpuBatch *geozl_gpu_batch_create(GeozlGpuProgram *program,
                                      const GeozlGpuBuffer buffers[],
                                      size_t bufferCount, char *error,
                                      size_t errorCapacity);
void geozl_gpu_batch_destroy(GeozlGpuBatch *batch);

int geozl_gpu_batch_run(GeozlGpuBatch *batch,
                        const GeozlGpuDispatch dispatches[],
                        size_t dispatchCount, GeozlGpuRunTimes *times,
                        char *error, size_t errorCapacity);

// Queues the upload and dispatches without timing them. On CUDA they run on
// stream, a CUstream where NULL is the legacy default stream, and the call
// returns once they are queued; Metal ignores stream and returns when they
// finish. Vulkan ignores stream and returns once they are queued. Its
// dispatches run after those of earlier batches, and its copies after theirs,
// but a batch must wait for an earlier one whose output copies read memory it
// writes. Inputs and the batch must stay alive until batch_wait returns.
int geozl_gpu_batch_enqueue(GeozlGpuBatch *batch,
                            const GeozlGpuDispatch dispatches[],
                            size_t dispatchCount, void *stream, char *error,
                            size_t errorCapacity);
int geozl_gpu_batch_wait(GeozlGpuBatch *batch, char *error,
                         size_t errorCapacity);

// Copy non-staged COPY_OUT buffers to host.
int geozl_gpu_batch_download(GeozlGpuBatch *batch, char *error,
                             size_t errorCapacity);

// Transfers ownership of a device allocation out of the batch. The buffer must
// be marked GEOZL_GPU_RESULT, must not alias another buffer and must not use
// caller-owned storage. Taking a result ends the batch: it can only be
// destroyed afterwards.
GeozlGpuMemory *geozl_gpu_batch_take(GeozlGpuBatch *batch, size_t buffer,
                                     char *error, size_t errorCapacity);

// Device memory on the program's device, owned by the caller.
GeozlGpuMemory *geozl_gpu_memory_create(GeozlGpuProgram *program, size_t bytes,
                                        char *error, size_t errorCapacity);
// Wraps device memory owned elsewhere, a CUdeviceptr on CUDA, an
// id<MTLBuffer> on Metal or, on Vulkan, a VkBuffer that memory_create made on
// the same device. Destroying the wrapper leaves the memory alone.
GeozlGpuMemory *geozl_gpu_memory_wrap(GeozlGpuProgram *program, void *data,
                                      size_t bytes, char *error,
                                      size_t errorCapacity);
void geozl_gpu_memory_destroy(GeozlGpuMemory *memory);
// Nonzero when the program has a memory pool. Memory from
// geozl_gpu_memory_create_on can be used by work queued on stream after the
// call. geozl_gpu_memory_destroy_on frees it once the work already queued on
// stream is done, and geozl_gpu_memory_destroy once the device is idle.
int geozl_gpu_memory_ordered(const GeozlGpuProgram *program);
GeozlGpuMemory *geozl_gpu_memory_create_on(GeozlGpuProgram *program,
                                           size_t bytes, void *stream,
                                           char *error, size_t errorCapacity);
void geozl_gpu_memory_destroy_on(GeozlGpuMemory *memory, void *stream);
const char *geozl_gpu_memory_backend(const GeozlGpuMemory *memory);
int geozl_gpu_memory_device(const GeozlGpuMemory *memory);
void *geozl_gpu_memory_data(const GeozlGpuMemory *memory);
// Capacity is the backing allocation, which may include decoder scratch. Use
// the byte count returned by the decoder for the logical result size.
size_t geozl_gpu_memory_capacity(const GeozlGpuMemory *memory);
size_t geozl_gpu_memory_element_size(const GeozlGpuMemory *memory);
int geozl_gpu_memory_download(const GeozlGpuMemory *memory, void *dst,
                              size_t bytes, char *error, size_t errorCapacity);

#endif // GEOZL_GPU_RUNTIME_H
