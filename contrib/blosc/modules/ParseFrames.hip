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

struct zstdgpu_ParseFrames_Consts_0
{
    uint frameCount_0;
    uint compressedBufferSizeInBytes_0;
    uint countBlocksOnly_0;
};

struct GlobalParams_0
{
    StructuredBuffer<uint> ZstdInCompressedData_0;
    StructuredBuffer<zstdgpu_OffsetAndSize_0> ZstdInFramesRefs_0;
    RWStructuredBuffer<zstdgpu_Counters_0> ZstdInOutCounters_0;
    RWStructuredBuffer<uint> ZstdInOutPerFrameBlockCountRAW_0;
    RWStructuredBuffer<uint> ZstdInOutPerFrameBlockCountRLE_0;
    RWStructuredBuffer<uint> ZstdInOutPerFrameBlockCountCMP_0;
    RWStructuredBuffer<uint> ZstdInOutPerFrameBlockCountAll_0;
    RWStructuredBuffer<uint> ZstdInOutRawBlockSizePrefix_0;
    RWStructuredBuffer<uint> ZstdInOutRleBlockSizePrefix_0;
    RWStructuredBuffer<zstdgpu_OffsetAndSize_0> ZstdInOutBlocksRAWRefs_0;
    RWStructuredBuffer<zstdgpu_OffsetAndSize_0> ZstdInOutBlocksRLERefs_0;
    RWStructuredBuffer<zstdgpu_OffsetAndSize_0> ZstdInOutBlocksCMPRefs_0;
    RWStructuredBuffer<uint> ZstdInOutBlockSizePrefix_0;
    RWStructuredBuffer<uint> ZstdInOutGlobalBlockIndexPerRawBlock_0;
    RWStructuredBuffer<uint> ZstdInOutGlobalBlockIndexPerRleBlock_0;
    RWStructuredBuffer<uint> ZstdInOutGlobalBlockIndexPerCmpBlock_0;
    RWStructuredBuffer<uint> ZstdInOutFrameStatus_0;
    StructuredBuffer<zstdgpu_ParseFrames_Consts_0> ZstdConstants_ParseFrames_Buffer_0;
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

static __device__ zstdgpu_OffsetAndSize_0 slang_ldg_0(zstdgpu_OffsetAndSize_0 * ptr_0)
{
    uint _S4 = __ldg(&ptr_0->offs_0);
    uint _S5 = __ldg(&ptr_0->size_0);
    zstdgpu_OffsetAndSize_0 _S6 = { _S4, _S5 };
    return _S6;
}

static __device__ zstdgpu_ParseFrames_Consts_0 slang_ldg_1(zstdgpu_ParseFrames_Consts_0 * ptr_1)
{
    uint _S7 = __ldg(&ptr_1->frameCount_0);
    uint _S8 = __ldg(&ptr_1->compressedBufferSizeInBytes_0);
    uint _S9 = __ldg(&ptr_1->countBlocksOnly_0);
    zstdgpu_ParseFrames_Consts_0 _S10 = { _S7, _S8, _S9 };
    return _S10;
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
        uint _S11 = bytecnt_0 - skipcnt_0;
        inoutBuffer_1->offset_0 = inoutBuffer_1->offset_0 + (_S11 >> int(2));
        inoutBuffer_1->bitcnt_0 = 0U;
        uint reqbits_0 = (_S11 & 3U) << 3U;
        if(reqbits_0 > 0U)
        {
            uint _S12 = __ldg((&(inoutBuffer_1->buffer_0)[inoutBuffer_1->offset_0]));
            inoutBuffer_1->bitbuf_0 = ulonglong(_S12) >> reqbits_0;
            inoutBuffer_1->offset_0 = inoutBuffer_1->offset_0 + 1U;
            inoutBuffer_1->bitcnt_0 = 32U - reqbits_0;
        }
    }
    return;
}

static __device__ void zstdgpu_Forward_BitBuffer_InitWithSegment_0(zstdgpu_Forward_BitBuffer_0 * outBuffer_1, StructuredBuffer<uint> buffer_2, zstdgpu_OffsetAndSize_0 * segment_0, uint bytesz_2)
{
    uint _S13 = segment_0->offs_0;
    zstdgpu_Forward_BitBuffer_Init_0(outBuffer_1, buffer_2, segment_0->offs_0 + segment_0->size_0, bytesz_2);
    zstdgpu_Forward_BitBuffer_Skip_0(outBuffer_1, _S13);
    return;
}

