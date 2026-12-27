#include "codec.h"

#include "runtime_internal.h"

#include <limits.h>
#include <string.h>

int geozl_gpu_job_buffers(const GeozlGpuJob *job, size_t resultBytes,
                          GeozlGpuBuffer buffers[], char *error,
                          size_t errorCapacity) {
  if (job->payloadBytes > UINT32_MAX - GEOZL_GPU_PAYLOAD_PADDING)
    return geozl_gpu_error(error, errorCapacity, "GPU payload is too large");
  if (job->outputBytes == 0 || resultBytes < job->outputBytes ||
      resultBytes > UINT32_MAX || resultBytes % job->elementBytes != 0)
    return geozl_gpu_error(error, errorCapacity, "GPU output is too large");
  memset(job->payload + job->payloadBytes, 0, GEOZL_GPU_PAYLOAD_PADDING);
  buffers[GEOZL_GPU_PAYLOAD] =
      geozl_gpu_arena_input(job->staging, job->payload,
                            job->payloadBytes + GEOZL_GPU_PAYLOAD_PADDING, 1);
  buffers[GEOZL_GPU_OUTPUT] = (GeozlGpuBuffer){
      .bytes = resultBytes,
      .elementBytes = job->elementBytes,
      .flags = GEOZL_GPU_RESULT,
      .alias = -1,
  };
  buffers[GEOZL_GPU_OUTPUT_BYTES] = (GeozlGpuBuffer){
      .bytes = resultBytes, .elementBytes = 1, .alias = GEOZL_GPU_OUTPUT};
  return 0;
}

int geozl_gpu_dispatch_add(GeozlGpuDispatch dispatches[], size_t *count,
                           unsigned kernel, size_t groupsX, size_t groupsY,
                           char *error, size_t errorCapacity) {
  if (groupsX == 0 || groupsY == 0 || groupsX > UINT_MAX ||
      groupsY > UINT_MAX || *count >= GEOZL_GPU_MAX_KERNELS)
    return geozl_gpu_error(error, errorCapacity,
                           "GPU dispatch dimensions exceed their limits");
  dispatches[(*count)++] =
      (GeozlGpuDispatch){kernel, (unsigned)groupsX, (unsigned)groupsY, 128};
  return 0;
}
