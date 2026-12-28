#include "zstd_decode.h"

#include <stdbool.h>

#include "../kernels/status.h"

#include "runtime/runtime_internal.h"

#include <stdlib.h>
#include <string.h>

#define LANES 32u
// A lookback has one value for every four items, as if the subgroups were that
// narrow.
#define LOOKBACK_ITEMS 4u
#define MAX_GROUPS 65535u
// Large launches use rows of this many groups. Unused groups in the last row
// exit without work.
#define ROW_GROUPS 32768u
// A multiple of every element size and of the offsets the backends accept.
#define PLACE_ALIGNMENT ((size_t)1280)
#define MAX_MEMORY ((size_t)1 << 30)

// List each Microsoft kernel buffer and its element size. The final entries
// alias buffers selected by individual launches.
#define BUFFERS(X)                                                             \
  X(CompressedData, 1)                                                         \
  X(FramesRefs, 8)                                                             \
  X(UnCompressedFramesRefs, 8)                                                 \
  X(UnCompressedFramesData, 1)                                                 \
  X(FseProbsDefault, 2)                                                        \
  X(Consts, 4)                                                                 \
                                                                               \
  X(Counters, 88)                                                              \
  X(FrameStatus, 4)                                                            \
  X(FrameInfo, 4)                                                              \
  X(PerFrameSeqStreamMinIdx, 4)                                                \
  X(PerFrameBlockCountRAW, 4)                                                  \
  X(PerFrameBlockCountRLE, 4)                                                  \
  X(PerFrameBlockCountCMP, 4)                                                  \
  X(PerFrameBlockCountAll, 4)                                                  \
  X(PerFrameBlockCountRAWLookback, 4)                                          \
  X(PerFrameBlockCountRLELookback, 4)                                          \
  X(PerFrameBlockCountCMPLookback, 4)                                          \
  X(PerFrameBlockCountAllLookback, 4)                                          \
                                                                               \
  X(RawBlockSizePrefix, 4)                                                     \
  X(BlocksRAWRefs, 8)                                                          \
  X(GlobalBlockIndexPerRawBlock, 4)                                            \
  X(RleBlockSizePrefix, 4)                                                     \
  X(BlocksRLERefs, 8)                                                          \
  X(GlobalBlockIndexPerRleBlock, 4)                                            \
  X(BlockSizePrefix, 4)                                                        \
  X(BlockDestOffs, 4)                                                          \
  X(BlocksCMPRefs, 8)                                                          \
  X(GlobalBlockIndexPerCmpBlock, 4)                                            \
  X(CompressedBlocks, 16)                                                      \
  X(HufRefs, 8)                                                                \
  X(SeqStreamToRef, 8)                                                         \
  X(SeqStreamToLLenFseId, 4)                                                   \
  X(SeqStreamToOffsFseId, 4)                                                   \
  X(SeqStreamToMLenFseId, 4)                                                   \
  X(SeqStreamToBlockId, 4)                                                     \
  X(PerSeqStreamSeqStart, 4)                                                   \
  X(PerSeqStreamFinalOffset1, 4)                                               \
  X(PerSeqStreamFinalOffset2, 4)                                               \
  X(PerSeqStreamFinalOffset3, 4)                                               \
  X(HufWIdToHufLitId, 4)                                                       \
  X(HufLitIdToLitStreamId, 4)                                                  \
  X(LitGroupEndPerHuffmanTable, 4)                                             \
  X(DecompressedHuffmanWeightCount, 1)                                         \
  X(DecompressedHuffmanWeights, 1)                                             \
  X(LitRefs, 20)                                                               \
  X(FseProbs, 2)                                                               \
  X(FseInfos, 4)                                                               \
  X(FseElems, 4)                                                               \
  X(RawBlockSizePrefixLookback, 4)                                             \
  X(RleBlockSizePrefixLookback, 4)                                             \
  X(BlockSizePrefixLookback, 4)                                                \
  X(SeqCountPrefixLookback, 4)                                                 \
  X(BlockSeqCountPrefixLookback, 4)                                            \
  X(LitStreamCountPrefixLookback, 4)                                           \
  X(HufLitCompactionLookback, 4)                                               \
  X(LitGroupEndPerHuffmanTableLookback, 4)                                     \
  X(PerSeqStreamFinalOffset1Lookback, 4)                                       \
  X(PerSeqStreamFinalOffset2Lookback, 4)                                       \
  X(PerSeqStreamFinalOffset3Lookback, 4)                                       \
  X(FseIndexLookbackLLen, 4)                                                   \
  X(FseIndexLookbackOffs, 4)                                                   \
  X(FseIndexLookbackMLen, 4)                                                   \
                                                                               \
  X(DecompressedLiterals, 1)                                                   \
  X(DecompressedSequenceLLen, 4)                                               \
  X(DecompressedSequenceMLen, 4)                                               \
  X(DecompressedSequenceOffs, 4)                                               \
                                                                               \
  X(Dest, 4)                                                                   \
  X(InCountsOutPrefix, 4)                                                      \
  X(InCountsOutPrefixLookback, 4)                                              \
  X(FseIds, 4)                                                                 \
  X(FseIndexLookback, 4)                                                       \
  X(BlockSizePrefixTyped, 4)                                                   \
  X(BlocksRefsTyped, 8)                                                        \
  X(GlobalBlockIndexTyped, 4)

