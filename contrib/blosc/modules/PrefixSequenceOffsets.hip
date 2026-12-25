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

struct zstdgpu_PrefixSequenceOffsets_Consts_0
{
    uint tgOffset_0;
    uint workItemCount_0;
    uint frameCount_0;
};

struct GlobalParams_0
{
    RWStructuredBuffer<uint> ZstdInOutPerSeqStreamFinalOffset1_0;
    RWStructuredBuffer<uint> ZstdInOutPerSeqStreamFinalOffset2_0;
    RWStructuredBuffer<uint> ZstdInOutPerSeqStreamFinalOffset3_0;
    RWStructuredBuffer<uint> ZstdInOutPerSeqStreamFinalOffset1Lookback_0;
    RWStructuredBuffer<uint> ZstdInOutPerSeqStreamFinalOffset2Lookback_0;
    RWStructuredBuffer<uint> ZstdInOutPerSeqStreamFinalOffset3Lookback_0;
    StructuredBuffer<uint> ZstdInPerFrameSeqStreamMinIdx_0;
    StructuredBuffer<uint> ZstdInPerFrameBlockCountAll_0;
    StructuredBuffer<uint> ZstdInSeqStreamToBlockId_0;
    StructuredBuffer<zstdgpu_Counters_0> ZstdInCounters_0;
    StructuredBuffer<zstdgpu_PrefixSequenceOffsets_Consts_0> ZstdConstants_PrefixSequenceOffsets_Buffer_0;
};

extern "C" { __constant__ GlobalParams_0 SLANG_globalParams; }
#define globalParams_0 (&SLANG_globalParams)
static __device__ uint WaveGetActiveMask_0(uint _S1)
{
    return geozl_ballot(_S1, 1);
}

static __device__ uint3  WaveReadLaneAt_0(uint3  value_0, int lane_0, uint _S2)
{
    uint3  _S3 = (_waveShuffleMultiple((WaveGetActiveMask_0(_S2)), (value_0), (lane_0)));
    return _S3;
}

static __device__ uint WaveReadLaneAt_1(uint value_1, int lane_1, uint _S4)
{
    uint _S5 = (__shfl_sync((WaveGetActiveMask_0(_S4)), (value_1), (lane_1)));
    return _S5;
}

static __device__ uint WaveReadLaneFirst_0(uint expr_0, uint _S6)
{
    uint _S7 = (_waveReadFirst((WaveGetActiveMask_0(_S6)), (expr_0)));
    return _S7;
}

static __device__ zstdgpu_Counters_0 slang_ldg_0(zstdgpu_Counters_0 * ptr_0)
{
    uint _S8 = __ldg(&ptr_0->FseHufW_0);
    uint _S9 = __ldg(&ptr_0->FseLLen_0);
    uint _S10 = __ldg(&ptr_0->FseOffs_0);
    uint _S11 = __ldg(&ptr_0->FseMLen_0);
    uint _S12 = __ldg(&ptr_0->DecompressLiteralsGroups_0);
    uint _S13 = __ldg(&ptr_0->HUF_WgtStreams_0);
    uint _S14 = __ldg(&ptr_0->Seq_Streams_DecodedItems_0);
    uint _S15 = __ldg(&ptr_0->HUF_Streams_DecodedBytes_0);
    uint _S16 = __ldg(&ptr_0->Seq_Streams_0);
    uint _S17 = __ldg(&ptr_0->HUF_Streams_0);
    uint _S18 = __ldg(&ptr_0->HufLit_0);
    uint _S19 = __ldg(&ptr_0->RAW_Streams_0);
    uint _S20 = __ldg(&ptr_0->RLE_Streams_0);
    uint _S21 = __ldg(&ptr_0->Blocks_RAW_0);
    uint _S22 = __ldg(&ptr_0->Blocks_RLE_0);
    uint _S23 = __ldg(&ptr_0->Blocks_CMP_0);
    uint _S24 = __ldg(&ptr_0->BlocksBytes_RAW_0);
    uint _S25 = __ldg(&ptr_0->BlocksBytes_RLE_0);
    uint _S26 = __ldg(&ptr_0->Frames_0);
    uint _S27 = __ldg(&ptr_0->Frames_UncompressedByteSize_0);
    uint _S28 = __ldg(&ptr_0->Frames_AcceptedUncompressedByteSize_0);
    uint _S29 = __ldg(&ptr_0->Frames_RequestTooLarge_0);
    zstdgpu_Counters_0 _S30 = { _S8, _S9, _S10, _S11, _S12, _S13, _S14, _S15, _S16, _S17, _S18, _S19, _S20, _S21, _S22, _S23, _S24, _S25, _S26, _S27, _S28, _S29 };
    return _S30;
}

