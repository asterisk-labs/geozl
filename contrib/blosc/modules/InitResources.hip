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

struct zstdgpu_InitResources_Consts_0
{
    uint initResourcesStage_0;
};

struct GlobalParams_0
{
    StructuredBuffer<short> ZstdInFseProbsDefault_0;
    RWStructuredBuffer<short> ZstdInOutFseProbs_0;
    RWStructuredBuffer<zstdgpu_FseInfo_0> ZstdInOutFseInfos_0;
    RWStructuredBuffer<uint> ZstdInOutFseElems_0;
    RWStructuredBuffer<zstdgpu_Counters_0> ZstdInOutCounters_0;
    StructuredBuffer<zstdgpu_InitResources_Consts_0> ZstdConstants_InitResources_Buffer_0;
};

extern "C" { __constant__ GlobalParams_0 SLANG_globalParams; }
#define globalParams_0 (&SLANG_globalParams)
static __device__ zstdgpu_InitResources_Consts_0 slang_ldg_0(zstdgpu_InitResources_Consts_0 * ptr_0)
{
    uint _S1 = __ldg(&ptr_0->initResourcesStage_0);
    zstdgpu_InitResources_Consts_0 _S2 = { _S1 };
    return _S2;
}

static __device__ uint zstdgpu_ComputeFseIndexLLen_0(uint indexLLen_0, uint cmpBlockCount_0)
{
    return 256U + cmpBlockCount_0 + indexLLen_0;
}

static __device__ zstdgpu_FseInfo_0 zstdgpu_CreateFseInfo_0(uint symbolCount_0, uint accuracyLog2_0)
{
    zstdgpu_FseInfo_0 info_0;
    (&info_0)->fseProbCountAndAccuracyLog2_0 = symbolCount_0 | (accuracyLog2_0 << int(8));
    return info_0;
}

static __device__ uint zstdgpu_ComputeFseIndexOffs_0(uint indexOffs_0, uint cmpBlockCount_1)
{
    return 256U + (2U * cmpBlockCount_1 + 1U) + indexOffs_0;
}

static __device__ uint zstdgpu_ComputeFseIndexMLen_0(uint indexMLen_0, uint cmpBlockCount_2)
{
    return 256U + (3U * cmpBlockCount_2 + 2U) + indexMLen_0;
}

static __device__ uint zstdgpu_PackFseElem_0(uint symbol_0, uint bitcnt_0, uint nstate_0)
{
    return ((nstate_0 << int(16)) | (bitcnt_0 << int(8))) | symbol_0;
}

struct zstdgpu_InitResources_SRT_0
{
    StructuredBuffer<short> inFseProbsDefault_0;
    RWStructuredBuffer<short> inoutFseProbs_0;
    RWStructuredBuffer<zstdgpu_FseInfo_0> inoutFseInfos_0;
    RWStructuredBuffer<uint> inoutFseElems_0;
    RWStructuredBuffer<zstdgpu_Counters_0> inoutCounters_0;
    uint initResourcesStage_1;
};