enum {
#define X(name, bytes) name,
  BUFFERS(X)
#undef X
      BUFFER_COUNT
};

static const uint8_t elementBytes[] = {
#define X(name, bytes) bytes,
    BUFFERS(X)
#undef X
};

// ParseCompressedBlocks binds the most.
#define KERNEL_BUFFERS 26

_Static_assert(KERNEL_BUFFERS <= GEOZL_GPU_MAX_BUFFERS,
               "a launch can bind the buffers of every kernel");

typedef struct {
  const char *name;
  uint16_t threads;
  uint8_t bufferCount;
  uint8_t buffers[KERNEL_BUFFERS];
} Kernel;

#include "kernels.h"

// zstdgpu_Counters in zstdgpu_structs.h.
typedef struct {
  uint32_t weightTables;
  uint32_t literalLengthTables;
  uint32_t offsetTables;
  uint32_t matchLengthTables;
  uint32_t literalGroups;
  uint32_t rawWeights;
  uint32_t sequences;
  uint32_t literalBytes;
  uint32_t sequenceStreams;
  uint32_t literalStreams;
  uint32_t trees;
  uint32_t rawLiterals;
  uint32_t rleLiterals;
  uint32_t rawBlocks;
  uint32_t rleBlocks;
  uint32_t compressedBlocks;
  uint32_t rawBytes;
  uint32_t rleBytes;
  uint32_t frames;
  uint32_t reserved[3];
} BlockCounters;

_Static_assert(sizeof(BlockCounters) == 88, "Counters has 88 bytes");

// Each stage uses one allocation. Earlier counts size the later stages.
enum { STAGE_FRAMES, STAGE_BLOCKS, STAGE_STREAMS, STAGES };
enum { MEMORY_INPUT = STAGES, MEMORY_OUTPUT, MEMORY_HOST, MEMORIES };

typedef struct {
  int memory;
  size_t offset;
  size_t bytes;
  size_t elementBytes;
} Place;

struct BloscZstd {
  GeozlGpuProgram *programs[KERNEL_COUNT];
  // The variants of two kernels that suit the card.
  int sequences;
  int execute;
  uint32_t streamsPerGroup;
  uint32_t literalsPerGroup;
  // The default FSE tables, and then the constants of every launch.
  GeozlGpuStaging *staging;
  GeozlGpuMemory *memories[MEMORIES];
  size_t used[STAGES];
  Place places[BUFFER_COUNT];
  // Host copy of the GPU counters and frame statuses.
  uint8_t *head;
  BloscQueue *queue; // of the current call
};

