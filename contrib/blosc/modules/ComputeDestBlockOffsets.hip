// Replaces Slang's CUDA prelude in generated HIP modules. On AMD wave64,
// wave intrinsics operate on one 32-lane half of the wave. hipRTC includes
// hip_runtime.h itself, but not the C headers.
#define SLANG_CUDA_CALL __device__ __forceinline__

typedef __SIZE_TYPE__ size_t;
typedef __UINT32_TYPE__ uint32_t;
typedef unsigned int uint;
typedef unsigned short ushort;
typedef unsigned char uchar;
typedef unsigned long long ulonglong;
typedef uint32_t WarpMask;

template <typename T, size_t SIZE> struct FixedArray {
  SLANG_CUDA_CALL const T &operator[](size_t i) const { return m_data[i]; }
  SLANG_CUDA_CALL T &operator[](size_t i) { return m_data[i]; }
  T m_data[SIZE];
};

// Match Slang's layout for host-filled SLANG_globalParams.
template <typename T> struct StructuredBuffer {
  SLANG_CUDA_CALL T &operator[](size_t i) const { return data[i]; }
  T *data;
  size_t count;
};

template <typename T> struct RWStructuredBuffer : StructuredBuffer<T> {};

struct ByteAddressBuffer {
  template <typename T> SLANG_CUDA_CALL T Load(size_t i) const {
    T v;
    __builtin_memcpy(&v, (const char *)data + i, sizeof(T));
    return v;
  }
  const uint32_t *data;
  size_t sizeInBytes;
};

struct RWByteAddressBuffer {
  template <typename T> SLANG_CUDA_CALL T Load(size_t i) const {
    T v;
    __builtin_memcpy(&v, (const char *)data + i, sizeof(T));
    return v;
  }
  template <typename T> SLANG_CUDA_CALL void Store(size_t i, T v) const {
    __builtin_memcpy((char *)data + i, &v, sizeof(T));
  }
  uint32_t *data;
  size_t sizeInBytes;
};

// Slang builds lane masks with __ballot_sync inside if/else, where CUDA waits
// for both branches and AMD sees only one. The masks are ignored here, and each
// operation uses the lanes active when it runs.
SLANG_CUDA_CALL uint32_t geozl_ballot(WarpMask, int pred) {
  return (uint32_t)(__ballot(pred) >> (__lane_id() & 32u));
}
SLANG_CUDA_CALL bool geozl_any(WarpMask mask, int pred) {
  return geozl_ballot(mask, pred) != 0;
}
template <typename T> SLANG_CUDA_CALL T geozl_shfl(WarpMask, T v, int src) {
  return __shfl(v, src, 32);
}
template <typename T>
SLANG_CUDA_CALL T geozl_shfl_up(WarpMask, T v, unsigned d) {
  return __shfl_up(v, d, 32);
}
template <typename T> SLANG_CUDA_CALL T geozl_shfl_xor(WarpMask, T v, int m) {
  return __shfl_xor(v, m, 32);
}

#define __ballot_sync geozl_ballot
#define __any_sync geozl_any
#define __shfl_sync geozl_shfl
#define __shfl_up_sync geozl_shfl_up
#define __shfl_xor_sync geozl_shfl_xor

// One shuffle per active lane, so these also work inside a branch.
template <typename T> SLANG_CUDA_CALL T _waveSum(WarpMask mask, T val) {
  mask = geozl_ballot(mask, 1);
  T acc = 0;
  for (uint32_t r = mask; r; r &= r - 1)
    acc += __shfl(val, __ffs(r) - 1, 32);
  return acc;
}
template <typename T> SLANG_CUDA_CALL T _waveOr(WarpMask mask, T val) {
  mask = geozl_ballot(mask, 1);
  T acc = 0;
  for (uint32_t r = mask; r; r &= r - 1)
    acc |= __shfl(val, __ffs(r) - 1, 32);
  return acc;
}
template <typename T> SLANG_CUDA_CALL T _wavePrefixSum(WarpMask mask, T val) {
  mask = geozl_ballot(mask, 1);
  const uint32_t below = mask & ((1u << (__lane_id() & 31u)) - 1u);
  T acc = 0;
  for (uint32_t r = mask; r; r &= r - 1) {
    const int src = __ffs(r) - 1;
    const T v = __shfl(val, src, 32);
    if (below & (1u << src))
      acc += v;
  }
  return acc;
}

