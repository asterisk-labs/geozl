#ifndef RANDOM_CHUNK_H
#define RANDOM_CHUNK_H

#include "cpu_blosc.h"

// Random chunks for the tests. A seed gives the same ones on every machine.

void random_seed(uint64_t seed);
uint32_t random_below(uint32_t count);

// Fills data with sample patterns and encodes it in one of several valid Blosc
// layouts. The caller frees the chunk. Returns NULL if writing fails.
uint8_t *random_chunk(uint8_t *data, size_t bytes, size_t *size);

// Changes a few bytes, and sometimes cuts the end off.
void random_damage(uint8_t *chunk, size_t *size);

#endif // RANDOM_CHUNK_H
