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

struct zstdgpu_OffsetAndSize_0
{
    uint offs_0;
    uint size_0;
};

struct zstdgpu_LitStreamInfo_0
{
    zstdgpu_OffsetAndSize_0 src_0;
    zstdgpu_OffsetAndSize_0 dst_0;
    uint block_0;
};

struct zstdgpu_InitHuffmanTableAndDecompressLiterals_Consts_0
{
    uint tgOffset_0;
    uint workItemCount_0;
    uint streamsPerGroup_0;
};

struct GlobalParams_0
{
    StructuredBuffer<uint> ZstdInLitGroupEndPerHuffmanTable_0;
    StructuredBuffer<zstdgpu_Counters_0> ZstdInCounters_0;
    StructuredBuffer<zstdgpu_LitStreamInfo_0> ZstdInLitRefs_0;
    ByteAddressBuffer ZstdInCompressedData_0;
    StructuredBuffer<uint> ZstdInHufWIdToHufLitId_0;
    StructuredBuffer<uint> ZstdInHufLitIdToLitStreamId_0;
    RWStructuredBuffer<uchar> ZstdInOutDecompressedLiterals_0;
    RWStructuredBuffer<uint> ZstdInOutDecompressedLiterals_Dwords_0;
    StructuredBuffer<uchar> ZstdInDecompressedHuffmanWeights_0;
    StructuredBuffer<uchar> ZstdInDecompressedHuffmanWeightCount_0;
    RWStructuredBuffer<uint> ZstdInOutBlockSizePrefix_0;
    StructuredBuffer<zstdgpu_InitHuffmanTableAndDecompressLiterals_Consts_0> ZstdConstants_InitHuffmanTableAndDecompressLiterals_Buffer_0;
};

extern "C" { __constant__ GlobalParams_0 SLANG_globalParams; }
#define globalParams_0 (&SLANG_globalParams)
static __device__ uint WaveGetActiveMask_0(uint _S1)
{
    return geozl_ballot(_S1, 1);
}

static __device__ uint WaveReadLaneAt_0(uint value_0, int lane_0, uint _S2)
{
    uint _S3 = (__shfl_sync((WaveGetActiveMask_0(_S2)), (value_0), (lane_0)));
    return _S3;
}

static __device__ uint WavePrefixSum_0(uint expr_0, uint _S4)
{
    uint _S5 = (_wavePrefixSum((make_uint4 (WaveGetActiveMask_0(_S4), 0U, 0U, 0U)).x, (expr_0)) );
    return _S5;
}

static __device__ uint WaveActiveMax_0(uint expr_1, uint _S6)
{
    uint _S7 = (_waveMax((make_uint4 (WaveGetActiveMask_0(_S6), 0U, 0U, 0U)).x, (expr_1)));
    return _S7;
}

static __device__ uint WaveReadLaneFirst_0(uint expr_2, uint _S8)
{
    uint _S9 = (_waveReadFirst((WaveGetActiveMask_0(_S8)), (expr_2)));
    return _S9;
}

static __device__ uint WaveActiveSum_0(uint expr_3, uint _S10)
{
    uint _S11 = (_waveSum((make_uint4 (WaveGetActiveMask_0(_S10), 0U, 0U, 0U)).x, (expr_3)));
    return _S11;
}

static __device__ zstdgpu_Counters_0 slang_ldg_0(zstdgpu_Counters_0 * ptr_0)
{
    uint _S12 = __ldg(&ptr_0->FseHufW_0);
    uint _S13 = __ldg(&ptr_0->FseLLen_0);
    uint _S14 = __ldg(&ptr_0->FseOffs_0);
    uint _S15 = __ldg(&ptr_0->FseMLen_0);
    uint _S16 = __ldg(&ptr_0->DecompressLiteralsGroups_0);
    uint _S17 = __ldg(&ptr_0->HUF_WgtStreams_0);
    uint _S18 = __ldg(&ptr_0->Seq_Streams_DecodedItems_0);
    uint _S19 = __ldg(&ptr_0->HUF_Streams_DecodedBytes_0);
    uint _S20 = __ldg(&ptr_0->Seq_Streams_0);
    uint _S21 = __ldg(&ptr_0->HUF_Streams_0);
    uint _S22 = __ldg(&ptr_0->HufLit_0);
    uint _S23 = __ldg(&ptr_0->RAW_Streams_0);
    uint _S24 = __ldg(&ptr_0->RLE_Streams_0);
    uint _S25 = __ldg(&ptr_0->Blocks_RAW_0);
    uint _S26 = __ldg(&ptr_0->Blocks_RLE_0);
    uint _S27 = __ldg(&ptr_0->Blocks_CMP_0);
    uint _S28 = __ldg(&ptr_0->BlocksBytes_RAW_0);
    uint _S29 = __ldg(&ptr_0->BlocksBytes_RLE_0);
    uint _S30 = __ldg(&ptr_0->Frames_0);
    uint _S31 = __ldg(&ptr_0->Frames_UncompressedByteSize_0);
    uint _S32 = __ldg(&ptr_0->Frames_AcceptedUncompressedByteSize_0);
    uint _S33 = __ldg(&ptr_0->Frames_RequestTooLarge_0);
    zstdgpu_Counters_0 _S34 = { _S12, _S13, _S14, _S15, _S16, _S17, _S18, _S19, _S20, _S21, _S22, _S23, _S24, _S25, _S26, _S27, _S28, _S29, _S30, _S31, _S32, _S33 };
    return _S34;
}

static __device__ zstdgpu_OffsetAndSize_0 slang_ldg_1(zstdgpu_OffsetAndSize_0 * ptr_1)
{
    uint _S35 = __ldg(&ptr_1->offs_0);
    uint _S36 = __ldg(&ptr_1->size_0);
    zstdgpu_OffsetAndSize_0 _S37 = { _S35, _S36 };
    return _S37;
}

static __device__ zstdgpu_LitStreamInfo_0 slang_ldg_2(zstdgpu_LitStreamInfo_0 * ptr_2)
{
    zstdgpu_OffsetAndSize_0 _S38 = slang_ldg_1(&ptr_2->src_0);
    zstdgpu_OffsetAndSize_0 _S39 = slang_ldg_1(&ptr_2->dst_0);
    uint _S40 = __ldg(&ptr_2->block_0);
    zstdgpu_LitStreamInfo_0 _S41 = { _S38, _S39, _S40 };
    return _S41;
}

static __device__ zstdgpu_InitHuffmanTableAndDecompressLiterals_Consts_0 slang_ldg_3(zstdgpu_InitHuffmanTableAndDecompressLiterals_Consts_0 * ptr_3)
{
    uint _S42 = __ldg(&ptr_3->tgOffset_0);
    uint _S43 = __ldg(&ptr_3->workItemCount_0);
    uint _S44 = __ldg(&ptr_3->streamsPerGroup_0);
    zstdgpu_InitHuffmanTableAndDecompressLiterals_Consts_0 _S45 = { _S42, _S43, _S44 };
    return _S45;
}

