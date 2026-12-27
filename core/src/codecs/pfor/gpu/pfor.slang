// GPU decoder for the pfor codec.

#include "../../../runtime/slang/payload.slang"
#include "../../../runtime/slang/samples.slang"
#include "../../../runtime/slang/group.slang"
#define PFOR_BYTES ELT_BYTES
#include "pfor_blocks.slang"

struct block_task {
  uint payOff;
  uint outBase;
  uint count;
  uint pad;
};

StructuredBuffer<block_task> blocks;

[shader("compute")]
[numthreads(WAVES_PER_GROUP * WAVE, 1, 1)]
void unpack_blocks(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  uint t = thread.x % WAVE;
  block_task task = blocks[GROUP_X(group) * WAVES_PER_GROUP + thread.x / WAVE];
  uint v[CPT];
  pfor_lane(task.payOff, t, v);
  uint i0 = t * CPT;
  uint elt = task.outBase + i0;
  if (i0 + CPT <= task.count && aligned_run(elt))
    store_run(elt, v);
  else
    [ForceUnroll]
    for (uint c = 0; c < CPT; ++c)
      if (i0 + c < task.count)
        output[elt + c] = Elt(v[c]);
}