static __device__ void zstdgpu_Forward_BitBuffer_Refill_0(zstdgpu_Forward_BitBuffer_0 * inoutBuffer_2, uint bitcnt_2)
{
    if((inoutBuffer_2->bitcnt_0) < bitcnt_2)
    {
        uint _S14 = __ldg((&(inoutBuffer_2->buffer_0)[inoutBuffer_2->offset_0]));
        inoutBuffer_2->bitbuf_0 = (inoutBuffer_2->bitbuf_0) | (ulonglong(_S14) << (inoutBuffer_2->bitcnt_0));
        inoutBuffer_2->bitcnt_0 = inoutBuffer_2->bitcnt_0 + 32U;
        inoutBuffer_2->offset_0 = inoutBuffer_2->offset_0 + 1U;
    }
    return;
}

static __device__ uint zstdgpu_Forward_BitBuffer_Top_0(zstdgpu_Forward_BitBuffer_0 * inBuffer_0, uint bitcnt_3)
{
    return uint((inBuffer_0->bitbuf_0) & (~(18446744073709551615ULL << bitcnt_3)));
}

static __device__ uint zstdgpu_Forward_BitBuffer_Get_0(zstdgpu_Forward_BitBuffer_0 * inoutBitBuffer_0, uint bitcnt_4)
{
    zstdgpu_Forward_BitBuffer_Refill_0(inoutBitBuffer_0, bitcnt_4);
    zstdgpu_Forward_BitBuffer_0 _S15 = *inoutBitBuffer_0;
    uint _S16 = zstdgpu_Forward_BitBuffer_Top_0(&_S15, bitcnt_4);
    zstdgpu_Forward_BitBuffer_Pop_0(inoutBitBuffer_0, bitcnt_4);
    return _S16;
}

static __device__ uint zstdgpu_BitFieldExtractU32_0(uint x_0, uint start_0, uint count_0)
{
    return (x_0 >> start_0) & (~(4294967295U << count_0));
}

static __device__ void zstdgpu_ParseFrameHeader_0(ulonglong * windowSize_0, ulonglong * uncompSize_0, uint * dictionary_0, uint * statusFlag_0, zstdgpu_Forward_BitBuffer_0 * bits_0)
{
    *windowSize_0 = 0ULL;
    *uncompSize_0 = 0ULL;
    *dictionary_0 = 0U;
    *statusFlag_0 = 0U;
    uint descriptor_0 = zstdgpu_Forward_BitBuffer_Get_0(bits_0, 8U);
    if(0U != (zstdgpu_BitFieldExtractU32_0(descriptor_0, 3U, 1U)))
    {
        *statusFlag_0 = (*statusFlag_0) | 1U;
    }
    if(0U != (zstdgpu_BitFieldExtractU32_0(descriptor_0, 2U, 1U)))
    {
        *statusFlag_0 = (*statusFlag_0) | 2U;
    }
    uint singleSegmentFlag_0 = zstdgpu_BitFieldExtractU32_0(descriptor_0, 5U, 1U);
    if(0U == singleSegmentFlag_0)
    {
        uint windowDescriptor_0 = zstdgpu_Forward_BitBuffer_Get_0(bits_0, 8U);
        ulonglong windowBase_0 = 1ULL << (10U + (windowDescriptor_0 >> int(3)));
        *windowSize_0 = windowBase_0 + windowBase_0 / 8ULL * ulonglong(windowDescriptor_0 & 7U);
    }
    uint dictionaryIdFlag_0 = zstdgpu_BitFieldExtractU32_0(descriptor_0, 0U, 2U);
    if(0U != dictionaryIdFlag_0)
    {
        FixedArray<uint, 4>  byteCount_0 = { {
            0U, 1U, 2U, 4U
        } };
        uint _S17 = zstdgpu_Forward_BitBuffer_Get_0(bits_0, byteCount_0[dictionaryIdFlag_0] * 8U);
        *dictionary_0 = _S17;
        *statusFlag_0 = (*statusFlag_0) | 4U;
    }
    uint frameContentSizeFlag_0 = zstdgpu_BitFieldExtractU32_0(descriptor_0, 6U, 2U);
    bool _S18 = 0U != singleSegmentFlag_0;
    bool _S19;
    if(_S18)
    {
        _S19 = true;
    }
    else
    {
        _S19 = 0U != frameContentSizeFlag_0;
    }
    if(_S19)
    {
        FixedArray<uint, 4>  byteCount_1 = { {
            1U, 2U, 4U, 8U
        } };
        uint bitCount_0 = byteCount_1[frameContentSizeFlag_0] * 8U;
        if(bitCount_0 == 64U)
        {
            uint _S20 = zstdgpu_Forward_BitBuffer_Get_0(bits_0, 32U);
            *uncompSize_0 = ulonglong(_S20);
            uint _S21 = zstdgpu_Forward_BitBuffer_Get_0(bits_0, 32U);
            *uncompSize_0 = (*uncompSize_0) | (ulonglong(_S21) << int(32));
        }
        else
        {
            uint _S22 = zstdgpu_Forward_BitBuffer_Get_0(bits_0, bitCount_0);
            *uncompSize_0 = ulonglong(_S22);
        }
        if(16U == bitCount_0)
        {
            *uncompSize_0 = *uncompSize_0 + 256ULL;
        }
    }
    else
    {
        *statusFlag_0 = (*statusFlag_0) | 8U;
    }
    if(_S18)
    {
        *windowSize_0 = *uncompSize_0;
    }
    return;
}

