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

struct zstdgpu_DecompressSequences_Consts_0
{
    uint tgOffset_0;
    uint workItemCount_0;
};

struct GlobalParams_0
{
    RWStructuredBuffer<uint> ZstdInOutDecompressedSequenceLLen_0;
    RWStructuredBuffer<uint> ZstdInOutDecompressedSequenceMLen_0;
    RWStructuredBuffer<uint> ZstdInOutDecompressedSequenceOffs_0;
    RWStructuredBuffer<uint> ZstdInOutBlockSizePrefix_0;
    RWStructuredBuffer<uint> ZstdInOutPerSeqStreamFinalOffset1_0;
    RWStructuredBuffer<uint> ZstdInOutPerSeqStreamFinalOffset2_0;
    RWStructuredBuffer<uint> ZstdInOutPerSeqStreamFinalOffset3_0;
    StructuredBuffer<zstdgpu_Counters_0> ZstdInCounters_0;
    ByteAddressBuffer ZstdInCompressedData_0;
    StructuredBuffer<zstdgpu_OffsetAndSize_0> ZstdInSeqStreamToRef_0;
    StructuredBuffer<uint> ZstdInSeqStreamToLLenFseId_0;
    StructuredBuffer<uint> ZstdInSeqStreamToOffsFseId_0;
    StructuredBuffer<uint> ZstdInSeqStreamToMLenFseId_0;
    StructuredBuffer<uint> ZstdInSeqStreamToBlockId_0;
    StructuredBuffer<zstdgpu_FseInfo_0> ZstdInFseInfos_0;
    StructuredBuffer<uint> ZstdInPerSeqStreamSeqStart_0;
    StructuredBuffer<uint> ZstdInFseElems_0;
    StructuredBuffer<zstdgpu_DecompressSequences_Consts_0> ZstdConstants_DecompressSequences_Buffer_0;
};

extern "C" { __constant__ GlobalParams_0 SLANG_globalParams; }
#define globalParams_0 (&SLANG_globalParams)
__device__ static const FixedArray<uint, 53>  SEQ_MATCH_LENGTH_EXTRA_BITS_AND_BASELINES_0 = { {
    96U, 128U, 160U, 192U, 224U, 256U, 288U, 320U, 352U, 384U, 416U, 448U, 480U, 512U, 544U, 576U, 608U, 640U, 672U, 704U, 736U, 768U, 800U, 832U, 864U, 896U, 928U, 960U, 992U, 1024U, 1056U, 1088U, 1121U, 1185U, 1249U, 1313U, 1378U, 1506U, 1635U, 1891U, 2148U, 2660U, 3173U, 4199U, 8296U, 16489U, 32874U, 65643U, 131180U, 262253U, 524398U, 1048687U, 2097264U
} };
__device__ static const FixedArray<uint, 36>  SEQ_LITERAL_LENGTH_EXTRA_BITS_AND_BASELINES_0 = { {
    0U, 32U, 64U, 96U, 128U, 160U, 192U, 224U, 256U, 288U, 320U, 352U, 384U, 416U, 448U, 480U, 513U, 577U, 641U, 705U, 770U, 898U, 1027U, 1283U, 1540U, 2054U, 4103U, 8200U, 16393U, 32778U, 65547U, 131084U, 262157U, 524302U, 1048591U, 2097168U
} };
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

static __device__ zstdgpu_DecompressSequences_Consts_0 slang_ldg_3(zstdgpu_DecompressSequences_Consts_0 * ptr_3)
{
    uint _S29 = __ldg(&ptr_3->tgOffset_0);
    uint _S30 = __ldg(&ptr_3->workItemCount_0);
    zstdgpu_DecompressSequences_Consts_0 _S31 = { _S29, _S30 };
    return _S31;
}

static __device__ uint zstdgpu_ConvertTo32BitGroupId_0(uint2  groupId_0, uint tgOffset_1)
{
    return tgOffset_1 + (((groupId_0.y) << 15U) + groupId_0.x);
}

struct zstdgpu_SeqStreamInfo_0
{
    zstdgpu_OffsetAndSize_0 src_0;
    uint fseLLen_0;
    uint fseOffs_0;
    uint fseMLen_0;
    uint blockId_0;
};