// Literal lengths, offsets and match lengths, from section 3.1.1.3.2.2 of
// RFC 8878.
static const int16_t defaultTables[] = {
    4, 3, 2, 2, 2, 2, 2,  2,  2,  2,  2,  2,  2,  1,  1,  1,  2,  2,
    2, 2, 2, 2, 2, 2, 2,  3,  2,  1,  1,  1,  1,  1,  -1, -1, -1, -1,

    1, 1, 1, 1, 1, 1, 2,  2,  2,  1,  1,  1,  1,  1,  1,  1,  1,  1,
    1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1,

    1, 4, 3, 2, 2, 2, 2,  2,  2,  1,  1,  1,  1,  1,  1,  1,  1,  1,
    1, 1, 1, 1, 1, 1, 1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,
    1, 1, 1, 1, 1, 1, 1,  1,  1,  1,  -1, -1, -1, -1, -1, -1, -1};

_Static_assert(sizeof(defaultTables) <= GEOZL_GPU_STAGING_ALIGNMENT,
               "the default tables fit in one slot");

static uint32_t divide_up(uint32_t value, uint32_t by) {
  return value / by + (value % by != 0);
}

void blosc_zstd_trim(BloscZstd *zstd) {
  for (size_t i = 0; i < STAGES; ++i) {
    geozl_gpu_memory_destroy(zstd->memories[i]);
    zstd->memories[i] = NULL;
  }
}

void blosc_zstd_destroy(BloscZstd *zstd) {
  if (zstd == NULL)
    return;
  blosc_zstd_trim(zstd);
  geozl_gpu_staging_destroy(zstd->staging);
  for (size_t i = 0; i < KERNEL_COUNT; ++i)
    geozl_gpu_program_destroy(zstd->programs[i]);
  free(zstd->head);
  free(zstd);
}

// Two of Microsoft's kernels have variants with the same output and different
// speed on each card. CUDA uses one stream per group because lanes that leave a
// loop at different turns cannot synchronize inside it.
static void choose_variants(BloscZstd *zstd, GeozlGpuBackendId backend,
                            const char *device) {
  const int cuda = backend == GEOZL_GPU_BACKEND_CUDA;
  const int amd = backend == GEOZL_GPU_BACKEND_HIP ||
                  strstr(device, "AMD") != NULL ||
                  strstr(device, "Radeon") != NULL;
  const int nvidia = cuda || strstr(device, "NVIDIA") != NULL;
  zstd->sequences = cuda  ? DecompressSequences_SingleStream_LdsFseCache32
                    : amd ? DecompressSequences_SingleStream_ScalarFseLoad32
                          : DecompressSequences_MultiStream_4_LdsOutCache_32;
  zstd->streamsPerGroup = cuda || amd ? 1 : 32;
  zstd->literalsPerGroup = amd ? 16 : 32;
  zstd->execute = nvidia || amd ? ExecuteSequences64 : ExecuteSequences32;
}

BloscZstd *blosc_zstd_create(GeozlGpuBackendId backend, int device, char *error,
                             size_t errorCapacity) {
  BloscZstd *zstd = calloc(1, sizeof(*zstd));
  if (zstd != NULL)
    zstd->head =
        malloc(PLACE_ALIGNMENT + BLOSC_ZSTD_MAX_FRAMES * sizeof(uint32_t));
  if (zstd == NULL || zstd->head == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    blosc_zstd_destroy(zstd);
    return NULL;
  }
  for (int k = 0; k < KERNEL_COUNT; ++k) {
    if (k == FIRST_VARIANT)
      choose_variants(zstd, backend,
                      geozl_gpu_program_device(zstd->programs[0]));
    if (k >= FIRST_VARIANT && k != zstd->sequences && k != zstd->execute)
      continue;
    const char *name = kernels[k].name;
    zstd->programs[k] = blosc_program_create(backend, device, name, &name, 1,
                                             error, errorCapacity);
    if (zstd->programs[k] == NULL)
      goto fail;
  }
  zstd->staging = geozl_gpu_staging_create(zstd->programs[0],
                                           (BLOSC_QUEUE_LAUNCHES + 2) *
                                               GEOZL_GPU_STAGING_ALIGNMENT,
                                           error, errorCapacity);
  if (zstd->staging == NULL)
    goto fail;
  memcpy(geozl_gpu_staging_data(zstd->staging), defaultTables,
         sizeof(defaultTables));
  return zstd;

fail:
  blosc_zstd_destroy(zstd);
  return NULL;
}

