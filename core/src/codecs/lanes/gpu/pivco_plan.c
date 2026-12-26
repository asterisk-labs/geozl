#include "pivco_plan.h"

#include "codecs/pfor/gpu/pfor_plan.h"
#include "codecs/pfor/pfor_check.h"
#include "common/endian.h"
#include "common/popcount.h"

#include <limits.h>
#include <stdlib.h>
#include <string.h>

_Static_assert(sizeof(GpuTreeNode) == 8, "GpuTreeNode must match Slang");
_Static_assert(sizeof(GpuNodeBits) == 12, "GpuNodeBits must match Slang");
_Static_assert(sizeof(GpuPivcoBlock) == 24, "GpuPivcoBlock must match Slang");
_Static_assert(sizeof(GpuLaneBlock) == 8, "GpuLaneBlock must match Slang");
_Static_assert(sizeof(GpuJoinTask) == 24, "GpuJoinTask must match Slang");

typedef struct {
  GpuTreeNode nodes[ZL_PIVCO_MAX_TREE_NODES];
  uint8_t bothChildrenConstant[ZL_PIVCO_MAX_TREE_NODES];
  // Nodes ordered deepest level first, the order the kernel walks them.
  GpuTreeNode leveled[ZL_PIVCO_MAX_TREE_NODES];
  uint16_t slot[ZL_PIVCO_MAX_TREE_NODES];
  size_t count;
} Topology;

typedef struct {
  const uint8_t *data;
  size_t bit;
  size_t sizeBits;
} BitCursor;

static int reserve_array(void **array, size_t *capacity, size_t used,
                         size_t extra, size_t elementBytes) {
  if (extra > SIZE_MAX - used)
    return 1;
  const size_t needed = used + extra;
  if (needed <= *capacity)
    return 0;

  size_t next = *capacity ? *capacity : 1024;
  while (next < needed) {
    if (next > SIZE_MAX / 2) {
      next = needed;
      break;
    }
    next *= 2;
  }
  if (next > SIZE_MAX / elementBytes)
    return 1;
  void *grown = realloc(*array, next * elementBytes);
  if (grown == NULL)
    return 1;
  *array = grown;
  *capacity = next;
  return 0;
}

#define RESERVE(plan, member, capacity, used, extra)                           \
  reserve_array((void **)&(plan)->member, &(capacity), (used), (extra),        \
                sizeof *(plan)->member)

static int as_u32(size_t value, uint32_t *out) {
  if (value > UINT32_MAX)
    return 1;
  *out = (uint32_t)value;
  return 0;
}

// Builds a lane's tree in the same pre-order used by its bitstream.
static int topology_build(Topology *topology, const ZL_PivCoHuffmanTree *tree,
                          size_t level, size_t first, size_t end) {
  if (topology->count >= ZL_PIVCO_MAX_TREE_NODES || first >= end ||
      first > UINT8_MAX || level > ZL_PIVCO_MAX_TABLE_LOG)
    return -1;
  const size_t current = topology->count++;
  topology->bothChildrenConstant[current] = 0;
  if (ZL_PivCoHuffmanTree_rangeIsLeaf(tree, first, end)) {
    topology->nodes[current] = (GpuTreeNode){
        0, (uint32_t)first | ((uint32_t)tree->rankToFlatDepth[first] << 8) |
               (1u << 16) | ((uint32_t)level << 24)};
    return (int)current;
  }

  const size_t split = ZL_PivCoHuffmanTree_splitRank(tree, level, first, end);
  if (split <= first || split >= end)
    return -1;
  topology->bothChildrenConstant[current] =
      ZL_PivCoHuffmanTree_rangeIsConstantLeaf(tree, first, split) &&
      ZL_PivCoHuffmanTree_rangeIsConstantLeaf(tree, split, end);
  const int left = topology_build(topology, tree, level + 1, first, split);
  const int right = topology_build(topology, tree, level + 1, split, end);
  if (left < 0 || right < 0)
    return -1;
  topology->nodes[current] =
      (GpuTreeNode){(uint32_t)left | ((uint32_t)right << 16),
                    (uint32_t)first | ((uint32_t)level << 24)};
  return (int)current;
}

