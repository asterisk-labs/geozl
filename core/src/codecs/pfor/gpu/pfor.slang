// GPU decoder program for PFOR-backed GeoZL graphs.

#ifndef ELT_BYTES
#define ELT_BYTES 2
#endif

#if ELT_BYTES == 1
typedef uint8_t Elt;
#elif ELT_BYTES == 2
typedef uint16_t Elt;
#else
#error "ELT_BYTES must be 1 or 2"
#endif

#define PFOR_BYTES ELT_BYTES
#include "../../../runtime/slang/payload.slang"
#include "../../../runtime/slang/group.slang"
#include "pfor_blocks.slang"

struct block_task {
  uint payOff;
  uint outBase;
  uint count;
  uint pad;
};

StructuredBuffer<block_task> blocks;
RWStructuredBuffer<Elt> output;
RWByteAddressBuffer outputBytes;

#include "planar_zigzag.slang"
#include "pfor_bands.slang"

struct raw_copy {
  uint source;
  uint destination;
  uint count;
};

StructuredBuffer<Elt> rawValues;
StructuredBuffer<raw_copy> rawCopies;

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

[shader("compute")]
[numthreads(WAVES_PER_GROUP * WAVE, 1, 1)]
void size_chunks(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  size_chunk(GROUP_X(group) * WAVES_PER_GROUP + thread.x / WAVE, thread.x % WAVE);
}

[shader("compute")]
[numthreads(WAVES_PER_GROUP * WAVE, 1, 1)]
void plan_blocks(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  plan_chunk(GROUP_X(group) * WAVES_PER_GROUP + thread.x / WAVE, thread.x % WAVE);
}

[shader("compute")]
[numthreads(WAVES_PER_GROUP * WAVE, 1, 1)]
void decode_strips(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  decode_strip(GROUP_X(group) * WAVES_PER_GROUP + thread.x / WAVE, thread.x % WAVE);
}

[shader("compute")]
[numthreads(WAVES_PER_GROUP * WAVE, 1, 1)]
void copy_raw(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  raw_copy task = rawCopies[GROUP_X(group)];
  for (uint i = thread.x; i < task.count; i += WAVES_PER_GROUP * WAVE)
    output[task.destination + i] = rawValues[task.source + i];
}