static void place_at(BloscZstd *zstd, int buffer, int memory, size_t offset,
                     size_t bytes) {
  zstd->places[buffer] = (Place){memory, offset, bytes, elementBytes[buffer]};
}

// Assigns a buffer the next free range in its stage. Even an empty buffer needs
// a range because every kernel binds all its buffers.
static void place(BloscZstd *zstd, int stage, int buffer, size_t count) {
  const size_t bytes =
      ((count == 0 ? 1 : count) * elementBytes[buffer] + 3) & ~(size_t)3;
  place_at(zstd, buffer, stage, zstd->used[stage], bytes);
  zstd->used[stage] +=
      (bytes + PLACE_ALIGNMENT - 1) / PLACE_ALIGNMENT * PLACE_ALIGNMENT;
}

static void place_range(BloscZstd *zstd, int stage, int first, int last,
                        size_t count) {
  for (int buffer = first; buffer <= last; ++buffer)
    place(zstd, stage, buffer, count);
}

static BloscResult reserve(BloscZstd *zstd, int stage) {
  BloscQueue *queue = zstd->queue;
  if (zstd->used[stage] > MAX_MEMORY) {
    geozl_gpu_error(queue->error, queue->errorCapacity,
                    "the Zstd tables need too much GPU memory");
    return BLOSC_NO_ROOM;
  }
  return blosc_memory_reserve(zstd->programs[0], &zstd->memories[stage],
                              zstd->used[stage], queue->error,
                              queue->errorCapacity);
}

static void launch(BloscZstd *zstd, int kernel, uint32_t groups,
                   const uint32_t consts[], size_t constCount) {
  if (zstd->queue->result != BLOSC_DONE || groups == 0)
    return;
  uint8_t *host = geozl_gpu_staging_data(zstd->staging);
  if (constCount != 0) {
    // The queue counts at most BLOSC_QUEUE_LAUNCHES, and the tables come first.
    const size_t slot = (zstd->queue->count + 1) * GEOZL_GPU_STAGING_ALIGNMENT;
    memcpy(host + slot, consts, constCount * sizeof(*consts));
    place_at(zstd, Consts, MEMORY_HOST, slot, constCount * sizeof(*consts));
  }
  const Kernel *wanted = &kernels[kernel];
  GeozlGpuBuffer buffers[GEOZL_GPU_MAX_BUFFERS];
  for (size_t i = 0; i < wanted->bufferCount; ++i) {
    const Place *at = &zstd->places[wanted->buffers[i]];
    buffers[i] = at->memory == MEMORY_HOST
                     ? (GeozlGpuBuffer){.host = host + at->offset,
                                        .bytes = at->bytes,
                                        .elementBytes = at->elementBytes,
                                        .flags = GEOZL_GPU_COPY_IN,
                                        .alias = -1,
                                        .staging = zstd->staging}
                     : blosc_buffer(zstd->memories[at->memory], at->offset,
                                    at->bytes, at->elementBytes);
  }
  const int rows = groups > MAX_GROUPS;
  blosc_queue_launch(
      zstd->queue, zstd->programs[kernel], buffers, wanted->bufferCount,
      (GeozlGpuDispatch){.groupsX = rows ? ROW_GROUPS : groups,
                         .groupsY = rows ? divide_up(groups, ROW_GROUPS) : 1,
                         .threads = wanted->threads});
}