static void topology_level(Topology *topology) {
  size_t next = 0;
  for (size_t level = ZL_PIVCO_MAX_TABLE_LOG + 1; level-- > 0;)
    for (size_t i = 0; i < topology->count; ++i)
      if ((topology->nodes[i].leaf >> 24) == level)
        topology->slot[i] = (uint16_t)next++;
  for (size_t i = 0; i < topology->count; ++i) {
    GpuTreeNode node = topology->nodes[i];
    if ((node.leaf & (1u << 16)) == 0)
      node.links = topology->slot[node.links & 0xFFFFu] |
                   ((uint32_t)topology->slot[node.links >> 16] << 16);
    topology->leveled[topology->slot[i]] = node;
  }
}

static int cursor_read(BitCursor *cursor, unsigned bits, uint32_t *value) {
  if (bits > 32 || cursor->bit > cursor->sizeBits ||
      bits > cursor->sizeBits - cursor->bit)
    return 1;
  uint32_t result = 0;
  for (unsigned k = 0; k < bits; ++k, ++cursor->bit)
    result |=
        (uint32_t)((cursor->data[cursor->bit >> 3] >> (cursor->bit & 7)) & 1u)
        << k;
  *value = result;
  return 0;
}

static int cursor_align_byte(BitCursor *cursor) {
  if (cursor->bit > SIZE_MAX - 7)
    return 1;
  cursor->bit = (cursor->bit + 7) & ~(size_t)7;
  return cursor->bit > cursor->sizeBits;
}

static unsigned popcount8(uint8_t value) {
  value = (uint8_t)(value - ((value >> 1) & 0x55u));
  value = (uint8_t)((value & 0x33u) + ((value >> 2) & 0x33u));
  return (unsigned)((value + (value >> 4)) & 0x0Fu);
}

// Dispatch to POPCNT at runtime when the compiler cannot inline it.
#if defined(GEOZL_GPU_SOFT_POPCOUNT) &&                                        \
    (defined(__GNUC__) || defined(__clang__))
#define PIVCO_POPCNT_DISPATCH 1
#endif

static size_t words_ones(const uint8_t *bitmap, size_t words) {
  size_t ones = 0;
  for (size_t i = 0; i < words; ++i) {
    uint64_t word;
    memcpy(&word, bitmap + i * sizeof(word), sizeof(word));
    ones += geozl_gpu_popcount64(word);
  }
  return ones;
}

#ifdef PIVCO_POPCNT_DISPATCH
__attribute__((target("popcnt"))) static size_t
words_ones_popcnt(const uint8_t *bitmap, size_t words) {
  size_t ones = 0;
  for (size_t i = 0; i < words; ++i) {
    uint64_t word;
    memcpy(&word, bitmap + i * sizeof(word), sizeof(word));
    ones += (size_t)__builtin_popcountll(word);
  }
  return ones;
}
#endif

static size_t bitmap_ones(const uint8_t *bitmap, size_t bits) {
  const size_t words = bits / 64;
#ifdef PIVCO_POPCNT_DISPATCH
  size_t ones = __builtin_cpu_supports("popcnt")
                    ? words_ones_popcnt(bitmap, words)
                    : words_ones(bitmap, words);
#else
  size_t ones = words_ones(bitmap, words);
#endif
  const size_t bytes = bits / 8;
  for (size_t i = words * sizeof(uint64_t); i < bytes; ++i)
    ones += popcount8(bitmap[i]);
  const unsigned tail = (unsigned)(bits & 7);
  if (tail != 0)
    ones += popcount8((uint8_t)(bitmap[bytes] & ((1u << tail) - 1u)));
  return ones;
}

