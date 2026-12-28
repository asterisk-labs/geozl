// OpenZL PivCo Huffman lane decoder. One workgroup owns a block and rebuilds
// its tree bottom-up. Even levels write to lanes; odd levels use the output
// allocation as temporary space before join_lanes writes the final samples.
// Each lane builds eight outputs in registers from two windows of child
// bytes. CUDA stores bytes, which its caches combine, and Metal stores words.

static const uint PIVCO_BYTES = 8;
// OpenZL caps the PivCo Huffman table log, and therefore the tree depth, at 12.
// pivco_plan.c rejects deeper trees with ZL_PIVCO_MAX_TABLE_LOG.
static const uint MAX_DEPTH = 12;

struct tree_node {
  uint links;
  uint leaf;
};

struct node_bits {
  uint offset;
  uint count;
  uint output;
};

struct pivco_block {
  uint nodeBase;
  uint treeBase;
  uint symbolBase;
  uint outBase;
  uint length;
  uint nodeCount;
};

ByteAddressBuffer symbols;
StructuredBuffer<tree_node> trees;
StructuredBuffer<node_bits> nodes;
StructuredBuffer<pivco_block> pivcoBlocks;
// Vulkan needs coherent writes across the barrier between tree levels.
#ifdef GEOZL_WGSL
RWNarrow<1> lanes;
RWStructuredBuffer<uint> laneBytes;
RWNarrow<1> scratch;
#define laneBytes lanes
#else
globallycoherent RWByteAddressBuffer lanes;
RWStructuredBuffer<uint8_t> laneBytes;
globallycoherent RWByteAddressBuffer scratch;
#endif

uint symbol_at(uint symbolBase, uint rank) {
  uint a = symbolBase + rank;
  return (symbols.Load(a & ~3u) >> ((a & 3u) * 8u)) & 0xFFu;
}

static const uint MAX_NODES = 511;
groupshared uint treeLinks[MAX_NODES];
groupshared uint treeLeaf[MAX_NODES];
groupshared uint nodeOffset[MAX_NODES];
groupshared uint nodeCount[MAX_NODES];
groupshared uint nodeOutput[MAX_NODES];
groupshared uint blockSymbols[64];

bool constant_leaf(uint leaf) {
  return (leaf & (1u << 16)) != 0 && ((leaf >> 8) & 0xFFu) == 0;
}

// Low 32 bits of a 64-bit value shifted right by `sh` bits, sh < 32.
uint funnel(uint lo, uint hi, uint sh) {
  return (lo >> sh) | ((hi << (31u - sh)) << 1u);
}

uint2 window_words(uint w0, uint w1, uint w2, uint a) {
  uint sh = (a & 3u) * 8u;
  return uint2(funnel(w0, w1, sh), funnel(w1, w2, sh));
}

// Eight bytes at byte `a` of a parity buffer. Both buffers keep 256 bytes past
// the last lane, so a window that starts inside a node stays in bounds.
uint2 load_window(bool fromLanes, uint a) {
  __target_switch {
  case cuda:
    uint2 v = uint2(0, 0);
    [ForceUnroll]
    for (uint c = 0; c < 4; ++c) {
      v.x |= (fromLanes ? uint(laneBytes[a + c])
                        : uint(scratch.Load<uint8_t>(a + c)))
             << (8u * c);
      v.y |= (fromLanes ? uint(laneBytes[a + 4u + c])
                        : uint(scratch.Load<uint8_t>(a + 4u + c)))
             << (8u * c);
    }
    return v;
  default:
    uint base = a & ~3u;
    if (fromLanes)
      return window_words(lanes.Load(base), lanes.Load(base + 4u),
                          lanes.Load(base + 8u), a);
    return window_words(scratch.Load(base), scratch.Load(base + 4u),
                        scratch.Load(base + 8u), a);
  }
}


// Bytes of the word at node position q that fall in [begin, end).
uint word_mask(int q, uint begin, uint end) {
  int first = clamp(int(begin) - q, 0, 4);
  int last = clamp(int(end) - q, 0, 4);
  if (first >= last)
    return 0;
  uint hiMask = last >= 4 ? 0xFFFFFFFFu : ((1u << (uint(last) * 8u)) - 1u);
  return hiMask & ~((1u << (uint(first) * 8u)) - 1u);
}

void store_word(bool toLanes, uint a, uint value, uint mask) {
  if (mask == 0xFFFFFFFFu) {
    if (toLanes)
      lanes.Store(a, value);
    else
      scratch.Store(a, value);
  } else if (mask != 0) {
    // The rest of the word belongs to a neighbouring node.
    if (toLanes) {
      lanes.InterlockedAnd(a, ~mask);
      lanes.InterlockedOr(a, value & mask);
    } else {
      scratch.InterlockedAnd(a, ~mask);
      scratch.InterlockedOr(a, value & mask);
    }
  }
}