static __device__ uint zstdgpu_ConvertTo32BitGroupId_0(uint2  groupId_0, uint tgOffset_1)
{
    return tgOffset_1 + (((groupId_0.y) << 15U) + groupId_0.x);
}

static __device__ void zstdgpu_ConvertThreadgroupIdToDecompressLiteralsInputs_0(StructuredBuffer<uint> LitGroupEndPerHuffmanTable_0, StructuredBuffer<uint> HufWIdToHufLitId_0, StructuredBuffer<uint> HufLitIdToLitStreamId_0, uint hufLitCount_0, uint hufLitStreamCountTotal_0, uint htCount_0, uint groupId_1, uint * htIndex_0, uint * htGroupStart_0, uint * hufLitStreamStart_0, uint * hufLitStreamCount_0)
{
    uint rangeLoad_0;
    *htIndex_0 = 0U;
    uint rangeBase_0 = 0U;
    uint rangeSize_0 = htCount_0;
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
        if(rangeNext_0 > 0U)
        {
            rangeLoad_0 = rangeNext_0 - 1U;
        }
        else
        {
            rangeLoad_0 = 0U;
        }
        uint _S46 = __ldg((&(LitGroupEndPerHuffmanTable_0)[rangeLoad_0]));
        if(groupId_1 < _S46)
        {
        }
        else
        {
            rangeBase_0 = rangeNext_0;
        }
        rangeSize_0 = rangeSize_0 - rangeTest_0;
    }
    *htIndex_0 = rangeBase_0;
    *htGroupStart_0 = 0U;
    if((*htIndex_0) > 0U)
    {
        uint _S47 = __ldg((&(LitGroupEndPerHuffmanTable_0)[*htIndex_0 - 1U]));
        *htGroupStart_0 = _S47;
    }
    uint _S48 = __ldg((&(HufWIdToHufLitId_0)[*htIndex_0]));
    uint _S49 = _S48 + 1U;
    if(_S49 < hufLitCount_0)
    {
        uint _S50 = __ldg((&(HufLitIdToLitStreamId_0)[_S49]));
        rangeLoad_0 = _S50;
    }
    else
    {
        rangeLoad_0 = hufLitStreamCountTotal_0;
    }
    uint _S51 = __ldg((&(HufLitIdToLitStreamId_0)[_S48]));
    *hufLitStreamStart_0 = _S51;
    *hufLitStreamCount_0 = rangeLoad_0 - _S51;
    return;
}

__device__ __shared__ FixedArray<uint, 1614>  GS_Lds_0;

static __device__ void zstdgpu_LdsStoreU32_0(uint offsetInUInt32_0, uint x_0)
{
    (*&GS_Lds_0)[offsetInUInt32_0] = x_0;
    return;
}

static __device__ bool WaveIsFirstLane_0(uint _S52)
{
    uint _S53 = WaveGetActiveMask_0(_S52);
    bool _S54 = ((((_S53) & -(_S53)) == (WarpMask(1) << _getLaneId())));
    return _S54;
}

static __device__ void zstdgpu_LdsAtomicAddU32_0(uint offsetInUInt32_1, uint x_1)
{
    uint _S55 = atomicAdd(&(*&GS_Lds_0)[offsetInUInt32_1], x_1);
    return;
}

static __device__ uint zstdgpu_LdsLoadU32_0(uint offsetInUInt32_2)
{
    return (*&GS_Lds_0)[offsetInUInt32_2];
}

static __device__ uint zstdgpu_FindFirstBitHiU32_0(uint v_0)
{
    return (U32_firstbithigh((v_0)));
}

static __device__ uint zstdgpu_MinU32_0(uint a_0, uint b_0)
{
    return (U32_min((a_0), (b_0)));
}

static __device__ uint4  WaveActiveBallot_0(bool condition_0, uint _S56)
{
    uint _S57 = (__ballot_sync((WaveGetActiveMask_0(_S56)), (condition_0)));
    return make_uint4 (_S57);
}

static __device__ void zstdgpu_LdsAtomicOrU32_0(uint offsetInUInt32_3, uint x_2)
{
    uint _S58 = atomicOr(&(*&GS_Lds_0)[offsetInUInt32_3], x_2);
    return;
}

static __device__ void zstdgpu_GroupBallotLdsStore_0(uint laneCnt_0, uint VGPR_0, uint ballot_GroupDwStart_0, uint ballot_GroupDwCountPerBit_0, uint waveId_0, uint bitIdx_0, uint _S59)
{
    uint4  _S60 = WaveActiveBallot_0((VGPR_0 & (1U << bitIdx_0)) != 0U, _S59);
    bool _S61 = laneCnt_0 <= 16U;
    uint _S62 = __ballot_sync(_S59, _S61);
    if(_S61)
    {
        uint offsetInDw_0 = ballot_GroupDwCountPerBit_0 * bitIdx_0;
        uint ballotMaskCntPerDw_0 = 32U / laneCnt_0;
        uint _S63 = waveId_0 / ballotMaskCntPerDw_0;
        uint offsetInDw_1 = offsetInDw_0 + _S63;
        uint ballotMaskIdInDw_0 = waveId_0 % ballotMaskCntPerDw_0;
        zstdgpu_LdsAtomicOrU32_0(ballot_GroupDwStart_0 + offsetInDw_1, (_S60.x) << (ballotMaskIdInDw_0 * laneCnt_0));
    }
    else
    {
        if(laneCnt_0 == 32U)
        {
            zstdgpu_LdsStoreU32_0(ballot_GroupDwStart_0 + (ballot_GroupDwCountPerBit_0 * bitIdx_0 + waveId_0), _S60.x);
        }
        else
        {
            if(laneCnt_0 == 64U)
            {
                uint _S64 = ballot_GroupDwStart_0 + (ballot_GroupDwCountPerBit_0 * bitIdx_0 + waveId_0 * 2U);
                zstdgpu_LdsStoreU32_0(_S64, _S60.x);
                zstdgpu_LdsStoreU32_0(_S64 + 1U, _S60.y);
            }
            else
            {
                uint _S65 = ballot_GroupDwStart_0 + (ballot_GroupDwCountPerBit_0 * bitIdx_0 + waveId_0 * 4U);
                zstdgpu_LdsStoreU32_0(_S65, _S60.x);
                zstdgpu_LdsStoreU32_0(_S65 + 1U, _S60.y);
                zstdgpu_LdsStoreU32_0(_S65 + 2U, _S60.z);
                zstdgpu_LdsStoreU32_0(_S65 + 3U, _S60.w);
            }
        }
    }
    return;
}

