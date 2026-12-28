#include "codec_runner.h"

#include "codecs/pfor/gpu/pfor_plan.h"
#include "codecs/pfor/pfor_check.h"
#include "codecs/planar_zigzag_pfor/gpu/band_plan.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void put_bits(uint8_t *dst, size_t *bit, unsigned width,
                     unsigned value) {
  for (unsigned i = 0; i < width; ++i, ++*bit)
    dst[*bit >> 3] |= (uint8_t)(((value >> i) & 1u) << (*bit & 7));
}

enum { exceptions = 81, exceptionBits = 7, frameLimit = 5, longBlocks = 300 };

static size_t write_block(uint8_t *dst) {
  const size_t highBytes = (exceptions * exceptionBits + 7) / 8;
  dst[0] = 1;
  dst[1] = exceptions;
  dst[2] = 0x80u | exceptionBits;
  for (unsigned i = 0; i < exceptions; ++i)
    dst[3 + i] = (uint8_t)i;
  size_t bit = 0;
  for (unsigned i = 0; i < exceptions; ++i)
    put_bits(dst + 3 + exceptions, &bit, exceptionBits, 1);
  return 3 + exceptions + highBytes + geozl_pfor_body_bytes(1);
}

typedef struct {
  uint16_t output[longBlocks * GEOZL_PFOR_BLOCK];
  uint32_t status[2];
} Result;

static unsigned sample(const Result *result, size_t elementBytes, size_t i) {
  return elementBytes == 1 ? ((const uint8_t *)result->output)[i]
                           : result->output[i];
}

static PforGpuFrame row_frame(size_t payloadOffset, size_t payloadSize,
                              size_t outputBase) {
  return (PforGpuFrame){{outputBase, GEOZL_PFOR_BLOCK, GEOZL_PFOR_BLOCK, 1},
                        payloadOffset,
                        payloadSize};
}

// The kernels of pfor and planar_zigzag_pfor on one device.
typedef struct {
  GeozlGpuProgram *pfor;
  GeozlGpuProgram *planar;
  size_t elementBytes;
} Programs;

// A dispatch the device rejects must leave the finished result takeable.
static int check_limits(GeozlGpuProgram *program, GeozlGpuBatch *batch,
                        char *error, size_t errorCapacity) {
  GeozlGpuRunTimes times;
  const GeozlGpuDispatch tooWide = {0, 1, 1, 4096};
  if (geozl_gpu_batch_run(batch, &tooWide, 1, &times, error, errorCapacity) ==
      0) {
    snprintf(error, errorCapacity, "a 4096-thread group was accepted");
    return 1;
  }
  const GeozlGpuDispatch tooTall = {0, 1, 65536, 128};
  if (strcmp(geozl_gpu_program_backend(program), "cuda") == 0 &&
      (geozl_gpu_batch_run(batch, &tooTall, 1, &times, error, errorCapacity) ==
           0 ||
       strstr(error, "exceeds device limits") == NULL)) {
    snprintf(error, errorCapacity, "CUDA accepted a grid taller than 65535");
    return 1;
  }
  error[0] = '\0';
  return 0;
}

static int run(GeozlGpuProgram *program, const GeozlGpuBuffer buffers[],
               size_t bufferCount, const GeozlGpuDispatch dispatches[],
               size_t dispatchCount, Result *result, char *error,
               size_t errorCapacity) {
  GeozlGpuBatch *batch = geozl_gpu_batch_create(program, buffers, bufferCount,
                                                error, errorCapacity);
  GeozlGpuRunTimes times;
  const int failed =
      batch == NULL ||
      geozl_gpu_batch_run(batch, dispatches, dispatchCount, &times, error,
                          errorCapacity) != 0 ||
      geozl_gpu_batch_download(batch, error, errorCapacity) != 0 ||
      check_limits(program, batch, error, errorCapacity) != 0;
  GeozlGpuMemory *memory =
      failed
          ? NULL
          : geozl_gpu_batch_take(batch, GEOZL_GPU_OUTPUT, error, errorCapacity);
  geozl_gpu_batch_destroy(batch);
  const int missing = memory == NULL ||
                      geozl_gpu_memory_download(memory, 0, result->output,
                                                buffers[GEOZL_GPU_OUTPUT].bytes,
                                                error, errorCapacity) != 0;
  geozl_gpu_memory_destroy(memory);
  return missing;
}