// Writes the eight outputs at node position p0 that fall in [begin, end). On
// Metal the outputs go out as aligned words, so each lane also takes the last
// bytes of the lane before it. `carry` keeps the bytes left by the previous
// chunk, and flush_tail writes them at the end.
void emit8(bool toLanes, uint outputBase, uint begin, uint end, uint p0,
           uint2 v, uint lane, inout uint carry) {
  __target_switch {
  case cuda:
    [ForceUnroll]
    for (uint c = 0; c < PIVCO_BYTES; ++c) {
      uint p = p0 + c;
      uint b = ((c < 4 ? v.x : v.y) >> ((c & 3u) * 8u)) & 0xFFu;
      if (p < end) {
        if (toLanes)
          laneBytes[outputBase + p] = uint8_t(b);
        else
          scratch.Store<uint8_t>(outputBase + p, uint8_t(b));
      }
    }
    return;
  default:
    uint s = outputBase & 3u;
    uint sh = s * 8u;
    uint prev = WaveShuffle(v.y, (lane + WAVE - 1u) % WAVE);
    prev = lane == 0 ? carry : prev;
    carry = WaveReadLaneAt(v.y, WAVE - 1u);
    uint w0 = (v.x << sh) | ((prev >> (31u - sh)) >> 1u);
    uint w1 = (v.y << sh) | ((v.x >> (31u - sh)) >> 1u);
    int q = int(p0) - int(s);
    uint a = (outputBase & ~3u) + p0;
    store_word(toLanes, a, w0, word_mask(q, begin, end));
    store_word(toLanes, a + 4u, w1, word_mask(q + 4, begin, end));
  }
}

void flush_tail(bool toLanes, uint outputBase, uint begin, uint end,
                uint pEnd, uint carry, uint lane) {
  __target_switch {
  case cuda:
    return;
  default:
    uint s = outputBase & 3u;
    if (lane == 0 && s != 0)
      store_word(toLanes, (outputBase & ~3u) + pEnd, carry >> (32u - s * 8u),
                 word_mask(int(pEnd) - int(s), begin, end));
  }
}

uint leaf_symbol(uint rank) {
  return (blockSymbols[rank >> 2] >> ((rank & 3u) * 8u)) & 0xFFu;
}

uint2 leaf_group(uint node, uint leaf, uint p0) {
  uint flatDepth = (leaf >> 8) & 0xFFu;
  uint first = leaf & 0xFFu;
  if (flatDepth == 0) {
    uint sym = leaf_symbol(first);
    return uint2(sym * 0x01010101u, sym * 0x01010101u);
  }
  uint2 v = uint2(0, 0);
  // Eight flat indices span exactly flatDepth bytes.
  uint a = nodeOffset[node] + p0 / 8u * flatDepth;
  uint base = a & ~3u;
  uint2 w = window_words(load32(base), load32(base + 4u), load32(base + 8u),
                         a);
  uint64_t packed = uint64_t(w.x) | (uint64_t(w.y) << 32);
  uint mask = low_mask(flatDepth);
  [ForceUnroll]
  for (uint c = 0; c < PIVCO_BYTES; ++c) {
    uint index = uint(packed >> (c * flatDepth)) & mask;
    uint sym = leaf_symbol(first + index);
    if (c < 4)
      v.x |= sym << (c * 8u);
    else
      v.y |= sym << ((c - 4u) * 8u);
  }
  return v;
}

// Output byte c takes the next right byte when bit c is set, else the next
// left byte. Four outputs need at most four bytes of either window.
uint merge4(inout uint2 left, inout uint2 right, uint bits) {
  uint l = left.x;
  uint r = right.x;
  uint out = 0;
  [ForceUnroll]
  for (uint c = 0; c < 4; ++c) {
    bool takeRight = ((bits >> c) & 1u) != 0;
    out |= ((takeRight ? r : l) & 0xFFu) << (8u * c);
    r = takeRight ? r >> 8u : r;
    l = takeRight ? l : l >> 8u;
  }
  uint ones = countbits(bits & 0xFu);
  right.x = ones == 4u ? right.y : funnel(right.x, right.y, (ones & 3u) * 8u);
  left.x = ones == 0u ? left.y
                      : funnel(left.x, left.y, ((4u - ones) & 3u) * 8u);
  return out;
}

// __byte_perm selectors indexed by four bitmap bits.
groupshared uint mergeSelect[16];

uint byte_perm(uint a, uint b, uint select) {
  __target_switch {
  case cuda:
    __intrinsic_asm "__byte_perm($0, $1, $2)";
  }
}

