#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

#include "geozl/gpu.h"

#include "runtime/dlpack_api.h"
#include "runtime/runtime.h"
#include "runtime/staging_arena.h"

#include <stdint.h>
#include <stdio.h>
#include <string.h>

static int fail(const char *message) {
  fprintf(stderr, "test_runtime_metal: %s\n", message);
  return 1;
}

static int check_staging(void) {
  static const char source[] =
      "#include <metal_stdlib>\n"
      "using namespace metal;\n"
      "kernel void twice(device const uint *in [[buffer(0)]], "
      "device uint *out [[buffer(1)]], "
      "uint i [[thread_position_in_grid]]) { out[i] = in[i] * 2; }\n";
  const char *kernels[] = {"twice"};
  char error[256] = {0};
  GeozlGpuProgram *program =
      geozl_gpu_program_create(GEOZL_GPU_BACKEND_METAL, source, strlen(source),
                               0, kernels, 1, error, sizeof(error));
  if (program == NULL)
    return fail(error);
  GeozlGpuStaging *staging =
      geozl_gpu_staging_create(program, 4096, error, sizeof(error));
  if (staging == NULL || geozl_gpu_staging_capacity(staging) != 4096) {
    geozl_gpu_program_destroy(program);
    return fail("staging was not created");
  }

  enum { COUNT = 64 };
  uint8_t *data = geozl_gpu_staging_data(staging);
  uint32_t *input = (uint32_t *)(data + GEOZL_GPU_STAGING_ALIGNMENT);
  for (uint32_t i = 0; i < COUNT; ++i)
    input[i] = i + 7;
  uint32_t output[COUNT] = {0};
  GeozlGpuBuffer buffers[] = {
      {input, sizeof(output), sizeof(uint32_t), GEOZL_GPU_COPY_IN, -1, staging},
      {output, sizeof(output), sizeof(uint32_t), GEOZL_GPU_COPY_OUT, -1, NULL},
  };
  const GeozlGpuBuffer refused[][2] = {
      {{data + 4, sizeof(output), 4, GEOZL_GPU_COPY_IN, -1, staging},
       buffers[1]},
      {{data + 4096 - GEOZL_GPU_STAGING_ALIGNMENT, 2 * sizeof(output), 4,
        GEOZL_GPU_COPY_IN, -1, staging},
       buffers[1]},
      {buffers[0], {data, sizeof(output), 4, GEOZL_GPU_COPY_OUT, -1, staging}},
  };
  for (size_t i = 0; i < sizeof(refused) / sizeof(refused[0]); ++i) {
    GeozlGpuBatch *bad =
        geozl_gpu_batch_create(program, refused[i], 2, error, sizeof(error));
    if (bad != NULL || strstr(error, "outside staging") == NULL) {
      geozl_gpu_batch_destroy(bad);
      geozl_gpu_staging_destroy(staging);
      geozl_gpu_program_destroy(program);
      return fail("a buffer outside staging was accepted");
    }
  }

  uint32_t *inout = (uint32_t *)(data + 2 * GEOZL_GPU_STAGING_ALIGNMENT);
  memset(inout, 0xFF, sizeof(output));
  const GeozlGpuBuffer inPlace[] = {
      buffers[0],
      {inout, sizeof(output), sizeof(uint32_t),
       GEOZL_GPU_COPY_IN | GEOZL_GPU_COPY_OUT, -1, staging},
  };
  const GeozlGpuDispatch dispatch = {0, 1, 1, COUNT};
  GeozlGpuRunTimes times;
  int failed = 0;
  for (int round = 0; round < 2 && !failed; ++round) {
    GeozlGpuBatch *batch = geozl_gpu_batch_create(
        program, round == 0 ? buffers : inPlace, 2, error, sizeof(error));
    failed = batch == NULL ||
             geozl_gpu_batch_run(batch, &dispatch, 1, &times, error,
                                 sizeof(error)) ||
             geozl_gpu_batch_download(batch, error, sizeof(error));
    geozl_gpu_batch_destroy(batch);
  }
  if (!failed) {
    for (uint32_t i = 0; i < COUNT; ++i) {
      if (output[i] != (i + 7) * 2 || inout[i] != (i + 7) * 2) {
        snprintf(error, sizeof(error),
                 "a staged buffer was not used in place");
        failed = 1;
        break;
      }
    }
  }
  geozl_gpu_staging_destroy(staging);
  geozl_gpu_program_destroy(program);
  return failed ? fail(error) : 0;
}