struct zstdgpu_DecompressSequences_SRT_0
{
    RWStructuredBuffer<uint> inoutDecompressedSequenceLLen_0;
    RWStructuredBuffer<uint> inoutDecompressedSequenceMLen_0;
    RWStructuredBuffer<uint> inoutDecompressedSequenceOffs_0;
    RWStructuredBuffer<uint> inoutBlockSizePrefix_0;
    RWStructuredBuffer<uint> inoutPerSeqStreamFinalOffset1_0;
    RWStructuredBuffer<uint> inoutPerSeqStreamFinalOffset2_0;
    RWStructuredBuffer<uint> inoutPerSeqStreamFinalOffset3_0;
    StructuredBuffer<zstdgpu_Counters_0> inCounters_0;
    ByteAddressBuffer inCompressedData_0;
    StructuredBuffer<zstdgpu_OffsetAndSize_0> inSeqStreamToRef_0;
    StructuredBuffer<uint> inSeqStreamToLLenFseId_0;
    StructuredBuffer<uint> inSeqStreamToOffsFseId_0;
    StructuredBuffer<uint> inSeqStreamToMLenFseId_0;
    StructuredBuffer<uint> inSeqStreamToBlockId_0;
    StructuredBuffer<zstdgpu_FseInfo_0> inFseInfos_0;
    StructuredBuffer<uint> inPerSeqStreamSeqStart_0;
    StructuredBuffer<uint> inFseElems_0;
    uint tgOffset_2;
    uint workItemCount_1;
};

static __device__ zstdgpu_SeqStreamInfo_0 zstdgpu_LoadSeqStreamInfo_0(zstdgpu_DecompressSequences_SRT_0 * srt_0, uint seqStreamIdx_0)
{
    zstdgpu_SeqStreamInfo_0 info_0;
    zstdgpu_OffsetAndSize_0 _S32 = slang_ldg_1((&(srt_0->inSeqStreamToRef_0)[seqStreamIdx_0]));
    (&info_0)->src_0 = _S32;
    uint _S33 = __ldg((&(srt_0->inSeqStreamToLLenFseId_0)[seqStreamIdx_0]));
    (&info_0)->fseLLen_0 = _S33;
    uint _S34 = __ldg((&(srt_0->inSeqStreamToOffsFseId_0)[seqStreamIdx_0]));
    (&info_0)->fseOffs_0 = _S34;
    uint _S35 = __ldg((&(srt_0->inSeqStreamToMLenFseId_0)[seqStreamIdx_0]));
    (&info_0)->fseMLen_0 = _S35;
    uint _S36 = __ldg((&(srt_0->inSeqStreamToBlockId_0)[seqStreamIdx_0]));
    (&info_0)->blockId_0 = _S36;
    return info_0;
}

static __device__ uint zstdgpu_EncodeSeqRepeatOffset_0(uint x_0)
{
    return (x_0 << 27U) | 671088639U;
}

static __device__ void zstdgpu_SequenceOffsets_Init_0(uint * offset1_0, uint * offset2_0, uint * offset3_0)
{
    *offset1_0 = zstdgpu_EncodeSeqRepeatOffset_0(1U);
    *offset2_0 = zstdgpu_EncodeSeqRepeatOffset_0(2U);
    *offset3_0 = zstdgpu_EncodeSeqRepeatOffset_0(3U);
    return;
}

static __device__ uint zstdgpu_ComputeFseIndexLLen_0(uint indexLLen_0, uint cmpBlockCount_0)
{
    return 256U + cmpBlockCount_0 + indexLLen_0;
}

static __device__ uint zstdgpu_ComputeFseDataStartLLen_0(uint indexLLen_1, uint cmpBlockCount_1)
{
    return 256U + cmpBlockCount_1 * 128U + indexLLen_1 * 512U;
}

static __device__ uint zstdgpu_ComputeFseDataStartFromFseIndexLLen_0(uint fseIndex_0, uint cmpBlockCount_2)
{
    uint _S37;
    if(fseIndex_0 < 256U)
    {
        _S37 = fseIndex_0;
    }
    else
    {
        _S37 = zstdgpu_ComputeFseDataStartLLen_0(fseIndex_0 - zstdgpu_ComputeFseIndexLLen_0(0U, cmpBlockCount_2), cmpBlockCount_2);
    }
    return _S37;
}