static int run_pfor(const Programs *programs, uint8_t *payload,
                    size_t payloadSize, const PforGpuFrame frames[],
                    size_t frameCount, size_t samples, Result *result,
                    char *error, size_t errorCapacity) {
  const size_t elementBytes = programs->elementBytes;
  const size_t outputBytes = samples * elementBytes;
  PforGpuPlan plan;
  if (pfor_gpu_plan_build(&plan, frames, frameCount, payload, payloadSize,
                          elementBytes) != 0) {
    snprintf(error, errorCapacity, "pfor: %s", plan.error);
    pfor_gpu_plan_free(&plan);
    return 1;
  }
  const GeozlGpuBuffer buffers[] = {
      {payload, payloadSize + 64, 1, GEOZL_GPU_COPY_IN, -1},
      {NULL, outputBytes, elementBytes, GEOZL_GPU_RESULT, -1},
      {NULL, outputBytes, 1, 0, GEOZL_GPU_OUTPUT},
      {plan.blocks, plan.blockCount * sizeof(*plan.blocks),
       sizeof(*plan.blocks), GEOZL_GPU_COPY_IN, -1},
  };
  const GeozlGpuDispatch dispatch = {0, (unsigned)(plan.blockCount / 4), 1,
                                     128};
  const int failed =
      run(programs->pfor, buffers, sizeof(buffers) / sizeof(buffers[0]),
          &dispatch, 1, result, error, errorCapacity);
  pfor_gpu_plan_free(&plan);
  return failed;
}

static int run_planar(const Programs *programs, uint8_t *payload,
                      size_t payloadSize, const PforGpuFrame frames[],
                      size_t frameCount, size_t samples, Result *result,
                      char *error, size_t errorCapacity) {
  const size_t elementBytes = programs->elementBytes;
  const size_t outputBytes = samples * elementBytes;
  PforGpuBandPlan plan;
  if (pfor_gpu_band_plan_build(&plan, frames, frameCount, NULL, NULL) != 0) {
    snprintf(error, errorCapacity, "planar_zigzag_pfor: %s", plan.error);
    pfor_gpu_band_plan_free(&plan);
    return 1;
  }
  result->status[PFOR_GPU_STATUS_HEADER] = UINT32_MAX;
  result->status[PFOR_GPU_STATUS_POSITIONS] = UINT32_MAX;
  const GeozlGpuBuffer buffers[] = {
      {payload, payloadSize + 64, 1, GEOZL_GPU_COPY_IN, -1},
      {NULL, outputBytes, elementBytes, GEOZL_GPU_RESULT, -1},
      {NULL, outputBytes, 1, 0, GEOZL_GPU_OUTPUT},
      {plan.frames, plan.frameCount * sizeof(*plan.frames),
       sizeof(*plan.frames), GEOZL_GPU_COPY_IN, -1},
      {plan.strips, plan.stripCount * sizeof(*plan.strips),
       sizeof(*plan.strips), GEOZL_GPU_COPY_IN, -1},
      {NULL, plan.blockCount * sizeof(GpuPforBlockRef), sizeof(GpuPforBlockRef),
       0, -1},
      {result->status, sizeof(result->status), sizeof(uint32_t),
       GEOZL_GPU_COPY_IN | GEOZL_GPU_COPY_OUT, -1},
      {plan.chunks, plan.chunkCount * sizeof(*plan.chunks),
       sizeof(*plan.chunks), GEOZL_GPU_COPY_IN, -1},
      {NULL, plan.chunkCount * sizeof(uint32_t), sizeof(uint32_t), 0, -1},
  };
  const GeozlGpuDispatch dispatches[] = {
      {0, (unsigned)(plan.chunkCount / 4), 1, 128},
      {1, (unsigned)(plan.chunkCount / 4), 1, 128},
      {2, (unsigned)(plan.stripCount / 4), 1, 128},
  };
  const int failed =
      run(programs->planar, buffers, sizeof(buffers) / sizeof(buffers[0]),
          dispatches, 3, result, error, errorCapacity);
  pfor_gpu_band_plan_free(&plan);
  return failed;
}

static unsigned summed(size_t i) {
  return i < exceptions ? (unsigned)i + 1 : exceptions;
}

static int accepted(const Result *result) {
  return result->status[PFOR_GPU_STATUS_HEADER] == UINT32_MAX &&
         result->status[PFOR_GPU_STATUS_POSITIONS] == UINT32_MAX;
}

