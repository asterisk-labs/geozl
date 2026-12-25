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

struct zstdgpu_CompressedBlockData_0
{
    zstdgpu_OffsetAndSize_0 literal_0;
    uint litStreamIndex_0;
    uint seqStreamIndex_0;
};

struct GlobalParams_0
{
    StructuredBuffer<uchar> ZstdInCompressedData_0;
    StructuredBuffer<uchar> ZstdInDecompressedLiterals_0;
    RWStructuredBuffer<uchar> ZstdInOutUnCompressedFramesData_0;
    StructuredBuffer<zstdgpu_Counters_0> ZstdInCounters_0;
    StructuredBuffer<uint> ZstdInPerFrameBlockCountCMP_0;
    StructuredBuffer<uint> ZstdInBlockSizePrefix_0;
    StructuredBuffer<uint> ZstdInBlockDestOffs_0;
    StructuredBuffer<uint> ZstdInDecompressedSequenceLLen_0;
    StructuredBuffer<uint> ZstdInDecompressedSequenceMLen_0;
    StructuredBuffer<uint> ZstdInDecompressedSequenceOffs_0;
    StructuredBuffer<uint> ZstdInGlobalBlockIndexPerCmpBlock_0;
    StructuredBuffer<uint> ZstdInPerSeqStreamSeqStart_0;
    StructuredBuffer<zstdgpu_CompressedBlockData_0> ZstdInCompressedBlocks_0;
    StructuredBuffer<zstdgpu_OffsetAndSize_0> ZstdInUnCompressedFramesRefs_0;
    RWStructuredBuffer<uint> ZstdInOutFrameStatus_0;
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

static __device__ uint WaveReadLaneFirst_0(uint expr_0, uint _S4)
{
    uint _S5 = (_waveReadFirst((WaveGetActiveMask_0(_S4)), (expr_0)));
    return _S5;
}

static __device__ zstdgpu_Counters_0 slang_ldg_0(zstdgpu_Counters_0 * ptr_0)
{
    uint _S6 = __ldg(&ptr_0->FseHufW_0);
    uint _S7 = __ldg(&ptr_0->FseLLen_0);
    uint _S8 = __ldg(&ptr_0->FseOffs_0);
    uint _S9 = __ldg(&ptr_0->FseMLen_0);
    uint _S10 = __ldg(&ptr_0->DecompressLiteralsGroups_0);
    uint _S11 = __ldg(&ptr_0->HUF_WgtStreams_0);
    uint _S12 = __ldg(&ptr_0->Seq_Streams_DecodedItems_0);
    uint _S13 = __ldg(&ptr_0->HUF_Streams_DecodedBytes_0);
    uint _S14 = __ldg(&ptr_0->Seq_Streams_0);
    uint _S15 = __ldg(&ptr_0->HUF_Streams_0);
    uint _S16 = __ldg(&ptr_0->HufLit_0);
    uint _S17 = __ldg(&ptr_0->RAW_Streams_0);
    uint _S18 = __ldg(&ptr_0->RLE_Streams_0);
    uint _S19 = __ldg(&ptr_0->Blocks_RAW_0);
    uint _S20 = __ldg(&ptr_0->Blocks_RLE_0);
    uint _S21 = __ldg(&ptr_0->Blocks_CMP_0);
    uint _S22 = __ldg(&ptr_0->BlocksBytes_RAW_0);
    uint _S23 = __ldg(&ptr_0->BlocksBytes_RLE_0);
    uint _S24 = __ldg(&ptr_0->Frames_0);
    uint _S25 = __ldg(&ptr_0->Frames_UncompressedByteSize_0);
    uint _S26 = __ldg(&ptr_0->Frames_AcceptedUncompressedByteSize_0);
    uint _S27 = __ldg(&ptr_0->Frames_RequestTooLarge_0);
    zstdgpu_Counters_0 _S28 = { _S6, _S7, _S8, _S9, _S10, _S11, _S12, _S13, _S14, _S15, _S16, _S17, _S18, _S19, _S20, _S21, _S22, _S23, _S24, _S25, _S26, _S27 };
    return _S28;
}

static __device__ zstdgpu_OffsetAndSize_0 slang_ldg_1(zstdgpu_OffsetAndSize_0 * ptr_1)
{
    uint _S29 = __ldg(&ptr_1->offs_0);
    uint _S30 = __ldg(&ptr_1->size_0);
    zstdgpu_OffsetAndSize_0 _S31 = { _S29, _S30 };
    return _S31;
}

static __device__ zstdgpu_CompressedBlockData_0 slang_ldg_2(zstdgpu_CompressedBlockData_0 * ptr_2)
{
    zstdgpu_OffsetAndSize_0 _S32 = slang_ldg_1(&ptr_2->literal_0);
    uint _S33 = __ldg(&ptr_2->litStreamIndex_0);
    uint _S34 = __ldg(&ptr_2->seqStreamIndex_0);
    zstdgpu_CompressedBlockData_0 _S35 = { _S32, _S33, _S34 };
    return _S35;
}

static __device__ uint zstdgpu_DecodeLitType_0(uint x_0)
{
    return x_0 & 3221225472U;
}

static __device__ uint zstdgpu_DecodeLitSize_0(uint x_1)
{
    return x_1 & 1073741823U;
}

static __device__ uint zstdgpu_IsLitTypeCmp_0(uint x_2)
{
    uint _S36;
    if(x_2 == 3221225472U)
    {
        _S36 = 1U;
    }
    else
    {
        _S36 = 0U;
    }
    return _S36;
}

struct zstdgpu_Sequence_0
{
    uint mlen_0;
    uint llen_0;
    uint offs_1;
};

struct zstdgpu_ExecuteSequences_SRT_0
{
    StructuredBuffer<uchar> inCompressedData_0;
    StructuredBuffer<uchar> inDecompressedLiterals_0;
    RWStructuredBuffer<uchar> inoutUnCompressedFramesData_0;
    StructuredBuffer<zstdgpu_Counters_0> inCounters_0;
    StructuredBuffer<uint> inPerFrameBlockCountCMP_0;
    StructuredBuffer<uint> inBlockSizePrefix_0;
    StructuredBuffer<uint> inBlockDestOffs_0;
    StructuredBuffer<uint> inDecompressedSequenceLLen_0;
    StructuredBuffer<uint> inDecompressedSequenceMLen_0;
    StructuredBuffer<uint> inDecompressedSequenceOffs_0;
    StructuredBuffer<uint> inGlobalBlockIndexPerCmpBlock_0;
    StructuredBuffer<uint> inPerSeqStreamSeqStart_0;
    StructuredBuffer<zstdgpu_CompressedBlockData_0> inCompressedBlocks_0;
    StructuredBuffer<zstdgpu_OffsetAndSize_0> inUnCompressedFramesRefs_0;
    RWStructuredBuffer<uint> inoutFrameStatus_0;
};

static __device__ zstdgpu_Sequence_0 zstdgpu_LoadSequence_0(zstdgpu_ExecuteSequences_SRT_0 * srt_0, uint seqIdx_0)
{
    zstdgpu_Sequence_0 seq_0;
    uint _S37 = __ldg((&(srt_0->inDecompressedSequenceMLen_0)[seqIdx_0]));
    (&seq_0)->mlen_0 = _S37;
    uint _S38 = __ldg((&(srt_0->inDecompressedSequenceLLen_0)[seqIdx_0]));
    (&seq_0)->llen_0 = _S38;
    uint _S39 = __ldg((&(srt_0->inDecompressedSequenceOffs_0)[seqIdx_0]));
    (&seq_0)->offs_1 = _S39;
    return seq_0;
}

static __device__ bool zs_OffsetReaches_0(uint offset_0, uint before_0)
{
    return (offset_0 - 1U) < before_0;
}

static __device__ void zstdgpu_TypedStoreU8_0(RWStructuredBuffer<uchar> inoutBuffer_0, uint index_0, uint value_1)
{
    *(&(inoutBuffer_0)[index_0]) = uchar(value_1);
    return;
}

static __device__ uint zstdgpu_MinU32_0(uint a_0, uint b_0)
{
    return (U32_min((a_0), (b_0)));
}

static __device__ void zstdgpu_MemCpy_DstSrc_0(RWStructuredBuffer<uchar> dstData_0, uint * dstOfs_0, StructuredBuffer<uchar> srcData_0, uint * srcOfs_0, uint srcCnt_0, uint dstEnd_0)
{
    uint _S40 = (_getLaneId());
    uint _S41 = *dstOfs_0 + _S40;
    uint _S42 = (_getLaneId());
    uint _S43 = *srcOfs_0 + _S42;
    *dstOfs_0 = *dstOfs_0 + srcCnt_0;
    *srcOfs_0 = *srcOfs_0 + srcCnt_0;
    uint _S44 = zstdgpu_MinU32_0(dstEnd_0, *dstOfs_0);
    uint dstI_0 = _S41;
    uint srcI_0 = _S43;
    for(;;)
    {
        if(dstI_0 < _S44)
        {
        }
        else
        {
            break;
        }
        uchar _S45 = __ldg((&(srcData_0)[srcI_0]));
        zstdgpu_TypedStoreU8_0(dstData_0, dstI_0, uint(_S45));
        uint _S46 = ((warpSize));
        uint dstI_1 = dstI_0 + _S46;
        uint _S47 = ((warpSize));
        uint srcI_1 = srcI_0 + _S47;
        dstI_0 = dstI_1;
        srcI_0 = srcI_1;
    }
    return;
}

static __device__ void zstdgpu_MatchCopy_0(RWStructuredBuffer<uchar> dstData_1, uint * dstOfs_1, zstdgpu_Sequence_0 * seq_1, uint dstEnd_1, uint _S48)
{
    uint laneCount_0 = ((warpSize));
    uint laneId_0 = (_getLaneId());
    uint _S49 = seq_1->offs_1;
    uint _S50 = seq_1->mlen_0;
    bool _S51 = (seq_1->offs_1) >= (zstdgpu_MinU32_0(laneCount_0, seq_1->mlen_0));
    uint _S52 = __ballot_sync(_S48, _S51);
    uint dstI_2;
    if(_S51)
    {
        uint _S53 = *dstOfs_1 + laneId_0;
        uint _S54 = *dstOfs_1 + _S50;
        *dstOfs_1 = _S54;
        uint _S55 = zstdgpu_MinU32_0(dstEnd_1, _S54);
        dstI_2 = _S53;
        for(;;)
        {
            if(dstI_2 < _S55)
            {
            }
            else
            {
                break;
            }
            zstdgpu_TypedStoreU8_0(dstData_1, dstI_2, uint(*(&(dstData_1)[dstI_2 - _S49])));
            dstI_2 = dstI_2 + laneCount_0;
        }
    }
    else
    {
        uint _S56 = _S48 & (~_S52);
        bool _S57 = laneId_0 < _S49;
        uint _S58 = __ballot_sync(_S56, _S57);
        uint copyId_0;
        if(_S57)
        {
            uint _S59 = uint(*(&(dstData_1)[*dstOfs_1 + laneId_0 - _S49]));
            uint _S60 = __ballot_sync(_S56, true);
            dstI_2 = _S59;
            copyId_0 = _S60;
        }
        else
        {
            uint _S61 = __ballot_sync(_S56, true);
            dstI_2 = 0U;
            copyId_0 = _S61;
        }
        uint copyLen_0 = zstdgpu_MinU32_0(dstEnd_1 - *dstOfs_1, _S50);
        uint _S62 = copyId_0;
        copyId_0 = laneId_0;
        uint _S63 = _S62;
        for(;;)
        {
            uint _S64 = 0U;
            bool _S65 = (copyId_0 - laneId_0) < copyLen_0;
            uint _S66 = __ballot_sync(_S63, _S65);
            if(_S65)
            {
                uint _S67 = __ballot_sync(_S63, true);
                _S64 = _S67;
            }
            else
            {
                break;
            }
            uint _S68 = copyId_0 % _S49;
            uint _S69 = WaveReadLaneAt_0(dstI_2, int(_S68), _S64);
            bool _S70 = copyId_0 < copyLen_0;
            uint _S71 = __ballot_sync(_S64, _S70);
            if(_S70)
            {
                zstdgpu_TypedStoreU8_0(dstData_1, *dstOfs_1 + copyId_0, _S69);
                uint _S72 = __ballot_sync(_S64, true);
            }
            else
            {
                uint _S73 = __ballot_sync(_S64, true);
            }
            uint _S74 = __ballot_sync(_S63, true);
            copyId_0 = copyId_0 + laneCount_0;
            _S63 = _S74;
        }
        *dstOfs_1 = *dstOfs_1 + copyLen_0;
    }
    return;
}

static __device__ void zstdgpu_ExecuteSequence_FusedCopy_0(RWStructuredBuffer<uchar> dstData_2, uint * dstOfs_2, StructuredBuffer<uchar> litBuf_0, uint * litOfs_0, zstdgpu_Sequence_0 * seq_2, uint dstEnd_2, uint _S75)
{
    uint laneId_1 = (_getLaneId());
    uint laneCount_1 = ((warpSize));
    uint _S76 = seq_2->llen_0;
    uint total_0 = seq_2->llen_0 + seq_2->mlen_0;
    uint _S77 = seq_2->offs_1;
    bool _S78 = (seq_2->offs_1) >= total_0;
    uint _S79 = __ballot_sync(_S75, _S78);
    bool _S80;
    uint value_2;
    if(_S78)
    {
        bool _S81 = total_0 <= laneCount_1;
        uint _S82 = __ballot_sync(_S75, true);
        _S80 = _S81;
        value_2 = _S82;
    }
    else
    {
        uint _S83 = __ballot_sync(_S75, true);
        _S80 = false;
        value_2 = _S83;
    }
    uint _S84 = __ballot_sync(value_2, _S80);
    if(_S80)
    {
        bool _S85 = (*dstOfs_2 + total_0) <= dstEnd_2;
        uint _S86 = __ballot_sync(value_2, true);
        _S80 = _S85;
        value_2 = _S86;
    }
    else
    {
        uint _S87 = __ballot_sync(value_2, true);
        _S80 = false;
        value_2 = _S87;
    }
    uint _S88 = __ballot_sync(value_2, _S80);
    if(_S80)
    {
        if(laneId_1 < total_0)
        {
            bool isLit_0 = laneId_1 < _S76;
            if(isLit_0)
            {
                value_2 = *litOfs_0 + laneId_1;
            }
            else
            {
                value_2 = *litOfs_0;
            }
            uchar _S89 = __ldg((&(litBuf_0)[value_2]));
            uint litVal_0 = uint(_S89);
            if(isLit_0)
            {
                value_2 = *dstOfs_2;
            }
            else
            {
                value_2 = *dstOfs_2 + laneId_1 - _S77;
            }
            uint matchVal_0 = uint(*(&(dstData_2)[value_2]));
            if(isLit_0)
            {
                value_2 = litVal_0;
            }
            else
            {
                value_2 = matchVal_0;
            }
            zstdgpu_TypedStoreU8_0(dstData_2, *dstOfs_2 + laneId_1, value_2);
        }
        *dstOfs_2 = *dstOfs_2 + total_0;
        *litOfs_0 = *litOfs_0 + _S76;
    }
    else
    {
        uint _S90 = value_2 & (~_S88);
        zstdgpu_MemCpy_DstSrc_0(dstData_2, dstOfs_2, litBuf_0, litOfs_0, _S76, dstEnd_2);
        zstdgpu_MatchCopy_0(dstData_2, dstOfs_2, seq_2, dstEnd_2, _S90);
        uint _S91 = __ballot_sync(value_2, true);
    }
    return;
}

static __device__ void zstdgpu_ExecuteSequencePair_FusedCopy_0(RWStructuredBuffer<uchar> dstData_3, uint * dstOfs_3, StructuredBuffer<uchar> litBuf_1, uint * litOfs_1, zstdgpu_Sequence_0 * seq0_0, zstdgpu_Sequence_0 * seq1_0, uint dstEnd_3, uint _S92)
{
    uint laneId_2 = (_getLaneId());
    uint laneCount_2 = ((warpSize));
    uint _S93 = seq0_0->llen_0;
    uint total0_0 = seq0_0->llen_0 + seq0_0->mlen_0;
    uint _S94 = seq1_0->llen_0;
    uint combined_0 = total0_0 + (seq1_0->llen_0 + seq1_0->mlen_0);
    bool _S95 = combined_0 <= laneCount_2;
    uint _S96 = __ballot_sync(_S92, _S95);
    bool _S97;
    uint b_1;
    if(_S95)
    {
        bool _S98 = (seq0_0->offs_1) >= total0_0;
        uint _S99 = __ballot_sync(_S92, true);
        _S97 = _S98;
        b_1 = _S99;
    }
    else
    {
        uint _S100 = __ballot_sync(_S92, true);
        _S97 = false;
        b_1 = _S100;
    }
    uint _S101 = __ballot_sync(b_1, _S97);
    if(_S97)
    {
        bool _S102 = (seq1_0->offs_1) >= combined_0;
        uint _S103 = __ballot_sync(b_1, true);
        _S97 = _S102;
        b_1 = _S103;
    }
    else
    {
        uint _S104 = __ballot_sync(b_1, true);
        _S97 = false;
        b_1 = _S104;
    }
    uint _S105 = __ballot_sync(b_1, _S97);
    if(_S97)
    {
        bool _S106 = (*dstOfs_3 + combined_0) <= dstEnd_3;
        uint _S107 = __ballot_sync(b_1, true);
        _S97 = _S106;
        b_1 = _S107;
    }
    else
    {
        uint _S108 = __ballot_sync(b_1, true);
        _S97 = false;
        b_1 = _S108;
    }
    uint _S109 = __ballot_sync(b_1, _S97);
    uint local_0;
    uint llenL_0;
    uint litIdx_0;
    uint off_0;
    uint value_3;
    if(_S97)
    {
        if(laneId_2 < combined_0)
        {
            bool inSeq0_0 = laneId_2 < total0_0;
            if(inSeq0_0)
            {
                local_0 = laneId_2;
            }
            else
            {
                local_0 = laneId_2 - total0_0;
            }
            if(inSeq0_0)
            {
                llenL_0 = _S93;
            }
            else
            {
                llenL_0 = _S94;
            }
            if(inSeq0_0)
            {
                litIdx_0 = *litOfs_1 + laneId_2;
            }
            else
            {
                litIdx_0 = *litOfs_1 + _S93 + local_0;
            }
            if(inSeq0_0)
            {
                off_0 = seq0_0->offs_1;
            }
            else
            {
                off_0 = seq1_0->offs_1;
            }
            bool isLit_1 = local_0 < llenL_0;
            if(isLit_1)
            {
                b_1 = litIdx_0;
            }
            else
            {
                b_1 = *litOfs_1;
            }
            uchar _S110 = __ldg((&(litBuf_1)[b_1]));
            uint litVal_1 = uint(_S110);
            if(isLit_1)
            {
                b_1 = *dstOfs_3;
            }
            else
            {
                b_1 = *dstOfs_3 + laneId_2 - off_0;
            }
            uint matchVal_1 = uint(*(&(dstData_3)[b_1]));
            if(isLit_1)
            {
                value_3 = litVal_1;
            }
            else
            {
                value_3 = matchVal_1;
            }
            zstdgpu_TypedStoreU8_0(dstData_3, *dstOfs_3 + laneId_2, value_3);
        }
        *dstOfs_3 = *dstOfs_3 + combined_0;
        *litOfs_1 = *litOfs_1 + (_S93 + _S94);
    }
    else
    {
        uint _S111 = b_1 & (~_S109);
        bool _S112 = combined_0 <= (laneCount_2 << 1U);
        uint _S113 = __ballot_sync(_S111, _S112);
        if(_S112)
        {
            bool _S114 = (seq0_0->offs_1) >= total0_0;
            uint _S115 = __ballot_sync(_S111, true);
            _S97 = _S114;
            b_1 = _S115;
        }
        else
        {
            uint _S116 = __ballot_sync(_S111, true);
            _S97 = false;
            b_1 = _S116;
        }
        uint _S117 = __ballot_sync(b_1, _S97);
        if(_S97)
        {
            bool _S118 = (seq1_0->offs_1) >= combined_0;
            uint _S119 = __ballot_sync(b_1, true);
            _S97 = _S118;
            b_1 = _S119;
        }
        else
        {
            uint _S120 = __ballot_sync(b_1, true);
            _S97 = false;
            b_1 = _S120;
        }
        uint _S121 = __ballot_sync(b_1, _S97);
        if(_S97)
        {
            bool _S122 = (*dstOfs_3 + combined_0) <= dstEnd_3;
            uint _S123 = __ballot_sync(b_1, true);
            _S97 = _S122;
            b_1 = _S123;
        }
        else
        {
            uint _S124 = __ballot_sync(b_1, true);
            _S97 = false;
            b_1 = _S124;
        }
        uint _S125 = __ballot_sync(b_1, _S97);
        if(_S97)
        {
            b_1 = laneId_2;
            for(;;)
            {
                if(b_1 < combined_0)
                {
                }
                else
                {
                    break;
                }
                bool inSeq0_1 = b_1 < total0_0;
                if(inSeq0_1)
                {
                    local_0 = b_1;
                }
                else
                {
                    local_0 = b_1 - total0_0;
                }
                if(inSeq0_1)
                {
                    llenL_0 = _S93;
                }
                else
                {
                    llenL_0 = _S94;
                }
                if(inSeq0_1)
                {
                    litIdx_0 = *litOfs_1 + b_1;
                }
                else
                {
                    litIdx_0 = *litOfs_1 + _S93 + local_0;
                }
                if(inSeq0_1)
                {
                    off_0 = seq0_0->offs_1;
                }
                else
                {
                    off_0 = seq1_0->offs_1;
                }
                bool isLit_2 = local_0 < llenL_0;
                uint _S126;
                if(isLit_2)
                {
                    _S126 = litIdx_0;
                }
                else
                {
                    _S126 = *litOfs_1;
                }
                uchar _S127 = __ldg((&(litBuf_1)[_S126]));
                uint litVal_2 = uint(_S127);
                uint _S128;
                if(isLit_2)
                {
                    _S128 = *dstOfs_3;
                }
                else
                {
                    _S128 = *dstOfs_3 + b_1 - off_0;
                }
                uint matchVal_2 = uint(*(&(dstData_3)[_S128]));
                if(isLit_2)
                {
                    value_3 = litVal_2;
                }
                else
                {
                    value_3 = matchVal_2;
                }
                zstdgpu_TypedStoreU8_0(dstData_3, *dstOfs_3 + b_1, value_3);
                b_1 = b_1 + laneCount_2;
            }
            *dstOfs_3 = *dstOfs_3 + combined_0;
            *litOfs_1 = *litOfs_1 + (_S93 + _S94);
        }
        else
        {
            uint _S129 = b_1 & (~_S125);
            zstdgpu_ExecuteSequence_FusedCopy_0(dstData_3, dstOfs_3, litBuf_1, litOfs_1, seq0_0, dstEnd_3, _S129);
            zstdgpu_ExecuteSequence_FusedCopy_0(dstData_3, dstOfs_3, litBuf_1, litOfs_1, seq1_0, dstEnd_3, _S129);
            uint _S130 = __ballot_sync(b_1, true);
        }
    }
    return;
}

static __device__ bool zstdgpu_ExecuteSequences_Lit_0(zstdgpu_ExecuteSequences_SRT_0 * srt_1, StructuredBuffer<uchar> litBuf_2, uint litOfs_2, uint litEnd_0, uint dstOfs_4, uint dstEnd_4, uint seqIdx_1, uint seqEnd_0, uint frameBeg_0, uint _S131)
{
    bool _S132;
    uint _S133;
    uint _S134 = litOfs_2;
    uint _S135 = dstOfs_4;
    bool _S136 = seqIdx_1 < seqEnd_0;
    uint _S137 = __ballot_sync(_S131, _S136);
    bool good_0;
    if(_S136)
    {
        zstdgpu_Sequence_0 _S138 = zstdgpu_LoadSequence_0(srt_1, seqIdx_1);
        good_0 = true;
        zstdgpu_Sequence_0 seq_3 = _S138;
        uint _S139 = seqIdx_1;
        uint _S140 = _S137;
        for(;;)
        {
            uint _S141 = __ballot_sync(_S140, good_0);
            uint _S142;
            if(good_0)
            {
                bool _S143 = (_S139 + 1U) < seqEnd_0;
                uint _S144 = __ballot_sync(_S140, true);
                _S132 = _S143;
                _S142 = _S144;
            }
            else
            {
                uint _S145 = __ballot_sync(_S140, true);
                _S132 = false;
                _S142 = _S145;
            }
            uint _S146 = 0U;
            uint _S147 = __ballot_sync(_S142, _S132);
            if(_S132)
            {
                uint _S148 = __ballot_sync(_S142, true);
                _S146 = _S148;
            }
            else
            {
                uint _S149 = __ballot_sync(_S142, false);
                uint _S150 = __ballot_sync(_S140, false);
                uint _S151 = __ballot_sync(_S137, true);
                _S133 = _S151;
                break;
            }
            zstdgpu_Sequence_0 seq1_1 = zstdgpu_LoadSequence_0(srt_1, _S139 + 1U);
            uint prefetchSeqIdx_0 = _S139 + 2U;
            bool _S152 = prefetchSeqIdx_0 < seqEnd_0;
            uint _S153 = __ballot_sync(_S146, _S152);
            zstdgpu_Sequence_0 seqNext_0;
            uint _S154;
            if(_S152)
            {
                zstdgpu_Sequence_0 _S155 = zstdgpu_LoadSequence_0(srt_1, prefetchSeqIdx_0);
                uint _S156 = __ballot_sync(_S146, true);
                seqNext_0 = _S155;
                _S154 = _S156;
            }
            else
            {
                uint _S157 = __ballot_sync(_S146, true);
                seqNext_0 = seq1_1;
                _S154 = _S157;
            }
            uint before_1 = _S135 - frameBeg_0 + seq_3.llen_0;
            bool _S158 = zs_OffsetReaches_0(seq_3.offs_1, before_1);
            uint _S159 = __ballot_sync(_S154, _S158);
            uint _S160;
            if(_S158)
            {
                bool _S161 = zs_OffsetReaches_0(seq1_1.offs_1, before_1 + seq_3.mlen_0 + seq1_1.llen_0);
                uint _S162 = __ballot_sync(_S154, true);
                good_0 = _S161;
                _S160 = _S162;
            }
            else
            {
                uint _S163 = __ballot_sync(_S154, true);
                good_0 = false;
                _S160 = _S163;
            }
            uint _S164 = __ballot_sync(_S160, good_0);
            if(good_0)
            {
                zstdgpu_Sequence_0 _S165 = seq_3;
                zstdgpu_Sequence_0 _S166 = seq1_1;
                zstdgpu_ExecuteSequencePair_FusedCopy_0(srt_1->inoutUnCompressedFramesData_0, &_S135, litBuf_2, &_S134, &_S165, &_S166, dstEnd_4, _S164);
                uint _S167 = __ballot_sync(_S160, true);
            }
            else
            {
                uint _S168 = __ballot_sync(_S160, true);
            }
            uint _S169 = __ballot_sync(_S140, true);
            seq_3 = seqNext_0;
            _S139 = prefetchSeqIdx_0;
            _S140 = _S169;
        }
        uint _S170 = __ballot_sync(_S133, good_0);
        if(good_0)
        {
            bool _S171 = _S139 < seqEnd_0;
            uint _S172 = __ballot_sync(_S133, true);
            _S132 = _S171;
            _S139 = _S172;
        }
        else
        {
            uint _S173 = __ballot_sync(_S133, true);
            _S132 = false;
            _S139 = _S173;
        }
        uint _S174 = __ballot_sync(_S139, _S132);
        if(_S132)
        {
            bool good_1 = zs_OffsetReaches_0(seq_3.offs_1, _S135 - frameBeg_0 + seq_3.llen_0);
            uint _S175 = __ballot_sync(_S174, good_1);
            if(good_1)
            {
                zstdgpu_Sequence_0 _S176 = seq_3;
                zstdgpu_ExecuteSequence_FusedCopy_0(srt_1->inoutUnCompressedFramesData_0, &_S135, litBuf_2, &_S134, &_S176, dstEnd_4, _S175);
                uint _S177 = __ballot_sync(_S174, true);
            }
            good_0 = good_1;
        }
    }
    else
    {
        good_0 = true;
    }
    if(good_0)
    {
        zstdgpu_MemCpy_DstSrc_0(srt_1->inoutUnCompressedFramesData_0, &_S135, litBuf_2, &_S134, litEnd_0 - _S134, dstEnd_4);
    }
    return good_0;
}

static __device__ uint zstdgpu_IsLitTypeRaw_0(uint x_3)
{
    uint _S178;
    if(x_3 == 1073741824U)
    {
        _S178 = 1U;
    }
    else
    {
        _S178 = 0U;
    }
    return _S178;
}

static __device__ uint zstdgpu_IsLitTypeRle_0(uint x_4)
{
    uint _S179;
    if(x_4 == 2147483648U)
    {
        _S179 = 1U;
    }
    else
    {
        _S179 = 0U;
    }
    return _S179;
}

static __device__ void zstdgpu_MemSet_0(RWStructuredBuffer<uchar> dstData_4, uint * dstOfs_5, uint srcSym_0, uint srcCnt_1, uint dstEnd_5)
{
    uint _S180 = (_getLaneId());
    uint _S181 = *dstOfs_5 + _S180;
    uint _S182 = *dstOfs_5 + srcCnt_1;
    *dstOfs_5 = _S182;
    uint _S183 = zstdgpu_MinU32_0(dstEnd_5, _S182);
    uint dstI_3 = _S181;
    for(;;)
    {
        if(dstI_3 < _S183)
        {
        }
        else
        {
            break;
        }
        zstdgpu_TypedStoreU8_0(dstData_4, dstI_3, srcSym_0);
        uint _S184 = ((warpSize));
        dstI_3 = dstI_3 + _S184;
    }
    return;
}

static __device__ void zstdgpu_ShaderEntry_ExecuteSequences_0(zstdgpu_ExecuteSequences_SRT_0 * srt_2, uint groupId_0, uint _S185)
{
    uint _S186;
    zstdgpu_Counters_0 _S187 = slang_ldg_0((&(srt_2->inCounters_0)[int(0)]));
    zstdgpu_Counters_0 _S188 = slang_ldg_0((&(srt_2->inCounters_0)[int(0)]));
    bool _S189 = groupId_0 >= (_S188.Frames_0);
    uint _S190 = __ballot_sync(_S185, _S189);
    bool good_2;
    uint _S191;
    if(_S189)
    {
        uint _S192 = __ballot_sync(_S185, true);
        good_2 = true;
        _S191 = _S192;
    }
    else
    {
        bool _S193 = (*(&(srt_2->inoutFrameStatus_0)[groupId_0])) != 0U;
        uint _S194 = __ballot_sync(_S185, true);
        good_2 = _S193;
        _S191 = _S194;
    }
    uint _S195 = 0U;
    uint _S196 = __ballot_sync(_S191, good_2);
    if(good_2)
    {
        return;
    }
    else
    {
        uint _S197 = __ballot_sync(_S191, true);
        _S195 = _S197;
    }
    zstdgpu_OffsetAndSize_0 _S198 = slang_ldg_1((&(srt_2->inUnCompressedFramesRefs_0)[groupId_0]));
    uint _S199 = __ldg((&(srt_2->inPerFrameBlockCountCMP_0)[groupId_0]));
    uint _S200 = groupId_0 + 1U;
    bool _S201 = _S200 < (_S188.Frames_0);
    uint _S202 = __ballot_sync(_S195, _S201);
    uint cmpBlockIdx_0;
    if(_S201)
    {
        uint _S203 = __ldg((&(srt_2->inPerFrameBlockCountCMP_0)[_S200]));
        uint _S204 = __ballot_sync(_S195, true);
        _S191 = _S203;
        cmpBlockIdx_0 = _S204;
    }
    else
    {
        zstdgpu_Counters_0 _S205 = slang_ldg_0((&(srt_2->inCounters_0)[int(0)]));
        uint _S206 = __ballot_sync(_S195, true);
        _S191 = _S205.Blocks_CMP_0;
        cmpBlockIdx_0 = _S206;
    }
    uint _S207 = cmpBlockIdx_0;
    good_2 = true;
    cmpBlockIdx_0 = _S199;
    uint _S208 = _S207;
    for(;;)
    {
        uint _S209 = __ballot_sync(_S208, good_2);
        bool _S210;
        uint _S211;
        if(good_2)
        {
            bool _S212 = cmpBlockIdx_0 < _S191;
            uint _S213 = __ballot_sync(_S208, true);
            _S210 = _S212;
            _S211 = _S213;
        }
        else
        {
            uint _S214 = __ballot_sync(_S208, true);
            _S210 = false;
            _S211 = _S214;
        }
        uint _S215 = 0U;
        uint _S216 = __ballot_sync(_S211, _S210);
        if(_S210)
        {
            uint _S217 = __ballot_sync(_S211, true);
            _S215 = _S217;
        }
        else
        {
            break;
        }
        uint _S218 = __ldg((&(srt_2->inGlobalBlockIndexPerCmpBlock_0)[cmpBlockIdx_0]));
        bool _S219 = _S218 > 0U;
        uint _S220 = __ballot_sync(_S215, _S219);
        uint blockOfs_0;
        uint _S221;
        if(_S219)
        {
            uint _S222 = __ldg((&(srt_2->inBlockSizePrefix_0)[_S218 - 1U]));
            uint _S223 = __ballot_sync(_S215, true);
            blockOfs_0 = _S222;
            _S221 = _S223;
        }
        else
        {
            uint _S224 = __ballot_sync(_S215, true);
            blockOfs_0 = 0U;
            _S221 = _S224;
        }
        uint _S225 = __ldg((&(srt_2->inBlockSizePrefix_0)[_S218]));
        uint blockSize_0 = _S225 - blockOfs_0;
        uint _S226 = __ldg((&(srt_2->inBlockDestOffs_0)[_S218]));
        uint blockByteEnd_0 = _S226 + blockSize_0;
        zstdgpu_CompressedBlockData_0 _S227 = slang_ldg_2((&(srt_2->inCompressedBlocks_0)[cmpBlockIdx_0]));
        zstdgpu_CompressedBlockData_0 _S228 = slang_ldg_2((&(srt_2->inCompressedBlocks_0)[cmpBlockIdx_0]));
        bool _S229 = (_S228.seqStreamIndex_0) != 4294967295U;
        uint _S230 = __ballot_sync(_S221, _S229);
        uint seqOfs_0;
        uint seqEnd_1;
        uint _S231;
        if(_S229)
        {
            uint _S232 = __ldg((&(srt_2->inPerSeqStreamSeqStart_0)[_S228.seqStreamIndex_0]));
            uint _S233 = _S228.seqStreamIndex_0 + 1U;
            bool _S234 = _S233 == (_S187.Seq_Streams_0);
            uint _S235 = __ballot_sync(_S230, _S234);
            if(_S234)
            {
                zstdgpu_Counters_0 _S236 = slang_ldg_0((&(srt_2->inCounters_0)[int(0)]));
                uint _S237 = __ballot_sync(_S230, true);
                seqOfs_0 = _S236.Seq_Streams_DecodedItems_0;
            }
            else
            {
                uint _S238 = __ldg((&(srt_2->inPerSeqStreamSeqStart_0)[_S233]));
                uint _S239 = __ballot_sync(_S230, true);
                seqOfs_0 = _S238;
            }
            uint _S240 = __ballot_sync(_S221, true);
            uint _S241 = seqOfs_0;
            seqOfs_0 = _S232;
            seqEnd_1 = _S241;
            _S231 = _S240;
        }
        else
        {
            uint _S242 = __ballot_sync(_S221, true);
            seqOfs_0 = 0U;
            seqEnd_1 = 0U;
            _S231 = _S242;
        }
        uint _S243 = WaveReadLaneFirst_0(zstdgpu_DecodeLitType_0(_S227.literal_0.size_0), _S231);
        uint litSize_0 = zstdgpu_DecodeLitSize_0(_S227.literal_0.size_0);
        bool _S244 = bool(zstdgpu_IsLitTypeCmp_0(_S243));
        uint _S245 = __ballot_sync(_S231, _S244);
        bool good_3;
        if(_S244)
        {
            bool _S246 = zstdgpu_ExecuteSequences_Lit_0(srt_2, srt_2->inDecompressedLiterals_0, _S227.literal_0.offs_0, _S227.literal_0.offs_0 + litSize_0, _S226, blockByteEnd_0, seqOfs_0, seqEnd_1, _S198.offs_0, _S245);
            uint _S247 = __ballot_sync(_S231, true);
            good_3 = _S246;
        }
        else
        {
            uint _S248 = _S231 & (~_S245);
            bool _S249 = bool(zstdgpu_IsLitTypeRaw_0(_S243));
            uint _S250 = __ballot_sync(_S248, _S249);
            if(_S249)
            {
                bool _S251 = zstdgpu_ExecuteSequences_Lit_0(srt_2, srt_2->inCompressedData_0, _S227.literal_0.offs_0, _S227.literal_0.offs_0 + litSize_0, _S226, blockByteEnd_0, seqOfs_0, seqEnd_1, _S198.offs_0, _S250);
                uint _S252 = __ballot_sync(_S248, true);
                good_3 = _S251;
            }
            else
            {
                uint _S253 = _S248 & (~_S250);
                bool _S254 = bool(zstdgpu_IsLitTypeRle_0(_S243));
                uint _S255 = __ballot_sync(_S253, _S254);
                if(_S254)
                {
                    uint blockByteCur_0 = _S226;
                    good_3 = good_2;
                    uint seqIdx_2 = seqOfs_0;
                    uint litCur_0 = 0U;
                    uint _S256 = _S255;
                    for(;;)
                    {
                        uint _S257 = __ballot_sync(_S256, good_3);
                        bool _S258;
                        uint _S259;
                        if(good_3)
                        {
                            bool _S260 = seqIdx_2 < seqEnd_1;
                            uint _S261 = __ballot_sync(_S256, true);
                            _S258 = _S260;
                            _S259 = _S261;
                        }
                        else
                        {
                            uint _S262 = __ballot_sync(_S256, true);
                            _S258 = false;
                            _S259 = _S262;
                        }
                        uint _S263 = 0U;
                        uint _S264 = __ballot_sync(_S259, _S258);
                        if(_S258)
                        {
                            uint _S265 = __ballot_sync(_S259, true);
                            _S263 = _S265;
                        }
                        else
                        {
                            uint _S266 = __ballot_sync(_S259, false);
                            uint _S267 = __ballot_sync(_S256, false);
                            uint _S268 = __ballot_sync(_S255, true);
                            _S186 = _S268;
                            break;
                        }
                        zstdgpu_Sequence_0 seq_4 = zstdgpu_LoadSequence_0(srt_2, seqIdx_2);
                        zstdgpu_MemSet_0(srt_2->inoutUnCompressedFramesData_0, &blockByteCur_0, _S227.literal_0.offs_0, seq_4.llen_0, blockByteEnd_0);
                        uint litCur_1 = litCur_0 + seq_4.llen_0;
                        bool good_4 = zs_OffsetReaches_0(seq_4.offs_1, blockByteCur_0 - _S198.offs_0);
                        uint _S269 = __ballot_sync(_S263, good_4);
                        if(good_4)
                        {
                            zstdgpu_Sequence_0 _S270 = seq_4;
                            zstdgpu_MatchCopy_0(srt_2->inoutUnCompressedFramesData_0, &blockByteCur_0, &_S270, blockByteEnd_0, _S269);
                            uint _S271 = __ballot_sync(_S263, true);
                        }
                        else
                        {
                            uint _S272 = __ballot_sync(_S263, true);
                        }
                        uint _S273 = __ballot_sync(_S256, true);
                        uint seqIdx_3 = seqIdx_2 + 1U;
                        good_3 = good_4;
                        seqIdx_2 = seqIdx_3;
                        litCur_0 = litCur_1;
                        _S256 = _S273;
                    }
                    uint _S274 = __ballot_sync(_S186, good_3);
                    if(good_3)
                    {
                        zstdgpu_MemSet_0(srt_2->inoutUnCompressedFramesData_0, &blockByteCur_0, _S227.literal_0.offs_0, litSize_0 - litCur_0, blockByteEnd_0);
                        uint _S275 = __ballot_sync(_S186, true);
                    }
                    else
                    {
                        uint _S276 = __ballot_sync(_S186, true);
                    }
                    uint _S277 = __ballot_sync(_S253, true);
                }
                else
                {
                    uint _S278 = __ballot_sync(_S253, true);
                    good_3 = good_2;
                }
                uint _S279 = __ballot_sync(_S248, true);
            }
            uint _S280 = __ballot_sync(_S231, true);
        }
        uint _S281 = __ballot_sync(_S208, true);
        uint cmpBlockIdx_1 = cmpBlockIdx_0 + 1U;
        good_2 = good_3;
        cmpBlockIdx_0 = cmpBlockIdx_1;
        _S208 = _S281;
    }
    if(!good_2)
    {
        *(&(srt_2->inoutFrameStatus_0)[groupId_0]) = 2692349978U;
    }
    return;
}

extern "C" __global__ void ExecuteSequences64()
{
    uint _S282 = 0U;
    uint _S283 = blockIdx.x;
    uint _S284 = threadIdx.x;
    uint _S285 = __ballot_sync(4294967295U, true);
    uint _S286 = ((warpSize));
    bool _S287 = _S284 >= _S286;
    uint _S288 = __ballot_sync(_S285, _S287);
    if(_S287)
    {
        return;
    }
    else
    {
        uint _S289 = __ballot_sync(_S285, true);
        _S282 = _S289;
    }
    zstdgpu_ExecuteSequences_SRT_0 srt_3;
    (&srt_3)->inCompressedData_0 = globalParams_0->ZstdInCompressedData_0;
    (&srt_3)->inDecompressedLiterals_0 = globalParams_0->ZstdInDecompressedLiterals_0;
    (&srt_3)->inoutUnCompressedFramesData_0 = globalParams_0->ZstdInOutUnCompressedFramesData_0;
    (&srt_3)->inCounters_0 = globalParams_0->ZstdInCounters_0;
    (&srt_3)->inPerFrameBlockCountCMP_0 = globalParams_0->ZstdInPerFrameBlockCountCMP_0;
    (&srt_3)->inBlockSizePrefix_0 = globalParams_0->ZstdInBlockSizePrefix_0;
    (&srt_3)->inBlockDestOffs_0 = globalParams_0->ZstdInBlockDestOffs_0;
    (&srt_3)->inDecompressedSequenceLLen_0 = globalParams_0->ZstdInDecompressedSequenceLLen_0;
    (&srt_3)->inDecompressedSequenceMLen_0 = globalParams_0->ZstdInDecompressedSequenceMLen_0;
    (&srt_3)->inDecompressedSequenceOffs_0 = globalParams_0->ZstdInDecompressedSequenceOffs_0;
    (&srt_3)->inGlobalBlockIndexPerCmpBlock_0 = globalParams_0->ZstdInGlobalBlockIndexPerCmpBlock_0;
    (&srt_3)->inPerSeqStreamSeqStart_0 = globalParams_0->ZstdInPerSeqStreamSeqStart_0;
    (&srt_3)->inCompressedBlocks_0 = globalParams_0->ZstdInCompressedBlocks_0;
    (&srt_3)->inUnCompressedFramesRefs_0 = globalParams_0->ZstdInUnCompressedFramesRefs_0;
    (&srt_3)->inoutFrameStatus_0 = globalParams_0->ZstdInOutFrameStatus_0;
    zstdgpu_ShaderEntry_ExecuteSequences_0(&srt_3, _S283, _S282);
    return;
}