static __device__ uint zstdgpu_ComputeFseIndexOffs_0(uint indexOffs_0, uint cmpBlockCount_3)
{
    return 256U + (2U * cmpBlockCount_3 + 1U) + indexOffs_0;
}

static __device__ uint zstdgpu_ComputeFseDataStartOffs_0(uint indexOffs_1, uint cmpBlockCount_4)
{
    return 768U + cmpBlockCount_4 * 640U + indexOffs_1 * 256U;
}

static __device__ uint zstdgpu_ComputeFseDataStartFromFseIndexOffs_0(uint fseIndex_1, uint cmpBlockCount_5)
{
    uint _S38;
    if(fseIndex_1 < 256U)
    {
        _S38 = fseIndex_1;
    }
    else
    {
        _S38 = zstdgpu_ComputeFseDataStartOffs_0(fseIndex_1 - zstdgpu_ComputeFseIndexOffs_0(0U, cmpBlockCount_5), cmpBlockCount_5);
    }
    return _S38;
}

static __device__ uint zstdgpu_ComputeFseIndexMLen_0(uint indexMLen_0, uint cmpBlockCount_6)
{
    return 256U + (3U * cmpBlockCount_6 + 2U) + indexMLen_0;
}

static __device__ uint zstdgpu_ComputeFseDataStartMLen_0(uint indexMLen_1, uint cmpBlockCount_7)
{
    return 1024U + cmpBlockCount_7 * 896U + indexMLen_1 * 512U;
}

static __device__ uint zstdgpu_ComputeFseDataStartFromFseIndexMLen_0(uint fseIndex_2, uint cmpBlockCount_8)
{
    uint _S39;
    if(fseIndex_2 < 256U)
    {
        _S39 = fseIndex_2;
    }
    else
    {
        _S39 = zstdgpu_ComputeFseDataStartMLen_0(fseIndex_2 - zstdgpu_ComputeFseIndexMLen_0(0U, cmpBlockCount_8), cmpBlockCount_8);
    }
    return _S39;
}

static __device__ zstdgpu_OffsetAndSize_0 zstdgpu_GetSequenceStartAndCount_0(zstdgpu_DecompressSequences_SRT_0 * srt_1, uint seqStreamIdx_1, uint seqStreamCnt_0)
{
    zstdgpu_OffsetAndSize_0 ref_0;
    uint _S40 = __ldg((&(srt_1->inPerSeqStreamSeqStart_0)[seqStreamIdx_1]));
    (&ref_0)->offs_0 = _S40;
    uint _S41 = seqStreamIdx_1 + 1U;
    if(_S41 == seqStreamCnt_0)
    {
        zstdgpu_Counters_0 _S42 = slang_ldg_0((&(srt_1->inCounters_0)[int(0)]));
        (&ref_0)->size_0 = _S42.Seq_Streams_DecodedItems_0;
    }
    else
    {
        uint _S43 = __ldg((&(srt_1->inPerSeqStreamSeqStart_0)[_S41]));
        (&ref_0)->size_0 = _S43;
    }
    (&ref_0)->size_0 = (&ref_0)->size_0 - (&ref_0)->offs_0;
    return ref_0;
}

static __device__ uint zstdgpu_ByteOffsetLoadU32_0(ByteAddressBuffer buffer_0, uint offset_0)
{
    uint _S44 = (buffer_0).Load<uint >(uint(int(offset_0)));
    return _S44;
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
    bool _S45 = baseByteOffset_1 == lastByteOffset_1;
    uint lobitcnt_0;
    if(_S45)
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
    outBuffer_0->hadlastrefill_0 = _S45;
    outBuffer_0->overrun_0 = false;
    return;
}

