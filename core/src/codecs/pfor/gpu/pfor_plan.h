#ifndef GEOZL_GPU_PFOR_PLAN_H
#define GEOZL_GPU_PFOR_PLAN_H

#include "runtime/frame_shape.h"
#include "runtime/host_alloc.h"

#include <stddef.h>
#include <stdint.h>

typedef struct {
  GeozlGpuFrameShape shape;
  size_t payloadOffset;
  size_t payloadSize;
} PforGpuFrame;

// Must match block_task in pfor.slang.
typedef struct {
  uint32_t payloadOffset;
  uint32_t outputBase;
  uint32_t count;
  uint32_t pad;
} GpuPforBlock;

typedef struct {
  GpuPforBlock *blocks;
  size_t blockCount;
  size_t realBlockCount;
  size_t blocksWithExceptions;
  size_t exceptionCount;
  int borrowed; // blocks belong to the allocator the plan was built with
  const char *error;
  size_t errorFrame;
  size_t errorBlock;
} PforGpuPlan;

typedef struct {
  size_t bytes;
  unsigned exceptions;
} PforGpuBlockInfo;

int pfor_gpu_block_info(const uint8_t *block, size_t available,
                        size_t elementBytes, PforGpuBlockInfo *info);

typedef struct {
  size_t blocksWithExceptions;
  size_t exceptionCount;
  const char *error;
  size_t errorBlock;
} PforGpuFrameTally;

int pfor_gpu_plan_frame(GpuPforBlock blocks[], const PforGpuFrame *frame,
                        const uint8_t *payload, size_t elementBytes,
                        PforGpuFrameTally *tally);
// Wrap caller-owned blocks. Capacity must be realBlocks rounded up to four.
void pfor_gpu_plan_wrap(PforGpuPlan *plan, GpuPforBlock blocks[],
                        size_t realBlocks);

int pfor_gpu_plan_build(PforGpuPlan *plan, const PforGpuFrame *frames,
                        size_t frameCount, const uint8_t *payload,
                        size_t payloadSize, size_t elementBytes);
int pfor_gpu_plan_build_parallel(PforGpuPlan *plan, const PforGpuFrame *frames,
                                 size_t frameCount, const uint8_t *payload,
                                 size_t payloadSize, size_t elementBytes,
                                 size_t threadCount,
                                 const GeozlGpuHostAlloc *alloc);
void pfor_gpu_plan_free(PforGpuPlan *plan);

#endif // GEOZL_GPU_PFOR_PLAN_H
