#include "chunk.h"

#include "geozl_blosc.h"

#include <limits.h>

#define HEADER_BYTES 16u
#define FORMAT_VERSION 2
#define ZSTD_VERSION 1
#define MAX_BLOCK_BYTES ((uint32_t)(INT_MAX - 255 * 4) / 3)
#define MAX_SPLIT 16u
#define MIN_SPLIT_ELEMENTS 128u
// Stored chunks have no block offsets, so split them into parts of this size.
#define STORED_PART ((uint32_t)1 << 20)

enum {
  FLAG_BYTES = 0x01,
  FLAG_STORED = 0x02,
  FLAG_BITS = 0x04,
  FLAG_RESERVED = 0x08,
  FLAG_WHOLE = 0x10,
};

static uint32_t read_u32(const uint8_t *data) {
  return (uint32_t)data[0] | (uint32_t)data[1] << 8 | (uint32_t)data[2] << 16 |
         (uint32_t)data[3] << 24;
}

static int refuse(int status, const char **reason, const char *text) {
  *reason = text;
  return status;
}

static int damaged(const char **reason, const char *text) {
  return refuse(GEOZL_BLOSC_DAMAGED, reason, text);
}

static int check_codec(const uint8_t *data, const char **reason) {
  static const char *const others[] = {
      "BloscLZ is not supported on the GPU",
      "LZ4 is not supported on the GPU",
      "Snappy is not supported on the GPU",
      "Zlib is not supported on the GPU",
  };
  const unsigned codec = data[2] >> 5;
  if (codec < 4)
    return refuse(GEOZL_BLOSC_UNSUPPORTED, reason, others[codec]);
  if (codec != 4 || data[1] != ZSTD_VERSION)
    return damaged(reason, "unknown codec or version");
  return 0;
}

int blosc_chunk_open(BloscChunk *chunk, const void *bytes, size_t size,
                     size_t decodedBytes, const char **reason) {
  const uint8_t *data = bytes;
  if (size < HEADER_BYTES)
    return damaged(reason, "shorter than its header");
  if (data[0] != FORMAT_VERSION)
    return damaged(reason, "not a Blosc 1 chunk");
  *chunk = (BloscChunk){.data = data,
                        .size = read_u32(data + 12),
                        .decodedBytes = read_u32(data + 4),
                        .blockBytes = read_u32(data + 8),
                        .elementBytes = data[3],
                        .flags = data[2]};
  if (chunk->size > size || chunk->size < HEADER_BYTES ||
      chunk->size > INT_MAX || chunk->decodedBytes > INT_MAX)
    return damaged(reason, "invalid sizes");
  if (chunk->decodedBytes != decodedBytes)
    return damaged(reason, "decodes to an unexpected size");
  if (chunk->blockBytes == 0 || chunk->blockBytes > chunk->decodedBytes ||
      chunk->blockBytes > MAX_BLOCK_BYTES || chunk->elementBytes == 0 ||
      (chunk->flags & FLAG_RESERVED) != 0)
    return damaged(reason, "invalid layout");

  if ((chunk->flags & FLAG_STORED) != 0) {
    if (chunk->size - HEADER_BYTES != chunk->decodedBytes)
      return damaged(reason, "stored size differs from the decoded size");
    chunk->blockBytes = STORED_PART;
  } else {
    const int status = check_codec(data, reason);
    if (status != 0)
      return status;
  }
  chunk->blockCount = chunk->decodedBytes / chunk->blockBytes +
                      (chunk->decodedBytes % chunk->blockBytes != 0);
  if ((chunk->flags & FLAG_STORED) == 0 &&
      chunk->blockCount > (chunk->size - HEADER_BYTES) / 4)
    return damaged(reason, "block offsets are missing");
  return 0;
}

static BloscOrder order_of(const BloscChunk *chunk, uint32_t bytes) {
  const uint32_t elements = bytes / chunk->elementBytes;
  if ((chunk->flags & FLAG_BYTES) != 0 && chunk->elementBytes > 1)
    return elements != 0 ? BLOSC_ORDER_BYTES : BLOSC_ORDER_PLAIN;
  if ((chunk->flags & FLAG_BITS) != 0 && elements != 0 && elements % 8 == 0)
    return BLOSC_ORDER_BITS;
  return BLOSC_ORDER_PLAIN;
}

int blosc_chunk_block(const BloscChunk *chunk, uint32_t index,
                      BloscBlock *block, const char **reason) {
  const uint32_t offset = index * chunk->blockBytes;
  const uint32_t left = chunk->decodedBytes - offset;
  *block =
      (BloscBlock){.offset = offset,
                   .bytes = left < chunk->blockBytes ? left : chunk->blockBytes,
                   .pieceCount = 1};
  block->pieceBytes = block->bytes;
  if ((chunk->flags & FLAG_STORED) != 0) {
    block->next = HEADER_BYTES + offset;
    return 0;
  }
  block->next = read_u32(chunk->data + HEADER_BYTES + (size_t)index * 4);
  block->order = order_of(chunk, block->bytes);
  // The last block is never split when it is shorter than the others.
  if ((chunk->flags & FLAG_WHOLE) == 0 && chunk->elementBytes <= MAX_SPLIT &&
      block->bytes == chunk->blockBytes &&
      block->bytes / chunk->elementBytes >= MIN_SPLIT_ELEMENTS) {
    block->pieceCount = chunk->elementBytes;
    block->pieceBytes = block->bytes / block->pieceCount;
    if (block->bytes % block->pieceCount != 0)
      return damaged(reason, "a block cannot be split evenly");
  }
  return 0;
}

int blosc_chunk_piece(const BloscChunk *chunk, BloscBlock *block,
                      BloscPiece *piece, const char **reason) {
  if ((chunk->flags & FLAG_STORED) != 0) {
    *piece = (BloscPiece){block->next, block->bytes, 1};
    return 0;
  }
  if (block->next > chunk->size - 4)
    return damaged(reason, "a block starts past the end");
  const uint32_t bytes = read_u32(chunk->data + block->next);
  const uint32_t offset = block->next + 4;
  if (bytes == 0 || bytes > chunk->size - offset)
    return damaged(reason, "a piece ends past the end");
  *piece = (BloscPiece){offset, bytes, bytes == block->pieceBytes};
  block->next = offset + bytes;
  return 0;
}
