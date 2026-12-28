#include "codec_runner.h"

#include "runtime/runtime_internal.h"

#include "openzl/zl_decompress.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

struct CodecRunner {
  const GeozlGpuCodec *codec;
  GeozlGpuBackendId backend;
  size_t elementBytes;
  GeozlGpuProgram *program;
  GeozlGpuArena staging;
  void *reader;
};

static void *read_file(const char *path, size_t *size) {
  FILE *file = fopen(path, "rb");
  if (file == NULL)
    return NULL;
  long length = -1;
  if (fseek(file, 0, SEEK_END) == 0)
    length = ftell(file);
  void *data = NULL;
  if (length > 0 && fseek(file, 0, SEEK_SET) == 0)
    data = malloc((size_t)length);
  if (data != NULL && fread(data, 1, (size_t)length, file) != (size_t)length) {
    free(data);
    data = NULL;
  }
  fclose(file);
  *size = (size_t)length;
  return data;
}

GeozlGpuProgram *codec_runner_program(GeozlGpuBackendId backend,
                                      const char *folder, const char *name,
                                      size_t elementBytes,
                                      const char *const kernels[],
                                      size_t kernelCount, char *error,
                                      size_t errorCapacity) {
  static const char *const kinds[] = {
      [GEOZL_GPU_BACKEND_METAL] = "metal",
      [GEOZL_GPU_BACKEND_CUDA] = "ptx",
      [GEOZL_GPU_BACKEND_VULKAN] = "spv",
      [GEOZL_GPU_BACKEND_HIP] = "hip",
  };
  char path[1024];
  snprintf(path, sizeof(path), "%s/%s%zu.%s", folder, name, elementBytes,
           kinds[backend]);
  size_t moduleSize = 0;
  void *module = read_file(path, &moduleSize);
  if (module == NULL) {
    geozl_gpu_error(error, errorCapacity, "cannot read %s", path);
    return NULL;
  }
  const char *device = getenv("GPU");
  GeozlGpuProgram *program = geozl_gpu_program_create(
      backend, module, moduleSize, device == NULL ? 0 : atoi(device), kernels,
      kernelCount, error, errorCapacity);
  free(module);
  return program;
}

