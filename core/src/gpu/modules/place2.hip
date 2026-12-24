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

struct place_copy_0
{
    uint source_0;
    uint sourceRow_0;
    uint sourceStep_0;
    uint destination_0;
    uint destinationRow_0;
    uint destinationStep_0;
    uint width_0;
    uint rows_0;
};

struct GlobalParams_0
{
    StructuredBuffer<ushort> source_1;
    StructuredBuffer<place_copy_0> copies_0;
    RWStructuredBuffer<ushort> target_0;
};

extern "C" { __constant__ GlobalParams_0 SLANG_globalParams; }
#define globalParams_0 (&SLANG_globalParams)
static __device__ place_copy_0 slang_ldg_0(place_copy_0 * ptr_0)
{
    uint _S1 = __ldg(&ptr_0->source_0);
    uint _S2 = __ldg(&ptr_0->sourceRow_0);
    uint _S3 = __ldg(&ptr_0->sourceStep_0);
    uint _S4 = __ldg(&ptr_0->destination_0);
    uint _S5 = __ldg(&ptr_0->destinationRow_0);
    uint _S6 = __ldg(&ptr_0->destinationStep_0);
    uint _S7 = __ldg(&ptr_0->width_0);
    uint _S8 = __ldg(&ptr_0->rows_0);
    place_copy_0 _S9 = { _S1, _S2, _S3, _S4, _S5, _S6, _S7, _S8 };
    return _S9;
}

extern "C" __global__ void place()
{
    place_copy_0 _S10 = slang_ldg_0((&(globalParams_0->copies_0)[blockIdx.x]));
    uint _S11 = blockIdx.y * 4U;
    uint _S12 = (U32_min((_S10.rows_0), (_S11 + 4U)));
    uint r_0 = _S11;
    for(;;)
    {
        if(r_0 < _S12)
        {
        }
        else
        {
            break;
        }
        uint _S13 = _S10.source_0 + r_0 * _S10.sourceRow_0;
        uint _S14 = _S10.destination_0 + r_0 * _S10.destinationRow_0;
        uint x_0 = threadIdx.x;
        for(;;)
        {
            if(x_0 < (_S10.width_0))
            {
            }
            else
            {
                break;
            }
            ushort * _S15 = (&(globalParams_0->target_0)[_S14 + x_0 * _S10.destinationStep_0]);
            ushort _S16 = __ldg((&(globalParams_0->source_1)[_S13 + x_0 * _S10.sourceStep_0]));
            *_S15 = _S16;
            x_0 = x_0 + 128U;
        }
        r_0 = r_0 + 1U;
    }
    return;
}

