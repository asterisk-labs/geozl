#include "lanes_job.h"

#include "geozl/ctids.h"

#include "codecs/lanes/decode_lanes_binding.h"

static const char *const kernels[] = {LANES_GPU_KERNEL_NAMES};

static int needs_host(uint32_t ctid, const uint8_t *header, size_t headerSize,
                      size_t elementBytes, size_t decodedBytes,
                      GeozlGpuBackendId backend) {
  (void)ctid;
  (void)backend;
  return lanes_header_check(header, headerSize, LANES_HEADER_FIXED,
                            elementBytes, decodedBytes) == 2;
}

static void *reader_create(int verifyChecksums) {
  const ZL_TypedDecoderDesc decoder = DI_LANES(GEOZL_CTID_LANES);
  return pivco_capture_create(&decoder, LANES_HEADER_FIXED, verifyChecksums);
}

static GeozlGpuCapture capture(GeozlGpuJob *job, size_t i, void *reader,
                               void *scratch) {
  const GeozlGpuCapture result = lanes_job_capture(job, i, reader, scratch);
  return result == GEOZL_GPU_CAPTURE_DEVICE ? lanes_job_plan(job, i) : result;
}

const GeozlGpuCodec geozl_lanes_gpu_codec = {
    .program = "lanes",
    .ctids = {GEOZL_CTID_LANES},
    .kernels = kernels,
    .kernelCount = LANES_GPU_KERNELS,
    .widths = 1 | 2 | 4,
    .needs_host = needs_host,
    .reader_create = reader_create,
    .reader_destroy = pivco_capture_destroy,
    .begin = lanes_job_begin,
    .end = lanes_job_end,
    .capture = capture,
    .build = lanes_job_build,
};