static int check_chunks(const Programs *programs, size_t blockSize,
                        Result *result, char *error, size_t errorCapacity) {
  static uint8_t payload[longBlocks * 256 + 64];
  uint8_t block[256] = {0};
  write_block(block);
  memset(payload, 0, sizeof(payload));
  for (size_t k = 0; k < longBlocks; ++k) {
    memcpy(payload + 3 * k, block, 3);
    memcpy(payload + 3 * longBlocks + k * (blockSize - 3), block + 3,
           blockSize - 3);
  }
  const size_t samples = longBlocks * GEOZL_PFOR_BLOCK;
  const size_t payloadSize = longBlocks * blockSize;
  PforGpuFrame frame = row_frame(0, payloadSize, 0);
  frame.shape.nbElts = samples;
  frame.shape.width = samples;
  if (run_planar(programs, payload, payloadSize, &frame, 1, samples, result,
                 error, errorCapacity))
    return 1;
  const unsigned mask = programs->elementBytes == 1 ? 0xFFu : 0xFFFFu;
  unsigned sum = 0;
  for (size_t x = 0; x < samples; ++x) {
    if (x % 1024 == 0)
      sum = 0;
    sum += x % GEOZL_PFOR_BLOCK < exceptions;
    if (sample(result, programs->elementBytes, x) != (sum & mask)) {
      snprintf(error, errorCapacity, "chunked frame differs at sample %zu", x);
      return 1;
    }
  }
  if (!accepted(result)) {
    snprintf(error, errorCapacity, "a chunked frame set status");
    return 1;
  }
  for (int forgery = 0; forgery < 2; ++forgery) {
    PforGpuFrame forged = frame;
    if (forgery == 0)
      payload[3 * 280] = 17;
    else
      forged.payloadSize += 1;
    if (run_planar(programs, payload, forged.payloadSize, &forged, 1, samples,
                   result, error, errorCapacity))
      return 1;
    payload[3 * 280] = block[0];
    if (result->status[PFOR_GPU_STATUS_HEADER] != 0) {
      snprintf(error, errorCapacity, "chunked forgery %d was accepted",
               forgery);
      return 1;
    }
  }
  return 0;
}

// Each forged pfor block follows a valid frame. The planner rejects it
// before a kernel reads it and names frame 1.
static int check_host_rejection(size_t elementBytes) {
  enum { valid = 2 + 32 };
  static const struct {
    size_t size;
    const char *error;
    size_t block;
  } cases[] = {
      {valid, "invalid PFOR block", 0},
      {2 + 34 + 32, "invalid PFOR block", 0},
      {valid + 1, "PFOR frame has trailing bytes", SIZE_MAX},
  };
  for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
    uint8_t payload[2 * 256] = {0};
    payload[0] = 1;
    payload[valid] = 1;
    if (i == 0) {
      payload[valid] = (uint8_t)(elementBytes * 8 + 1);
    } else if (i == 1) {
      payload[valid + 1] = 2;
      payload[valid + 2] = 1;
      payload[valid + 3] = 0x07;
    }
    const PforGpuFrame frames[] = {
        row_frame(0, valid, 0),
        row_frame(valid, cases[i].size, GEOZL_PFOR_BLOCK),
    };
    PforGpuPlan plan;
    if (pfor_gpu_plan_build(&plan, frames, 2, payload, valid + cases[i].size,
                            elementBytes) == 0 ||
        strcmp(plan.error, cases[i].error) != 0 || plan.errorFrame != 1 ||
        plan.errorBlock != cases[i].block) {
      pfor_gpu_plan_free(&plan);
      fprintf(stderr, "test_pfor_list: %zu-byte elements: host forgery %zu\n",
              elementBytes, i);
      return 1;
    }
  }
  return 0;
}

static int check_valid(const Programs *programs, uint8_t *payload,
                       size_t blockSize, Result *result, char *error,
                       size_t errorCapacity) {
  const size_t elementBytes = programs->elementBytes;
  const PforGpuFrame frames[] = {
      row_frame(0, blockSize, 0),
      row_frame(blockSize, blockSize, GEOZL_PFOR_BLOCK),
  };
  for (int planar = 0; planar < 2; ++planar) {
    if ((planar ? run_planar : run_pfor)(programs, payload, 2 * blockSize,
                                         frames, 2, 2 * GEOZL_PFOR_BLOCK,
                                         result, error, errorCapacity))
      return 1;
    for (size_t i = 0; i < 2 * GEOZL_PFOR_BLOCK; ++i) {
      const size_t x = i % GEOZL_PFOR_BLOCK;
      const unsigned expected = planar ? summed(x) : x < exceptions ? 2u : 0u;
      if (sample(result, elementBytes, i) != expected) {
        snprintf(error, errorCapacity, "%s differs at sample %zu",
                 planar ? "planar_zigzag_pfor" : "pfor", i);
        return 1;
      }
    }
  }
  if (!accepted(result)) {
    snprintf(error, errorCapacity, "a valid list set status %u %u",
             result->status[0], result->status[1]);
    return 1;
  }
  return 0;
}

