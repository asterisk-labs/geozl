// Tests varied good and damaged Blosc chunks on a GPU. It compares decoded
// bytes with expected data and checks accepted mutations with a CPU decoder.
//
// test_blosc ROUNDS SEED BYTES runs only random cases up to BYTES bytes.

#include "geozl_blosc.h"

#include "golden.h"
#include "random_chunk.h"

#include "runtime/runtime.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define MAX_CHUNKS 96
#define PAINT 0xA5
#define THREADS 4
#define REFUSED_BYTES (3 << 20)

static GeozlGpu *gpu;
static GeozlBlosc *blosc;

// The build routes the decoder's GPU allocations here to cap their total.
static size_t room = SIZE_MAX;
static GeozlGpuMemory *scratch[8];

static size_t scratch_bytes(void) {
  size_t bytes = 0;
  for (size_t i = 0; i < sizeof(scratch) / sizeof(*scratch); ++i)
    bytes += geozl_gpu_memory_capacity(scratch[i]);
  return bytes;
}

GeozlGpuMemory *limited_memory_create(GeozlGpuProgram *program, size_t bytes,
                                      char *error, size_t errorCapacity) {
  if (bytes > room || scratch_bytes() > room - bytes) {
    snprintf(error, errorCapacity, "no room for %zu bytes", bytes);
    return NULL;
  }
  size_t slot = 0;
  while (scratch[slot] != NULL)
    ++slot;
  scratch[slot] = geozl_gpu_memory_create(program, bytes, error, errorCapacity);
  return scratch[slot];
}

void limited_memory_destroy(GeozlGpuMemory *memory) {
  for (size_t i = 0; i < sizeof(scratch) / sizeof(*scratch); ++i) {
    if (scratch[i] == memory)
      scratch[i] = NULL;
  }
  geozl_gpu_memory_destroy(memory);
}

typedef struct {
  GeozlBloscChunk chunks[MAX_CHUNKS];
  uint8_t status[MAX_CHUNKS];
  int damaged[MAX_CHUNKS];
  size_t count;
  size_t offset; // of the target in its memory
  size_t bytes;
  uint8_t *expected;
} Batch;

static void batch_free(Batch *batch) {
  for (size_t i = 0; i < batch->count; ++i)
    free((void *)batch->chunks[i].data);
  free(batch->expected);
}

static int complain(const char *what, const char *error) {
  fprintf(stderr, "test_blosc: %s: %s\n", what, error);
  return 1;
}

// Builds chunks of varied layouts at shuffled destinations with optional gaps.
static int make_batch(Batch *batch, size_t count, uint32_t most) {
  *batch = (Batch){.count = count, .offset = random_below(700)};
  size_t sizes[MAX_CHUNKS], order[MAX_CHUNKS];
  for (size_t i = 0; i < count; ++i) {
    sizes[i] = 1 + random_below(random_below(4) == 0 ? 300 : most);
    order[i] = i;
    const size_t j = random_below((uint32_t)i + 1);
    order[i] = order[j];
    order[j] = i;
  }
  for (size_t i = 0; i < count; ++i) {
    batch->bytes += random_below(3) == 0 ? random_below(300) : 0;
    batch->chunks[order[i]].destination = batch->bytes;
    batch->bytes += sizes[order[i]];
  }
  batch->expected = malloc(batch->bytes);
  if (batch->expected == NULL)
    return complain("make_batch", "out of memory");
  memset(batch->expected, PAINT, batch->bytes);
  for (size_t i = 0; i < count; ++i) {
    uint8_t *plain = batch->expected + batch->chunks[i].destination;
    size_t size;
    const uint8_t *chunk = random_chunk(plain, sizes[i], &size);
    batch->chunks[i].data = chunk;
    batch->chunks[i].size = size;
    batch->chunks[i].decodedBytes = sizes[i];
    if (chunk == NULL)
      return complain("make_batch", "cannot write a chunk");
  }
  return 0;
}