template <typename T> SLANG_CUDA_CALL T _slang_select(bool c, T a, T b) {
  return c ? a : b;
}
SLANG_CUDA_CALL uint4 make_uint4(uint v) { return make_uint4(v, v, v, v); }
SLANG_CUDA_CALL uint32_t U32_countbits(uint32_t v) { return __popc(v); }
SLANG_CUDA_CALL uint32_t U32_firstbitlow(uint32_t v) { return __ffs(v) - 1; }
SLANG_CUDA_CALL uint32_t U32_min(uint32_t a, uint32_t b) {
  return a < b ? a : b;
}
// Helpers required by Microsoft's Zstd kernels but absent from GeoZL's HIP prelude.
typedef __INT16_TYPE__ int16_t;
typedef __INT32_TYPE__ int32_t;
typedef __UINT8_TYPE__ uint8_t;
#undef warpSize
#define warpSize 32u
SLANG_CUDA_CALL uint32_t _getLaneId() { return __lane_id() & 31u; }
SLANG_CUDA_CALL bool geozl_all(WarpMask mask, int pred) {
  return geozl_ballot(mask, !pred) == 0;
}
#define __all_sync geozl_all
template <typename T> SLANG_CUDA_CALL T _waveReadFirst(WarpMask mask, T val) {
  return __shfl(val, __ffs(geozl_ballot(mask, 1)) - 1, 32);
}
template <typename T> SLANG_CUDA_CALL T _waveMax(WarpMask mask, T val) {
  T acc = val;
  for (uint32_t r = geozl_ballot(mask, 1); r; r &= r - 1) {
    const T v = __shfl(val, __ffs(r) - 1, 32);
    acc = acc < v ? v : acc;
  }
  return acc;
}
SLANG_CUDA_CALL uint4 _waveShuffleMultiple(WarpMask, uint4 v, int lane) {
  return make_uint4(__shfl(v.x, lane, 32), __shfl(v.y, lane, 32),
                    __shfl(v.z, lane, 32), __shfl(v.w, lane, 32));
}
SLANG_CUDA_CALL uint3 _waveShuffleMultiple(WarpMask, uint3 v, int lane) {
  return make_uint3(__shfl(v.x, lane, 32), __shfl(v.y, lane, 32),
                    __shfl(v.z, lane, 32));
}
SLANG_CUDA_CALL uint3 make_uint3(uint v) { return make_uint3(v, v, v); }
// Slang writes blockIdx * blockDim + threadIdx, which HIP's built-in types lack.
SLANG_CUDA_CALL uint3 geozl_thread_id() {
  return make_uint3(blockIdx.x * blockDim.x + threadIdx.x,
                    blockIdx.y * blockDim.y + threadIdx.y,
                    blockIdx.z * blockDim.z + threadIdx.z);
}
SLANG_CUDA_CALL uint32_t U32_max(uint32_t a, uint32_t b) {
  return a > b ? a : b;
}
SLANG_CUDA_CALL int32_t I32_max(int32_t a, int32_t b) { return a > b ? a : b; }
SLANG_CUDA_CALL uint32_t U32_reversebits(uint32_t v) {
  return __builtin_bitreverse32(v);
}
SLANG_CUDA_CALL uint32_t U32_firstbithigh(uint32_t v) {
  if ((int32_t)v < 0)
    v = ~v;
  return v == 0 ? ~0u : 31 - __clz(v);
}

struct zstdgpu_OffsetAndSize_0
{
    uint offs_0;
    uint size_0;
};

struct zstdgpu_ComputeDestBlockOffsets_Consts_0
{
    uint tgOffset_0;
    uint workItemCount_0;
    uint frameCount_0;
};

struct GlobalParams_0
{
    RWStructuredBuffer<uint> ZstdInOutBlockDestOffs_0;
    StructuredBuffer<uint> ZstdInBlockSizePrefix_0;
    StructuredBuffer<uint> ZstdInPerFrameBlockCountAll_0;
    StructuredBuffer<zstdgpu_OffsetAndSize_0> ZstdInUnCompressedFramesRefs_0;
    StructuredBuffer<zstdgpu_ComputeDestBlockOffsets_Consts_0> ZstdConstants_ComputeDestBlockOffsets_Buffer_0;
};

extern "C" { __constant__ GlobalParams_0 SLANG_globalParams; }
#define globalParams_0 (&SLANG_globalParams)
static __device__ zstdgpu_OffsetAndSize_0 slang_ldg_0(zstdgpu_OffsetAndSize_0 * ptr_0)
{
    uint _S1 = __ldg(&ptr_0->offs_0);
    uint _S2 = __ldg(&ptr_0->size_0);
    zstdgpu_OffsetAndSize_0 _S3 = { _S1, _S2 };
    return _S3;
}

static __device__ zstdgpu_ComputeDestBlockOffsets_Consts_0 slang_ldg_1(zstdgpu_ComputeDestBlockOffsets_Consts_0 * ptr_1)
{
    uint _S4 = __ldg(&ptr_1->tgOffset_0);
    uint _S5 = __ldg(&ptr_1->workItemCount_0);
    uint _S6 = __ldg(&ptr_1->frameCount_0);
    zstdgpu_ComputeDestBlockOffsets_Consts_0 _S7 = { _S4, _S5, _S6 };
    return _S7;
}

