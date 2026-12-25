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

struct zstdgpu_FseInfo_0
{
    uint fseProbCountAndAccuracyLog2_0;
};

struct zstdgpu_DecompressHuffmanWeights_Consts_0
{
    uint tgOffset_0;
    uint workItemCount_0;
};

struct GlobalParams_0
{
    RWStructuredBuffer<uchar> ZstdInOutDecompressedHuffmanWeights_0;
    RWStructuredBuffer<uchar> ZstdInOutDecompressedHuffmanWeightCount_0;
    StructuredBuffer<zstdgpu_Counters_0> ZstdInCounters_0;
    ByteAddressBuffer ZstdInCompressedData_0;
    StructuredBuffer<zstdgpu_OffsetAndSize_0> ZstdInHufRefs_0;
    StructuredBuffer<zstdgpu_FseInfo_0> ZstdInFseInfos_0;
    StructuredBuffer<uint> ZstdInFseElems_0;
    StructuredBuffer<zstdgpu_DecompressHuffmanWeights_Consts_0> ZstdConstants_DecompressHuffmanWeights_Buffer_0;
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

static __device__ zstdgpu_OffsetAndSize_0 slang_ldg_1(zstdgpu_OffsetAndSize_0 * ptr_1)
{
    uint _S24 = __ldg(&ptr_1->offs_0);
    uint _S25 = __ldg(&ptr_1->size_0);
    zstdgpu_OffsetAndSize_0 _S26 = { _S24, _S25 };
    return _S26;
}

static __device__ zstdgpu_FseInfo_0 slang_ldg_2(zstdgpu_FseInfo_0 * ptr_2)
{
    uint _S27 = __ldg(&ptr_2->fseProbCountAndAccuracyLog2_0);
    zstdgpu_FseInfo_0 _S28 = { _S27 };
    return _S28;
}

static __device__ zstdgpu_DecompressHuffmanWeights_Consts_0 slang_ldg_3(zstdgpu_DecompressHuffmanWeights_Consts_0 * ptr_3)
{
    uint _S29 = __ldg(&ptr_3->tgOffset_0);
    uint _S30 = __ldg(&ptr_3->workItemCount_0);
    zstdgpu_DecompressHuffmanWeights_Consts_0 _S31 = { _S29, _S30 };
    return _S31;
}

static __device__ uint zstdgpu_ConvertTo32BitGroupId_0(uint2  groupId_0, uint tgOffset_1)
{
    return tgOffset_1 + (((groupId_0.y) << 15U) + groupId_0.x);
}

static __device__ uint zstdgpu_ByteOffsetLoadU32_0(ByteAddressBuffer buffer_0, uint offset_0)
{
    uint _S32 = (buffer_0).Load<uint >(uint(int(offset_0)));
    return _S32;
}

static __device__ uint zstdgpu_FindFirstBitHiU32_Nonzero_0(uint v_0)
{
    return 31U - (U32_firstbitlow(((U32_reversebits((v_0))))));
}

struct zstdgpu_Backward_BitBuffer_V0_0
{
    ByteAddressBuffer buffer_1;
    ulonglong bitbuf_0;
    uint bitcnt_0;
    uint bitcntLast_0;
    uint lastByteOffset_0;
    uint baseByteOffset_0;
    bool hadlastrefill_0;
    bool overrun_0;
};

static __device__ void zstdgpu_Backward_BitBuffer_V0_InitWithSegment_0(zstdgpu_Backward_BitBuffer_V0_0 * outBuffer_0, ByteAddressBuffer buffer_2, zstdgpu_OffsetAndSize_0 * segment_0)
{
    uint datasz_0 = segment_0->offs_0 + segment_0->size_0;
    uint baseByteOffset_1 = (segment_0->offs_0) & 4294967292U;
    uint lastByteOffset_1 = (datasz_0 - 1U) & 4294967292U;
    uint bitbuf_1 = (zstdgpu_ByteOffsetLoadU32_0(buffer_2, lastByteOffset_1)) & (4294967295U >> ((32U - ((datasz_0 & 3U) << 3U)) & 31U));
    uint bitcnt_1 = zstdgpu_FindFirstBitHiU32_Nonzero_0(bitbuf_1);
    uint bitbuf_2 = bitbuf_1 & ((1U << bitcnt_1) - 1U);
    uint bitcntLast_1 = ((segment_0->offs_0) & 3U) << 3U;
    bool _S33 = baseByteOffset_1 == lastByteOffset_1;
    uint lobitcnt_0;
    if(_S33)
    {
        lobitcnt_0 = bitcntLast_1;
    }
    else
    {
        lobitcnt_0 = 0U;
    }
    uint bitcnt_2 = bitcnt_1 - lobitcnt_0;
    uint bitbuf_3 = bitbuf_2 >> lobitcnt_0;
    outBuffer_0->buffer_1 = buffer_2;
    outBuffer_0->bitbuf_0 = ulonglong(bitbuf_3);
    outBuffer_0->bitcnt_0 = bitcnt_2;
    outBuffer_0->bitcntLast_0 = bitcntLast_1;
    outBuffer_0->lastByteOffset_0 = lastByteOffset_1;
    outBuffer_0->baseByteOffset_0 = baseByteOffset_1;
    outBuffer_0->hadlastrefill_0 = _S33;
    outBuffer_0->overrun_0 = false;
    return;
}

static __device__ uint zstdgpu_ComputeFseIndexHufW_0(uint indexHufW_0, uint SLANG_anonymous_0_0)
{
    return 256U + indexHufW_0;
}

static __device__ void zstdgpu_Backward_BitBuffer_V0_Refill_0(zstdgpu_Backward_BitBuffer_V0_0 * inoutBuffer_0, uint bitcnt_3)
{
    bool _S34;
    if((inoutBuffer_0->bitcnt_0) < bitcnt_3)
    {
        _S34 = !inoutBuffer_0->hadlastrefill_0;
    }
    else
    {
        _S34 = false;
    }
    if(_S34)
    {
        uint _S35 = inoutBuffer_0->lastByteOffset_0 - 4U;
        inoutBuffer_0->lastByteOffset_0 = _S35;
        uint lobitcnt_1;
        if(_S35 > (inoutBuffer_0->baseByteOffset_0))
        {
            lobitcnt_1 = 0U;
        }
        else
        {
            lobitcnt_1 = inoutBuffer_0->bitcntLast_0;
        }
        uint hibitcnt_0 = 32U - lobitcnt_1;
        inoutBuffer_0->bitbuf_0 = ((inoutBuffer_0->bitbuf_0) << hibitcnt_0) | ulonglong((zstdgpu_ByteOffsetLoadU32_0(inoutBuffer_0->buffer_1, _S35)) >> lobitcnt_1);
        inoutBuffer_0->bitcnt_0 = inoutBuffer_0->bitcnt_0 + hibitcnt_0;
        inoutBuffer_0->hadlastrefill_0 = !(_S35 > (inoutBuffer_0->baseByteOffset_0));
    }
    if((inoutBuffer_0->bitcnt_0) < bitcnt_3)
    {
        inoutBuffer_0->bitbuf_0 = (inoutBuffer_0->bitbuf_0) << 32U;
        inoutBuffer_0->bitcnt_0 = inoutBuffer_0->bitcnt_0 + 32U;
        inoutBuffer_0->overrun_0 = true;
    }
    return;
}

static __device__ uint zstdgpu_Backward_BitBuffer_V0_Top_0(zstdgpu_Backward_BitBuffer_V0_0 * inBuffer_0, uint bitcnt_4)
{
    return uint((inBuffer_0->bitbuf_0) >> (inBuffer_0->bitcnt_0 - bitcnt_4));
}

static __device__ void zstdgpu_Backward_BitBuffer_V0_Pop_0(zstdgpu_Backward_BitBuffer_V0_0 * inoutBuffer_1, uint bitcnt_5)
{
    inoutBuffer_1->bitbuf_0 = (inoutBuffer_1->bitbuf_0) & (~(18446744073709551615ULL << (inoutBuffer_1->bitcnt_0 - bitcnt_5)));
    inoutBuffer_1->bitcnt_0 = inoutBuffer_1->bitcnt_0 - bitcnt_5;
    return;
}

static __device__ uint zstdgpu_Backward_BitBuffer_V0_Get_0(zstdgpu_Backward_BitBuffer_V0_0 * inoutBitBuffer_0, uint bitcnt_6)
{
    zstdgpu_Backward_BitBuffer_V0_Refill_0(inoutBitBuffer_0, bitcnt_6);
    zstdgpu_Backward_BitBuffer_V0_0 _S36 = *inoutBitBuffer_0;
    uint _S37 = zstdgpu_Backward_BitBuffer_V0_Top_0(&_S36, bitcnt_6);
    zstdgpu_Backward_BitBuffer_V0_Pop_0(inoutBitBuffer_0, bitcnt_6);
    return _S37;
}

static __device__ uint zstdgpu_ComputeFseDataStartHufW_0(uint indexHufW_1, uint SLANG_anonymous_1_0)
{
    return 256U + indexHufW_1 * 128U;
}

static __device__ uint zstdgpu_FseElem_Symbol_0(uint packed_0)
{
    return packed_0 & 255U;
}

static __device__ void zstdgpu_TypedStoreU8_0(RWStructuredBuffer<uchar> inoutBuffer_2, uint index_0, uint value_0)
{
    *(&(inoutBuffer_2)[index_0]) = uchar(value_0);
    return;
}

static __device__ uint zstdgpu_FseElem_Bitcnt_0(uint packed_1)
{
    return (packed_1 >> int(8)) & 255U;
}

static __device__ uint zstdgpu_FseElem_NState_0(uint packed_2)
{
    return packed_2 >> int(16);
}

static __device__ bool zstdgpu_Backward_BitBuffer_V0_CanRefill_0(zstdgpu_Backward_BitBuffer_V0_0 * inBuffer_1, uint bitcnt_7)
{
    if((inBuffer_1->bitcnt_0) >= bitcnt_7)
    {
        return true;
    }
    else
    {
        return !inBuffer_1->hadlastrefill_0;
    }
}

struct zstdgpu_DecompressHuffmanWeights_SRT_0
{
    RWStructuredBuffer<uchar> inoutDecompressedHuffmanWeights_0;
    RWStructuredBuffer<uchar> inoutDecompressedHuffmanWeightCount_0;
    StructuredBuffer<zstdgpu_Counters_0> inCounters_0;
    ByteAddressBuffer inCompressedData_0;
    StructuredBuffer<zstdgpu_OffsetAndSize_0> inHufRefs_0;
    StructuredBuffer<zstdgpu_FseInfo_0> inFseInfos_0;
    StructuredBuffer<uint> inFseElems_0;
    uint tgOffset_2;
    uint workItemCount_1;
};

static __device__ void zstdgpu_ShaderEntry_DecompressHuffmanWeights_0(zstdgpu_DecompressHuffmanWeights_SRT_0 * srt_0, uint threadId_0)
{
    zstdgpu_Counters_0 _S38 = slang_ldg_0((&(srt_0->inCounters_0)[int(0)]));
    zstdgpu_Counters_0 _S39 = slang_ldg_0((&(srt_0->inCounters_0)[int(0)]));
    if(threadId_0 >= (_S39.FseHufW_0))
    {
        return;
    }
    ByteAddressBuffer _S40 = srt_0->inCompressedData_0;
    zstdgpu_OffsetAndSize_0 _S41 = slang_ldg_1((&(srt_0->inHufRefs_0)[threadId_0]));
    zstdgpu_OffsetAndSize_0 _S42 = _S41;
    zstdgpu_Backward_BitBuffer_V0_0 buffer_3;
    zstdgpu_Backward_BitBuffer_V0_InitWithSegment_0(&buffer_3, _S40, &_S42);
    zstdgpu_FseInfo_0 _S43 = slang_ldg_2((&(srt_0->inFseInfos_0)[zstdgpu_ComputeFseIndexHufW_0(threadId_0, _S38.Blocks_CMP_0)]));
    uint initialBitcnt_0 = (_S43.fseProbCountAndAccuracyLog2_0) >> int(8);
    uint _S44 = zstdgpu_Backward_BitBuffer_V0_Get_0(&buffer_3, initialBitcnt_0);
    uint _S45 = zstdgpu_Backward_BitBuffer_V0_Get_0(&buffer_3, initialBitcnt_0);
    uint _S46 = zstdgpu_ComputeFseDataStartHufW_0(threadId_0, _S38.Blocks_CMP_0);
    uint hufTableOffset_0 = threadId_0 * 256U;
    uint state0_0 = _S44;
    uint state1_0 = _S45;
    uint hufWeightIndex_0 = hufTableOffset_0;
    for(;;)
    {
        uint _S47 = 0U;
        uint offsetState1_0 = _S46 + state1_0;
        uint _S48 = __ldg((&(srt_0->inFseElems_0)[_S46 + state0_0]));
        uint hufWeightIndex_1 = hufWeightIndex_0 + 1U;
        zstdgpu_TypedStoreU8_0(srt_0->inoutDecompressedHuffmanWeights_0, hufWeightIndex_0, zstdgpu_FseElem_Symbol_0(_S48));
        uint bits0_0 = zstdgpu_FseElem_Bitcnt_0(_S48);
        uint nextstate0_0 = zstdgpu_FseElem_NState_0(_S48);
        zstdgpu_Backward_BitBuffer_V0_0 _S49 = buffer_3;
        bool _S50 = zstdgpu_Backward_BitBuffer_V0_CanRefill_0(&_S49, bits0_0);
        if(_S50)
        {
            uint _S51 = zstdgpu_Backward_BitBuffer_V0_Get_0(&buffer_3, bits0_0);
            _S47 = nextstate0_0 + _S51;
        }
        else
        {
            RWStructuredBuffer<uchar> _S52 = srt_0->inoutDecompressedHuffmanWeights_0;
            uint _S53 = hufWeightIndex_1 + 1U;
            uint _S54 = __ldg((&(srt_0->inFseElems_0)[offsetState1_0]));
            zstdgpu_TypedStoreU8_0(_S52, hufWeightIndex_1, zstdgpu_FseElem_Symbol_0(_S54));
            hufWeightIndex_0 = _S53;
            break;
        }
        uint _S55 = 0U;
        uint offsetState0_0 = _S46 + _S47;
        uint _S56 = __ldg((&(srt_0->inFseElems_0)[offsetState1_0]));
        uint hufWeightIndex_2 = hufWeightIndex_1 + 1U;
        zstdgpu_TypedStoreU8_0(srt_0->inoutDecompressedHuffmanWeights_0, hufWeightIndex_1, zstdgpu_FseElem_Symbol_0(_S56));
        uint bits1_0 = zstdgpu_FseElem_Bitcnt_0(_S56);
        uint nextstate1_0 = zstdgpu_FseElem_NState_0(_S56);
        zstdgpu_Backward_BitBuffer_V0_0 _S57 = buffer_3;
        bool _S58 = zstdgpu_Backward_BitBuffer_V0_CanRefill_0(&_S57, bits1_0);
        if(_S58)
        {
            uint _S59 = zstdgpu_Backward_BitBuffer_V0_Get_0(&buffer_3, bits1_0);
            _S55 = nextstate1_0 + _S59;
        }
        else
        {
            RWStructuredBuffer<uchar> _S60 = srt_0->inoutDecompressedHuffmanWeights_0;
            uint _S61 = hufWeightIndex_2 + 1U;
            uint _S62 = __ldg((&(srt_0->inFseElems_0)[offsetState0_0]));
            zstdgpu_TypedStoreU8_0(_S60, hufWeightIndex_2, zstdgpu_FseElem_Symbol_0(_S62));
            hufWeightIndex_0 = _S61;
            break;
        }
        state0_0 = _S47;
        state1_0 = _S55;
        hufWeightIndex_0 = hufWeightIndex_2;
    }
    zstdgpu_TypedStoreU8_0(srt_0->inoutDecompressedHuffmanWeightCount_0, threadId_0, hufWeightIndex_0 - hufTableOffset_0);
    return;
}

extern "C" __global__ void DecompressHuffmanWeights()
{
    uint2  _S63 = uint2 {blockIdx.x, blockIdx.y};
    uint _S64 = threadIdx.x;
    zstdgpu_DecompressHuffmanWeights_SRT_0 srt_1;
    (&srt_1)->inoutDecompressedHuffmanWeights_0 = globalParams_0->ZstdInOutDecompressedHuffmanWeights_0;
    (&srt_1)->inoutDecompressedHuffmanWeightCount_0 = globalParams_0->ZstdInOutDecompressedHuffmanWeightCount_0;
    (&srt_1)->inCounters_0 = globalParams_0->ZstdInCounters_0;
    (&srt_1)->inCompressedData_0 = globalParams_0->ZstdInCompressedData_0;
    (&srt_1)->inHufRefs_0 = globalParams_0->ZstdInHufRefs_0;
    (&srt_1)->inFseInfos_0 = globalParams_0->ZstdInFseInfos_0;
    (&srt_1)->inFseElems_0 = globalParams_0->ZstdInFseElems_0;
    zstdgpu_DecompressHuffmanWeights_Consts_0 _S65 = slang_ldg_3((&(globalParams_0->ZstdConstants_DecompressHuffmanWeights_Buffer_0)[int(0)]));
    (&srt_1)->tgOffset_2 = _S65.tgOffset_0;
    zstdgpu_DecompressHuffmanWeights_Consts_0 _S66 = slang_ldg_3((&(globalParams_0->ZstdConstants_DecompressHuffmanWeights_Buffer_0)[int(0)]));
    (&srt_1)->workItemCount_1 = _S66.workItemCount_0;
    zstdgpu_ShaderEntry_DecompressHuffmanWeights_0(&srt_1, _S64 + zstdgpu_ConvertTo32BitGroupId_0(_S63, _S65.tgOffset_0) * 32U);
    return;
}

