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

struct zstdgpu_FseInfo_0
{
    uint fseProbCountAndAccuracyLog2_0;
};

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

struct zstdgpu_InitFseTable_Consts_0
{
    uint tgOffset_0;
    uint workItemCount_0;
    uint tableType_0;
};

struct GlobalParams_0
{
    StructuredBuffer<short> ZstdInFseProbs_0;
    RWStructuredBuffer<uint> ZstdInOutFseElems_0;
    StructuredBuffer<zstdgpu_FseInfo_0> ZstdInFseInfos_0;
    StructuredBuffer<zstdgpu_Counters_0> ZstdInCounters_0;
    StructuredBuffer<zstdgpu_InitFseTable_Consts_0> ZstdConstants_InitFseTable_Buffer_0;
};

extern "C" { __constant__ GlobalParams_0 SLANG_globalParams; }
#define globalParams_0 (&SLANG_globalParams)
static __device__ uint WaveGetActiveMask_0(uint _S1)
{
    return geozl_ballot(_S1, 1);
}

static __device__ uint WavePrefixSum_0(uint expr_0, uint _S2)
{
    uint _S3 = (_wavePrefixSum((make_uint4 (WaveGetActiveMask_0(_S2), 0U, 0U, 0U)).x, (expr_0)) );
    return _S3;
}

static __device__ uint WaveActiveSum_0(uint expr_1, uint _S4)
{
    uint _S5 = (_waveSum((make_uint4 (WaveGetActiveMask_0(_S4), 0U, 0U, 0U)).x, (expr_1)));
    return _S5;
}

static __device__ uint WaveReadLaneFirst_0(uint expr_2, uint _S6)
{
    uint _S7 = (_waveReadFirst((WaveGetActiveMask_0(_S6)), (expr_2)));
    return _S7;
}

static __device__ zstdgpu_FseInfo_0 slang_ldg_0(zstdgpu_FseInfo_0 * ptr_0)
{
    uint _S8 = __ldg(&ptr_0->fseProbCountAndAccuracyLog2_0);
    zstdgpu_FseInfo_0 _S9 = { _S8 };
    return _S9;
}

static __device__ zstdgpu_Counters_0 slang_ldg_1(zstdgpu_Counters_0 * ptr_1)
{
    uint _S10 = __ldg(&ptr_1->FseHufW_0);
    uint _S11 = __ldg(&ptr_1->FseLLen_0);
    uint _S12 = __ldg(&ptr_1->FseOffs_0);
    uint _S13 = __ldg(&ptr_1->FseMLen_0);
    uint _S14 = __ldg(&ptr_1->DecompressLiteralsGroups_0);
    uint _S15 = __ldg(&ptr_1->HUF_WgtStreams_0);
    uint _S16 = __ldg(&ptr_1->Seq_Streams_DecodedItems_0);
    uint _S17 = __ldg(&ptr_1->HUF_Streams_DecodedBytes_0);
    uint _S18 = __ldg(&ptr_1->Seq_Streams_0);
    uint _S19 = __ldg(&ptr_1->HUF_Streams_0);
    uint _S20 = __ldg(&ptr_1->HufLit_0);
    uint _S21 = __ldg(&ptr_1->RAW_Streams_0);
    uint _S22 = __ldg(&ptr_1->RLE_Streams_0);
    uint _S23 = __ldg(&ptr_1->Blocks_RAW_0);
    uint _S24 = __ldg(&ptr_1->Blocks_RLE_0);
    uint _S25 = __ldg(&ptr_1->Blocks_CMP_0);
    uint _S26 = __ldg(&ptr_1->BlocksBytes_RAW_0);
    uint _S27 = __ldg(&ptr_1->BlocksBytes_RLE_0);
    uint _S28 = __ldg(&ptr_1->Frames_0);
    uint _S29 = __ldg(&ptr_1->Frames_UncompressedByteSize_0);
    uint _S30 = __ldg(&ptr_1->Frames_AcceptedUncompressedByteSize_0);
    uint _S31 = __ldg(&ptr_1->Frames_RequestTooLarge_0);
    zstdgpu_Counters_0 _S32 = { _S10, _S11, _S12, _S13, _S14, _S15, _S16, _S17, _S18, _S19, _S20, _S21, _S22, _S23, _S24, _S25, _S26, _S27, _S28, _S29, _S30, _S31 };
    return _S32;
}

static __device__ zstdgpu_InitFseTable_Consts_0 slang_ldg_2(zstdgpu_InitFseTable_Consts_0 * ptr_2)
{
    uint _S33 = __ldg(&ptr_2->tgOffset_0);
    uint _S34 = __ldg(&ptr_2->workItemCount_0);
    uint _S35 = __ldg(&ptr_2->tableType_0);
    zstdgpu_InitFseTable_Consts_0 _S36 = { _S33, _S34, _S35 };
    return _S36;
}

static __device__ uint zstdgpu_ConvertTo32BitGroupId_0(uint2  groupId_0, uint tgOffset_1)
{
    return tgOffset_1 + (((groupId_0.y) << 15U) + groupId_0.x);
}