uint2 merge8(uint2 left, uint2 right, uint bits) {
  __target_switch {
  case cuda:
    uint lo = byte_perm(left.x, right.x, mergeSelect[bits & 0xFu]);
    uint ones = countbits(bits & 0xFu);
    uint l = ones == 0u ? left.y
                        : funnel(left.x, left.y, ((4u - ones) & 3u) * 8u);
    uint r = ones == 4u ? right.y : funnel(right.x, right.y, (ones & 3u) * 8u);
    return uint2(lo, byte_perm(l, r, mergeSelect[(bits >> 4u) & 0xFu]));
  default:
    uint lo = merge4(left, right, bits);
    uint hi = merge4(left, right, bits >> 4u);
    return uint2(lo, hi);
  }
}


// Rebuilds outputs [begin, end) of a node. begin is a multiple of 8, and
// onesStart, the ones before begin, says where to start in each child.
void decode_range(uint node, uint begin, uint end, uint onesStart, uint lane) {
  uint leaf = treeLeaf[node];
  uint depth = leaf >> 24;
  uint outputBase = nodeOutput[node];
  bool toLanes = (depth & 1u) == 0;
  uint step = WAVE * PIVCO_BYTES;
  uint chunks = (end - begin + step - 1u) / step;
  uint pEnd = begin + chunks * step;
  uint carry = 0;

  if ((leaf & (1u << 16)) != 0) {
    // A parent reads the symbol of a constant child itself, so a constant
    // leaf is written only when it is the root.
    if (depth != 0 && constant_leaf(leaf))
      return;
    for (uint chunk = 0; chunk < chunks; ++chunk) {
      uint p0 = begin + (chunk * WAVE + lane) * PIVCO_BYTES;
      uint2 v = uint2(0, 0);
      if (p0 < end)
        v = leaf_group(node, leaf, p0);
      emit8(toLanes, outputBase, begin, end, p0, v, lane, carry);
    }
    flush_tail(toLanes, outputBase, begin, end, pEnd, carry, lane);
    return;
  }

  uint links = treeLinks[node];
  uint left = links & 0xFFFFu;
  uint right = links >> 16;
  uint leftCount = nodeCount[left];
  bool leftConst = constant_leaf(treeLeaf[left]);
  bool rightConst = constant_leaf(treeLeaf[right]);
  uint leftSym = leftConst ? leaf_symbol(treeLeaf[left] & 0xFFu) : 0u;
  uint rightSym = rightConst ? leaf_symbol(treeLeaf[right] & 0xFFu) : 0u;
  uint lastByte = (end - 1u) >> 3;
  uint ones = onesStart;
  for (uint chunk = 0; chunk < chunks; ++chunk) {
    uint byteIndex = (begin >> 3) + chunk * WAVE + lane;
    uint p0 = byteIndex * PIVCO_BYTES;
    uint bits = load8(nodeOffset[node] + min(byteIndex, lastByte));
    bits &= low_mask(min(PIVCO_BYTES, end - min(p0, end)));
    uint laneOnes = countbits(bits);
    uint onesBefore = ones + WavePrefixSum(laneOnes);
    uint zerosBefore = p0 - onesBefore;
    uint2 v = uint2(0, 0);
    if (p0 < end) {
      uint2 lw = leftConst ? uint2(leftSym * 0x01010101u, leftSym * 0x01010101u)
                           : load_window(!toLanes, outputBase + zerosBefore);
      uint2 rw = rightConst
                     ? uint2(rightSym * 0x01010101u, rightSym * 0x01010101u)
                     : load_window(!toLanes,
                                   outputBase + leftCount + onesBefore);
      v = merge8(lw, rw, bits);
    }
    emit8(toLanes, outputBase, begin, end, p0, v, lane, carry);
    ones = WaveReadLaneAt(onesBefore + laneOnes, WAVE - 1u);
  }
  flush_tail(toLanes, outputBase, begin, end, pEnd, carry, lane);
}

// A node wider than SPLIT_MIN outputs is cut into one part per wave. Each wave
// starts from the ones counted in the parts before its own.
static const uint SPLIT_MIN = 1024;
static const uint SPLIT_SLOTS = 64;
groupshared uint partOnes[SPLIT_SLOTS * WAVES_PER_GROUP];

// Counts the ones in bits [begin, end) of a node bitmap, begin a multiple of 8.
uint range_ones(uint node, uint begin, uint end, uint lane) {
  uint ones = 0;
  for (uint bit = begin + lane * 32u; bit < end; bit += WAVE * 32u)
    ones += countbits(load32(nodeOffset[node] + (bit >> 3)) &
                      low_mask(min(32u, end - bit)));
  return WaveActiveSum(ones);
}

// Part of a split node owned by one wave, cut on whole wave steps.
uint2 part_range(uint count, uint wave) {
  uint step = WAVE * PIVCO_BYTES;
  uint share = (count + WAVES_PER_GROUP - 1u) / WAVES_PER_GROUP;
  uint size = (share + step - 1u) / step * step;
  uint begin = min(wave * size, count);
  return uint2(begin, min(begin + size, count));
}

