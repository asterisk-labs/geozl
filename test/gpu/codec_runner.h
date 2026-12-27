#ifndef GEOZL_TEST_GPU_CODEC_RUNNER_H
#define GEOZL_TEST_GPU_CODEC_RUNNER_H

#include "runtime/codec.h"

#include <stddef.h>

// Runs one GPU codec with modules read from a folder instead of the ones inside
// the library, so a kernel can be tried before core/modules is rebuilt. The
// environment variable GPU selects the device.

// Opens folder/<name><elementBytes>, with the extension of the backend.
GeozlGpuProgram *codec_runner_program(GeozlGpuBackendId backend,
                                      const char *folder, const char *name,
                                      size_t elementBytes,
                                      const char *const kernels[],
                                      size_t kernelCount, char *error,
                                      size_t errorCapacity);

typedef struct CodecRunner CodecRunner;

CodecRunner *codec_runner_open(const GeozlGpuCodec *codec,
                               GeozlGpuBackendId backend, const char *folder,
                               size_t elementBytes, char *error,
                               size_t errorCapacity);
void codec_runner_close(CodecRunner *runner);

// Decodes the frames back to back into device memory. There is no host decoder
// behind it, so a frame the codec sends to the host is an error.
GeozlGpuMemory *codec_runner_decode(CodecRunner *runner,
                                    const void *const frames[],
                                    const size_t frameSizes[],
                                    size_t frameCount, size_t *outputBytes,
                                    char *error, size_t errorCapacity);

// Decodes the frames and compares the result with expected.
int codec_runner_check(CodecRunner *runner, const void *const frames[],
                       const size_t frameSizes[], size_t frameCount,
                       const void *expected, size_t expectedBytes, char *error,
                       size_t errorCapacity);

#endif // GEOZL_TEST_GPU_CODEC_RUNNER_H
