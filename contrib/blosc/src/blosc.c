#include "geozl_blosc.h"

#include "chunk.h"
#include "launch.h"
#include "zstd_decode.h"

#include "runtime/platform.h"
#include "runtime/runtime_internal.h"
#include "runtime/staging_arena.h"

#include <stdatomic.h>
#include <stdlib.h>
#include <string.h>

// The chunks go through the GPU in passes, and a chunk may need several. A pass
// is cut in half when the card has no room for it.
#define PASS_BYTES ((uint32_t)512 << 20)
#define PASS_PIECES BLOSC_ZSTD_MAX_FRAMES
// A pass binds one run of the target, and this keeps it under 1 GB once its
// start is aligned.
#define PASS_SPAN (((size_t)1 << 30) - GEOZL_GPU_STAGING_ALIGNMENT)
// COPY_BYTES and THREADS in kernels/order.slang.
#define JOB_BYTES 16384u
#define JOB_THREADS 32u
// Whole jobs contain at least half of JOB_BYTES. A block adds at most two
// partial jobs.
#define PASS_JOBS (PASS_BYTES / (JOB_BYTES / 2) + 2 * (size_t)PASS_PIECES)
// Fewer bytes than this do not pay for another thread.
#define THREAD_BYTES ((size_t)1 << 20)

enum { COPY_BYTES, ORDER_BLOCKS };
static const char *const orderKernels[] = {"copy_bytes", "order_blocks"};

// Job in kernels/order.slang.
typedef struct {
  uint32_t source;
  uint32_t destination;
  uint32_t elements;
  uint32_t elementBytes;
  uint32_t first;
  uint32_t count;
  uint32_t bits;
  uint32_t reserved;
} Job;

typedef struct {
  Job *jobs;
  size_t count;
} JobList;

typedef struct {
  const uint8_t *data;
  BloscRange input;  // in the bytes uploaded to the GPU
  BloscRange output; // in the decoded bytes
  size_t chunk;
  int stored;
} Piece;

typedef struct {
  Piece *pieces;
  size_t pieceCount;
  uint32_t frameCount;
  size_t blockCount;
  uint32_t inputBytes;
  uint32_t decodedBytes;
  int checksums;
  JobList moves;  // stored pieces, to the decoded bytes
  JobList orders; // decoded blocks, to the target
  // The pass writes the target from low up to high.
  size_t low;
  size_t high;
} Pass;

struct GeozlBlosc {
  size_t threads;
  pthread_t *helpers;
  GeozlGpuProgram *order;
  BloscZstd *zstd;
  GeozlGpuArena staging;
  GeozlGpuMemory *input;
  GeozlGpuMemory *decoded;
  Pass pass;
  uint32_t *status;
  atomic_int busy;
};

// State for one decode call, including its next block.
typedef struct {
  const GeozlBloscChunk *chunks;
  size_t chunkCount;
  uint8_t *status;
  GeozlGpuMemory *target;
  size_t offset;
  void *stream;
  char *error;
  size_t errorCapacity;
  size_t chunk;
  uint32_t block;
  BloscChunk open;
} Call;

static int backend_of(int deviceType, GeozlGpuBackendId *backend) {
  switch (deviceType) {
  case GEOZL_GPU_DEVICE_CUDA:
    *backend = GEOZL_GPU_BACKEND_CUDA;
    break;
  case GEOZL_GPU_DEVICE_METAL:
    *backend = GEOZL_GPU_BACKEND_METAL;
    break;
  case GEOZL_GPU_DEVICE_VULKAN:
    *backend = GEOZL_GPU_BACKEND_VULKAN;
    break;
  case GEOZL_GPU_DEVICE_HIP:
    *backend = GEOZL_GPU_BACKEND_HIP;
    break;
  default:
    return 0;
  }
  return geozl_gpu_backend_available(*backend);
}

