#include "cpu_blosc.h"

#include <zstd.h>

#include <stdlib.h>
#include <string.h>

static void put_u32(uint8_t *out, size_t value) {
  for (int i = 0; i < 4; ++i)
    out[i] = (uint8_t)(value >> (8 * i));
}

static uint32_t get_u32(const uint8_t *in) {
  return (uint32_t)in[0] | (uint32_t)in[1] << 8 | (uint32_t)in[2] << 16 |
         (uint32_t)in[3] << 24;
}

// Shuffles complete elements by byte or bit position and preserves trailing
// bytes.
static void shuffle_block(uint8_t *out, const uint8_t *in, size_t bytes,
                          size_t elementBytes, int bits, int back) {
  const size_t elements = bytes / elementBytes;
  const size_t whole = elements * elementBytes;
  memcpy(out + whole, in + whole, bytes - whole);
  if (!bits) {
    for (size_t e = 0; e < elements; ++e) {
      for (size_t b = 0; b < elementBytes; ++b) {
        const size_t flat = e * elementBytes + b, row = b * elements + e;
        if (back)
          out[flat] = in[row];
        else
          out[row] = in[flat];
      }
    }
    return;
  }
  memset(out, 0, whole);
  for (size_t e = 0; e < elements; ++e) {
    for (size_t bit = 0; bit < elementBytes * 8; ++bit) {
      const size_t flat = e * elementBytes * 8 + bit;
      const size_t row = bit * elements + e;
      const size_t from = back ? row : flat, to = back ? flat : row;
      out[to / 8] |= (uint8_t)((in[from / 8] >> (from % 8) & 1) << (to % 8));
    }
  }
}

static int shuffles(size_t bytes, size_t elementBytes, int shuffle) {
  if (bytes < elementBytes)
    return 0;
  return shuffle == 1 ? elementBytes > 1
                      : shuffle == 2 && bytes / elementBytes % 8 == 0;
}

static int splits(size_t bytes, size_t blockBytes, size_t elementBytes) {
  return elementBytes <= 16 && bytes == blockBytes &&
         blockBytes / elementBytes >= 128;
}

size_t cpu_blosc_bound(size_t bytes, const CpuBloscOptions *options) {
  const size_t blocks = (bytes + options->blockBytes - 1) / options->blockBytes;
  return 16 + bytes + 4 * blocks * (1 + (size_t)options->elementBytes);
}

// With positive flush, emits small Zstd blocks by flushing every flush bytes.
static size_t compress(ZSTD_CCtx *cctx, uint8_t *out, size_t capacity,
                       const uint8_t *in, size_t bytes, int flush) {
  if (flush <= 0)
    return ZSTD_compress2(cctx, out, capacity, in, bytes);
  ZSTD_CCtx_setPledgedSrcSize(cctx, bytes);
  ZSTD_outBuffer output = {out, capacity, 0};
  for (size_t at = 0; at < bytes;) {
    const size_t part = bytes - at < (size_t)flush ? bytes - at : (size_t)flush;
    ZSTD_inBuffer input = {in + at, part, 0};
    at += part;
    const size_t left = ZSTD_compressStream2(
        cctx, &output, &input, at == bytes ? ZSTD_e_end : ZSTD_e_flush);
    if (left != 0) {
      ZSTD_CCtx_reset(cctx, ZSTD_reset_session_only);
      return ZSTD_isError(left) ? left : (size_t)-1;
    }
  }
  return output.pos;
}

