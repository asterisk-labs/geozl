#ifndef BLOSC_LAUNCH_H
#define BLOSC_LAUNCH_H

#include "runtime/runtime.h"

// Loads this folder's embedded kernels through GeoZL's GPU runtime.

GeozlGpuProgram *blosc_program_create(GeozlGpuBackendId backend, int device,
                                      const char *module,
                                      const char *const kernels[],
                                      size_t kernelCount, char *error,
                                      size_t errorCapacity);

typedef enum {
  BLOSC_DONE,
  BLOSC_FAILED,
  BLOSC_NO_ROOM, // a smaller pass may fit
} BloscResult;

// Makes *memory hold this many bytes or more. Its contents are lost when it
// grows, and nothing in a queue may be using it.
BloscResult blosc_memory_reserve(GeozlGpuProgram *program,
                                 GeozlGpuMemory **memory, size_t bytes,
                                 char *error, size_t errorCapacity);

#define BLOSC_QUEUE_LAUNCHES 32

// The queue ignores later launches after an error, so a list of launches needs
// one check, the one of blosc_queue_finish.
typedef struct {
  GeozlGpuBatch *batches[BLOSC_QUEUE_LAUNCHES];
  size_t count;
  void *stream;
  BloscResult result;
  char *error;
  size_t errorCapacity;
} BloscQueue;

void blosc_queue_launch(BloscQueue *queue, GeozlGpuProgram *program,
                        const GeozlGpuBuffer buffers[], size_t bufferCount,
                        GeozlGpuDispatch dispatch);

// Waits for everything in the queue and leaves it empty.
BloscResult blosc_queue_finish(BloscQueue *queue);

static inline GeozlGpuBuffer blosc_buffer(const GeozlGpuMemory *memory,
                                          size_t offset, size_t bytes,
                                          size_t elementBytes) {
  return (GeozlGpuBuffer){.bytes = bytes,
                          .elementBytes = elementBytes,
                          .flags = GEOZL_GPU_EXTERNAL,
                          .alias = -1,
                          .memory = memory,
                          .memoryOffset = offset};
}

#endif // BLOSC_LAUNCH_H
