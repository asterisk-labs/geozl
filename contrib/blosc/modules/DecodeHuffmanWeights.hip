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

struct zstdgpu_DecodeHuffmanWeights_Consts_0
{
    uint tgOffset_0;
    uint workItemCount_0;
    uint compressedBufferSizeInBytes_0;
};

struct GlobalParams_0
{
    RWStructuredBuffer<uchar> ZstdInOutDecompressedHuffmanWeights_0;
    RWStructuredBuffer<uchar> ZstdInOutDecompressedHuffmanWeightCount_0;
    StructuredBuffer<zstdgpu_Counters_0> ZstdInCounters_0;
    StructuredBuffer<uint> ZstdInCompressedData_0;
    StructuredBuffer<zstdgpu_OffsetAndSize_0> ZstdInHufRefs_0;
    StructuredBuffer<zstdgpu_DecodeHuffmanWeights_Consts_0> ZstdConstants_DecodeHuffmanWeights_Buffer_0;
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

static __device__ zstdgpu_DecodeHuffmanWeights_Consts_0 slang_ldg_2(zstdgpu_DecodeHuffmanWeights_Consts_0 * ptr_2)
{
    uint _S27 = __ldg(&ptr_2->tgOffset_0);
    uint _S28 = __ldg(&ptr_2->workItemCount_0);
    uint _S29 = __ldg(&ptr_2->compressedBufferSizeInBytes_0);
    zstdgpu_DecodeHuffmanWeights_Consts_0 _S30 = { _S27, _S28, _S29 };
    return _S30;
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
        uint _S31 = bytecnt_0 - skipcnt_0;
        inoutBuffer_1->offset_0 = inoutBuffer_1->offset_0 + (_S31 >> int(2));
        inoutBuffer_1->bitcnt_0 = 0U;
        uint reqbits_0 = (_S31 & 3U) << 3U;
        if(reqbits_0 > 0U)
        {
            uint _S32 = __ldg((&(inoutBuffer_1->buffer_0)[inoutBuffer_1->offset_0]));
            inoutBuffer_1->bitbuf_0 = ulonglong(_S32) >> reqbits_0;
            inoutBuffer_1->offset_0 = inoutBuffer_1->offset_0 + 1U;
            inoutBuffer_1->bitcnt_0 = 32U - reqbits_0;
        }
    }
    return;
}

static __device__ void zstdgpu_Forward_BitBuffer_InitWithSegment_0(zstdgpu_Forward_BitBuffer_0 * outBuffer_1, StructuredBuffer<uint> buffer_2, zstdgpu_OffsetAndSize_0 * segment_0, uint bytesz_2)
{
    uint _S33 = segment_0->offs_0;
    zstdgpu_Forward_BitBuffer_Init_0(outBuffer_1, buffer_2, segment_0->offs_0 + segment_0->size_0, bytesz_2);
    zstdgpu_Forward_BitBuffer_Skip_0(outBuffer_1, _S33);
    return;
}

