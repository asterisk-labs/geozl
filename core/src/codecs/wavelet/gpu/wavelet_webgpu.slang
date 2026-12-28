// WebGPU limits storage bindings and uses 32-bit words. These layouts share
// backing buffers while keeping the wavelet_codec.c binding numbers.

struct halves<let N : int> {
  uint pairs[N / 2];
  __subscript(uint i) -> uint {
    get { return pairs[i / 2] >> (16 * (i & 1)) & 0xffff; }
  }
};
struct signed_bytes<let N : int> {
  uint fours[N / 4];
  __subscript(uint i) -> int {
    get { return byte_of(fours[i / 4], i & 3); }
  }
};

struct wavelet_tables {
  float4 filterTaps[288];
  uint2 buckets[12288];
  uint weights[290], offsets[32];
  halves<5120> symbols;
  halves<64> flags;
  halves<32> right;
  halves<64> inverse;
  signed_bytes<252> signs;
};

struct payload_halves {
  __subscript(uint i) -> uint {
    get { return payload.Load(4 * (i / 2)) >> (16 * (i & 1)) & 0xffff; }
  }
};
static payload_halves words;

// These arrays share one buffer to stay within WebGPU's binding limit. It is
// the one of maps, whose elements are bytes, so the binding keeps the last ones.
[[vk::binding(4)]] StructuredBuffer<wavelet_tile> tiles;
[[vk::binding(8)]] ByteAddressBuffer arrays;
struct array_of<T> {
  __subscript(uint i) -> T { get { return arrays.Load<T>(i * sizeof(T)); } }
};
struct byte_array {
  __subscript(uint i) -> uint {
    get { return arrays.Load(i & ~3u) >> (8 * (i & 3)) & 0xff; }
  }
};
static array_of<wavelet_strip> strips;
static array_of<int4> matrices;
static array_of<uint> ownTaps;
static byte_array maps;
static array_of<wavelet_ref> refs;
static array_of<uint4> refWeights;
static array_of<uint> holes;

[[vk::binding(12)]] StructuredBuffer<uint> jobs;
[[vk::binding(13)]] RWStructuredBuffer<uint> status;
[[vk::binding(14)]] StructuredBuffer<wavelet_tables> tables;
[[vk::binding(15)]] RWStructuredBuffer<uint> stripStates;
[[vk::binding(16)]] RWStructuredBuffer<uint> levels;
[[vk::binding(17)]] RWNarrow<2> contexts;
[[vk::binding(18)]] RWStructuredBuffer<int> lows;
[[vk::binding(19)]] RWStructuredBuffer<int> samples;
#define sharedSamples samples
[[vk::binding(20)]] RWNarrow<2> reduced;
[[vk::binding(22)]] RWStructuredBuffer<int4> samples4;

// unpack reaches the storage limit. Use a uniform for its job and read scales
// from arrays.
[[vk::binding(12)]] ConstantBuffer<uint4> firstJobs;
uint scales_of(uint tile, uint i) {
  const uint SCALE = 4 * (8 + 1 + 8); // scale starts after these tile fields
  return arrays.Load(tile * sizeof(wavelet_tile) + SCALE + 4 * i);
}

// WebGPU requires uniform control flow at barriers. Share the first lane's
// value so all lanes take the same path.
groupshared uint common;
uint load_common(__constref groupshared uint v) {
  __intrinsic_asm "workgroupUniformLoad(&($0))";
}
uint agreed(uint v) {
  if (WaveIsFirstLane())
    common = v;
  return load_common(common);
}
#define AGREED(v) agreed(uint(v))

// Keep loop counts uniform across the strip's threads.
groupshared uint stripLanes;

// Guard work instead of leaving a loop that contains a barrier.
#define SKIP_IF(skip) if (!(skip)) {
#define SKIP_END }
