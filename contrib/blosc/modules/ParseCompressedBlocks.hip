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

struct zstdgpu_FseInfo_0
{
    uint fseProbCountAndAccuracyLog2_0;
};

struct zstdgpu_OffsetAndSize_0
{
    uint offs_0;
    uint size_0;
};

struct zstdgpu_CompressedBlockData_0
{
    zstdgpu_OffsetAndSize_0 literal_0;
    uint litStreamIndex_0;
    uint seqStreamIndex_0;
};

struct zstdgpu_LitStreamInfo_0
{
    zstdgpu_OffsetAndSize_0 src_0;
    zstdgpu_OffsetAndSize_0 dst_0;
    uint block_0;
};

struct zstdgpu_ParseCompressedBlocks_Consts_0
{
    uint tgOffset_0;
    uint workItemCount_0;
    uint compressedBufferSizeInBytes_0;
    uint frameCount_0;
};

struct GlobalParams_0
{
    RWStructuredBuffer<zstdgpu_Counters_0> ZstdInOutCounters_0;
    RWStructuredBuffer<zstdgpu_FseInfo_0> ZstdInOutFseInfos_0;
    RWStructuredBuffer<zstdgpu_CompressedBlockData_0> ZstdInOutCompressedBlocks_0;
    RWStructuredBuffer<zstdgpu_OffsetAndSize_0> ZstdInOutHufRefs_0;
    RWStructuredBuffer<zstdgpu_LitStreamInfo_0> ZstdInOutLitRefs_0;
    RWStructuredBuffer<zstdgpu_OffsetAndSize_0> ZstdInOutSeqStreamToRef_0;
    RWStructuredBuffer<uint> ZstdInOutSeqStreamToLLenFseId_0;
    RWStructuredBuffer<uint> ZstdInOutSeqStreamToOffsFseId_0;
    RWStructuredBuffer<uint> ZstdInOutSeqStreamToMLenFseId_0;
    RWStructuredBuffer<uint> ZstdInOutSeqStreamToBlockId_0;
    RWStructuredBuffer<uint> ZstdInOutBlockSizePrefix_0;
    RWStructuredBuffer<uint> ZstdInOutPerFrameSeqStreamMinIdx_0;
    RWStructuredBuffer<uint> ZstdInOutPerSeqStreamSeqStart_0;
    RWStructuredBuffer<uint> ZstdInOutSeqCountPrefixLookback_0;
    RWStructuredBuffer<uint> ZstdInOutBlockSeqCountPrefixLookback_0;
    RWStructuredBuffer<short> ZstdInOutFseProbs_0;
    RWStructuredBuffer<uchar> ZstdInOutDecompressedHuffmanWeightCount_0;
    RWStructuredBuffer<uint> ZstdInOutLitStreamCountPrefixLookback_0;
    RWStructuredBuffer<uint> ZstdInOutHufWIdToHufLitId_0;
    RWStructuredBuffer<uint> ZstdInOutHufLitIdToLitStreamId_0;
    RWStructuredBuffer<uint> ZstdInOutHufLitCompactionLookback_0;
    StructuredBuffer<uint> ZstdInCompressedData_0;
    StructuredBuffer<zstdgpu_OffsetAndSize_0> ZstdInBlocksCMPRefs_0;
    StructuredBuffer<uint> ZstdInPerFrameBlockCountCMP_0;
    StructuredBuffer<uint> ZstdInGlobalBlockIndexPerCmpBlock_0;
    StructuredBuffer<zstdgpu_ParseCompressedBlocks_Consts_0> ZstdConstants_ParseCompressedBlocks_Buffer_0;
};

extern "C" { __constant__ GlobalParams_0 SLANG_globalParams; }
#define globalParams_0 (&SLANG_globalParams)
static __device__ uint WaveGetActiveMask_0(uint _S1)
{
    return geozl_ballot(_S1, 1);
}

static __device__ uint WaveActiveSum_0(uint expr_0, uint _S2)
{
    uint _S3 = (_waveSum((make_uint4 (WaveGetActiveMask_0(_S2), 0U, 0U, 0U)).x, (expr_0)));
    return _S3;
}

static __device__ uint WaveReadLaneAt_0(uint value_0, int lane_0, uint _S4)
{
    uint _S5 = (__shfl_sync((WaveGetActiveMask_0(_S4)), (value_0), (lane_0)));
    return _S5;
}

static __device__ uint WaveReadLaneFirst_0(uint expr_1, uint _S6)
{
    uint _S7 = (_waveReadFirst((WaveGetActiveMask_0(_S6)), (expr_1)));
    return _S7;
}

static __device__ uint WavePrefixSum_0(uint expr_2, uint _S8)
{
    uint _S9 = (_wavePrefixSum((make_uint4 (WaveGetActiveMask_0(_S8), 0U, 0U, 0U)).x, (expr_2)) );
    return _S9;
}

static __device__ zstdgpu_OffsetAndSize_0 slang_ldg_0(zstdgpu_OffsetAndSize_0 * ptr_0)
{
    uint _S10 = __ldg(&ptr_0->offs_0);
    uint _S11 = __ldg(&ptr_0->size_0);
    zstdgpu_OffsetAndSize_0 _S12 = { _S10, _S11 };
    return _S12;
}

static __device__ zstdgpu_ParseCompressedBlocks_Consts_0 slang_ldg_1(zstdgpu_ParseCompressedBlocks_Consts_0 * ptr_1)
{
    uint _S13 = __ldg(&ptr_1->tgOffset_0);
    uint _S14 = __ldg(&ptr_1->workItemCount_0);
    uint _S15 = __ldg(&ptr_1->compressedBufferSizeInBytes_0);
    uint _S16 = __ldg(&ptr_1->frameCount_0);
    zstdgpu_ParseCompressedBlocks_Consts_0 _S17 = { _S13, _S14, _S15, _S16 };
    return _S17;
}

static __device__ uint zstdgpu_ConvertTo32BitGroupId_0(uint2  groupId_0, uint tgOffset_1)
{
    return tgOffset_1 + (((groupId_0.y) << 15U) + groupId_0.x);
}

struct zstdgpu_Forward_BitBuffer_0
{
    StructuredBuffer<uint> buffer_0;
    ulonglong bitbuf_0;
    uint offset_0;
    uint bitcnt_0;
    uint datasz_0;
    uint bytesz_0;
};

static __device__ void zstdgpu_Forward_BitBuffer_Init_0(zstdgpu_Forward_BitBuffer_0 * outBuffer_0, StructuredBuffer<uint> buffer_1, uint datasz_1, uint bytesz_1)
{
    outBuffer_0->buffer_0 = buffer_1;
    outBuffer_0->bitbuf_0 = 0ULL;
    outBuffer_0->offset_0 = 0U;
    outBuffer_0->bitcnt_0 = 0U;
    outBuffer_0->datasz_0 = datasz_1;
    outBuffer_0->bytesz_0 = bytesz_1;
    return;
}

static __device__ uint zstdgpu_MinU32_0(uint a_0, uint b_0)
{
    return (U32_min((a_0), (b_0)));
}

static __device__ void zstdgpu_Forward_BitBuffer_Pop_0(zstdgpu_Forward_BitBuffer_0 * inoutBuffer_0, uint bitcnt_1)
{
    inoutBuffer_0->bitbuf_0 = (inoutBuffer_0->bitbuf_0) >> bitcnt_1;
    inoutBuffer_0->bitcnt_0 = inoutBuffer_0->bitcnt_0 - bitcnt_1;
    return;
}

static __device__ void zstdgpu_Forward_BitBuffer_Skip_0(zstdgpu_Forward_BitBuffer_0 * inoutBuffer_1, uint bytecnt_0)
{
    uint skipcnt_0 = zstdgpu_MinU32_0((inoutBuffer_1->bitcnt_0) >> int(3), bytecnt_0);
    zstdgpu_Forward_BitBuffer_Pop_0(inoutBuffer_1, skipcnt_0 << 3U);
    if(bytecnt_0 > skipcnt_0)
    {
        uint _S18 = bytecnt_0 - skipcnt_0;
        inoutBuffer_1->offset_0 = inoutBuffer_1->offset_0 + (_S18 >> int(2));
        inoutBuffer_1->bitcnt_0 = 0U;
        uint reqbits_0 = (_S18 & 3U) << 3U;
        if(reqbits_0 > 0U)
        {
            uint _S19 = __ldg((&(inoutBuffer_1->buffer_0)[inoutBuffer_1->offset_0]));
            inoutBuffer_1->bitbuf_0 = ulonglong(_S19) >> reqbits_0;
            inoutBuffer_1->offset_0 = inoutBuffer_1->offset_0 + 1U;
            inoutBuffer_1->bitcnt_0 = 32U - reqbits_0;
        }
    }
    return;
}