// Fills the whole memory with one stored chunk, to see later which bytes a call
// left alone.
static int paint(GeozlGpuMemory *memory, size_t bytes) {
  const CpuBloscOptions stored = {
      .blockBytes = bytes, .elementBytes = 1, .stored = 1};
  uint8_t *plain = malloc(bytes);
  uint8_t *chunk = malloc(cpu_blosc_bound(bytes, &stored));
  char error[256] = "out of memory";
  int failed = 1;
  if (plain != NULL && chunk != NULL) {
    memset(plain, PAINT, bytes);
    const GeozlBloscChunk one = {
        chunk,
        cpu_blosc_write(chunk, cpu_blosc_bound(bytes, &stored), plain, bytes,
                        &stored),
        bytes, 0};
    const GeozlGpuTarget target = {geozl_gpu_pointer(memory), 0, bytes, NULL};
    failed =
        geozl_blosc_decode(blosc, &one, 1, &target, NULL, error, sizeof(error));
  }
  free(plain);
  free(chunk);
  return failed ? complain("paint", error) : 0;
}

static int decode_batch(Batch *batch, uint8_t *status, uint8_t *got) {
  char error[256] = "";
  const size_t bytes = batch->offset + batch->bytes;
  GeozlGpuMemory *memory = geozl_gpu_alloc(gpu, bytes, error, sizeof(error));
  if (memory == NULL)
    return complain("alloc", error);
  const GeozlGpuTarget target = {geozl_gpu_pointer(memory), batch->offset,
                                 batch->bytes, NULL};
  const int failed =
      paint(memory, bytes) ||
      (geozl_blosc_decode(blosc, batch->chunks, batch->count, &target, status,
                          error, sizeof(error)) != 0 &&
       complain("decode", error)) ||
      (geozl_gpu_download(gpu, memory, 0, got, bytes, error, sizeof(error)) !=
           0 &&
       complain("download", error));
  geozl_gpu_free(memory);
  return failed;
}

// The bytes of a chunk that was not opened may have any value.
static int compare(const Batch *batch, const uint8_t *got) {
  uint8_t *want = malloc(batch->offset + batch->bytes);
  if (want == NULL)
    return complain("compare", "out of memory");
  memset(want, PAINT, batch->offset);
  memcpy(want + batch->offset, batch->expected, batch->bytes);
  for (size_t i = 0; i < batch->count; ++i) {
    const GeozlBloscChunk *chunk = &batch->chunks[i];
    if (batch->status[i] != GEOZL_BLOSC_OK)
      memcpy(want + batch->offset + chunk->destination,
             got + batch->offset + chunk->destination, chunk->decodedBytes);
  }
  size_t at = 0;
  while (at < batch->offset + batch->bytes && want[at] == got[at])
    ++at;
  free(want);
  if (at == batch->offset + batch->bytes)
    return 0;
  fprintf(stderr, "test_blosc: byte %zu of the target is wrong\n", at);
  for (size_t i = 0; i < batch->count; ++i) {
    const GeozlBloscChunk *chunk = &batch->chunks[i];
    const uint8_t *data = chunk->data;
    if (at - batch->offset - chunk->destination < chunk->decodedBytes)
      fprintf(stderr,
              "  chunk %zu, %zu bytes, flags %02x, elements of %u, blocks of "
              "%u bytes\n",
              i, chunk->decodedBytes, data[2], data[3],
              (unsigned)(data[8] | data[9] << 8 | data[10] << 16));
  }
  return 1;
}

static int check_kinds(int rounds, uint32_t most) {
  size_t bytes = 0;
  for (int round = 0; round < rounds; ++round) {
    Batch batch;
    uint8_t *got = NULL;
    int failed = make_batch(&batch, 1 + random_below(MAX_CHUNKS), most);
    if (!failed) {
      got = malloc(batch.offset + batch.bytes);
      failed = got == NULL || decode_batch(&batch, NULL, got) ||
               compare(&batch, got);
    }
    bytes += batch.bytes;
    free(got);
    batch_free(&batch);
    if (failed)
      return complain("check_kinds", "failed");
  }
  printf("  kinds ok, %zu MB\n", bytes >> 20);
  return 0;
}

