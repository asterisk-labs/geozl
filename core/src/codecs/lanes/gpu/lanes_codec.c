#include "pivco_decode.h"

#include "runtime/codec.h"

#include "geozl/ctids.h"

#include "common/endian.h"

#include <stdlib.h>

typedef struct {
  size_t frameCount;
  CapturedFrame *captured;
  GeozlGpuFrameShape *shapes;
  PivcoGpuPlan *plans; // one per frame before host fallbacks
  PivcoGpuWork work;
} LanesJob;

static int grid_limited(GeozlGpuBackendId backend) {
  return backend != GEOZL_GPU_BACKEND_METAL;
}

// Route valid frames with unsupported block sizes or plane shapes to the host.
static int needs_host(uint32_t ctid, const uint8_t *header, size_t headerSize,
                      size_t elementBytes, size_t decodedBytes,
                      GeozlGpuBackendId backend) {
  const int planar = ctid == GEOZL_CTID_PLANAR_ZIGZAG_LANES;
  if (headerSize <
          (planar ? PLANAR_ZIGZAG_LANES_HEADER_FIXED : LANES_HEADER_FIXED) ||
      header[8] != elementBytes)
    return 0;
  const uint64_t count = geozl_ld_le64(header);
  const uint32_t blockSize = geozl_ld_le32(header + (planar ? 17 : 9));
  if (count == 0 || count != decodedBytes / elementBytes || blockSize == 0)
    return 0;
  if (blockSize < GEOZL_GPU_PIVCO_MIN_BLOCK && blockSize < count)
    return 1;
  if (!planar)
    return 0;
  const GeozlGpuFrameShape shape = {0, (size_t)count, geozl_ld_le32(header + 9),
                                    geozl_ld_le32(header + 13)};
  if (shape.width == 0 || shape.planes == 0 || count % shape.planes != 0 ||
      count / shape.planes % shape.width != 0)
    return 0;
  return !geozl_gpu_plane_shape_fits(&shape, grid_limited(backend));
}

static void reader_destroy(void *reader) {
  pivco_capture_destroy(reader);
  free(reader);
}

// Without verification the compressed checksum is skipped as on the host.
static void *reader_create(int verifyChecksums) {
  PivcoCapture *reader = calloc(1, sizeof(*reader));
  if (reader == NULL)
    return NULL;
  if (pivco_capture_init(reader, NULL, 0) != 0 ||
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

static void end(GeozlGpuJob *job) {
  LanesJob *lanes = job->state;
  pivco_gpu_work_free(&lanes->work);
  for (size_t i = 0; lanes->plans != NULL && i < lanes->frameCount; ++i)
    pivco_gpu_plan_free(&lanes->plans[i]);
  free(lanes->plans);
  free(lanes->shapes);
  free(lanes->captured);
  free(lanes);
}

// Unsupported frames return to the host decoder.
static GeozlGpuCapture capture(GeozlGpuJob *job, size_t i, void *opaque,
                               void *scratch) {
  LanesJob *lanes = job->state;
  PivcoCapture *reader = opaque;
  const GeozlGpuJobFrame *source = &job->frames[i];
  reader->payload = job->payload + source->payloadOffset;
  reader->payloadSize = 0;
  reader->payloadCapacity = source->payloadCapacity;
  CapturedFrame *captured = &lanes->captured[i];
  const PivcoCaptureResult result = pivco_capture_frame(
      reader, captured, scratch, source->frame->decodedBytes,
      source->frame->data, source->frame->size);
  if (result != PIVCO_CAPTURE_CODEC)
    return result == PIVCO_CAPTURE_FALLBACK ? GEOZL_GPU_CAPTURE_HOST
                                            : GEOZL_GPU_CAPTURE_INVALID;

  GeozlGpuFrameShape *shape = &lanes->shapes[i];
  if (pivco_gpu_frame_init(captured, shape, source->payloadOffset,
                           job->elementBytes, source->frame->decodedBytes,
                           source->outputBase) != 0 ||
      (captured->kind == PIVCO_CAPTURE_KIND_PLANAR_ZIGZAG) !=
          (source->ctid == GEOZL_CTID_PLANAR_ZIGZAG_LANES) ||
      (captured->kind == PIVCO_CAPTURE_KIND_PLANAR_ZIGZAG &&
       !geozl_gpu_plane_shape_fits(shape, grid_limited(job->backend))) ||
      pivco_gpu_plan_build(&lanes->plans[i], captured, shape, 1, job->payload,
                           job->payloadBytes, job->elementBytes) != 0)
    return GEOZL_GPU_CAPTURE_HOST;
  return GEOZL_GPU_CAPTURE_DEVICE;
}

static int build(GeozlGpuJob *job, char *error, size_t errorCapacity) {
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
  PivcoGpuWork *work = &lanes->work;
  if (pivco_gpu_work_build(
          work, job->staging, job->elementBytes, lanes->captured, lanes->shapes,
          job->frameCount, job->frameIds, job->payload, job->payloadBytes, NULL,
          0, NULL, 0, job->outputBytes,
          job->frameCount == lanes->frameCount ? lanes->plans : NULL,
          job->threads, error, errorCapacity) != 0)
    return 1;
  job->work = (GeozlGpuWork){
      .buffers = work->buffers,
      .bufferCount = PIVCO_GPU_BUFFERS,
      .dispatches = work->dispatches,
      .dispatchCount = work->dispatchCount,
      .output = PIVCO_GPU_OUTPUT,
      .temporary = PIVCO_GPU_TEMPORARY,
      .resultBytes = work->resultBytes,
  };
  return 0;
}

const GeozlGpuCodec geozl_lanes_gpu_codec = {
    .program = "pivco",
    .kernels = pivco_gpu_kernels,
    .kernelCount = PIVCO_GPU_KERNELS,
    .widths = 1 | 2 | 4,
    .ctids = {GEOZL_CTID_LANES, GEOZL_CTID_PLANAR_ZIGZAG_LANES},
    .needs_host = needs_host,
    .reader_create = reader_create,
    .reader_destroy = reader_destroy,
    .begin = begin,
    .end = end,
    .capture = capture,
    .build = build,
};