static __device__ uint zstdgpu_Forward_BitBuffer_GetNoRefill_0(zstdgpu_Forward_BitBuffer_0 * inoutBitBuffer_1, uint bitcnt_5)
{
    zstdgpu_Forward_BitBuffer_0 _S23 = *inoutBitBuffer_1;
    uint _S24 = zstdgpu_Forward_BitBuffer_Top_0(&_S23, bitcnt_5);
    zstdgpu_Forward_BitBuffer_Pop_0(inoutBitBuffer_1, bitcnt_5);
    return _S24;
}

static __device__ uint zstdgpu_Forward_BitBuffer_GetByteOffset_0(zstdgpu_Forward_BitBuffer_0 * inBuffer_1)
{
    return ((inBuffer_1->offset_0) << int(2)) - ((inBuffer_1->bitcnt_0) >> int(3));
}

struct zstdgpu_FrameInfo_0
{
    ulonglong windowSize_1;
    ulonglong uncompSize_1;
    uint dictionary_1;
    uint rawBlockStart_0;
    uint rleBlockStart_0;
    uint cmpBlockStart_0;
    uint rawBlockBytesStart_0;
    uint rleBlockBytesStart_0;
};

static __device__ uint zstdgpu_ShaderEntry_ParseFrame_0(zstdgpu_FrameInfo_0 * outFrameInfo_0, RWStructuredBuffer<zstdgpu_OffsetAndSize_0> outBlocksRAWRefs_0, RWStructuredBuffer<zstdgpu_OffsetAndSize_0> outBlocksRLERefs_0, RWStructuredBuffer<zstdgpu_OffsetAndSize_0> outBlocksCMPRefs_0, RWStructuredBuffer<uint> outPerBlockUncompressedSize_0, RWStructuredBuffer<uint> outGlobalBlockIndexPerRawBlock_0, RWStructuredBuffer<uint> outGlobalBlockIndexPerRleBlock_0, RWStructuredBuffer<uint> outGlobalBlockIndexPerCmpBlock_0, RWStructuredBuffer<uint> outRawBlockSizes_0, RWStructuredBuffer<uint> outRleBlockSizes_0, zstdgpu_Forward_BitBuffer_0 * bits_1, uint outputBlockInfo_0)
{
    uint statusFlag_1;
    zstdgpu_ParseFrameHeader_0(&outFrameInfo_0->windowSize_1, &outFrameInfo_0->uncompSize_1, &outFrameInfo_0->dictionary_1, &statusFlag_1, bits_1);
    for(;;)
    {
        zstdgpu_Forward_BitBuffer_Refill_0(bits_1, 24U);
        uint lastBlock_0 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(bits_1, 1U);
        uint blockType_0 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(bits_1, 2U);
        uint blockSize_0 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(bits_1, 21U);
        bool isRaw_0 = 0U == blockType_0;
        bool isRle_0 = 1U == blockType_0;
        bool isCmp_0 = 2U == blockType_0;
        uint blockOffs_0;
        if(isRle_0)
        {
            uint _S25 = zstdgpu_Forward_BitBuffer_Get_0(bits_1, 8U);
            blockOffs_0 = _S25;
        }
        else
        {
            zstdgpu_Forward_BitBuffer_0 _S26 = *bits_1;
            uint _S27 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S26);
            zstdgpu_Forward_BitBuffer_Skip_0(bits_1, blockSize_0);
            blockOffs_0 = _S27;
        }
        uint _S28;
        if(0U != outputBlockInfo_0)
        {
            uint blockIndex_0 = outFrameInfo_0->rawBlockStart_0 + outFrameInfo_0->rleBlockStart_0 + outFrameInfo_0->cmpBlockStart_0;
            if(isRaw_0)
            {
                (&(outBlocksRAWRefs_0)[outFrameInfo_0->rawBlockStart_0])->offs_0 = blockOffs_0;
                (&(outBlocksRAWRefs_0)[outFrameInfo_0->rawBlockStart_0])->size_0 = blockSize_0;
                *(&(outRawBlockSizes_0)[outFrameInfo_0->rawBlockStart_0]) = blockSize_0;
                *(&(outGlobalBlockIndexPerRawBlock_0)[outFrameInfo_0->rawBlockStart_0]) = blockIndex_0;
            }
            if(isRle_0)
            {
                (&(outBlocksRLERefs_0)[outFrameInfo_0->rleBlockStart_0])->offs_0 = blockOffs_0;
                (&(outBlocksRLERefs_0)[outFrameInfo_0->rleBlockStart_0])->size_0 = blockSize_0;
                *(&(outRleBlockSizes_0)[outFrameInfo_0->rleBlockStart_0]) = blockSize_0;
                *(&(outGlobalBlockIndexPerRleBlock_0)[outFrameInfo_0->rleBlockStart_0]) = blockIndex_0;
            }
            if(isCmp_0)
            {
                (&(outBlocksCMPRefs_0)[outFrameInfo_0->cmpBlockStart_0])->offs_0 = blockOffs_0;
                (&(outBlocksCMPRefs_0)[outFrameInfo_0->cmpBlockStart_0])->size_0 = blockSize_0;
                *(&(outGlobalBlockIndexPerCmpBlock_0)[outFrameInfo_0->cmpBlockStart_0]) = blockIndex_0;
            }
            uint * _S29 = (&(outPerBlockUncompressedSize_0)[blockIndex_0]);
            if(isCmp_0)
            {
                _S28 = 0U;
            }
            else
            {
                _S28 = blockSize_0;
            }
            *_S29 = _S28;
        }
        int _S30;
        if(isRaw_0)
        {
            _S30 = int(1);
        }
        else
        {
            _S30 = int(0);
        }
        outFrameInfo_0->rawBlockStart_0 = outFrameInfo_0->rawBlockStart_0 + uint(_S30);
        int _S31;
        if(isRle_0)
        {
            _S31 = int(1);
        }
        else
        {
            _S31 = int(0);
        }
        outFrameInfo_0->rleBlockStart_0 = outFrameInfo_0->rleBlockStart_0 + uint(_S31);
        int _S32;
        if(isCmp_0)
        {
            _S32 = int(1);
        }
        else
        {
            _S32 = int(0);
        }
        outFrameInfo_0->cmpBlockStart_0 = outFrameInfo_0->cmpBlockStart_0 + uint(_S32);
        if(isRaw_0)
        {
            _S28 = blockSize_0;
        }
        else
        {
            _S28 = 0U;
        }
        outFrameInfo_0->rawBlockBytesStart_0 = outFrameInfo_0->rawBlockBytesStart_0 + _S28;
        uint _S33;
        if(isRle_0)
        {
            _S33 = blockSize_0;
        }
        else
        {
            _S33 = 0U;
        }
        outFrameInfo_0->rleBlockBytesStart_0 = outFrameInfo_0->rleBlockBytesStart_0 + _S33;
        if(!(0U == lastBlock_0))
        {
            break;
        }
    }
    if(bool(statusFlag_1 & 2U))
    {
        zstdgpu_Forward_BitBuffer_Refill_0(bits_1, 32U);
        zstdgpu_Forward_BitBuffer_Pop_0(bits_1, 32U);
    }
    return 0U;
}