static __device__ zstdgpu_PrefixSequenceOffsets_Consts_0 slang_ldg_1(zstdgpu_PrefixSequenceOffsets_Consts_0 * ptr_1)
{
    uint _S31 = __ldg(&ptr_1->tgOffset_0);
    uint _S32 = __ldg(&ptr_1->workItemCount_0);
    uint _S33 = __ldg(&ptr_1->frameCount_0);
    zstdgpu_PrefixSequenceOffsets_Consts_0 _S34 = { _S31, _S32, _S33 };
    return _S34;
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
        uint _S35 = __ldg((&(sortedSequence_0)[rangeNext_0]));
        if(threadId_0 < _S35)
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

static __device__ uint zstdgpu_DecodeSeqRepeatOffsetEncoded_0(uint x_0)
{
    return x_0 & 536870912U;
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
    uint _S36;
    if(idx_0 == 3U)
    {
        _S36 = prevOffs3_0;
    }
    else
    {
        if(idx_0 == 2U)
        {
            _S36 = prevOffs2_0;
        }
        else
        {
            _S36 = prevOffs1_0;
        }
    }
    return _S36 - cnt_0;
}

static __device__ void zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(uint * offset1_0, uint * offset2_0, uint * offset3_0, uint nonZeroPrevOffset1_0, uint nonZeroPrevOffset2_0, uint nonZeroPrevOffset3_0)
{
    if((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(*offset1_0)) > 0U)
    {
        *offset1_0 = zstdgpu_DecodeSeqRepeatOffsetAndApplyPreviousOffsets_0(*offset1_0, nonZeroPrevOffset1_0, nonZeroPrevOffset2_0, nonZeroPrevOffset3_0);
    }
    else
    {
        if((*offset1_0) == 0U)
        {
            *offset1_0 = nonZeroPrevOffset1_0;
        }
    }
    if((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(*offset2_0)) > 0U)
    {
        *offset2_0 = zstdgpu_DecodeSeqRepeatOffsetAndApplyPreviousOffsets_0(*offset2_0, nonZeroPrevOffset1_0, nonZeroPrevOffset2_0, nonZeroPrevOffset3_0);
    }
    else
    {
        if((*offset2_0) == 0U)
        {
            *offset2_0 = nonZeroPrevOffset2_0;
        }
    }
    if((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(*offset3_0)) > 0U)
    {
        *offset3_0 = zstdgpu_DecodeSeqRepeatOffsetAndApplyPreviousOffsets_0(*offset3_0, nonZeroPrevOffset1_0, nonZeroPrevOffset2_0, nonZeroPrevOffset3_0);
    }
    else
    {
        if((*offset3_0) == 0U)
        {
            *offset3_0 = nonZeroPrevOffset3_0;
        }
    }
    return;
}

static __device__ uint WaveActiveCountBits_0(bool value_2, uint _S37)
{
    uint _S38 = (__popc(__ballot_sync((WaveGetActiveMask_0(_S37)), (value_2))));
    return _S38;
}

static __device__ uint zstdgpu_Encode30BitLookbackFull_0(uint x_3)
{
    return (x_3 & 1073741823U) | 2147483648U;
}

static __device__ bool WaveActiveAnyTrue_0(bool condition_0, uint _S39)
{
    bool _S40 = ((__any_sync((WaveGetActiveMask_0(_S39)), (condition_0)) != 0));
    return _S40;
}

static __device__ uint zstdgpu_Encode30BitLookbackSelf_0(uint x_4)
{
    return (x_4 & 1073741823U) | 1073741824U;
}

static __device__ bool WaveIsFirstLane_0(uint _S41)
{
    uint _S42 = WaveGetActiveMask_0(_S41);
    bool _S43 = ((((_S42) & -(_S42)) == (WarpMask(1) << _getLaneId())));
    return _S43;
}

static __device__ uint zstdgpu_Decode30BitLookbackFlags_0(uint x_5)
{
    return x_5 & 3221225472U;
}

static __device__ uint zstdgpu_Decode30BitLookbackValue_0(uint x_6)
{
    return x_6 & 1073741823U;
}

static __device__ uint zstdgpu_Check30BitLookbackFull_0(uint flags_0)
{
    uint _S44;
    if(flags_0 == 2147483648U)
    {
        _S44 = 1U;
    }
    else
    {
        _S44 = 0U;
    }
    return _S44;
}

struct zstdgpu_PrefixSequenceOffsets_SRT_0
{
    RWStructuredBuffer<uint> inoutPerSeqStreamFinalOffset1_0;
    RWStructuredBuffer<uint> inoutPerSeqStreamFinalOffset2_0;
    RWStructuredBuffer<uint> inoutPerSeqStreamFinalOffset3_0;
    RWStructuredBuffer<uint> inoutPerSeqStreamFinalOffset1Lookback_0;
    RWStructuredBuffer<uint> inoutPerSeqStreamFinalOffset2Lookback_0;
    RWStructuredBuffer<uint> inoutPerSeqStreamFinalOffset3Lookback_0;
    StructuredBuffer<uint> inPerFrameSeqStreamMinIdx_0;
    StructuredBuffer<uint> inPerFrameBlockCountAll_0;
    StructuredBuffer<uint> inSeqStreamToBlockId_0;
    StructuredBuffer<zstdgpu_Counters_0> inCounters_0;
    uint tgOffset_2;
    uint workItemCount_1;
    uint frameCount_1;
};

extern "C" __global__ void PrefixSequenceOffsets()
{
    uint _S45 = 0U;
    uint2  _S46 = uint2 {blockIdx.x, blockIdx.y};
    uint _S47 = threadIdx.x;
    uint _S48 = __ballot_sync(4294967295U, true);
    zstdgpu_PrefixSequenceOffsets_SRT_0 srt_0;
    (&srt_0)->inoutPerSeqStreamFinalOffset1_0 = globalParams_0->ZstdInOutPerSeqStreamFinalOffset1_0;
    (&srt_0)->inoutPerSeqStreamFinalOffset2_0 = globalParams_0->ZstdInOutPerSeqStreamFinalOffset2_0;
    (&srt_0)->inoutPerSeqStreamFinalOffset3_0 = globalParams_0->ZstdInOutPerSeqStreamFinalOffset3_0;
    (&srt_0)->inoutPerSeqStreamFinalOffset1Lookback_0 = globalParams_0->ZstdInOutPerSeqStreamFinalOffset1Lookback_0;
    (&srt_0)->inoutPerSeqStreamFinalOffset2Lookback_0 = globalParams_0->ZstdInOutPerSeqStreamFinalOffset2Lookback_0;
    (&srt_0)->inoutPerSeqStreamFinalOffset3Lookback_0 = globalParams_0->ZstdInOutPerSeqStreamFinalOffset3Lookback_0;
    (&srt_0)->inPerFrameSeqStreamMinIdx_0 = globalParams_0->ZstdInPerFrameSeqStreamMinIdx_0;
    (&srt_0)->inPerFrameBlockCountAll_0 = globalParams_0->ZstdInPerFrameBlockCountAll_0;
    (&srt_0)->inSeqStreamToBlockId_0 = globalParams_0->ZstdInSeqStreamToBlockId_0;
    (&srt_0)->inCounters_0 = globalParams_0->ZstdInCounters_0;
    zstdgpu_PrefixSequenceOffsets_Consts_0 _S49 = slang_ldg_1((&(globalParams_0->ZstdConstants_PrefixSequenceOffsets_Buffer_0)[int(0)]));
    (&srt_0)->tgOffset_2 = _S49.tgOffset_0;
    zstdgpu_PrefixSequenceOffsets_Consts_0 _S50 = slang_ldg_1((&(globalParams_0->ZstdConstants_PrefixSequenceOffsets_Buffer_0)[int(0)]));
    (&srt_0)->workItemCount_1 = _S50.workItemCount_0;
    zstdgpu_PrefixSequenceOffsets_Consts_0 _S51 = slang_ldg_1((&(globalParams_0->ZstdConstants_PrefixSequenceOffsets_Buffer_0)[int(0)]));
    (&srt_0)->frameCount_1 = _S51.frameCount_0;
    uint i_0 = zstdgpu_ConvertTo32BitGroupId_0(_S46, _S49.tgOffset_0) * 32U + _S47;
    uint _S52 = ((warpSize));
    uint _S53 = (U32_min((32U), (_S52)));
    uint _S54 = i_0 / _S53;
    uint _S55 = WaveReadLaneFirst_0(_S54, _S48);
    uint _S56 = i_0 % _S53;
    zstdgpu_Counters_0 _S57 = slang_ldg_0((&((&srt_0)->inCounters_0)[int(0)]));
    bool _S58 = i_0 >= (_S57.Seq_Streams_0);
    uint _S59 = __ballot_sync(_S48, _S58);
    if(_S58)
    {
        return;
    }
    else
    {
        uint _S60 = __ballot_sync(_S48, true);
        _S45 = _S60;
    }
    uint _S61 = __ldg((&((&srt_0)->inSeqStreamToBlockId_0)[i_0]));
    uint _S62 = __ldg((&((&srt_0)->inPerFrameSeqStreamMinIdx_0)[zstdgpu_BinarySearch_0((&srt_0)->inPerFrameBlockCountAll_0, 0U, (&srt_0)->frameCount_1, _S61)]));
    uint3  o_0 = make_uint3 (*(&((&srt_0)->inoutPerSeqStreamFinalOffset1_0)[i_0]), *(&((&srt_0)->inoutPerSeqStreamFinalOffset2_0)[i_0]), *(&((&srt_0)->inoutPerSeqStreamFinalOffset3_0)[i_0]));
    bool _S63 = _S62 != 4294967295U;
    uint _S64 = __ballot_sync(_S45, _S63);
    bool isFirstSequenceStreamInFrame_0;
    uint _S65;
    if(_S63)
    {
        bool _S66 = _S62 == i_0;
        uint _S67 = __ballot_sync(_S45, true);
        isFirstSequenceStreamInFrame_0 = _S66;
        _S65 = _S67;
    }
    else
    {
        uint _S68 = __ballot_sync(_S45, true);
        isFirstSequenceStreamInFrame_0 = false;
        _S65 = _S68;
    }
    uint _S69 = __ballot_sync(_S65, isFirstSequenceStreamInFrame_0);
    if(isFirstSequenceStreamInFrame_0)
    {
        uint3  b_0 = make_uint3 (1U, 4U, 8U) + make_uint3 (3U);
        zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&((&o_0)->x), &((&o_0)->y), &((&o_0)->z), b_0.x, b_0.y, b_0.z);
        uint _S70 = __ballot_sync(_S65, true);
        _S65 = _S70;
    }
    else
    {
        uint _S71 = __ballot_sync(_S65, true);
        _S65 = _S71;
    }
    uint _S72 = WaveActiveCountBits_0(true, _S65);
    uint lastLocalIndex_0 = _S72 - 1U;
    uint offsetOR_0 = ((o_0.x) | (o_0.y)) | (o_0.z);
    uint3  lastLaneSelfResult_0 = o_0;
    uint _S73 = WaveReadLaneAt_1(offsetOR_0, int(lastLocalIndex_0), _S65);
    bool _S74 = 0U == (zstdgpu_DecodeSeqRepeatOffsetEncoded_0(_S73));
    uint _S75 = __ballot_sync(_S65, _S74);
    bool needsPropagationAfterLookback_0;
    uint prevBlockIndex_0;
    if(_S74)
    {
        bool _S76 = (zstdgpu_DecodeSeqRepeatOffsetEncoded_0(offsetOR_0)) > 0U;
        uint _S77 = (_getLaneId());
        bool _S78 = _S77 == lastLocalIndex_0;
        uint _S79 = __ballot_sync(_S75, _S78);
        if(_S78)
        {
            uint _S80 = atomicCAS((&((&srt_0)->inoutPerSeqStreamFinalOffset1Lookback_0)[_S55]), 0U, zstdgpu_Encode30BitLookbackFull_0(o_0.x));
            uint _S81 = atomicCAS((&((&srt_0)->inoutPerSeqStreamFinalOffset2Lookback_0)[_S55]), 0U, zstdgpu_Encode30BitLookbackFull_0(o_0.y));
            uint _S82 = atomicCAS((&((&srt_0)->inoutPerSeqStreamFinalOffset3Lookback_0)[_S55]), 0U, zstdgpu_Encode30BitLookbackFull_0(o_0.z));
            uint _S83 = __ballot_sync(_S75, true);
        }
        else
        {
            uint _S84 = __ballot_sync(_S75, true);
        }
        uint _S85 = __ballot_sync(_S65, true);
        needsPropagationAfterLookback_0 = _S76;
        _S65 = _S85;
    }
    else
    {
        uint _S86 = _S65 & (~_S75);
        uint3  p_0 = o_0;
        bool _S87 = _S53 >= 2U;
        uint _S88 = __ballot_sync(_S86, _S87);
        if(_S87)
        {
            bool _S89 = WaveActiveAnyTrue_0((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_0.x) | (p_0.y)) | (p_0.z))) > 0U, _S88);
            uint _S90 = __ballot_sync(_S88, _S89);
            if(_S89)
            {
                uint _S91 = (_getLaneId());
                uint3  _S92 = WaveReadLaneAt_0(p_0, int(((_S91 & 4294967294U) | 0U) ^ 0U), _S90);
                uint _S93 = (_getLaneId());
                bool _S94 = bool(_S93 & 1U);
                uint _S95 = __ballot_sync(_S90, _S94);
                if(_S94)
                {
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&((&p_0)->x), &((&p_0)->y), &((&p_0)->z), _S92.x, _S92.y, _S92.z);
                    uint _S96 = __ballot_sync(_S90, true);
                }
                else
                {
                    uint _S97 = __ballot_sync(_S90, true);
                }
                uint _S98 = __ballot_sync(_S88, true);
            }
            else
            {
                uint _S99 = __ballot_sync(_S88, true);
            }
            uint _S100 = __ballot_sync(_S86, true);
            prevBlockIndex_0 = _S100;
        }
        else
        {
            uint _S101 = __ballot_sync(_S86, true);
            prevBlockIndex_0 = _S101;
        }
        bool _S102 = _S53 >= 4U;
        uint _S103 = __ballot_sync(prevBlockIndex_0, _S102);
        if(_S102)
        {
            bool _S104 = WaveActiveAnyTrue_0((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_0.x) | (p_0.y)) | (p_0.z))) > 0U, _S103);
            uint _S105 = __ballot_sync(_S103, _S104);
            if(_S104)
            {
                uint _S106 = (_getLaneId());
                uint3  _S107 = WaveReadLaneAt_0(p_0, int(((_S106 & 4294967292U) | 1U) ^ 0U), _S105);
                uint _S108 = (_getLaneId());
                bool _S109 = bool(_S108 & 2U);
                uint _S110 = __ballot_sync(_S105, _S109);
                if(_S109)
                {
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&((&p_0)->x), &((&p_0)->y), &((&p_0)->z), _S107.x, _S107.y, _S107.z);
                    uint _S111 = __ballot_sync(_S105, true);
                }
                else
                {
                    uint _S112 = __ballot_sync(_S105, true);
                }
                uint _S113 = __ballot_sync(_S103, true);
            }
            else
            {
                uint _S114 = __ballot_sync(_S103, true);
            }
            uint _S115 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S115;
        }
        else
        {
            uint _S116 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S116;
        }
        bool _S117 = _S53 >= 8U;
        uint _S118 = __ballot_sync(prevBlockIndex_0, _S117);
        if(_S117)
        {
            bool _S119 = WaveActiveAnyTrue_0((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_0.x) | (p_0.y)) | (p_0.z))) > 0U, _S118);
            uint _S120 = __ballot_sync(_S118, _S119);
            if(_S119)
            {
                uint _S121 = (_getLaneId());
                uint3  _S122 = WaveReadLaneAt_0(p_0, int(((_S121 & 4294967288U) | 3U) ^ 0U), _S120);
                uint _S123 = (_getLaneId());
                bool _S124 = bool(_S123 & 4U);
                uint _S125 = __ballot_sync(_S120, _S124);
                if(_S124)
                {
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&((&p_0)->x), &((&p_0)->y), &((&p_0)->z), _S122.x, _S122.y, _S122.z);
                    uint _S126 = __ballot_sync(_S120, true);
                }
                else
                {
                    uint _S127 = __ballot_sync(_S120, true);
                }
                uint _S128 = __ballot_sync(_S118, true);
            }
            else
            {
                uint _S129 = __ballot_sync(_S118, true);
            }
            uint _S130 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S130;
        }
        else
        {
            uint _S131 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S131;
        }
        bool _S132 = _S53 >= 16U;
        uint _S133 = __ballot_sync(prevBlockIndex_0, _S132);
        if(_S132)
        {
            bool _S134 = WaveActiveAnyTrue_0((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_0.x) | (p_0.y)) | (p_0.z))) > 0U, _S133);
            uint _S135 = __ballot_sync(_S133, _S134);
            if(_S134)
            {
                uint _S136 = (_getLaneId());
                uint3  _S137 = WaveReadLaneAt_0(p_0, int(((_S136 & 4294967280U) | 7U) ^ 0U), _S135);
                uint _S138 = (_getLaneId());
                bool _S139 = bool(_S138 & 8U);
                uint _S140 = __ballot_sync(_S135, _S139);
                if(_S139)
                {
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&((&p_0)->x), &((&p_0)->y), &((&p_0)->z), _S137.x, _S137.y, _S137.z);
                    uint _S141 = __ballot_sync(_S135, true);
                }
                else
                {
                    uint _S142 = __ballot_sync(_S135, true);
                }
                uint _S143 = __ballot_sync(_S133, true);
            }
            else
            {
                uint _S144 = __ballot_sync(_S133, true);
            }
            uint _S145 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S145;
        }
        else
        {
            uint _S146 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S146;
        }
        bool _S147 = _S53 >= 32U;
        uint _S148 = __ballot_sync(prevBlockIndex_0, _S147);
        if(_S147)
        {
            bool _S149 = WaveActiveAnyTrue_0((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_0.x) | (p_0.y)) | (p_0.z))) > 0U, _S148);
            uint _S150 = __ballot_sync(_S148, _S149);
            if(_S149)
            {
                uint _S151 = (_getLaneId());
                uint3  _S152 = WaveReadLaneAt_0(p_0, int(((_S151 & 4294967264U) | 15U) ^ 0U), _S150);
                uint _S153 = (_getLaneId());
                bool _S154 = bool(_S153 & 16U);
                uint _S155 = __ballot_sync(_S150, _S154);
                if(_S154)
                {
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&((&p_0)->x), &((&p_0)->y), &((&p_0)->z), _S152.x, _S152.y, _S152.z);
                    uint _S156 = __ballot_sync(_S150, true);
                }
                else
                {
                    uint _S157 = __ballot_sync(_S150, true);
                }
                uint _S158 = __ballot_sync(_S148, true);
            }
            else
            {
                uint _S159 = __ballot_sync(_S148, true);
            }
            uint _S160 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S160;
        }
        else
        {
            uint _S161 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S161;
        }
        bool needsPropagationAfterLookback_1 = (zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_0.x) | (p_0.y)) | (p_0.z))) > 0U;
        bool _S162 = WaveActiveAnyTrue_0(needsPropagationAfterLookback_1, prevBlockIndex_0);
        bool _S163 = _S162 == false;
        uint _S164 = __ballot_sync(prevBlockIndex_0, _S163);
        if(_S163)
        {
            *(&((&srt_0)->inoutPerSeqStreamFinalOffset1_0)[i_0]) = p_0.x;
            *(&((&srt_0)->inoutPerSeqStreamFinalOffset2_0)[i_0]) = p_0.y;
            *(&((&srt_0)->inoutPerSeqStreamFinalOffset3_0)[i_0]) = p_0.z;
            uint _S165 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S165;
        }
        else
        {
            uint _S166 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S166;
        }
        uint _S167 = (_getLaneId());
        bool _S168 = _S167 == lastLocalIndex_0;
        uint _S169 = __ballot_sync(prevBlockIndex_0, _S168);
        if(_S168)
        {
            uint _S170 = __ballot_sync(_S169, needsPropagationAfterLookback_1);
            if(needsPropagationAfterLookback_1)
            {
                *&((&lastLaneSelfResult_0)->x) = zstdgpu_Encode30BitLookbackSelf_0(p_0.x);
                *&((&lastLaneSelfResult_0)->y) = zstdgpu_Encode30BitLookbackSelf_0(p_0.y);
                *&((&lastLaneSelfResult_0)->z) = zstdgpu_Encode30BitLookbackSelf_0(p_0.z);
                uint _S171 = atomicCAS((&((&srt_0)->inoutPerSeqStreamFinalOffset1Lookback_0)[_S55]), 0U, lastLaneSelfResult_0.x);
                uint _S172 = atomicCAS((&((&srt_0)->inoutPerSeqStreamFinalOffset2Lookback_0)[_S55]), 0U, lastLaneSelfResult_0.y);
                uint _S173 = atomicCAS((&((&srt_0)->inoutPerSeqStreamFinalOffset3Lookback_0)[_S55]), 0U, lastLaneSelfResult_0.z);
                uint _S174 = __ballot_sync(_S169, true);
            }
            else
            {
                uint _S175 = atomicCAS((&((&srt_0)->inoutPerSeqStreamFinalOffset1Lookback_0)[_S55]), 0U, zstdgpu_Encode30BitLookbackFull_0(p_0.x));
                uint _S176 = atomicCAS((&((&srt_0)->inoutPerSeqStreamFinalOffset2Lookback_0)[_S55]), 0U, zstdgpu_Encode30BitLookbackFull_0(p_0.y));
                uint _S177 = atomicCAS((&((&srt_0)->inoutPerSeqStreamFinalOffset3Lookback_0)[_S55]), 0U, zstdgpu_Encode30BitLookbackFull_0(p_0.z));
                uint _S178 = __ballot_sync(_S169, true);
            }
            uint _S179 = __ballot_sync(prevBlockIndex_0, true);
        }
        else
        {
            uint _S180 = __ballot_sync(prevBlockIndex_0, true);
        }
        uint _S181 = __ballot_sync(_S65, true);
        needsPropagationAfterLookback_0 = needsPropagationAfterLookback_1;
        _S65 = _S181;
    }
    bool _S182 = 0U != _S55;
    uint _S183 = __ballot_sync(_S65, _S182);
    bool _S184;
    if(_S182)
    {
        bool _S185 = WaveActiveAnyTrue_0(needsPropagationAfterLookback_0, _S183);
        uint _S186 = __ballot_sync(_S65, true);
        _S184 = _S185;
        _S65 = _S186;
    }
    else
    {
        uint _S187 = __ballot_sync(_S65, true);
        _S184 = false;
        _S65 = _S187;
    }
    uint _S188 = __ballot_sync(_S65, _S184);
    if(_S184)
    {
        uint _S189 = _S55 - 1U;
        bool _S190 = WaveIsFirstLane_0(_S188);
        uint _S191 = __ballot_sync(_S188, _S190);
        if(_S190)
        {
            prevBlockIndex_0 = _S189;
            uint _S192 = _S191;
            for(;;)
            {
                uint prev_PerSeqStreamFinalOffset1_0 = atomicAdd((&((&srt_0)->inoutPerSeqStreamFinalOffset1Lookback_0)[prevBlockIndex_0]), 0U);
                uint prev_PerSeqStreamFinalOffset2_0 = atomicAdd((&((&srt_0)->inoutPerSeqStreamFinalOffset2Lookback_0)[prevBlockIndex_0]), 0U);
                uint prev_PerSeqStreamFinalOffset3_0 = atomicAdd((&((&srt_0)->inoutPerSeqStreamFinalOffset3Lookback_0)[prevBlockIndex_0]), 0U);
                uint prevBlock_Flags_0 = zstdgpu_Decode30BitLookbackFlags_0((prev_PerSeqStreamFinalOffset1_0 & prev_PerSeqStreamFinalOffset2_0) & prev_PerSeqStreamFinalOffset3_0);
                bool _S193 = prevBlock_Flags_0 > 0U;
                uint _S194 = __ballot_sync(_S192, _S193);
                if(_S193)
                {
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&((&o_0)->x), &((&o_0)->y), &((&o_0)->z), zstdgpu_Decode30BitLookbackValue_0(prev_PerSeqStreamFinalOffset1_0), zstdgpu_Decode30BitLookbackValue_0(prev_PerSeqStreamFinalOffset2_0), zstdgpu_Decode30BitLookbackValue_0(prev_PerSeqStreamFinalOffset3_0));
                    bool _S195 = (zstdgpu_Check30BitLookbackFull_0(prevBlock_Flags_0)) > 0U;
                    uint _S196 = __ballot_sync(_S194, _S195);
                    uint _S197;
                    if(_S195)
                    {
                        uint _S198 = __ballot_sync(_S194, true);
                        _S184 = true;
                        _S197 = _S198;
                    }
                    else
                    {
                        bool _S199 = prevBlockIndex_0 == 0U;
                        uint _S200 = __ballot_sync(_S194, true);
                        _S184 = _S199;
                        _S197 = _S200;
                    }
                    uint _S201 = 0U;
                    uint _S202 = __ballot_sync(_S197, _S184);
                    if(_S184)
                    {
                        uint _S203 = __ballot_sync(_S197, false);
                        uint _S204 = __ballot_sync(_S192, false);
                        uint _S205 = __ballot_sync(_S192, false);
                        uint _S206 = __ballot_sync(_S191, true);
                        break;
                    }
                    else
                    {
                        _S201 = prevBlockIndex_0 - 1U;
                        uint _S207 = __ballot_sync(_S197, true);
                    }
                    uint _S208 = __ballot_sync(_S192, true);
                    prevBlockIndex_0 = _S201;
                }
                else
                {
                    uint _S209 = __ballot_sync(_S192, true);
                }
                uint _S210 = __ballot_sync(_S192, true);
                _S192 = _S210;
            }
            uint _S211 = __ballot_sync(_S188, true);
        }
        else
        {
            uint _S212 = __ballot_sync(_S188, true);
        }
        uint _S213 = __ballot_sync(_S65, true);
        _S65 = _S213;
    }
    else
    {
        uint _S214 = __ballot_sync(_S65, true);
        _S65 = _S214;
    }
    bool _S215 = WaveActiveAnyTrue_0(needsPropagationAfterLookback_0, _S65);
    uint _S216 = __ballot_sync(_S65, _S215);
    if(_S215)
    {
        uint3  p_1 = o_0;
        bool _S217 = _S53 >= 2U;
        uint _S218 = __ballot_sync(_S216, _S217);
        if(_S217)
        {
            bool _S219 = WaveActiveAnyTrue_0((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_1.x) | (p_1.y)) | (p_1.z))) > 0U, _S218);
            uint _S220 = __ballot_sync(_S218, _S219);
            if(_S219)
            {
                uint _S221 = (_getLaneId());
                uint3  _S222 = WaveReadLaneAt_0(p_1, int(((_S221 & 4294967294U) | 0U) ^ 0U), _S220);
                uint _S223 = (_getLaneId());
                bool _S224 = bool(_S223 & 1U);
                uint _S225 = __ballot_sync(_S220, _S224);
                if(_S224)
                {
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&((&p_1)->x), &((&p_1)->y), &((&p_1)->z), _S222.x, _S222.y, _S222.z);
                    uint _S226 = __ballot_sync(_S220, true);
                }
                else
                {
                    uint _S227 = __ballot_sync(_S220, true);
                }
                uint _S228 = __ballot_sync(_S218, true);
            }
            else
            {
                uint _S229 = __ballot_sync(_S218, true);
            }
            uint _S230 = __ballot_sync(_S216, true);
            _S65 = _S230;
        }
        else
        {
            uint _S231 = __ballot_sync(_S216, true);
            _S65 = _S231;
        }
        bool _S232 = _S53 >= 4U;
        uint _S233 = __ballot_sync(_S65, _S232);
        if(_S232)
        {
            bool _S234 = WaveActiveAnyTrue_0((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_1.x) | (p_1.y)) | (p_1.z))) > 0U, _S233);
            uint _S235 = __ballot_sync(_S233, _S234);
            if(_S234)
            {
                uint _S236 = (_getLaneId());
                uint3  _S237 = WaveReadLaneAt_0(p_1, int(((_S236 & 4294967292U) | 1U) ^ 0U), _S235);
                uint _S238 = (_getLaneId());
                bool _S239 = bool(_S238 & 2U);
                uint _S240 = __ballot_sync(_S235, _S239);
                if(_S239)
                {
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&((&p_1)->x), &((&p_1)->y), &((&p_1)->z), _S237.x, _S237.y, _S237.z);
                    uint _S241 = __ballot_sync(_S235, true);
                }
                else
                {
                    uint _S242 = __ballot_sync(_S235, true);
                }
                uint _S243 = __ballot_sync(_S233, true);
            }
            else
            {
                uint _S244 = __ballot_sync(_S233, true);
            }
            uint _S245 = __ballot_sync(_S65, true);
            _S65 = _S245;
        }
        else
        {
            uint _S246 = __ballot_sync(_S65, true);
            _S65 = _S246;
        }
        bool _S247 = _S53 >= 8U;
        uint _S248 = __ballot_sync(_S65, _S247);
        if(_S247)
        {
            bool _S249 = WaveActiveAnyTrue_0((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_1.x) | (p_1.y)) | (p_1.z))) > 0U, _S248);
            uint _S250 = __ballot_sync(_S248, _S249);
            if(_S249)
            {
                uint _S251 = (_getLaneId());
                uint3  _S252 = WaveReadLaneAt_0(p_1, int(((_S251 & 4294967288U) | 3U) ^ 0U), _S250);
                uint _S253 = (_getLaneId());
                bool _S254 = bool(_S253 & 4U);
                uint _S255 = __ballot_sync(_S250, _S254);
                if(_S254)
                {
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&((&p_1)->x), &((&p_1)->y), &((&p_1)->z), _S252.x, _S252.y, _S252.z);
                    uint _S256 = __ballot_sync(_S250, true);
                }
                else
                {
                    uint _S257 = __ballot_sync(_S250, true);
                }
                uint _S258 = __ballot_sync(_S248, true);
            }
            else
            {
                uint _S259 = __ballot_sync(_S248, true);
            }
            uint _S260 = __ballot_sync(_S65, true);
            _S65 = _S260;
        }
        else
        {
            uint _S261 = __ballot_sync(_S65, true);
            _S65 = _S261;
        }
        bool _S262 = _S53 >= 16U;
        uint _S263 = __ballot_sync(_S65, _S262);
        if(_S262)
        {
            bool _S264 = WaveActiveAnyTrue_0((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_1.x) | (p_1.y)) | (p_1.z))) > 0U, _S263);
            uint _S265 = __ballot_sync(_S263, _S264);
            if(_S264)
            {
                uint _S266 = (_getLaneId());
                uint3  _S267 = WaveReadLaneAt_0(p_1, int(((_S266 & 4294967280U) | 7U) ^ 0U), _S265);
                uint _S268 = (_getLaneId());
                bool _S269 = bool(_S268 & 8U);
                uint _S270 = __ballot_sync(_S265, _S269);
                if(_S269)
                {
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&((&p_1)->x), &((&p_1)->y), &((&p_1)->z), _S267.x, _S267.y, _S267.z);
                    uint _S271 = __ballot_sync(_S265, true);
                }
                else
                {
                    uint _S272 = __ballot_sync(_S265, true);
                }
                uint _S273 = __ballot_sync(_S263, true);
            }
            else
            {
                uint _S274 = __ballot_sync(_S263, true);
            }
            uint _S275 = __ballot_sync(_S65, true);
            _S65 = _S275;
        }
        else
        {
            uint _S276 = __ballot_sync(_S65, true);
            _S65 = _S276;
        }
        bool _S277 = _S53 >= 32U;
        uint _S278 = __ballot_sync(_S65, _S277);
        if(_S277)
        {
            bool _S279 = WaveActiveAnyTrue_0((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_1.x) | (p_1.y)) | (p_1.z))) > 0U, _S278);
            uint _S280 = __ballot_sync(_S278, _S279);
            if(_S279)
            {
                uint _S281 = (_getLaneId());
                uint3  _S282 = WaveReadLaneAt_0(p_1, int(((_S281 & 4294967264U) | 15U) ^ 0U), _S280);
                uint _S283 = (_getLaneId());
                bool _S284 = bool(_S283 & 16U);
                uint _S285 = __ballot_sync(_S280, _S284);
                if(_S284)
                {
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&((&p_1)->x), &((&p_1)->y), &((&p_1)->z), _S282.x, _S282.y, _S282.z);
                }
            }
        }
        if(needsPropagationAfterLookback_0)
        {
            uint _S286 = (_getLaneId());
            if(_S286 == lastLocalIndex_0)
            {
                uint _S287 = atomicCAS((&((&srt_0)->inoutPerSeqStreamFinalOffset1Lookback_0)[_S55]), lastLaneSelfResult_0.x, zstdgpu_Encode30BitLookbackFull_0(p_1.x));
                uint _S288 = atomicCAS((&((&srt_0)->inoutPerSeqStreamFinalOffset2Lookback_0)[_S55]), lastLaneSelfResult_0.y, zstdgpu_Encode30BitLookbackFull_0(p_1.y));
                uint _S289 = atomicCAS((&((&srt_0)->inoutPerSeqStreamFinalOffset3Lookback_0)[_S55]), lastLaneSelfResult_0.z, zstdgpu_Encode30BitLookbackFull_0(p_1.z));
            }
        }
        *(&((&srt_0)->inoutPerSeqStreamFinalOffset1_0)[i_0]) = p_1.x;
        *(&((&srt_0)->inoutPerSeqStreamFinalOffset2_0)[i_0]) = p_1.y;
        *(&((&srt_0)->inoutPerSeqStreamFinalOffset3_0)[i_0]) = p_1.z;
    }
    else
    {
        if(isFirstSequenceStreamInFrame_0)
        {
            *(&((&srt_0)->inoutPerSeqStreamFinalOffset1_0)[i_0]) = o_0.x;
            *(&((&srt_0)->inoutPerSeqStreamFinalOffset2_0)[i_0]) = o_0.y;
            *(&((&srt_0)->inoutPerSeqStreamFinalOffset3_0)[i_0]) = o_0.z;
        }
    }
    return;
}