static __device__ uint zstdgpu_ComputeFseDataStartLLen_0(uint indexLLen_0, uint cmpBlockCount_0)
{
    return 256U + cmpBlockCount_0 * 128U + indexLLen_0 * 512U;
}

static __device__ uint zstdgpu_ComputeFseDataStartOffs_0(uint indexOffs_0, uint cmpBlockCount_1)
{
    return 768U + cmpBlockCount_1 * 640U + indexOffs_0 * 256U;
}

static __device__ uint zstdgpu_ComputeFseDataStartMLen_0(uint indexMLen_0, uint cmpBlockCount_2)
{
    return 1024U + cmpBlockCount_2 * 896U + indexMLen_0 * 512U;
}

static __device__ uint zstdgpu_ComputeFseDataStartHufW_0(uint indexHufW_0, uint SLANG_anonymous_1_0)
{
    return 256U + indexHufW_0 * 128U;
}

static __device__ uint zstdgpu_MinU32_0(uint a_0, uint b_0)
{
    return (U32_min((a_0), (b_0)));
}

static __device__ uint zstdgpu_AlignUp_0(uint offset_0, uint alignment_0)
{
    uint alignmentBits_0 = alignment_0 - 1U;
    return (offset_0 + alignmentBits_0) & (~alignmentBits_0);
}

__device__ __shared__ FixedArray<uint, 803>  Lds_0;

static __device__ void zstdgpu_LdsStoreU32_0(uint offsetInUInt32_0, uint x_0)
{
    (*&Lds_0)[offsetInUInt32_0] = x_0;
    return;
}

static __device__ uint4  WaveActiveBallot_0(bool condition_0, uint _S37)
{
    uint _S38 = (__ballot_sync((WaveGetActiveMask_0(_S37)), (condition_0)));
    return make_uint4 (_S38);
}

static __device__ uint WaveActiveCountBits_0(bool value_0, uint _S39)
{
    uint _S40 = (__popc(__ballot_sync((WaveGetActiveMask_0(_S39)), (value_0))));
    return _S40;
}

static __device__ bool WaveIsFirstLane_0(uint _S41)
{
    uint _S42 = WaveGetActiveMask_0(_S41);
    bool _S43 = ((((_S42) & -(_S42)) == (WarpMask(1) << _getLaneId())));
    return _S43;
}

static __device__ uint zstdgpu_LdsLoadU32_0(uint offsetInUInt32_1)
{
    return (*&Lds_0)[offsetInUInt32_1];
}

static __device__ void zstdgpu_LdsAtomicMinU32_0(uint offsetInUInt32_2, uint x_1)
{
    uint _S44 = atomicMin(&(*&Lds_0)[offsetInUInt32_2], x_1);
    return;
}

static __device__ void zstdgpu_LdsAtomicMaxU32_0(uint offsetInUInt32_3, uint x_2)
{
    uint _S45 = atomicMax(&(*&Lds_0)[offsetInUInt32_3], x_2);
    return;
}

static __device__ void zstdgpu_LdsAtomicOrU32_0(uint offsetInUInt32_4, uint x_3)
{
    uint _S46 = atomicOr(&(*&Lds_0)[offsetInUInt32_4], x_3);
    return;
}

static __device__ void zstdgpu_GroupBallotLdsStore_0(uint laneCnt_0, uint VGPR_0, uint ballot_GroupDwStart_0, uint ballot_GroupDwCountPerBit_0, uint waveId_0, uint bitIdx_0, uint _S47)
{
    uint4  _S48 = WaveActiveBallot_0((VGPR_0 & (1U << bitIdx_0)) != 0U, _S47);
    bool _S49 = laneCnt_0 <= 16U;
    uint _S50 = __ballot_sync(_S47, _S49);
    if(_S49)
    {
        uint offsetInDw_0 = ballot_GroupDwCountPerBit_0 * bitIdx_0;
        uint ballotMaskCntPerDw_0 = 32U / laneCnt_0;
        uint _S51 = waveId_0 / ballotMaskCntPerDw_0;
        uint offsetInDw_1 = offsetInDw_0 + _S51;
        uint ballotMaskIdInDw_0 = waveId_0 % ballotMaskCntPerDw_0;
        zstdgpu_LdsAtomicOrU32_0(ballot_GroupDwStart_0 + offsetInDw_1, (_S48.x) << (ballotMaskIdInDw_0 * laneCnt_0));
    }
    else
    {
        if(laneCnt_0 == 32U)
        {
            zstdgpu_LdsStoreU32_0(ballot_GroupDwStart_0 + (ballot_GroupDwCountPerBit_0 * bitIdx_0 + waveId_0), _S48.x);
        }
        else
        {
            if(laneCnt_0 == 64U)
            {
                uint _S52 = ballot_GroupDwStart_0 + (ballot_GroupDwCountPerBit_0 * bitIdx_0 + waveId_0 * 2U);
                zstdgpu_LdsStoreU32_0(_S52, _S48.x);
                zstdgpu_LdsStoreU32_0(_S52 + 1U, _S48.y);
            }
            else
            {
                uint _S53 = ballot_GroupDwStart_0 + (ballot_GroupDwCountPerBit_0 * bitIdx_0 + waveId_0 * 4U);
                zstdgpu_LdsStoreU32_0(_S53, _S48.x);
                zstdgpu_LdsStoreU32_0(_S53 + 1U, _S48.y);
                zstdgpu_LdsStoreU32_0(_S53 + 2U, _S48.z);
                zstdgpu_LdsStoreU32_0(_S53 + 3U, _S48.w);
            }
        }
    }
    return;
}

