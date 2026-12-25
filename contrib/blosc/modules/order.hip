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

struct Job_0
{
    uint source_0;
    uint destination_0;
    uint elements_0;
    uint elementBytes_0;
    uint first_0;
    uint count_0;
    uint bits_0;
    uint reserved_0;
};

struct GlobalParams_0
{
    StructuredBuffer<uchar> from_0;
    StructuredBuffer<Job_0> jobs_0;
    RWStructuredBuffer<uchar> to_0;
};

extern "C" { __constant__ GlobalParams_0 SLANG_globalParams; }
#define globalParams_0 (&SLANG_globalParams)
static __device__ Job_0 slang_ldg_0(Job_0 * ptr_0)
{
    uint _S1 = __ldg(&ptr_0->source_0);
    uint _S2 = __ldg(&ptr_0->destination_0);
    uint _S3 = __ldg(&ptr_0->elements_0);
    uint _S4 = __ldg(&ptr_0->elementBytes_0);
    uint _S5 = __ldg(&ptr_0->first_0);
    uint _S6 = __ldg(&ptr_0->count_0);
    uint _S7 = __ldg(&ptr_0->bits_0);
    uint _S8 = __ldg(&ptr_0->reserved_0);
    Job_0 _S9 = { _S1, _S2, _S3, _S4, _S5, _S6, _S7, _S8 };
    return _S9;
}

static __device__ uint turn_0(uint rows_0)
{
    uint t_0 = (rows_0 ^ (rows_0 >> int(7))) & 11141290U;
    uint _S10 = rows_0 ^ (t_0 ^ (t_0 << int(7)));
    uint t_1 = (_S10 ^ (_S10 >> int(14))) & 52428U;
    return (_S10 ^ t_1) ^ (t_1 << int(14));
}

static __device__ void place_0(Job_0 * job_0, uint lane_0)
{
    uint index_0;
    uint _S11 = job_0->first_0 + job_0->count_0;
    uint _S12 = job_0->elements_0;
    uint _S13 = job_0->elements_0 / 8U;
    uint at_0 = job_0->first_0 + lane_0 * 8U;
    for(;;)
    {
        if(at_0 < _S11)
        {
        }
        else
        {
            break;
        }
        uint b_0 = 0U;
        for(;;)
        {
            uint _S14 = job_0->elementBytes_0;
            if(b_0 < (job_0->elementBytes_0))
            {
            }
            else
            {
                break;
            }
            uint _S15 = job_0->source_0 + b_0 * _S12;
            uint i_0 = 0U;
            uint low_0 = 0U;
            uint high_0 = 0U;
            for(;;)
            {
                if(i_0 < 8U)
                {
                }
                else
                {
                    break;
                }
                if((job_0->bits_0) != 0U)
                {
                    index_0 = at_0 / 8U + i_0 * _S13;
                }
                else
                {
                    index_0 = (U32_min((at_0 + i_0), (_S11 - 1U)));
                }
                uchar _S16 = __ldg((&(globalParams_0->from_0)[_S15 + index_0]));
                uint value_0 = uint(_S16) << (i_0 % 4U * 8U);
                if(i_0 < 4U)
                {
                    low_0 = low_0 | value_0;
                }
                else
                {
                    high_0 = high_0 | value_0;
                }
                i_0 = i_0 + 1U;
            }
            uint high_1;
            if((job_0->bits_0) != 0U)
            {
                uint low_1 = turn_0(low_0);
                uint high_2 = turn_0(high_0);
                uint t_2 = (low_1 ^ (high_2 << int(4))) & 4042322160U;
                uint high_3 = high_2 ^ (t_2 >> int(4));
                index_0 = low_1 ^ t_2;
                high_1 = high_3;
            }
            else
            {
                index_0 = low_0;
                high_1 = high_0;
            }
            uint _S17 = job_0->destination_0 + at_0 * _S14 + b_0;
            uint i_1 = 0U;
            for(;;)
            {
                bool _S18;
                if(i_1 < 8U)
                {
                    _S18 = (at_0 + i_1) < _S11;
                }
                else
                {
                    _S18 = false;
                }
                if(_S18)
                {
                }
                else
                {
                    break;
                }
                uchar * _S19 = (&(globalParams_0->to_0)[_S17 + i_1 * _S14]);
                uint _S20;
                if(i_1 < 4U)
                {
                    _S20 = index_0;
                }
                else
                {
                    _S20 = high_1;
                }
                *_S19 = uchar(_S20 >> (i_1 % 4U * 8U));
                i_1 = i_1 + 1U;
            }
            b_0 = b_0 + 1U;
        }
        at_0 = at_0 + 256U;
    }
    return;
}

extern "C" __global__ void copy_bytes()
{
    uint _S21 = (threadIdx.z * blockDim.y + threadIdx.y) * blockDim.x + threadIdx.x;
    Job_0 _S22 = slang_ldg_0((&(globalParams_0->jobs_0)[int(0)]));
    Job_0 job_1 = _S22;
    uint _S23 = blockIdx.x * 16384U;
    (&job_1)->first_0 = _S23;
    if(_S23 >= ((&job_1)->elements_0))
    {
        return;
    }
    (&job_1)->count_0 = (U32_min((16384U), ((&job_1)->elements_0 - (&job_1)->first_0)));
    Job_0 _S24 = job_1;
    place_0(&_S24, _S21);
    return;
}

extern "C" __global__ void order_blocks()
{
    uint _S25 = (threadIdx.z * blockDim.y + threadIdx.y) * blockDim.x + threadIdx.x;
    Job_0 _S26 = slang_ldg_0((&(globalParams_0->jobs_0)[blockIdx.x]));
    Job_0 _S27 = _S26;
    place_0(&_S27, _S25);
    return;
}

