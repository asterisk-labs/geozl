// GPU decoder for the wavelet codec, from the payload of the tiles to their
// pixels. wavelet_codec.c says what the CPU does before and after.

#include "../../../runtime/slang/payload.slang"
#include "../../../runtime/slang/samples.slang"
#include "../../../runtime/slang/group.slang"
#ifdef GEOZL_WGSL
#include "wavelet_webgpu.slang" // in place of the buffers below
#else
#define AGREED(v) (v)
#define SKIP_IF(skip) if (skip) continue;
#define SKIP_END
#endif
#include "wavelet_wave.slang"
#include "wavelet_tile.slang"

// GpuWaveletStrip of wavelet_frame.h, which explains the fields.
struct wavelet_strip {
  uint word, bytes, lanes;
  uint components, rows, cols, depths;
  uint pair, low;
  uint tile, index;
  uint parts;
};

// GpuWaveletRef of wavelet_frame.h, which explains the fields.
struct wavelet_ref {
  uint plane;
  int stride, rows, cols, repeat;
  int top, left, ratio, centerRow, centerCol;
  uint reduced;
  int reducedRows, reducedCols;
};

#ifndef GEOZL_WGSL
// GpuWaveletTables of wavelet_codec.c, which explains the fields.
struct wavelet_tables {
  float4 filterTaps[288];
  uint2 buckets[12288];
  uint weights[290], offsets[32];
  uint16_t symbols[5120], flags[64], right[32], inverse[64];
  int8_t signs[252];
};

// wavelet_codec.c binds these in the same order.
StructuredBuffer<uint16_t> words; // the same memory as payload
// What the tiles bring, all in the same memory.
StructuredBuffer<wavelet_tile> tiles;
StructuredBuffer<wavelet_strip> strips;
StructuredBuffer<int4> matrices;
StructuredBuffer<uint> ownTaps;
StructuredBuffer<uint8_t> maps;
StructuredBuffer<wavelet_ref> refs;
StructuredBuffer<uint4> refWeights;
StructuredBuffer<uint> holes;
// What to do with them.
StructuredBuffer<uint> jobs;
RWStructuredBuffer<uint> status;
// The constants of the codec, which are one element.
StructuredBuffer<wavelet_tables> tables;
// What the kernels write for each other.
RWStructuredBuffer<uint> stripStates;
globallycoherent RWStructuredBuffer<uint> levels;
RWStructuredBuffer<uint16_t> contexts;
globallycoherent RWStructuredBuffer<int> lows;
RWStructuredBuffer<int> samples;
RWStructuredBuffer<uint16_t> reduced;
// The same memory as samples, for threads that read what others wrote.
globallycoherent RWStructuredBuffer<int> sharedSamples;
RWStructuredBuffer<int4> samples4; // the same memory as samples
#endif

// The kernels in the order in which they run, as in wavelet_plan.h. The word of
// jobs at the number of a kernel says where its list begins, or for the first
// two which strip is their first.
static const uint UNPACK = 0;
static const uint DEQUANTIZE = 1, SYNTH_COARSE = 2, SYNTH_2 = 3, SYNTH_1 = 4;
static const uint SYNTH_0 = 5, FILTER_OWN = 6, REDUCE = 7, MIX = 8;
static const uint ALIGN_COLS = 9, ALIGN_ROWS = 10, STORE = 11;

uint job_at(uint kernel, uint number) { return jobs[jobs[kernel] + number]; }

#include "wavelet_unpack.slang"
#include "wavelet_synth.slang"
#include "wavelet_bands.slang"
