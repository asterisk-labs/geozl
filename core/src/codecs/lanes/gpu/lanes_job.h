#ifndef GEOZL_GPU_LANES_JOB_H
#define GEOZL_GPU_LANES_JOB_H

#include "pivco_capture.h"
#include "pivco_plan.h"
#include "runtime/codec.h"
#include "runtime/frame_shape.h"

#include <stddef.h>
#include <stdint.h>

// The steps of a lanes decode, for lanes and for every codec whose program
// starts with lanes.slang.

// The kernels of lanes.slang.
#define LANES_GPU_KERNEL_NAMES                                                 \
  "decode_symbols", "unpack_lane_blocks", "join_lanes"
enum {
  LANES_GPU_DECODE_SYMBOLS,
  LANES_GPU_UNPACK_LANE_BLOCKS,
  LANES_GPU_JOIN_LANES,
  LANES_GPU_KERNELS,
};

// Its buffers after the ones every codec has.
enum {
  LANES_GPU_SYMBOLS = GEOZL_GPU_OWN_BUFFERS,
  LANES_GPU_TREES,
  LANES_GPU_NODES,
  LANES_GPU_PIVCO_BLOCKS,
  LANES_GPU_LANES,
  LANES_GPU_LANE_BYTES,
  LANES_GPU_SCRATCH, // the output, where odd tree levels decode
  LANES_GPU_LANE_BLOCKS,
  LANES_GPU_JOINS,
  LANES_GPU_BUFFERS,
};

// job->state of these codecs. Codecs with more buffers and dispatches append
// them after lanes_job_build.
typedef struct {
  size_t frameCount;
  CapturedFrame *captured;
  GeozlGpuFrameShape *shapes;
  PivcoGpuPlan *plans; // one per frame before host fallbacks
  GeozlGpuBuffer buffers[GEOZL_GPU_MAX_BUFFERS];
  GeozlGpuDispatch dispatches[GEOZL_GPU_MAX_KERNELS];
} LanesJob;

// Checks the header fields the codecs share. Returns 1 when they disagree with
// the frame and 2 when its blocks are too small for the GPU.
int lanes_header_check(const uint8_t *header, size_t headerSize,
                       size_t fixedHeader, size_t elementBytes,
                       size_t decodedBytes);

int lanes_job_begin(GeozlGpuJob *job);
void lanes_job_end(GeozlGpuJob *job);
// Captures frame i and sets its shape to one row.
GeozlGpuCapture lanes_job_capture(GeozlGpuJob *job, size_t i,
                                  PivcoCapture *capture, void *scratch);
// Plans captured frame i.
GeozlGpuCapture lanes_job_plan(GeozlGpuJob *job, size_t i);
int lanes_job_build(GeozlGpuJob *job, char *error, size_t errorCapacity);

#endif // GEOZL_GPU_LANES_JOB_H