static __device__ void zstdgpu_Forward_BitBuffer_InitWithSegment_0(zstdgpu_Forward_BitBuffer_0 * outBuffer_1, StructuredBuffer<uint> buffer_2, zstdgpu_OffsetAndSize_0 * segment_0, uint bytesz_2)
{
    uint _S20 = segment_0->offs_0;
    zstdgpu_Forward_BitBuffer_Init_0(outBuffer_1, buffer_2, segment_0->offs_0 + segment_0->size_0, bytesz_2);
    zstdgpu_Forward_BitBuffer_Skip_0(outBuffer_1, _S20);
    return;
}

static __device__ void zstdgpu_Init_OffsetAndSize_0(zstdgpu_OffsetAndSize_0 * outOffsetAndSize_0)
{
    outOffsetAndSize_0->offs_0 = 0U;
    outOffsetAndSize_0->size_0 = 0U;
    return;
}

static __device__ void zstdgpu_Init_CompressedBlockData_0(zstdgpu_CompressedBlockData_0 * outBlockData_0)
{
    zstdgpu_Init_OffsetAndSize_0(&outBlockData_0->literal_0);
    outBlockData_0->litStreamIndex_0 = 4294967295U;
    outBlockData_0->seqStreamIndex_0 = 4294967295U;
    return;
}

static __device__ void zstdgpu_Forward_BitBuffer_Refill_0(zstdgpu_Forward_BitBuffer_0 * inoutBuffer_2, uint bitcnt_2)
{
    if((inoutBuffer_2->bitcnt_0) < bitcnt_2)
    {
        uint _S21 = __ldg((&(inoutBuffer_2->buffer_0)[inoutBuffer_2->offset_0]));
        inoutBuffer_2->bitbuf_0 = (inoutBuffer_2->bitbuf_0) | (ulonglong(_S21) << (inoutBuffer_2->bitcnt_0));
        inoutBuffer_2->bitcnt_0 = inoutBuffer_2->bitcnt_0 + 32U;
        inoutBuffer_2->offset_0 = inoutBuffer_2->offset_0 + 1U;
    }
    return;
}

static __device__ uint zstdgpu_Forward_BitBuffer_Top_0(zstdgpu_Forward_BitBuffer_0 * inBuffer_0, uint bitcnt_3)
{
    return uint((inBuffer_0->bitbuf_0) & (~(18446744073709551615ULL << bitcnt_3)));
}

static __device__ uint zstdgpu_Forward_BitBuffer_GetNoRefill_0(zstdgpu_Forward_BitBuffer_0 * inoutBitBuffer_0, uint bitcnt_4)
{
    zstdgpu_Forward_BitBuffer_0 _S22 = *inoutBitBuffer_0;
    uint _S23 = zstdgpu_Forward_BitBuffer_Top_0(&_S22, bitcnt_4);
    zstdgpu_Forward_BitBuffer_Pop_0(inoutBitBuffer_0, bitcnt_4);
    return _S23;
}

static __device__ uint zstdgpu_FindFirstBitHiU32_0(uint v_0)
{
    return (U32_firstbithigh((v_0)));
}

static __device__ uint WaveActiveCountBits_0(bool value_1, uint _S24)
{
    uint _S25 = (__popc(__ballot_sync((WaveGetActiveMask_0(_S24)), (value_1))));
    return _S25;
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
    uint _S26;
    if(flags_0 == 2147483648U)
    {
        _S26 = 1U;
    }
    else
    {
        _S26 = 0U;
    }
    return _S26;
}

static __device__ uint zstdgpu_Encode30BitLookbackFull_0(uint x_3)
{
    return (x_3 & 1073741823U) | 2147483648U;
}

static __device__ uint zstdgpu_GlobalExclusivePrefixSum_0(RWStructuredBuffer<uint> lookback_0, uint vgprExclusivePrefix_0, uint vgprCount_0, uint globalThreadIdx_0, uint tgroupThreadCnt_0, uint _S27)
{
    uint _S28;
    uint _S29 = ((warpSize));
    uint _S30 = WaveReadLaneFirst_0(globalThreadIdx_0 >> (zstdgpu_FindFirstBitHiU32_0(zstdgpu_MinU32_0(tgroupThreadCnt_0, _S29))), _S27);
    uint _S31 = WaveActiveCountBits_0(true, _S27);
    uint lastLaneId_0 = _S31 - 1U;
    uint _S32 = WavePrefixSum_0(1U, _S27);
    uint vgprInclusivePrefix_0 = vgprExclusivePrefix_0 + vgprCount_0;
    bool _S33 = lastLaneId_0 == _S32;
    uint _S34 = __ballot_sync(_S27, _S33);
    uint prevBlockIndex_0;
    uint thisBlockExclusivePrefix_0;
    if(_S33)
    {
        uint vgprInclusivePrefixEncoded_0 = zstdgpu_Encode30BitLookbackSelf_0(vgprInclusivePrefix_0);
        uint _S35 = atomicCAS((&(lookback_0)[_S30]), 0U, vgprInclusivePrefixEncoded_0);
        bool _S36 = _S30 > 0U;
        uint _S37 = __ballot_sync(_S34, _S36);
        if(_S36)
        {
            prevBlockIndex_0 = _S30 - 1U;
            thisBlockExclusivePrefix_0 = 0U;
            uint _S38 = _S37;
            for(;;)
            {
                uint prevBlockPrefixOrSumEncoded_0 = atomicAdd((&(lookback_0)[prevBlockIndex_0]), 0U);
                uint flags_1 = zstdgpu_Decode30BitLookbackFlags_0(prevBlockPrefixOrSumEncoded_0);
                bool _S39 = flags_1 > 0U;
                uint _S40 = __ballot_sync(_S38, _S39);
                if(_S39)
                {
                    uint thisBlockExclusivePrefix_1 = thisBlockExclusivePrefix_0 + zstdgpu_Decode30BitLookbackValue_0(prevBlockPrefixOrSumEncoded_0);
                    _S28 = thisBlockExclusivePrefix_1;
                    bool _S41 = (zstdgpu_Check30BitLookbackFull_0(flags_1)) > 0U;
                    uint _S42 = __ballot_sync(_S40, _S41);
                    uint _S43;
                    bool _S44;
                    if(_S41)
                    {
                        uint _S45 = __ballot_sync(_S40, true);
                        _S44 = true;
                        _S43 = _S45;
                    }
                    else
                    {
                        bool _S46 = prevBlockIndex_0 == 0U;
                        uint _S47 = __ballot_sync(_S40, true);
                        _S44 = _S46;
                        _S43 = _S47;
                    }
                    uint _S48 = 0U;
                    uint _S49 = __ballot_sync(_S43, _S44);
                    if(_S44)
                    {
                        uint _S50 = __ballot_sync(_S43, false);
                        uint _S51 = __ballot_sync(_S38, false);
                        uint _S52 = __ballot_sync(_S38, false);
                        uint _S53 = __ballot_sync(_S37, true);
                        break;
                    }
                    else
                    {
                        _S48 = prevBlockIndex_0 - 1U;
                        uint _S54 = __ballot_sync(_S43, true);
                    }
                    uint _S55 = __ballot_sync(_S38, true);
                    prevBlockIndex_0 = _S48;
                    thisBlockExclusivePrefix_0 = thisBlockExclusivePrefix_1;
                }
                else
                {
                    uint _S56 = __ballot_sync(_S38, true);
                }
                uint _S57 = __ballot_sync(_S38, true);
                _S38 = _S57;
            }
            uint _S58 = atomicCAS((&(lookback_0)[_S30]), vgprInclusivePrefixEncoded_0, zstdgpu_Encode30BitLookbackFull_0(_S28 + vgprInclusivePrefix_0));
            uint _S59 = __ballot_sync(_S34, true);
            thisBlockExclusivePrefix_0 = _S28;
        }
        else
        {
            uint _S60 = __ballot_sync(_S34, true);
            thisBlockExclusivePrefix_0 = 0U;
        }
        uint _S61 = __ballot_sync(_S27, true);
        prevBlockIndex_0 = _S61;
    }
    else
    {
        uint _S62 = __ballot_sync(_S27, true);
        thisBlockExclusivePrefix_0 = 0U;
        prevBlockIndex_0 = _S62;
    }
    uint _S63 = WaveReadLaneAt_0(thisBlockExclusivePrefix_0, int(lastLaneId_0), prevBlockIndex_0);
    return _S63 + vgprExclusivePrefix_0;
}

static __device__ uint zstdgpu_OrderedAppendIndex_0(RWStructuredBuffer<uint> lookback_1, uint threadAppendCnt_0, uint globalThreadIdx_1, uint tgroupThreadCnt_1, uint _S64)
{
    uint _S65 = WavePrefixSum_0(threadAppendCnt_0, _S64);
    uint _S66 = zstdgpu_GlobalExclusivePrefixSum_0(lookback_1, _S65, threadAppendCnt_0, globalThreadIdx_1, tgroupThreadCnt_1, _S64);
    return _S66;
}