static __device__ void zstdgpu_Forward_BitBuffer_Refill_0(zstdgpu_Forward_BitBuffer_0 * inoutBuffer_2, uint bitcnt_2)
{
    if((inoutBuffer_2->bitcnt_0) < bitcnt_2)
    {
        uint _S34 = __ldg((&(inoutBuffer_2->buffer_0)[inoutBuffer_2->offset_0]));
        inoutBuffer_2->bitbuf_0 = (inoutBuffer_2->bitbuf_0) | (ulonglong(_S34) << (inoutBuffer_2->bitcnt_0));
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
    zstdgpu_Forward_BitBuffer_0 _S35 = *inoutBitBuffer_0;
    uint _S36 = zstdgpu_Forward_BitBuffer_Top_0(&_S35, bitcnt_4);
    zstdgpu_Forward_BitBuffer_Pop_0(inoutBitBuffer_0, bitcnt_4);
    return _S36;
}

static __device__ void zstdgpu_TypedStoreU8_0(RWStructuredBuffer<uchar> inoutBuffer_3, uint index_0, uint value_0)
{
    *(&(inoutBuffer_3)[index_0]) = uchar(value_0);
    return;
}

struct zstdgpu_DecodeHuffmanWeights_SRT_0
{
    RWStructuredBuffer<uchar> inoutDecompressedHuffmanWeights_0;
    RWStructuredBuffer<uchar> inoutDecompressedHuffmanWeightCount_0;
    StructuredBuffer<zstdgpu_Counters_0> inCounters_0;
    StructuredBuffer<uint> inCompressedData_0;
    StructuredBuffer<zstdgpu_OffsetAndSize_0> inHufRefs_0;
    uint tgOffset_2;
    uint workItemCount_1;
    uint compressedBufferSizeInBytes_1;
};

static __device__ void zstdgpu_ShaderEntry_DecodeHuffmanWeights_0(zstdgpu_DecodeHuffmanWeights_SRT_0 * srt_0, uint threadId_0)
{
    zstdgpu_Counters_0 _S37 = slang_ldg_0((&(srt_0->inCounters_0)[int(0)]));
    if(threadId_0 >= (_S37.HUF_WgtStreams_0))
    {
        return;
    }
    zstdgpu_Counters_0 _S38 = slang_ldg_0((&(srt_0->inCounters_0)[int(0)]));
    uint hufTableIndex_0 = _S38.Blocks_CMP_0 - 1U - threadId_0;
    StructuredBuffer<uint> _S39 = srt_0->inCompressedData_0;
    zstdgpu_OffsetAndSize_0 _S40 = slang_ldg_1((&(srt_0->inHufRefs_0)[hufTableIndex_0]));
    zstdgpu_OffsetAndSize_0 _S41 = _S40;
    zstdgpu_Forward_BitBuffer_0 bitBuffer_0;
    zstdgpu_Forward_BitBuffer_InitWithSegment_0(&bitBuffer_0, _S39, &_S41, srt_0->compressedBufferSizeInBytes_1);
    uint hufTableOffset_0 = hufTableIndex_0 * 256U;
    uint hufTableWeightCount_0 = uint(*(&(srt_0->inoutDecompressedHuffmanWeightCount_0)[hufTableIndex_0]));
    uint j_0 = 0U;
    for(;;)
    {
        if(j_0 < (hufTableWeightCount_0 >> 1U))
        {
        }
        else
        {
            break;
        }
        uint elem10_0 = zstdgpu_Forward_BitBuffer_Get_0(&bitBuffer_0, 8U);
        uint huffmanWeight1_0 = elem10_0 & 15U;
        uint _S42 = hufTableOffset_0 + 2U * j_0;
        zstdgpu_TypedStoreU8_0(srt_0->inoutDecompressedHuffmanWeights_0, _S42, elem10_0 >> 4U);
        zstdgpu_TypedStoreU8_0(srt_0->inoutDecompressedHuffmanWeights_0, _S42 + 1U, huffmanWeight1_0);
        j_0 = j_0 + 1U;
    }
    if(bool(hufTableWeightCount_0 & 1U))
    {
        uint _S43 = zstdgpu_Forward_BitBuffer_Get_0(&bitBuffer_0, 8U);
        zstdgpu_TypedStoreU8_0(srt_0->inoutDecompressedHuffmanWeights_0, hufTableOffset_0 + hufTableWeightCount_0 - 1U, _S43 >> 4U);
    }
    return;
}

extern "C" __global__ void DecodeHuffmanWeights()
{
    uint2  _S44 = uint2 {blockIdx.x, blockIdx.y};
    uint _S45 = threadIdx.x;
    zstdgpu_DecodeHuffmanWeights_SRT_0 srt_1;
    (&srt_1)->inoutDecompressedHuffmanWeights_0 = globalParams_0->ZstdInOutDecompressedHuffmanWeights_0;
    (&srt_1)->inoutDecompressedHuffmanWeightCount_0 = globalParams_0->ZstdInOutDecompressedHuffmanWeightCount_0;
    (&srt_1)->inCounters_0 = globalParams_0->ZstdInCounters_0;
    (&srt_1)->inCompressedData_0 = globalParams_0->ZstdInCompressedData_0;
    (&srt_1)->inHufRefs_0 = globalParams_0->ZstdInHufRefs_0;
    zstdgpu_DecodeHuffmanWeights_Consts_0 _S46 = slang_ldg_2((&(globalParams_0->ZstdConstants_DecodeHuffmanWeights_Buffer_0)[int(0)]));
    (&srt_1)->tgOffset_2 = _S46.tgOffset_0;
    zstdgpu_DecodeHuffmanWeights_Consts_0 _S47 = slang_ldg_2((&(globalParams_0->ZstdConstants_DecodeHuffmanWeights_Buffer_0)[int(0)]));
    (&srt_1)->workItemCount_1 = _S47.workItemCount_0;
    zstdgpu_DecodeHuffmanWeights_Consts_0 _S48 = slang_ldg_2((&(globalParams_0->ZstdConstants_DecodeHuffmanWeights_Buffer_0)[int(0)]));
    (&srt_1)->compressedBufferSizeInBytes_1 = _S48.compressedBufferSizeInBytes_0;
    zstdgpu_ShaderEntry_DecodeHuffmanWeights_0(&srt_1, _S45 + zstdgpu_ConvertTo32BitGroupId_0(_S44, _S46.tgOffset_0) * 32U);
    return;
}