CodecRunner *codec_runner_open(const GeozlGpuCodec *codec,
                               GeozlGpuBackendId backend, const char *folder,
                               size_t elementBytes, char *error,
                               size_t errorCapacity) {
  CodecRunner *runner = calloc(1, sizeof(*runner));
  if (runner == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  runner->codec = codec;
  runner->backend = backend;
  runner->elementBytes = elementBytes;
  runner->program = codec_runner_program(
      backend, folder, codec->program, elementBytes, codec->kernels,
      codec->kernelCount, error, errorCapacity);
  if (runner->program == NULL) {
    free(runner);
    return NULL;
  }
  geozl_gpu_arena_init(&runner->staging, runner->program);
  runner->reader = codec->reader_create(1);
  if (runner->reader == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    codec_runner_close(runner);
    return NULL;
  }
  return runner;
}

void codec_runner_close(CodecRunner *runner) {
  if (runner == NULL)
    return;
  if (runner->reader != NULL)
    runner->codec->reader_destroy(runner->reader);
  geozl_gpu_arena_destroy(&runner->staging);
  geozl_gpu_program_destroy(runner->program);
  free(runner);
}

static GeozlGpuMemory *run_job(CodecRunner *runner, GeozlGpuJob *job,
                               void *scratch, char *error,
                               size_t errorCapacity) {
  const GeozlGpuCodec *codec = runner->codec;
  if (codec->begin(job) != 0) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  for (size_t i = 0; i < job->frameCount; ++i) {
    const GeozlGpuCapture captured =
        codec->capture(job, i, runner->reader, scratch);
    if (captured == GEOZL_GPU_CAPTURE_DEVICE)
      continue;
    geozl_gpu_error(error, errorCapacity,
                    captured == GEOZL_GPU_CAPTURE_HOST
                        ? "frame %zu goes to the host"
                        : "frame %zu: invalid compressed frame",
                    i);
    return NULL;
  }
  if (codec->build(job, error, errorCapacity) != 0)
    return NULL;

  const GeozlGpuWork *work = &job->work;
  GeozlGpuBatch *batch = geozl_gpu_batch_create(
      runner->program, work->buffers, work->bufferCount, error, errorCapacity);
  if (batch == NULL)
    return NULL;
  GeozlGpuRunTimes times;
  GeozlGpuMemory *memory = NULL;
  if (geozl_gpu_batch_run(batch, work->dispatches, work->dispatchCount, &times,
                          error, errorCapacity) == 0 &&
      (codec->check == NULL ||
       codec->check(work->status, error, errorCapacity) == 0))
    memory =
        geozl_gpu_batch_take(batch, (size_t)work->output, error, errorCapacity);
  geozl_gpu_batch_destroy(batch);
  return memory;
}

GeozlGpuMemory *codec_runner_decode(CodecRunner *runner,
                                    const void *const frames[],
                                    const size_t frameSizes[],
                                    size_t frameCount, size_t *outputBytes,
                                    char *error, size_t errorCapacity) {
  geozl_gpu_arena_reset(&runner->staging);
  GeozlGpuJob job = {
      .backend = runner->backend,
      .elementBytes = runner->elementBytes,
      .threads = 4,
      .staging = &runner->staging,
      .frameCount = frameCount,
  };
  GeozlGpuFrame *inputs = calloc(frameCount, sizeof(*inputs));
  job.frames = calloc(frameCount, sizeof(*job.frames));
  job.frameIds = calloc(frameCount, sizeof(*job.frameIds));
  void *scratch = NULL;
  GeozlGpuMemory *memory = NULL;
  size_t largest = 0;
  if (inputs == NULL || job.frames == NULL || job.frameIds == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    goto done;
  }
  for (size_t i = 0; i < frameCount; ++i) {
    const ZL_Report size = ZL_getDecompressedSize(frames[i], frameSizes[i]);
    if (ZL_isError(size) || ZL_validResult(size) == 0 ||
        ZL_validResult(size) % runner->elementBytes != 0) {
      geozl_gpu_error(error, errorCapacity,
                      "frame %zu: invalid compressed frame", i);
      goto done;
    }
    inputs[i] = (GeozlGpuFrame){frames[i], frameSizes[i], ZL_validResult(size)};
    job.frameIds[i] = i;
    job.frames[i] = (GeozlGpuJobFrame){
        .frame = &inputs[i],
        .slot = i,
        .payloadOffset = job.payloadBytes,
        .payloadCapacity = (frameSizes[i] + 15) & ~(size_t)15,
        .outputBase = job.outputBytes / runner->elementBytes,
    };
    job.payloadBytes += job.frames[i].payloadCapacity;
    job.outputBytes += inputs[i].decodedBytes;
    if (inputs[i].decodedBytes > largest)
      largest = inputs[i].decodedBytes;
  }
  job.payload = geozl_gpu_arena_alloc(
      &runner->staging, job.payloadBytes + GEOZL_GPU_PAYLOAD_PADDING);
  scratch = malloc(largest);
  if (job.payload == NULL || scratch == NULL) {
    geozl_gpu_error(error, errorCapacity, "%s",
                    geozl_gpu_arena_error(&runner->staging));
    goto done;
  }
  memory = run_job(runner, &job, scratch, error, errorCapacity);
  if (job.state != NULL)
    runner->codec->end(&job);
  if (memory != NULL)
    *outputBytes = job.outputBytes;

done:
  free(scratch);
  free(job.frameIds);
  free(job.frames);
  free(inputs);
  return memory;
}

int codec_runner_check(CodecRunner *runner, const void *const frames[],
                       const size_t frameSizes[], size_t frameCount,
                       const void *expected, size_t expectedBytes, char *error,
                       size_t errorCapacity) {
  size_t outputBytes = 0;
  GeozlGpuMemory *memory =
      codec_runner_decode(runner, frames, frameSizes, frameCount, &outputBytes,
                          error, errorCapacity);
  if (memory == NULL)
    return 1;
  uint8_t *output = malloc(expectedBytes);
  int failed = 0;
  if (output == NULL || outputBytes != expectedBytes)
    failed = geozl_gpu_error(error, errorCapacity,
                             "decoded %zu bytes instead of %zu", outputBytes,
                             expectedBytes);
  else
    failed = geozl_gpu_memory_download(memory, 0, output, expectedBytes, error,
                                       errorCapacity);
  if (!failed && memcmp(output, expected, expectedBytes) != 0) {
    size_t i = 0;
    while (output[i] == ((const uint8_t *)expected)[i])
      ++i;
    failed = geozl_gpu_error(error, errorCapacity,
                             "GPU output has %u and not %u at byte %zu",
                             output[i], ((const uint8_t *)expected)[i], i);
  }
  geozl_gpu_memory_destroy(memory);
  free(output);
  return failed;
}
