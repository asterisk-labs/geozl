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

struct zstdgpu_Counters_0
{
    uint FseHufW_0;
    uint FseLLen_0;
    uint FseOffs_0;
    uint FseMLen_0;
    uint DecompressLiteralsGroups_0;
    uint HUF_WgtStreams_0;
    uint Seq_Streams_DecodedItems_0;
    uint HUF_Streams_DecodedBytes_0;
    uint Seq_Streams_0;
    uint HUF_Streams_0;
    uint HufLit_0;
    uint RAW_Streams_0;
    uint RLE_Streams_0;
    uint Blocks_RAW_0;
    uint Blocks_RLE_0;
    uint Blocks_CMP_0;
    uint BlocksBytes_RAW_0;
    uint BlocksBytes_RLE_0;
    uint Frames_0;
    uint Frames_UncompressedByteSize_0;
    uint Frames_AcceptedUncompressedByteSize_0;
    uint Frames_RequestTooLarge_0;
};

struct zstdgpu_FinaliseSequenceOffsets_Consts_0
{
    uint tgOffset_0;
    uint workItemCount_0;
};

struct GlobalParams_0
{
    RWStructuredBuffer<uint> ZstdInOutDecompressedSequenceOffs_0;
    StructuredBuffer<zstdgpu_Counters_0> ZstdInCounters_0;
    StructuredBuffer<uint> ZstdInPerSeqStreamFinalOffset1_0;
    StructuredBuffer<uint> ZstdInPerSeqStreamFinalOffset2_0;
    StructuredBuffer<uint> ZstdInPerSeqStreamFinalOffset3_0;
    StructuredBuffer<uint> ZstdInPerSeqStreamSeqStart_0;
    StructuredBuffer<uint> ZstdInPerFrameBlockCountAll_0;
    StructuredBuffer<uint> ZstdInPerFrameSeqStreamMinIdx_0;
    StructuredBuffer<uint> ZstdInSeqStreamToBlockId_0;
    StructuredBuffer<zstdgpu_FinaliseSequenceOffsets_Consts_0> ZstdConstants_FinaliseSequenceOffsets_Buffer_0;
};

extern "C" { __constant__ GlobalParams_0 SLANG_globalParams; }
#define globalParams_0 (&SLANG_globalParams)
static __device__ zstdgpu_Counters_0 slang_ldg_0(zstdgpu_Counters_0 * ptr_0)
{
    uint _S1 = __ldg(&ptr_0->FseHufW_0);
    uint _S2 = __ldg(&ptr_0->FseLLen_0);
    uint _S3 = __ldg(&ptr_0->FseOffs_0);
    uint _S4 = __ldg(&ptr_0->FseMLen_0);
    uint _S5 = __ldg(&ptr_0->DecompressLiteralsGroups_0);
    uint _S6 = __ldg(&ptr_0->HUF_WgtStreams_0);
    uint _S7 = __ldg(&ptr_0->Seq_Streams_DecodedItems_0);
    uint _S8 = __ldg(&ptr_0->HUF_Streams_DecodedBytes_0);
    uint _S9 = __ldg(&ptr_0->Seq_Streams_0);
    uint _S10 = __ldg(&ptr_0->HUF_Streams_0);
    uint _S11 = __ldg(&ptr_0->HufLit_0);
    uint _S12 = __ldg(&ptr_0->RAW_Streams_0);
    uint _S13 = __ldg(&ptr_0->RLE_Streams_0);
    uint _S14 = __ldg(&ptr_0->Blocks_RAW_0);
    uint _S15 = __ldg(&ptr_0->Blocks_RLE_0);
    uint _S16 = __ldg(&ptr_0->Blocks_CMP_0);
    uint _S17 = __ldg(&ptr_0->BlocksBytes_RAW_0);
    uint _S18 = __ldg(&ptr_0->BlocksBytes_RLE_0);
    uint _S19 = __ldg(&ptr_0->Frames_0);
    uint _S20 = __ldg(&ptr_0->Frames_UncompressedByteSize_0);
    uint _S21 = __ldg(&ptr_0->Frames_AcceptedUncompressedByteSize_0);
    uint _S22 = __ldg(&ptr_0->Frames_RequestTooLarge_0);
    zstdgpu_Counters_0 _S23 = { _S1, _S2, _S3, _S4, _S5, _S6, _S7, _S8, _S9, _S10, _S11, _S12, _S13, _S14, _S15, _S16, _S17, _S18, _S19, _S20, _S21, _S22 };
    return _S23;
}