GeozlBlosc *geozl_blosc_create(int deviceType, int device, size_t threads,
                               char *error, size_t errorCapacity) {
  if (error != NULL && errorCapacity != 0)
    error[0] = '\0';
  GeozlGpuBackendId backend;
  if (!backend_of(deviceType, &backend)) {
    geozl_gpu_error(error, errorCapacity, "GPU backend is not built in");
    return NULL;
  }
  if (device < 0) {
    geozl_gpu_error(error, errorCapacity, "invalid GPU device");
    return NULL;
  }
  GeozlBlosc *blosc = calloc(1, sizeof(*blosc));
  if (blosc == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  atomic_init(&blosc->busy, 0);
  blosc->threads = threads == 0 ? 1 : threads;
  blosc->helpers = calloc(blosc->threads, sizeof(*blosc->helpers));
  blosc->pass.pieces = malloc(PASS_PIECES * sizeof(Piece));
  blosc->pass.moves.jobs = malloc(PASS_JOBS * sizeof(Job));
  blosc->pass.orders.jobs = malloc(PASS_JOBS * sizeof(Job));
  blosc->status = malloc(PASS_PIECES * sizeof(*blosc->status));
  if (blosc->helpers == NULL || blosc->pass.pieces == NULL ||
      blosc->pass.moves.jobs == NULL || blosc->pass.orders.jobs == NULL ||
      blosc->status == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    goto fail;
  }
  blosc->order = blosc_program_create(backend, device, "order", orderKernels, 2,
                                      error, errorCapacity);
  if (blosc->order == NULL)
    goto fail;
  geozl_gpu_arena_init(&blosc->staging, blosc->order);
  blosc->zstd = blosc_zstd_create(backend, device, error, errorCapacity);
  if (blosc->zstd == NULL)
    goto fail;
  return blosc;

fail:
  geozl_blosc_destroy(blosc);
  return NULL;
}

void geozl_blosc_destroy(GeozlBlosc *blosc) {
  if (blosc == NULL)
    return;
  blosc_zstd_destroy(blosc->zstd);
  geozl_gpu_memory_destroy(blosc->decoded);
  geozl_gpu_memory_destroy(blosc->input);
  geozl_gpu_arena_destroy(&blosc->staging);
  geozl_gpu_program_destroy(blosc->order);
  free(blosc->status);
  free(blosc->pass.orders.jobs);
  free(blosc->pass.moves.jobs);
  free(blosc->pass.pieces);
  free(blosc->helpers);
  free(blosc);
}

static int refuse(const Call *call, size_t chunk, int status,
                  const char *reason) {
  if (call->status == NULL)
    return geozl_gpu_error(call->error, call->errorCapacity, "chunk %zu: %s",
                           chunk, reason);
  if (call->status[chunk] == GEOZL_BLOSC_OK)
    call->status[chunk] = (uint8_t)status;
  return 0;
}

// Cuts a run of bytes into jobs, one for each group.
static void add_jobs(JobList *list, uint32_t source, uint32_t destination,
                     uint32_t bytes, uint32_t elementBytes, BloscOrder order) {
  if (order == BLOSC_ORDER_PLAIN)
    elementBytes = 1;
  const uint32_t elements = bytes / elementBytes;
  uint32_t step = JOB_BYTES / elementBytes & ~255u;
  if (step == 0)
    step = 256;
  for (uint32_t first = 0; first < elements; first += step) {
    const uint32_t left = elements - first;
    list->jobs[list->count++] = (Job){source,
                                      destination,
                                      elements,
                                      elementBytes,
                                      first,
                                      left < step ? left : step,
                                      order == BLOSC_ORDER_BITS,
                                      0};
  }
  // The shuffle does not move what is left after the last element.
  const uint32_t rest = bytes % elementBytes;
  if (rest != 0)
    list->jobs[list->count++] = (Job){source + bytes - rest,
                                      destination + bytes - rest,
                                      rest,
                                      1,
                                      0,
                                      rest,
                                      0,
                                      0};
}

static int add_pieces(Pass *pass, const BloscChunk *chunk, BloscBlock *block,
                      size_t index, const char **reason) {
  for (uint32_t i = 0; i < block->pieceCount; ++i) {
    BloscPiece found;
    const int refused = blosc_chunk_piece(chunk, block, &found, reason);
    if (refused != 0)
      return refused;
    // c-blosc stores a piece that compression would grow. Refusing larger ones
    // keeps the upload of a pass within its decoded bytes.
    if (found.bytes > block->pieceBytes) {
      *reason = "a piece is larger than its decoded size";
      return GEOZL_BLOSC_UNSUPPORTED;
    }
    const Piece piece = {chunk->data + found.offset,
                         {pass->inputBytes, found.bytes},
                         {pass->decodedBytes, block->pieceBytes},
                         index,
                         found.stored};
    if (piece.stored) {
      add_jobs(&pass->moves, piece.input.offset, piece.output.offset,
               piece.input.bytes, 1, BLOSC_ORDER_PLAIN);
    } else {
      ++pass->frameCount;
      pass->checksums |= blosc_zstd_may_have_checksum(piece.data, found.bytes);
    }
    pass->pieces[pass->pieceCount++] = piece;
    pass->inputBytes += found.bytes;
    pass->decodedBytes += block->pieceBytes;
  }
  return 0;
}

enum { PASS_FULL = -1 };

// Adds the next block of the open chunk. Returns 0, PASS_FULL or why the chunk
// is refused.
static int add_block(Pass *pass, const Call *call, size_t maxBlocks,
                     const char **reason) {
  BloscBlock block;
  int refused = blosc_chunk_block(&call->open, call->block, &block, reason);
  if (refused != 0)
    return refused;
  if (block.pieceBytes > BLOSC_ZSTD_MAX_CONTENT) {
    *reason = "a block is too large for the GPU";
    return GEOZL_BLOSC_UNSUPPORTED;
  }
  const size_t start = call->chunks[call->chunk].destination + block.offset;
  const size_t end = start + block.bytes;
  const size_t low = start < pass->low ? start : pass->low;
  const size_t high = end > pass->high ? end : pass->high;
  if (pass->blockCount != 0 &&
      (pass->blockCount == maxBlocks ||
       block.pieceCount > PASS_PIECES - pass->pieceCount ||
       block.bytes > PASS_BYTES - pass->decodedBytes || high - low > PASS_SPAN))
    return PASS_FULL;
  const Pass before = *pass;
  refused = add_pieces(pass, &call->open, &block, call->chunk, reason);
  if (refused != 0) {
    *pass = before;
    return refused;
  }
  add_jobs(&pass->orders, before.decodedBytes, (uint32_t)start, block.bytes,
           call->open.elementBytes, block.order);
  pass->low = low;
  pass->high = high;
  ++pass->blockCount;
  return 0;
}

// Fills a pass with the next blocks and advances the call past them. Returns
// nonzero if a refusal stops the call.
static int plan_pass(Pass *pass, Call *call, size_t maxBlocks) {
  *pass = (Pass){.pieces = pass->pieces,
                 .moves.jobs = pass->moves.jobs,
                 .orders.jobs = pass->orders.jobs,
                 .low = SIZE_MAX};
  for (; call->chunk < call->chunkCount; ++call->chunk, call->block = 0) {
    const GeozlBloscChunk *chunk = &call->chunks[call->chunk];
    // An earlier pass may have refused a block of this chunk.
    if (call->status != NULL && call->status[call->chunk] != GEOZL_BLOSC_OK)
      continue;
    const char *reason = NULL;
    int refused = 0;
    if (call->block == 0)
      refused = blosc_chunk_open(&call->open, chunk->data, chunk->size,
                                 chunk->decodedBytes, &reason);
    while (refused == 0 && call->block < call->open.blockCount) {
      refused = add_block(pass, call, maxBlocks, &reason);
      if (refused == PASS_FULL)
        return 0;
      ++call->block;
    }
    if (refused != 0 && refuse(call, call->chunk, refused, reason))
      return 1;
  }
  return 0;
}

typedef struct {
  const Pass *pass;
  uint8_t *host;
  atomic_size_t next;
} Gather;

static void *gather_pieces(void *opaque) {
  Gather *gather = opaque;
  for (;;) {
    const size_t i = atomic_fetch_add(&gather->next, 1);
    if (i >= gather->pass->pieceCount)
      return NULL;
    const Piece *piece = &gather->pass->pieces[i];
    memcpy(gather->host + piece->input.offset, piece->data, piece->input.bytes);
  }
}

static void gather_input(GeozlBlosc *blosc, uint8_t *host) {
  Gather gather = {.pass = &blosc->pass, .host = host};
  atomic_init(&gather.next, 0);
  size_t helpers = blosc->pass.inputBytes / THREAD_BYTES;
  if (helpers > blosc->threads - 1)
    helpers = blosc->threads - 1;
  size_t started = 0;
  while (started < helpers && pthread_create(&blosc->helpers[started], NULL,
                                             gather_pieces, &gather) == 0)
    ++started;
  gather_pieces(&gather);
  for (size_t i = 0; i < started; ++i)
    pthread_join(blosc->helpers[i], NULL);
}

// Offsets of the sections of an upload.
typedef struct {
  uint32_t bytes; // the pieces and their padding
  size_t frames;
  size_t contents;
  size_t moves;
  size_t orders;
  size_t total;
} Upload;

static size_t align_up(size_t value) {
  const size_t mask = GEOZL_GPU_STAGING_ALIGNMENT - 1;
  return (value + mask) & ~mask;
}

static Upload upload_layout(const Pass *pass) {
  Upload upload = {.bytes = (pass->inputBytes + BLOSC_ZSTD_PADDING + 3) & ~3u};
  const size_t ranges = pass->frameCount * sizeof(BloscRange);
  upload.frames = align_up(upload.bytes);
  upload.contents = align_up(upload.frames + ranges);
  upload.moves = align_up(upload.contents + ranges);
  upload.orders = align_up(upload.moves + pass->moves.count * sizeof(Job));
  upload.total = upload.orders + pass->orders.count * sizeof(Job);
  return upload;
}

static void write_upload(GeozlBlosc *blosc, const Upload *upload, size_t base,
                         uint8_t *host) {
  const Pass *pass = &blosc->pass;
  gather_input(blosc, host);
  memset(host + pass->inputBytes, 0, upload->bytes - pass->inputBytes);
  BloscRange *frames = (BloscRange *)(host + upload->frames);
  BloscRange *contents = (BloscRange *)(host + upload->contents);
  for (size_t i = 0, frame = 0; i < pass->pieceCount; ++i) {
    if (pass->pieces[i].stored)
      continue;
    frames[frame] = pass->pieces[i].input;
    contents[frame++] = pass->pieces[i].output;
  }
  memcpy(host + upload->moves, pass->moves.jobs,
         pass->moves.count * sizeof(Job));
  // Order jobs still use target-relative destinations. Subtract the binding
  // base before uploading them.
  Job *orders = (Job *)(host + upload->orders);
  for (size_t i = 0; i < pass->orders.count; ++i) {
    orders[i] = pass->orders.jobs[i];
    orders[i].destination -= (uint32_t)base;
  }
}

static void launch_order(GeozlBlosc *blosc, BloscQueue *queue, unsigned kernel,
                         size_t groups, GeozlGpuBuffer from,
                         GeozlGpuBuffer jobs, GeozlGpuBuffer to) {
  if (groups == 0)
    return;
  const GeozlGpuBuffer buffers[] = {from, jobs, to};
  blosc_queue_launch(queue, blosc->order, buffers, 3,
                     (GeozlGpuDispatch){.kernel = kernel,
                                        .groupsX = (unsigned)groups,
                                        .groupsY = 1,
                                        .threads = JOB_THREADS});
}

// Returns nonzero when a frame that was not decoded stops the call.
static int read_status(const GeozlBlosc *blosc, const Call *call) {
  const Pass *pass = &blosc->pass;
  for (size_t i = 0, frame = 0; i < pass->pieceCount; ++i) {
    if (pass->pieces[i].stored)
      continue;
    const uint32_t status = blosc->status[frame++];
    if (status == 0)
      continue;
    int unsupported;
    const char *reason = blosc_zstd_reason(status, &unsupported);
    if (refuse(call, pass->pieces[i].chunk,
               unsupported ? GEOZL_BLOSC_UNSUPPORTED : GEOZL_BLOSC_DAMAGED,
               reason))
      return 1;
  }
  return 0;
}

static BloscResult run_pass(GeozlBlosc *blosc, const Call *call) {
  const Pass *pass = &blosc->pass;
  const Upload upload = upload_layout(pass);
  const size_t decoded = ((size_t)pass->decodedBytes + 3) & ~(size_t)3;
  // Backends bind the target at an aligned offset, so the jobs count from
  // there.
  const size_t bound =
      (call->offset + pass->low) & ~(size_t)(GEOZL_GPU_STAGING_ALIGNMENT - 1);
  geozl_gpu_arena_reset(&blosc->staging);
  uint8_t *host = geozl_gpu_arena_alloc(&blosc->staging, upload.total);
  Job *all = geozl_gpu_arena_alloc(&blosc->staging, sizeof(*all));
  if (host == NULL || all == NULL) {
    geozl_gpu_error(call->error, call->errorCapacity, "%s",
                    geozl_gpu_arena_error(&blosc->staging));
    return BLOSC_NO_ROOM;
  }
  if (blosc_memory_reserve(blosc->order, &blosc->input, upload.total,
                           call->error, call->errorCapacity) != BLOSC_DONE ||
      blosc_memory_reserve(blosc->order, &blosc->decoded, decoded, call->error,
                           call->errorCapacity) != BLOSC_DONE)
    return BLOSC_NO_ROOM;
  write_upload(blosc, &upload, bound - call->offset, host);
  *all = (Job){.elements = (uint32_t)upload.total, .elementBytes = 1};

  BloscQueue queue = {.stream = call->stream,
                      .error = call->error,
                      .errorCapacity = call->errorCapacity};
  launch_order(blosc, &queue, COPY_BYTES,
               (upload.total + JOB_BYTES - 1) / JOB_BYTES,
               geozl_gpu_arena_input(&blosc->staging, host, upload.total, 1),
               geozl_gpu_arena_input(&blosc->staging, all, 1, sizeof(*all)),
               blosc_buffer(blosc->input, 0, upload.total, 1));
  if (pass->frameCount != 0) {
    const BloscZstdInput input = {.memory = blosc->input,
                                  .bytes = upload.bytes,
                                  .frames = upload.frames,
                                  .contents = upload.contents,
                                  .frameCount = pass->frameCount,
                                  .checksums = pass->checksums};
    const BloscResult result = blosc_zstd_decode(
        blosc->zstd, &input, blosc->decoded, decoded, &queue, blosc->status);
    if (result != BLOSC_DONE)
      return result;
    if (read_status(blosc, call))
      return BLOSC_FAILED;
  }
  const GeozlGpuBuffer output = blosc_buffer(blosc->decoded, 0, decoded, 1);
  launch_order(blosc, &queue, ORDER_BLOCKS, pass->moves.count,
               blosc_buffer(blosc->input, 0, upload.bytes, 1),
               blosc_buffer(blosc->input, upload.moves,
                            pass->moves.count * sizeof(Job), sizeof(Job)),
               output);
  launch_order(
      blosc, &queue, ORDER_BLOCKS, pass->orders.count, output,
      blosc_buffer(blosc->input, upload.orders,
                   pass->orders.count * sizeof(Job), sizeof(Job)),
      blosc_buffer(call->target, bound, call->offset + pass->high - bound, 1));
  return blosc_queue_finish(&queue);
}

static void free_scratch(GeozlBlosc *blosc) {
  geozl_gpu_memory_destroy(blosc->input);
  geozl_gpu_memory_destroy(blosc->decoded);
  blosc->input = NULL;
  blosc->decoded = NULL;
  blosc_zstd_trim(blosc->zstd);
}

static int decode(GeozlBlosc *blosc, Call *call) {
  size_t maxBlocks = SIZE_MAX;
  int freed = 0;
  while (call->chunk < call->chunkCount) {
    const Call before = *call;
    if (plan_pass(&blosc->pass, call, maxBlocks))
      return 1;
    const size_t blocks = blosc->pass.blockCount;
    if (blocks == 0)
      return 0;
    const BloscResult result = run_pass(blosc, call);
    if (result == BLOSC_FAILED ||
        (result == BLOSC_NO_ROOM && blocks == 1 && freed))
      return 1;
    freed = result == BLOSC_NO_ROOM;
    if (freed) {
      // Cached scratch can leave too little room for a retry.
      free_scratch(blosc);
      maxBlocks = (blocks + 1) / 2;
      *call = before;
    }
  }
  return 0;
}

int geozl_blosc_decode(GeozlBlosc *blosc, const GeozlBloscChunk chunks[],
                       size_t chunkCount, const GeozlGpuTarget *target,
                       uint8_t status[], char *error, size_t errorCapacity) {
  if (error != NULL && errorCapacity != 0)
    error[0] = '\0';
  if (blosc == NULL || (chunks == NULL && chunkCount != 0) || target == NULL ||
      target->memory == NULL || target->bytes == 0 ||
      target->bytes > SIZE_MAX - target->offset)
    return geozl_gpu_error(error, errorCapacity, "invalid Blosc decode input");
  for (size_t i = 0; i < chunkCount; ++i) {
    if (chunks[i].data == NULL || chunks[i].decodedBytes == 0 ||
        chunks[i].decodedBytes > target->bytes ||
        chunks[i].destination > target->bytes - chunks[i].decodedBytes)
      return geozl_gpu_error(error, errorCapacity, "invalid chunk %zu", i);
  }
  if (atomic_exchange(&blosc->busy, 1) != 0)
    return geozl_gpu_error(error, errorCapacity,
                           "Blosc decoder is serving another call");
  Call call = {.chunks = chunks,
               .chunkCount = chunkCount,
               .status = status,
               .offset = target->offset,
               .stream = target->stream,
               .error = error,
               .errorCapacity = errorCapacity};
  if (status != NULL)
    memset(status, GEOZL_BLOSC_OK, chunkCount);
  call.target = geozl_gpu_memory_wrap(blosc->order, target->memory,
                                      target->offset + target->bytes, error,
                                      errorCapacity);
  const int failed = call.target == NULL || decode(blosc, &call);
  geozl_gpu_memory_destroy(call.target);
  atomic_store(&blosc->busy, 0);
  if (!failed && error != NULL && errorCapacity != 0)
    error[0] = '\0';
  return failed;
}
