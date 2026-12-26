#ifndef GEOZL_BLOSC_H
#define GEOZL_BLOSC_H

#include "geozl/gpu.h"

#include <stddef.h>
#include <stdint.h>

#if defined(__cplusplus)
extern "C" {
#endif

// Decodes Blosc 1 chunks containing Zstd into GPU memory and produces the same
// bytes as c-blosc on the CPU. Nothing here writes Blosc.

typedef struct GeozlBlosc GeozlBlosc;

// A chunk and its exact decoded size. destination is relative to
// target->offset.
typedef struct {
  const void *data;
  size_t size;
  size_t decodedBytes;
  size_t destination;
} GeozlBloscChunk;

enum {
  GEOZL_BLOSC_OK = 0,
  GEOZL_BLOSC_DAMAGED = 1,
  // The GPU does not open this chunk, but c-blosc may. It uses another codec,
  // or blocks too large to decode here.
  GEOZL_BLOSC_UNSUPPORTED = 2,
};

// deviceType and device are those of geozl_gpu_create. threads limits the
// number of host threads that copy chunks, and 0 uses one thread. Host staging
// and device scratch may stay allocated between calls until destroy.
//
// Only one decode may use a GeozlBlosc at a time. Concurrent calls fail.
GeozlBlosc *geozl_blosc_create(int deviceType, int device, size_t threads,
                               char *error, size_t errorCapacity);
void geozl_blosc_destroy(GeozlBlosc *blosc);

// Decodes every chunk to its destination and finishes before returning.
// target follows the rules of geozl_gpu_decode, except that its offset needs no
// alignment. Chunk destinations must not overlap. Bytes between them remain
// unchanged.
//
// status must be NULL or point to chunkCount bytes. With NULL, a chunk that
// cannot be opened fails the call. Otherwise each chunk gets one of the values
// above and the call goes on with the others. An invalid argument, such as a
// chunk outside the target, fails the call either way. The destination of a
// chunk that was not decoded has unspecified contents, as does the whole target
// after a failed call.
int geozl_blosc_decode(GeozlBlosc *blosc, const GeozlBloscChunk chunks[],
                       size_t chunkCount, const GeozlGpuTarget *target,
                       uint8_t status[], char *error, size_t errorCapacity);

#if defined(__cplusplus)
}
#endif

#endif // GEOZL_BLOSC_H