// A mutated chunk may be refused or match libzstd's output. Unchanged chunks
// must still decode.
static int check_damage(int rounds, uint32_t most) {
  size_t seen[3] = {0};
  for (int round = 0; round < rounds; ++round) {
    Batch batch;
    uint8_t *got = NULL;
    int failed = make_batch(&batch, 1 + random_below(MAX_CHUNKS), most);
    for (size_t i = 0; i < batch.count && !failed; ++i) {
      GeozlBloscChunk *chunk = &batch.chunks[i];
      batch.damaged[i] = random_below(2);
      if (batch.damaged[i])
        random_damage((uint8_t *)chunk->data, &chunk->size);
    }
    if (!failed) {
      got = malloc(batch.offset + batch.bytes);
      failed = got == NULL || decode_batch(&batch, batch.status, got);
    }
    for (size_t i = 0; i < batch.count && !failed; ++i) {
      const GeozlBloscChunk *chunk = &batch.chunks[i];
      if (!batch.damaged[i]) {
        failed = batch.status[i] != GEOZL_BLOSC_OK &&
                 complain("check_damage", "a good chunk was refused");
        continue;
      }
      ++seen[batch.status[i]];
      if (batch.status[i] == GEOZL_BLOSC_OK)
        failed = cpu_blosc_read(batch.expected + chunk->destination,
                                chunk->decodedBytes, chunk->data,
                                chunk->size) != 0 &&
                 complain("check_damage", "the CPU refuses an open chunk");
    }
    failed = failed || compare(&batch, got);
    free(got);
    batch_free(&batch);
    if (failed)
      return complain("check_damage", "failed");
  }
  printf("  damage ok, %zu refused, %zu unsupported and %zu still opened\n",
         seen[GEOZL_BLOSC_DAMAGED], seen[GEOZL_BLOSC_UNSUPPORTED],
         seen[GEOZL_BLOSC_OK]);
  return 0;
}

static int check_golden(void) {
  const size_t count = sizeof(golden) / sizeof(*golden);
  Batch batch = {.count = count, .bytes = count * GOLDEN_BYTES};
  uint8_t got[sizeof(golden) / sizeof(*golden) * GOLDEN_BYTES];
  uint8_t plain[sizeof(golden) / sizeof(*golden) * GOLDEN_BYTES];
  for (size_t i = 0; i < count; ++i) {
    batch.chunks[i] = (GeozlBloscChunk){golden[i].data, golden[i].size,
                                        GOLDEN_BYTES, i * GOLDEN_BYTES};
    golden_plain(plain + i * GOLDEN_BYTES);
  }
  batch.expected = plain;
  if (decode_batch(&batch, NULL, got) || compare(&batch, got))
    return complain("check_golden", "failed");
  printf("  golden ok, %zu chunks\n", count);
  return 0;
}

static int repeat_chunk(size_t times) {
  enum { CHUNK = 9000001, MOST = 61 };
  const CpuBloscOptions options = {
      .blockBytes = 1 << 18, .elementBytes = 2, .shuffle = 1, .level = 1};
  const size_t bound = cpu_blosc_bound(CHUNK, &options);
  const size_t bytes = CHUNK * times;
  uint8_t *plain = malloc(CHUNK), *chunk = malloc(bound), *got = malloc(bytes);
  GeozlBloscChunk chunks[MOST];
  char error[256] = "out of memory";
  GeozlGpuMemory *memory = geozl_gpu_alloc(gpu, bytes, error, sizeof(error));
  int failed = plain == NULL || chunk == NULL || got == NULL || memory == NULL;
  if (!failed) {
    for (uint32_t i = 0, value = 0; i < CHUNK; ++i) {
      if (i % 2 == 0)
        value += random_below(9);
      plain[i] = (uint8_t)(value >> (8 * (i % 2)));
    }
    const size_t size = cpu_blosc_write(chunk, bound, plain, CHUNK, &options);
    for (size_t i = 0; i < times; ++i)
      chunks[i] = (GeozlBloscChunk){chunk, size, CHUNK, i * CHUNK};
    const GeozlGpuTarget target = {geozl_gpu_pointer(memory), 0, bytes, NULL};
    failed =
        geozl_blosc_decode(blosc, chunks, times, &target, NULL, error,
                           sizeof(error)) ||
        geozl_gpu_download(gpu, memory, 0, got, bytes, error, sizeof(error));
    for (size_t i = 0; i < times && !failed; ++i) {
      failed = memcmp(got + i * CHUNK, plain, CHUNK) != 0;
      if (failed)
        snprintf(error, sizeof(error), "chunk %zu differs", i);
    }
  }
  geozl_gpu_free(memory);
  free(plain);
  free(chunk);
  free(got);
  return failed ? complain("repeat_chunk", error) : 0;
}