// These kernels take a starting group index, an item count and up to two extra
// values. The starting index is always 0 here.
static void launch_items(BloscZstd *zstd, int kernel, uint32_t items,
                         uint32_t itemsPerGroup, size_t extraCount,
                         uint32_t extra, uint32_t extra2) {
  const uint32_t consts[] = {0, items, extra, extra2};
  launch(zstd, kernel, divide_up(items, itemsPerGroup), consts, 2 + extraCount);
}

// Fills the buffers from first to last, which are neighbours.
static void fill(BloscZstd *zstd, int first, int last, uint32_t value) {
  const Place *begin = &zstd->places[first], *end = &zstd->places[last];
  const size_t bytes = end->offset + end->bytes - begin->offset;
  place_at(zstd, Dest, begin->memory, begin->offset, bytes);
  launch_items(zstd, Memset, (uint32_t)(bytes / 4), 64, 1, value, 0);
}

// Computes prefix sums over a buffer of counts.
static void add_up(BloscZstd *zstd, int kernel, int counts, int lookback,
                   uint32_t count, uint32_t inclusive) {
  zstd->places[InCountsOutPrefix] = zstd->places[counts];
  zstd->places[InCountsOutPrefixLookback] = zstd->places[lookback];
  launch_items(zstd, kernel, count, LANES, 1, inclusive, 0);
}

// Waits for queued work and downloads the first bytes of the frame stage.
static BloscResult bring_back(BloscZstd *zstd, size_t bytes) {
  const BloscResult result = blosc_queue_finish(zstd->queue);
  if (result != BLOSC_DONE)
    return result;
  return geozl_gpu_memory_download(zstd->memories[STAGE_FRAMES], 0, zstd->head,
                                   bytes, zstd->queue->error,
                                   zstd->queue->errorCapacity) != 0
             ? BLOSC_FAILED
             : BLOSC_DONE;
}

static BloscResult bring_counts(BloscZstd *zstd, BlockCounters *counts) {
  const BloscResult result = bring_back(zstd, sizeof(*counts));
  if (result == BLOSC_DONE)
    memcpy(counts, zstd->head, sizeof(*counts));
  return result;
}

static BloscResult bring_status(BloscZstd *zstd, uint32_t frames,
                                uint32_t status[]) {
  const size_t offset = zstd->places[FrameStatus].offset;
  const BloscResult result =
      bring_back(zstd, offset + frames * sizeof(*status));
  if (result == BLOSC_DONE)
    memcpy(status, zstd->head + offset, frames * sizeof(*status));
  return result;
}

// CheckFrames bounds each frame's counts by its output size, so a larger total
// is a fault of the kernels.
static BloscResult miscounted(BloscZstd *zstd) {
  geozl_gpu_error(zstd->queue->error, zstd->queue->errorCapacity,
                  "the GPU counted more than the frames can hold");
  return BLOSC_FAILED;
}

static BloscResult count_blocks(BloscZstd *zstd, const BloscZstdInput *input,
                                size_t outputBytes, BlockCounters *counts) {
  const uint32_t frames = input->frameCount;
  const uint32_t groups = divide_up(frames, LANES);
  zstd->used[STAGE_FRAMES] = 0;
  place(zstd, STAGE_FRAMES, Counters, 1);
  place_range(zstd, STAGE_FRAMES, FrameStatus, PerFrameBlockCountAll, frames);
  place_range(zstd, STAGE_FRAMES, PerFrameBlockCountRAWLookback,
              PerFrameBlockCountAllLookback, divide_up(frames, LOOKBACK_ITEMS));
  // The kernels bind these already, but only use them in the next stage.
  place_range(zstd, STAGE_FRAMES, RawBlockSizePrefix, FseIndexLookbackMLen, 1);
  BloscResult result = reserve(zstd, STAGE_FRAMES);
  if (result != BLOSC_DONE)
    return result;

  launch(zstd, InitResources, 1, (uint32_t[]){0}, 1);
  fill(zstd, PerFrameSeqStreamMinIdx, PerFrameSeqStreamMinIdx, UINT32_MAX);
  fill(zstd, PerFrameBlockCountRAWLookback, PerFrameBlockCountAllLookback, 0);
  launch(zstd, CheckFrames, groups, &frames, 1);
  launch(zstd, ParseFrames, groups, (uint32_t[]){frames, input->bytes, 1}, 3);
  for (int i = 0; i < 4; ++i)
    add_up(zstd, PrefixSum, PerFrameBlockCountRAW + i,
           PerFrameBlockCountRAWLookback + i, frames, 0);
  result = bring_counts(zstd, counts);
  if (result != BLOSC_DONE)
    return result;
  const uint64_t blocks = (uint64_t)counts->rawBlocks + counts->rleBlocks +
                          counts->compressedBlocks;
  if (blocks > (uint64_t)frames * 16 + outputBytes / 512 ||
      counts->rawBytes > outputBytes || counts->rleBytes > outputBytes)
    return miscounted(zstd);
  return BLOSC_DONE;
}

