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

struct zstdgpu_PropagateFseIndex_Consts_0
{
    uint tgOffset_0;
    uint workItemCount_0;
};

struct GlobalParams_0
{
    RWStructuredBuffer<uint> ZstdInOutFseIds_0;
    RWStructuredBuffer<uint> ZstdInOutFseIndexLookback_0;
    StructuredBuffer<zstdgpu_PropagateFseIndex_Consts_0> ZstdConstants_PropagateFseIndex_Buffer_0;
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

static __device__ zstdgpu_PropagateFseIndex_Consts_0 slang_ldg_0(zstdgpu_PropagateFseIndex_Consts_0 * ptr_0)
{
    uint _S6 = __ldg(&ptr_0->tgOffset_0);
    uint _S7 = __ldg(&ptr_0->workItemCount_0);
    zstdgpu_PropagateFseIndex_Consts_0 _S8 = { _S6, _S7 };
    return _S8;
}

static __device__ uint zstdgpu_ConvertTo32BitGroupId_0(uint2  groupId_0, uint tgOffset_1)
{
    return tgOffset_1 + (((groupId_0.y) << 15U) + groupId_0.x);
}

static __device__ uint WaveActiveCountBits_0(bool value_1, uint _S9)
{
    uint _S10 = (__popc(__ballot_sync((WaveGetActiveMask_0(_S9)), (value_1))));
    return _S10;
}

static __device__ bool WaveActiveAllTrue_0(bool condition_0, uint _S11)
{
    bool _S12 = ((__all_sync((WaveGetActiveMask_0(_S11)), (condition_0)) != 0));
    return _S12;
}

static __device__ bool WaveIsFirstLane_0(uint _S13)
{
    uint _S14 = WaveGetActiveMask_0(_S13);
    bool _S15 = ((((_S14) & -(_S14)) == (WarpMask(1) << _getLaneId())));
    return _S15;
}

static __device__ uint zstdgpu_Encode31BitLookbackFull_0(uint x_0)
{
    return (x_0 & 2147483647U) | 2147483648U;
}

static __device__ bool WaveActiveAnyTrue_0(bool condition_1, uint _S16)
{
    bool _S17 = ((__any_sync((WaveGetActiveMask_0(_S16)), (condition_1)) != 0));
    return _S17;
}

static __device__ uint zstdgpu_Decode31BitLookbackFlags_0(uint x_1)
{
    return x_1 & 2147483648U;
}

static __device__ uint zstdgpu_Decode31BitLookbackValue_0(uint x_2)
{
    return x_2 & 2147483647U;
}

static __device__ uint zstdgpu_PropagateFseTableIndex_0(RWStructuredBuffer<uint> inoutLookback_0, uint fseIndex_0, uint threadId_0, uint _S18)
{
    uint _S19 = ((warpSize));
    uint _S20 = (U32_min((_S19), (32U)));
    uint _S21 = threadId_0 / _S20;
    uint _S22 = WaveReadLaneFirst_0(_S21, _S18);
    uint _S23 = WaveActiveCountBits_0(true, _S18);
    uint lastLocalIndex_0 = _S23 - 1U;
    bool indexValid_0 = fseIndex_0 < 1073741822U;
    bool _S24 = WaveActiveAllTrue_0(!indexValid_0, _S18);
    uint _S25 = __ballot_sync(_S18, _S24);
    uint _S26;
    if(_S24)
    {
        bool _S27 = WaveIsFirstLane_0(_S25);
        uint _S28 = __ballot_sync(_S25, _S27);
        if(_S27)
        {
            uint _S29 = atomicCAS((&(inoutLookback_0)[_S22]), 0U, zstdgpu_Encode31BitLookbackFull_0(1073741823U));
            uint _S30 = __ballot_sync(_S25, true);
        }
        else
        {
            uint _S31 = __ballot_sync(_S25, true);
        }
        uint _S32 = __ballot_sync(_S18, true);
        _S26 = _S32;
    }
    else
    {
        uint _S33 = __ballot_sync(_S18, true);
        _S26 = _S33;
    }
    bool _S34 = WaveActiveAnyTrue_0(indexValid_0, _S26);
    uint _S35 = __ballot_sync(_S26, _S34);
    uint x_3;
    uint prevBlockIndex_0;
    uint fseIndexPropagated_0;
    bool needsLookback_0;
    if(_S34)
    {
        bool _S36 = _S20 >= 2U;
        uint _S37 = __ballot_sync(_S35, _S36);
        if(_S36)
        {
            uint _S38 = (_getLaneId());
            uint _S39 = WaveReadLaneAt_0(fseIndex_0, int(((_S38 & 4294967294U) | 0U) ^ 0U), _S37);
            uint _S40 = (_getLaneId());
            bool _S41 = bool(_S40 & 1U);
            uint _S42 = __ballot_sync(_S37, _S41);
            if(_S41)
            {
                bool _S43 = fseIndex_0 >= 1073741822U;
                uint _S44 = __ballot_sync(_S42, _S43);
                if(_S43)
                {
                    bool _S45 = _S39 < 1073741822U;
                    uint _S46 = __ballot_sync(_S42, true);
                    needsLookback_0 = _S45;
                    x_3 = _S46;
                }
                else
                {
                    uint _S47 = __ballot_sync(_S42, true);
                    needsLookback_0 = false;
                    x_3 = _S47;
                }
                uint _S48 = __ballot_sync(x_3, needsLookback_0);
                if(needsLookback_0)
                {
                    uint _S49 = __ballot_sync(x_3, true);
                    x_3 = _S39;
                }
                else
                {
                    uint _S50 = __ballot_sync(x_3, true);
                    x_3 = fseIndex_0;
                }
                uint _S51 = __ballot_sync(_S37, true);
            }
            else
            {
                uint _S52 = __ballot_sync(_S37, true);
                x_3 = fseIndex_0;
            }
            uint _S53 = __ballot_sync(_S35, true);
            prevBlockIndex_0 = _S53;
        }
        else
        {
            uint _S54 = __ballot_sync(_S35, true);
            x_3 = fseIndex_0;
            prevBlockIndex_0 = _S54;
        }
        bool _S55 = _S20 >= 4U;
        uint _S56 = __ballot_sync(prevBlockIndex_0, _S55);
        if(_S55)
        {
            uint _S57 = (_getLaneId());
            uint _S58 = WaveReadLaneAt_0(x_3, int(((_S57 & 4294967292U) | 1U) ^ 0U), _S56);
            uint _S59 = (_getLaneId());
            bool _S60 = bool(_S59 & 2U);
            uint _S61 = __ballot_sync(_S56, _S60);
            if(_S60)
            {
                bool _S62 = x_3 >= 1073741822U;
                uint _S63 = __ballot_sync(_S61, _S62);
                if(_S62)
                {
                    bool _S64 = _S58 < 1073741822U;
                    uint _S65 = __ballot_sync(_S61, true);
                    needsLookback_0 = _S64;
                    fseIndexPropagated_0 = _S65;
                }
                else
                {
                    uint _S66 = __ballot_sync(_S61, true);
                    needsLookback_0 = false;
                    fseIndexPropagated_0 = _S66;
                }
                uint _S67 = __ballot_sync(fseIndexPropagated_0, needsLookback_0);
                if(needsLookback_0)
                {
                    uint _S68 = __ballot_sync(fseIndexPropagated_0, true);
                    x_3 = _S58;
                }
                else
                {
                    uint _S69 = __ballot_sync(fseIndexPropagated_0, true);
                }
                uint _S70 = __ballot_sync(_S56, true);
            }
            else
            {
                uint _S71 = __ballot_sync(_S56, true);
            }
            uint _S72 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S72;
        }
        else
        {
            uint _S73 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S73;
        }
        bool _S74 = _S20 >= 8U;
        uint _S75 = __ballot_sync(prevBlockIndex_0, _S74);
        if(_S74)
        {
            uint _S76 = (_getLaneId());
            uint _S77 = WaveReadLaneAt_0(x_3, int(((_S76 & 4294967288U) | 3U) ^ 0U), _S75);
            uint _S78 = (_getLaneId());
            bool _S79 = bool(_S78 & 4U);
            uint _S80 = __ballot_sync(_S75, _S79);
            if(_S79)
            {
                bool _S81 = x_3 >= 1073741822U;
                uint _S82 = __ballot_sync(_S80, _S81);
                if(_S81)
                {
                    bool _S83 = _S77 < 1073741822U;
                    uint _S84 = __ballot_sync(_S80, true);
                    needsLookback_0 = _S83;
                    fseIndexPropagated_0 = _S84;
                }
                else
                {
                    uint _S85 = __ballot_sync(_S80, true);
                    needsLookback_0 = false;
                    fseIndexPropagated_0 = _S85;
                }
                uint _S86 = __ballot_sync(fseIndexPropagated_0, needsLookback_0);
                if(needsLookback_0)
                {
                    uint _S87 = __ballot_sync(fseIndexPropagated_0, true);
                    x_3 = _S77;
                }
                else
                {
                    uint _S88 = __ballot_sync(fseIndexPropagated_0, true);
                }
                uint _S89 = __ballot_sync(_S75, true);
            }
            else
            {
                uint _S90 = __ballot_sync(_S75, true);
            }
            uint _S91 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S91;
        }
        else
        {
            uint _S92 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S92;
        }
        bool _S93 = _S20 >= 16U;
        uint _S94 = __ballot_sync(prevBlockIndex_0, _S93);
        if(_S93)
        {
            uint _S95 = (_getLaneId());
            uint _S96 = WaveReadLaneAt_0(x_3, int(((_S95 & 4294967280U) | 7U) ^ 0U), _S94);
            uint _S97 = (_getLaneId());
            bool _S98 = bool(_S97 & 8U);
            uint _S99 = __ballot_sync(_S94, _S98);
            if(_S98)
            {
                bool _S100 = x_3 >= 1073741822U;
                uint _S101 = __ballot_sync(_S99, _S100);
                if(_S100)
                {
                    bool _S102 = _S96 < 1073741822U;
                    uint _S103 = __ballot_sync(_S99, true);
                    needsLookback_0 = _S102;
                    fseIndexPropagated_0 = _S103;
                }
                else
                {
                    uint _S104 = __ballot_sync(_S99, true);
                    needsLookback_0 = false;
                    fseIndexPropagated_0 = _S104;
                }
                uint _S105 = __ballot_sync(fseIndexPropagated_0, needsLookback_0);
                if(needsLookback_0)
                {
                    uint _S106 = __ballot_sync(fseIndexPropagated_0, true);
                    x_3 = _S96;
                }
                else
                {
                    uint _S107 = __ballot_sync(fseIndexPropagated_0, true);
                }
                uint _S108 = __ballot_sync(_S94, true);
            }
            else
            {
                uint _S109 = __ballot_sync(_S94, true);
            }
            uint _S110 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S110;
        }
        else
        {
            uint _S111 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S111;
        }
        bool _S112 = _S20 >= 32U;
        uint _S113 = __ballot_sync(prevBlockIndex_0, _S112);
        if(_S112)
        {
            uint _S114 = (_getLaneId());
            uint _S115 = WaveReadLaneAt_0(x_3, int(((_S114 & 4294967264U) | 15U) ^ 0U), _S113);
            uint _S116 = (_getLaneId());
            bool _S117 = bool(_S116 & 16U);
            uint _S118 = __ballot_sync(_S113, _S117);
            if(_S117)
            {
                bool _S119 = x_3 >= 1073741822U;
                uint _S120 = __ballot_sync(_S118, _S119);
                if(_S119)
                {
                    bool _S121 = _S115 < 1073741822U;
                    uint _S122 = __ballot_sync(_S118, true);
                    needsLookback_0 = _S121;
                    fseIndexPropagated_0 = _S122;
                }
                else
                {
                    uint _S123 = __ballot_sync(_S118, true);
                    needsLookback_0 = false;
                    fseIndexPropagated_0 = _S123;
                }
                uint _S124 = __ballot_sync(fseIndexPropagated_0, needsLookback_0);
                if(needsLookback_0)
                {
                    uint _S125 = __ballot_sync(fseIndexPropagated_0, true);
                    x_3 = _S115;
                }
                else
                {
                    uint _S126 = __ballot_sync(fseIndexPropagated_0, true);
                }
                uint _S127 = __ballot_sync(_S113, true);
            }
            else
            {
                uint _S128 = __ballot_sync(_S113, true);
            }
            uint _S129 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S129;
        }
        else
        {
            uint _S130 = __ballot_sync(prevBlockIndex_0, true);
            prevBlockIndex_0 = _S130;
        }
        uint _S131 = WaveReadLaneAt_0(x_3, int(lastLocalIndex_0), prevBlockIndex_0);
        bool _S132 = WaveIsFirstLane_0(prevBlockIndex_0);
        uint _S133 = __ballot_sync(prevBlockIndex_0, _S132);
        if(_S132)
        {
            uint _S134 = atomicCAS((&(inoutLookback_0)[_S22]), 0U, zstdgpu_Encode31BitLookbackFull_0(_S131));
            uint _S135 = __ballot_sync(prevBlockIndex_0, true);
        }
        else
        {
            uint _S136 = __ballot_sync(prevBlockIndex_0, true);
        }
        uint _S137 = __ballot_sync(_S26, true);
        _S26 = _S137;
    }
    else
    {
        uint _S138 = __ballot_sync(_S26, true);
        _S26 = _S138;
    }
    bool _S139 = fseIndex_0 != 1073741823U;
    uint _S140 = __ballot_sync(_S26, _S139);
    if(_S139)
    {
        uint _S141 = WaveReadLaneFirst_0(fseIndex_0, _S140);
        bool _S142 = _S141 == 1073741822U;
        uint _S143 = __ballot_sync(_S26, true);
        needsLookback_0 = _S142;
        _S26 = _S143;
    }
    else
    {
        uint _S144 = __ballot_sync(_S26, true);
        needsLookback_0 = false;
        _S26 = _S144;
    }
    bool _S145 = WaveActiveAnyTrue_0(needsLookback_0, _S26);
    bool _S146 = 0U != _S22;
    uint _S147 = __ballot_sync(_S26, _S146);
    bool needsLookbackLoop_0;
    if(_S146)
    {
        uint _S148 = __ballot_sync(_S26, true);
        needsLookbackLoop_0 = _S145;
        _S26 = _S148;
    }
    else
    {
        uint _S149 = __ballot_sync(_S26, true);
        needsLookbackLoop_0 = false;
        _S26 = _S149;
    }
    uint _S150 = __ballot_sync(_S26, needsLookbackLoop_0);
    if(needsLookbackLoop_0)
    {
        bool _S151 = WaveIsFirstLane_0(_S150);
        uint _S152 = __ballot_sync(_S150, _S151);
        if(_S151)
        {
            uint _S153 = _S22 - 1U;
            needsLookbackLoop_0 = _S145;
            x_3 = fseIndex_0;
            prevBlockIndex_0 = _S153;
            fseIndexPropagated_0 = _S152;
            for(;;)
            {
                uint _S154 = 0U;
                uint _S155 = __ballot_sync(fseIndexPropagated_0, needsLookbackLoop_0);
                if(needsLookbackLoop_0)
                {
                    uint _S156 = __ballot_sync(fseIndexPropagated_0, true);
                    _S154 = _S156;
                }
                else
                {
                    uint _S157 = __ballot_sync(fseIndexPropagated_0, false);
                    uint _S158 = __ballot_sync(_S152, true);
                    break;
                }
                uint lookbackIndex_0 = atomicAdd((&(inoutLookback_0)[prevBlockIndex_0]), 0U);
                bool _S159 = (zstdgpu_Decode31BitLookbackFlags_0(lookbackIndex_0)) > 0U;
                uint _S160 = __ballot_sync(_S154, _S159);
                bool needsLookbackLoop_1;
                if(_S159)
                {
                    uint maskedLookbackIndex_0 = zstdgpu_Decode31BitLookbackValue_0(lookbackIndex_0);
                    bool _S161 = maskedLookbackIndex_0 == 1073741823U;
                    uint _S162 = __ballot_sync(_S160, _S161);
                    uint fseTableIndexLookback_0;
                    uint prevBlockIndex_1;
                    if(_S161)
                    {
                        bool _S163 = prevBlockIndex_0 == 0U;
                        uint _S164 = __ballot_sync(_S162, _S163);
                        if(_S163)
                        {
                            uint _S165 = __ballot_sync(_S162, true);
                            needsLookbackLoop_1 = false;
                            fseTableIndexLookback_0 = prevBlockIndex_0;
                        }
                        else
                        {
                            uint prevBlockIndex_2 = prevBlockIndex_0 - 1U;
                            uint _S166 = __ballot_sync(_S162, true);
                            needsLookbackLoop_1 = needsLookbackLoop_0;
                            fseTableIndexLookback_0 = prevBlockIndex_2;
                        }
                        uint _S167 = __ballot_sync(_S160, true);
                        uint _S168 = fseTableIndexLookback_0;
                        fseTableIndexLookback_0 = x_3;
                        prevBlockIndex_1 = _S168;
                    }
                    else
                    {
                        uint _S169 = __ballot_sync(_S160, true);
                        needsLookbackLoop_1 = false;
                        fseTableIndexLookback_0 = maskedLookbackIndex_0;
                        prevBlockIndex_1 = prevBlockIndex_0;
                    }
                    uint _S170 = __ballot_sync(_S154, true);
                    x_3 = fseTableIndexLookback_0;
                    prevBlockIndex_0 = prevBlockIndex_1;
                    fseIndexPropagated_0 = _S170;
                }
                else
                {
                    uint _S171 = __ballot_sync(_S154, true);
                    needsLookbackLoop_1 = needsLookbackLoop_0;
                    fseIndexPropagated_0 = _S171;
                }
                needsLookbackLoop_0 = needsLookbackLoop_1;
            }
            uint _S172 = __ballot_sync(_S150, true);
            prevBlockIndex_0 = _S172;
        }
        else
        {
            uint _S173 = __ballot_sync(_S150, true);
            x_3 = fseIndex_0;
            prevBlockIndex_0 = _S173;
        }
        uint _S174 = WaveReadLaneFirst_0(x_3, prevBlockIndex_0);
        uint _S175 = __ballot_sync(prevBlockIndex_0, needsLookback_0);
        if(needsLookback_0)
        {
            bool _S176 = WaveIsFirstLane_0(_S175);
            uint _S177 = __ballot_sync(_S175, _S176);
            if(_S176)
            {
                uint _S178 = __ballot_sync(_S175, true);
                fseIndexPropagated_0 = _S174;
            }
            else
            {
                uint _S179 = __ballot_sync(_S175, true);
                fseIndexPropagated_0 = fseIndex_0;
            }
            uint _S180 = __ballot_sync(prevBlockIndex_0, true);
        }
        else
        {
            uint _S181 = __ballot_sync(prevBlockIndex_0, true);
            fseIndexPropagated_0 = fseIndex_0;
        }
        uint _S182 = __ballot_sync(_S26, true);
        _S26 = _S182;
    }
    else
    {
        uint _S183 = __ballot_sync(_S26, true);
        fseIndexPropagated_0 = fseIndex_0;
        _S26 = _S183;
    }
    bool needPropagateAcrossWave_0 = fseIndexPropagated_0 == 1073741822U;
    bool _S184 = WaveActiveAnyTrue_0(needPropagateAcrossWave_0, _S26);
    uint _S185 = __ballot_sync(_S26, _S184);
    if(_S184)
    {
        bool _S186 = _S20 >= 2U;
        uint _S187 = __ballot_sync(_S185, _S186);
        if(_S186)
        {
            uint _S188 = (_getLaneId());
            uint _S189 = WaveReadLaneAt_0(fseIndexPropagated_0, int(((_S188 & 4294967294U) | 0U) ^ 0U), _S187);
            uint _S190 = (_getLaneId());
            bool _S191 = bool(_S190 & 1U);
            uint _S192 = __ballot_sync(_S187, _S191);
            if(_S191)
            {
                bool _S193 = fseIndexPropagated_0 >= 1073741822U;
                uint _S194 = __ballot_sync(_S192, _S193);
                if(_S193)
                {
                    bool _S195 = _S189 < 1073741822U;
                    uint _S196 = __ballot_sync(_S192, true);
                    needsLookback_0 = _S195;
                    _S26 = _S196;
                }
                else
                {
                    uint _S197 = __ballot_sync(_S192, true);
                    needsLookback_0 = false;
                    _S26 = _S197;
                }
                uint _S198 = __ballot_sync(_S26, needsLookback_0);
                if(needsLookback_0)
                {
                    uint _S199 = __ballot_sync(_S26, true);
                    x_3 = _S189;
                }
                else
                {
                    uint _S200 = __ballot_sync(_S26, true);
                    x_3 = fseIndexPropagated_0;
                }
                uint _S201 = __ballot_sync(_S187, true);
            }
            else
            {
                uint _S202 = __ballot_sync(_S187, true);
                x_3 = fseIndexPropagated_0;
            }
            uint _S203 = __ballot_sync(_S185, true);
            _S26 = _S203;
        }
        else
        {
            uint _S204 = __ballot_sync(_S185, true);
            x_3 = fseIndexPropagated_0;
            _S26 = _S204;
        }
        bool _S205 = _S20 >= 4U;
        uint _S206 = __ballot_sync(_S26, _S205);
        if(_S205)
        {
            uint _S207 = (_getLaneId());
            uint _S208 = WaveReadLaneAt_0(x_3, int(((_S207 & 4294967292U) | 1U) ^ 0U), _S206);
            uint _S209 = (_getLaneId());
            bool _S210 = bool(_S209 & 2U);
            uint _S211 = __ballot_sync(_S206, _S210);
            if(_S210)
            {
                bool _S212 = x_3 >= 1073741822U;
                uint _S213 = __ballot_sync(_S211, _S212);
                if(_S212)
                {
                    bool _S214 = _S208 < 1073741822U;
                    uint _S215 = __ballot_sync(_S211, true);
                    needsLookback_0 = _S214;
                    prevBlockIndex_0 = _S215;
                }
                else
                {
                    uint _S216 = __ballot_sync(_S211, true);
                    needsLookback_0 = false;
                    prevBlockIndex_0 = _S216;
                }
                uint _S217 = __ballot_sync(prevBlockIndex_0, needsLookback_0);
                if(needsLookback_0)
                {
                    uint _S218 = __ballot_sync(prevBlockIndex_0, true);
                    x_3 = _S208;
                }
                else
                {
                    uint _S219 = __ballot_sync(prevBlockIndex_0, true);
                }
                uint _S220 = __ballot_sync(_S206, true);
            }
            else
            {
                uint _S221 = __ballot_sync(_S206, true);
            }
            uint _S222 = __ballot_sync(_S26, true);
            _S26 = _S222;
        }
        else
        {
            uint _S223 = __ballot_sync(_S26, true);
            _S26 = _S223;
        }
        bool _S224 = _S20 >= 8U;
        uint _S225 = __ballot_sync(_S26, _S224);
        if(_S224)
        {
            uint _S226 = (_getLaneId());
            uint _S227 = WaveReadLaneAt_0(x_3, int(((_S226 & 4294967288U) | 3U) ^ 0U), _S225);
            uint _S228 = (_getLaneId());
            bool _S229 = bool(_S228 & 4U);
            uint _S230 = __ballot_sync(_S225, _S229);
            if(_S229)
            {
                bool _S231 = x_3 >= 1073741822U;
                uint _S232 = __ballot_sync(_S230, _S231);
                if(_S231)
                {
                    bool _S233 = _S227 < 1073741822U;
                    uint _S234 = __ballot_sync(_S230, true);
                    needsLookback_0 = _S233;
                    prevBlockIndex_0 = _S234;
                }
                else
                {
                    uint _S235 = __ballot_sync(_S230, true);
                    needsLookback_0 = false;
                    prevBlockIndex_0 = _S235;
                }
                uint _S236 = __ballot_sync(prevBlockIndex_0, needsLookback_0);
                if(needsLookback_0)
                {
                    uint _S237 = __ballot_sync(prevBlockIndex_0, true);
                    x_3 = _S227;
                }
                else
                {
                    uint _S238 = __ballot_sync(prevBlockIndex_0, true);
                }
                uint _S239 = __ballot_sync(_S225, true);
            }
            else
            {
                uint _S240 = __ballot_sync(_S225, true);
            }
            uint _S241 = __ballot_sync(_S26, true);
            _S26 = _S241;
        }
        else
        {
            uint _S242 = __ballot_sync(_S26, true);
            _S26 = _S242;
        }
        bool _S243 = _S20 >= 16U;
        uint _S244 = __ballot_sync(_S26, _S243);
        if(_S243)
        {
            uint _S245 = (_getLaneId());
            uint _S246 = WaveReadLaneAt_0(x_3, int(((_S245 & 4294967280U) | 7U) ^ 0U), _S244);
            uint _S247 = (_getLaneId());
            bool _S248 = bool(_S247 & 8U);
            uint _S249 = __ballot_sync(_S244, _S248);
            if(_S248)
            {
                bool _S250 = x_3 >= 1073741822U;
                uint _S251 = __ballot_sync(_S249, _S250);
                if(_S250)
                {
                    bool _S252 = _S246 < 1073741822U;
                    uint _S253 = __ballot_sync(_S249, true);
                    needsLookback_0 = _S252;
                    prevBlockIndex_0 = _S253;
                }
                else
                {
                    uint _S254 = __ballot_sync(_S249, true);
                    needsLookback_0 = false;
                    prevBlockIndex_0 = _S254;
                }
                uint _S255 = __ballot_sync(prevBlockIndex_0, needsLookback_0);
                if(needsLookback_0)
                {
                    uint _S256 = __ballot_sync(prevBlockIndex_0, true);
                    x_3 = _S246;
                }
                else
                {
                    uint _S257 = __ballot_sync(prevBlockIndex_0, true);
                }
                uint _S258 = __ballot_sync(_S244, true);
            }
            else
            {
                uint _S259 = __ballot_sync(_S244, true);
            }
            uint _S260 = __ballot_sync(_S26, true);
            _S26 = _S260;
        }
        else
        {
            uint _S261 = __ballot_sync(_S26, true);
            _S26 = _S261;
        }
        bool _S262 = _S20 >= 32U;
        uint _S263 = __ballot_sync(_S26, _S262);
        if(_S262)
        {
            uint _S264 = (_getLaneId());
            uint _S265 = WaveReadLaneAt_0(x_3, int(((_S264 & 4294967264U) | 15U) ^ 0U), _S263);
            uint _S266 = (_getLaneId());
            bool _S267 = bool(_S266 & 16U);
            uint _S268 = __ballot_sync(_S263, _S267);
            if(_S267)
            {
                if(x_3 >= 1073741822U)
                {
                    needsLookback_0 = _S265 < 1073741822U;
                }
                else
                {
                    needsLookback_0 = false;
                }
                if(needsLookback_0)
                {
                    x_3 = _S265;
                }
            }
        }
        if(needPropagateAcrossWave_0)
        {
            fseIndexPropagated_0 = x_3;
        }
    }
    return fseIndexPropagated_0;
}

struct zstdgpu_PropagateFseIndex_SRT_0
{
    RWStructuredBuffer<uint> inoutFseIds_0;
    RWStructuredBuffer<uint> inoutFseIndexLookback_0;
    uint tgOffset_2;
    uint workItemCount_1;
};

extern "C" __global__ void PropagateFseIndex()
{
    uint _S269 = 0U;
    uint2  _S270 = uint2 {blockIdx.x, blockIdx.y};
    uint _S271 = threadIdx.x;
    uint _S272 = __ballot_sync(4294967295U, true);
    zstdgpu_PropagateFseIndex_SRT_0 srt_0;
    (&srt_0)->inoutFseIds_0 = globalParams_0->ZstdInOutFseIds_0;
    (&srt_0)->inoutFseIndexLookback_0 = globalParams_0->ZstdInOutFseIndexLookback_0;
    zstdgpu_PropagateFseIndex_Consts_0 _S273 = slang_ldg_0((&(globalParams_0->ZstdConstants_PropagateFseIndex_Buffer_0)[int(0)]));
    (&srt_0)->tgOffset_2 = _S273.tgOffset_0;
    zstdgpu_PropagateFseIndex_Consts_0 _S274 = slang_ldg_0((&(globalParams_0->ZstdConstants_PropagateFseIndex_Buffer_0)[int(0)]));
    (&srt_0)->workItemCount_1 = _S274.workItemCount_0;
    uint i_0 = zstdgpu_ConvertTo32BitGroupId_0(_S270, _S273.tgOffset_0) * 32U + _S271;
    bool _S275 = i_0 >= (_S274.workItemCount_0);
    uint _S276 = __ballot_sync(_S272, _S275);
    if(_S275)
    {
        return;
    }
    else
    {
        uint _S277 = __ballot_sync(_S272, true);
        _S269 = _S277;
    }
    uint * _S278 = (&((&srt_0)->inoutFseIds_0)[i_0]);
    uint _S279 = zstdgpu_PropagateFseTableIndex_0((&srt_0)->inoutFseIndexLookback_0, *(&((&srt_0)->inoutFseIds_0)[i_0]), i_0, _S269);
    *_S278 = _S279;
    return;
}