static __device__ ulonglong ZS_WaveSum64_0(ulonglong value_0, uint _S34)
{
    uint low_0 = uint(value_0);
    uint high_0 = uint(value_0 >> int(32));
    uint _S35 = WaveActiveSum_0(low_0 & 65535U, _S34);
    ulonglong _S36 = ulonglong(_S35);
    uint _S37 = WaveActiveSum_0(low_0 >> int(16), _S34);
    ulonglong _S38 = _S36 + (ulonglong(_S37) << int(16));
    uint _S39 = WaveActiveSum_0(high_0, _S34);
    return _S38 + (ulonglong(_S39) << int(32));
}

static __device__ uint WaveActiveCountBits_0(bool value_1, uint _S40)
{
    uint _S41 = (__popc(__ballot_sync((WaveGetActiveMask_0(_S40)), (value_1))));
    return _S41;
}

static __device__ bool WaveIsFirstLane_0(uint _S42)
{
    uint _S43 = WaveGetActiveMask_0(_S42);
    bool _S44 = ((((_S43) & -(_S43)) == (WarpMask(1) << _getLaneId())));
    return _S44;
}

struct zstdgpu_ParseFrames_SRT_0
{
    StructuredBuffer<uint> inCompressedData_0;
    StructuredBuffer<zstdgpu_OffsetAndSize_0> inFramesRefs_0;
    RWStructuredBuffer<zstdgpu_Counters_0> inoutCounters_0;
    RWStructuredBuffer<uint> inoutPerFrameBlockCountRAW_0;
    RWStructuredBuffer<uint> inoutPerFrameBlockCountRLE_0;
    RWStructuredBuffer<uint> inoutPerFrameBlockCountCMP_0;
    RWStructuredBuffer<uint> inoutPerFrameBlockCountAll_0;
    RWStructuredBuffer<uint> inoutRawBlockSizePrefix_0;
    RWStructuredBuffer<uint> inoutRleBlockSizePrefix_0;
    RWStructuredBuffer<zstdgpu_OffsetAndSize_0> inoutBlocksRAWRefs_0;
    RWStructuredBuffer<zstdgpu_OffsetAndSize_0> inoutBlocksRLERefs_0;
    RWStructuredBuffer<zstdgpu_OffsetAndSize_0> inoutBlocksCMPRefs_0;
    RWStructuredBuffer<uint> inoutBlockSizePrefix_0;
    RWStructuredBuffer<uint> inoutGlobalBlockIndexPerRawBlock_0;
    RWStructuredBuffer<uint> inoutGlobalBlockIndexPerRleBlock_0;
    RWStructuredBuffer<uint> inoutGlobalBlockIndexPerCmpBlock_0;
    RWStructuredBuffer<uint> inoutFrameStatus_0;
    uint frameCount_1;
    uint compressedBufferSizeInBytes_1;
    uint countBlocksOnly_1;
};

