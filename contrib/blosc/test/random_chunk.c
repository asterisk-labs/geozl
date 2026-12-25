#include "random_chunk.h"

#include <stdlib.h>

static uint64_t state = 1;

void random_seed(uint64_t seed) {
  state = seed * 0x9e3779b97f4a7c15u + 1;
  for (int i = 0; i < 8; ++i)
    random_below(1);
}

uint32_t random_below(uint32_t count) {
  if (state == 0)
    state = 1;
  state ^= state << 13;
  state ^= state >> 7;
  state ^= state << 17;
  return (uint32_t)(state >> 16) % count;
}

static void fill(uint8_t *data, size_t bytes) {
  const uint32_t kind = random_below(5);
  uint32_t value = random_below(4000);
  for (size_t i = 0; i < bytes; ++i) {
    switch (kind) {
    case 0: // smooth 16-bit samples
      if (i % 2 == 0)
        value += random_below(9) - 4;
      data[i] = (uint8_t)(value >> (8 * (i % 2)));
      break;
    case 1: // smooth 32-bit samples
      if (i % 4 == 0)
        value += random_below(70000);
      data[i] = (uint8_t)(value >> (8 * (i % 4)));
      break;
    case 2: // noise, which Blosc stores
      data[i] = (uint8_t)random_below(256);
      break;
    case 3: // long runs
      if (random_below(3000) == 0)
        value = random_below(256);
      data[i] = (uint8_t)value;
      break;
    default: // text that repeats
      data[i] = i >= 700 && random_below(40) != 0
                    ? data[i - 700]
                    : (uint8_t) "geozl blosc\n"[random_below(12)];
    }
  }
}

static CpuBloscOptions random_options(size_t bytes) {
  static const uint8_t elements[] = {1, 2,  2,  2,  3,  4,  4,   7,
                                     8, 12, 16, 17, 24, 32, 100, 255};
  static const uint32_t blocks[] = {64,    1000,   4096,   8192,
                                    65536, 131072, 200000, 1 << 20};
  CpuBloscOptions options = {.blockBytes = blocks[random_below(8)],
                             .elementBytes = elements[random_below(16)],
                             .shuffle = (uint8_t)random_below(3),
                             .split = random_below(3) == 0,
                             .stored = random_below(12) == 0,
                             .level = (int)random_below(12) - 2,
                             .checksum = random_below(8) == 0,
                             .flush = random_below(6) == 0 ? 500 : 0};
  // Every flush costs a Zstd block, and the frames have a limit.
  if (options.flush != 0 && options.blockBytes > 4096)
    options.blockBytes = 4096;
  if (options.blockBytes > bytes)
    options.blockBytes = bytes;
  // Split blocks must end on an element boundary.
  if (options.split && options.blockBytes > options.elementBytes)
    options.blockBytes -= options.blockBytes % options.elementBytes;
  return options;
}

uint8_t *random_chunk(uint8_t *data, size_t bytes, size_t *size) {
  fill(data, bytes);
  const CpuBloscOptions options = random_options(bytes);
  const size_t bound = cpu_blosc_bound(bytes, &options);
  uint8_t *chunk = malloc(bound);
  *size =
      chunk == NULL ? 0 : cpu_blosc_write(chunk, bound, data, bytes, &options);
  if (*size == 0) {
    free(chunk);
    return NULL;
  }
  // Of its exact size, for the sanitizers.
  uint8_t *exact = realloc(chunk, *size);
  return exact == NULL ? chunk : exact;
}

void random_damage(uint8_t *chunk, size_t *size) {
  const uint32_t bytes = (uint32_t)*size;
  for (uint32_t left = 1 + random_below(3); left != 0; --left) {
    // About half the mutations target the first 64 bytes, which contain the
    // layout.
    const uint32_t reach = random_below(2) != 0 && bytes > 64 ? 64 : bytes;
    chunk[random_below(reach)] ^= (uint8_t)(1 + random_below(255));
  }
  if (random_below(6) == 0)
    *size -= 1 + random_below(bytes) / 2;
}