static __device__ zstdgpu_FinaliseSequenceOffsets_Consts_0 slang_ldg_1(zstdgpu_FinaliseSequenceOffsets_Consts_0 * ptr_1)
{
    uint _S24 = __ldg(&ptr_1->tgOffset_0);
    uint _S25 = __ldg(&ptr_1->workItemCount_0);
    zstdgpu_FinaliseSequenceOffsets_Consts_0 _S26 = { _S24, _S25 };
    return _S26;
}

static __device__ uint zstdgpu_ConvertTo32BitGroupId_0(uint2  groupId_0, uint tgOffset_1)
{
    return tgOffset_1 + (((groupId_0.y) << 15U) + groupId_0.x);
}

static __device__ uint zstdgpu_DecodeSeqRepeatOffsetEncoded_0(uint x_0)
{
    return x_0 & 536870912U;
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
        uint _S27 = __ldg((&(sortedSequence_0)[rangeNext_0]));
        if(threadId_0 < _S27)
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

static __device__ uint zstdgpu_DecodeSeqRepeatOffset_0(uint x_1)
{
    return (x_1 & 402653184U) >> 27U;
}

static __device__ uint zstdgpu_DecodeSeqRepeatOffsetSubtractedBytes_0(uint x_2)
{
    return ~(x_2 | 4160749568U);
}

static __device__ uint zstdgpu_DecodeSeqRepeatOffsetAndApplyPreviousOffsets_0(uint offset_0, uint prevOffs1_0, uint prevOffs2_0, uint prevOffs3_0)
{
    uint idx_0 = zstdgpu_DecodeSeqRepeatOffset_0(offset_0);
    uint cnt_0 = zstdgpu_DecodeSeqRepeatOffsetSubtractedBytes_0(offset_0);
    uint _S28;
    if(idx_0 == 3U)
    {
        _S28 = prevOffs3_0;
    }
    else
    {
        if(idx_0 == 2U)
        {
            _S28 = prevOffs2_0;
        }
        else
        {
            _S28 = prevOffs1_0;
        }
    }
    return _S28 - cnt_0;
}

struct zstdgpu_FinaliseSequenceOffsets_SRT_0
{
    RWStructuredBuffer<uint> inoutDecompressedSequenceOffs_0;
    StructuredBuffer<zstdgpu_Counters_0> inCounters_0;
    StructuredBuffer<uint> inPerSeqStreamFinalOffset1_0;
    StructuredBuffer<uint> inPerSeqStreamFinalOffset2_0;
    StructuredBuffer<uint> inPerSeqStreamFinalOffset3_0;
    StructuredBuffer<uint> inPerSeqStreamSeqStart_0;
    StructuredBuffer<uint> inPerFrameBlockCountAll_0;
    StructuredBuffer<uint> inPerFrameSeqStreamMinIdx_0;
    StructuredBuffer<uint> inSeqStreamToBlockId_0;
    uint tgOffset_2;
    uint workItemCount_1;
};

static __device__ void zstdgpu_ShaderEntry_FinaliseSequenceOffsets_0(zstdgpu_FinaliseSequenceOffsets_SRT_0 * srt_0, uint threadId_1)
{
    zstdgpu_Counters_0 _S29 = slang_ldg_0((&(srt_0->inCounters_0)[int(0)]));
    zstdgpu_Counters_0 _S30 = slang_ldg_0((&(srt_0->inCounters_0)[int(0)]));
    if(threadId_1 >= (_S29.Seq_Streams_DecodedItems_0))
    {
        return;
    }
    uint * _S31 = (&(srt_0->inoutDecompressedSequenceOffs_0)[threadId_1]);
    uint offset_1 = *_S31;
    uint offset_2;
    if((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(*_S31)) > 0U)
    {
        zstdgpu_Counters_0 _S32 = slang_ldg_0((&(srt_0->inCounters_0)[int(0)]));
        uint seqStreamIdx_0 = zstdgpu_BinarySearch_0(srt_0->inPerSeqStreamSeqStart_0, 0U, _S32.Seq_Streams_0, threadId_1);
        uint _S33 = __ldg((&(srt_0->inSeqStreamToBlockId_0)[seqStreamIdx_0]));
        uint _S34 = __ldg((&(srt_0->inPerFrameSeqStreamMinIdx_0)[zstdgpu_BinarySearch_0(srt_0->inPerFrameBlockCountAll_0, 0U, _S30.Frames_0, _S33)]));
        uint offset2_0;
        uint offset3_0;
        if(_S34 != seqStreamIdx_0)
        {
            uint prevSeqStreamIdx_0 = seqStreamIdx_0 - 1U;
            uint _S35 = __ldg((&(srt_0->inPerSeqStreamFinalOffset1_0)[prevSeqStreamIdx_0]));
            uint _S36 = __ldg((&(srt_0->inPerSeqStreamFinalOffset2_0)[prevSeqStreamIdx_0]));
            uint _S37 = __ldg((&(srt_0->inPerSeqStreamFinalOffset3_0)[prevSeqStreamIdx_0]));
            offset_2 = _S35;
            offset2_0 = _S36;
            offset3_0 = _S37;
        }
        else
        {
            offset_2 = 4U;
            offset2_0 = 7U;
            offset3_0 = 11U;
        }
        offset_2 = zstdgpu_DecodeSeqRepeatOffsetAndApplyPreviousOffsets_0(offset_1, offset_2, offset2_0, offset3_0);
    }
    else
    {
        offset_2 = offset_1;
    }
    *(&(srt_0->inoutDecompressedSequenceOffs_0)[threadId_1]) = offset_2 - 3U;
    return;
}

extern "C" __global__ void FinaliseSequenceOffsets()
{
    uint2  _S38 = uint2 {blockIdx.x, blockIdx.y};
    uint _S39 = threadIdx.x;
    zstdgpu_FinaliseSequenceOffsets_SRT_0 srt_1;
    (&srt_1)->inoutDecompressedSequenceOffs_0 = globalParams_0->ZstdInOutDecompressedSequenceOffs_0;
    (&srt_1)->inCounters_0 = globalParams_0->ZstdInCounters_0;
    (&srt_1)->inPerSeqStreamFinalOffset1_0 = globalParams_0->ZstdInPerSeqStreamFinalOffset1_0;
    (&srt_1)->inPerSeqStreamFinalOffset2_0 = globalParams_0->ZstdInPerSeqStreamFinalOffset2_0;
    (&srt_1)->inPerSeqStreamFinalOffset3_0 = globalParams_0->ZstdInPerSeqStreamFinalOffset3_0;
    (&srt_1)->inPerSeqStreamSeqStart_0 = globalParams_0->ZstdInPerSeqStreamSeqStart_0;
    (&srt_1)->inPerFrameBlockCountAll_0 = globalParams_0->ZstdInPerFrameBlockCountAll_0;
    (&srt_1)->inPerFrameSeqStreamMinIdx_0 = globalParams_0->ZstdInPerFrameSeqStreamMinIdx_0;
    (&srt_1)->inSeqStreamToBlockId_0 = globalParams_0->ZstdInSeqStreamToBlockId_0;
    zstdgpu_FinaliseSequenceOffsets_Consts_0 _S40 = slang_ldg_1((&(globalParams_0->ZstdConstants_FinaliseSequenceOffsets_Buffer_0)[int(0)]));
    (&srt_1)->tgOffset_2 = _S40.tgOffset_0;
    zstdgpu_FinaliseSequenceOffsets_Consts_0 _S41 = slang_ldg_1((&(globalParams_0->ZstdConstants_FinaliseSequenceOffsets_Buffer_0)[int(0)]));
    (&srt_1)->workItemCount_1 = _S41.workItemCount_0;
    zstdgpu_ShaderEntry_FinaliseSequenceOffsets_0(&srt_1, _S39 + zstdgpu_ConvertTo32BitGroupId_0(_S38, _S40.tgOffset_0) * 256U);
    return;
}