static __device__ void zstdgpu_ShaderEntry_ParseFrames_0(zstdgpu_ParseFrames_SRT_0 * srt_0, uint threadId_0, uint _S45)
{
    bool _S46;
    uint _S47;
    bool _S48 = threadId_0 < (srt_0->frameCount_1);
    uint _S49 = __ballot_sync(_S45, _S48);
    if(_S48)
    {
        StructuredBuffer<uint> _S50 = srt_0->inCompressedData_0;
        zstdgpu_OffsetAndSize_0 _S51 = slang_ldg_0((&(srt_0->inFramesRefs_0)[threadId_0]));
        zstdgpu_OffsetAndSize_0 _S52 = _S51;
        zstdgpu_Forward_BitBuffer_0 bits_2;
        zstdgpu_Forward_BitBuffer_InitWithSegment_0(&bits_2, _S50, &_S52, srt_0->compressedBufferSizeInBytes_1);
        uint _S53 = zstdgpu_Forward_BitBuffer_Get_0(&bits_2, 32U);
        bool _S54 = (*(&(srt_0->inoutFrameStatus_0)[threadId_0])) != 0U;
        uint _S55 = __ballot_sync(_S49, _S54);
        uint magic_0;
        uint status_0;
        if(_S54)
        {
            uint _S56 = __ballot_sync(_S49, true);
            magic_0 = 0U;
            status_0 = _S56;
        }
        else
        {
            uint _S57 = __ballot_sync(_S49, true);
            magic_0 = _S53;
            status_0 = _S57;
        }
        uint _S58 = status_0;
        for(;;)
        {
            bool _S59 = magic_0 >= 407710288U;
            uint _S60 = __ballot_sync(_S58, _S59);
            uint _S61;
            if(_S59)
            {
                bool _S62 = magic_0 <= 407710303U;
                uint _S63 = __ballot_sync(_S58, true);
                _S46 = _S62;
                _S61 = _S63;
            }
            else
            {
                uint _S64 = __ballot_sync(_S58, true);
                _S46 = false;
                _S61 = _S64;
            }
            uint _S65 = 0U;
            uint _S66 = __ballot_sync(_S61, _S46);
            if(_S46)
            {
                uint _S67 = __ballot_sync(_S61, true);
                _S65 = _S67;
            }
            else
            {
                uint _S68 = __ballot_sync(_S61, false);
                uint _S69 = __ballot_sync(status_0, true);
                _S47 = _S69;
                break;
            }
            uint frameSize_0 = zstdgpu_Forward_BitBuffer_Get_0(&bits_2, 32U);
            zstdgpu_Forward_BitBuffer_Skip_0(&bits_2, frameSize_0);
            uint _S70 = zstdgpu_Forward_BitBuffer_Get_0(&bits_2, 32U);
            magic_0 = _S70;
            _S58 = _S65;
        }
        bool _S71 = magic_0 == 4247762216U;
        uint _S72 = __ballot_sync(_S47, _S71);
        if(_S71)
        {
            zstdgpu_FrameInfo_0 frameInfo_0;
            bool _S73 = (srt_0->countBlocksOnly_1) > 0U;
            uint _S74 = __ballot_sync(_S72, _S73);
            if(_S73)
            {
                (&frameInfo_0)->rawBlockStart_0 = 0U;
                (&frameInfo_0)->rleBlockStart_0 = 0U;
                (&frameInfo_0)->cmpBlockStart_0 = 0U;
                (&frameInfo_0)->rawBlockBytesStart_0 = 0U;
                (&frameInfo_0)->rleBlockBytesStart_0 = 0U;
                uint _S75 = __ballot_sync(_S72, true);
                magic_0 = _S75;
            }
            else
            {
                (&frameInfo_0)->rawBlockStart_0 = *(&(srt_0->inoutPerFrameBlockCountRAW_0)[threadId_0]);
                (&frameInfo_0)->rleBlockStart_0 = *(&(srt_0->inoutPerFrameBlockCountRLE_0)[threadId_0]);
                (&frameInfo_0)->cmpBlockStart_0 = *(&(srt_0->inoutPerFrameBlockCountCMP_0)[threadId_0]);
                uint _S76 = __ballot_sync(_S72, true);
                magic_0 = _S76;
            }
            RWStructuredBuffer<zstdgpu_OffsetAndSize_0> _S77 = srt_0->inoutBlocksRAWRefs_0;
            RWStructuredBuffer<zstdgpu_OffsetAndSize_0> _S78 = srt_0->inoutBlocksRLERefs_0;
            RWStructuredBuffer<zstdgpu_OffsetAndSize_0> _S79 = srt_0->inoutBlocksCMPRefs_0;
            RWStructuredBuffer<uint> _S80 = srt_0->inoutBlockSizePrefix_0;
            RWStructuredBuffer<uint> _S81 = srt_0->inoutGlobalBlockIndexPerRawBlock_0;
            RWStructuredBuffer<uint> _S82 = srt_0->inoutGlobalBlockIndexPerRleBlock_0;
            RWStructuredBuffer<uint> _S83 = srt_0->inoutGlobalBlockIndexPerCmpBlock_0;
            RWStructuredBuffer<uint> _S84 = srt_0->inoutRawBlockSizePrefix_0;
            RWStructuredBuffer<uint> _S85 = srt_0->inoutRleBlockSizePrefix_0;
            bool _S86 = (srt_0->countBlocksOnly_1) > 0U;
            uint _S87 = __ballot_sync(magic_0, _S86);
            if(_S86)
            {
                uint _S88 = __ballot_sync(magic_0, true);
                magic_0 = 0U;
                status_0 = _S88;
            }
            else
            {
                uint _S89 = __ballot_sync(magic_0, true);
                magic_0 = 1U;
                status_0 = _S89;
            }
            uint frameStatus_0 = zstdgpu_ShaderEntry_ParseFrame_0(&frameInfo_0, _S77, _S78, _S79, _S80, _S81, _S82, _S83, _S84, _S85, &bits_2, magic_0);
            bool _S90 = (srt_0->countBlocksOnly_1) > 0U;
            uint _S91 = __ballot_sync(status_0, _S90);
            if(_S90)
            {
                *(&(srt_0->inoutPerFrameBlockCountRAW_0)[threadId_0]) = (&frameInfo_0)->rawBlockStart_0;
                *(&(srt_0->inoutPerFrameBlockCountRLE_0)[threadId_0]) = (&frameInfo_0)->rleBlockStart_0;
                *(&(srt_0->inoutPerFrameBlockCountCMP_0)[threadId_0]) = (&frameInfo_0)->cmpBlockStart_0;
                *(&(srt_0->inoutPerFrameBlockCountAll_0)[threadId_0]) = (&frameInfo_0)->rawBlockStart_0 + (&frameInfo_0)->rleBlockStart_0 + (&frameInfo_0)->cmpBlockStart_0;
                uint _S92 = WaveActiveSum_0((&frameInfo_0)->rawBlockStart_0, _S91);
                uint _S93 = WaveActiveSum_0((&frameInfo_0)->rleBlockStart_0, _S91);
                uint _S94 = WaveActiveSum_0((&frameInfo_0)->cmpBlockStart_0, _S91);
                uint _S95 = WaveActiveSum_0((&frameInfo_0)->rawBlockBytesStart_0, _S91);
                uint _S96 = WaveActiveSum_0((&frameInfo_0)->rleBlockBytesStart_0, _S91);
                ulonglong _S97 = ZS_WaveSum64_0((&frameInfo_0)->uncompSize_1, _S91);
                uint uncompSize_2 = uint(_S97);
                uint _S98 = WaveActiveCountBits_0(true, _S91);
                bool _S99 = 0U == frameStatus_0;
                uint _S100 = __ballot_sync(_S91, _S99);
                ulonglong acceptedSize_0;
                if(_S99)
                {
                    ulonglong _S101 = (&frameInfo_0)->uncompSize_1;
                    uint _S102 = __ballot_sync(_S91, true);
                    acceptedSize_0 = _S101;
                    magic_0 = _S102;
                }
                else
                {
                    uint _S103 = __ballot_sync(_S91, true);
                    acceptedSize_0 = 0ULL;
                    magic_0 = _S103;
                }
                bool _S104 = acceptedSize_0 < 1073741824ULL;
                uint _S105 = __ballot_sync(magic_0, _S104);
                ulonglong laneClampedSize_0;
                if(_S104)
                {
                    uint _S106 = __ballot_sync(magic_0, true);
                    laneClampedSize_0 = acceptedSize_0;
                    magic_0 = _S106;
                }
                else
                {
                    uint _S107 = __ballot_sync(magic_0, true);
                    laneClampedSize_0 = 1073741824ULL;
                    magic_0 = _S107;
                }
                ulonglong _S108 = ZS_WaveSum64_0(laneClampedSize_0, magic_0);
                bool _S109 = _S108 < 1073741824ULL;
                uint _S110 = __ballot_sync(magic_0, _S109);
                if(_S109)
                {
                    uint _S111 = __ballot_sync(magic_0, true);
                    acceptedSize_0 = _S108;
                    magic_0 = _S111;
                }
                else
                {
                    uint _S112 = __ballot_sync(magic_0, true);
                    acceptedSize_0 = 1073741824ULL;
                    magic_0 = _S112;
                }
                uint acceptedByteCount_0 = uint(acceptedSize_0);
                bool _S113 = WaveIsFirstLane_0(magic_0);
                uint _S114 = __ballot_sync(magic_0, _S113);
                if(_S113)
                {
                    uint _S115 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->Blocks_RAW_0, _S92);
                    uint _S116 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->Blocks_RLE_0, _S93);
                    uint _S117 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->Blocks_CMP_0, _S94);
                    uint _S118 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->BlocksBytes_RAW_0, _S95);
                    uint _S119 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->BlocksBytes_RLE_0, _S96);
                    uint _S120 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->Frames_0, _S98);
                    uint _S121 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->Frames_UncompressedByteSize_0, uncompSize_2);
                    uint prevAcceptedByteCount_0 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->Frames_AcceptedUncompressedByteSize_0, acceptedByteCount_0);
                    if((ulonglong(prevAcceptedByteCount_0) + ulonglong(acceptedByteCount_0)) > 1073741823ULL)
                    {
                        uint _S122 = atomicOr(&(&(srt_0->inoutCounters_0)[int(0)])->Frames_RequestTooLarge_0, 1U);
                    }
                }
            }
            else
            {
                if(0U == frameStatus_0)
                {
                    _S46 = 0U != ((&(srt_0->inoutCounters_0)[int(0)])->Frames_RequestTooLarge_0);
                }
                else
                {
                    _S46 = false;
                }
                if(_S46)
                {
                    status_0 = 2692349958U;
                }
                else
                {
                    status_0 = frameStatus_0;
                }
                *(&(srt_0->inoutFrameStatus_0)[threadId_0]) = status_0;
            }
        }
        else
        {
            if((srt_0->countBlocksOnly_1) > 0U)
            {
                *(&(srt_0->inoutPerFrameBlockCountRAW_0)[threadId_0]) = 0U;
                *(&(srt_0->inoutPerFrameBlockCountRLE_0)[threadId_0]) = 0U;
                *(&(srt_0->inoutPerFrameBlockCountCMP_0)[threadId_0]) = 0U;
                *(&(srt_0->inoutPerFrameBlockCountAll_0)[threadId_0]) = 0U;
                uint _S123 = atomicAdd(&(&(srt_0->inoutCounters_0)[int(0)])->Frames_0, 1U);
            }
        }
    }
    return;
}

