#include "pfor_decode.h"

#include "runtime/codec.h"

#include "geozl/ctids.h"

#include "codecs/pfor/pfor_check.h"

#include <stdlib.h>

typedef struct {
  size_t frameCount;
  PforGpuFrame *frames;
  // First block of each pfor frame. The GPU plans those of planar_zigzag_pfor.
  size_t *firstBlocks;
  GpuPforBlock *blocks;
  size_t blockCount;
  PforGpuWork work;
} PforJob;

static void reader_destroy(void *reader) {
  pfor_capture_destroy(reader);
  free(reader);
}

// Without verification the compressed checksum is skipped as on the host.
static void *reader_create(int verifyChecksums) {
  PforCapture *reader = calloc(1, sizeof(*reader));
  if (reader == NULL)
    return NULL;
  if (pfor_capture_init(reader, NULL, 0) != 0 ||
      ZL_isError(
          ZL_DCtx_setParameter(reader->dctx, ZL_DParam_checkCompressedChecksum,
                               verifyChecksums ? ZL_TernaryParam_enable
                                               : ZL_TernaryParam_disable))) {
    reader_destroy(reader);
    return NULL;
  }
  return reader;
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
    if (job->frames[i].ctid != GEOZL_CTID_PFOR)
      continue;
    const size_t count = job->frames[i].frame->decodedBytes / job->elementBytes;
    pfor->firstBlocks[i] = pfor->blockCount;
    pfor->blockCount += (count + GEOZL_PFOR_BLOCK - 1) / GEOZL_PFOR_BLOCK;
  }
  // build plans the blocks if staging cannot hold the capture plans.
  if (pfor->blockCount != 0)
    pfor->blocks = geozl_gpu_arena_alloc(
        job->staging, (pfor->blockCount + 3) / 4 * 4 * sizeof(*pfor->blocks));
  return 0;
}

static void end(GeozlGpuJob *job) {
  PforJob *pfor = job->state;
  pfor_gpu_work_free(&pfor->work);
  free(pfor->firstBlocks);
  free(pfor->frames);
  free(pfor);
}

// Unsupported frames return to the host decoder.
static GeozlGpuCapture capture(GeozlGpuJob *job, size_t i, void *opaque,
                               void *scratch) {
  PforJob *pfor = job->state;
  PforCapture *reader = opaque;
  const GeozlGpuJobFrame *source = &job->frames[i];
  reader->payload = job->payload + source->payloadOffset;
  reader->payloadSize = 0;
  reader->payloadCapacity = source->payloadCapacity;
  CapturedPforFrame captured;
  const PforCaptureResult result = pfor_capture_frame(
      reader, &captured, scratch, source->frame->decodedBytes,
      source->frame->data, source->frame->size);
  if (result != PFOR_CAPTURE_CODEC)
    return result == PFOR_CAPTURE_FALLBACK ? GEOZL_GPU_CAPTURE_HOST
                                           : GEOZL_GPU_CAPTURE_INVALID;

  PforGpuFrame *frame = &pfor->frames[i];
  if (pfor_gpu_frame_init(frame, &captured, source->payloadOffset,
                          job->elementBytes, source->frame->decodedBytes,
                          source->outputBase) != 0 ||
      (frame->transform == PFOR_GPU_ID) != (source->ctid == GEOZL_CTID_PFOR))
    return GEOZL_GPU_CAPTURE_HOST;
  if (frame->transform == PFOR_GPU_PLANAR_ZIGZAG)
    return pfor_gpu_band_frame_fits(frame) ? GEOZL_GPU_CAPTURE_DEVICE
                                           : GEOZL_GPU_CAPTURE_HOST;
  PforGpuFrameTally tally;
  if (pfor->blocks != NULL &&
      pfor_gpu_plan_frame(pfor->blocks + pfor->firstBlocks[i], frame,
                          job->payload, job->elementBytes, &tally) != 0)
    return GEOZL_GPU_CAPTURE_HOST;
  return GEOZL_GPU_CAPTURE_DEVICE;
}

static int build(GeozlGpuJob *job, char *error, size_t errorCapacity) {
  PforJob *pfor = job->state;
  for (size_t i = 0; i < job->frameCount; ++i) {
    pfor->frames[i] = pfor->frames[job->frames[i].slot];
    pfor->frames[i].shape.outOff = job->frames[i].outputBase;
  }
  // Capture plans remain valid only when no frame fell back to the host.
  const int planned = job->frameCount == pfor->frameCount &&
                      (pfor->blockCount == 0 || pfor->blocks != NULL);
  PforGpuPlan plan = {0};
  if (planned && pfor->blocks != NULL)
    pfor_gpu_plan_wrap(&plan, pfor->blocks, pfor->blockCount);
  PforGpuWork *work = &pfor->work;
  if (pfor_gpu_work_build(work, job->staging, job->elementBytes, pfor->frames,
                          job->frameCount, job->frameIds, job->payload,
                          job->payloadBytes, NULL, 0, NULL, 0, job->outputBytes,
                          planned ? &plan : NULL, job->threads, error,
                          errorCapacity) != 0)
    return 1;
  job->work = (GeozlGpuWork){
      .buffers = work->buffers,
      .bufferCount = PFOR_GPU_BUFFERS,
      .dispatches = work->dispatches,
      .dispatchCount = work->dispatchCount,
      .output = PFOR_GPU_OUTPUT,
      .temporary = -1,
      .resultBytes = job->outputBytes,
      .status = work->status,
  };
  return 0;
}

const GeozlGpuCodec geozl_pfor_gpu_codec = {
    .program = "pfor",
    .kernels = pfor_gpu_kernels,
    .kernelCount = PFOR_GPU_KERNELS,
    .widths = 1 | 2,
    .ctids = {GEOZL_CTID_PFOR, GEOZL_CTID_PLANAR_ZIGZAG_PFOR},
    .reader_create = reader_create,
    .reader_destroy = reader_destroy,
    .begin = begin,
    .end = end,
    .capture = capture,
    .build = build,
    .check = pfor_gpu_status_check,
};
