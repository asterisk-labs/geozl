#ifndef BLOSC_CHUNK_H
#define BLOSC_CHUNK_H

#include <stddef.h>
#include <stdint.h>

// Reads a Blosc 1 chunk layout using the rules of c-blosc 1.21. Each chunk
// contains blocks, and each block contains stored or compressed pieces. A
// function returns 0 on success or a status from geozl_blosc.h and a reason.

typedef enum {
  BLOSC_ORDER_PLAIN,
  BLOSC_ORDER_BYTES, // the first byte of every element, then the second
  BLOSC_ORDER_BITS,  // the lowest bit of every element, then the next
} BloscOrder;

typedef struct {
  const uint8_t *data;
  uint32_t size;
  uint32_t decodedBytes;
  uint32_t blockBytes;
  uint32_t blockCount;
  uint32_t elementBytes;
  uint8_t flags;
} BloscChunk;

typedef struct {
  uint32_t offset; // in the decoded chunk
  uint32_t bytes;
  uint32_t pieceBytes;
  uint32_t pieceCount;
  BloscOrder order;
  uint32_t next; // offset of the next piece in the chunk
} BloscBlock;

typedef struct {
  uint32_t offset; // in the chunk
  uint32_t bytes;
  int stored;
} BloscPiece;

int blosc_chunk_open(BloscChunk *chunk, const void *data, size_t size,
                     size_t decodedBytes, const char **reason);
int blosc_chunk_block(const BloscChunk *chunk, uint32_t index,
                      BloscBlock *block, const char **reason);
int blosc_chunk_piece(const BloscChunk *chunk, BloscBlock *block,
                      BloscPiece *piece, const char **reason);

#endif // BLOSC_CHUNK_H
