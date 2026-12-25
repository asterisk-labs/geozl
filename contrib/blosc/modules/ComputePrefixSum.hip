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

struct zstdgpu_ComputePrefixSum_Consts_0
{
    uint tgOffset_0;
    uint workItemCount_0;
    uint literalsPerGroup_0;
};

struct GlobalParams_0
{
    StructuredBuffer<uint> ZstdInHufWIdToHufLitId_0;
    StructuredBuffer<uint> ZstdInHufLitIdToLitStreamId_0;
    RWStructuredBuffer<uint> ZstdInOutLitGroupEndPerHuffmanTable_0;
    RWStructuredBuffer<uint> ZstdInOutLitGroupEndPerHuffmanTableLookback_0;
    RWStructuredBuffer<zstdgpu_Counters_0> ZstdInOutCounters_0;
    StructuredBuffer<zstdgpu_ComputePrefixSum_Consts_0> ZstdConstants_ComputePrefixSum_Buffer_0;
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

static __device__ uint WaveReadLaneFirst_0(uint expr_1, uint _S6)
{
    uint _S7 = (_waveReadFirst((WaveGetActiveMask_0(_S6)), (expr_1)));
    return _S7;
}

static __device__ zstdgpu_ComputePrefixSum_Consts_0 slang_ldg_0(zstdgpu_ComputePrefixSum_Consts_0 * ptr_0)
{
    uint _S8 = __ldg(&ptr_0->tgOffset_0);
    uint _S9 = __ldg(&ptr_0->workItemCount_0);
    uint _S10 = __ldg(&ptr_0->literalsPerGroup_0);
    zstdgpu_ComputePrefixSum_Consts_0 _S11 = { _S8, _S9, _S10 };
    return _S11;
}

static __device__ uint zstdgpu_ConvertTo32BitGroupId_0(uint2  groupId_0, uint tgOffset_1)
{
    return tgOffset_1 + (((groupId_0.y) << 15U) + groupId_0.x);
}

static __device__ uint WaveActiveCountBits_0(bool value_1, uint _S12)
{
    uint _S13 = (__popc(__ballot_sync((WaveGetActiveMask_0(_S12)), (value_1))));
    return _S13;
}

static __device__ uint zstdgpu_MinU32_0(uint a_0, uint b_0)
{
    return (U32_min((a_0), (b_0)));
}

static __device__ uint zstdgpu_FindFirstBitHiU32_0(uint v_0)
{
    return (U32_firstbithigh((v_0)));
}

static __device__ uint zstdgpu_Encode30BitLookbackSelf_0(uint x_0)
{
    return (x_0 & 1073741823U) | 1073741824U;
}

static __device__ uint zstdgpu_Decode30BitLookbackFlags_0(uint x_1)
{
    return x_1 & 3221225472U;
}

static __device__ uint zstdgpu_Decode30BitLookbackValue_0(uint x_2)
{
    return x_2 & 1073741823U;
}

static __device__ uint zstdgpu_Check30BitLookbackFull_0(uint flags_0)
{
    uint _S14;
    if(flags_0 == 2147483648U)
    {
        _S14 = 1U;
    }
    else
    {
        _S14 = 0U;
    }
    return _S14;
}

static __device__ uint zstdgpu_Encode30BitLookbackFull_0(uint x_3)
{
    return (x_3 & 1073741823U) | 2147483648U;
}

static __device__ uint zstdgpu_GlobalExclusivePrefixSum_0(RWStructuredBuffer<uint> lookback_0, uint vgprExclusivePrefix_0, uint vgprCount_0, uint globalThreadIdx_0, uint tgroupThreadCnt_0, uint _S15)
{
    uint _S16;
    uint _S17 = ((warpSize));
    uint _S18 = WaveReadLaneFirst_0(globalThreadIdx_0 >> (zstdgpu_FindFirstBitHiU32_0(zstdgpu_MinU32_0(tgroupThreadCnt_0, _S17))), _S15);
    uint _S19 = WaveActiveCountBits_0(true, _S15);
    uint lastLaneId_0 = _S19 - 1U;
    uint _S20 = WavePrefixSum_0(1U, _S15);
    uint vgprInclusivePrefix_0 = vgprExclusivePrefix_0 + vgprCount_0;
    bool _S21 = lastLaneId_0 == _S20;
    uint _S22 = __ballot_sync(_S15, _S21);
    uint prevBlockIndex_0;
    uint thisBlockExclusivePrefix_0;
    if(_S21)
    {
        uint vgprInclusivePrefixEncoded_0 = zstdgpu_Encode30BitLookbackSelf_0(vgprInclusivePrefix_0);
        uint _S23 = atomicCAS((&(lookback_0)[_S18]), 0U, vgprInclusivePrefixEncoded_0);
        bool _S24 = _S18 > 0U;
        uint _S25 = __ballot_sync(_S22, _S24);
        if(_S24)
        {
            prevBlockIndex_0 = _S18 - 1U;
            thisBlockExclusivePrefix_0 = 0U;
            uint _S26 = _S25;
            for(;;)
            {
                uint prevBlockPrefixOrSumEncoded_0 = atomicAdd((&(lookback_0)[prevBlockIndex_0]), 0U);
                uint flags_1 = zstdgpu_Decode30BitLookbackFlags_0(prevBlockPrefixOrSumEncoded_0);
                bool _S27 = flags_1 > 0U;
                uint _S28 = __ballot_sync(_S26, _S27);
                if(_S27)
                {
                    uint thisBlockExclusivePrefix_1 = thisBlockExclusivePrefix_0 + zstdgpu_Decode30BitLookbackValue_0(prevBlockPrefixOrSumEncoded_0);
                    _S16 = thisBlockExclusivePrefix_1;
                    bool _S29 = (zstdgpu_Check30BitLookbackFull_0(flags_1)) > 0U;
                    uint _S30 = __ballot_sync(_S28, _S29);
                    uint _S31;
                    bool _S32;
                    if(_S29)
                    {
                        uint _S33 = __ballot_sync(_S28, true);
                        _S32 = true;
                        _S31 = _S33;
                    }
                    else
                    {
                        bool _S34 = prevBlockIndex_0 == 0U;
                        uint _S35 = __ballot_sync(_S28, true);
                        _S32 = _S34;
                        _S31 = _S35;
                    }
                    uint _S36 = 0U;
                    uint _S37 = __ballot_sync(_S31, _S32);
                    if(_S32)
                    {
                        uint _S38 = __ballot_sync(_S31, false);
                        uint _S39 = __ballot_sync(_S26, false);
                        uint _S40 = __ballot_sync(_S26, false);
                        uint _S41 = __ballot_sync(_S25, true);
                        break;
                    }
                    else
                    {
                        _S36 = prevBlockIndex_0 - 1U;
                        uint _S42 = __ballot_sync(_S31, true);
                    }
                    uint _S43 = __ballot_sync(_S26, true);
                    prevBlockIndex_0 = _S36;
                    thisBlockExclusivePrefix_0 = thisBlockExclusivePrefix_1;
                }
                else
                {
                    uint _S44 = __ballot_sync(_S26, true);
                }
                uint _S45 = __ballot_sync(_S26, true);
                _S26 = _S45;
            }
            uint _S46 = atomicCAS((&(lookback_0)[_S18]), vgprInclusivePrefixEncoded_0, zstdgpu_Encode30BitLookbackFull_0(_S16 + vgprInclusivePrefix_0));
            uint _S47 = __ballot_sync(_S22, true);
            thisBlockExclusivePrefix_0 = _S16;
        }
        else
        {
            uint _S48 = __ballot_sync(_S22, true);
            thisBlockExclusivePrefix_0 = 0U;
        }
        uint _S49 = __ballot_sync(_S15, true);
        prevBlockIndex_0 = _S49;
    }
    else
    {
        uint _S50 = __ballot_sync(_S15, true);
        thisBlockExclusivePrefix_0 = 0U;
        prevBlockIndex_0 = _S50;
    }
    uint _S51 = WaveReadLaneAt_0(thisBlockExclusivePrefix_0, int(lastLaneId_0), prevBlockIndex_0);
    return _S51 + vgprExclusivePrefix_0;
}

struct zstdgpu_ComputePrefixSum_SRT_0
{
    StructuredBuffer<uint> inHufWIdToHufLitId_0;
    StructuredBuffer<uint> inHufLitIdToLitStreamId_0;
    RWStructuredBuffer<uint> inoutLitGroupEndPerHuffmanTable_0;
    RWStructuredBuffer<uint> inoutLitGroupEndPerHuffmanTableLookback_0;
    RWStructuredBuffer<zstdgpu_Counters_0> inoutCounters_0;
    uint tgOffset_2;
    uint workItemCount_1;
    uint literalsPerGroup_1;
};

extern "C" __global__ void ComputePrefixSum()
{
    uint _S52 = 0U;
    uint2  _S53 = uint2 {blockIdx.x, blockIdx.y};
    uint _S54 = threadIdx.x;
    uint _S55 = __ballot_sync(4294967295U, true);
    zstdgpu_ComputePrefixSum_SRT_0 srt_0;
    (&srt_0)->inHufWIdToHufLitId_0 = globalParams_0->ZstdInHufWIdToHufLitId_0;
    (&srt_0)->inHufLitIdToLitStreamId_0 = globalParams_0->ZstdInHufLitIdToLitStreamId_0;
    (&srt_0)->inoutLitGroupEndPerHuffmanTable_0 = globalParams_0->ZstdInOutLitGroupEndPerHuffmanTable_0;
    (&srt_0)->inoutLitGroupEndPerHuffmanTableLookback_0 = globalParams_0->ZstdInOutLitGroupEndPerHuffmanTableLookback_0;
    (&srt_0)->inoutCounters_0 = globalParams_0->ZstdInOutCounters_0;
    zstdgpu_ComputePrefixSum_Consts_0 _S56 = slang_ldg_0((&(globalParams_0->ZstdConstants_ComputePrefixSum_Buffer_0)[int(0)]));
    (&srt_0)->tgOffset_2 = _S56.tgOffset_0;
    zstdgpu_ComputePrefixSum_Consts_0 _S57 = slang_ldg_0((&(globalParams_0->ZstdConstants_ComputePrefixSum_Buffer_0)[int(0)]));
    (&srt_0)->workItemCount_1 = _S57.workItemCount_0;
    zstdgpu_ComputePrefixSum_Consts_0 _S58 = slang_ldg_0((&(globalParams_0->ZstdConstants_ComputePrefixSum_Buffer_0)[int(0)]));
    (&srt_0)->literalsPerGroup_1 = _S58.literalsPerGroup_0;
    uint i_0 = zstdgpu_ConvertTo32BitGroupId_0(_S53, _S56.tgOffset_0) * 32U + _S54;
    uint _S59 = ((warpSize));
    uint _S60 = (U32_min((32U), (_S59)));
    uint _S61 = i_0 / _S60;
    uint _S62 = WaveReadLaneFirst_0(_S61, _S55);
    uint _S63 = i_0 % _S60;
    bool _S64 = i_0 >= ((&srt_0)->workItemCount_1);
    uint _S65 = __ballot_sync(_S55, _S64);
    if(_S64)
    {
        return;
    }
    else
    {
        uint _S66 = __ballot_sync(_S55, true);
        _S52 = _S66;
    }
    uint _S67 = WaveActiveCountBits_0(true, _S52);
    uint _S68 = __ldg((&((&srt_0)->inHufWIdToHufLitId_0)[i_0]));
    bool _S69 = 4294967295U != _S68;
    uint _S70 = __ballot_sync(_S52, _S69);
    uint hufLitStreamCount_0;
    uint _S71;
    if(_S69)
    {
        uint _S72 = __ldg((&((&srt_0)->inHufLitIdToLitStreamId_0)[_S68]));
        uint _S73 = _S68 + 1U;
        bool _S74 = _S73 < ((&((&srt_0)->inoutCounters_0)[int(0)])->HufLit_0);
        uint _S75 = __ballot_sync(_S70, _S74);
        if(_S74)
        {
            uint _S76 = __ldg((&((&srt_0)->inHufLitIdToLitStreamId_0)[_S73]));
            uint _S77 = _S76 - _S72;
            uint _S78 = __ballot_sync(_S70, true);
            hufLitStreamCount_0 = _S77;
        }
        else
        {
            uint _S79 = (&((&srt_0)->inoutCounters_0)[int(0)])->HUF_Streams_0 - _S72;
            uint _S80 = __ballot_sync(_S70, true);
            hufLitStreamCount_0 = _S79;
        }
        uint _S81 = __ballot_sync(_S52, true);
        _S71 = _S81;
    }
    else
    {
        uint _S82 = __ballot_sync(_S52, true);
        hufLitStreamCount_0 = 0U;
        _S71 = _S82;
    }
    uint groupCount_0 = (hufLitStreamCount_0 + (&srt_0)->literalsPerGroup_1 - 1U) / (&srt_0)->literalsPerGroup_1;
    uint _S83 = WavePrefixSum_0(groupCount_0, _S71);
    uint _S84 = zstdgpu_GlobalExclusivePrefixSum_0((&srt_0)->inoutLitGroupEndPerHuffmanTableLookback_0, _S83, groupCount_0, i_0, 32U, _S71);
    *(&((&srt_0)->inoutLitGroupEndPerHuffmanTable_0)[i_0]) = _S84 + groupCount_0;
    bool _S85 = i_0 == ((&srt_0)->workItemCount_1 - 1U);
    uint _S86 = __ballot_sync(_S71, _S85);
    if(_S85)
    {
        (&((&srt_0)->inoutCounters_0)[int(0)])->DecompressLiteralsGroups_0 = *(&((&srt_0)->inoutLitGroupEndPerHuffmanTable_0)[i_0]);
    }
    return;
}

