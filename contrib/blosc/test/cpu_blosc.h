#ifndef CPU_BLOSC_H
#define CPU_BLOSC_H

#include <stddef.h>
#include <stdint.h>

// A plain Blosc 1 writer and reader for the tests. It shares no code with the
// GPU decoder.

typedef struct {
  size_t blockBytes;
  uint8_t elementBytes;
  uint8_t shuffle; // 0, 1 for bytes and 2 for bits
  int split;       // one piece per element byte, where Blosc allows it
  int stored;      // copies the bytes without compressing
  int level;
  int checksum;
  int flush; // ends a Zstd block every flush bytes when positive
} CpuBloscOptions;

size_t cpu_blosc_bound(size_t bytes, const CpuBloscOptions *options);

// Returns the size of the chunk, or 0.
size_t cpu_blosc_write(uint8_t *chunk, size_t capacity, const uint8_t *data,
                       size_t bytes, const CpuBloscOptions *options);

// Decodes with libzstd and returns nonzero if the chunk cannot be decoded.
int cpu_blosc_read(uint8_t *data, size_t bytes, const uint8_t *chunk,
                   size_t size);

#endif // CPU_BLOSC_H