static __device__ uint zstdgpu_BitFieldExtractU32_0(uint x_4, uint start_0, uint count_0)
{
    return (x_4 >> start_0) & (~(4294967295U << count_0));
}

static __device__ uint zstdgpu_Forward_BitBuffer_Get_0(zstdgpu_Forward_BitBuffer_0 * inoutBitBuffer_1, uint bitcnt_5)
{
    zstdgpu_Forward_BitBuffer_Refill_0(inoutBitBuffer_1, bitcnt_5);
    zstdgpu_Forward_BitBuffer_0 _S67 = *inoutBitBuffer_1;
    uint _S68 = zstdgpu_Forward_BitBuffer_Top_0(&_S67, bitcnt_5);
    zstdgpu_Forward_BitBuffer_Pop_0(inoutBitBuffer_1, bitcnt_5);
    return _S68;
}

static __device__ uint zstdgpu_Forward_BitBuffer_GetByteOffset_0(zstdgpu_Forward_BitBuffer_0 * inBuffer_1)
{
    return ((inBuffer_1->offset_0) << int(2)) - ((inBuffer_1->bitcnt_0) >> int(3));
}

static __device__ uint zstdgpu_EncodeRawLitTypeIntoLitSize_0(uint x_5)
{
    return (x_5 & 1073741823U) | 1073741824U;
}

static __device__ uint zstdgpu_EncodeRleLitTypeIntoLitSize_0(uint x_6)
{
    return (x_6 & 1073741823U) | 2147483648U;
}

static __device__ bool WaveIsFirstLane_0(uint _S69)
{
    uint _S70 = WaveGetActiveMask_0(_S69);
    bool _S71 = ((((_S70) & -(_S70)) == (WarpMask(1) << _getLaneId())));
    return _S71;
}

static __device__ uint zstdgpu_EncodeCmpLitTypeIntoLitSize_0(uint x_7)
{
    return (x_7 & 1073741823U) | 3221225472U;
}

static __device__ uint zstdgpu_ComputeFseIndexHufW_0(uint indexHufW_0, uint SLANG_anonymous_0_0)
{
    return 256U + indexHufW_0;
}

static __device__ void zstdgpu_Forward_BitBuffer_ByteAlign_0(zstdgpu_Forward_BitBuffer_0 * inoutBuffer_3)
{
    zstdgpu_Forward_BitBuffer_Pop_0(inoutBuffer_3, (inoutBuffer_3->bitcnt_0) & 7U);
    return;
}

static __device__ zstdgpu_FseInfo_0 zstdgpu_CreateFseInfo_0(uint symbolCount_0, uint accuracyLog2_0)
{
    zstdgpu_FseInfo_0 info_0;
    (&info_0)->fseProbCountAndAccuracyLog2_0 = symbolCount_0 | (accuracyLog2_0 << int(8));
    return info_0;
}

static __device__ void zstdgpu_ParseFseHeader_0(zstdgpu_Forward_BitBuffer_0 * buffer_3, RWStructuredBuffer<zstdgpu_FseInfo_0> outFseInfo_0, RWStructuredBuffer<short> outFseProb_0, uint outFseTableIndex_0, uint accuracyLog2Max_0)
{
    uint symbol_0;
    uint _S72 = outFseTableIndex_0 * 64U - 16384U;
    uint _S73 = zstdgpu_Forward_BitBuffer_Get_0(buffer_3, 4U);
    uint accuracyLog2_1 = 5U + _S73;
    int remain_0 = int(1U << accuracyLog2_1);
    uint symbol_1 = 0U;
    for(;;)
    {
        bool _S74;
        if(remain_0 > int(0))
        {
            _S74 = symbol_1 < 64U;
        }
        else
        {
            _S74 = false;
        }
        if(_S74)
        {
        }
        else
        {
            break;
        }
        uint _S75 = uint(remain_0) + 1U;
        uint bits_0 = zstdgpu_FindFirstBitHiU32_0(_S75) + 1U;
        zstdgpu_Forward_BitBuffer_Refill_0(buffer_3, bits_0);
        zstdgpu_Forward_BitBuffer_0 _S76 = *buffer_3;
        uint _S77 = zstdgpu_Forward_BitBuffer_Top_0(&_S76, bits_0);
        uint _S78 = bits_0 - 1U;
        uint lowerMask_0 = (1U << _S78) - 1U;
        uint threshold_0 = (1U << bits_0) - 1U - _S75;
        uint _S79 = _S77 & lowerMask_0;
        uint val_0;
        if(_S79 < threshold_0)
        {
            zstdgpu_Forward_BitBuffer_Pop_0(buffer_3, _S78);
            val_0 = _S79;
        }
        else
        {
            if(_S77 > lowerMask_0)
            {
                zstdgpu_Forward_BitBuffer_Pop_0(buffer_3, bits_0);
                val_0 = _S77 - threshold_0;
            }
            else
            {
                zstdgpu_Forward_BitBuffer_Pop_0(buffer_3, bits_0);
                val_0 = _S77;
            }
        }
        int prob_0 = int(val_0) - int(1);
        int _S80;
        if(prob_0 < int(0))
        {
            _S80 = - prob_0;
        }
        else
        {
            _S80 = prob_0;
        }
        int remain_1 = remain_0 - _S80;
        *(&(outFseProb_0)[_S72 + symbol_1]) = short(prob_0);
        uint symbol_2 = symbol_1 + 1U;
        if(prob_0 == int(0))
        {
            uint _S81 = zstdgpu_Forward_BitBuffer_Get_0(buffer_3, 2U);
            uint repeat_0 = _S81;
            uint symbol_3 = symbol_2;
            for(;;)
            {
                uint i_0 = 0U;
                symbol_0 = symbol_3;
                for(;;)
                {
                    bool _S82;
                    if(i_0 < repeat_0)
                    {
                        _S82 = symbol_0 < 64U;
                    }
                    else
                    {
                        _S82 = false;
                    }
                    if(_S82)
                    {
                    }
                    else
                    {
                        break;
                    }
                    *(&(outFseProb_0)[_S72 + symbol_0]) = int16_t(0);
                    uint symbol_4 = symbol_0 + 1U;
                    i_0 = i_0 + 1U;
                    symbol_0 = symbol_4;
                }
                uint _S83 = 0U;
                if(repeat_0 == 3U)
                {
                    uint _S84 = zstdgpu_Forward_BitBuffer_Get_0(buffer_3, 2U);
                    _S83 = _S84;
                }
                else
                {
                    break;
                }
                repeat_0 = _S83;
                symbol_3 = symbol_0;
            }
            symbol_1 = symbol_0;
        }
        else
        {
            symbol_1 = symbol_2;
        }
        remain_0 = remain_1;
    }
    zstdgpu_Forward_BitBuffer_ByteAlign_0(buffer_3);
    *(&(outFseInfo_0)[outFseTableIndex_0]) = zstdgpu_CreateFseInfo_0(symbol_1, accuracyLog2_1);
    return;
}

static __device__ void zstdgpu_TypedStoreU8_0(RWStructuredBuffer<uchar> inoutBuffer_4, uint index_0, uint value_2)
{
    *(&(inoutBuffer_4)[index_0]) = uchar(value_2);
    return;
}

static __device__ uint zstdgpu_DecodeLitSize_0(uint x_8)
{
    return x_8 & 1073741823U;
}

static __device__ uint zstdgpu_OrderedAppendIndex_1(RWStructuredBuffer<uint> lookback_2, bool threadAppendCnd_0, uint globalThreadIdx_2, uint tgroupThreadCnt_2, uint _S85)
{
    uint _S86 = __ballot_sync(_S85, threadAppendCnd_0);
    uint _S87;
    uint _S88;
    if(threadAppendCnd_0)
    {
        uint _S89 = __ballot_sync(_S85, true);
        _S87 = 1U;
        _S88 = _S89;
    }
    else
    {
        uint _S90 = __ballot_sync(_S85, true);
        _S87 = 0U;
        _S88 = _S90;
    }
    uint _S91 = WavePrefixSum_0(_S87, _S88);
    uint _S92 = __ballot_sync(_S88, threadAppendCnd_0);
    if(threadAppendCnd_0)
    {
        uint _S93 = __ballot_sync(_S88, true);
        _S87 = 1U;
        _S88 = _S93;
    }
    else
    {
        uint _S94 = __ballot_sync(_S88, true);
        _S87 = 0U;
        _S88 = _S94;
    }
    uint _S95 = zstdgpu_GlobalExclusivePrefixSum_0(lookback_2, _S91, _S87, globalThreadIdx_2, tgroupThreadCnt_2, _S88);
    return _S95;
}