// Records every node bitmap and the output range of its subtree. The GPU
// rebuilds nodes bottom-up, alternating between the lane and output buffers.
// This planner replaces the CPU decoder, so it also checks encoded child
// counts against the bitmaps before a kernel sees them.
static int walk_block(const Topology *topology, size_t node, size_t count,
                      BitCursor *cursor, size_t payloadOffset,
                      size_t outputBase, GpuNodeBits *output) {
  uint32_t outputBase32;
  if (node >= topology->count || count > UINT32_MAX ||
      as_u32(outputBase, &outputBase32))
    return 1;
  const GpuTreeNode treeNode = topology->nodes[node];
  GpuNodeBits *bits = &output[topology->slot[node]];
  *bits = (GpuNodeBits){0, (uint32_t)count, outputBase32};

  if ((treeNode.leaf & (1u << 16)) != 0) {
    const unsigned depth = (treeNode.leaf >> 8) & 0xFFu;
    if (depth == 0)
      return 0;
    if (cursor_align_byte(cursor) != 0 || count > SIZE_MAX / depth ||
        count * depth > cursor->sizeBits - cursor->bit ||
        payloadOffset > UINT32_MAX - cursor->bit / 8)
      return 1;
    bits->offset = (uint32_t)(payloadOffset + cursor->bit / 8);
    cursor->bit += count * depth;
    return 0;
  }

  if (cursor_align_byte(cursor) != 0 ||
      count > cursor->sizeBits - cursor->bit ||
      payloadOffset > UINT32_MAX - cursor->bit / 8)
    return 1;
  bits->offset = (uint32_t)(payloadOffset + cursor->bit / 8);
  const uint8_t *bitmap = cursor->data + cursor->bit / 8;
  cursor->bit += count;

  const size_t ones = bitmap_ones(bitmap, count);
  if (!topology->bothChildrenConstant[node]) {
    unsigned countBits = 0;
    while (((size_t)1 << countBits) < count + 1)
      ++countBits;
    uint32_t encodedOnes = 0;
    if (cursor_read(cursor, countBits, &encodedOnes) != 0 ||
        encodedOnes > count || ones != encodedOnes)
      return 1;
  }

  const size_t left = treeNode.links & 0xFFFFu;
  const size_t right = treeNode.links >> 16;
  return walk_block(topology, left, count - ones, cursor, payloadOffset,
                    outputBase, output) ||
         walk_block(topology, right, ones, cursor, payloadOffset,
                    outputBase + count - ones, output);
}

void pivco_gpu_plan_free(PivcoGpuPlan *plan) {
  if (plan == NULL)
    return;
  if (!plan->borrowed) {
    free(plan->symbols);
    free(plan->trees);
    free(plan->nodes);
    free(plan->pivcoBlocks);
    free(plan->laneBlocks);
    free(plan->joins);
  }
  *plan = (PivcoGpuPlan){0};
}

static int fail(PivcoGpuPlan *plan, const char *message, size_t frame,
                size_t lane) {
  pivco_gpu_plan_free(plan);
  plan->error = message;
  plan->errorFrame = frame;
  plan->errorLane = lane;
  return 1;
}

