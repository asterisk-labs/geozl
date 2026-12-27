#include "pfor_capture.h"
#include "pfor_plan.h"

#include "runtime/codec.h"
#include "runtime/runtime_internal.h"

#include "geozl/ctids.h"

#include "codecs/pfor/decode_pfor_binding.h"
#include "codecs/pfor/pfor_check.h"

#include <stdlib.h>

// Buffers of pfor.slang after the ones every codec has.
enum { BLOCKS = GEOZL_GPU_OWN_BUFFERS, BUFFERS };

static const char *const kernels[] = {"unpack_blocks"};

typedef struct {
  size_t frameCount;
  PforGpuFrame *frames;
  size_t *firstBlocks; // of each frame in blocks
  GpuPforBlock *blocks;
  size_t blockCount;
  GeozlGpuBuffer buffers[BUFFERS];
  GeozlGpuDispatch dispatch;
} PforJob;

static void *reader_create(int verifyChecksums) {
  const ZL_TypedDecoderDesc decoder = DI_PFOR(GEOZL_CTID_PFOR);
  return pfor_capture_create(&decoder, PFOR_HEADER_SIZE, verifyChecksums);
}

static int begin(GeozlGpuJob *job) {
  PforJob *pfor = calloc(1, sizeof(*pfor));
  job->state = pfor;
  if (pfor == NULL)
    return 1;
  pfor->frameCount = job->frameCount;
  pfor->frames = calloc(job->frameCount, sizeof(*pfor->frames));
  pfor->firstBlocks = calloc(job->frameCount, sizeof(*pfor->firstBlocks));
  if (pfor->frames == NULL || pfor->firstBlocks == NULL)
    return 1;
  for (size_t i = 0; i < job->frameCount; ++i) {
    const size_t count = job->frames[i].frame->decodedBytes / job->elementBytes;
    pfor->firstBlocks[i] = pfor->blockCount;
    pfor->blockCount += (count + GEOZL_PFOR_BLOCK - 1) / GEOZL_PFOR_BLOCK;
  }
  // build plans the blocks if staging cannot hold the capture plans.
  pfor->blocks = geozl_gpu_arena_alloc(
      job->staging, (pfor->blockCount + 3) / 4 * 4 * sizeof(*pfor->blocks));
  return 0;
}

static void end(GeozlGpuJob *job) {
  PforJob *pfor = job->state;
  free(pfor->firstBlocks);
  free(pfor->frames);
  free(pfor);
}

// Unsupported frames return to the host decoder.
static GeozlGpuCapture capture(GeozlGpuJob *job, size_t i, void *reader,
                               void *scratch) {
  PforJob *pfor = job->state;
  PforGpuFrame *frame = &pfor->frames[i];
  CapturedPforFrame captured;
  const GeozlGpuCapture result =
      pfor_capture_job_frame(reader, job, i, scratch, &captured, frame);
  PforGpuFrameTally tally;
  if (result == GEOZL_GPU_CAPTURE_DEVICE && pfor->blocks != NULL &&
      pfor_gpu_plan_frame(pfor->blocks + pfor->firstBlocks[i], frame,
                          job->payload, job->elementBytes, &tally) != 0)
    return GEOZL_GPU_CAPTURE_HOST;
  return result;
}

static int plan_error(const GeozlGpuJob *job, const PforGpuPlan *plan,
                      char *error, size_t errorCapacity) {
  if (plan->errorFrame == SIZE_MAX)
    return geozl_gpu_error(error, errorCapacity, "%s", plan->error);
  const size_t frame = job->frameIds[plan->errorFrame];
  if (plan->errorBlock == SIZE_MAX)
    return geozl_gpu_error(error, errorCapacity, "%s in frame %zu", plan->error,
                           frame);
  return geozl_gpu_error(error, errorCapacity, "%s in block %zu of frame %zu",
                         plan->error, plan->errorBlock, frame);
}

static int build(GeozlGpuJob *job, char *error, size_t errorCapacity) {
  PforJob *pfor = job->state;
  for (size_t i = 0; i < job->frameCount; ++i) {
    pfor->frames[i] = pfor->frames[job->frames[i].slot];
    pfor->frames[i].shape.outOff = job->frames[i].outputBase;
  }
  if (geozl_gpu_job_buffers(job, job->outputBytes, pfor->buffers, error,
                            errorCapacity) != 0)
    return 1;

  // Capture plans remain valid only when no frame fell back to the host.
  PforGpuPlan plan;
  if (job->frameCount == pfor->frameCount && pfor->blocks != NULL) {
    pfor_gpu_plan_wrap(&plan, pfor->blocks, pfor->blockCount);
  } else {
    const GeozlGpuHostAlloc alloc = geozl_gpu_arena_allocator(job->staging);
    if (pfor_gpu_plan_build_parallel(
            &plan, pfor->frames, job->frameCount, job->payload,
            job->payloadBytes, job->elementBytes, job->threads, &alloc) != 0)
      return plan_error(job, &plan, error, errorCapacity);
  }
  pfor->buffers[BLOCKS] = geozl_gpu_arena_input(
      job->staging, plan.blocks, plan.blockCount, sizeof(*plan.blocks));

  size_t dispatchCount = 0;
  if (geozl_gpu_dispatch_add(&pfor->dispatch, &dispatchCount, 0,
                             plan.blockCount / 4, 1, error, errorCapacity) != 0)
    return 1;
  job->work = (GeozlGpuWork){
      .buffers = pfor->buffers,
      .bufferCount = BUFFERS,
      .dispatches = &pfor->dispatch,
      .dispatchCount = dispatchCount,
      .output = GEOZL_GPU_OUTPUT,
      .temporary = -1,
      .resultBytes = job->outputBytes,
  };
  return 0;
}

const GeozlGpuCodec geozl_pfor_gpu_codec = {
    .program = "pfor",
    .ctids = {GEOZL_CTID_PFOR},
    .kernels = kernels,
    .kernelCount = sizeof(kernels) / sizeof(kernels[0]),
    .widths = 1 | 2,
    .reader_create = reader_create,
    .reader_destroy = pfor_capture_destroy,
    .begin = begin,
    .end = end,
    .capture = capture,
    .build = build,
};