// Allocations that overflow a chunk open another, and reset merges them into
// one chunk that holds the same allocations again.
static int check_arena(void) {
  static const char source[] =
      "kernel void idle(device uint *out [[buffer(0)]]) {}\n";
  const char *kernels[] = {"idle"};
  char error[256] = {0};
  GeozlGpuProgram *program =
      geozl_gpu_program_create(GEOZL_GPU_BACKEND_METAL, source, strlen(source),
                               0, kernels, 1, error, sizeof(error));
  if (program == NULL)
    return fail(error);
  GeozlGpuArena arena;
  geozl_gpu_arena_init(&arena, program);
  enum { PART = 600 << 10 };
  int failed = 0;
  for (int round = 0; round < 2 && !failed; ++round) {
    geozl_gpu_arena_reset(&arena);
    for (int i = 0; i < 3 && !failed; ++i) {
      uint8_t *memory = geozl_gpu_arena_alloc(&arena, PART + 1);
      GeozlGpuStaging *staging = geozl_gpu_arena_staging(&arena, memory);
      failed = memory == NULL || staging == NULL ||
               (uintptr_t)memory % GEOZL_GPU_STAGING_ALIGNMENT != 0 ||
               geozl_gpu_arena_staging(&arena, memory + PART) != staging;
    }
    failed |= arena.count != (round == 0 ? 3u : 1u);
  }
  failed |= geozl_gpu_arena_alloc(&arena, 0) != NULL ||
            strcmp(geozl_gpu_arena_error(&arena), "invalid GPU staging size");
  geozl_gpu_arena_destroy(&arena);
  geozl_gpu_program_destroy(program);
  return failed ? fail("the staging arena did not merge its chunks") : 0;
}

// Reads a DLPack object as another library would, with a queue of its own.
static int read_tensor(const DLTensor *tensor, uint32_t *out, size_t bytes) {
  id<MTLBuffer> buffer = (__bridge id<MTLBuffer>)tensor->data;
  id<MTLBuffer> host =
      [buffer.device newBufferWithLength:bytes
                                 options:MTLResourceStorageModeShared];
  id<MTLCommandBuffer> command =
      [[buffer.device newCommandQueue] commandBuffer];
  id<MTLBlitCommandEncoder> blit = [command blitCommandEncoder];
  [blit copyFromBuffer:buffer
           sourceOffset:tensor->byte_offset
               toBuffer:host
      destinationOffset:0
                   size:bytes];
  [blit endEncoding];
  [command commit];
  [command waitUntilCompleted];
  memcpy(out, host.contents, bytes);
  return command.status != MTLCommandBufferStatusCompleted;
}

// Takes memory, which holds i * 3 + 1 in every sample. The object keeps the
// buffer after its owner drops it, and the deleter gives it back.
static int check_dlpack(GeozlGpuMemory *memory) {
  enum { FIRST = 5, COUNT = 40 };
  char error[256] = "";
  uint32_t output[COUNT] = {0};
  __weak id<MTLBuffer> buffer = nil;
  @autoreleasepool {
    buffer = (__bridge id<MTLBuffer>)geozl_gpu_memory_data(memory);
    DLManagedTensorVersioned *object =
        geozl_gpu_dlpack(memory, FIRST * sizeof(uint32_t), COUNT, 1, 32, 1,
                         error, sizeof(error));
    geozl_gpu_memory_destroy(memory);
    if (object == NULL)
      return fail(error);
    const DLTensor *tensor = &object->dl_tensor;
    const int failed = tensor->device.device_type != GEOZL_GPU_DEVICE_METAL ||
                       tensor->data != (__bridge void *)buffer ||
                       read_tensor(tensor, output, sizeof(output)) != 0;
    object->deleter(object);
    if (failed)
      return fail("the DLPack object does not give the buffer");
  }
  for (uint32_t i = 0; i < COUNT; ++i) {
    if (output[i] != (i + FIRST) * 3 + 1)
      return fail("a DLPack consumer reads other samples");
  }
  return buffer == nil ? 0 : fail("the deleter did not free the buffer");
}