// Reads the header, the trees and the tables of every block, and counts the
// literals and the sequences.
static BloscResult read_blocks(BloscZstd *zstd, const BloscZstdInput *input,
                               size_t outputBytes, const BlockCounters *blocks,
                               BlockCounters *streams) {
  const uint32_t frames = input->frameCount;
  const uint32_t raw = blocks->rawBlocks, rle = blocks->rleBlocks;
  const uint32_t compressed = blocks->compressedBlocks;
  const uint32_t all = raw + rle + compressed;
  // Every block may bring a tree and three tables. The defaults come on top.
  const size_t tables = (size_t)compressed * 4 + 3;
  zstd->used[STAGE_BLOCKS] = 0;
  place_range(zstd, STAGE_BLOCKS, RawBlockSizePrefix,
              GlobalBlockIndexPerRawBlock, raw);
  place_range(zstd, STAGE_BLOCKS, RleBlockSizePrefix,
              GlobalBlockIndexPerRleBlock, rle);
  place_range(zstd, STAGE_BLOCKS, BlockSizePrefix, BlockDestOffs, all);
  place_range(zstd, STAGE_BLOCKS, BlocksCMPRefs, DecompressedHuffmanWeightCount,
              compressed);
  place(zstd, STAGE_BLOCKS, DecompressedHuffmanWeights,
        (size_t)compressed * 256);
  place(zstd, STAGE_BLOCKS, LitRefs, (size_t)compressed * 4);
  place(zstd, STAGE_BLOCKS, FseProbs, tables * 64);
  place(zstd, STAGE_BLOCKS, FseInfos, 256 + tables);
  place(zstd, STAGE_BLOCKS, FseElems,
        256 + (size_t)compressed * (128 + 1280) + 1280);
  place(zstd, STAGE_BLOCKS, RawBlockSizePrefixLookback,
        divide_up(raw, LOOKBACK_ITEMS));
  place(zstd, STAGE_BLOCKS, RleBlockSizePrefixLookback,
        divide_up(rle, LOOKBACK_ITEMS));
  place(zstd, STAGE_BLOCKS, BlockSizePrefixLookback,
        divide_up(all, LOOKBACK_ITEMS));
  place_range(zstd, STAGE_BLOCKS, SeqCountPrefixLookback, FseIndexLookbackMLen,
              divide_up(compressed, LOOKBACK_ITEMS));
  BloscResult result = reserve(zstd, STAGE_BLOCKS);
  if (result != BLOSC_DONE)
    return result;

  launch(zstd, InitResources, 2, (uint32_t[]){1}, 1);
  fill(zstd, RawBlockSizePrefixLookback, FseIndexLookbackMLen, 0);
  fill(zstd, HufWIdToHufLitId, HufWIdToHufLitId, UINT32_MAX);
  launch(zstd, ParseFrames, divide_up(frames, LANES),
         (uint32_t[]){frames, input->bytes, 0}, 3);
  launch_items(zstd, ParseCompressedBlocks, compressed, LANES, 2, input->bytes,
               frames);
  add_up(zstd, PrefixSum, RawBlockSizePrefix, RawBlockSizePrefixLookback, raw,
         0);
  add_up(zstd, PrefixSum, RleBlockSizePrefix, RleBlockSizePrefixLookback, rle,
         0);
  result = bring_counts(zstd, streams);
  if (result != BLOSC_DONE)
    return result;
  if (streams->literalBytes > outputBytes ||
      streams->sequences > outputBytes / 3)
    return miscounted(zstd);
  return BLOSC_DONE;
}

