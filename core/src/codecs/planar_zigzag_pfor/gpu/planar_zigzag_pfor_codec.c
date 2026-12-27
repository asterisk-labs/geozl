#include "band_plan.h"

#include "codecs/pfor/gpu/pfor_capture.h"
#include "runtime/codec.h"
#include "runtime/runtime_internal.h"

#include "geozl/ctids.h"

#include "codecs/planar_zigzag_pfor/decode_planar_zigzag_pfor_binding.h"
#include "common/endian.h"

#include <stdlib.h>

// Buffers of planar_zigzag_pfor.slang after the ones every codec has.
enum {
  FRAMES = GEOZL_GPU_OWN_BUFFERS,
  STRIPS,
  BLOCKS,
  STATUS,
  CHUNKS,
  CHUNK_SIZES,
  BUFFERS,
};

enum { SIZE_CHUNKS, PLAN_BLOCKS, DECODE_STRIPS, KERNELS };

static const char *const kernels[KERNELS] = {"size_chunks", "plan_blocks",
                                             "decode_strips"};

typedef struct {
  PforGpuFrame *frames;
  GeozlGpuBuffer buffers[BUFFERS];
  GeozlGpuDispatch dispatches[GEOZL_GPU_MAX_KERNELS];
  size_t dispatchCount;
} BandJob;

static void *reader_create(int verifyChecksums) {
  const ZL_TypedDecoderDesc decoder =
      DI_PLANAR_ZIGZAG_PFOR(GEOZL_CTID_PLANAR_ZIGZAG_PFOR);
  return pfor_capture_create(&decoder, PLANAR_ZIGZAG_PFOR_HEADER_SIZE,
                             verifyChecksums);
}

static int begin(GeozlGpuJob *job) {
  BandJob *band = calloc(1, sizeof(*band));
  job->state = band;
  if (band == NULL)
    return 1;
  band->frames = calloc(job->frameCount, sizeof(*band->frames));
  return band->frames == NULL;
}

static void end(GeozlGpuJob *job) {
  BandJob *band = job->state;
  free(band->frames);
  free(band);
}

// The kernels check the blocks, so capture reads only the frame geometry.
static GeozlGpuCapture capture(GeozlGpuJob *job, size_t i, void *reader,
                               void *scratch) {
  BandJob *band = job->state;
  PforGpuFrame *frame = &band->frames[i];
  CapturedPforFrame captured;
  const GeozlGpuCapture result =
      pfor_capture_job_frame(reader, job, i, scratch, &captured, frame);
  if (result != GEOZL_GPU_CAPTURE_DEVICE)
    return result;
  const size_t count = frame->shape.nbElts;
  const uint32_t width = geozl_ld_le32(captured.header + 9);
  const uint32_t planes = geozl_ld_le32(captured.header + 13);
  if (width == 0 || planes == 0 || count % planes != 0 ||
      count / planes % width != 0)
    return GEOZL_GPU_CAPTURE_INVALID;
  frame->shape.width = width;
  frame->shape.planes = planes;
  return pfor_gpu_band_frame_fits(frame) ? GEOZL_GPU_CAPTURE_DEVICE
                                         : GEOZL_GPU_CAPTURE_HOST;
}

static GeozlGpuBuffer device_only(size_t count, size_t elementBytes) {
  return (GeozlGpuBuffer){
      .bytes = count * elementBytes, .elementBytes = elementBytes, .alias = -1};
}