int main(void) {
  if (check_staging() != 0 || check_arena() != 0)
    return 1;
  static const char source[] =
      "#include <metal_stdlib>\n"
      "using namespace metal;\n"
      "kernel void fill(device uint *out [[buffer(0)]], "
      "uint i [[thread_position_in_grid]]) { out[i] = i * 3 + 1; }\n";
  const char *kernels[] = {"fill"};
  char error[256] = {0};
  if (!geozl_gpu_backend_available(GEOZL_GPU_BACKEND_METAL) ||
      geozl_gpu_backend_available(GEOZL_GPU_BACKEND_CUDA) ||
      geozl_gpu_program_create(GEOZL_GPU_BACKEND_CUDA, source, strlen(source),
                               0, kernels, 1, error, sizeof(error)) != NULL ||
      strcmp(error, "GPU backend is not built in") != 0)
    return fail("a backend that is not built in was accepted");
  GeozlGpuProgram *program =
      geozl_gpu_program_create(GEOZL_GPU_BACKEND_METAL, source, strlen(source),
                               0, kernels, 1, error, sizeof(error));
  if (program == NULL)
    return fail(error);

  enum { COUNT = 64 };
  const GeozlGpuBuffer buffers[] = {
      {NULL, COUNT * sizeof(uint32_t), sizeof(uint32_t), GEOZL_GPU_RESULT, -1},
  };
  GeozlGpuBatch *batch =
      geozl_gpu_batch_create(program, buffers, 1, error, sizeof(error));
  if (batch == NULL) {
    geozl_gpu_program_destroy(program);
    return fail(error);
  }

  GeozlGpuMemory *early = geozl_gpu_batch_take(batch, 0, error, sizeof(error));
  if (early != NULL) {
    geozl_gpu_memory_destroy(early);
    geozl_gpu_batch_destroy(batch);
    geozl_gpu_program_destroy(program);
    return fail("accepted a result before the batch ran");
  }

  const GeozlGpuDispatch dispatch = {0, 1, 1, COUNT};
  GeozlGpuRunTimes times;
  if (geozl_gpu_batch_run(batch, &dispatch, 1, &times, error, sizeof(error)) !=
      0) {
    geozl_gpu_batch_destroy(batch);
    geozl_gpu_program_destroy(program);
    return fail(error);
  }

  GeozlGpuMemory *memory = geozl_gpu_batch_take(batch, 0, error, sizeof(error));
  if (memory == NULL) {
    geozl_gpu_batch_destroy(batch);
    geozl_gpu_program_destroy(program);
    return fail(error);
  }
  if (strcmp(geozl_gpu_memory_backend(memory), "metal") != 0 ||
      geozl_gpu_memory_device(memory) != 0 ||
      geozl_gpu_memory_data(memory) == NULL ||
      geozl_gpu_memory_capacity(memory) != sizeof(uint32_t) * COUNT ||
      geozl_gpu_memory_element_size(memory) != sizeof(uint32_t)) {
    geozl_gpu_memory_destroy(memory);
    geozl_gpu_batch_destroy(batch);
    geozl_gpu_program_destroy(program);
    return fail("wrong result metadata");
  }
  if (geozl_gpu_batch_run(batch, &dispatch, 1, &times, error, sizeof(error)) ==
      0) {
    geozl_gpu_memory_destroy(memory);
    geozl_gpu_batch_destroy(batch);
    geozl_gpu_program_destroy(program);
    return fail("accepted a detached batch");
  }

  // The result owns its device allocation. Neither the batch nor the program
  // has to stay alive while a framework consumes it.
  geozl_gpu_batch_destroy(batch);
  geozl_gpu_program_destroy(program);

  uint32_t output[COUNT];
  if (geozl_gpu_memory_download(memory, 0, output, sizeof(output), error,
                                sizeof(error)) != 0) {
    geozl_gpu_memory_destroy(memory);
    return fail(error);
  }
  for (uint32_t i = 0; i < COUNT; ++i) {
    if (output[i] != i * 3 + 1) {
      geozl_gpu_memory_destroy(memory);
      return fail("downloaded values differ");
    }
  }

  // A blit moves whole words, and these ranges start and end inside of one.
  for (size_t offset = 0; offset < 9; ++offset) {
    const size_t bytes = sizeof(output) - 2 * offset;
    uint8_t part[sizeof(output)];
    if (geozl_gpu_memory_download(memory, offset, part, bytes, error,
                                  sizeof(error)) != 0 ||
        memcmp(part, (const uint8_t *)output + offset, bytes) != 0) {
      geozl_gpu_memory_destroy(memory);
      return fail("a part of the result differs");
    }
  }

  if (check_dlpack(memory) != 0)
    return 1;
  puts("test_runtime_metal: ok");
  return 0;
}
