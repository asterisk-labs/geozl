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

struct zs_Range_0
{
    uint offs_0;
    uint size_0;
};

struct zs_CheckChecksums_Consts_0
{
    uint frameCount_0;
};

struct GlobalParams_0
{
    StructuredBuffer<uint> ZsCompressedData_0;
    StructuredBuffer<zs_Range_0> ZsFramesRefs_0;
    StructuredBuffer<uint> ZsUnCompressedFramesData_0;
    StructuredBuffer<zs_Range_0> ZsUnCompressedFramesRefs_0;
    StructuredBuffer<uint> ZsFrameInfo_0;
    RWStructuredBuffer<uint> ZsFrameStatus_0;
    StructuredBuffer<zs_CheckChecksums_Consts_0> ZsConsts_0;
};

extern "C" { __constant__ GlobalParams_0 SLANG_globalParams; }
#define globalParams_0 (&SLANG_globalParams)
static __device__ zs_CheckChecksums_Consts_0 slang_ldg_0(zs_CheckChecksums_Consts_0 * ptr_0)
{
    uint _S1 = __ldg(&ptr_0->frameCount_0);
    zs_CheckChecksums_Consts_0 _S2 = { _S1 };
    return _S2;
}

static __device__ zs_Range_0 slang_ldg_1(zs_Range_0 * ptr_1)
{
    uint _S3 = __ldg(&ptr_1->offs_0);
    uint _S4 = __ldg(&ptr_1->size_0);
    zs_Range_0 _S5 = { _S3, _S4 };
    return _S5;
}

static __device__ uint zs_Content32_0(uint pos_0)
{
    uint shift_0 = (pos_0 & 3U) * 8U;
    uint _S6 = pos_0 >> 2U;
    uint _S7 = __ldg((&(globalParams_0->ZsUnCompressedFramesData_0)[_S6]));
    if(shift_0 == 0U)
    {
        return _S7;
    }
    uint _S8 = _S7 >> shift_0;
    uint _S9 = __ldg((&(globalParams_0->ZsUnCompressedFramesData_0)[_S6 + 1U]));
    return _S8 | (_S9 << (32U - shift_0));
}

static __device__ ulonglong zs_Content64_0(uint pos_1)
{
    return ulonglong(zs_Content32_0(pos_1)) | (ulonglong(zs_Content32_0(pos_1 + 4U)) << 32U);
}

static __device__ ulonglong zs_Turn_0(ulonglong x_0, uint bits_0)
{
    return (x_0 << bits_0) | (x_0 >> (64U - bits_0));
}

static __device__ ulonglong zs_Round_0(ulonglong sum_0, ulonglong word_0)
{
    return zs_Turn_0(sum_0 + word_0 * 14029467366897019727ULL, 31U) * 11400714785074694791ULL;
}

__device__ __shared__ FixedArray<ulonglong, 32>  zs_Sum_0;