extern "C" __global__ void ParseFrames()
{
    uint _S124 = geozl_thread_id().x;
    uint _S125 = __ballot_sync(4294967295U, true);
    zstdgpu_ParseFrames_SRT_0 srt_1;
    (&srt_1)->inCompressedData_0 = globalParams_0->ZstdInCompressedData_0;
    (&srt_1)->inFramesRefs_0 = globalParams_0->ZstdInFramesRefs_0;
    (&srt_1)->inoutCounters_0 = globalParams_0->ZstdInOutCounters_0;
    (&srt_1)->inoutPerFrameBlockCountRAW_0 = globalParams_0->ZstdInOutPerFrameBlockCountRAW_0;
    (&srt_1)->inoutPerFrameBlockCountRLE_0 = globalParams_0->ZstdInOutPerFrameBlockCountRLE_0;
    (&srt_1)->inoutPerFrameBlockCountCMP_0 = globalParams_0->ZstdInOutPerFrameBlockCountCMP_0;
    (&srt_1)->inoutPerFrameBlockCountAll_0 = globalParams_0->ZstdInOutPerFrameBlockCountAll_0;
    (&srt_1)->inoutRawBlockSizePrefix_0 = globalParams_0->ZstdInOutRawBlockSizePrefix_0;
    (&srt_1)->inoutRleBlockSizePrefix_0 = globalParams_0->ZstdInOutRleBlockSizePrefix_0;
    (&srt_1)->inoutBlocksRAWRefs_0 = globalParams_0->ZstdInOutBlocksRAWRefs_0;
    (&srt_1)->inoutBlocksRLERefs_0 = globalParams_0->ZstdInOutBlocksRLERefs_0;
    (&srt_1)->inoutBlocksCMPRefs_0 = globalParams_0->ZstdInOutBlocksCMPRefs_0;
    (&srt_1)->inoutBlockSizePrefix_0 = globalParams_0->ZstdInOutBlockSizePrefix_0;
    (&srt_1)->inoutGlobalBlockIndexPerRawBlock_0 = globalParams_0->ZstdInOutGlobalBlockIndexPerRawBlock_0;
    (&srt_1)->inoutGlobalBlockIndexPerRleBlock_0 = globalParams_0->ZstdInOutGlobalBlockIndexPerRleBlock_0;
    (&srt_1)->inoutGlobalBlockIndexPerCmpBlock_0 = globalParams_0->ZstdInOutGlobalBlockIndexPerCmpBlock_0;
    (&srt_1)->inoutFrameStatus_0 = globalParams_0->ZstdInOutFrameStatus_0;
    zstdgpu_ParseFrames_Consts_0 _S126 = slang_ldg_1((&(globalParams_0->ZstdConstants_ParseFrames_Buffer_0)[int(0)]));
    (&srt_1)->frameCount_1 = _S126.frameCount_0;
    zstdgpu_ParseFrames_Consts_0 _S127 = slang_ldg_1((&(globalParams_0->ZstdConstants_ParseFrames_Buffer_0)[int(0)]));
    (&srt_1)->compressedBufferSizeInBytes_1 = _S127.compressedBufferSizeInBytes_0;
    zstdgpu_ParseFrames_Consts_0 _S128 = slang_ldg_1((&(globalParams_0->ZstdConstants_ParseFrames_Buffer_0)[int(0)]));
    (&srt_1)->countBlocksOnly_1 = _S128.countBlocksOnly_0;
    zstdgpu_ShaderEntry_ParseFrames_0(&srt_1, _S124, _S125);
    return;
}