static __device__ uint zstdgpu_ComputeFseIndexLLen_0(uint indexLLen_0, uint cmpBlockCount_0)
{
    return 256U + cmpBlockCount_0 + indexLLen_0;
}

static __device__ uint zstdgpu_ComputeFseIndexOffs_0(uint indexOffs_0, uint cmpBlockCount_1)
{
    return 256U + (2U * cmpBlockCount_1 + 1U) + indexOffs_0;
}

static __device__ uint zstdgpu_ComputeFseIndexMLen_0(uint indexMLen_0, uint cmpBlockCount_2)
{
    return 256U + (3U * cmpBlockCount_2 + 2U) + indexMLen_0;
}

static __device__ uint zstdgpu_BinarySearch_0(StructuredBuffer<uint> sortedSequence_0, uint start_1, uint count_1, uint threadId_0)
{
    uint rangeBase_0 = start_1;
    uint rangeSize_0 = count_1;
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
        uint _S96 = __ldg((&(sortedSequence_0)[rangeNext_0]));
        if(threadId_0 < _S96)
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

struct zstdgpu_ParseCompressedBlocks_SRT_0
{
    RWStructuredBuffer<zstdgpu_Counters_0> inoutCounters_0;
    RWStructuredBuffer<zstdgpu_FseInfo_0> inoutFseInfos_0;
    RWStructuredBuffer<zstdgpu_CompressedBlockData_0> inoutCompressedBlocks_0;
    RWStructuredBuffer<zstdgpu_OffsetAndSize_0> inoutHufRefs_0;
    RWStructuredBuffer<zstdgpu_LitStreamInfo_0> inoutLitRefs_0;
    RWStructuredBuffer<zstdgpu_OffsetAndSize_0> inoutSeqStreamToRef_0;
    RWStructuredBuffer<uint> inoutSeqStreamToLLenFseId_0;
    RWStructuredBuffer<uint> inoutSeqStreamToOffsFseId_0;
    RWStructuredBuffer<uint> inoutSeqStreamToMLenFseId_0;
    RWStructuredBuffer<uint> inoutSeqStreamToBlockId_0;
    RWStructuredBuffer<uint> inoutBlockSizePrefix_0;
    RWStructuredBuffer<uint> inoutPerFrameSeqStreamMinIdx_0;
    RWStructuredBuffer<uint> inoutPerSeqStreamSeqStart_0;
    RWStructuredBuffer<uint> inoutSeqCountPrefixLookback_0;
    RWStructuredBuffer<uint> inoutBlockSeqCountPrefixLookback_0;
    RWStructuredBuffer<short> inoutFseProbs_0;
    RWStructuredBuffer<uchar> inoutDecompressedHuffmanWeightCount_0;
    RWStructuredBuffer<uint> inoutLitStreamCountPrefixLookback_0;
    RWStructuredBuffer<uint> inoutHufWIdToHufLitId_0;
    RWStructuredBuffer<uint> inoutHufLitIdToLitStreamId_0;
    RWStructuredBuffer<uint> inoutHufLitCompactionLookback_0;
    StructuredBuffer<uint> inCompressedData_0;
    StructuredBuffer<zstdgpu_OffsetAndSize_0> inBlocksCMPRefs_0;
    StructuredBuffer<uint> inPerFrameBlockCountCMP_0;
    StructuredBuffer<uint> inGlobalBlockIndexPerCmpBlock_0;
    uint tgOffset_2;
    uint workItemCount_1;
    uint compressedBufferSizeInBytes_1;
    uint frameCount_1;
    uint compressedBlockCount_0;
};

static __device__ void zstdgpu_ShaderEntry_ParseCompressedBlocks_0(zstdgpu_ParseCompressedBlocks_SRT_0 * srt_0, uint threadId_1, uint _S97)
{
    uint _S98 = 0U;
    uint _S99;
    bool _S100 = threadId_1 >= (srt_0->compressedBlockCount_0);
    uint _S101 = __ballot_sync(_S97, _S100);
    if(_S100)
    {
        return;
    }
    else
    {
        uint _S102 = __ballot_sync(_S97, true);
        _S98 = _S102;
    }
    StructuredBuffer<uint> _S103 = srt_0->inCompressedData_0;
    zstdgpu_OffsetAndSize_0 _S104 = slang_ldg_0((&(srt_0->inBlocksCMPRefs_0)[threadId_1]));
    zstdgpu_OffsetAndSize_0 _S105 = _S104;
    zstdgpu_Forward_BitBuffer_0 buffer_4;
    zstdgpu_Forward_BitBuffer_InitWithSegment_0(&buffer_4, _S103, &_S105, srt_0->compressedBufferSizeInBytes_1);
    zstdgpu_CompressedBlockData_0 outBlockData_1;
    zstdgpu_Init_CompressedBlockData_0(&outBlockData_1);
    zstdgpu_Forward_BitBuffer_Refill_0(&buffer_4, 4U);
    uint literalBlockType_0 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(&buffer_4, 2U);
    uint literalBlockSzFmt_0 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(&buffer_4, 2U);
    bool _S106 = literalBlockType_0 >= 2U;
    uint _S107 = __ballot_sync(_S98, _S106);
    uint hufLitStreamCount_0;
    uint seqCount_0;
    if(_S106)
    {
        bool _S108 = 0U == literalBlockSzFmt_0;
        uint _S109 = __ballot_sync(_S107, _S108);
        if(_S108)
        {
            uint _S110 = __ballot_sync(_S107, true);
            hufLitStreamCount_0 = 1U;
        }
        else
        {
            uint _S111 = __ballot_sync(_S107, true);
            hufLitStreamCount_0 = 4U;
        }
        uint _S112 = __ballot_sync(_S98, true);
        seqCount_0 = _S112;
    }
    else
    {
        uint _S113 = __ballot_sync(_S98, true);
        hufLitStreamCount_0 = 0U;
        seqCount_0 = _S113;
    }
    uint _S114 = zstdgpu_OrderedAppendIndex_0(srt_0->inoutLitStreamCountPrefixLookback_0, hufLitStreamCount_0, threadId_1, 32U, seqCount_0);
    bool _S115 = 1U >= literalBlockType_0;
    uint _S116 = __ballot_sync(seqCount_0, _S115);
    uint fseTableIndexLLen_0;
    uint fseTableIndexOffs_0;
    uint fseTableIndexMLen_0;
    uint fseTableIndexHufW_0;
    if(_S115)
    {
        bool _S117 = 0U == (zstdgpu_BitFieldExtractU32_0(literalBlockSzFmt_0, 0U, 1U));
        uint _S118 = __ballot_sync(_S116, _S117);
        if(_S117)
        {
            uint _S119 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_4, 4U);
            uint _S120 = (_S119 << int(1)) | (zstdgpu_BitFieldExtractU32_0(literalBlockSzFmt_0, 1U, 1U));
            uint _S121 = __ballot_sync(_S116, true);
            fseTableIndexLLen_0 = _S120;
            hufLitStreamCount_0 = _S121;
        }
        else
        {
            uint _S122 = _S116 & (~_S118);
            bool _S123 = 1U == literalBlockSzFmt_0;
            uint _S124 = __ballot_sync(_S122, _S123);
            if(_S123)
            {
                uint _S125 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_4, 12U);
                uint _S126 = __ballot_sync(_S122, true);
                fseTableIndexLLen_0 = _S125;
            }
            else
            {
                uint _S127 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_4, 20U);
                uint _S128 = __ballot_sync(_S122, true);
                fseTableIndexLLen_0 = _S127;
            }
            uint _S129 = __ballot_sync(_S116, true);
            hufLitStreamCount_0 = _S129;
        }
        bool _S130 = literalBlockType_0 == 0U;
        uint _S131 = __ballot_sync(hufLitStreamCount_0, _S130);
        if(_S130)
        {
            zstdgpu_Forward_BitBuffer_0 _S132 = buffer_4;
            uint _S133 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S132);
            (&(&outBlockData_1)->literal_0)->offs_0 = _S133;
            (&(&outBlockData_1)->literal_0)->size_0 = zstdgpu_EncodeRawLitTypeIntoLitSize_0(fseTableIndexLLen_0);
            zstdgpu_Forward_BitBuffer_Skip_0(&buffer_4, fseTableIndexLLen_0);
            uint _S134 = __ballot_sync(hufLitStreamCount_0, true);
            hufLitStreamCount_0 = _S134;
        }
        else
        {
            uint _S135 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_4, 8U);
            (&(&outBlockData_1)->literal_0)->offs_0 = _S135;
            (&(&outBlockData_1)->literal_0)->size_0 = zstdgpu_EncodeRleLitTypeIntoLitSize_0(fseTableIndexLLen_0);
            uint _S136 = __ballot_sync(hufLitStreamCount_0, true);
            hufLitStreamCount_0 = _S136;
        }
        uint _S137 = WaveActiveCountBits_0(_S130, hufLitStreamCount_0);
        uint _S138 = WaveActiveCountBits_0(literalBlockType_0 == 1U, hufLitStreamCount_0);
        bool _S139 = WaveIsFirstLane_0(hufLitStreamCount_0);
        uint _S140 = __ballot_sync(hufLitStreamCount_0, _S139);
        if(_S139)
        {
            uint _S141 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->RAW_Streams_0, _S137);
            uint _S142 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->RLE_Streams_0, _S138);
            uint _S143 = __ballot_sync(hufLitStreamCount_0, true);
        }
        else
        {
            uint _S144 = __ballot_sync(hufLitStreamCount_0, true);
        }
        uint _S145 = __ballot_sync(seqCount_0, true);
        fseTableIndexHufW_0 = 1073741823U;
        hufLitStreamCount_0 = _S145;
    }
    else
    {
        uint _S146 = seqCount_0 & (~_S116);
        bool _S147 = 0U == literalBlockSzFmt_0;
        uint _S148 = __ballot_sync(_S146, _S147);
        int _S149;
        if(_S147)
        {
            uint _S150 = __ballot_sync(_S146, true);
            _S149 = int(1);
            hufLitStreamCount_0 = _S150;
        }
        else
        {
            uint _S151 = __ballot_sync(_S146, true);
            _S149 = int(4);
            hufLitStreamCount_0 = _S151;
        }
        uint streamCount_0 = uint(_S149);
        bool _S152 = 1U >= literalBlockSzFmt_0;
        uint _S153 = __ballot_sync(hufLitStreamCount_0, _S152);
        if(_S152)
        {
            zstdgpu_Forward_BitBuffer_Refill_0(&buffer_4, 20U);
            uint _S154 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(&buffer_4, 10U);
            uint _S155 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(&buffer_4, 10U);
            uint _S156 = __ballot_sync(hufLitStreamCount_0, true);
            fseTableIndexLLen_0 = _S154;
            fseTableIndexOffs_0 = _S155;
            hufLitStreamCount_0 = _S156;
        }
        else
        {
            uint _S157 = hufLitStreamCount_0 & (~_S153);
            bool _S158 = 2U == literalBlockSzFmt_0;
            uint _S159 = __ballot_sync(_S157, _S158);
            if(_S158)
            {
                zstdgpu_Forward_BitBuffer_Refill_0(&buffer_4, 28U);
                uint _S160 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(&buffer_4, 14U);
                uint _S161 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(&buffer_4, 14U);
                uint _S162 = __ballot_sync(_S157, true);
                fseTableIndexLLen_0 = _S160;
                fseTableIndexOffs_0 = _S161;
            }
            else
            {
                uint _S163 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_4, 18U);
                uint _S164 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_4, 18U);
                uint _S165 = __ballot_sync(_S157, true);
                fseTableIndexLLen_0 = _S163;
                fseTableIndexOffs_0 = _S164;
            }
            uint _S166 = __ballot_sync(hufLitStreamCount_0, true);
            hufLitStreamCount_0 = _S166;
        }
        uint _S167 = WaveActiveSum_0(streamCount_0, hufLitStreamCount_0);
        uint _S168 = WaveActiveSum_0(fseTableIndexLLen_0, hufLitStreamCount_0);
        bool _S169 = WaveIsFirstLane_0(hufLitStreamCount_0);
        uint _S170 = __ballot_sync(hufLitStreamCount_0, _S169);
        if(_S169)
        {
            uint _S171 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->HUF_Streams_0, _S167);
            uint _S172 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->HUF_Streams_DecodedBytes_0, _S168);
            uint _S173 = __ballot_sync(hufLitStreamCount_0, true);
            fseTableIndexMLen_0 = _S172;
            hufLitStreamCount_0 = _S173;
        }
        else
        {
            uint _S174 = __ballot_sync(hufLitStreamCount_0, true);
            fseTableIndexMLen_0 = 0U;
            hufLitStreamCount_0 = _S174;
        }
        uint _S175 = WaveReadLaneFirst_0(fseTableIndexMLen_0, hufLitStreamCount_0);
        uint _S176 = WavePrefixSum_0(fseTableIndexLLen_0, hufLitStreamCount_0);
        uint regeneratedOffset_0 = _S175 + _S176;
        (&(&outBlockData_1)->literal_0)->offs_0 = regeneratedOffset_0;
        (&(&outBlockData_1)->literal_0)->size_0 = zstdgpu_EncodeCmpLitTypeIntoLitSize_0(fseTableIndexLLen_0);
        (&outBlockData_1)->litStreamIndex_0 = _S114;
        bool _S177 = 2U == literalBlockType_0;
        uint _S178 = __ballot_sync(hufLitStreamCount_0, _S177);
        if(_S177)
        {
            uint headerByte_0 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_4, 8U);
            bool _S179 = 128U > headerByte_0;
            uint _S180 = __ballot_sync(_S178, _S179);
            if(_S179)
            {
                zstdgpu_Forward_BitBuffer_0 _S181 = buffer_4;
                uint _S182 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S181);
                uint _S183 = WaveActiveCountBits_0(true, _S180);
                bool _S184 = WaveIsFirstLane_0(_S180);
                uint _S185 = __ballot_sync(_S180, _S184);
                if(_S184)
                {
                    uint _S186 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->FseHufW_0, _S183);
                    uint _S187 = __ballot_sync(_S180, true);
                    fseTableIndexHufW_0 = _S186;
                    fseTableIndexMLen_0 = _S187;
                }
                else
                {
                    uint _S188 = __ballot_sync(_S180, true);
                    fseTableIndexHufW_0 = 0U;
                    fseTableIndexMLen_0 = _S188;
                }
                uint _S189 = WaveReadLaneFirst_0(fseTableIndexHufW_0, fseTableIndexMLen_0);
                uint _S190 = WavePrefixSum_0(1U, fseTableIndexMLen_0);
                uint fseTableIndexHufW_1 = zstdgpu_ComputeFseIndexHufW_0(_S189 + _S190, srt_0->compressedBlockCount_0);
                zstdgpu_ParseFseHeader_0(&buffer_4, srt_0->inoutFseInfos_0, srt_0->inoutFseProbs_0, fseTableIndexHufW_1, 7U);
                uint fseTableIndexHufW_2 = fseTableIndexHufW_1 - zstdgpu_ComputeFseIndexHufW_0(0U, srt_0->compressedBlockCount_0);
                zstdgpu_OffsetAndSize_0 fseCompressedHuffmanWeights_0;
                zstdgpu_Forward_BitBuffer_0 _S191 = buffer_4;
                uint _S192 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S191);
                (&fseCompressedHuffmanWeights_0)->offs_0 = _S192;
                uint _S193 = headerByte_0 - (_S192 - _S182);
                (&fseCompressedHuffmanWeights_0)->size_0 = _S193;
                zstdgpu_Forward_BitBuffer_Skip_0(&buffer_4, _S193);
                *(&(srt_0->inoutHufRefs_0)[fseTableIndexHufW_2]) = fseCompressedHuffmanWeights_0;
                *(&(srt_0->inoutDecompressedHuffmanWeightCount_0)[fseTableIndexHufW_2]) = uint8_t(0U);
                uint compressedSize_0 = fseTableIndexOffs_0 - (headerByte_0 + 1U);
                uint _S194 = __ballot_sync(_S178, true);
                fseTableIndexOffs_0 = compressedSize_0;
                fseTableIndexHufW_0 = fseTableIndexHufW_2;
            }
            else
            {
                uint _S195 = _S178 & (~_S180);
                uint _S196 = WaveActiveCountBits_0(true, _S195);
                bool _S197 = WaveIsFirstLane_0(_S195);
                uint _S198 = __ballot_sync(_S195, _S197);
                if(_S197)
                {
                    uint _S199 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->HUF_WgtStreams_0, _S196);
                    uint _S200 = __ballot_sync(_S195, true);
                    fseTableIndexHufW_0 = _S199;
                    fseTableIndexMLen_0 = _S200;
                }
                else
                {
                    uint _S201 = __ballot_sync(_S195, true);
                    fseTableIndexHufW_0 = 0U;
                    fseTableIndexMLen_0 = _S201;
                }
                uint _S202 = WaveReadLaneFirst_0(fseTableIndexHufW_0, fseTableIndexMLen_0);
                uint _S203 = WavePrefixSum_0(1U, fseTableIndexMLen_0);
                uint fseTableIndexHufW_3 = _S202 + _S203;
                uint huffWeightCnt_0 = headerByte_0 - 127U;
                zstdgpu_OffsetAndSize_0 uncompressedHuffmanWeights_0;
                zstdgpu_Forward_BitBuffer_0 _S204 = buffer_4;
                uint _S205 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S204);
                (&uncompressedHuffmanWeights_0)->offs_0 = _S205;
                uint _S206 = (huffWeightCnt_0 + 1U) >> int(1);
                (&uncompressedHuffmanWeights_0)->size_0 = _S206;
                zstdgpu_Forward_BitBuffer_Skip_0(&buffer_4, _S206);
                uint fseTableIndexHufW_4 = srt_0->compressedBlockCount_0 - 1U - fseTableIndexHufW_3;
                *(&(srt_0->inoutHufRefs_0)[fseTableIndexHufW_4]) = uncompressedHuffmanWeights_0;
                zstdgpu_TypedStoreU8_0(srt_0->inoutDecompressedHuffmanWeightCount_0, fseTableIndexHufW_4, huffWeightCnt_0);
                uint compressedSize_1 = fseTableIndexOffs_0 - ((&uncompressedHuffmanWeights_0)->size_0 + 1U);
                uint _S207 = __ballot_sync(_S178, true);
                fseTableIndexOffs_0 = compressedSize_1;
                fseTableIndexHufW_0 = fseTableIndexHufW_4;
            }
            uint _S208 = __ballot_sync(hufLitStreamCount_0, true);
            hufLitStreamCount_0 = _S208;
        }
        else
        {
            uint _S209 = __ballot_sync(hufLitStreamCount_0, true);
            fseTableIndexHufW_0 = 1073741822U;
            hufLitStreamCount_0 = _S209;
        }
        uint litStream_0 = 0U;
        fseTableIndexMLen_0 = hufLitStreamCount_0;
        for(;;)
        {
            bool _S210 = litStream_0 < streamCount_0;
            uint _S211 = __ballot_sync(fseTableIndexMLen_0, _S210);
            if(_S210)
            {
                uint _S212 = __ballot_sync(fseTableIndexMLen_0, true);
            }
            else
            {
                uint _S213 = __ballot_sync(fseTableIndexMLen_0, false);
                uint _S214 = __ballot_sync(fseTableIndexMLen_0, false);
                uint _S215 = __ballot_sync(hufLitStreamCount_0, true);
                _S99 = _S215;
                break;
            }
            uint _S216 = __ldg((&(srt_0->inGlobalBlockIndexPerCmpBlock_0)[threadId_1]));
            (&(srt_0->inoutLitRefs_0)[_S114 + litStream_0])->block_0 = _S216;
            uint _S217 = __ballot_sync(fseTableIndexMLen_0, true);
            litStream_0 = litStream_0 + 1U;
            fseTableIndexMLen_0 = _S217;
        }
        bool _S218 = 1U == streamCount_0;
        uint _S219 = __ballot_sync(_S99, _S218);
        if(_S218)
        {
            zstdgpu_Forward_BitBuffer_0 _S220 = buffer_4;
            uint _S221 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S220);
            (&(&(srt_0->inoutLitRefs_0)[_S114])->src_0)->offs_0 = _S221;
            (&(&(srt_0->inoutLitRefs_0)[_S114])->src_0)->size_0 = fseTableIndexOffs_0;
            (&(&(srt_0->inoutLitRefs_0)[_S114])->dst_0)->offs_0 = regeneratedOffset_0;
            (&(&(srt_0->inoutLitRefs_0)[_S114])->dst_0)->size_0 = fseTableIndexLLen_0;
            zstdgpu_Forward_BitBuffer_Skip_0(&buffer_4, fseTableIndexOffs_0);
            uint _S222 = __ballot_sync(_S99, true);
        }
        else
        {
            zstdgpu_Forward_BitBuffer_Refill_0(&buffer_4, 32U);
            uint litStream0Size_0 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(&buffer_4, 16U);
            uint litStream1Size_0 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(&buffer_4, 16U);
            uint litStream2Size_0 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_4, 16U);
            (&(&(srt_0->inoutLitRefs_0)[_S114])->src_0)->size_0 = litStream0Size_0;
            uint _S223 = _S114 + 1U;
            (&(&(srt_0->inoutLitRefs_0)[_S223])->src_0)->size_0 = litStream1Size_0;
            uint _S224 = _S114 + 2U;
            (&(&(srt_0->inoutLitRefs_0)[_S224])->src_0)->size_0 = litStream2Size_0;
            uint litStream3Size_0 = fseTableIndexOffs_0 - 6U - (litStream0Size_0 + litStream1Size_0 + litStream2Size_0);
            uint _S225 = _S114 + 3U;
            (&(&(srt_0->inoutLitRefs_0)[_S225])->src_0)->size_0 = litStream3Size_0;
            uint dstSize_0 = (fseTableIndexLLen_0 + 3U) / 4U;
            zstdgpu_Forward_BitBuffer_0 _S226 = buffer_4;
            uint _S227 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S226);
            (&(&(srt_0->inoutLitRefs_0)[_S114])->src_0)->offs_0 = _S227;
            (&(&(srt_0->inoutLitRefs_0)[_S114])->dst_0)->offs_0 = regeneratedOffset_0;
            (&(&(srt_0->inoutLitRefs_0)[_S114])->dst_0)->size_0 = dstSize_0;
            uint dstOffs_0 = regeneratedOffset_0 + dstSize_0;
            zstdgpu_Forward_BitBuffer_Skip_0(&buffer_4, litStream0Size_0);
            zstdgpu_Forward_BitBuffer_0 _S228 = buffer_4;
            uint _S229 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S228);
            (&(&(srt_0->inoutLitRefs_0)[_S223])->src_0)->offs_0 = _S229;
            (&(&(srt_0->inoutLitRefs_0)[_S223])->dst_0)->offs_0 = dstOffs_0;
            (&(&(srt_0->inoutLitRefs_0)[_S223])->dst_0)->size_0 = dstSize_0;
            uint dstOffs_1 = dstOffs_0 + dstSize_0;
            zstdgpu_Forward_BitBuffer_Skip_0(&buffer_4, litStream1Size_0);
            zstdgpu_Forward_BitBuffer_0 _S230 = buffer_4;
            uint _S231 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S230);
            (&(&(srt_0->inoutLitRefs_0)[_S224])->src_0)->offs_0 = _S231;
            (&(&(srt_0->inoutLitRefs_0)[_S224])->dst_0)->offs_0 = dstOffs_1;
            (&(&(srt_0->inoutLitRefs_0)[_S224])->dst_0)->size_0 = dstSize_0;
            uint dstOffs_2 = dstOffs_1 + dstSize_0;
            zstdgpu_Forward_BitBuffer_Skip_0(&buffer_4, litStream2Size_0);
            zstdgpu_Forward_BitBuffer_0 _S232 = buffer_4;
            uint _S233 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S232);
            (&(&(srt_0->inoutLitRefs_0)[_S225])->src_0)->offs_0 = _S233;
            (&(&(srt_0->inoutLitRefs_0)[_S225])->dst_0)->offs_0 = dstOffs_2;
            (&(&(srt_0->inoutLitRefs_0)[_S225])->dst_0)->size_0 = fseTableIndexLLen_0 - dstSize_0 * 3U;
            zstdgpu_Forward_BitBuffer_Skip_0(&buffer_4, litStream3Size_0);
            uint _S234 = __ballot_sync(_S99, true);
        }
        uint _S235 = __ballot_sync(seqCount_0, true);
        hufLitStreamCount_0 = _S235;
    }
    uint _S236 = __ldg((&(srt_0->inGlobalBlockIndexPerCmpBlock_0)[threadId_1]));
    *(&(srt_0->inoutBlockSizePrefix_0)[_S236]) = zstdgpu_DecodeLitSize_0((&(&outBlockData_1)->literal_0)->size_0);
    bool isHufLit_0 = literalBlockType_0 == 2U;
    uint _S237 = WaveActiveCountBits_0(isHufLit_0, hufLitStreamCount_0);
    bool _S238 = WaveIsFirstLane_0(hufLitStreamCount_0);
    uint _S239 = __ballot_sync(hufLitStreamCount_0, _S238);
    if(_S238)
    {
        uint _S240 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->HufLit_0, _S237);
        uint _S241 = __ballot_sync(hufLitStreamCount_0, true);
        hufLitStreamCount_0 = _S241;
    }
    else
    {
        uint _S242 = __ballot_sync(hufLitStreamCount_0, true);
        hufLitStreamCount_0 = _S242;
    }
    uint _S243 = zstdgpu_OrderedAppendIndex_1(srt_0->inoutHufLitCompactionLookback_0, isHufLit_0, threadId_1, 32U, hufLitStreamCount_0);
    uint _S244 = __ballot_sync(hufLitStreamCount_0, isHufLit_0);
    if(isHufLit_0)
    {
        *(&(srt_0->inoutHufWIdToHufLitId_0)[fseTableIndexHufW_0]) = _S243;
        *(&(srt_0->inoutHufLitIdToLitStreamId_0)[_S243]) = (&outBlockData_1)->litStreamIndex_0;
        uint _S245 = __ballot_sync(hufLitStreamCount_0, true);
        hufLitStreamCount_0 = _S245;
    }
    else
    {
        uint _S246 = __ballot_sync(hufLitStreamCount_0, true);
        hufLitStreamCount_0 = _S246;
    }
    uint sequenceByte0_0 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_4, 8U);
    bool _S247 = sequenceByte0_0 < 128U;
    uint _S248 = __ballot_sync(hufLitStreamCount_0, _S247);
    if(_S247)
    {
        uint _S249 = __ballot_sync(hufLitStreamCount_0, true);
        seqCount_0 = sequenceByte0_0;
        hufLitStreamCount_0 = _S249;
    }
    else
    {
        uint _S250 = hufLitStreamCount_0 & (~_S248);
        bool _S251 = sequenceByte0_0 < 255U;
        uint _S252 = __ballot_sync(_S250, _S251);
        if(_S251)
        {
            uint _S253 = (sequenceByte0_0 - 128U) << int(8);
            uint _S254 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_4, 8U);
            uint _S255 = _S253 + _S254;
            uint _S256 = __ballot_sync(_S250, true);
            seqCount_0 = _S255;
        }
        else
        {
            uint _S257 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_4, 16U);
            uint _S258 = _S257 + 32512U;
            uint _S259 = __ballot_sync(_S250, true);
            seqCount_0 = _S258;
        }
        uint _S260 = __ballot_sync(hufLitStreamCount_0, true);
        hufLitStreamCount_0 = _S260;
    }
    bool seqStreamPresent_0 = 0U != seqCount_0;
    uint _S261 = WaveActiveCountBits_0(seqStreamPresent_0, hufLitStreamCount_0);
    uint _S262 = WaveActiveSum_0(seqCount_0, hufLitStreamCount_0);
    bool _S263 = WaveIsFirstLane_0(hufLitStreamCount_0);
    uint _S264 = __ballot_sync(hufLitStreamCount_0, _S263);
    if(_S263)
    {
        uint _S265 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->Seq_Streams_0, _S261);
        uint _S266 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->Seq_Streams_DecodedItems_0, _S262);
        uint _S267 = __ballot_sync(hufLitStreamCount_0, true);
        hufLitStreamCount_0 = _S267;
    }
    else
    {
        uint _S268 = __ballot_sync(hufLitStreamCount_0, true);
        hufLitStreamCount_0 = _S268;
    }
    uint _S269 = zstdgpu_OrderedAppendIndex_1(srt_0->inoutBlockSeqCountPrefixLookback_0, seqStreamPresent_0, threadId_1, 32U, hufLitStreamCount_0);
    uint _S270 = zstdgpu_OrderedAppendIndex_0(srt_0->inoutSeqCountPrefixLookback_0, seqCount_0, threadId_1, 32U, hufLitStreamCount_0);
    uint _S271 = __ballot_sync(hufLitStreamCount_0, seqStreamPresent_0);
    if(seqStreamPresent_0)
    {
        uint compressionModes_0 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_4, 8U);
        (&outBlockData_1)->seqStreamIndex_0 = _S269;
        *(&(srt_0->inoutPerSeqStreamSeqStart_0)[_S269]) = _S270;
        uint modeLLen_0 = zstdgpu_BitFieldExtractU32_0(compressionModes_0, 6U, 2U);
        bool _S272 = 2U == modeLLen_0;
        uint _S273 = __ballot_sync(_S271, _S272);
        if(_S272)
        {
            uint _S274 = WaveActiveCountBits_0(true, _S273);
            bool _S275 = WaveIsFirstLane_0(_S273);
            uint _S276 = __ballot_sync(_S273, _S275);
            if(_S275)
            {
                uint _S277 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->FseLLen_0, _S274);
                uint _S278 = __ballot_sync(_S273, true);
                fseTableIndexLLen_0 = _S277;
                hufLitStreamCount_0 = _S278;
            }
            else
            {
                uint _S279 = __ballot_sync(_S273, true);
                fseTableIndexLLen_0 = 0U;
                hufLitStreamCount_0 = _S279;
            }
            uint _S280 = WaveReadLaneFirst_0(fseTableIndexLLen_0, hufLitStreamCount_0);
            uint _S281 = WavePrefixSum_0(1U, hufLitStreamCount_0);
            uint fseTableIndexLLen_1 = zstdgpu_ComputeFseIndexLLen_0(_S280 + _S281, srt_0->compressedBlockCount_0);
            zstdgpu_ParseFseHeader_0(&buffer_4, srt_0->inoutFseInfos_0, srt_0->inoutFseProbs_0, fseTableIndexLLen_1, 9U);
            uint _S282 = __ballot_sync(_S271, true);
            fseTableIndexLLen_0 = fseTableIndexLLen_1;
            hufLitStreamCount_0 = _S282;
        }
        else
        {
            uint _S283 = _S271 & (~_S273);
            bool _S284 = 0U == modeLLen_0;
            uint _S285 = __ballot_sync(_S283, _S284);
            if(_S284)
            {
                uint _S286 = zstdgpu_ComputeFseIndexLLen_0(0U, srt_0->compressedBlockCount_0);
                uint _S287 = __ballot_sync(_S283, true);
                fseTableIndexLLen_0 = _S286;
            }
            else
            {
                uint _S288 = _S283 & (~_S285);
                bool _S289 = 1U == modeLLen_0;
                uint _S290 = __ballot_sync(_S288, _S289);
                if(_S289)
                {
                    uint _S291 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_4, 8U);
                    uint _S292 = __ballot_sync(_S288, true);
                    fseTableIndexLLen_0 = _S291;
                }
                else
                {
                    uint _S293 = __ballot_sync(_S288, true);
                    fseTableIndexLLen_0 = 1073741822U;
                }
                uint _S294 = __ballot_sync(_S283, true);
            }
            uint _S295 = __ballot_sync(_S271, true);
            hufLitStreamCount_0 = _S295;
        }
        uint modeOffs_0 = zstdgpu_BitFieldExtractU32_0(compressionModes_0, 4U, 2U);
        bool _S296 = 2U == modeOffs_0;
        uint _S297 = __ballot_sync(hufLitStreamCount_0, _S296);
        if(_S296)
        {
            uint _S298 = WaveActiveCountBits_0(true, _S297);
            bool _S299 = WaveIsFirstLane_0(_S297);
            uint _S300 = __ballot_sync(_S297, _S299);
            if(_S299)
            {
                uint _S301 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->FseOffs_0, _S298);
                uint _S302 = __ballot_sync(_S297, true);
                fseTableIndexOffs_0 = _S301;
                seqCount_0 = _S302;
            }
            else
            {
                uint _S303 = __ballot_sync(_S297, true);
                fseTableIndexOffs_0 = 0U;
                seqCount_0 = _S303;
            }
            uint _S304 = WaveReadLaneFirst_0(fseTableIndexOffs_0, seqCount_0);
            uint _S305 = WavePrefixSum_0(1U, seqCount_0);
            uint fseTableIndexOffs_1 = zstdgpu_ComputeFseIndexOffs_0(_S304 + _S305, srt_0->compressedBlockCount_0);
            zstdgpu_ParseFseHeader_0(&buffer_4, srt_0->inoutFseInfos_0, srt_0->inoutFseProbs_0, fseTableIndexOffs_1, 8U);
            uint _S306 = __ballot_sync(hufLitStreamCount_0, true);
            fseTableIndexOffs_0 = fseTableIndexOffs_1;
            hufLitStreamCount_0 = _S306;
        }
        else
        {
            uint _S307 = hufLitStreamCount_0 & (~_S297);
            bool _S308 = 0U == modeOffs_0;
            uint _S309 = __ballot_sync(_S307, _S308);
            if(_S308)
            {
                uint _S310 = zstdgpu_ComputeFseIndexOffs_0(0U, srt_0->compressedBlockCount_0);
                uint _S311 = __ballot_sync(_S307, true);
                fseTableIndexOffs_0 = _S310;
            }
            else
            {
                uint _S312 = _S307 & (~_S309);
                bool _S313 = 1U == modeOffs_0;
                uint _S314 = __ballot_sync(_S312, _S313);
                if(_S313)
                {
                    uint _S315 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_4, 8U);
                    uint _S316 = __ballot_sync(_S312, true);
                    fseTableIndexOffs_0 = _S315;
                }
                else
                {
                    uint _S317 = __ballot_sync(_S312, true);
                    fseTableIndexOffs_0 = 1073741822U;
                }
                uint _S318 = __ballot_sync(_S307, true);
            }
            uint _S319 = __ballot_sync(hufLitStreamCount_0, true);
            hufLitStreamCount_0 = _S319;
        }
        uint modeMLen_0 = zstdgpu_BitFieldExtractU32_0(compressionModes_0, 2U, 2U);
        bool _S320 = 2U == modeMLen_0;
        uint _S321 = __ballot_sync(hufLitStreamCount_0, _S320);
        if(_S320)
        {
            uint _S322 = WaveActiveCountBits_0(true, _S321);
            bool _S323 = WaveIsFirstLane_0(_S321);
            uint _S324 = __ballot_sync(_S321, _S323);
            if(_S323)
            {
                uint _S325 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->FseMLen_0, _S322);
                uint _S326 = __ballot_sync(_S321, true);
                fseTableIndexMLen_0 = _S325;
                seqCount_0 = _S326;
            }
            else
            {
                uint _S327 = __ballot_sync(_S321, true);
                fseTableIndexMLen_0 = 0U;
                seqCount_0 = _S327;
            }
            uint _S328 = WaveReadLaneFirst_0(fseTableIndexMLen_0, seqCount_0);
            uint _S329 = WavePrefixSum_0(1U, seqCount_0);
            uint fseTableIndexMLen_1 = zstdgpu_ComputeFseIndexMLen_0(_S328 + _S329, srt_0->compressedBlockCount_0);
            zstdgpu_ParseFseHeader_0(&buffer_4, srt_0->inoutFseInfos_0, srt_0->inoutFseProbs_0, fseTableIndexMLen_1, 9U);
            uint _S330 = __ballot_sync(hufLitStreamCount_0, true);
            fseTableIndexMLen_0 = fseTableIndexMLen_1;
        }
        else
        {
            if(0U == modeMLen_0)
            {
                fseTableIndexMLen_0 = zstdgpu_ComputeFseIndexMLen_0(0U, srt_0->compressedBlockCount_0);
            }
            else
            {
                if(1U == modeMLen_0)
                {
                    uint _S331 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_4, 8U);
                    fseTableIndexMLen_0 = _S331;
                }
                else
                {
                    fseTableIndexMLen_0 = 1073741822U;
                }
            }
        }
        zstdgpu_Forward_BitBuffer_0 _S332 = buffer_4;
        uint _S333 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S332);
        (&(srt_0->inoutSeqStreamToRef_0)[(&outBlockData_1)->seqStreamIndex_0])->offs_0 = _S333;
        (&(srt_0->inoutSeqStreamToRef_0)[(&outBlockData_1)->seqStreamIndex_0])->size_0 = (&buffer_4)->datasz_0 - _S333;
        uint _S334 = atomicMin((&(srt_0->inoutPerFrameSeqStreamMinIdx_0)[zstdgpu_BinarySearch_0(srt_0->inPerFrameBlockCountCMP_0, 0U, srt_0->frameCount_1, threadId_1)]), (&outBlockData_1)->seqStreamIndex_0);
    }
    else
    {
        fseTableIndexLLen_0 = 1073741823U;
        fseTableIndexOffs_0 = 1073741823U;
        fseTableIndexMLen_0 = 1073741823U;
    }
    if(seqStreamPresent_0)
    {
        *(&(srt_0->inoutSeqStreamToLLenFseId_0)[(&outBlockData_1)->seqStreamIndex_0]) = fseTableIndexLLen_0;
        *(&(srt_0->inoutSeqStreamToOffsFseId_0)[(&outBlockData_1)->seqStreamIndex_0]) = fseTableIndexOffs_0;
        *(&(srt_0->inoutSeqStreamToMLenFseId_0)[(&outBlockData_1)->seqStreamIndex_0]) = fseTableIndexMLen_0;
        *(&(srt_0->inoutSeqStreamToBlockId_0)[(&outBlockData_1)->seqStreamIndex_0]) = _S236;
    }
    *(&(srt_0->inoutCompressedBlocks_0)[threadId_1]) = outBlockData_1;
    return;
}