static __device__ uint zstdgpu_ConvertTo32BitGroupId_0(uint2  groupId_0, uint tgOffset_1)
{
    return tgOffset_1 + (((groupId_0.y) << 15U) + groupId_0.x);
}

static __device__ uint zstdgpu_BinarySearch_0(StructuredBuffer<uint> sortedSequence_0, uint start_0, uint count_0, uint threadId_0)
{
    uint rangeBase_0 = start_0;
    uint rangeSize_0 = count_0;
    for(;;)
    {
        if(rangeSize_0 > 1U)
        {
        }
        else
        {
            break;
        }
        uint rangeTest_0 = rangeSize_0 >> int(1);
        uint rangeNext_0 = rangeBase_0 + rangeTest_0;
        uint _S8 = __ldg((&(sortedSequence_0)[rangeNext_0]));
        if(threadId_0 < _S8)
        {
        }
        else
        {
            rangeBase_0 = rangeNext_0;
        }
        rangeSize_0 = rangeSize_0 - rangeTest_0;
    }
    return rangeBase_0;
}

struct zstdgpu_ComputeDestBlockOffsets_SRT_0
{
    RWStructuredBuffer<uint> inoutBlockDestOffs_0;
    StructuredBuffer<uint> inBlockSizePrefix_0;
    StructuredBuffer<uint> inPerFrameBlockCountAll_0;
    StructuredBuffer<zstdgpu_OffsetAndSize_0> inUnCompressedFramesRefs_0;
    uint tgOffset_2;
    uint workItemCount_1;
    uint frameCount_1;
};

extern "C" __global__ void ComputeDestBlockOffsets()
{
    uint2  _S9 = uint2 {blockIdx.x, blockIdx.y};
    uint _S10 = threadIdx.x;
    zstdgpu_ComputeDestBlockOffsets_SRT_0 srt_0;
    (&srt_0)->inoutBlockDestOffs_0 = globalParams_0->ZstdInOutBlockDestOffs_0;
    (&srt_0)->inBlockSizePrefix_0 = globalParams_0->ZstdInBlockSizePrefix_0;
    (&srt_0)->inPerFrameBlockCountAll_0 = globalParams_0->ZstdInPerFrameBlockCountAll_0;
    (&srt_0)->inUnCompressedFramesRefs_0 = globalParams_0->ZstdInUnCompressedFramesRefs_0;
    zstdgpu_ComputeDestBlockOffsets_Consts_0 _S11 = slang_ldg_1((&(globalParams_0->ZstdConstants_ComputeDestBlockOffsets_Buffer_0)[int(0)]));
    (&srt_0)->tgOffset_2 = _S11.tgOffset_0;
    zstdgpu_ComputeDestBlockOffsets_Consts_0 _S12 = slang_ldg_1((&(globalParams_0->ZstdConstants_ComputeDestBlockOffsets_Buffer_0)[int(0)]));
    (&srt_0)->workItemCount_1 = _S12.workItemCount_0;
    zstdgpu_ComputeDestBlockOffsets_Consts_0 _S13 = slang_ldg_1((&(globalParams_0->ZstdConstants_ComputeDestBlockOffsets_Buffer_0)[int(0)]));
    (&srt_0)->frameCount_1 = _S13.frameCount_0;
    uint blockIdx_0 = zstdgpu_ConvertTo32BitGroupId_0(_S9, _S11.tgOffset_0) * 128U + _S10;
    if(blockIdx_0 >= (_S12.workItemCount_0))
    {
        return;
    }
    uint frameIdx_0 = zstdgpu_BinarySearch_0((&srt_0)->inPerFrameBlockCountAll_0, 0U, (&srt_0)->frameCount_1, blockIdx_0);
    uint _S14 = __ldg((&((&srt_0)->inPerFrameBlockCountAll_0)[frameIdx_0]));
    uint firstFrameBlockOffset_0;
    if(_S14 > 0U)
    {
        uint _S15 = __ldg((&((&srt_0)->inBlockSizePrefix_0)[_S14 - 1U]));
        firstFrameBlockOffset_0 = _S15;
    }
    else
    {
        firstFrameBlockOffset_0 = 0U;
    }
    uint blockOffset_0;
    if(blockIdx_0 > 0U)
    {
        uint _S16 = __ldg((&((&srt_0)->inBlockSizePrefix_0)[blockIdx_0 - 1U]));
        blockOffset_0 = _S16;
    }
    else
    {
        blockOffset_0 = 0U;
    }
    uint * _S17 = (&((&srt_0)->inoutBlockDestOffs_0)[blockIdx_0]);
    zstdgpu_OffsetAndSize_0 _S18 = slang_ldg_0((&((&srt_0)->inUnCompressedFramesRefs_0)[frameIdx_0]));
    *_S17 = _S18.offs_0 + blockOffset_0 - firstFrameBlockOffset_0;
    return;
}

