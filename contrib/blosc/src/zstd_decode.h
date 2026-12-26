#ifndef BLOSC_ZSTD_DECODE_H
#define BLOSC_ZSTD_DECODE_H

#include "launch.h"

#include <stdint.h>

// Decodes Zstd frames already in GPU memory with the Microsoft kernels in
// kernels/zstd. Damaged frames receive a status without affecting the others.

// One group copies a whole frame. Some systems reset a GPU if one group runs
// for a second or two. c-blosc does not choose larger blocks by itself.
#define BLOSC_ZSTD_MAX_CONTENT ((uint32_t)1 << 20)
#define BLOSC_ZSTD_MAX_FRAMES 65535u
#define BLOSC_ZSTD_MAX_OUTPUT ((size_t)1 << 30)
// The kernels read ahead, so this many zeros follow the compressed bytes.
#define BLOSC_ZSTD_PADDING 8

typedef struct BloscZstd BloscZstd;

typedef struct {
  uint32_t offset;
  uint32_t bytes;
} BloscRange;

// memory begins with piece data followed by padding. bytes includes the
// padding and is a multiple of four. frames and contents are offsets to arrays
// of BloscRange that locate compressed frames and their decoded output.
typedef struct {
  GeozlGpuMemory *memory;
  uint32_t bytes;
  size_t frames;
  size_t contents;
  uint32_t frameCount;
  int checksums; // some frame may carry one
} BloscZstdInput;

BloscZstd *blosc_zstd_create(GeozlGpuBackendId backend, int device, char *error,
                             size_t errorCapacity);
void blosc_zstd_destroy(BloscZstd *zstd);
// Frees the GPU memory kept between calls.
void blosc_zstd_trim(BloscZstd *zstd);

// outputBytes is a multiple of four. status receives one code per frame, with
// 0 for a frame accepted by the decoder. The call leaves the queue empty.
BloscResult blosc_zstd_decode(BloscZstd *zstd, const BloscZstdInput *input,
                              GeozlGpuMemory *output, size_t outputBytes,
                              BloscQueue *queue, uint32_t status[]);

int blosc_zstd_may_have_checksum(const uint8_t *frame, uint32_t bytes);

// Describes a refusal and reports whether the frame may be valid but
// unsupported.
const char *blosc_zstd_reason(uint32_t status, int *unsupported);

#endif // BLOSC_ZSTD_DECODE_H