int pivco_gpu_plan_build(PivcoGpuPlan *plan, const CapturedFrame *frames,
                         const GeozlGpuFrameShape *shapes, size_t frameCount,
                         const uint8_t *payload, size_t payloadSize,
                         size_t elementBytes) {
  if (plan == NULL)
    return 1;
  *plan = (PivcoGpuPlan){0};
  if (frames == NULL || shapes == NULL || payload == NULL || frameCount == 0 ||
      (elementBytes != 1 && elementBytes != 2 && elementBytes != 4)) {
    plan->error = "invalid GPU plan input";
    plan->errorFrame = SIZE_MAX;
    plan->errorLane = SIZE_MAX;
    return 1;
  }

  size_t symbolCapacity = 0, treeCapacity = 0, nodeCapacity = 0;
  size_t pivcoCapacity = 0, laneCapacity = 0, joinCapacity = 0;

  Topology topology;
  for (size_t frameIndex = 0; frameIndex < frameCount; ++frameIndex) {
    const CapturedFrame *captured = &frames[frameIndex];
    const GeozlGpuFrameShape *shape = &shapes[frameIndex];
    const uint8_t *header = captured->header;
    const uint64_t encodedCount = geozl_ld_le64(header);
    if (encodedCount > SIZE_MAX)
      return fail(plan, "element count exceeds the host size", frameIndex,
                  SIZE_MAX);
    const size_t count = (size_t)encodedCount;
    const int planar = captured->kind == PIVCO_CAPTURE_KIND_PLANAR_ZIGZAG;
    const size_t fixedHeader = planar
                                   ? PLANAR_ZIGZAG_LANES_HEADER_FIXED
                                   : LANES_HEADER_FIXED;
    const size_t blockSize = geozl_ld_le32(header + (planar ? 17 : 9));
    const size_t expectedHeader =
        fixedHeader + elementBytes * GEOZL_PIVCO_LANE_HEADER_SIZE;
    if (count == 0 ||
        (captured->kind != PIVCO_CAPTURE_KIND_ID &&
         captured->kind != PIVCO_CAPTURE_KIND_PLANAR_ZIGZAG) ||
        captured->headerSize != expectedHeader || header[8] != elementBytes ||
        count != shape->nbElts ||
        (planar && (geozl_ld_le32(header + 9) != shape->width ||
                    geozl_ld_le32(header + 13) != shape->planes)) ||
        blockSize == 0 || blockSize > ZL_PIVCO_MAX_BLOCK_SIZE ||
        (blockSize < GEOZL_GPU_PIVCO_MIN_BLOCK && blockSize < count))
      return fail(plan, "unexpected codec header", frameIndex, SIZE_MAX);
    if (captured->bitsOffset > payloadSize ||
        captured->bitsSize > payloadSize - captured->bitsOffset)
      return fail(plan, "captured payload exceeds its buffer", frameIndex,
                  SIZE_MAX);
    const size_t frameBitsEnd = captured->bitsOffset + captured->bitsSize;

    if (count > SIZE_MAX - 255)
      return fail(plan, "lane length overflows", frameIndex, SIZE_MAX);
    const size_t stride = (count + 255) / 256 * 256;
    uint32_t laneBase, laneStride, frameCount32, outputBase;
    if (as_u32(plan->laneBytes, &laneBase) || as_u32(stride, &laneStride) ||
        as_u32(count, &frameCount32) || as_u32(shape->outOff, &outputBase))
      return fail(plan, "GPU offset exceeds 32 bits", frameIndex, SIZE_MAX);
    const size_t joinGroups = (count + 1023) / 1024;
    if (RESERVE(plan, joins, joinCapacity, plan->joinCount, joinGroups))
      return fail(plan, "out of memory", frameIndex, SIZE_MAX);
    for (size_t group = 0; group < joinGroups; ++group) {
      uint32_t start;
      if (as_u32(group * 1024, &start))
        return fail(plan, "GPU offset exceeds 32 bits", frameIndex, SIZE_MAX);
      plan->joins[plan->joinCount++] = (GpuJoinTask){
          laneBase,     laneStride,
          frameCount32, outputBase,
          start,        captured->kind == PIVCO_CAPTURE_KIND_PLANAR_ZIGZAG};
    }

    size_t weightsOffset = 0;
    size_t bitsOffset = captured->bitsOffset;
    for (size_t laneIndex = 0; laneIndex < elementBytes; ++laneIndex) {
      const uint8_t *laneHeader =
          header + fixedHeader + laneIndex * GEOZL_PIVCO_LANE_HEADER_SIZE;
      const size_t weightsSize = geozl_ld_le16(laneHeader + 1);
      const size_t bitsSize = geozl_ld_le32(laneHeader + 3);
      if (bitsOffset > frameBitsEnd || bitsSize > frameBitsEnd - bitsOffset ||
          weightsOffset > captured->weightsSize ||
          weightsSize > captured->weightsSize - weightsOffset)
        return fail(plan, "lane exceeds captured input", frameIndex, laneIndex);
      if (laneIndex > SIZE_MAX / stride ||
          plan->laneBytes > SIZE_MAX - laneIndex * stride)
        return fail(plan, "lane output offset overflows", frameIndex,
                    laneIndex);
      const size_t laneOutput = plan->laneBytes + laneIndex * stride;

      if (laneHeader[0] == PLANAR_ZIGZAG_LANES_LANE_PFOR) {
        if (weightsSize != 0)
          return fail(plan, "PFOR lane has Huffman weights", frameIndex,
                      laneIndex);
        ++plan->pforLaneCount;
        const uint8_t *lanePayload = payload + bitsOffset;
        size_t blockOffset = 0;
        const size_t blocks = (count + GEOZL_PFOR_BLOCK - 1) / GEOZL_PFOR_BLOCK;
        if (RESERVE(plan, laneBlocks, laneCapacity, plan->laneBlockCount,
                    blocks + 4) != 0)
          return fail(plan, "out of memory", frameIndex, laneIndex);
        for (size_t blockIndex = 0; blockIndex < blocks; ++blockIndex) {
          PforGpuBlockInfo block;
          if (pfor_gpu_block_info(lanePayload + blockOffset,
                                  bitsSize - blockOffset, 1, &block) != 0)
            return fail(plan, "invalid PFOR block", frameIndex, laneIndex);
          uint32_t payloadOffset32, outputOffset32;
          if (as_u32(bitsOffset + blockOffset, &payloadOffset32) ||
              as_u32(laneOutput + blockIndex * GEOZL_PFOR_BLOCK,
                     &outputOffset32))
            return fail(plan, "GPU offset exceeds 32 bits", frameIndex,
                        laneIndex);
          plan->laneBlocks[plan->laneBlockCount++] =
              (GpuLaneBlock){payloadOffset32, outputOffset32};
          blockOffset += block.bytes;
        }
        if (blockOffset != bitsSize)
          return fail(plan, "PFOR lane has trailing bytes", frameIndex,
                      laneIndex);
      } else if (laneHeader[0] == PLANAR_ZIGZAG_LANES_LANE_PIVCO) {
        if (weightsSize == 0)
          return fail(plan, "PivCo lane has no weights", frameIndex, laneIndex);
        ++plan->pivcoLaneCount;
        const uint8_t *weights = captured->weights + weightsOffset;
        const int tableLog =
            ZL_PivCoHuffman_computeTableLog(weights, weightsSize);
        if (tableLog < 0)
          return fail(plan, "invalid PivCo weights", frameIndex, laneIndex);
        ZL_PivCoHuffmanTree tree;
        ZL_PivCoHuffmanTree_build(&tree, weights, weightsSize, tableLog);
        topology.count = 0;
        if (topology_build(&topology, &tree, 0, 0, tree.numRanks) != 0)
          return fail(plan, "invalid PivCo topology", frameIndex, laneIndex);
        topology_level(&topology);

        if (RESERVE(plan, symbols, symbolCapacity, plan->symbolCount,
                    ZL_PIVCO_MAX_SYMBOLS) ||
            RESERVE(plan, trees, treeCapacity, plan->treeCount, topology.count))
          return fail(plan, "out of memory", frameIndex, laneIndex);
        memcpy(plan->symbols + plan->symbolCount, tree.rankToSymbol,
               ZL_PIVCO_MAX_SYMBOLS);
        memcpy(plan->trees + plan->treeCount, topology.leveled,
               topology.count * sizeof(*plan->trees));

        BitCursor cursor = {payload + bitsOffset, 0, bitsSize * 8};
        for (size_t blockOffset = 0; blockOffset < count;
             blockOffset += blockSize) {
          const size_t blockLength =
              count - blockOffset < blockSize ? count - blockOffset : blockSize;
          if (RESERVE(plan, nodes, nodeCapacity, plan->nodeCount,
                      topology.count) ||
              RESERVE(plan, pivcoBlocks, pivcoCapacity, plan->pivcoBlockCount,
                      1))
            return fail(plan, "out of memory", frameIndex, laneIndex);
          if (walk_block(&topology, 0, blockLength, &cursor, bitsOffset,
                         laneOutput + blockOffset,
                         plan->nodes + plan->nodeCount) != 0)
            return fail(plan, "invalid PivCo block", frameIndex, laneIndex);

          size_t bitmapCount = 0;
          for (size_t i = 0; i < topology.count; ++i) {
            if ((topology.nodes[i].leaf & (1u << 16)) == 0)
              ++bitmapCount;
          }
          if (bitmapCount > SIZE_MAX - plan->bitmapCount)
            return fail(plan, "bitmap count overflows", frameIndex, laneIndex);
          plan->bitmapCount += bitmapCount;

          GpuPivcoBlock gpuBlock;
          if (as_u32(plan->nodeCount, &gpuBlock.nodeBase) ||
              as_u32(plan->treeCount, &gpuBlock.treeBase) ||
              as_u32(plan->symbolCount, &gpuBlock.symbolBase) ||
              as_u32(laneOutput + blockOffset, &gpuBlock.outBase) ||
              as_u32(blockLength, &gpuBlock.length) ||
              as_u32(topology.count, &gpuBlock.nodeCount))
            return fail(plan, "GPU block field exceeds 32 bits", frameIndex,
                        laneIndex);
          plan->pivcoBlocks[plan->pivcoBlockCount++] = gpuBlock;
          plan->nodeCount += topology.count;
        }
        if ((cursor.bit + 7) / 8 != bitsSize)
          return fail(plan, "PivCo lane has trailing bytes", frameIndex,
                      laneIndex);
        plan->symbolCount += ZL_PIVCO_MAX_SYMBOLS;
        plan->treeCount += topology.count;
      } else {
        return fail(plan, "unknown lane mode", frameIndex, laneIndex);
      }

      weightsOffset += weightsSize;
      bitsOffset += bitsSize;
    }
    if (weightsOffset != captured->weightsSize || bitsOffset != frameBitsEnd)
      return fail(plan, "lane sizes do not cover captured input", frameIndex,
                  SIZE_MAX);
    if (elementBytes > SIZE_MAX / stride ||
        elementBytes * stride > SIZE_MAX - plan->laneBytes)
      return fail(plan, "lane buffer size overflows", frameIndex, SIZE_MAX);
    plan->laneBytes += elementBytes * stride;
    if (plan->laneBytes > (size_t)UINT32_MAX - 256)
      return fail(plan, "lane buffer exceeds 32-bit GPU offsets", frameIndex,
                  SIZE_MAX);
  }

  // Four waves share a PFOR group. Padding repeats a valid block into a spare
  // sink run after the lane buffer.
  if (RESERVE(plan, laneBlocks, laneCapacity, plan->laneBlockCount, 4))
    return fail(plan, "out of memory", frameCount - 1, SIZE_MAX);
  while (plan->laneBlockCount % 4)
    plan->laneBlocks[plan->laneBlockCount++] = (GpuLaneBlock){
        plan->laneBlocks[0].payloadOffset, (uint32_t)plan->laneBytes};

  // Both backends need an allocation behind every kernel argument, even when a
  // kernel is omitted because its task list is empty.
  if (RESERVE(plan, symbols, symbolCapacity, plan->symbolCount, 1) ||
      RESERVE(plan, trees, treeCapacity, plan->treeCount, 1) ||
      RESERVE(plan, nodes, nodeCapacity, plan->nodeCount, 1) ||
      RESERVE(plan, pivcoBlocks, pivcoCapacity, plan->pivcoBlockCount, 1) ||
      RESERVE(plan, laneBlocks, laneCapacity, plan->laneBlockCount, 1) ||
      RESERVE(plan, joins, joinCapacity, plan->joinCount, 1))
    return fail(plan, "out of memory", frameCount - 1, SIZE_MAX);
  return 0;
}

#undef RESERVE