static BloscResult write_output(BloscZstd *zstd, const BloscZstdInput *input,
                                const BlockCounters *blocks,
                                const BlockCounters *streams) {
  const uint32_t frames = input->frameCount;
  const uint32_t all =
      blocks->rawBlocks + blocks->rleBlocks + blocks->compressedBlocks;
  zstd->used[STAGE_STREAMS] = 0;
  place(zstd, STAGE_STREAMS, DecompressedLiterals,
        ((size_t)streams->literalBytes + 7) & ~(size_t)3);
  place_range(zstd, STAGE_STREAMS, DecompressedSequenceLLen,
              DecompressedSequenceOffs, streams->sequences);
  const BloscResult result = reserve(zstd, STAGE_STREAMS);
  if (result != BLOSC_DONE)
    return result;

  for (int i = 0; i < 3; ++i) {
    zstd->places[FseIds] = zstd->places[SeqStreamToLLenFseId + i];
    zstd->places[FseIndexLookback] = zstd->places[FseIndexLookbackLLen + i];
    launch_items(zstd, PropagateFseIndex, streams->sequenceStreams, LANES, 0, 0,
                 0);
  }
  launch_items(zstd, ComputePrefixSum, blocks->compressedBlocks, LANES, 1,
               zstd->literalsPerGroup, 0);
  const uint32_t tables[] = {streams->weightTables,
                             streams->literalLengthTables,
                             streams->offsetTables, streams->matchLengthTables};
  for (uint32_t i = 0; i < 4; ++i)
    launch_items(zstd, InitFseTable, tables[i], 1, 1, i, 0);
  launch_items(zstd, DecompressHuffmanWeights, streams->weightTables, LANES, 0,
               0, 0);
  launch_items(zstd, DecodeHuffmanWeights, streams->rawWeights, LANES, 1,
               input->bytes, 0);
  // Streams of different trees never share a group, so this is enough groups.
  launch_items(zstd, InitHuffmanTableAndDecompressLiterals,
               streams->literalStreams / zstd->literalsPerGroup +
                   streams->trees,
               1, 1, zstd->literalsPerGroup, 0);
  launch_items(zstd, zstd->sequences, streams->sequenceStreams,
               zstd->streamsPerGroup, 0, 0, 0);

  launch(zstd, SettleFrames, divide_up(frames, LANES),
         (uint32_t[]){frames, all}, 2);
  add_up(zstd, PrefixSumInclusive, BlockSizePrefix, BlockSizePrefixLookback,
         all, 1);
  launch_items(zstd, PrefixSequenceOffsets, streams->sequenceStreams, LANES, 1,
               frames, 0);
  launch_items(zstd, ComputeDestBlockOffsets, all, 128, 1, frames, 0);
  launch_items(zstd, FinaliseSequenceOffsets, streams->sequences, 256, 0, 0, 0);

  zstd->places[BlockSizePrefixTyped] = zstd->places[RawBlockSizePrefix];
  zstd->places[BlocksRefsTyped] = zstd->places[BlocksRAWRefs];
  zstd->places[GlobalBlockIndexTyped] =
      zstd->places[GlobalBlockIndexPerRawBlock];
  launch_items(zstd, MemsetMemcpy, blocks->rawBytes, LANES, 1, 1, 0);
  zstd->places[BlockSizePrefixTyped] = zstd->places[RleBlockSizePrefix];
  zstd->places[BlocksRefsTyped] = zstd->places[BlocksRLERefs];
  zstd->places[GlobalBlockIndexTyped] =
      zstd->places[GlobalBlockIndexPerRleBlock];
  launch_items(zstd, MemsetMemcpy, blocks->rleBytes, LANES, 1, 0, 0);
  launch(zstd, zstd->execute, frames, NULL, 0);
  if (input->checksums)
    launch(zstd, CheckChecksums, divide_up(frames, 8), &frames, 1);
  return BLOSC_DONE;
}