static __device__ void zstdgpu_LdsAtomicMaxU32_0(uint offsetInUInt32_4, uint x_3)
{
    uint _S66 = atomicMax(&(*&GS_Lds_0)[offsetInUInt32_4], x_3);
    return;
}

static __device__ uint WaveActiveCountBits_0(bool value_1, uint _S67)
{
    uint _S68 = (__popc(__ballot_sync((WaveGetActiveMask_0(_S67)), (value_1))));
    return _S68;
}

static __device__ uint zstdgpu_CountBitsU32_0(uint v_1)
{
    return (U32_countbits((v_1)));
}

static __device__ void zstdgpu_PreInitHuffmanTableToLds_0(StructuredBuffer<uchar> HuffmanWeights_0, StructuredBuffer<uchar> HuffmanWeightCount_0, uint tableId_0, uint threadId_0, uint threadCnt_0, uint * outBitsMax_0, uint * outCodeTableSize_0, uint GS_Region_0, uint GS_RankIndex_0, uint GS_CodeAndSymbol_0, uint _S69)
{
    uint _S70;
    uint _S71;
    uint waveOfs_0;
    uint bits_0;
    uint _S72;
    uint _S73;
    uint workItemNxt_0;
    uchar _S74 = __ldg((&(HuffmanWeightCount_0)[tableId_0]));
    uint weightCntMinusOne_0 = uint(_S74);
    uint GS_Base_0 = GS_Region_0 + 256U;
    uint GS_Base_1 = GS_Base_0 + 40U;
    uint GS_Base_2 = GS_Base_1 + 12U;
    uint GS_Base_3 = GS_Base_2 + 12U;
    uint GS_Base_4 = GS_Base_3 + 1U;
    uint i_0 = threadId_0;
    uint i_1 = _S69;
    for(;;)
    {
        uint _S75 = 0U;
        bool _S76 = (i_0 - threadId_0) < 1U;
        uint _S77 = __ballot_sync(i_1, _S76);
        if(_S76)
        {
            uint _S78 = __ballot_sync(i_1, true);
            _S75 = _S78;
        }
        else
        {
            uint _S79 = __ballot_sync(i_1, false);
            uint _S80 = __ballot_sync(i_1, false);
            uint _S81 = __ballot_sync(_S69, true);
            _S70 = _S81;
            break;
        }
        bool _S82 = i_0 < 1U;
        uint _S83 = __ballot_sync(_S75, _S82);
        if(_S82)
        {
            zstdgpu_LdsStoreU32_0(GS_Base_3, 0U);
            zstdgpu_LdsStoreU32_0(GS_Base_4, 0U);
            uint _S84 = __ballot_sync(_S75, true);
        }
        else
        {
            uint _S85 = __ballot_sync(_S75, true);
        }
        uint _S86 = __ballot_sync(i_1, true);
        i_0 = i_0 + threadCnt_0;
        i_1 = _S86;
    }
    i_0 = threadId_0;
    i_1 = _S70;
    for(;;)
    {
        uint _S87 = 0U;
        bool _S88 = (i_0 - threadId_0) < 12U;
        uint _S89 = __ballot_sync(i_1, _S88);
        if(_S88)
        {
            uint _S90 = __ballot_sync(i_1, true);
            _S87 = _S90;
        }
        else
        {
            uint _S91 = __ballot_sync(i_1, false);
            uint _S92 = __ballot_sync(i_1, false);
            uint _S93 = __ballot_sync(_S70, true);
            _S71 = _S93;
            break;
        }
        bool _S94 = i_0 < 12U;
        uint _S95 = __ballot_sync(_S87, _S94);
        if(_S94)
        {
            zstdgpu_LdsStoreU32_0(GS_Base_1 + i_0, 0U);
            zstdgpu_LdsStoreU32_0(GS_RankIndex_0 + i_0, 0U);
            zstdgpu_LdsStoreU32_0(GS_Base_2 + i_0, 0U);
            uint _S96 = __ballot_sync(_S87, true);
        }
        else
        {
            uint _S97 = __ballot_sync(_S87, true);
        }
        uint _S98 = __ballot_sync(i_1, true);
        i_0 = i_0 + threadCnt_0;
        i_1 = _S98;
    }
    uint _S99 = ((warpSize));
    bool _S100 = _S99 <= 16U;
    uint _S101 = __ballot_sync(_S71, _S100);
    if(_S100)
    {
        i_0 = threadId_0;
        i_1 = _S101;
        for(;;)
        {
            uint _S102 = 0U;
            bool _S103 = (i_0 - threadId_0) < 40U;
            uint _S104 = __ballot_sync(i_1, _S103);
            if(_S103)
            {
                uint _S105 = __ballot_sync(i_1, true);
                _S102 = _S105;
            }
            else
            {
                uint _S106 = __ballot_sync(i_1, false);
                uint _S107 = __ballot_sync(i_1, false);
                uint _S108 = __ballot_sync(_S101, true);
                break;
            }
            bool _S109 = i_0 < 40U;
            uint _S110 = __ballot_sync(_S102, _S109);
            if(_S109)
            {
                zstdgpu_LdsStoreU32_0(GS_Base_0 + i_0, 0U);
                uint _S111 = __ballot_sync(_S102, true);
            }
            else
            {
                uint _S112 = __ballot_sync(_S102, true);
            }
            uint _S113 = __ballot_sync(i_1, true);
            i_0 = i_0 + threadCnt_0;
            i_1 = _S113;
        }
        uint _S114 = __ballot_sync(_S71, true);
        i_0 = _S114;
    }
    else
    {
        uint _S115 = __ballot_sync(_S71, true);
        i_0 = _S115;
    }
    __syncthreads();
    i_1 = threadId_0;
    uint weightId_0 = i_0;
    for(;;)
    {
        uint _S116 = 0U;
        bool _S117 = (i_1 - threadId_0) < weightCntMinusOne_0;
        uint _S118 = __ballot_sync(weightId_0, _S117);
        if(_S117)
        {
            uint _S119 = __ballot_sync(weightId_0, true);
            _S116 = _S119;
        }
        else
        {
            uint _S120 = __ballot_sync(weightId_0, false);
            uint _S121 = __ballot_sync(weightId_0, false);
            uint _S122 = __ballot_sync(i_0, true);
            _S72 = _S122;
            break;
        }
        bool _S123 = i_1 < weightCntMinusOne_0;
        uint _S124 = __ballot_sync(_S116, _S123);
        if(_S123)
        {
            uchar _S125 = __ldg((&(HuffmanWeights_0)[tableId_0 * 256U + i_1]));
            uint weight_0 = uint(_S125);
            bool _S126 = weight_0 > 0U;
            uint _S127 = __ballot_sync(_S124, _S126);
            if(_S126)
            {
                uint _S128 = 1U << (weight_0 - 1U);
                uint _S129 = __ballot_sync(_S124, true);
                waveOfs_0 = _S128;
                bits_0 = _S129;
            }
            else
            {
                uint _S130 = __ballot_sync(_S124, true);
                waveOfs_0 = 0U;
                bits_0 = _S130;
            }
            uint _S131 = WaveActiveSum_0(waveOfs_0, bits_0);
            bool _S132 = WaveIsFirstLane_0(bits_0);
            uint _S133 = __ballot_sync(bits_0, _S132);
            if(_S132)
            {
                zstdgpu_LdsAtomicAddU32_0(GS_Base_3, _S131);
                uint _S134 = __ballot_sync(bits_0, true);
            }
            else
            {
                uint _S135 = __ballot_sync(bits_0, true);
            }
            uint _S136 = __ballot_sync(_S116, true);
        }
        else
        {
            uint _S137 = __ballot_sync(_S116, true);
        }
        uint _S138 = __ballot_sync(weightId_0, true);
        i_1 = i_1 + threadCnt_0;
        weightId_0 = _S138;
    }
    __syncthreads();
    uint weightSumUniform_0 = zstdgpu_LdsLoadU32_0(GS_Base_3);
    uint maxBitsUniform_0 = zstdgpu_FindFirstBitHiU32_0(weightSumUniform_0) + 1U;
    uint _S139 = zstdgpu_FindFirstBitHiU32_0((1U << maxBitsUniform_0) - weightSumUniform_0) + 1U;
    uint _S140 = ((warpSize));
    uint laneCnt_1 = zstdgpu_MinU32_0(threadCnt_0, _S140);
    uint _S141 = threadCnt_0 / laneCnt_1;
    uint _S142 = threadId_0 / laneCnt_1;
    uint _S143 = WaveReadLaneFirst_0(_S142, _S72);
    uint _S144 = weightCntMinusOne_0 + 1U;
    weightId_0 = threadId_0;
    waveOfs_0 = _S143;
    i_0 = _S72;
    for(;;)
    {
        uint _S145 = 0U;
        bool _S146 = (weightId_0 - threadId_0) < _S144;
        uint _S147 = __ballot_sync(i_0, _S146);
        if(_S146)
        {
            uint _S148 = __ballot_sync(i_0, true);
            _S145 = _S148;
        }
        else
        {
            uint _S149 = __ballot_sync(i_0, false);
            uint _S150 = __ballot_sync(i_0, false);
            uint _S151 = __ballot_sync(_S72, true);
            _S73 = _S151;
            break;
        }
        bool _S152 = weightId_0 < _S144;
        uint _S153 = __ballot_sync(_S145, _S152);
        if(_S152)
        {
            uchar _S154 = __ldg((&(HuffmanWeights_0)[tableId_0 * 256U + weightId_0]));
            uint weight_1 = uint(_S154);
            bool _S155 = weightId_0 < weightCntMinusOne_0;
            uint _S156 = __ballot_sync(_S153, _S155);
            if(_S155)
            {
                bool _S157 = weight_1 > 0U;
                uint _S158 = __ballot_sync(_S156, _S157);
                if(_S157)
                {
                    uint _S159 = maxBitsUniform_0 + 1U - weight_1;
                    uint _S160 = __ballot_sync(_S156, true);
                    i_1 = _S159;
                }
                else
                {
                    uint _S161 = __ballot_sync(_S156, true);
                    i_1 = 0U;
                }
                uint _S162 = __ballot_sync(_S153, true);
                bits_0 = i_1;
                i_1 = _S162;
            }
            else
            {
                uint _S163 = maxBitsUniform_0 + 1U - _S139;
                uint _S164 = __ballot_sync(_S153, true);
                bits_0 = _S163;
                i_1 = _S164;
            }
            zstdgpu_LdsStoreU32_0(GS_Region_0 + weightId_0, bits_0);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, bits_0, GS_Base_0, 8U, waveOfs_0, 0U, i_1);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, bits_0, GS_Base_0, 8U, waveOfs_0, 1U, i_1);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, bits_0, GS_Base_0, 8U, waveOfs_0, 2U, i_1);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, bits_0, GS_Base_0, 8U, waveOfs_0, 3U, i_1);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, bits_0, GS_Base_0, 8U, waveOfs_0, 4U, i_1);
            uint _S165 = WaveActiveMax_0(bits_0, i_1);
            bool _S166 = WaveIsFirstLane_0(i_1);
            uint _S167 = __ballot_sync(i_1, _S166);
            if(_S166)
            {
                zstdgpu_LdsAtomicMaxU32_0(GS_Base_4, _S165);
                uint _S168 = __ballot_sync(i_1, true);
            }
            else
            {
                uint _S169 = __ballot_sync(i_1, true);
            }
            zstdgpu_LdsAtomicAddU32_0(GS_Base_1 + bits_0, 1U);
            uint waveOfs_1 = waveOfs_0 + _S141;
            uint _S170 = __ballot_sync(_S145, true);
            waveOfs_0 = waveOfs_1;
        }
        else
        {
            uint _S171 = __ballot_sync(_S145, true);
        }
        uint _S172 = __ballot_sync(i_0, true);
        weightId_0 = weightId_0 + threadCnt_0;
        i_0 = _S172;
    }
    __syncthreads();
    *outBitsMax_0 = zstdgpu_LdsLoadU32_0(GS_Base_4);
    bits_0 = threadId_0;
    i_0 = _S73;
    for(;;)
    {
        uint _S173 = 0U;
        bool _S174 = (bits_0 - threadId_0) < (*outBitsMax_0 + 1U);
        uint _S175 = __ballot_sync(i_0, _S174);
        if(_S174)
        {
            uint _S176 = __ballot_sync(i_0, true);
            _S173 = _S176;
        }
        else
        {
            break;
        }
        bool _S177 = bits_0 < (*outBitsMax_0 + 1U);
        uint _S178 = __ballot_sync(_S173, _S177);
        if(_S177)
        {
            uint rankCount_0 = zstdgpu_LdsLoadU32_0(GS_Base_1 + (*outBitsMax_0 - bits_0));
            uint _S179 = rankCount_0 << bits_0;
            uint _S180 = WavePrefixSum_0(_S179, _S178);
            uint _S181 = WavePrefixSum_0(rankCount_0, _S178);
            zstdgpu_LdsAtomicAddU32_0(GS_RankIndex_0 + bits_0, _S180);
            zstdgpu_LdsAtomicAddU32_0(GS_Base_2 + bits_0, _S181);
            bool _S182 = laneCnt_1 < (*outBitsMax_0 + 1U);
            uint _S183 = __ballot_sync(_S178, _S182);
            if(_S182)
            {
                uint _S184 = WaveActiveCountBits_0(true, _S183);
                int _S185 = int(_S184 - 1U);
                uint _S186 = WaveReadLaneAt_0(_S180 + _S179, _S185, _S183);
                uint _S187 = WaveReadLaneAt_0(_S181 + rankCount_0, _S185, _S183);
                workItemNxt_0 = bits_0 + laneCnt_1;
                i_1 = _S183;
                for(;;)
                {
                    bool _S188 = workItemNxt_0 < (*outBitsMax_0 + 1U);
                    uint _S189 = __ballot_sync(i_1, _S188);
                    if(_S188)
                    {
                        uint _S190 = __ballot_sync(i_1, true);
                    }
                    else
                    {
                        uint _S191 = __ballot_sync(i_1, false);
                        uint _S192 = __ballot_sync(i_1, false);
                        uint _S193 = __ballot_sync(_S183, true);
                        break;
                    }
                    zstdgpu_LdsAtomicAddU32_0(GS_RankIndex_0 + workItemNxt_0, _S186);
                    zstdgpu_LdsAtomicAddU32_0(GS_Base_2 + workItemNxt_0, _S187);
                    uint _S194 = __ballot_sync(i_1, true);
                    workItemNxt_0 = workItemNxt_0 + laneCnt_1;
                    i_1 = _S194;
                }
                uint _S195 = __ballot_sync(_S178, true);
            }
            else
            {
                uint _S196 = __ballot_sync(_S178, true);
            }
            uint _S197 = __ballot_sync(_S173, true);
        }
        else
        {
            uint _S198 = __ballot_sync(_S173, true);
        }
        uint _S199 = __ballot_sync(i_0, true);
        bits_0 = bits_0 + threadCnt_0;
        i_0 = _S199;
    }
    __syncthreads();
    weightId_0 = threadId_0;
    for(;;)
    {
        if((weightId_0 - threadId_0) < _S144)
        {
        }
        else
        {
            break;
        }
        if(weightId_0 < _S144)
        {
            uint uintIdx_0 = weightId_0 >> int(5);
            uint uintOfs_0 = weightId_0 & 31U;
            uint bits_1 = zstdgpu_LdsLoadU32_0(GS_Region_0 + weightId_0);
            workItemNxt_0 = 0U;
            uint prefix_0 = 0U;
            for(;;)
            {
                if(workItemNxt_0 < uintIdx_0)
                {
                }
                else
                {
                    break;
                }
                uint prefix_1 = prefix_0 + zstdgpu_CountBitsU32_0(((((4294967295U & ((((bits_1 >> int(0)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(GS_Base_0 + workItemNxt_0)))) & ((((bits_1 >> int(1)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(GS_Base_0 + 8U + workItemNxt_0)))) & ((((bits_1 >> int(2)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(GS_Base_0 + 16U + workItemNxt_0)))) & ((((bits_1 >> int(3)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(GS_Base_0 + 24U + workItemNxt_0)))) & ((((bits_1 >> int(4)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(GS_Base_0 + 32U + workItemNxt_0))));
                workItemNxt_0 = workItemNxt_0 + 1U;
                prefix_0 = prefix_1;
            }
            uint prefix_2 = prefix_0 + zstdgpu_CountBitsU32_0(((((((1U << uintOfs_0) - 1U) & ((((bits_1 >> int(0)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(GS_Base_0 + uintIdx_0)))) & ((((bits_1 >> int(1)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(GS_Base_0 + 8U + uintIdx_0)))) & ((((bits_1 >> int(2)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(GS_Base_0 + 16U + uintIdx_0)))) & ((((bits_1 >> int(3)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(GS_Base_0 + 24U + uintIdx_0)))) & ((((bits_1 >> int(4)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(GS_Base_0 + 32U + uintIdx_0))));
            uint bitsInv_0 = *outBitsMax_0 - bits_1;
            zstdgpu_LdsStoreU32_0(GS_CodeAndSymbol_0 + (zstdgpu_LdsLoadU32_0(GS_Base_2 + bitsInv_0) + prefix_2), (weightId_0 << int(24)) | ((zstdgpu_LdsLoadU32_0(GS_RankIndex_0 + bitsInv_0) + (prefix_2 << bitsInv_0)) & 16777215U));
        }
        weightId_0 = weightId_0 + threadCnt_0;
    }
    *outCodeTableSize_0 = zstdgpu_LdsLoadU32_0(GS_Base_2 + *outBitsMax_0);
    return;
}

static __device__ uint zstdgpu_BinarySearchLds_0(uint GS_Base_5, uint start_0, uint count_0, uint key_0, uint tstMask_0)
{
    uint rangeBase_1 = start_0;
    uint rangeSize_1 = count_0;
    for(;;)
    {
        if(rangeSize_1 > 1U)
        {
        }
        else
        {
            break;
        }
        uint rangeTest_1 = rangeSize_1 >> int(1);
        uint rangeNext_1 = rangeBase_1 + rangeTest_1;
        if(key_0 < ((zstdgpu_LdsLoadU32_0(GS_Base_5 + rangeNext_1)) & tstMask_0))
        {
        }
        else
        {
            rangeBase_1 = rangeNext_1;
        }
        rangeSize_1 = rangeSize_1 - rangeTest_1;
    }
    return rangeBase_1;
}

static __device__ uint zstdgpu_MaxU32_0(uint a_1, uint b_1)
{
    return (U32_max((a_1), (b_1)));
}

static __device__ ulonglong zstdgpu_ByteOffsetLoadU64_0(ByteAddressBuffer buffer_0, uint offset_0)
{
    uint _S200 = (buffer_0).Load<uint >(offset_0);
    uint _S201 = (buffer_0).Load<uint >(offset_0 + 4U);
    return ulonglong(_S200) | (ulonglong(_S201) << int(32));
}

static __device__ uint zstdgpu_FindFirstBitHiU32_Nonzero_0(uint v_2)
{
    return 31U - (U32_firstbitlow(((U32_reversebits((v_2))))));
}

struct zstdgpu_HuffmanStream_0
{
    ByteAddressBuffer buffer_1;
    uint finalByteOffset_0;
    uint lastByteOffset_0;
    uint dataSpare_0;
    uint numBitsSpare_0;
    ulonglong data0_0;
    uint numBits0_0;
    uint bitsBeforeSegment_0;
    uint maxBitsPerCode_0;
    uint _32MinusMaxBitsPerCode_0;
    ulonglong data1_0;
    bool needsFetchSoon_0;
};

static __device__ void zstdgpu_HuffmanStream_ConditionalFetch_0(zstdgpu_HuffmanStream_0 * stream_0)
{
    if((stream_0->needsFetchSoon_0) & ((stream_0->finalByteOffset_0) < (stream_0->lastByteOffset_0)))
    {
        uint loadByteOffset_0 = stream_0->lastByteOffset_0 - 8U;
        stream_0->lastByteOffset_0 = loadByteOffset_0;
        stream_0->data1_0 = zstdgpu_ByteOffsetLoadU64_0(stream_0->buffer_1, loadByteOffset_0);
    }
    stream_0->needsFetchSoon_0 = false;
    return;
}

static __device__ void zstdgpu_HuffmanStream_InitWithSegment_0(zstdgpu_HuffmanStream_0 * stream_1, ByteAddressBuffer buffer_2, zstdgpu_OffsetAndSize_0 * segment_0, uint maxBitsPerCode_1)
{
    uint _S202 = segment_0->offs_0;
    uint lastByteIdx_0 = segment_0->offs_0 + segment_0->size_0 - 1U;
    uint finalByteOffsetForU64_0 = (segment_0->offs_0) & 4294967288U;
    uint lastByteOffsetForU64_0 = lastByteIdx_0 & 4294967288U;
    uint oobBitCount_0 = (7U - (lastByteIdx_0 & 7U)) * 8U;
    ulonglong data64_0 = (zstdgpu_ByteOffsetLoadU64_0(buffer_2, lastByteOffsetForU64_0)) << oobBitCount_0;
    uint nonDataBitCount_0 = 32U - zstdgpu_FindFirstBitHiU32_Nonzero_0(uint(data64_0 >> int(32)));
    ulonglong data64_1 = data64_0 << nonDataBitCount_0;
    uint keptBitCount_0 = 64U - (oobBitCount_0 + nonDataBitCount_0);
    stream_1->buffer_1 = buffer_2;
    stream_1->finalByteOffset_0 = finalByteOffsetForU64_0;
    stream_1->lastByteOffset_0 = lastByteOffsetForU64_0;
    stream_1->dataSpare_0 = 0U;
    stream_1->numBitsSpare_0 = 0U;
    stream_1->bitsBeforeSegment_0 = (_S202 & 7U) * 8U;
    stream_1->data0_0 = data64_1;
    uint _S203;
    if(finalByteOffsetForU64_0 == lastByteOffsetForU64_0)
    {
        _S203 = 1073741824U + keptBitCount_0 - stream_1->bitsBeforeSegment_0;
    }
    else
    {
        _S203 = keptBitCount_0;
    }
    stream_1->numBits0_0 = _S203;
    stream_1->maxBitsPerCode_0 = maxBitsPerCode_1;
    stream_1->_32MinusMaxBitsPerCode_0 = 32U - maxBitsPerCode_1;
    stream_1->data1_0 = 0ULL;
    stream_1->needsFetchSoon_0 = true;
    zstdgpu_HuffmanStream_ConditionalFetch_0(stream_1);
    return;
}

static __device__ uint zstdgpu_HuffmanStream_GetFromFetched_0(zstdgpu_HuffmanStream_0 * stream_2)
{
    if((stream_2->numBits0_0) < (stream_2->maxBitsPerCode_0))
    {
        stream_2->dataSpare_0 = uint((stream_2->data0_0) >> int(32));
        stream_2->numBitsSpare_0 = stream_2->numBits0_0;
        stream_2->data0_0 = stream_2->data1_0;
        uint _S204;
        if((stream_2->finalByteOffset_0) == (stream_2->lastByteOffset_0))
        {
            _S204 = 1073741888U - stream_2->bitsBeforeSegment_0;
        }
        else
        {
            _S204 = 64U;
        }
        stream_2->numBits0_0 = _S204;
        stream_2->needsFetchSoon_0 = true;
    }
    return ((stream_2->dataSpare_0) >> (stream_2->_32MinusMaxBitsPerCode_0)) | (uint((stream_2->data0_0) >> int(32)) >> (stream_2->_32MinusMaxBitsPerCode_0 + stream_2->numBitsSpare_0));
}

static __device__ void zstdgpu_SampleHuffmanSymbolAndBitcnt_0(uint * symbol_0, uint * bitcnt_0, uint state_0, uint GS_HuffmanTable_0)
{
    uint symbolAndBitcnt_0 = (zstdgpu_LdsLoadU32_0(GS_HuffmanTable_0 + (state_0 >> int(1)))) >> ((state_0 & 1U) << 4U);
    *symbol_0 = (symbolAndBitcnt_0 >> int(8)) & 255U;
    *bitcnt_0 = symbolAndBitcnt_0 & 255U;
    return;
}

static __device__ void zstdgpu_TypedStoreU8_0(RWStructuredBuffer<uchar> inoutBuffer_0, uint index_0, uint value_2)
{
    *(&(inoutBuffer_0)[index_0]) = uchar(value_2);
    return;
}

static __device__ uint zstdgpu_MaxI32_0(int a_2, int b_2)
{
    return uint((I32_max((a_2), (b_2))));
}

static __device__ void zstdgpu_HuffmanStream_Consume_0(zstdgpu_HuffmanStream_0 * stream_3, int actualBitCount_0)
{
    int ns_0 = int(stream_3->numBitsSpare_0);
    uint data0Consumed_0 = zstdgpu_MaxI32_0(int(0), actualBitCount_0 - ns_0);
    stream_3->numBitsSpare_0 = zstdgpu_MaxI32_0(int(0), ns_0 - actualBitCount_0);
    stream_3->dataSpare_0 = (stream_3->dataSpare_0) << actualBitCount_0;
    stream_3->numBits0_0 = stream_3->numBits0_0 - data0Consumed_0;
    stream_3->data0_0 = (stream_3->data0_0) << data0Consumed_0;
    return;
}

static __device__ bool zstdgpu_HuffmanStream_Ended_0(zstdgpu_HuffmanStream_0 * stream_4)
{
    bool _S205;
    if((stream_4->numBitsSpare_0) == 0U)
    {
        _S205 = (stream_4->numBits0_0) == 1073741824U;
    }
    else
    {
        _S205 = false;
    }
    return _S205;
}

static __device__ void zstdgpu_DecompressHuffmanCompressedLiterals_0(ByteAddressBuffer CompressedData_0, StructuredBuffer<zstdgpu_LitStreamInfo_0> LitRefs_0, RWStructuredBuffer<uchar> DecompressedLiterals_0, RWStructuredBuffer<uint> DecompressedLiteralsAsDwords_0, RWStructuredBuffer<uint> BlockSizePrefix_0, uint GS_HuffmanTable_1, uint groupId_2, uint threadId_1, uint htGroupStart_1, uint htLiteralStart_0, uint htLiteralCount_0, uint streamsPerGroup_1, uint bitsMax_0, uint tgSize_0)
{
    uint thisGroupLiteralStart_0 = (groupId_2 - htGroupStart_1) * streamsPerGroup_1;
    uint _S206 = zstdgpu_MinU32_0(htLiteralCount_0 - thisGroupLiteralStart_0, streamsPerGroup_1);
    uint literalIndex_0 = threadId_1;
    for(;;)
    {
        if((literalIndex_0 - threadId_1) < _S206)
        {
        }
        else
        {
            break;
        }
        if(literalIndex_0 < _S206)
        {
            zstdgpu_LitStreamInfo_0 _S207 = slang_ldg_2((&(LitRefs_0)[htLiteralStart_0 + thisGroupLiteralStart_0 + literalIndex_0]));
            uint byteAlignedEnd_0 = _S207.dst_0.offs_0 + _S207.dst_0.size_0;
            uint dwordAlignedEnd_0 = zstdgpu_MaxU32_0(_S207.dst_0.offs_0, byteAlignedEnd_0 & 4294967292U);
            uint dwordAlignedBeg_0 = zstdgpu_MinU32_0((_S207.dst_0.offs_0 + 3U) & 4294967292U, dwordAlignedEnd_0);
            zstdgpu_OffsetAndSize_0 _S208 = _S207.src_0;
            zstdgpu_HuffmanStream_0 stream_5;
            zstdgpu_HuffmanStream_InitWithSegment_0(&stream_5, CompressedData_0, &_S208, bitsMax_0);
            uint symbol_1 = 0U;
            uint bitcnt_1 = 0U;
            uint byteCursor_0 = _S207.dst_0.offs_0;
            for(;;)
            {
                if(byteCursor_0 < dwordAlignedBeg_0)
                {
                }
                else
                {
                    break;
                }
                uint state_1 = zstdgpu_HuffmanStream_GetFromFetched_0(&stream_5);
                zstdgpu_SampleHuffmanSymbolAndBitcnt_0(&symbol_1, &bitcnt_1, state_1, GS_HuffmanTable_1);
                uint _S209 = byteCursor_0 + 1U;
                zstdgpu_TypedStoreU8_0(DecompressedLiterals_0, byteCursor_0, symbol_1);
                zstdgpu_HuffmanStream_Consume_0(&stream_5, int(bitcnt_1));
                zstdgpu_HuffmanStream_ConditionalFetch_0(&stream_5);
                byteCursor_0 = _S209;
            }
            uint _S210 = dwordAlignedEnd_0 >> int(2);
            uint dwordIdx_0 = dwordAlignedBeg_0 >> int(2);
            for(;;)
            {
                if(dwordIdx_0 < _S210)
                {
                }
                else
                {
                    break;
                }
                uint state_2 = zstdgpu_HuffmanStream_GetFromFetched_0(&stream_5);
                zstdgpu_SampleHuffmanSymbolAndBitcnt_0(&symbol_1, &bitcnt_1, state_2, GS_HuffmanTable_1);
                uint dword_0 = 0U | symbol_1;
                zstdgpu_HuffmanStream_Consume_0(&stream_5, int(bitcnt_1));
                uint state_3 = zstdgpu_HuffmanStream_GetFromFetched_0(&stream_5);
                zstdgpu_SampleHuffmanSymbolAndBitcnt_0(&symbol_1, &bitcnt_1, state_3, GS_HuffmanTable_1);
                uint dword_1 = dword_0 | (symbol_1 << int(8));
                zstdgpu_HuffmanStream_Consume_0(&stream_5, int(bitcnt_1));
                uint state_4 = zstdgpu_HuffmanStream_GetFromFetched_0(&stream_5);
                zstdgpu_SampleHuffmanSymbolAndBitcnt_0(&symbol_1, &bitcnt_1, state_4, GS_HuffmanTable_1);
                uint dword_2 = dword_1 | (symbol_1 << int(16));
                zstdgpu_HuffmanStream_Consume_0(&stream_5, int(bitcnt_1));
                uint state_5 = zstdgpu_HuffmanStream_GetFromFetched_0(&stream_5);
                zstdgpu_HuffmanStream_ConditionalFetch_0(&stream_5);
                zstdgpu_SampleHuffmanSymbolAndBitcnt_0(&symbol_1, &bitcnt_1, state_5, GS_HuffmanTable_1);
                uint dword_3 = dword_2 | (symbol_1 << int(24));
                zstdgpu_HuffmanStream_Consume_0(&stream_5, int(bitcnt_1));
                *(&(DecompressedLiteralsAsDwords_0)[dwordIdx_0]) = dword_3;
                dwordIdx_0 = dwordIdx_0 + 1U;
            }
            uint byteCursor_1 = dwordAlignedEnd_0;
            for(;;)
            {
                if(byteCursor_1 < byteAlignedEnd_0)
                {
                }
                else
                {
                    break;
                }
                uint state_6 = zstdgpu_HuffmanStream_GetFromFetched_0(&stream_5);
                zstdgpu_SampleHuffmanSymbolAndBitcnt_0(&symbol_1, &bitcnt_1, state_6, GS_HuffmanTable_1);
                uint _S211 = byteCursor_1 + 1U;
                zstdgpu_TypedStoreU8_0(DecompressedLiterals_0, byteCursor_1, symbol_1);
                zstdgpu_HuffmanStream_Consume_0(&stream_5, int(bitcnt_1));
                zstdgpu_HuffmanStream_ConditionalFetch_0(&stream_5);
                byteCursor_1 = _S211;
            }
            zstdgpu_HuffmanStream_0 _S212 = stream_5;
            bool _S213 = zstdgpu_HuffmanStream_Ended_0(&_S212);
            if(!_S213)
            {
                *(&(BlockSizePrefix_0)[_S207.block_0]) = 2692349976U;
            }
        }
        literalIndex_0 = literalIndex_0 + tgSize_0;
    }
    return;
}

struct zstdgpu_InitHuffmanTableAndDecompressLiterals_SRT_0
{
    StructuredBuffer<uint> inLitGroupEndPerHuffmanTable_0;
    StructuredBuffer<zstdgpu_Counters_0> inCounters_0;
    StructuredBuffer<zstdgpu_LitStreamInfo_0> inLitRefs_0;
    ByteAddressBuffer inCompressedData_0;
    StructuredBuffer<uint> inHufWIdToHufLitId_0;
    StructuredBuffer<uint> inHufLitIdToLitStreamId_0;
    RWStructuredBuffer<uchar> inoutDecompressedLiterals_0;
    RWStructuredBuffer<uint> inoutDecompressedLiterals_Dwords_0;
    StructuredBuffer<uchar> inDecompressedHuffmanWeights_0;
    StructuredBuffer<uchar> inDecompressedHuffmanWeightCount_0;
    RWStructuredBuffer<uint> inoutBlockSizePrefix_0;
    uint tgOffset_2;
    uint workItemCount_1;
    uint streamsPerGroup_2;
};

static __device__ void zstdgpu_ShaderEntry_InitHuffmanTable_And_DecompressLiterals_0(zstdgpu_InitHuffmanTableAndDecompressLiterals_SRT_0 * srt_0, uint groupId_3, uint threadId_2, uint tgSize_1, uint _S214)
{
    uint htIndex_1 = 0U;
    uint htGroupStart_2 = 0U;
    uint htLiteralStart_1 = 0U;
    uint htLiteralCount_1 = 0U;
    StructuredBuffer<uint> _S215 = srt_0->inLitGroupEndPerHuffmanTable_0;
    StructuredBuffer<uint> _S216 = srt_0->inHufWIdToHufLitId_0;
    StructuredBuffer<uint> _S217 = srt_0->inHufLitIdToLitStreamId_0;
    zstdgpu_Counters_0 _S218 = slang_ldg_0((&(srt_0->inCounters_0)[int(0)]));
    zstdgpu_Counters_0 _S219 = slang_ldg_0((&(srt_0->inCounters_0)[int(0)]));
    zstdgpu_Counters_0 _S220 = slang_ldg_0((&(srt_0->inCounters_0)[int(0)]));
    zstdgpu_ConvertThreadgroupIdToDecompressLiteralsInputs_0(_S215, _S216, _S217, _S218.HufLit_0, _S219.HUF_Streams_0, _S220.Blocks_CMP_0, groupId_3, &htIndex_1, &htGroupStart_2, &htLiteralStart_1, &htLiteralCount_1);
    uint bitsMax_1 = 0U;
    uint codeTableSize_0 = 0U;
    zstdgpu_PreInitHuffmanTableToLds_0(srt_0->inDecompressedHuffmanWeights_0, srt_0->inDecompressedHuffmanWeightCount_0, htIndex_1, threadId_2, tgSize_1, &bitsMax_1, &codeTableSize_0, 256U, 578U, 0U, _S214);
    __syncthreads();
    uint _S221 = (zstdgpu_LdsLoadU32_0(578U + bitsMax_1)) >> 1U;
    uint statePairId_0 = threadId_2;
    for(;;)
    {
        if((statePairId_0 - threadId_2) < _S221)
        {
        }
        else
        {
            break;
        }
        if(statePairId_0 < _S221)
        {
            uint stateId0_0 = statePairId_0 << 1U;
            uint stateId1_0 = stateId0_0 + 1U;
            zstdgpu_LdsStoreU32_0(590U + statePairId_0, (((((zstdgpu_LdsLoadU32_0(zstdgpu_BinarySearchLds_0(0U, 0U, codeTableSize_0, stateId1_0, 16777215U))) >> int(24)) << int(8)) | (bitsMax_1 - zstdgpu_BinarySearchLds_0(578U, 0U, bitsMax_1 + 1U, stateId1_0, 4294967295U))) << int(16)) | ((((zstdgpu_LdsLoadU32_0(zstdgpu_BinarySearchLds_0(0U, 0U, codeTableSize_0, stateId0_0, 16777215U))) >> int(24)) << int(8)) | (bitsMax_1 - zstdgpu_BinarySearchLds_0(578U, 0U, bitsMax_1 + 1U, stateId0_0, 4294967295U))));
        }
        statePairId_0 = statePairId_0 + tgSize_1;
    }
    __syncthreads();
    zstdgpu_DecompressHuffmanCompressedLiterals_0(srt_0->inCompressedData_0, srt_0->inLitRefs_0, srt_0->inoutDecompressedLiterals_0, srt_0->inoutDecompressedLiterals_Dwords_0, srt_0->inoutBlockSizePrefix_0, 590U, groupId_3, threadId_2, htGroupStart_2, htLiteralStart_1, htLiteralCount_1, srt_0->streamsPerGroup_2, bitsMax_1, tgSize_1);
    return;
}

extern "C" __global__ void InitHuffmanTableAndDecompressLiterals()
{
    uint _S222 = 0U;
    uint2  _S223 = uint2 {blockIdx.x, blockIdx.y};
    uint _S224 = threadIdx.x;
    uint _S225 = __ballot_sync(4294967295U, true);
    zstdgpu_InitHuffmanTableAndDecompressLiterals_SRT_0 srt_1;
    (&srt_1)->inLitGroupEndPerHuffmanTable_0 = globalParams_0->ZstdInLitGroupEndPerHuffmanTable_0;
    StructuredBuffer<zstdgpu_Counters_0> _S226 = globalParams_0->ZstdInCounters_0;
    (&srt_1)->inCounters_0 = globalParams_0->ZstdInCounters_0;
    (&srt_1)->inLitRefs_0 = globalParams_0->ZstdInLitRefs_0;
    (&srt_1)->inCompressedData_0 = globalParams_0->ZstdInCompressedData_0;
    (&srt_1)->inHufWIdToHufLitId_0 = globalParams_0->ZstdInHufWIdToHufLitId_0;
    (&srt_1)->inHufLitIdToLitStreamId_0 = globalParams_0->ZstdInHufLitIdToLitStreamId_0;
    (&srt_1)->inoutDecompressedLiterals_0 = globalParams_0->ZstdInOutDecompressedLiterals_0;
    (&srt_1)->inoutDecompressedLiterals_Dwords_0 = globalParams_0->ZstdInOutDecompressedLiterals_Dwords_0;
    (&srt_1)->inDecompressedHuffmanWeights_0 = globalParams_0->ZstdInDecompressedHuffmanWeights_0;
    (&srt_1)->inDecompressedHuffmanWeightCount_0 = globalParams_0->ZstdInDecompressedHuffmanWeightCount_0;
    (&srt_1)->inoutBlockSizePrefix_0 = globalParams_0->ZstdInOutBlockSizePrefix_0;
    zstdgpu_InitHuffmanTableAndDecompressLiterals_Consts_0 _S227 = slang_ldg_3((&(globalParams_0->ZstdConstants_InitHuffmanTableAndDecompressLiterals_Buffer_0)[int(0)]));
    (&srt_1)->tgOffset_2 = _S227.tgOffset_0;
    zstdgpu_InitHuffmanTableAndDecompressLiterals_Consts_0 _S228 = slang_ldg_3((&(globalParams_0->ZstdConstants_InitHuffmanTableAndDecompressLiterals_Buffer_0)[int(0)]));
    (&srt_1)->workItemCount_1 = _S228.workItemCount_0;
    zstdgpu_InitHuffmanTableAndDecompressLiterals_Consts_0 _S229 = slang_ldg_3((&(globalParams_0->ZstdConstants_InitHuffmanTableAndDecompressLiterals_Buffer_0)[int(0)]));
    (&srt_1)->streamsPerGroup_2 = _S229.streamsPerGroup_0;
    uint groupId_4 = zstdgpu_ConvertTo32BitGroupId_0(_S223, _S227.tgOffset_0);
    zstdgpu_Counters_0 _S230 = slang_ldg_0((&(_S226)[int(0)]));
    bool _S231 = groupId_4 >= (_S230.DecompressLiteralsGroups_0);
    uint _S232 = __ballot_sync(_S225, _S231);
    if(_S231)
    {
        return;
    }
    else
    {
        uint _S233 = __ballot_sync(_S225, true);
        _S222 = _S233;
    }
    zstdgpu_ShaderEntry_InitHuffmanTable_And_DecompressLiterals_0(&srt_1, groupId_4, _S224, 32U, _S222);
    return;
}