bool is_split(uint node) {
  return nodeCount[node] > SPLIT_MIN;
}

bool is_leaf(uint node) {
  return (treeLeaf[node] & (1u << 16)) != 0;
}

groupshared uint levelFirst[MAX_DEPTH + 1];
groupshared uint levelEnd[MAX_DEPTH + 1];

// The planner stores a block's nodes deepest level first, so each level is
// one contiguous range.
[shader("compute")]
[numthreads(WAVES_PER_GROUP * WAVE, 1, 1)]
void decode_symbols(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  pivco_block blk = pivcoBlocks[GROUP_X(group)];
  if (thread.x <= MAX_DEPTH) {
    levelFirst[thread.x] = 0;
    levelEnd[thread.x] = 0;
  }
  for (uint n = thread.x; n < blk.nodeCount; n += WAVES_PER_GROUP * WAVE) {
    tree_node tn = trees[blk.treeBase + n];
    node_bits nb = nodes[blk.nodeBase + n];
    treeLinks[n] = tn.links;
    treeLeaf[n] = tn.leaf;
    nodeOffset[n] = nb.offset;
    nodeCount[n] = nb.count;
    nodeOutput[n] = nb.output;
  }
  if (thread.x < 64) {
    uint word = 0;
    [ForceUnroll]
    for (uint c = 0; c < 4; ++c)
      word |= symbol_at(blk.symbolBase, thread.x * 4u + c) << (8u * c);
    blockSymbols[thread.x] = word;
  }
  if (thread.x < 16) {
    // Output byte i takes left byte l or right byte 4 + r.
    uint select = 0;
    uint l = 0;
    uint r = 4;
    for (uint i = 0; i < 4; ++i) {
      bool takeRight = ((thread.x >> i) & 1u) != 0;
      select |= (takeRight ? r : l) << (4u * i);
      r += takeRight ? 1u : 0u;
      l += takeRight ? 0u : 1u;
    }
    mergeSelect[thread.x] = select;
  }
  GroupMemoryBarrierWithGroupSync();
  for (uint n = thread.x; n < blk.nodeCount; n += WAVES_PER_GROUP * WAVE) {
    uint d = treeLeaf[n] >> 24;
    if (n == 0 || (treeLeaf[n - 1] >> 24) != d)
      levelFirst[d] = n;
    if (n + 1 == blk.nodeCount || (treeLeaf[n + 1] >> 24) != d)
      levelEnd[d] = n + 1;
  }
  GroupMemoryBarrierWithGroupSync();

  uint wave = thread.x / WAVE;
  uint lane = thread.x % WAVE;
  for (int depth = int(MAX_DEPTH); depth >= 0; --depth) {
    uint lo = levelFirst[depth];
    uint hi = levelEnd[depth];
    // Each wave counts the ones in its part of every split bitmap.
    uint slot = 0;
    for (uint first = lo; first < hi; first += WAVE) {
      uint n = first + lane;
      bool hit = n < hi && is_split(n) && !is_leaf(n);
      for (uint mask = WaveActiveBallot(hit).x; mask != 0; mask &= mask - 1u) {
        uint node = first + firstbitlow(mask);
        if (slot < SPLIT_SLOTS) {
          uint2 r = part_range(nodeCount[node], wave);
          uint ones = range_ones(node, r.x, r.y, lane);
          if (lane == 0)
            partOnes[slot * WAVES_PER_GROUP + wave] = ones;
        }
        ++slot;
      }
    }
    GroupMemoryBarrierWithGroupSync();

    slot = 0;
    for (uint first = lo; first < hi; first += WAVE) {
      uint n = first + lane;
      bool hit = n < hi && is_split(n);
      for (uint mask = WaveActiveBallot(hit).x; mask != 0; mask &= mask - 1u) {
        uint node = first + firstbitlow(mask);
        uint carry = 0;
        if (!is_leaf(node)) {
          if (slot >= SPLIT_SLOTS) {
            if (wave == slot % WAVES_PER_GROUP)
              decode_range(node, 0, nodeCount[node], 0, lane);
            ++slot;
            continue;
          }
          for (uint w = 0; w < wave; ++w)
            carry += partOnes[slot * WAVES_PER_GROUP + w];
          ++slot;
        }
        uint2 r = part_range(nodeCount[node], wave);
        if (r.x < r.y)
          decode_range(node, r.x, r.y, carry, lane);
      }
    }
    for (uint node = lo + wave; node < hi; node += WAVES_PER_GROUP)
      if (!is_split(node) && nodeCount[node] != 0)
        decode_range(node, 0, nodeCount[node], 0, lane);
    DeviceMemoryBarrierWithGroupSync();
  }
}