BloscResult blosc_zstd_decode(BloscZstd *zstd, const BloscZstdInput *input,
                              GeozlGpuMemory *output, size_t outputBytes,
                              BloscQueue *queue, uint32_t status[]) {
  const uint32_t frames = input->frameCount;
  if (frames == 0 || frames > BLOSC_ZSTD_MAX_FRAMES || input->bytes % 4 != 0 ||
      outputBytes == 0 || outputBytes % 4 != 0 ||
      outputBytes > BLOSC_ZSTD_MAX_OUTPUT) {
    blosc_queue_finish(queue);
    geozl_gpu_error(queue->error, queue->errorCapacity,
                    "invalid Zstd decode input");
    return BLOSC_FAILED;
  }
  zstd->queue = queue;
  zstd->memories[MEMORY_INPUT] = input->memory;
  zstd->memories[MEMORY_OUTPUT] = output;
  place_at(zstd, CompressedData, MEMORY_INPUT, 0, input->bytes);
  place_at(zstd, FramesRefs, MEMORY_INPUT, input->frames,
           frames * sizeof(BloscRange));
  place_at(zstd, UnCompressedFramesRefs, MEMORY_INPUT, input->contents,
           frames * sizeof(BloscRange));
  place_at(zstd, UnCompressedFramesData, MEMORY_OUTPUT, 0, outputBytes);
  place_at(zstd, FseProbsDefault, MEMORY_HOST, 0, sizeof(defaultTables));

  BlockCounters blocks, streams;
  BloscResult result = count_blocks(zstd, input, outputBytes, &blocks);
  // Without blocks every frame was refused.
  if (result == BLOSC_DONE &&
      (blocks.rawBlocks | blocks.rleBlocks | blocks.compressedBlocks) != 0) {
    result = read_blocks(zstd, input, outputBytes, &blocks, &streams);
    if (result == BLOSC_DONE)
      result = write_output(zstd, input, &blocks, &streams);
  }
  if (result == BLOSC_DONE)
    return bring_status(zstd, frames, status);
  blosc_queue_finish(queue);
  return result;
}

int blosc_zstd_may_have_checksum(const uint8_t *frame, uint32_t bytes) {
  static const uint8_t magic[] = {0x28, 0xB5, 0x2F, 0xFD};
  return bytes > 4 &&
         (memcmp(frame, magic, sizeof(magic)) != 0 || (frame[4] & 4) != 0);
}

const char *blosc_zstd_reason(uint32_t status, int *unsupported) {
  const struct {
    uint32_t status;
    int unsupported;
    const char *text;
  } reasons[] = {
      {kZs_Dictionary, 1, "a Zstd frame needs a dictionary"},
      {kZs_Window, 1, "a Zstd frame has too large a window"},
      {kZs_TooLarge, 1, "a Zstd frame is too large"},
      {kZs_TooManyBlocks, 1, "a Zstd frame has too many blocks"},
      {kZs_NotZstd, 0, "not a Zstd frame"},
      {kZs_ContentSize, 0, "a Zstd frame decodes to an unexpected size"},
      {kZs_Checksum, 0, "a Zstd frame does not match its checksum"},
  };
  for (size_t i = 0; i < sizeof(reasons) / sizeof(*reasons); ++i) {
    if (reasons[i].status == status) {
      *unsupported = reasons[i].unsupported;
      return reasons[i].text;
    }
  }
  *unsupported = 0;
  return "a Zstd frame is damaged";
}