static __device__ void zstdgpu_ShaderEntry_InitResources_0(zstdgpu_InitResources_SRT_0 * srt_0, uint threadId_0)
{
    if((srt_0->initResourcesStage_1) == 0U)
    {
        if(threadId_0 == 0U)
        {
            (&(srt_0->inoutCounters_0)[int(0)])->FseHufW_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->FseLLen_0 = 1U;
            (&(srt_0->inoutCounters_0)[int(0)])->FseOffs_0 = 1U;
            (&(srt_0->inoutCounters_0)[int(0)])->FseMLen_0 = 1U;
            (&(srt_0->inoutCounters_0)[int(0)])->DecompressLiteralsGroups_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->HUF_WgtStreams_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->Seq_Streams_DecodedItems_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->HUF_Streams_DecodedBytes_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->Seq_Streams_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->HUF_Streams_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->HufLit_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->RAW_Streams_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->RLE_Streams_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->Blocks_RAW_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->Blocks_RLE_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->Blocks_CMP_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->BlocksBytes_RAW_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->BlocksBytes_RLE_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->Frames_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->Frames_UncompressedByteSize_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->Frames_AcceptedUncompressedByteSize_0 = 0U;
            (&(srt_0->inoutCounters_0)[int(0)])->Frames_RequestTooLarge_0 = 0U;
        }
        return;
    }
    uint cmpBlockCnt_0 = (&(srt_0->inoutCounters_0)[int(0)])->Blocks_CMP_0;
    uint i_0 = threadId_0;
    for(;;)
    {
        if((i_0 - threadId_0) < 1U)
        {
        }
        else
        {
            break;
        }
        if(i_0 < 1U)
        {
            *(&(srt_0->inoutFseInfos_0)[zstdgpu_ComputeFseIndexLLen_0(0U, cmpBlockCnt_0)]) = zstdgpu_CreateFseInfo_0(36U, 6U);
            *(&(srt_0->inoutFseInfos_0)[zstdgpu_ComputeFseIndexOffs_0(0U, cmpBlockCnt_0)]) = zstdgpu_CreateFseInfo_0(29U, 5U);
            *(&(srt_0->inoutFseInfos_0)[zstdgpu_ComputeFseIndexMLen_0(0U, cmpBlockCnt_0)]) = zstdgpu_CreateFseInfo_0(53U, 6U);
        }
        i_0 = i_0 + 32U;
    }
    i_0 = threadId_0;
    for(;;)
    {
        if((i_0 - threadId_0) < 256U)
        {
        }
        else
        {
            break;
        }
        if(i_0 < 256U)
        {
            *(&(srt_0->inoutFseElems_0)[i_0]) = zstdgpu_PackFseElem_0(i_0, 0U, 0U);
            zstdgpu_FseInfo_0 rleInfo_0;
            (&rleInfo_0)->fseProbCountAndAccuracyLog2_0 = 0U;
            *(&(srt_0->inoutFseInfos_0)[i_0]) = rleInfo_0;
        }
        i_0 = i_0 + 32U;
    }
    uint dstStart_0 = cmpBlockCnt_0 * 64U;
    uint dstTableStride_0 = dstStart_0 + 64U;
    i_0 = threadId_0;
    for(;;)
    {
        if((i_0 - threadId_0) < 36U)
        {
        }
        else
        {
            break;
        }
        if(i_0 < 36U)
        {
            short * _S3 = (&(srt_0->inoutFseProbs_0)[dstStart_0 + i_0]);
            short _S4 = __ldg((&(srt_0->inFseProbsDefault_0)[i_0]));
            *_S3 = _S4;
        }
        i_0 = i_0 + 32U;
    }
    uint dstStart_1 = dstStart_0 + dstTableStride_0;
    i_0 = threadId_0;
    for(;;)
    {
        if((i_0 - threadId_0) < 29U)
        {
        }
        else
        {
            break;
        }
        if(i_0 < 29U)
        {
            short * _S5 = (&(srt_0->inoutFseProbs_0)[dstStart_1 + i_0]);
            short _S6 = __ldg((&(srt_0->inFseProbsDefault_0)[36U + i_0]));
            *_S5 = _S6;
        }
        i_0 = i_0 + 32U;
    }
    uint dstStart_2 = dstStart_1 + dstTableStride_0;
    i_0 = threadId_0;
    for(;;)
    {
        if((i_0 - threadId_0) < 53U)
        {
        }
        else
        {
            break;
        }
        if(i_0 < 53U)
        {
            short * _S7 = (&(srt_0->inoutFseProbs_0)[dstStart_2 + i_0]);
            short _S8 = __ldg((&(srt_0->inFseProbsDefault_0)[65U + i_0]));
            *_S7 = _S8;
        }
        i_0 = i_0 + 32U;
    }
    return;
}

extern "C" __global__ void InitResources()
{
    uint _S9 = geozl_thread_id().x;
    zstdgpu_InitResources_SRT_0 srt_1;
    (&srt_1)->inFseProbsDefault_0 = globalParams_0->ZstdInFseProbsDefault_0;
    (&srt_1)->inoutFseProbs_0 = globalParams_0->ZstdInOutFseProbs_0;
    (&srt_1)->inoutFseInfos_0 = globalParams_0->ZstdInOutFseInfos_0;
    (&srt_1)->inoutFseElems_0 = globalParams_0->ZstdInOutFseElems_0;
    (&srt_1)->inoutCounters_0 = globalParams_0->ZstdInOutCounters_0;
    zstdgpu_InitResources_Consts_0 _S10 = slang_ldg_0((&(globalParams_0->ZstdConstants_InitResources_Buffer_0)[int(0)]));
    (&srt_1)->initResourcesStage_1 = _S10.initResourcesStage_0;
    zstdgpu_ShaderEntry_InitResources_0(&srt_1, _S9);
    return;
}

