#include "lanes_job.h"

#include "runtime/runtime_internal.h"

#include "common/endian.h"

#include <stdlib.h>

int lanes_header_check(const uint8_t *header, size_t headerSize,
                       size_t fixedHeader, size_t elementBytes,
                       size_t decodedBytes) {
  if (headerSize < fixedHeader || header[8] != elementBytes)
    return 1;
  const uint64_t count = geozl_ld_le64(header);
  const uint32_t blockSize = geozl_ld_le32(header + fixedHeader - 4);
  if (count == 0 || count != decodedBytes / elementBytes || blockSize == 0)
    return 1;
  return blockSize < GEOZL_GPU_PIVCO_MIN_BLOCK && blockSize < count ? 2 : 0;
}

int lanes_job_begin(GeozlGpuJob *job) {
  LanesJob *lanes = calloc(1, sizeof(*lanes));
  job->state = lanes;
  if (lanes == NULL)
    return 1;
  lanes->frameCount = job->frameCount;
  lanes->captured = calloc(job->frameCount, sizeof(*lanes->captured));
  lanes->shapes = calloc(job->frameCount, sizeof(*lanes->shapes));
  lanes->plans = calloc(job->frameCount, sizeof(*lanes->plans));
  return lanes->captured == NULL || lanes->shapes == NULL ||
         lanes->plans == NULL;
}

void lanes_job_end(GeozlGpuJob *job) {
  LanesJob *lanes = job->state;
  for (size_t i = 0; lanes->plans != NULL && i < lanes->frameCount; ++i)
    pivco_gpu_plan_free(&lanes->plans[i]);
  free(lanes->plans);
  free(lanes->shapes);
  free(lanes->captured);
  free(lanes);
}

GeozlGpuCapture lanes_job_capture(GeozlGpuJob *job, size_t i,
                                  PivcoCapture *capture, void *scratch) {
  LanesJob *lanes = job->state;
  CapturedFrame *captured = &lanes->captured[i];
  const GeozlGpuJobFrame *source = &job->frames[i];
  const size_t decodedBytes = source->frame->decodedBytes;
  const PivcoCaptureResult result = pivco_capture_frame(
      capture, captured, job->payload + source->payloadOffset,
      source->payloadCapacity, scratch, decodedBytes, source->frame->data,
      source->frame->size);
  if (result != PIVCO_CAPTURE_CODEC)
    return result == PIVCO_CAPTURE_FALLBACK ? GEOZL_GPU_CAPTURE_HOST
                                            : GEOZL_GPU_CAPTURE_INVALID;
  if (lanes_header_check(captured->header, captured->headerSize,
                         captured->fixedHeader, job->elementBytes,
                         decodedBytes) != 0)
    return GEOZL_GPU_CAPTURE_HOST;
  captured->bitsOffset = source->payloadOffset;
  const size_t count = decodedBytes / job->elementBytes;
  lanes->shapes[i] = (GeozlGpuFrameShape){source->outputBase, count, count, 1};
  return GEOZL_GPU_CAPTURE_DEVICE;
}

// Streams the planner refuses return to the host decoder.
GeozlGpuCapture lanes_job_plan(GeozlGpuJob *job, size_t i) {
  LanesJob *lanes = job->state;
  return pivco_gpu_plan_build(&lanes->plans[i], &lanes->captured[i],
                              &lanes->shapes[i], 1, job->payload,
                              job->payloadBytes, job->elementBytes) != 0
             ? GEOZL_GPU_CAPTURE_HOST
             : GEOZL_GPU_CAPTURE_DEVICE;
}

static int plan_error(const GeozlGpuJob *job, const PivcoGpuPlan *plan,
                      char *error, size_t errorCapacity) {
  if (plan->errorFrame == SIZE_MAX)
    return geozl_gpu_error(error, errorCapacity, "%s", plan->error);
  const size_t frame = job->frameIds[plan->errorFrame];
  if (plan->errorLane == SIZE_MAX)
    return geozl_gpu_error(error, errorCapacity, "%s in frame %zu", plan->error,
                           frame);
  return geozl_gpu_error(error, errorCapacity, "%s in lane %zu of frame %zu",
                         plan->error, plan->errorLane, frame);
}