size_t cpu_blosc_write(uint8_t *chunk, size_t capacity, const uint8_t *data,
                       size_t bytes, const CpuBloscOptions *options) {
  const size_t blockBytes = options->blockBytes,
               element = options->elementBytes;
  if (capacity < cpu_blosc_bound(bytes, options))
    return 0;
  chunk[0] = 2;
  chunk[1] = 1;
  chunk[2] = (uint8_t)(4 << 5 | (options->shuffle == 1 ? 0x01 : 0) |
                       (options->stored ? 0x02 : 0) |
                       (options->shuffle == 2 ? 0x04 : 0) |
                       (options->split ? 0 : 0x10));
  chunk[3] = options->elementBytes;
  put_u32(chunk + 4, bytes);
  put_u32(chunk + 8, blockBytes);
  if (options->stored) {
    put_u32(chunk + 12, 16 + bytes);
    memcpy(chunk + 16, data, bytes);
    return 16 + bytes;
  }
  ZSTD_CCtx *cctx = ZSTD_createCCtx();
  uint8_t *mixed = malloc(blockBytes);
  size_t at = 16 + 4 * ((bytes + blockBytes - 1) / blockBytes);
  if (cctx == NULL || mixed == NULL)
    at = 0;
  if (at != 0) {
    ZSTD_CCtx_setParameter(cctx, ZSTD_c_compressionLevel, options->level);
    ZSTD_CCtx_setParameter(cctx, ZSTD_c_checksumFlag, options->checksum);
  }
  for (size_t start = 0, i = 0; at != 0 && start < bytes;
       start += blockBytes, ++i) {
    const size_t size = bytes - start < blockBytes ? bytes - start : blockBytes;
    const uint8_t *source = data + start;
    if (shuffles(size, element, options->shuffle)) {
      shuffle_block(mixed, source, size, element, options->shuffle == 2, 0);
      source = mixed;
    }
    const size_t pieces =
        options->split && splits(size, blockBytes, element) ? element : 1;
    const size_t piece = size / pieces;
    put_u32(chunk + 16 + 4 * i, at);
    for (size_t p = 0; p < pieces; ++p) {
      const size_t got =
          piece < 2 ? piece
                    : compress(cctx, chunk + at + 4, piece - 1,
                               source + p * piece, piece, options->flush);
      const int small = got < piece;
      put_u32(chunk + at, small ? got : piece);
      if (!small)
        memcpy(chunk + at + 4, source + p * piece, piece);
      at += 4 + (small ? got : piece);
    }
  }
  free(mixed);
  ZSTD_freeCCtx(cctx);
  put_u32(chunk + 12, at);
  return at;
}

int cpu_blosc_read(uint8_t *data, size_t bytes, const uint8_t *chunk,
                   size_t size) {
  if (size < 16 || chunk[0] != 2 || get_u32(chunk + 4) != bytes)
    return 1;
  const size_t blockBytes = get_u32(chunk + 8), end = get_u32(chunk + 12);
  const size_t element = chunk[3];
  const int flags = chunk[2];
  if (end > size || end < 16 || element == 0 || blockBytes == 0 ||
      blockBytes > bytes || blockBytes > (INT32_MAX - 1020) / 3 ||
      (flags & 8) != 0)
    return 1;
  if ((flags & 2) != 0) {
    if (end != bytes + 16)
      return 1;
    memcpy(data, chunk + 16, bytes);
    return 0;
  }
  const size_t blocks = (bytes + blockBytes - 1) / blockBytes;
  if (flags >> 5 != 4 || chunk[1] != 1 || blocks > (end - 16) / 4)
    return 1;
  uint8_t *mixed = malloc(blockBytes);
  int failed = mixed == NULL;
  for (size_t i = 0; i < blocks && !failed; ++i) {
    const size_t start = i * blockBytes;
    const size_t size_ =
        bytes - start < blockBytes ? bytes - start : blockBytes;
    const size_t pieces =
        (flags & 0x10) == 0 && splits(size_, blockBytes, element) ? element : 1;
    const size_t piece = size_ / pieces;
    size_t at = get_u32(chunk + 16 + 4 * i);
    failed = piece * pieces != size_;
    for (size_t p = 0; p < pieces && !failed; ++p) {
      if (at > end - 4 || get_u32(chunk + at) == 0 ||
          get_u32(chunk + at) > end - at - 4) {
        failed = 1;
        break;
      }
      const size_t got = get_u32(chunk + at);
      if (got == piece)
        memcpy(mixed + p * piece, chunk + at + 4, piece);
      else
        failed = ZSTD_decompress(mixed + p * piece, piece, chunk + at + 4,
                                 got) != piece;
      at += 4 + got;
    }
    if (failed)
      break;
    const int shuffle = (flags & 1) != 0 && element > 1 ? 1 : flags & 4 ? 2 : 0;
    if (shuffles(size_, element, shuffle))
      shuffle_block(data + start, mixed, size_, element, shuffle == 2, 1);
    else
      memcpy(data + start, mixed, size_);
  }
  free(mixed);
  return failed;
}