extern "C" __global__ void CheckChecksums()
{
    uint _S10 = (threadIdx.z * blockDim.y + threadIdx.y) * blockDim.x + threadIdx.x;
    uint frame_0 = blockIdx.x * 8U + (_S10 >> 2U);
    uint part_0 = _S10 & 3U;
    zs_CheckChecksums_Consts_0 _S11 = slang_ldg_0((&(globalParams_0->ZsConsts_0)[int(0)]));
    bool busy_0;
    if(frame_0 < (_S11.frameCount_0))
    {
        uint _S12 = __ldg((&(globalParams_0->ZsFrameInfo_0)[frame_0]));
        if((_S12 & 2147483648U) != 0U)
        {
            busy_0 = (*(&(globalParams_0->ZsFrameStatus_0)[frame_0])) == 0U;
        }
        else
        {
            busy_0 = false;
        }
    }
    else
    {
        busy_0 = false;
    }
    uint end_0;
    uint pos_2;
    if(busy_0)
    {
        zs_Range_0 _S13 = slang_ldg_1((&(globalParams_0->ZsUnCompressedFramesRefs_0)[frame_0]));
        zs_Range_0 _S14 = slang_ldg_1((&(globalParams_0->ZsUnCompressedFramesRefs_0)[frame_0]));
        end_0 = _S13.offs_0 + _S14.size_0;
        pos_2 = _S13.offs_0;
    }
    else
    {
        end_0 = 0U;
        pos_2 = 0U;
    }
    uint size_1 = end_0 - pos_2;
    uint stripes_0 = pos_2 + (size_1 & 4294967264U);
    bool _S15 = part_0 == 0U;
    ulonglong sum_1;
    if(_S15)
    {
        sum_1 = 6983438078262162902ULL;
    }
    else
    {
        sum_1 = 0ULL;
    }
    if(part_0 == 1U)
    {
        sum_1 = 14029467366897019727ULL;
    }
    if(part_0 == 3U)
    {
        sum_1 = 7046029288634856825ULL;
    }
    uint at_0 = pos_2 + part_0 * 8U;
    for(;;)
    {
        if(at_0 < stripes_0)
        {
        }
        else
        {
            break;
        }
        ulonglong _S16 = zs_Round_0(sum_1, zs_Content64_0(at_0));
        uint at_1 = at_0 + 32U;
        sum_1 = _S16;
        at_0 = at_1;
    }
    (*&zs_Sum_0)[_S10] = sum_1;
    __syncthreads();
    if(busy_0)
    {
        busy_0 = _S15;
    }
    else
    {
        busy_0 = false;
    }
    if(busy_0)
    {
        uint stored_0;
        ulonglong hash_0;
        if(size_1 >= 32U)
        {
            ulonglong _S17 = zs_Turn_0((*&zs_Sum_0)[_S10], 1U) + zs_Turn_0((*&zs_Sum_0)[_S10 + 1U], 7U) + zs_Turn_0((*&zs_Sum_0)[_S10 + 2U], 12U) + zs_Turn_0((*&zs_Sum_0)[_S10 + 3U], 18U);
            stored_0 = 0U;
            hash_0 = _S17;
            for(;;)
            {
                if(stored_0 < 4U)
                {
                }
                else
                {
                    break;
                }
                ulonglong _S18 = (hash_0 ^ (zs_Round_0(0ULL, (*&zs_Sum_0)[_S10 + stored_0]))) * 11400714785074694791ULL + 9650029242287828579ULL;
                stored_0 = stored_0 + 1U;
                hash_0 = _S18;
            }
        }
        else
        {
            hash_0 = 2870177450012600261ULL;
        }
        ulonglong hash_1 = hash_0 + ulonglong(size_1);
        pos_2 = stripes_0;
        hash_0 = hash_1;
        for(;;)
        {
            uint _S19 = pos_2 + 8U;
            if(_S19 <= end_0)
            {
            }
            else
            {
                break;
            }
            ulonglong _S20 = zs_Turn_0(hash_0 ^ (zs_Round_0(0ULL, zs_Content64_0(pos_2))), 27U) * 11400714785074694791ULL + 9650029242287828579ULL;
            pos_2 = _S19;
            hash_0 = _S20;
        }
        uint _S21 = pos_2 + 4U;
        if(_S21 <= end_0)
        {
            ulonglong _S22 = zs_Turn_0(hash_0 ^ (ulonglong(zs_Content32_0(pos_2)) * 11400714785074694791ULL), 23U) * 14029467366897019727ULL + 1609587929392839161ULL;
            pos_2 = _S21;
            hash_0 = _S22;
        }
        for(;;)
        {
            if(pos_2 < end_0)
            {
            }
            else
            {
                break;
            }
            uint _S23 = __ldg((&(globalParams_0->ZsUnCompressedFramesData_0)[pos_2 >> 2U]));
            ulonglong _S24 = zs_Turn_0(hash_0 ^ (ulonglong((_S23 >> ((pos_2 & 3U) * 8U)) & 255U) * 2870177450012600261ULL), 11U) * 11400714785074694791ULL;
            pos_2 = pos_2 + 1U;
            hash_0 = _S24;
        }
        ulonglong hash_2 = (hash_0 ^ (hash_0 >> 33U)) * 14029467366897019727ULL;
        ulonglong hash_3 = (hash_2 ^ (hash_2 >> 29U)) * 1609587929392839161ULL;
        ulonglong hash_4 = hash_3 ^ (hash_3 >> 32U);
        zs_Range_0 _S25 = slang_ldg_1((&(globalParams_0->ZsFramesRefs_0)[frame_0]));
        zs_Range_0 _S26 = slang_ldg_1((&(globalParams_0->ZsFramesRefs_0)[frame_0]));
        uint last_0 = _S25.offs_0 + _S26.size_0 - 4U;
        uint shift_1 = (last_0 & 3U) * 8U;
        uint _S27 = last_0 >> 2U;
        uint _S28 = __ldg((&(globalParams_0->ZsCompressedData_0)[_S27]));
        uint stored_1 = _S28 >> shift_1;
        if(shift_1 != 0U)
        {
            uint _S29 = __ldg((&(globalParams_0->ZsCompressedData_0)[_S27 + 1U]));
            stored_0 = stored_1 | (_S29 << (32U - shift_1));
        }
        else
        {
            stored_0 = stored_1;
        }
        if(uint(hash_4) != stored_0)
        {
            *(&(globalParams_0->ZsFrameStatus_0)[frame_0]) = 2692349979U;
        }
    }
    return;
}

