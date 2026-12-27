#ifndef GEOZL_GPU_BAND_PLAN_H
#define GEOZL_GPU_BAND_PLAN_H

#include "codecs/pfor/gpu/pfor_plan.h"
#include "runtime/host_alloc.h"

#include <stddef.h>
#include <stdint.h>

// These structs must match planar_zigzag_pfor.slang.
typedef struct {
  uint32_t payloadOffset, payloadSize, blockCount, firstBlock, frame, pad[3];
} GpuPforBandFrame;

typedef struct {
  uint32_t header, rest;
} GpuPforBlockRef;

typedef struct {
  uint32_t frame, first, count, firstChunk;
} GpuPforBlockChunk;

typedef struct {
  uint32_t firstBlock, blockCount, outputBase, width, height, frame, columns,
      pad;
} GpuPforStrip;

typedef struct {
  GpuPforBandFrame *frames; // padded to whole groups of four with empty frames
  size_t frameCount;
  GpuPforStrip *strips; // padded the same way with empty strips
  size_t stripCount;
  GpuPforBlockChunk *chunks; // padded the same way with empty chunks
  size_t chunkCount;
  size_t blockCount; // GpuPforBlockRef entries the GPU writes
  int borrowed; // the arrays belong to the allocator the plan was built with
  const char *error;
  size_t errorFrame;
} PforGpuBandPlan;

int pfor_gpu_band_plan_build(PforGpuBandPlan *plan, const PforGpuFrame *frames,
                             size_t frameCount, const size_t frameIds[],
                             const GeozlGpuHostAlloc *alloc);
void pfor_gpu_band_plan_free(PforGpuBandPlan *plan);
int pfor_gpu_band_frame_fits(const PforGpuFrame *frame);

enum { PFOR_GPU_STATUS_HEADER = 0, PFOR_GPU_STATUS_POSITIONS = 1 };

#endif // GEOZL_GPU_BAND_PLAN_H