int lanes_job_build(GeozlGpuJob *job, char *error, size_t errorCapacity) {
  LanesJob *lanes = job->state;
  for (size_t i = 0; i < job->frameCount; ++i) {
    const size_t slot = job->frames[i].slot;
    if (slot != i) {
      lanes->captured[i] = lanes->captured[slot];
      lanes->shapes[i] = lanes->shapes[slot];
    }
    lanes->shapes[i].outOff = job->frames[i].outputBase;
  }

  // Capture plans remain valid only when no frame fell back to the host.
  GeozlGpuArena *staging = job->staging;
  const GeozlGpuHostAlloc alloc = geozl_gpu_arena_allocator(staging);
  PivcoGpuPlan plan;
  if ((job->frameCount == lanes->frameCount
           ? pivco_gpu_plan_merge(&plan, lanes->plans, job->frameCount, &alloc)
           : pivco_gpu_plan_build_parallel(
                 &plan, lanes->captured, lanes->shapes, job->frameCount,
                 job->payload, job->payloadBytes, job->elementBytes,
                 job->threads, &alloc)) != 0)
    return plan_error(job, &plan, error, errorCapacity);

  // The sink of the padding blocks lies past the lanes.
  const size_t laneBytes = plan.laneBytes + 256;
  const size_t resultBytes =
      job->outputBytes > laneBytes ? job->outputBytes : laneBytes;
  GeozlGpuBuffer *buffers = lanes->buffers;
  if (geozl_gpu_job_buffers(job, resultBytes, buffers, error, errorCapacity) !=
      0)
    return 1;
  buffers[LANES_GPU_SYMBOLS] = geozl_gpu_arena_input(
      staging, plan.symbols, plan.symbolCount < 4 ? 4 : plan.symbolCount, 1);
  buffers[LANES_GPU_TREES] = geozl_gpu_arena_input(
      staging, plan.trees, plan.treeCount, sizeof(*plan.trees));
  buffers[LANES_GPU_NODES] = geozl_gpu_arena_input(
      staging, plan.nodes, plan.nodeCount, sizeof(*plan.nodes));
  buffers[LANES_GPU_PIVCO_BLOCKS] =
      geozl_gpu_arena_input(staging, plan.pivcoBlocks, plan.pivcoBlockCount,
                            sizeof(*plan.pivcoBlocks));
  buffers[LANES_GPU_LANES] =
      (GeozlGpuBuffer){.bytes = laneBytes, .elementBytes = 1, .alias = -1};
  buffers[LANES_GPU_LANE_BYTES] = (GeozlGpuBuffer){
      .bytes = laneBytes, .elementBytes = 1, .alias = LANES_GPU_LANES};
  buffers[LANES_GPU_SCRATCH] = buffers[GEOZL_GPU_OUTPUT_BYTES];
  buffers[LANES_GPU_LANE_BLOCKS] = geozl_gpu_arena_input(
      staging, plan.laneBlocks, plan.laneBlockCount, sizeof(*plan.laneBlocks));
  buffers[LANES_GPU_JOINS] = geozl_gpu_arena_input(
      staging, plan.joins, plan.joinCount, sizeof(*plan.joins));

  job->work = (GeozlGpuWork){
      .buffers = buffers,
      .bufferCount = LANES_GPU_BUFFERS,
      .dispatches = lanes->dispatches,
      .output = GEOZL_GPU_OUTPUT,
      .temporary = LANES_GPU_SCRATCH,
      .resultBytes = resultBytes,
  };
  size_t *count = &job->work.dispatchCount;
  if (plan.pivcoBlockCount != 0 &&
      geozl_gpu_dispatch_add(lanes->dispatches, count, LANES_GPU_DECODE_SYMBOLS,
                             plan.pivcoBlockCount, 1, error, errorCapacity))
    return 1;
  if (plan.laneBlockCount != 0 &&
      geozl_gpu_dispatch_add(lanes->dispatches, count,
                             LANES_GPU_UNPACK_LANE_BLOCKS,
                             plan.laneBlockCount / 4, 1, error, errorCapacity))
    return 1;
  return geozl_gpu_dispatch_add(lanes->dispatches, count, LANES_GPU_JOIN_LANES,
                                plan.joinCount, 1, error, errorCapacity);
}