extern "C" __global__ void ParseCompressedBlocks()
{
    uint2  _S335 = uint2 {blockIdx.x, blockIdx.y};
    uint _S336 = threadIdx.x;
    uint _S337 = __ballot_sync(4294967295U, true);
    zstdgpu_ParseCompressedBlocks_SRT_0 srt_1;
    (&srt_1)->inoutCounters_0 = globalParams_0->ZstdInOutCounters_0;
    (&srt_1)->inoutFseInfos_0 = globalParams_0->ZstdInOutFseInfos_0;
    (&srt_1)->inoutCompressedBlocks_0 = globalParams_0->ZstdInOutCompressedBlocks_0;
    (&srt_1)->inoutHufRefs_0 = globalParams_0->ZstdInOutHufRefs_0;
    (&srt_1)->inoutLitRefs_0 = globalParams_0->ZstdInOutLitRefs_0;
    (&srt_1)->inoutSeqStreamToRef_0 = globalParams_0->ZstdInOutSeqStreamToRef_0;
    (&srt_1)->inoutSeqStreamToLLenFseId_0 = globalParams_0->ZstdInOutSeqStreamToLLenFseId_0;
    (&srt_1)->inoutSeqStreamToOffsFseId_0 = globalParams_0->ZstdInOutSeqStreamToOffsFseId_0;
    (&srt_1)->inoutSeqStreamToMLenFseId_0 = globalParams_0->ZstdInOutSeqStreamToMLenFseId_0;
    (&srt_1)->inoutSeqStreamToBlockId_0 = globalParams_0->ZstdInOutSeqStreamToBlockId_0;
    (&srt_1)->inoutBlockSizePrefix_0 = globalParams_0->ZstdInOutBlockSizePrefix_0;
    (&srt_1)->inoutPerFrameSeqStreamMinIdx_0 = globalParams_0->ZstdInOutPerFrameSeqStreamMinIdx_0;
    (&srt_1)->inoutPerSeqStreamSeqStart_0 = globalParams_0->ZstdInOutPerSeqStreamSeqStart_0;
    (&srt_1)->inoutSeqCountPrefixLookback_0 = globalParams_0->ZstdInOutSeqCountPrefixLookback_0;
    (&srt_1)->inoutBlockSeqCountPrefixLookback_0 = globalParams_0->ZstdInOutBlockSeqCountPrefixLookback_0;
    (&srt_1)->inoutFseProbs_0 = globalParams_0->ZstdInOutFseProbs_0;
    (&srt_1)->inoutDecompressedHuffmanWeightCount_0 = globalParams_0->ZstdInOutDecompressedHuffmanWeightCount_0;
    (&srt_1)->inoutLitStreamCountPrefixLookback_0 = globalParams_0->ZstdInOutLitStreamCountPrefixLookback_0;
    (&srt_1)->inoutHufWIdToHufLitId_0 = globalParams_0->ZstdInOutHufWIdToHufLitId_0;
    (&srt_1)->inoutHufLitIdToLitStreamId_0 = globalParams_0->ZstdInOutHufLitIdToLitStreamId_0;
    (&srt_1)->inoutHufLitCompactionLookback_0 = globalParams_0->ZstdInOutHufLitCompactionLookback_0;
    (&srt_1)->inCompressedData_0 = globalParams_0->ZstdInCompressedData_0;
    (&srt_1)->inBlocksCMPRefs_0 = globalParams_0->ZstdInBlocksCMPRefs_0;
    (&srt_1)->inPerFrameBlockCountCMP_0 = globalParams_0->ZstdInPerFrameBlockCountCMP_0;
    (&srt_1)->inGlobalBlockIndexPerCmpBlock_0 = globalParams_0->ZstdInGlobalBlockIndexPerCmpBlock_0;
    zstdgpu_ParseCompressedBlocks_Consts_0 _S338 = slang_ldg_1((&(globalParams_0->ZstdConstants_ParseCompressedBlocks_Buffer_0)[int(0)]));
    (&srt_1)->tgOffset_2 = _S338.tgOffset_0;
    zstdgpu_ParseCompressedBlocks_Consts_0 _S339 = slang_ldg_1((&(globalParams_0->ZstdConstants_ParseCompressedBlocks_Buffer_0)[int(0)]));
    (&srt_1)->workItemCount_1 = _S339.workItemCount_0;
    zstdgpu_ParseCompressedBlocks_Consts_0 _S340 = slang_ldg_1((&(globalParams_0->ZstdConstants_ParseCompressedBlocks_Buffer_0)[int(0)]));
    (&srt_1)->compressedBufferSizeInBytes_1 = _S340.compressedBufferSizeInBytes_0;
    zstdgpu_ParseCompressedBlocks_Consts_0 _S341 = slang_ldg_1((&(globalParams_0->ZstdConstants_ParseCompressedBlocks_Buffer_0)[int(0)]));
    (&srt_1)->frameCount_1 = _S341.frameCount_0;
    uint i_1 = zstdgpu_ConvertTo32BitGroupId_0(_S335, _S338.tgOffset_0) * 32U + _S336;
    (&srt_1)->compressedBlockCount_0 = _S339.workItemCount_0;
    zstdgpu_ShaderEntry_ParseCompressedBlocks_0(&srt_1, i_1, _S337);
    return;
}