static __device__ void zstdgpu_Backward_BitBuffer_V0_Refill_0(zstdgpu_Backward_BitBuffer_V0_0 * inoutBuffer_0, uint bitcnt_3)
{
    bool _S46;
    if((inoutBuffer_0->bitcnt_0) < bitcnt_3)
    {
        _S46 = !inoutBuffer_0->hadlastrefill_0;
    }
    else
    {
        _S46 = false;
    }
    if(_S46)
    {
        uint _S47 = inoutBuffer_0->lastByteOffset_0 - 4U;
        inoutBuffer_0->lastByteOffset_0 = _S47;
        uint lobitcnt_1;
        if(_S47 > (inoutBuffer_0->baseByteOffset_0))
        {
            lobitcnt_1 = 0U;
        }
        else
        {
            lobitcnt_1 = inoutBuffer_0->bitcntLast_0;
        }
        uint hibitcnt_0 = 32U - lobitcnt_1;
        inoutBuffer_0->bitbuf_0 = ((inoutBuffer_0->bitbuf_0) << hibitcnt_0) | ulonglong((zstdgpu_ByteOffsetLoadU32_0(inoutBuffer_0->buffer_1, _S47)) >> lobitcnt_1);
        inoutBuffer_0->bitcnt_0 = inoutBuffer_0->bitcnt_0 + hibitcnt_0;
        inoutBuffer_0->hadlastrefill_0 = !(_S47 > (inoutBuffer_0->baseByteOffset_0));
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

static __device__ uint zstdgpu_Backward_BitBuffer_V0_GetNoRefill_0(zstdgpu_Backward_BitBuffer_V0_0 * inoutBitBuffer_0, uint bitcnt_6)
{
    zstdgpu_Backward_BitBuffer_V0_0 _S48 = *inoutBitBuffer_0;
    uint _S49 = zstdgpu_Backward_BitBuffer_V0_Top_0(&_S48, bitcnt_6);
    zstdgpu_Backward_BitBuffer_V0_Pop_0(inoutBitBuffer_0, bitcnt_6);
    return _S49;
}

static __device__ uint zstdgpu_FseElem_Symbol_0(uint packed_0)
{
    return packed_0 & 255U;
}

static __device__ uint zstdgpu_MinU32_0(uint a_0, uint b_0)
{
    return (U32_min((a_0), (b_0)));
}

static __device__ uint zstdgpu_Backward_BitBuffer_V0_Get_0(zstdgpu_Backward_BitBuffer_V0_0 * inoutBitBuffer_1, uint bitcnt_7)
{
    zstdgpu_Backward_BitBuffer_V0_Refill_0(inoutBitBuffer_1, bitcnt_7);
    zstdgpu_Backward_BitBuffer_V0_0 _S50 = *inoutBitBuffer_1;
    uint _S51 = zstdgpu_Backward_BitBuffer_V0_Top_0(&_S50, bitcnt_7);
    zstdgpu_Backward_BitBuffer_V0_Pop_0(inoutBitBuffer_1, bitcnt_7);
    return _S51;
}

static __device__ void zstdgpu_ReadSeqBitsAndDecompress_0(zstdgpu_Backward_BitBuffer_V0_0 * bitBuffer_0, uint symbolLLen_0, uint symbolOffs_0, uint symbolMLen_0, uint * outLLen_0, uint * outOffs_0, uint * outMLen_0, bool skipOffsRefill_0)
{
    uint symbolOffs_Clamped_0 = zstdgpu_MinU32_0(symbolOffs_0, 28U);
    uint bitcntLLen_0 = (SEQ_LITERAL_LENGTH_EXTRA_BITS_AND_BASELINES_0[symbolLLen_0]) & 31U;
    uint bitcntMLen_0 = (SEQ_MATCH_LENGTH_EXTRA_BITS_AND_BASELINES_0[symbolMLen_0]) & 31U;
    uint bitsOffs_0;
    if(skipOffsRefill_0)
    {
        uint _S52 = zstdgpu_Backward_BitBuffer_V0_GetNoRefill_0(bitBuffer_0, symbolOffs_Clamped_0);
        bitsOffs_0 = _S52;
    }
    else
    {
        uint _S53 = zstdgpu_Backward_BitBuffer_V0_Get_0(bitBuffer_0, symbolOffs_Clamped_0);
        bitsOffs_0 = _S53;
    }
    uint bitsMLenLLen_0 = zstdgpu_Backward_BitBuffer_V0_Get_0(bitBuffer_0, bitcntMLen_0 + bitcntLLen_0);
    uint bitsLLen_0 = bitsMLenLLen_0 & ((1U << bitcntLLen_0) - 1U);
    uint bitsMLen_0 = bitsMLenLLen_0 >> bitcntLLen_0;
    *outOffs_0 = (1U << symbolOffs_Clamped_0) + bitsOffs_0;
    *outMLen_0 = ((SEQ_MATCH_LENGTH_EXTRA_BITS_AND_BASELINES_0[symbolMLen_0]) >> int(5)) + bitsMLen_0;
    *outLLen_0 = ((SEQ_LITERAL_LENGTH_EXTRA_BITS_AND_BASELINES_0[symbolLLen_0]) >> int(5)) + bitsLLen_0;
    return;
}

static __device__ uint zstdgpu_SubtractByteFromSeqOffset_0(uint x_1)
{
    return x_1 - 1U;
}

static __device__ uint zstdgpu_UpdatePreviousAndRecomputeIncoming_0(uint * offset1_1, uint * offset2_1, uint * offset3_1, uint offset_1, uint llen_0)
{
    bool isRep_0 = offset_1 <= 3U;
    bool _S54;
    if(isRep_0)
    {
        _S54 = llen_0 == 0U;
    }
    else
    {
        _S54 = false;
    }
    uint repOffset_0;
    if(_S54)
    {
        repOffset_0 = 1U;
    }
    else
    {
        repOffset_0 = 0U;
    }
    uint offsetAdj_0 = offset_1 + repOffset_0;
    if(offsetAdj_0 < 3U)
    {
        if(offsetAdj_0 < 2U)
        {
            repOffset_0 = *offset1_1;
        }
        else
        {
            repOffset_0 = *offset2_1;
        }
    }
    else
    {
        if(offsetAdj_0 < 4U)
        {
            repOffset_0 = *offset3_1;
        }
        else
        {
            repOffset_0 = zstdgpu_SubtractByteFromSeqOffset_0(*offset1_1);
        }
    }
    uint encodedOffset_0;
    if(isRep_0)
    {
        encodedOffset_0 = repOffset_0;
    }
    else
    {
        encodedOffset_0 = offset_1;
    }
    if(offsetAdj_0 >= 3U)
    {
        repOffset_0 = *offset2_1;
    }
    else
    {
        repOffset_0 = *offset3_1;
    }
    *offset3_1 = repOffset_0;
    if(offsetAdj_0 >= 2U)
    {
        repOffset_0 = *offset1_1;
    }
    else
    {
        repOffset_0 = *offset2_1;
    }
    *offset2_1 = repOffset_0;
    *offset1_1 = encodedOffset_0;
    return encodedOffset_0;
}

static __device__ uint zs_AddLength_0(uint total_0, uint length_0)
{
    return zstdgpu_MinU32_0(total_0 + length_0, 1048576U);
}

static __device__ uint zstdgpu_FseElem_Bitcnt_0(uint packed_1)
{
    return (packed_1 >> int(8)) & 255U;
}

static __device__ uint zstdgpu_FseElem_NState_0(uint packed_2)
{
    return packed_2 >> int(16);
}

static __device__ void zstdgpu_ReadExtraBitsAndUpdateState_0(zstdgpu_Backward_BitBuffer_V0_0 * bitBuffer_1, uint fseElemLLen_0, uint fseElemOffs_0, uint fseElemMLen_0, uint * stateLLen_0, uint * stateOffs_0, uint * stateMLen_0)
{
    uint restbitcntMLen_0 = zstdgpu_FseElem_Bitcnt_0(fseElemMLen_0);
    uint restbitcntOffs_0 = zstdgpu_FseElem_Bitcnt_0(fseElemOffs_0);
    uint packedBits_0 = zstdgpu_Backward_BitBuffer_V0_Get_0(bitBuffer_1, zstdgpu_FseElem_Bitcnt_0(fseElemLLen_0) + restbitcntMLen_0 + restbitcntOffs_0);
    uint restOffs_0 = packedBits_0 & ((1U << restbitcntOffs_0) - 1U);
    uint packedBits_1 = packedBits_0 >> restbitcntOffs_0;
    uint restMLen_0 = packedBits_1 & ((1U << restbitcntMLen_0) - 1U);
    *stateLLen_0 = zstdgpu_FseElem_NState_0(fseElemLLen_0) + (packedBits_1 >> restbitcntMLen_0);
    *stateMLen_0 = zstdgpu_FseElem_NState_0(fseElemMLen_0) + restMLen_0;
    *stateOffs_0 = zstdgpu_FseElem_NState_0(fseElemOffs_0) + restOffs_0;
    return;
}

static __device__ bool zs_Refused_0(uint sizeOrStatus_0)
{
    return (sizeOrStatus_0 >> 31U) != 0U;
}

static __device__ uint zs_SizeOfBlock_0(uint literalSize_0, uint totalLLen_0, uint totalMLen_0, bool ended_0)
{
    if(zs_Refused_0(literalSize_0))
    {
        return literalSize_0;
    }
    bool _S55;
    if(!ended_0)
    {
        _S55 = true;
    }
    else
    {
        _S55 = totalLLen_0 > literalSize_0;
    }
    if(_S55)
    {
        _S55 = true;
    }
    else
    {
        _S55 = (literalSize_0 + totalMLen_0) > 131072U;
    }
    if(_S55)
    {
        return 2692349977U;
    }
    return literalSize_0 + totalMLen_0;
}

static __device__ void zstdgpu_ShaderEntry_DecompressSequences_SingleStream_0(zstdgpu_DecompressSequences_SRT_0 * srt_2, uint groupId_1, uint threadId_0, uint tgSize_0)
{
    uint _S56;
    uint _S57;
    zstdgpu_Counters_0 _S58 = slang_ldg_0((&(srt_2->inCounters_0)[int(0)]));
    zstdgpu_Counters_0 _S59 = slang_ldg_0((&(srt_2->inCounters_0)[int(0)]));
    if(groupId_1 >= (_S58.Seq_Streams_0))
    {
        return;
    }
    zstdgpu_SeqStreamInfo_0 seqRef_0 = zstdgpu_LoadSeqStreamInfo_0(srt_2, groupId_1);
    uint literalSize_1 = *(&(srt_2->inoutBlockSizePrefix_0)[seqRef_0.blockId_0]);
    uint offset1_2;
    uint offset2_2;
    uint offset3_2;
    zstdgpu_SequenceOffsets_Init_0(&offset1_2, &offset2_2, &offset3_2);
    uint startLLen_0 = zstdgpu_ComputeFseDataStartFromFseIndexLLen_0(seqRef_0.fseLLen_0, _S59.Blocks_CMP_0);
    uint startOffs_0 = zstdgpu_ComputeFseDataStartFromFseIndexOffs_0(seqRef_0.fseOffs_0, _S59.Blocks_CMP_0);
    uint startMLen_0 = zstdgpu_ComputeFseDataStartFromFseIndexMLen_0(seqRef_0.fseMLen_0, _S59.Blocks_CMP_0);
    zstdgpu_OffsetAndSize_0 dst_0 = zstdgpu_GetSequenceStartAndCount_0(srt_2, groupId_1, _S58.Seq_Streams_0);
    if(threadId_0 != 0U)
    {
        return;
    }
    zstdgpu_OffsetAndSize_0 _S60 = seqRef_0.src_0;
    zstdgpu_Backward_BitBuffer_V0_0 bitBuffer_2;
    zstdgpu_Backward_BitBuffer_V0_InitWithSegment_0(&bitBuffer_2, srt_2->inCompressedData_0, &_S60);
    zstdgpu_FseInfo_0 _S61 = slang_ldg_2((&(srt_2->inFseInfos_0)[seqRef_0.fseLLen_0]));
    uint initBitcntLLen_0 = (_S61.fseProbCountAndAccuracyLog2_0) >> int(8);
    zstdgpu_FseInfo_0 _S62 = slang_ldg_2((&(srt_2->inFseInfos_0)[seqRef_0.fseOffs_0]));
    uint initBitcntOffs_0 = (_S62.fseProbCountAndAccuracyLog2_0) >> int(8);
    zstdgpu_FseInfo_0 _S63 = slang_ldg_2((&(srt_2->inFseInfos_0)[seqRef_0.fseMLen_0]));
    uint initBitcntMLen_0 = (_S63.fseProbCountAndAccuracyLog2_0) >> int(8);
    zstdgpu_Backward_BitBuffer_V0_Refill_0(&bitBuffer_2, initBitcntLLen_0 + initBitcntOffs_0 + initBitcntMLen_0);
    uint _S64 = zstdgpu_Backward_BitBuffer_V0_GetNoRefill_0(&bitBuffer_2, initBitcntLLen_0);
    uint stateLLen_1 = _S64;
    uint _S65 = zstdgpu_Backward_BitBuffer_V0_GetNoRefill_0(&bitBuffer_2, initBitcntOffs_0);
    uint stateOffs_1 = _S65;
    uint _S66 = zstdgpu_Backward_BitBuffer_V0_GetNoRefill_0(&bitBuffer_2, initBitcntMLen_0);
    uint stateMLen_1 = _S66;
    uint _S67 = dst_0.offs_0 + dst_0.size_0;
    uint _S68 = __ldg((&(srt_2->inFseElems_0)[startLLen_0 + _S64]));
    uint _S69 = __ldg((&(srt_2->inFseElems_0)[startOffs_0 + _S65]));
    uint _S70 = __ldg((&(srt_2->inFseElems_0)[startMLen_0 + _S66]));
    uint packedFseElemLLen_0 = _S68;
    uint packedFseElemOffs_0 = _S69;
    uint packedFseElemMLen_0 = _S70;
    uint totalMLen_1 = 0U;
    uint totalLLen_1 = 0U;
    uint i_0 = dst_0.offs_0;
    for(;;)
    {
        uint llen_1 = 0U;
        uint offs_1 = 0U;
        uint mlen_0 = 0U;
        zstdgpu_ReadSeqBitsAndDecompress_0(&bitBuffer_2, zstdgpu_FseElem_Symbol_0(packedFseElemLLen_0), zstdgpu_FseElem_Symbol_0(packedFseElemOffs_0), zstdgpu_FseElem_Symbol_0(packedFseElemMLen_0), &llen_1, &offs_1, &mlen_0, false);
        uint _S71 = zstdgpu_UpdatePreviousAndRecomputeIncoming_0(&offset1_2, &offset2_2, &offset3_2, offs_1, llen_1);
        offs_1 = _S71;
        uint totalMLen_2 = zs_AddLength_0(totalMLen_1, mlen_0);
        _S56 = totalMLen_2;
        uint totalLLen_2 = zs_AddLength_0(totalLLen_1, llen_1);
        _S57 = totalLLen_2;
        uint _S72 = i_0 + 1U;
        bool isLastSeq_0 = _S72 == _S67;
        if(!isLastSeq_0)
        {
            zstdgpu_ReadExtraBitsAndUpdateState_0(&bitBuffer_2, packedFseElemLLen_0, packedFseElemOffs_0, packedFseElemMLen_0, &stateLLen_1, &stateOffs_1, &stateMLen_1);
            uint _S73 = __ldg((&(srt_2->inFseElems_0)[startLLen_0 + stateLLen_1]));
            uint _S74 = __ldg((&(srt_2->inFseElems_0)[startOffs_0 + stateOffs_1]));
            uint _S75 = __ldg((&(srt_2->inFseElems_0)[startMLen_0 + stateMLen_1]));
            packedFseElemLLen_0 = _S73;
            packedFseElemOffs_0 = _S74;
            packedFseElemMLen_0 = _S75;
        }
        *(&(srt_2->inoutDecompressedSequenceLLen_0)[i_0]) = llen_1;
        *(&(srt_2->inoutDecompressedSequenceMLen_0)[i_0]) = mlen_0;
        *(&(srt_2->inoutDecompressedSequenceOffs_0)[i_0]) = offs_1;
        if(isLastSeq_0)
        {
            break;
        }
        totalMLen_1 = totalMLen_2;
        totalLLen_1 = totalLLen_2;
        i_0 = _S72;
    }
    bool ended_1;
    if((&bitBuffer_2)->hadlastrefill_0)
    {
        ended_1 = ((&bitBuffer_2)->bitcnt_0) == 0U;
    }
    else
    {
        ended_1 = false;
    }
    if(ended_1)
    {
        ended_1 = !(&bitBuffer_2)->overrun_0;
    }
    else
    {
        ended_1 = false;
    }
    *(&(srt_2->inoutBlockSizePrefix_0)[seqRef_0.blockId_0]) = zs_SizeOfBlock_0(literalSize_1, _S57, _S56, ended_1);
    *(&(srt_2->inoutPerSeqStreamFinalOffset1_0)[groupId_1]) = offset1_2;
    *(&(srt_2->inoutPerSeqStreamFinalOffset2_0)[groupId_1]) = offset2_2;
    *(&(srt_2->inoutPerSeqStreamFinalOffset3_0)[groupId_1]) = offset3_2;
    return;
}

extern "C" __global__ void DecompressSequences_SingleStream_ScalarFseLoad32()
{
    uint2  _S76 = uint2 {blockIdx.x, blockIdx.y};
    uint _S77 = threadIdx.x;
    zstdgpu_DecompressSequences_SRT_0 srt_3;
    (&srt_3)->inoutDecompressedSequenceLLen_0 = globalParams_0->ZstdInOutDecompressedSequenceLLen_0;
    (&srt_3)->inoutDecompressedSequenceMLen_0 = globalParams_0->ZstdInOutDecompressedSequenceMLen_0;
    (&srt_3)->inoutDecompressedSequenceOffs_0 = globalParams_0->ZstdInOutDecompressedSequenceOffs_0;
    (&srt_3)->inoutBlockSizePrefix_0 = globalParams_0->ZstdInOutBlockSizePrefix_0;
    (&srt_3)->inoutPerSeqStreamFinalOffset1_0 = globalParams_0->ZstdInOutPerSeqStreamFinalOffset1_0;
    (&srt_3)->inoutPerSeqStreamFinalOffset2_0 = globalParams_0->ZstdInOutPerSeqStreamFinalOffset2_0;
    (&srt_3)->inoutPerSeqStreamFinalOffset3_0 = globalParams_0->ZstdInOutPerSeqStreamFinalOffset3_0;
    (&srt_3)->inCounters_0 = globalParams_0->ZstdInCounters_0;
    (&srt_3)->inCompressedData_0 = globalParams_0->ZstdInCompressedData_0;
    (&srt_3)->inSeqStreamToRef_0 = globalParams_0->ZstdInSeqStreamToRef_0;
    (&srt_3)->inSeqStreamToLLenFseId_0 = globalParams_0->ZstdInSeqStreamToLLenFseId_0;
    (&srt_3)->inSeqStreamToOffsFseId_0 = globalParams_0->ZstdInSeqStreamToOffsFseId_0;
    (&srt_3)->inSeqStreamToMLenFseId_0 = globalParams_0->ZstdInSeqStreamToMLenFseId_0;
    (&srt_3)->inSeqStreamToBlockId_0 = globalParams_0->ZstdInSeqStreamToBlockId_0;
    (&srt_3)->inFseInfos_0 = globalParams_0->ZstdInFseInfos_0;
    (&srt_3)->inPerSeqStreamSeqStart_0 = globalParams_0->ZstdInPerSeqStreamSeqStart_0;
    (&srt_3)->inFseElems_0 = globalParams_0->ZstdInFseElems_0;
    zstdgpu_DecompressSequences_Consts_0 _S78 = slang_ldg_3((&(globalParams_0->ZstdConstants_DecompressSequences_Buffer_0)[int(0)]));
    (&srt_3)->tgOffset_2 = _S78.tgOffset_0;
    zstdgpu_DecompressSequences_Consts_0 _S79 = slang_ldg_3((&(globalParams_0->ZstdConstants_DecompressSequences_Buffer_0)[int(0)]));
    (&srt_3)->workItemCount_1 = _S79.workItemCount_0;
    zstdgpu_ShaderEntry_DecompressSequences_SingleStream_0(&srt_3, zstdgpu_ConvertTo32BitGroupId_0(_S76, _S78.tgOffset_0), _S77, 32U);
    return;
}