static int check_forged(const Programs *programs, uint8_t *payload,
                        size_t blockSize, Result *result, char *error,
                        size_t errorCapacity) {
  const size_t elementBytes = programs->elementBytes;
  for (size_t k = 1; k < frameLimit; ++k)
    memcpy(payload + k * blockSize, payload, blockSize);
  payload[blockSize + 3 + 6] = payload[blockSize + 3 + 5];
  payload[2 * blockSize] = 17;
  const PforGpuFrame bad[] = {
      row_frame(0, blockSize, 0),
      row_frame(blockSize, blockSize, GEOZL_PFOR_BLOCK),
      row_frame(2 * blockSize, blockSize, 2 * GEOZL_PFOR_BLOCK),
      row_frame(3 * blockSize, blockSize - 1, 3 * GEOZL_PFOR_BLOCK),
      row_frame(4 * blockSize, blockSize + 1, 4 * GEOZL_PFOR_BLOCK),
  };
  if (run_planar(programs, payload, 5 * blockSize + 1, bad, frameLimit,
                 frameLimit * GEOZL_PFOR_BLOCK, result, error, errorCapacity))
    return 1;
  if (result->status[PFOR_GPU_STATUS_HEADER] != 2 ||
      result->status[PFOR_GPU_STATUS_POSITIONS] != 1) {
    snprintf(error, errorCapacity, "forged frames set status %u %u",
             result->status[0], result->status[1]);
    return 1;
  }
  for (size_t i = 0; i < GEOZL_PFOR_BLOCK; ++i) {
    if (sample(result, elementBytes, i) != summed(i) ||
        sample(result, elementBytes, 2 * GEOZL_PFOR_BLOCK + i) != 0 ||
        sample(result, elementBytes, 3 * GEOZL_PFOR_BLOCK + i) != 0) {
      snprintf(error, errorCapacity, "forged frames changed sample %zu", i);
      return 1;
    }
  }
  return 0;
}

static int check_width(const char *modules, size_t elementBytes) {
  static const char *const unpack[] = {"unpack_blocks"};
  static const char *const bands[] = {"size_chunks", "plan_blocks",
                                      "decode_strips"};
  char error[512] = {0};
  Programs programs = {.elementBytes = elementBytes};
  programs.pfor =
      codec_runner_program(GPU_BACKEND, modules, "pfor", elementBytes, unpack,
                           1, error, sizeof(error));
  if (programs.pfor != NULL)
    programs.planar =
        codec_runner_program(GPU_BACKEND, modules, "planar_zigzag_pfor",
                             elementBytes, bands, 3, error, sizeof(error));

  uint8_t payload[frameLimit * 256 + 64] = {0};
  const size_t blockSize = write_block(payload);
  memcpy(payload + blockSize, payload, blockSize);
  static Result result;
  const int failed =
      programs.planar == NULL ||
      check_valid(&programs, payload, blockSize, &result, error,
                  sizeof(error)) ||
      check_forged(&programs, payload, blockSize, &result, error,
                   sizeof(error)) ||
      check_chunks(&programs, blockSize, &result, error, sizeof(error));
  geozl_gpu_program_destroy(programs.planar);
  geozl_gpu_program_destroy(programs.pfor);
  if (failed)
    fprintf(stderr, "test_pfor_list: %zu-byte elements: %s\n", elementBytes,
            error[0] ? error : "GPU decode failed");
  return failed;
}

int main(int argc, char **argv) {
  if (argc != 2) {
    fprintf(stderr, "usage: test_pfor_list MODULE_FOLDER\n");
    return 2;
  }
  if (check_host_rejection(1) || check_host_rejection(2) ||
      check_width(argv[1], 1) || check_width(argv[1], 2))
    return 1;
  puts("test_pfor_list: ok");
  return 0;
}
