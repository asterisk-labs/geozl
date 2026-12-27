// GPU decoder for the lanes codec. planar_zigzag_lanes.slang builds on it.

#include "../../../runtime/slang/payload.slang"
#include "../../../runtime/slang/samples.slang"
#include "../../../runtime/slang/group.slang"
#define PFOR_BYTES 1
#include "../../pfor/gpu/pfor_blocks.slang"
#include "pivco_tree.slang"

struct lane_block {
  uint payOff;
  uint outBase;
};

struct join_task {
  uint laneBase;
  uint laneStride;
  uint count;
  uint outBase;
  uint start;
};

StructuredBuffer<lane_block> laneBlocks;
StructuredBuffer<join_task> joins;

[shader("compute")]
[numthreads(WAVES_PER_GROUP * WAVE, 1, 1)]
void unpack_lane_blocks(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  uint t = thread.x % WAVE;
  lane_block blk = laneBlocks[GROUP_X(group) * WAVES_PER_GROUP + thread.x / WAVE];
  uint v[CPT];
  pfor_lane(blk.payOff, t, v);
  lanes.Store2(blk.outBase + t * CPT,
               uint2(v[0] | (v[1] << 8) | (v[2] << 16) | (v[3] << 24),
                     v[4] | (v[5] << 8) | (v[6] << 16) | (v[7] << 24)));
}

// Each group joins one 1024-sample chunk from one frame.
[shader("compute")]
[numthreads(WAVES_PER_GROUP * WAVE, 1, 1)]
void join_lanes(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  join_task f = joins[GROUP_X(group)];
  uint i0 = f.start + thread.x * CPT;
  if (i0 >= f.count)
    return;
  uint v[CPT];
  [ForceUnroll]
  for (uint c = 0; c < CPT; ++c)
    v[c] = 0;
  [ForceUnroll]
  for (uint k = 0; k < ELT_BYTES; ++k) {
    uint2 w = lanes.Load2(f.laneBase + k * f.laneStride + i0);
    [ForceUnroll]
    for (uint c = 0; c < 4; ++c) {
      v[c] |= ((w.x >> (c * 8u)) & 0xFFu) << (8u * k);
      v[4 + c] |= ((w.y >> (c * 8u)) & 0xFFu) << (8u * k);
    }
  }
#ifdef JOIN_UNZIGZAG
  [ForceUnroll]
  for (uint c = 0; c < CPT; ++c)
    v[c] = unzigzag(v[c]);
#endif
  uint elt = f.outBase + i0;
  if (i0 + CPT <= f.count && aligned_run(elt))
    store_run(elt, v);
  else
    [ForceUnroll]
    for (uint c = 0; c < CPT; ++c)
      if (i0 + c < f.count)
        output[elt + c] = Elt(v[c]);
}