static __device__ uint zstdgpu_CountBitsU32_0(uint v_0)
{
    return (U32_countbits((v_0)));
}

static __device__ uint zstdgpu_FindFirstBitHiU32_0(uint v_1)
{
    return (U32_firstbithigh((v_1)));
}

static __device__ uint zstdgpu_PackFseElem_0(uint symbol_0, uint bitcnt_0, uint nstate_0)
{
    return ((nstate_0 << int(16)) | (bitcnt_0 << int(8))) | symbol_0;
}

struct zstdgpu_InitFseTable_SRT_0
{
    StructuredBuffer<short> inFseProbs_0;
    RWStructuredBuffer<uint> inoutFseElems_0;
    StructuredBuffer<zstdgpu_FseInfo_0> inFseInfos_0;
    StructuredBuffer<zstdgpu_Counters_0> inCounters_0;
    uint tgOffset_2;
    uint workItemCount_1;
    uint tableType_1;
    uint tableStartIndex_0;
    uint tableDataStart_0;
    uint tableDataCount_0;
};

static __device__ void zstdgpu_ShaderEntry_InitFseTable_0(zstdgpu_InitFseTable_SRT_0 * srt_0, uint groupId_1, uint i_0, uint _S54)
{
    uint wave_0;
    uint positiveFrq_0;
    uint _S55;
    uint _S56;
    uint wave_1;
    uint This_Wave_NegativeFrqSymStart_0;
    uint This_Wave_PositiveFrqSymCount_0;
    uint This_Wave_PositiveFrqSumStart_0;
    uint compactedSymIndex_0;
    uint compactedSymCount_0;
    uint _S57;
    int frq_0;
    uint _S58;
    uint _S59;
    uint _S60;
    uint _S61;
    uint _S62 = ((warpSize));
    uint laneCnt_1 = zstdgpu_MinU32_0(128U, _S62);
    uint _S63 = 128U / laneCnt_1;
    uint _S64 = i_0 / laneCnt_1;
    uint _S65 = WaveReadLaneFirst_0(_S64, _S54);
    uint tableIndex_0 = srt_0->tableStartIndex_0 + groupId_1;
    uint _S66 = tableIndex_0 * 64U;
    uint _S67 = srt_0->tableDataStart_0 + groupId_1 * srt_0->tableDataCount_0;
    zstdgpu_FseInfo_0 _S68 = slang_ldg_0((&(srt_0->inFseInfos_0)[256U + tableIndex_0]));
    uint accuracyLog2_0 = (_S68.fseProbCountAndAccuracyLog2_0) >> 8U;
    uint frqDataCount_0 = zstdgpu_MinU32_0((_S68.fseProbCountAndAccuracyLog2_0) & 255U, 64U);
    uint tblAllDataCount_0 = zstdgpu_MinU32_0(1U << accuracyLog2_0, 512U);
    uint _S69 = zstdgpu_AlignUp_0(frqDataCount_0, 128U);
    uint _S70 = zstdgpu_AlignUp_0(tblAllDataCount_0, 128U);
    bool _S71 = i_0 == 0U;
    uint _S72 = __ballot_sync(_S54, _S71);
    uint workItemId_0;
    if(_S71)
    {
        zstdgpu_LdsStoreU32_0(288U, tblAllDataCount_0);
        zstdgpu_LdsStoreU32_0(289U, 0U);
        zstdgpu_LdsStoreU32_0(290U, 0U);
        uint _S73 = __ballot_sync(_S54, true);
        workItemId_0 = _S73;
    }
    else
    {
        uint _S74 = __ballot_sync(_S54, true);
        workItemId_0 = _S74;
    }
    uint symbol_1 = i_0;
    uint waveOfs_0 = workItemId_0;
    for(;;)
    {
        uint _S75 = 0U;
        bool _S76 = (symbol_1 - i_0) < _S69;
        uint _S77 = __ballot_sync(waveOfs_0, _S76);
        if(_S76)
        {
            uint _S78 = __ballot_sync(waveOfs_0, true);
            _S75 = _S78;
        }
        else
        {
            uint _S79 = __ballot_sync(waveOfs_0, false);
            uint _S80 = __ballot_sync(waveOfs_0, false);
            uint _S81 = __ballot_sync(workItemId_0, true);
            _S59 = _S81;
            break;
        }
        bool _S82 = symbol_1 < _S69;
        uint _S83 = __ballot_sync(_S75, _S82);
        if(_S82)
        {
            bool _S84 = symbol_1 < frqDataCount_0;
            uint _S85 = __ballot_sync(_S83, _S84);
            if(_S84)
            {
                short _S86 = __ldg((&(srt_0->inFseProbs_0)[_S66 + symbol_1]));
                int _S87 = int(_S86);
                uint _S88 = __ballot_sync(_S83, true);
                frq_0 = _S87;
                wave_0 = _S88;
            }
            else
            {
                uint _S89 = __ballot_sync(_S83, true);
                frq_0 = int(0);
                wave_0 = _S89;
            }
            bool isNegativeFrq_0 = frq_0 == int(-1);
            bool isPositiveFrq_0 = frq_0 > int(0);
            uint _S90 = __ballot_sync(wave_0, isPositiveFrq_0);
            if(isPositiveFrq_0)
            {
                uint _S91 = uint(frq_0);
                uint _S92 = __ballot_sync(wave_0, true);
                positiveFrq_0 = _S91;
                _S55 = _S92;
            }
            else
            {
                uint _S93 = __ballot_sync(wave_0, true);
                positiveFrq_0 = 0U;
                _S55 = _S93;
            }
            uint _S94 = WaveActiveCountBits_0(isNegativeFrq_0, _S55);
            uint _S95 = WaveActiveCountBits_0(isPositiveFrq_0, _S55);
            uint _S96 = WaveActiveSum_0(positiveFrq_0, _S55);
            __syncthreads();
            bool _S97 = WaveIsFirstLane_0(_S55);
            uint _S98 = __ballot_sync(_S55, _S97);
            if(_S97)
            {
                zstdgpu_LdsStoreU32_0(192U + _S65, _S94);
                zstdgpu_LdsStoreU32_0(224U + _S65, _S95);
                zstdgpu_LdsStoreU32_0(256U + _S65, _S96);
                uint _S99 = __ballot_sync(_S55, true);
                _S56 = _S99;
            }
            else
            {
                uint _S100 = __ballot_sync(_S55, true);
                _S56 = _S100;
            }
            uint _S101 = zstdgpu_LdsLoadU32_0(288U);
            uint _S102 = zstdgpu_LdsLoadU32_0(289U);
            uint _S103 = zstdgpu_LdsLoadU32_0(290U);
            __syncthreads();
            wave_1 = 0U;
            This_Wave_NegativeFrqSymStart_0 = _S101;
            This_Wave_PositiveFrqSymCount_0 = _S102;
            This_Wave_PositiveFrqSumStart_0 = _S103;
            compactedSymIndex_0 = _S56;
            for(;;)
            {
                bool _S104 = wave_1 < _S65;
                uint _S105 = __ballot_sync(compactedSymIndex_0, _S104);
                if(_S104)
                {
                    uint _S106 = __ballot_sync(compactedSymIndex_0, true);
                }
                else
                {
                    uint _S107 = __ballot_sync(compactedSymIndex_0, false);
                    uint _S108 = __ballot_sync(compactedSymIndex_0, false);
                    uint _S109 = __ballot_sync(_S56, true);
                    _S58 = _S109;
                    break;
                }
                uint This_Wave_NegativeFrqSymStart_1 = This_Wave_NegativeFrqSymStart_0 - zstdgpu_LdsLoadU32_0(192U + wave_1);
                uint This_Wave_PositiveFrqSymCount_1 = This_Wave_PositiveFrqSymCount_0 + zstdgpu_LdsLoadU32_0(224U + wave_1);
                uint This_Wave_PositiveFrqSumStart_1 = This_Wave_PositiveFrqSumStart_0 + zstdgpu_LdsLoadU32_0(256U + wave_1);
                uint _S110 = __ballot_sync(compactedSymIndex_0, true);
                wave_1 = wave_1 + 1U;
                This_Wave_NegativeFrqSymStart_0 = This_Wave_NegativeFrqSymStart_1;
                This_Wave_PositiveFrqSymCount_0 = This_Wave_PositiveFrqSymCount_1;
                This_Wave_PositiveFrqSumStart_0 = This_Wave_PositiveFrqSumStart_1;
                compactedSymIndex_0 = _S110;
            }
            uint Candidate_BlockWide_NegativeFrqSymStart_0 = This_Wave_NegativeFrqSymStart_0 - _S94;
            uint Candidate_BlockWide_PositiveFrqSymCount_0 = This_Wave_PositiveFrqSymCount_0 + _S95;
            uint Candidate_BlockWide_PositiveFrqSumStart_0 = This_Wave_PositiveFrqSumStart_0 + _S96;
            bool _S111 = WaveIsFirstLane_0(_S58);
            uint _S112 = __ballot_sync(_S58, _S111);
            if(_S111)
            {
                zstdgpu_LdsAtomicMinU32_0(288U, Candidate_BlockWide_NegativeFrqSymStart_0);
                zstdgpu_LdsAtomicMaxU32_0(289U, Candidate_BlockWide_PositiveFrqSymCount_0);
                zstdgpu_LdsAtomicMaxU32_0(290U, Candidate_BlockWide_PositiveFrqSumStart_0);
                uint _S113 = __ballot_sync(_S58, true);
                compactedSymCount_0 = _S113;
            }
            else
            {
                uint _S114 = __ballot_sync(_S58, true);
                compactedSymCount_0 = _S114;
            }
            uint _S115 = __ballot_sync(compactedSymCount_0, isNegativeFrq_0);
            if(isNegativeFrq_0)
            {
                uint _S116 = WavePrefixSum_0(1U, _S115);
                zstdgpu_LdsStoreU32_0(291U + (This_Wave_NegativeFrqSymStart_0 - _S116 - 1U), symbol_1);
                uint _S117 = __ballot_sync(compactedSymCount_0, true);
                _S57 = _S117;
            }
            else
            {
                uint _S118 = __ballot_sync(compactedSymCount_0, true);
                _S57 = _S118;
            }
            uint _S119 = __ballot_sync(_S57, isPositiveFrq_0);
            if(isPositiveFrq_0)
            {
                uint _S120 = WavePrefixSum_0(1U, _S119);
                uint positiveFrqSymIndex_0 = This_Wave_PositiveFrqSymCount_0 + _S120;
                uint _S121 = WavePrefixSum_0(positiveFrq_0, _S119);
                zstdgpu_LdsStoreU32_0(positiveFrqSymIndex_0, (symbol_1 << int(24)) | (This_Wave_PositiveFrqSumStart_0 + _S121));
                uint _S122 = __ballot_sync(_S57, true);
            }
            else
            {
                uint _S123 = __ballot_sync(_S57, true);
            }
            uint _S124 = __ballot_sync(_S75, true);
        }
        else
        {
            uint _S125 = __ballot_sync(_S75, true);
        }
        uint _S126 = __ballot_sync(waveOfs_0, true);
        symbol_1 = symbol_1 + 128U;
        waveOfs_0 = _S126;
    }
    __syncthreads();
    uint _S127 = zstdgpu_LdsLoadU32_0(288U);
    uint _S128 = zstdgpu_LdsLoadU32_0(289U);
    uint _S129 = zstdgpu_LdsLoadU32_0(290U);
    __syncthreads();
    zstdgpu_LdsStoreU32_0(289U, 0U);
    uint _S130 = (tblAllDataCount_0 >> int(1)) + (tblAllDataCount_0 >> int(3)) + 3U;
    uint _S131 = tblAllDataCount_0 - 1U;
    workItemId_0 = i_0;
    symbol_1 = _S59;
    for(;;)
    {
        uint _S132 = 0U;
        bool _S133 = (workItemId_0 - i_0) < _S70;
        uint _S134 = __ballot_sync(symbol_1, _S133);
        if(_S133)
        {
            uint _S135 = __ballot_sync(symbol_1, true);
            _S132 = _S135;
        }
        else
        {
            uint _S136 = __ballot_sync(symbol_1, false);
            uint _S137 = __ballot_sync(symbol_1, false);
            uint _S138 = __ballot_sync(_S59, true);
            _S61 = _S138;
            break;
        }
        bool _S139 = workItemId_0 < _S70;
        uint _S140 = __ballot_sync(_S132, _S139);
        if(_S139)
        {
            uint positiveFrqSymIndex_1 = (workItemId_0 * _S130) & _S131;
            bool isPositiveFrqSymIndex_0 = positiveFrqSymIndex_1 < _S127;
            uint _S141 = WaveActiveCountBits_0(isPositiveFrqSymIndex_0, _S140);
            __syncthreads();
            bool _S142 = WaveIsFirstLane_0(_S140);
            uint _S143 = __ballot_sync(_S140, _S142);
            if(_S142)
            {
                zstdgpu_LdsStoreU32_0(224U + _S65, _S141);
                uint _S144 = __ballot_sync(_S140, true);
                waveOfs_0 = _S144;
            }
            else
            {
                uint _S145 = __ballot_sync(_S140, true);
                waveOfs_0 = _S145;
            }
            uint _S146 = zstdgpu_LdsLoadU32_0(289U);
            __syncthreads();
            wave_0 = 0U;
            positiveFrq_0 = _S146;
            _S55 = waveOfs_0;
            for(;;)
            {
                bool _S147 = wave_0 < _S65;
                uint _S148 = __ballot_sync(_S55, _S147);
                if(_S147)
                {
                    uint _S149 = __ballot_sync(_S55, true);
                }
                else
                {
                    uint _S150 = __ballot_sync(_S55, false);
                    uint _S151 = __ballot_sync(_S55, false);
                    uint _S152 = __ballot_sync(waveOfs_0, true);
                    _S60 = _S152;
                    break;
                }
                uint This_Wave_PositiveFrqSymIndexStart_0 = positiveFrq_0 + zstdgpu_LdsLoadU32_0(224U + wave_0);
                uint _S153 = __ballot_sync(_S55, true);
                wave_0 = wave_0 + 1U;
                positiveFrq_0 = This_Wave_PositiveFrqSymIndexStart_0;
                _S55 = _S153;
            }
            uint _S154 = __ballot_sync(_S60, isPositiveFrqSymIndex_0);
            if(isPositiveFrqSymIndex_0)
            {
                uint _S155 = __ballot_sync(_S60, true);
                _S56 = 1U;
                wave_1 = _S155;
            }
            else
            {
                uint _S156 = __ballot_sync(_S60, true);
                _S56 = 0U;
                wave_1 = _S156;
            }
            uint _S157 = WavePrefixSum_0(_S56, wave_1);
            uint positiveFrqSymIndexStart_0 = positiveFrq_0 + _S157;
            uint _S158 = __ballot_sync(wave_1, isPositiveFrqSymIndex_0);
            bool _S159;
            if(isPositiveFrqSymIndex_0)
            {
                bool _S160 = positiveFrqSymIndexStart_0 < _S129;
                uint _S161 = __ballot_sync(wave_1, true);
                _S159 = _S160;
                This_Wave_NegativeFrqSymStart_0 = _S161;
            }
            else
            {
                uint _S162 = __ballot_sync(wave_1, true);
                _S159 = false;
                This_Wave_NegativeFrqSymStart_0 = _S162;
            }
            uint _S163 = WaveActiveCountBits_0(_S159, This_Wave_NegativeFrqSymStart_0);
            uint positiveFrqSymIndexCount_0 = positiveFrq_0 + _S163;
            bool _S164 = WaveIsFirstLane_0(This_Wave_NegativeFrqSymStart_0);
            uint _S165 = __ballot_sync(This_Wave_NegativeFrqSymStart_0, _S164);
            if(_S164)
            {
                zstdgpu_LdsAtomicMaxU32_0(289U, positiveFrqSymIndexCount_0);
                uint _S166 = __ballot_sync(This_Wave_NegativeFrqSymStart_0, true);
                This_Wave_PositiveFrqSymCount_0 = _S166;
            }
            else
            {
                uint _S167 = __ballot_sync(This_Wave_NegativeFrqSymStart_0, true);
                This_Wave_PositiveFrqSymCount_0 = _S167;
            }
            uint _S168 = __ballot_sync(This_Wave_PositiveFrqSymCount_0, isPositiveFrqSymIndex_0);
            bool _S169;
            if(isPositiveFrqSymIndex_0)
            {
                bool _S170 = positiveFrqSymIndexStart_0 < _S129;
                uint _S171 = __ballot_sync(This_Wave_PositiveFrqSymCount_0, true);
                _S169 = _S170;
                This_Wave_PositiveFrqSumStart_0 = _S171;
            }
            else
            {
                uint _S172 = __ballot_sync(This_Wave_PositiveFrqSymCount_0, true);
                _S169 = false;
                This_Wave_PositiveFrqSumStart_0 = _S172;
            }
            uint _S173 = __ballot_sync(This_Wave_PositiveFrqSumStart_0, _S169);
            if(_S169)
            {
                compactedSymIndex_0 = 0U;
                compactedSymCount_0 = _S128;
                _S57 = _S173;
                for(;;)
                {
                    uint _S174 = 0U;
                    bool _S175 = compactedSymCount_0 > 1U;
                    uint _S176 = __ballot_sync(_S57, _S175);
                    if(_S175)
                    {
                        uint _S177 = __ballot_sync(_S57, true);
                        _S174 = _S177;
                    }
                    else
                    {
                        uint _S178 = __ballot_sync(_S57, false);
                        uint _S179 = __ballot_sync(_S173, true);
                        break;
                    }
                    uint compactedSymIndexOfs_0 = compactedSymCount_0 >> int(1);
                    uint compactedSymIndexNxt_0 = compactedSymIndex_0 + compactedSymIndexOfs_0;
                    bool _S180 = positiveFrqSymIndexStart_0 < ((zstdgpu_LdsLoadU32_0(compactedSymIndexNxt_0)) & 16777215U);
                    uint _S181 = __ballot_sync(_S174, _S180);
                    if(_S180)
                    {
                        uint _S182 = __ballot_sync(_S174, true);
                        _S57 = _S182;
                    }
                    else
                    {
                        uint _S183 = __ballot_sync(_S174, true);
                        compactedSymIndex_0 = compactedSymIndexNxt_0;
                        _S57 = _S183;
                    }
                    compactedSymCount_0 = compactedSymCount_0 - compactedSymIndexOfs_0;
                }
                zstdgpu_LdsStoreU32_0(291U + positiveFrqSymIndex_1, (zstdgpu_LdsLoadU32_0(compactedSymIndex_0)) >> int(24));
                uint _S184 = __ballot_sync(This_Wave_PositiveFrqSumStart_0, true);
            }
            else
            {
                uint _S185 = __ballot_sync(This_Wave_PositiveFrqSumStart_0, true);
            }
            uint _S186 = __ballot_sync(_S132, true);
        }
        else
        {
            uint _S187 = __ballot_sync(_S132, true);
        }
        uint _S188 = __ballot_sync(symbol_1, true);
        workItemId_0 = workItemId_0 + 128U;
        symbol_1 = _S188;
    }
    uint _S189 = ((warpSize));
    bool _S190 = _S189 <= 16U;
    uint _S191 = __ballot_sync(_S61, _S190);
    if(_S190)
    {
        workItemId_0 = i_0;
        symbol_1 = _S191;
        for(;;)
        {
            uint _S192 = 0U;
            bool _S193 = (workItemId_0 - i_0) < 128U;
            uint _S194 = __ballot_sync(symbol_1, _S193);
            if(_S193)
            {
                uint _S195 = __ballot_sync(symbol_1, true);
                _S192 = _S195;
            }
            else
            {
                uint _S196 = __ballot_sync(symbol_1, false);
                uint _S197 = __ballot_sync(symbol_1, false);
                uint _S198 = __ballot_sync(_S191, true);
                break;
            }
            bool _S199 = workItemId_0 < 128U;
            uint _S200 = __ballot_sync(_S192, _S199);
            if(_S199)
            {
                zstdgpu_LdsStoreU32_0(64U + workItemId_0, 0U);
                uint _S201 = __ballot_sync(_S192, true);
            }
            else
            {
                uint _S202 = __ballot_sync(_S192, true);
            }
            uint _S203 = __ballot_sync(symbol_1, true);
            workItemId_0 = workItemId_0 + 128U;
            symbol_1 = _S203;
        }
        uint _S204 = __ballot_sync(_S61, true);
        workItemId_0 = _S204;
    }
    else
    {
        uint _S205 = __ballot_sync(_S61, true);
        workItemId_0 = _S205;
    }
    __syncthreads();
    uint _S206 = workItemId_0;
    workItemId_0 = i_0;
    waveOfs_0 = _S65;
    symbol_1 = _S206;
    for(;;)
    {
        uint _S207 = 0U;
        bool _S208 = (workItemId_0 - i_0) < tblAllDataCount_0;
        uint _S209 = __ballot_sync(symbol_1, _S208);
        if(_S208)
        {
            uint _S210 = __ballot_sync(symbol_1, true);
            _S207 = _S210;
        }
        else
        {
            break;
        }
        bool _S211 = workItemId_0 < tblAllDataCount_0;
        uint _S212 = __ballot_sync(_S207, _S211);
        if(_S211)
        {
            uint symbol_2 = zstdgpu_LdsLoadU32_0(291U + workItemId_0);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, symbol_2, 64U, 16U, waveOfs_0, 0U, _S212);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, symbol_2, 64U, 16U, waveOfs_0, 1U, _S212);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, symbol_2, 64U, 16U, waveOfs_0, 2U, _S212);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, symbol_2, 64U, 16U, waveOfs_0, 3U, _S212);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, symbol_2, 64U, 16U, waveOfs_0, 4U, _S212);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, symbol_2, 64U, 16U, waveOfs_0, 5U, _S212);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, symbol_2, 64U, 16U, waveOfs_0, 6U, _S212);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, symbol_2, 64U, 16U, waveOfs_0, 7U, _S212);
            uint waveOfs_1 = waveOfs_0 + _S63;
            uint _S213 = __ballot_sync(_S207, true);
            waveOfs_0 = waveOfs_1;
        }
        else
        {
            uint _S214 = __ballot_sync(_S207, true);
        }
        uint _S215 = __ballot_sync(symbol_1, true);
        workItemId_0 = workItemId_0 + 128U;
        symbol_1 = _S215;
    }
    __syncthreads();
    workItemId_0 = i_0;
    for(;;)
    {
        if((workItemId_0 - i_0) < tblAllDataCount_0)
        {
        }
        else
        {
            break;
        }
        if(workItemId_0 < tblAllDataCount_0)
        {
            uint uintIdx_0 = workItemId_0 >> int(5);
            uint uintOfs_0 = workItemId_0 & 31U;
            uint symbol_3 = zstdgpu_LdsLoadU32_0(291U + workItemId_0);
            wave_0 = 0U;
            positiveFrq_0 = 0U;
            for(;;)
            {
                if(wave_0 < uintIdx_0)
                {
                }
                else
                {
                    break;
                }
                uint prefix_0 = positiveFrq_0 + zstdgpu_CountBitsU32_0((((((((4294967295U & ((((symbol_3 >> int(0)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(64U + wave_0)))) & ((((symbol_3 >> int(1)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(80U + wave_0)))) & ((((symbol_3 >> int(2)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(96U + wave_0)))) & ((((symbol_3 >> int(3)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(112U + wave_0)))) & ((((symbol_3 >> int(4)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(128U + wave_0)))) & ((((symbol_3 >> int(5)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(144U + wave_0)))) & ((((symbol_3 >> int(6)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(160U + wave_0)))) & ((((symbol_3 >> int(7)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(176U + wave_0))));
                wave_0 = wave_0 + 1U;
                positiveFrq_0 = prefix_0;
            }
            uint prefix_1 = positiveFrq_0 + zstdgpu_CountBitsU32_0((((((((((1U << uintOfs_0) - 1U) & ((((symbol_3 >> int(0)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(64U + uintIdx_0)))) & ((((symbol_3 >> int(1)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(80U + uintIdx_0)))) & ((((symbol_3 >> int(2)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(96U + uintIdx_0)))) & ((((symbol_3 >> int(3)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(112U + uintIdx_0)))) & ((((symbol_3 >> int(4)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(128U + uintIdx_0)))) & ((((symbol_3 >> int(5)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(144U + uintIdx_0)))) & ((((symbol_3 >> int(6)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(160U + uintIdx_0)))) & ((((symbol_3 >> int(7)) & 1U) + 4294967295U) ^ (zstdgpu_LdsLoadU32_0(176U + uintIdx_0))));
            short _S216 = __ldg((&(srt_0->inFseProbs_0)[_S66 + symbol_3]));
            int prob_0 = int(_S216);
            if(prob_0 < int(0))
            {
                frq_0 = int(1);
            }
            else
            {
                frq_0 = prob_0;
            }
            uint nstate_1 = prefix_1 + uint(frq_0);
            uint bitcnt_1 = accuracyLog2_0 - zstdgpu_FindFirstBitHiU32_0(nstate_1);
            *(&(srt_0->inoutFseElems_0)[_S67 + workItemId_0]) = zstdgpu_PackFseElem_0(symbol_3, bitcnt_1, (nstate_1 << bitcnt_1) - tblAllDataCount_0);
        }
        workItemId_0 = workItemId_0 + 128U;
    }
    return;
}

extern "C" __global__ void InitFseTable()
{
    uint _S217 = 0U;
    uint2  _S218 = uint2 {blockIdx.x, blockIdx.y};
    uint _S219 = threadIdx.x;
    uint _S220 = __ballot_sync(4294967295U, true);
    zstdgpu_InitFseTable_SRT_0 srt_1;
    (&srt_1)->inFseProbs_0 = globalParams_0->ZstdInFseProbs_0;
    (&srt_1)->inoutFseElems_0 = globalParams_0->ZstdInOutFseElems_0;
    (&srt_1)->inFseInfos_0 = globalParams_0->ZstdInFseInfos_0;
    (&srt_1)->inCounters_0 = globalParams_0->ZstdInCounters_0;
    zstdgpu_InitFseTable_Consts_0 _S221 = slang_ldg_2((&(globalParams_0->ZstdConstants_InitFseTable_Buffer_0)[int(0)]));
    (&srt_1)->tgOffset_2 = _S221.tgOffset_0;
    zstdgpu_InitFseTable_Consts_0 _S222 = slang_ldg_2((&(globalParams_0->ZstdConstants_InitFseTable_Buffer_0)[int(0)]));
    (&srt_1)->workItemCount_1 = _S222.workItemCount_0;
    zstdgpu_InitFseTable_Consts_0 _S223 = slang_ldg_2((&(globalParams_0->ZstdConstants_InitFseTable_Buffer_0)[int(0)]));
    (&srt_1)->tableType_1 = _S223.tableType_0;
    uint groupId_2 = zstdgpu_ConvertTo32BitGroupId_0(_S218, _S221.tgOffset_0);
    bool _S224 = groupId_2 >= (_S222.workItemCount_0);
    uint _S225 = __ballot_sync(_S220, _S224);
    if(_S224)
    {
        return;
    }
    else
    {
        uint _S226 = __ballot_sync(_S220, true);
        _S217 = _S226;
    }
    zstdgpu_Counters_0 _S227 = slang_ldg_1((&((&srt_1)->inCounters_0)[int(0)]));
    bool _S228 = ((&srt_1)->tableType_1) == 1U;
    uint _S229 = __ballot_sync(_S217, _S228);
    uint _S230;
    if(_S228)
    {
        (&srt_1)->tableStartIndex_0 = _S227.Blocks_CMP_0;
        (&srt_1)->tableDataStart_0 = zstdgpu_ComputeFseDataStartLLen_0(0U, _S227.Blocks_CMP_0);
        (&srt_1)->tableDataCount_0 = 512U;
        uint _S231 = __ballot_sync(_S217, true);
        _S230 = _S231;
    }
    else
    {
        uint _S232 = _S217 & (~_S229);
        bool _S233 = ((&srt_1)->tableType_1) == 2U;
        uint _S234 = __ballot_sync(_S232, _S233);
        if(_S233)
        {
            (&srt_1)->tableStartIndex_0 = 2U * _S227.Blocks_CMP_0 + 1U;
            (&srt_1)->tableDataStart_0 = zstdgpu_ComputeFseDataStartOffs_0(0U, _S227.Blocks_CMP_0);
            (&srt_1)->tableDataCount_0 = 256U;
            uint _S235 = __ballot_sync(_S232, true);
        }
        else
        {
            uint _S236 = _S232 & (~_S234);
            bool _S237 = ((&srt_1)->tableType_1) == 3U;
            uint _S238 = __ballot_sync(_S236, _S237);
            if(_S237)
            {
                (&srt_1)->tableStartIndex_0 = 3U * _S227.Blocks_CMP_0 + 2U;
                (&srt_1)->tableDataStart_0 = zstdgpu_ComputeFseDataStartMLen_0(0U, _S227.Blocks_CMP_0);
                (&srt_1)->tableDataCount_0 = 512U;
                uint _S239 = __ballot_sync(_S236, true);
            }
            else
            {
                (&srt_1)->tableStartIndex_0 = 0U;
                (&srt_1)->tableDataStart_0 = zstdgpu_ComputeFseDataStartHufW_0(0U, _S227.Blocks_CMP_0);
                (&srt_1)->tableDataCount_0 = 128U;
                uint _S240 = __ballot_sync(_S236, true);
            }
            uint _S241 = __ballot_sync(_S232, true);
        }
        uint _S242 = __ballot_sync(_S217, true);
        _S230 = _S242;
    }
    zstdgpu_ShaderEntry_InitFseTable_0(&srt_1, groupId_2, _S219, _S230);
    return;
}

