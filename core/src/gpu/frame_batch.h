#ifndef GEOZL_GPU_FRAME_BATCH_H
#define GEOZL_GPU_FRAME_BATCH_H

#include <stddef.h>
#include <stdint.h>

#define GEOZL_GPU_PAYLOAD_PADDING 64

// Where one decoded frame lands in the output, in elements.
typedef struct {
  size_t outOff;
  size_t nbElts;
  size_t width;
  uint32_t planes;
} GeozlGpuFrameShape;

// Mirrors raw_copy in the pfor and pivco programs. Counts are elements.
typedef struct {
  uint32_t source;
  uint32_t destination;
  uint32_t count;
} GeozlGpuRawCopy;

// copy_raw runs one GPU workgroup per copy, so a large raw frame is cut into
// slices that run in parallel.
#define GEOZL_GPU_RAW_SLICE 16384

// Upper bound on the raw copies of frameCount frames of totalBytes.
size_t geozl_gpu_raw_copy_bound(size_t frameCount, size_t totalBytes,
                                size_t elementBytes);
// Appends the slices of one raw frame of count elements.
void geozl_gpu_raw_copy_add(GeozlGpuRawCopy copies[], size_t *copyCount,
                            uint32_t source, uint32_t destination,
                            size_t count);

typedef struct {
  size_t totalBytes;
  size_t maxFrameBytes;
  size_t payloadCapacity; // Bytes the frame capture may fill.
  size_t payloadBytes;    // Allocation size, including the trailing guard.
} GeozlGpuFrameBatchInfo;

int geozl_gpu_frame_batch_inspect(const void *const frames[],
                                  const size_t frameSizes[], size_t frameCount,
                                  size_t elementBytes, size_t maxOutputBytes,
                                  size_t outputSizes[],
                                  GeozlGpuFrameBatchInfo *info, char *error,
                                  size_t errorCapacity);

#endif // GEOZL_GPU_FRAME_BATCH_H