// The chunks exceed the 512 MB pass limit.
static int check_passes(void) {
  if (repeat_chunk(61))
    return complain("check_passes", "failed");
  puts("  passes ok");
  return 0;
}

// The first decode takes all the room. Run this before the other tests, or the
// decoder already has the buffers that the second one needs.
static int check_room(void) {
  enum { BYTES = 40 << 20 };
  char error[256] = "";
  GeozlGpuMemory *memory = geozl_gpu_alloc(gpu, BYTES, error, sizeof(error));
  int failed = memory == NULL ? complain("alloc", error) : paint(memory, BYTES);
  geozl_gpu_free(memory);
  for (room = scratch_bytes(); room > 8 << 20 && !failed; room /= 2)
    failed = repeat_chunk(5);
  room = SIZE_MAX;
  if (failed)
    return complain("check_room", "failed");
  puts("  room ok");
  return 0;
}

// Tiny Zstd blocks need far more memory for their tables than their bytes take,
// so the decoder has to cut the pass.
static int check_tables(void) {
  enum { BLOCK = 256, BLOCKS = 65000, BYTES = BLOCK * BLOCKS };
  const CpuBloscOptions options = {
      .blockBytes = BLOCK, .elementBytes = 1, .level = 1, .flush = 32};
  Batch batch = {.count = 1, .bytes = BYTES};
  const size_t bound = cpu_blosc_bound(BYTES, &options);
  uint8_t *chunk = malloc(bound), *got = malloc(BYTES);
  batch.expected = malloc(BYTES);
  int failed = chunk == NULL || got == NULL || batch.expected == NULL;
  if (!failed) {
    // Every block has its own bytes, but they repeat enough to compress.
    for (size_t i = 0; i < BYTES; ++i)
      batch.expected[i] = (uint8_t)(i / BLOCK + (i % 32 < 24 ? 0 : i % 5));
    batch.chunks[0] = (GeozlBloscChunk){
        chunk, cpu_blosc_write(chunk, bound, batch.expected, BYTES, &options),
        BYTES, 0};
    failed = decode_batch(&batch, NULL, got) || compare(&batch, got);
  }
  free(got);
  free(chunk);
  free(batch.expected);
  if (failed)
    return complain("check_tables", "failed");
  puts("  tables ok");
  return 0;
}

static int refused(const GeozlBloscChunk *chunk, int status,
                   const char *message) {
  char error[256] = "";
  uint8_t got[2] = {9, 9};
  GeozlGpuMemory *memory =
      geozl_gpu_alloc(gpu, REFUSED_BYTES, error, sizeof(error));
  if (memory == NULL)
    return complain("alloc", error);
  // A good chunk goes first, so the message has to name the second.
  const GeozlBloscChunk chunks[] = {{golden[0].data, golden[0].size,
                                     GOLDEN_BYTES,
                                     REFUSED_BYTES - 2 * GOLDEN_BYTES},
                                    *chunk};
  const GeozlGpuTarget target = {geozl_gpu_pointer(memory), 0, REFUSED_BYTES,
                                 NULL};
  const int stopped =
      geozl_blosc_decode(blosc, chunks, 2, &target, NULL, error, sizeof(error));
  int failed = !stopped || strcmp(error, message) != 0;
  if (failed)
    fprintf(stderr, "test_blosc: expected \"%s\", got \"%s\"\n", message,
            error);
  if (status != GEOZL_BLOSC_OK &&
      (geozl_blosc_decode(blosc, chunks, 2, &target, got, error,
                          sizeof(error)) != 0 ||
       got[0] != GEOZL_BLOSC_OK || got[1] != status))
    failed = complain(message, "wrong status");
  geozl_gpu_free(memory);
  return failed;
}