static int build(GeozlGpuJob *job, char *error, size_t errorCapacity) {
  BandJob *band = job->state;
  for (size_t i = 0; i < job->frameCount; ++i) {
    band->frames[i] = band->frames[job->frames[i].slot];
    band->frames[i].shape.outOff = job->frames[i].outputBase;
  }
  GeozlGpuBuffer *buffers = band->buffers;
  if (geozl_gpu_job_buffers(job, job->outputBytes, buffers, error,
                            errorCapacity) != 0)
    return 1;

  const GeozlGpuHostAlloc alloc = geozl_gpu_arena_allocator(job->staging);
  uint32_t *status = geozl_gpu_host_calloc(&alloc, 2, sizeof(*status));
  if (status == NULL)
    return geozl_gpu_error(error, errorCapacity, "%s",
                           geozl_gpu_arena_error(job->staging));
  status[PFOR_GPU_STATUS_HEADER] = UINT32_MAX;
  status[PFOR_GPU_STATUS_POSITIONS] = UINT32_MAX;
  PforGpuBandPlan plan;
  if (pfor_gpu_band_plan_build(&plan, band->frames, job->frameCount,
                               job->frameIds, &alloc) != 0)
    return plan.errorFrame == SIZE_MAX
               ? geozl_gpu_error(error, errorCapacity, "%s", plan.error)
               : geozl_gpu_error(error, errorCapacity, "%s in frame %zu",
                                 plan.error, job->frameIds[plan.errorFrame]);

  buffers[FRAMES] = geozl_gpu_arena_input(
      job->staging, plan.frames, plan.frameCount, sizeof(*plan.frames));
  buffers[STRIPS] = geozl_gpu_arena_input(
      job->staging, plan.strips, plan.stripCount, sizeof(*plan.strips));
  buffers[BLOCKS] = device_only(plan.blockCount, sizeof(GpuPforBlockRef));
  buffers[STATUS] =
      geozl_gpu_arena_input(job->staging, status, 2, sizeof(*status));
  buffers[STATUS].flags |= GEOZL_GPU_COPY_OUT;
  buffers[CHUNKS] = geozl_gpu_arena_input(
      job->staging, plan.chunks, plan.chunkCount, sizeof(*plan.chunks));
  buffers[CHUNK_SIZES] = device_only(plan.chunkCount, sizeof(uint32_t));

  size_t *count = &band->dispatchCount;
  if (geozl_gpu_dispatch_add(band->dispatches, count, SIZE_CHUNKS,
                             plan.chunkCount / 4, 1, error, errorCapacity) ||
      geozl_gpu_dispatch_add(band->dispatches, count, PLAN_BLOCKS,
                             plan.chunkCount / 4, 1, error, errorCapacity) ||
      geozl_gpu_dispatch_add(band->dispatches, count, DECODE_STRIPS,
                             plan.stripCount / 4, 1, error, errorCapacity))
    return 1;
  job->work = (GeozlGpuWork){
      .buffers = buffers,
      .bufferCount = BUFFERS,
      .dispatches = band->dispatches,
      .dispatchCount = *count,
      .output = GEOZL_GPU_OUTPUT,
      .temporary = -1,
      .resultBytes = job->outputBytes,
      .status = status,
  };
  return 0;
}

static int check(const uint32_t *status, char *error, size_t errorCapacity) {
  const uint32_t header = status[PFOR_GPU_STATUS_HEADER];
  const uint32_t positions = status[PFOR_GPU_STATUS_POSITIONS];
  if (header == UINT32_MAX && positions == UINT32_MAX)
    return 0;
  return geozl_gpu_error(error, errorCapacity, "frame %u: %s",
                         header <= positions ? header : positions,
                         header <= positions
                             ? "invalid PFOR block header or payload size"
                             : "invalid PFOR exception positions");
}

const GeozlGpuCodec geozl_planar_zigzag_pfor_gpu_codec = {
    .program = "planar_zigzag_pfor",
    .ctids = {GEOZL_CTID_PLANAR_ZIGZAG_PFOR},
    .kernels = kernels,
    .kernelCount = KERNELS,
    .widths = 1 | 2,
    .reader_create = reader_create,
    .reader_destroy = pfor_capture_destroy,
    .begin = begin,
    .end = end,
    .capture = capture,
    .build = build,
    .check = check,
};
