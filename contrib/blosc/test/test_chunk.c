// Reads the layout of good and damaged chunks, with no GPU. Each chunk is in
// memory of its exact size, so a sanitizer notices a read outside.

#include "chunk.h"

#include "geozl_blosc.h"

#include "golden.h"
#include "random_chunk.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define MAX_BYTES 20000

static int complain(const char *text) {
  fprintf(stderr, "test_chunk: %s\n", text);
  return 1;
}

// Returns -1 if an accepted layout violates chunk.h's invariants.
static int read_layout(const uint8_t *data, size_t size, size_t bytes) {
  const char *reason = NULL;
  BloscChunk chunk;
  int status = blosc_chunk_open(&chunk, data, size, bytes, &reason);
  size_t decoded = 0;
  for (uint32_t b = 0; status == 0 && b < chunk.blockCount; ++b) {
    BloscBlock block;
    status = blosc_chunk_block(&chunk, b, &block, &reason);
    if (status != 0)
      break;
    if (block.offset != decoded || block.bytes == 0 ||
        block.pieceBytes * block.pieceCount != block.bytes)
      return -1;
    decoded += block.bytes;
    for (uint32_t p = 0; status == 0 && p < block.pieceCount; ++p) {
      BloscPiece piece;
      status = blosc_chunk_piece(&chunk, &block, &piece, &reason);
      if (status == 0 && (piece.bytes == 0 || piece.offset > size ||
                          piece.bytes > size - piece.offset ||
                          (piece.stored && piece.bytes != block.pieceBytes)))
        return -1;
    }
  }
  if (status == 0)
    return decoded == bytes ? 0 : -1;
  return reason == NULL ? -1 : status;
}

static int check_golden(void) {
  uint8_t plain[GOLDEN_BYTES], got[GOLDEN_BYTES];
  golden_plain(plain);
  for (size_t i = 0; i < sizeof(golden) / sizeof(*golden); ++i) {
    if (read_layout(golden[i].data, golden[i].size, GOLDEN_BYTES) != 0)
      return complain("a c-blosc chunk was refused");
    if (cpu_blosc_read(got, GOLDEN_BYTES, golden[i].data, golden[i].size) !=
            0 ||
        memcmp(got, plain, GOLDEN_BYTES) != 0)
      return complain("test CPU decoder produced wrong bytes");
  }
  return 0;
}

static int check_random(void) {
  static uint8_t plain[MAX_BYTES], got[MAX_BYTES];
  const size_t bytes = 1 + random_below(random_below(2) != 0 ? 600 : MAX_BYTES);
  size_t size;
  uint8_t *chunk = random_chunk(plain, bytes, &size);
  if (chunk == NULL)
    return complain("cannot write a chunk");
  int failed = 0;
  if (read_layout(chunk, size, bytes) != 0)
    failed = complain("a good chunk was refused");
  else if (cpu_blosc_read(got, bytes, chunk, size) != 0 ||
           memcmp(got, plain, bytes) != 0)
    failed = complain("CPU decoder produced different bytes");
  for (int i = 0; i < 8 && !failed; ++i) {
    size_t left = size;
    uint8_t *damaged = malloc(size);
    if (damaged != NULL) {
      memcpy(damaged, chunk, size);
      random_damage(damaged, &left);
    }
    uint8_t *exact = damaged == NULL ? NULL : malloc(left);
    if (exact == NULL) {
      failed = complain("out of memory");
    } else {
      memcpy(exact, damaged, left);
      const int status = read_layout(exact, left, bytes);
      if (status < 0)
        failed = complain("a damaged chunk breaks the rules");
      // The layout may be right when the bytes inside are not.
      else if (status == GEOZL_BLOSC_DAMAGED &&
               cpu_blosc_read(got, bytes, exact, left) == 0)
        failed = complain("a chunk that the CPU reads was refused");
    }
    free(exact);
    free(damaged);
  }
  free(chunk);
  return failed;
}

int main(void) {
  int failed = check_golden();
  for (int i = 0; i < 5000 && !failed; ++i) {
    random_seed((uint64_t)i);
    failed = check_random();
  }
  puts(failed ? "test_chunk: failed" : "test_chunk: ok");
  return failed;
}