static int check_refusals(void) {
  static uint8_t bytes[4096];
  const GeozlBloscChunk good = {bytes, golden[0].size, GOLDEN_BYTES, 0};
  GeozlBloscChunk chunk;
#define FRESH() (chunk = good, memcpy(bytes, golden[0].data, golden[0].size))
  int failed = golden[0].size > sizeof(bytes);
  FRESH();
  bytes[0] = 5;
  failed = failed ||
           refused(&chunk, GEOZL_BLOSC_DAMAGED, "chunk 1: not a Blosc 1 chunk");
  FRESH();
  bytes[2] = (uint8_t)((bytes[2] & 31) | 1 << 5);
  failed = failed || refused(&chunk, GEOZL_BLOSC_UNSUPPORTED,
                             "chunk 1: LZ4 is not supported on the GPU");
  FRESH();
  bytes[24] ^= 1; // the first frame's magic number
  failed = failed ||
           refused(&chunk, GEOZL_BLOSC_DAMAGED, "chunk 1: not a Zstd frame");
  FRESH();
  chunk.size = 15;
  failed = failed || refused(&chunk, GEOZL_BLOSC_DAMAGED,
                             "chunk 1: shorter than its header");
  FRESH();
  --chunk.decodedBytes;
  failed = failed || refused(&chunk, GEOZL_BLOSC_DAMAGED,
                             "chunk 1: decodes to an unexpected size");
  FRESH();
  chunk.decodedBytes = 2 << 20;
  for (int i = 0; i < 4; ++i)
    bytes[4 + i] = bytes[8 + i] = (uint8_t)((2 << 20) >> (8 * i));
  failed = failed || refused(&chunk, GEOZL_BLOSC_UNSUPPORTED,
                             "chunk 1: a block is too large for the GPU");
  FRESH();
  chunk.destination = REFUSED_BYTES - GOLDEN_BYTES + 1;
  failed = failed || refused(&chunk, GEOZL_BLOSC_OK, "invalid chunk 1");
#undef FRESH
  if (failed)
    return complain("check_refusals", "failed");
  puts("  refusals ok");
  return 0;
}

int main(int argc, char **argv) {
  static const struct {
    const char *name;
    int type;
  } cards[] = {
#ifdef __APPLE__
      {"metal", GEOZL_GPU_DEVICE_METAL},
#endif
      {"cuda", GEOZL_GPU_DEVICE_CUDA},
      {"hip", GEOZL_GPU_DEVICE_HIP},
      {"vulkan", GEOZL_GPU_DEVICE_VULKAN},
  };
  const char *chosen = getenv("GEOZL_TEST_GPU");
  size_t card = 0;
  while (chosen != NULL && card < sizeof(cards) / sizeof(*cards) &&
         strcmp(cards[card].name, chosen) != 0)
    ++card;
  if (card == sizeof(cards) / sizeof(*cards) ||
      !geozl_gpu_available(cards[card].type)) {
    fprintf(stderr, "test_blosc: %s is not built in\n",
            chosen == NULL ? "the GPU backend" : chosen);
    return 1;
  }
  char error[512];
  gpu = geozl_gpu_create(cards[card].type, 0, THREADS, 1 << 20, 1, error,
                         sizeof(error));
  if (gpu != NULL)
    blosc =
        geozl_blosc_create(cards[card].type, 0, THREADS, error, sizeof(error));
  int failed = blosc == NULL && complain(cards[card].name, error);
  if (!failed && argc == 4) {
    const int rounds = atoi(argv[1]);
    const uint32_t most = (uint32_t)strtoul(argv[3], NULL, 10);
    random_seed(strtoul(argv[2], NULL, 10));
    failed = most == 0
                 ? complain("BYTES", "must not be 0")
                 : check_kinds(rounds, most) || check_damage(rounds, most);
  } else if (!failed) {
    failed = check_room() || check_golden() || check_refusals() ||
             check_kinds(12, 400000) || check_damage(12, 60000) ||
             check_passes() || check_tables();
  }
  geozl_blosc_destroy(blosc);
  geozl_gpu_destroy(gpu);
  puts(failed ? "test_blosc: failed" : "test_blosc: ok");
  return failed;
}
