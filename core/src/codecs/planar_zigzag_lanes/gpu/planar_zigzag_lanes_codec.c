#include "planar_scan.h"

#include "codecs/lanes/gpu/lanes_job.h"
#include "runtime/runtime_internal.h"

#include "geozl/ctids.h"

#include "codecs/planar_zigzag_lanes/decode_planar_zigzag_lanes_binding.h"
#include "common/endian.h"

// planar_zigzag_lanes.slang adds these to the kernels and buffers of lanes.
enum { SCAN_PLANES = LANES_GPU_KERNELS, SCAN_ROWS, SCAN_COLUMNS, KERNELS };
enum { PLANES = LANES_GPU_BUFFERS, BUFFERS };

static const char *const kernels[KERNELS] = {
    LANES_GPU_KERNEL_NAMES, "scan_planes", "scan_rows", "scan_columns"};

static int grid_limited(GeozlGpuBackendId backend) {
  return backend != GEOZL_GPU_BACKEND_METAL;
}

// Returns nonzero when the planes do not divide the samples.
static int read_planes(GeozlGpuFrameShape *shape, const uint8_t *header) {
  const uint32_t width = geozl_ld_le32(header + 9);
  const uint32_t planes = geozl_ld_le32(header + 13);
  if (width == 0 || planes == 0 || shape->nbElts % planes != 0 ||
      shape->nbElts / planes % width != 0)
    return 1;
  shape->width = width;
  shape->planes = planes;
  return 0;
}

// Route valid frames with unsupported block sizes or plane shapes to the host.
static int needs_host(uint32_t ctid, const uint8_t *header, size_t headerSize,
                      size_t elementBytes, size_t decodedBytes,
                      GeozlGpuBackendId backend) {
  (void)ctid;
  const int checked =
      lanes_header_check(header, headerSize, PLANAR_ZIGZAG_LANES_HEADER_FIXED,
                         elementBytes, decodedBytes);
  if (checked != 0)
    return checked == 2;
  GeozlGpuFrameShape shape = {.nbElts = decodedBytes / elementBytes};
  return read_planes(&shape, header) == 0 &&
         !geozl_gpu_plane_shape_fits(&shape, grid_limited(backend));
}

static void *reader_create(int verifyChecksums) {
  const ZL_TypedDecoderDesc decoder =
      DI_PLANAR_ZIGZAG_LANES(GEOZL_CTID_PLANAR_ZIGZAG_LANES);
  return pivco_capture_create(&decoder, PLANAR_ZIGZAG_LANES_HEADER_FIXED,
                              verifyChecksums);
}

static GeozlGpuCapture capture(GeozlGpuJob *job, size_t i, void *reader,
                               void *scratch) {
  const GeozlGpuCapture result = lanes_job_capture(job, i, reader, scratch);
  if (result != GEOZL_GPU_CAPTURE_DEVICE)
    return result;
  LanesJob *lanes = job->state;
  GeozlGpuFrameShape *shape = &lanes->shapes[i];
  if (read_planes(shape, lanes->captured[i].header) != 0)
    return GEOZL_GPU_CAPTURE_INVALID;
  if (!geozl_gpu_plane_shape_fits(shape, grid_limited(job->backend)))
    return GEOZL_GPU_CAPTURE_HOST;
  return lanes_job_plan(job, i);
}

static int build(GeozlGpuJob *job, char *error, size_t errorCapacity) {
  if (lanes_job_build(job, error, errorCapacity) != 0)
    return 1;
  LanesJob *lanes = job->state;
  const GeozlGpuHostAlloc alloc = geozl_gpu_arena_allocator(job->staging);
  GeozlGpuPlanePlan plan;
  const int failed =
      geozl_gpu_plane_plan_build(&plan, lanes->shapes, job->frameCount, &alloc);
  if (failed != 0)
    return geozl_gpu_error(error, errorCapacity, "%s",
                           failed == 2 ? geozl_gpu_arena_error(job->staging)
                                       : "invalid planar scan geometry");
  lanes->buffers[PLANES] = geozl_gpu_arena_input(
      job->staging, plan.tasks, plan.count, sizeof(*plan.tasks));
  job->work.bufferCount = BUFFERS;

  size_t *count = &job->work.dispatchCount;
  if (geozl_gpu_dispatch_add(lanes->dispatches, count, SCAN_PLANES,
                             plan.count / 4, 1, error, errorCapacity))
    return 1;
  return plan.maxWidth > GEOZL_GPU_SCAN_SEGMENT &&
         (geozl_gpu_dispatch_add(lanes->dispatches, count, SCAN_ROWS,
                                 plan.count, (plan.maxRows + 3) / 4, error,
                                 errorCapacity) ||
          geozl_gpu_dispatch_add(lanes->dispatches, count, SCAN_COLUMNS,
                                 plan.count, (plan.maxWidth + 127) / 128, error,
                                 errorCapacity));
}

const GeozlGpuCodec geozl_planar_zigzag_lanes_gpu_codec = {
    .program = "planar_zigzag_lanes",
    .ctids = {GEOZL_CTID_PLANAR_ZIGZAG_LANES},
    .kernels = kernels,
    .kernelCount = KERNELS,
    .widths = 1 | 2 | 4,
    .needs_host = needs_host,
    .reader_create = reader_create,
    .reader_destroy = pivco_capture_destroy,
    .begin = lanes_job_begin,
    .end = lanes_job_end,
    .capture = capture,
    .build = build,
};
