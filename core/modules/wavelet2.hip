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
// What the kernels of wavelet.slang use and the HIP prelude does not have.

typedef __UINT16_TYPE__ uint16_t;
typedef __UINT8_TYPE__ uint8_t;
typedef __INT8_TYPE__ int8_t;
typedef long long longlong;

// No group has more than 256 threads. An Instinct gives a long kernel more
// registers when it knows that, and on a Radeon the compiler only spills.
#ifdef __GFX9__
#undef __global__
#define __global__ __attribute__((global)) __launch_bounds__(256)
#endif

SLANG_CUDA_CALL uint32_t U32_max(uint32_t a, uint32_t b) {
  return a > b ? a : b;
}
SLANG_CUDA_CALL int I32_min(int a, int b) { return a < b ? a : b; }
SLANG_CUDA_CALL int I32_max(int a, int b) { return a > b ? a : b; }
SLANG_CUDA_CALL int I32_abs(int v) { return v < 0 ? -v : v; }
SLANG_CUDA_CALL float F32_min(float a, float b) {
  return __builtin_fminf(a, b);
}
SLANG_CUDA_CALL float F32_max(float a, float b) {
  return __builtin_fmaxf(a, b);
}
SLANG_CUDA_CALL float F32_abs(float v) { return __builtin_fabsf(v); }
SLANG_CUDA_CALL float F32_floor(float v) { return __builtin_floorf(v); }
SLANG_CUDA_CALL uint32_t F32_asuint(float v) {
  return __builtin_bit_cast(uint32_t, v);
}

SLANG_CUDA_CALL int2 make_int2(int v) { return make_int2(v, v); }
SLANG_CUDA_CALL uint2 make_uint2(uint v) { return make_uint2(v, v); }
SLANG_CUDA_CALL int4 make_int4(int v) { return make_int4(v, v, v, v); }

#define __ldg(p) (*(p))
template <typename V>
SLANG_CUDA_CALL auto _slang_vector_get_element_ptr(const V *v, int i)
    -> decltype(v->x + 0) * {
  return (decltype(v->x + 0) *)v + i;
}
template <typename V>
SLANG_CUDA_CALL auto _slang_vector_get_element(V v, int i)
    -> decltype(v.x + 0) {
  return ((const decltype(v.x + 0) *)&v)[i];
}

// The headers of hipRTC check how a vector converts the first time that an
// array has one, which does not compile inside of a __shared__ array.
static_assert(sizeof(FixedArray<int2, 1>) + sizeof(FixedArray<uint2, 1>) +
                      sizeof(FixedArray<int4, 1>) +
                      sizeof(FixedArray<uint4, 1>) ==
                  48,
              "");

struct wavelet_tile_0
{
    int bands_0;
    int components_0;
    int classes_0;
    int depths_0;
    int paddedRows_0;
    int paddedCols_0;
    int rows_0;
    int cols_0;
    uint coefs_0;
    FixedArray<uint, 8>  depthStart_0;
    FixedArray<uint, 44>  scale_0;
    FixedArray<uint, 14>  highStep_0;
    uint lowStep_0;
    uint lowShift_0;
    uint classMix_0;
    uint classMap_0;
    uint cloudHeight_0;
    FixedArray<int, 24>  limits_0;
    FixedArray<uint, 3>  filtered_0;
    FixedArray<uint, 8>  ownFilter_0;
    uint ownTaps_0;
    uint mix_0;
    FixedArray<int, 8>  mean_0;
    int pixelShift_0;
    int minPixel_0;
    int maxPixel_0;
    int aligned_0;
    FixedArray<int, 16>  passes_0;
    FixedArray<int, 16>  shift_0;
    uint refs_0;
    uint window_0;
    uint firstRef_0;
    uint refWeights_0;
    uint reduced_0;
    uint kind_0;
    uint stored_0;
    uint holes_0;
    int repeat_0;
    int top_0;
    int left_0;
    int tensorRows_0;
    int tensorCols_0;
    FixedArray<uint, 8>  plane_0;
};

struct wavelet_strip_0
{
    uint word_0;
    uint bytes_0;
    uint lanes_0;
    uint components_1;
    uint rows_1;
    uint cols_1;
    uint depths_1;
    uint pair_0;
    uint low_0;
    uint tile_0;
    uint index_0;
    uint parts_0;
};

struct wavelet_ref_0
{
    uint plane_1;
    int stride_0;
    int rows_2;
    int cols_2;
    int repeat_1;
    int top_1;
    int left_1;
    int ratio_0;
    int centerRow_0;
    int centerCol_0;
    uint reduced_1;
    int reducedRows_0;
    int reducedCols_0;
};

struct wavelet_tables_0
{
    FixedArray<float4 , 288>  filterTaps_0;
    FixedArray<uint2 , 12288>  buckets_0;
    FixedArray<uint, 290>  weights_0;
    FixedArray<uint, 32>  offsets_0;
    FixedArray<ushort, 5120>  symbols_0;
    FixedArray<ushort, 64>  flags_0;
    FixedArray<ushort, 32>  right_0;
    FixedArray<ushort, 64>  inverse_0;
    FixedArray<char, 252>  signs_0;
};

struct GlobalParams_0
{
    ByteAddressBuffer payload_0;
    RWStructuredBuffer<ushort> output_0;
    RWByteAddressBuffer outputBytes_0;
    StructuredBuffer<ushort> words_0;
    StructuredBuffer<wavelet_tile_0> tiles_0;
    StructuredBuffer<wavelet_strip_0> strips_0;
    StructuredBuffer<int4 > matrices_0;
    StructuredBuffer<uint> ownTaps_1;
    StructuredBuffer<uchar> maps_0;
    StructuredBuffer<wavelet_ref_0> refs_1;
    StructuredBuffer<uint4 > refWeights_1;
    StructuredBuffer<uint> holes_1;
    StructuredBuffer<uint> jobs_0;
    RWStructuredBuffer<uint> status_0;
    StructuredBuffer<wavelet_tables_0> tables_0;
    RWStructuredBuffer<uint> stripStates_0;
    RWStructuredBuffer<uint> levels_0;
    RWStructuredBuffer<ushort> contexts_0;
    RWStructuredBuffer<int> lows_0;
    RWStructuredBuffer<int> samples_0;
    RWStructuredBuffer<ushort> reduced_2;
    RWStructuredBuffer<int> sharedSamples_0;
    RWStructuredBuffer<int4 > samples4_0;
};

extern "C" { __constant__ GlobalParams_0 SLANG_globalParams; }
#define globalParams_0 (&SLANG_globalParams)
struct cloud_passes_0
{
    FixedArray<int, 4>  input_0;
    FixedArray<int, 4>  result_0;
    FixedArray<int, 4>  coef_0;
    int count_0;
    int length_0;
};

static __device__ int times_0(int a_0, int b_0)
{
    return int((longlong(a_0) * longlong(b_0) + 16384LL) >> int(15));
}

static __device__ int cloud_passes_next_0(cloud_passes_0 * this_0, int t_0, int v_0, int c_0)
{
    this_0->coef_0[int(3)] = this_0->coef_0[int(2)];
    this_0->coef_0[int(2)] = this_0->coef_0[int(1)];
    this_0->coef_0[int(1)] = this_0->coef_0[int(0)];
    this_0->coef_0[int(0)] = c_0;
    int _S1;
    if(int(0) < (this_0->count_0))
    {
        int r_0 = this_0->input_0[int(0)] + times_0(this_0->coef_0[int(0)], v_0 - this_0->result_0[int(0)]);
        if(t_0 < (this_0->length_0))
        {
            _S1 = r_0;
        }
        else
        {
            _S1 = int(0);
        }
        this_0->result_0[int(0)] = _S1;
        this_0->input_0[int(0)] = v_0;
    }
    else
    {
        _S1 = v_0;
    }
    int _S2;
    if(int(1) < (this_0->count_0))
    {
        int r_1 = this_0->input_0[int(1)] + times_0(this_0->coef_0[int(1)], _S1 - this_0->result_0[int(1)]);
        if((t_0 + int(1)) < (this_0->length_0))
        {
            _S2 = r_1;
        }
        else
        {
            _S2 = int(0);
        }
        this_0->result_0[int(1)] = _S2;
        this_0->input_0[int(1)] = _S1;
        _S1 = _S2;
    }
    if(int(2) < (this_0->count_0))
    {
        int r_2 = this_0->input_0[int(2)] + times_0(this_0->coef_0[int(2)], _S1 - this_0->result_0[int(2)]);
        if((t_0 + int(2)) < (this_0->length_0))
        {
            _S2 = r_2;
        }
        else
        {
            _S2 = int(0);
        }
        this_0->result_0[int(2)] = _S2;
        this_0->input_0[int(2)] = _S1;
        _S1 = _S2;
    }
    if(int(3) < (this_0->count_0))
    {
        int r_3 = this_0->input_0[int(3)] + times_0(this_0->coef_0[int(3)], _S1 - this_0->result_0[int(3)]);
        if((t_0 + int(3)) < (this_0->length_0))
        {
            _S2 = r_3;
        }
        else
        {
            _S2 = int(0);
        }
        this_0->result_0[int(3)] = _S2;
        this_0->input_0[int(3)] = _S1;
        _S1 = _S2;
    }
    return _S1;
}

static __device__ cloud_passes_0 cloud_passes_x24init_0(int count_1, int length_1)
{
    cloud_passes_0 _S3;
    (&_S3)->coef_0[int(0)] = int(0);
    (&_S3)->result_0[int(0)] = int(0);
    (&_S3)->input_0[int(0)] = int(0);
    (&_S3)->coef_0[int(1)] = int(0);
    (&_S3)->result_0[int(1)] = int(0);
    (&_S3)->input_0[int(1)] = int(0);
    (&_S3)->coef_0[int(2)] = int(0);
    (&_S3)->result_0[int(2)] = int(0);
    (&_S3)->input_0[int(2)] = int(0);
    (&_S3)->coef_0[int(3)] = int(0);
    (&_S3)->result_0[int(3)] = int(0);
    (&_S3)->input_0[int(3)] = int(0);
    (&_S3)->count_0 = count_1;
    (&_S3)->length_0 = length_1;
    return _S3;
}

struct cloud_passes_1
{
    FixedArray<int, 1>  input_0;
    FixedArray<int, 1>  result_0;
    FixedArray<int, 1>  coef_0;
    int count_0;
    int length_0;
};

static __device__ int cloud_passes_next_1(cloud_passes_1 * this_1, int t_1, int v_1, int c_1)
{
    this_1->coef_0[int(0)] = c_1;
    int r_4 = this_1->input_0[int(0)] + times_0(c_1, v_1 - this_1->result_0[int(0)]);
    int _S4;
    if(t_1 < (this_1->length_0))
    {
        _S4 = r_4;
    }
    else
    {
        _S4 = int(0);
    }
    this_1->result_0[int(0)] = _S4;
    this_1->input_0[int(0)] = v_1;
    return _S4;
}

static __device__ cloud_passes_1 cloud_passes_x24init_1(int count_2, int length_2)
{
    cloud_passes_1 _S5;
    (&_S5)->coef_0[int(0)] = int(0);
    (&_S5)->result_0[int(0)] = int(0);
    (&_S5)->input_0[int(0)] = int(0);
    (&_S5)->count_0 = count_2;
    (&_S5)->length_0 = length_2;
    return _S5;
}

__device__ __shared__ FixedArray<FixedArray<float, 136> , 8>  smooth_0;

static __device__ float at4_0(float4  v_2, int i_0)
{
    float _S6;
    if(i_0 == int(0))
    {
        _S6 = v_2.x;
    }
    else
    {
        if(i_0 == int(1))
        {
            _S6 = v_2.y;
        }
        else
        {
            if(i_0 == int(2))
            {
                _S6 = v_2.z;
            }
            else
            {
                _S6 = v_2.w;
            }
        }
    }
    return _S6;
}

static __device__ float clamp_0(float x_0, float minBound_0, float maxBound_0)
{
    return (F32_min(((F32_max((x_0), (minBound_0)))), (maxBound_0)));
}

static __device__ int clamp_1(int x_1, int minBound_1, int maxBound_1)
{
    return (I32_min(((I32_max((x_1), (minBound_1)))), (maxBound_1)));
}

static __device__ int saturated_0(int v_3)
{
    return clamp_1(v_3, int(-32768), int(32767));
}

static __device__ int far_sum_0(uint row_0, int y_0, int x_2, int tau_0)
{
    int c_2 = int((*&smooth_0)[y_0 & int(7)][x_2]);
    int _S7 = x_2 + int(1);
    int a_1 = saturated_0(int((*&smooth_0)[y_0 & int(7)][_S7]) - c_2);
    int _S8 = x_2 + int(-1);
    int b_1 = saturated_0(int((*&smooth_0)[y_0 & int(7)][_S8]) - c_2);
    float4  _S9 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[row_0]);
    uint _S10 = row_0 + 3U;
    float4  _S11 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S10]);
    int _S12 = - tau_0;
    int _S13 = int(at4_0(_S9, int(0))) * saturated_0(a_1 + b_1) + int(at4_0(_S11, int(0))) * (clamp_1(a_1, _S12, tau_0) + clamp_1(b_1, _S12, tau_0));
    int _S14 = x_2 + int(2);
    int a_2 = saturated_0(int((*&smooth_0)[y_0 & int(7)][_S14]) - c_2);
    int _S15 = x_2 + int(-2);
    int b_2 = saturated_0(int((*&smooth_0)[y_0 & int(7)][_S15]) - c_2);
    float4  _S16 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[row_0]);
    float4  _S17 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S10]);
    int sum_0 = _S13 + (int(at4_0(_S16, int(1))) * saturated_0(a_2 + b_2) + int(at4_0(_S17, int(1))) * (clamp_1(a_2, _S12, tau_0) + clamp_1(b_2, _S12, tau_0)));
    int a_3 = saturated_0(int((*&smooth_0)[y_0 & int(7)][x_2 + int(3)]) - c_2);
    int b_3 = saturated_0(int((*&smooth_0)[y_0 & int(7)][x_2 + int(-3)]) - c_2);
    float4  _S18 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[row_0]);
    float4  _S19 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S10]);
    int sum_1 = sum_0 + (int(at4_0(_S18, int(2))) * saturated_0(a_3 + b_3) + int(at4_0(_S19, int(2))) * (clamp_1(a_3, _S12, tau_0) + clamp_1(b_3, _S12, tau_0)));
    int a_4 = saturated_0(int((*&smooth_0)[(y_0 + int(1)) & int(7)][x_2]) - c_2);
    int b_4 = saturated_0(int((*&smooth_0)[(y_0 + int(-1)) & int(7)][x_2]) - c_2);
    float4  _S20 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[row_0]);
    float4  _S21 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S10]);
    int sum_2 = sum_1 + (int(at4_0(_S20, int(3))) * saturated_0(a_4 + b_4) + int(at4_0(_S21, int(3))) * (clamp_1(a_4, _S12, tau_0) + clamp_1(b_4, _S12, tau_0)));
    int a_5 = saturated_0(int((*&smooth_0)[(y_0 + int(2)) & int(7)][x_2]) - c_2);
    int b_5 = saturated_0(int((*&smooth_0)[(y_0 + int(-2)) & int(7)][x_2]) - c_2);
    uint _S22 = row_0 + 1U;
    float4  _S23 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S22]);
    uint _S24 = _S10 + 1U;
    float4  _S25 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S24]);
    int sum_3 = sum_2 + (int(at4_0(_S23, int(0))) * saturated_0(a_5 + b_5) + int(at4_0(_S25, int(0))) * (clamp_1(a_5, _S12, tau_0) + clamp_1(b_5, _S12, tau_0)));
    int a_6 = saturated_0(int((*&smooth_0)[(y_0 + int(3)) & int(7)][x_2]) - c_2);
    int b_6 = saturated_0(int((*&smooth_0)[(y_0 + int(-3)) & int(7)][x_2]) - c_2);
    float4  _S26 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S22]);
    float4  _S27 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S24]);
    int sum_4 = sum_3 + (int(at4_0(_S26, int(1))) * saturated_0(a_6 + b_6) + int(at4_0(_S27, int(1))) * (clamp_1(a_6, _S12, tau_0) + clamp_1(b_6, _S12, tau_0)));
    int a_7 = saturated_0(int((*&smooth_0)[(y_0 + int(1)) & int(7)][_S7]) - c_2);
    int b_7 = saturated_0(int((*&smooth_0)[(y_0 + int(-1)) & int(7)][_S8]) - c_2);
    float4  _S28 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S22]);
    float4  _S29 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S24]);
    int sum_5 = sum_4 + (int(at4_0(_S28, int(2))) * saturated_0(a_7 + b_7) + int(at4_0(_S29, int(2))) * (clamp_1(a_7, _S12, tau_0) + clamp_1(b_7, _S12, tau_0)));
    int a_8 = saturated_0(int((*&smooth_0)[(y_0 + int(1)) & int(7)][_S8]) - c_2);
    int b_8 = saturated_0(int((*&smooth_0)[(y_0 + int(-1)) & int(7)][_S7]) - c_2);
    float4  _S30 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S22]);
    float4  _S31 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S24]);
    int sum_6 = sum_5 + (int(at4_0(_S30, int(3))) * saturated_0(a_8 + b_8) + int(at4_0(_S31, int(3))) * (clamp_1(a_8, _S12, tau_0) + clamp_1(b_8, _S12, tau_0)));
    int a_9 = saturated_0(int((*&smooth_0)[(y_0 + int(1)) & int(7)][_S14]) - c_2);
    int b_9 = saturated_0(int((*&smooth_0)[(y_0 + int(-1)) & int(7)][_S15]) - c_2);
    uint _S32 = row_0 + 2U;
    float4  _S33 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S32]);
    uint _S34 = _S10 + 2U;
    float4  _S35 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S34]);
    int sum_7 = sum_6 + (int(at4_0(_S33, int(0))) * saturated_0(a_9 + b_9) + int(at4_0(_S35, int(0))) * (clamp_1(a_9, _S12, tau_0) + clamp_1(b_9, _S12, tau_0)));
    int a_10 = saturated_0(int((*&smooth_0)[(y_0 + int(1)) & int(7)][_S15]) - c_2);
    int b_10 = saturated_0(int((*&smooth_0)[(y_0 + int(-1)) & int(7)][_S14]) - c_2);
    float4  _S36 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S32]);
    float4  _S37 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S34]);
    int sum_8 = sum_7 + (int(at4_0(_S36, int(1))) * saturated_0(a_10 + b_10) + int(at4_0(_S37, int(1))) * (clamp_1(a_10, _S12, tau_0) + clamp_1(b_10, _S12, tau_0)));
    int a_11 = saturated_0(int((*&smooth_0)[(y_0 + int(2)) & int(7)][_S7]) - c_2);
    int b_11 = saturated_0(int((*&smooth_0)[(y_0 + int(-2)) & int(7)][_S8]) - c_2);
    float4  _S38 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S32]);
    float4  _S39 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S34]);
    int sum_9 = sum_8 + (int(at4_0(_S38, int(2))) * saturated_0(a_11 + b_11) + int(at4_0(_S39, int(2))) * (clamp_1(a_11, _S12, tau_0) + clamp_1(b_11, _S12, tau_0)));
    int a_12 = saturated_0(int((*&smooth_0)[(y_0 + int(2)) & int(7)][_S8]) - c_2);
    int b_12 = saturated_0(int((*&smooth_0)[(y_0 + int(-2)) & int(7)][_S7]) - c_2);
    float4  _S40 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S32]);
    float4  _S41 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[_S34]);
    return sum_9 + (int(at4_0(_S40, int(3))) * saturated_0(a_12 + b_12) + int(at4_0(_S41, int(3))) * (clamp_1(a_12, _S12, tau_0) + clamp_1(b_12, _S12, tau_0)));
}

static __device__ int smooth_change_0(uint table_0, int y_1, int x_3, int tau_1, float limit_0)
{
    float4  _S42 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[table_0]);
    float4  _S43 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[table_0 + 1U]);
    float4  _S44 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[table_0 + 2U]);
    float4  _S45 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[table_0 + 3U]);
    float4  _S46 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[table_0 + 4U]);
    float4  _S47 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[table_0 + 5U]);
    FixedArray<int, 7>  at_0;
    int _S48 = (y_1 - int(3)) & int(7);
    at_0[int(0)] = _S48;
    int _S49 = (y_1 + int(1) - int(3)) & int(7);
    at_0[int(1)] = _S49;
    int _S50 = (y_1 + int(2) - int(3)) & int(7);
    at_0[int(2)] = _S50;
    int _S51 = (y_1 + int(3) - int(3)) & int(7);
    at_0[int(3)] = _S51;
    int _S52 = (y_1 + int(4) - int(3)) & int(7);
    at_0[int(4)] = _S52;
    int _S53 = (y_1 + int(5) - int(3)) & int(7);
    at_0[int(5)] = _S53;
    int _S54 = (y_1 + int(6) - int(3)) & int(7);
    at_0[int(6)] = _S54;
    int _S55 = x_3 + int(1);
    float a_13 = (*&smooth_0)[_S51][_S55] - (*&smooth_0)[_S51][x_3];
    int _S56 = x_3 + int(-1);
    float b_13 = (*&smooth_0)[_S51][_S56] - (*&smooth_0)[_S51][x_3];
    float _S57 = - limit_0;
    int _S58 = x_3 + int(2);
    float a_14 = (*&smooth_0)[_S51][_S58] - (*&smooth_0)[_S51][x_3];
    int _S59 = x_3 + int(-2);
    float b_14 = (*&smooth_0)[_S51][_S59] - (*&smooth_0)[_S51][x_3];
    float a_15 = (*&smooth_0)[_S51][x_3 + int(3)] - (*&smooth_0)[_S51][x_3];
    float b_15 = (*&smooth_0)[_S51][x_3 + int(-3)] - (*&smooth_0)[_S51][x_3];
    float a_16 = (*&smooth_0)[_S52][x_3] - (*&smooth_0)[_S51][x_3];
    float b_16 = (*&smooth_0)[_S50][x_3] - (*&smooth_0)[_S51][x_3];
    float a_17 = (*&smooth_0)[_S53][x_3] - (*&smooth_0)[_S51][x_3];
    float b_17 = (*&smooth_0)[_S49][x_3] - (*&smooth_0)[_S51][x_3];
    float a_18 = (*&smooth_0)[_S54][x_3] - (*&smooth_0)[_S51][x_3];
    float b_18 = (*&smooth_0)[_S48][x_3] - (*&smooth_0)[_S51][x_3];
    float a_19 = (*&smooth_0)[_S52][_S55] - (*&smooth_0)[_S51][x_3];
    float b_19 = (*&smooth_0)[_S50][_S56] - (*&smooth_0)[_S51][x_3];
    float a_20 = (*&smooth_0)[_S52][_S56] - (*&smooth_0)[_S51][x_3];
    float b_20 = (*&smooth_0)[_S50][_S55] - (*&smooth_0)[_S51][x_3];
    float a_21 = (*&smooth_0)[_S52][_S58] - (*&smooth_0)[_S51][x_3];
    float b_21 = (*&smooth_0)[_S50][_S59] - (*&smooth_0)[_S51][x_3];
    float a_22 = (*&smooth_0)[_S52][_S59] - (*&smooth_0)[_S51][x_3];
    float b_22 = (*&smooth_0)[_S50][_S58] - (*&smooth_0)[_S51][x_3];
    float a_23 = (*&smooth_0)[_S53][_S55] - (*&smooth_0)[_S51][x_3];
    float b_23 = (*&smooth_0)[_S49][_S56] - (*&smooth_0)[_S51][x_3];
    float a_24 = (*&smooth_0)[_S53][_S56] - (*&smooth_0)[_S51][x_3];
    float b_24 = (*&smooth_0)[_S49][_S55] - (*&smooth_0)[_S51][x_3];
    float sum_10 = 32.0f + at4_0(_S42, int(0)) * (a_13 + b_13) + at4_0(_S45, int(0)) * (clamp_0(a_13, _S57, limit_0) + clamp_0(b_13, _S57, limit_0)) + at4_0(_S42, int(1)) * (a_14 + b_14) + at4_0(_S45, int(1)) * (clamp_0(a_14, _S57, limit_0) + clamp_0(b_14, _S57, limit_0)) + at4_0(_S42, int(2)) * (a_15 + b_15) + at4_0(_S45, int(2)) * (clamp_0(a_15, _S57, limit_0) + clamp_0(b_15, _S57, limit_0)) + at4_0(_S42, int(3)) * (a_16 + b_16) + at4_0(_S45, int(3)) * (clamp_0(a_16, _S57, limit_0) + clamp_0(b_16, _S57, limit_0)) + at4_0(_S43, int(0)) * (a_17 + b_17) + at4_0(_S46, int(0)) * (clamp_0(a_17, _S57, limit_0) + clamp_0(b_17, _S57, limit_0)) + at4_0(_S43, int(1)) * (a_18 + b_18) + at4_0(_S46, int(1)) * (clamp_0(a_18, _S57, limit_0) + clamp_0(b_18, _S57, limit_0)) + at4_0(_S43, int(2)) * (a_19 + b_19) + at4_0(_S46, int(2)) * (clamp_0(a_19, _S57, limit_0) + clamp_0(b_19, _S57, limit_0)) + at4_0(_S43, int(3)) * (a_20 + b_20) + at4_0(_S46, int(3)) * (clamp_0(a_20, _S57, limit_0) + clamp_0(b_20, _S57, limit_0)) + at4_0(_S44, int(0)) * (a_21 + b_21) + at4_0(_S47, int(0)) * (clamp_0(a_21, _S57, limit_0) + clamp_0(b_21, _S57, limit_0)) + at4_0(_S44, int(1)) * (a_22 + b_22) + at4_0(_S47, int(1)) * (clamp_0(a_22, _S57, limit_0) + clamp_0(b_22, _S57, limit_0)) + at4_0(_S44, int(2)) * (a_23 + b_23) + at4_0(_S47, int(2)) * (clamp_0(a_23, _S57, limit_0) + clamp_0(b_23, _S57, limit_0)) + at4_0(_S44, int(3)) * (a_24 + b_24) + at4_0(_S47, int(3)) * (clamp_0(a_24, _S57, limit_0) + clamp_0(b_24, _S57, limit_0));
    if((F32_max(((F32_max(((F32_max(((F32_max(((F32_max(((F32_max(((F32_max(((F32_max(((F32_max(((F32_max(((F32_max(((F32_max((0.0f), ((F32_abs((a_13))) + (F32_abs((b_13))))))), ((F32_abs((a_14))) + (F32_abs((b_14))))))), ((F32_abs((a_15))) + (F32_abs((b_15))))))), ((F32_abs((a_16))) + (F32_abs((b_16))))))), ((F32_abs((a_17))) + (F32_abs((b_17))))))), ((F32_abs((a_18))) + (F32_abs((b_18))))))), ((F32_abs((a_19))) + (F32_abs((b_19))))))), ((F32_abs((a_20))) + (F32_abs((b_20))))))), ((F32_abs((a_21))) + (F32_abs((b_21))))))), ((F32_abs((a_22))) + (F32_abs((b_22))))))), ((F32_abs((a_23))) + (F32_abs((b_23))))))), ((F32_abs((a_24))) + (F32_abs((b_24)))))) > 10800.0f)
    {
        return (far_sum_0(table_0, y_1, x_3, tau_1) + int(32)) >> int(6);
    }
    return int((F32_floor((sum_10 * 0.015625f))));
}

struct column_of_0
{
    FixedArray<int, 9>  l_0;
    FixedArray<int, 5>  a_25;
    uint low_1;
    uint high_0;
    int stride_1;
    int rows_3;
    int j_0;
    bool on_0;
    bool second_0;
    bool turned_0;
};

static __device__ int mirror_0(int i_1, int n_0, bool * odd_0)
{
    int j_1;
    if(i_1 < int(0))
    {
        int _S60 = int(2) * n_0;
        int _S61 = _S60 - int(1);
        int _S62 = (int(-1) - i_1) % _S60;
        j_1 = _S61 - _S62;
    }
    else
    {
        int _S63 = i_1 % (int(2) * n_0);
        j_1 = _S63;
    }
    bool _S64 = j_1 >= n_0;
    *odd_0 = _S64;
    if(_S64)
    {
        j_1 = int(2) * n_0 - int(1) - j_1;
    }
    return j_1;
}

static __device__ column_of_0 column_of_x24init_0(uint i_2, uint tile_1, uint c_3, uint depth_0, int left_2)
{
    int _S65 = __ldg(&(&(globalParams_0->tiles_0)[tile_1])->components_0);
    column_of_0 _S66;
    int _S67 = __ldg(&(&(globalParams_0->tiles_0)[tile_1])->paddedRows_0);
    uint _S68 = depth_0 + 1U;
    (&_S66)->rows_3 = _S67 >> _S68;
    int _S69 = __ldg(&(&(globalParams_0->tiles_0)[tile_1])->paddedCols_0);
    (&_S66)->stride_1 = _S69 >> _S68;
    bool _S70 = i_2 >= 76U;
    (&_S66)->second_0 = _S70;
    int _S71;
    if(_S70)
    {
        _S71 = int(i_2) - int(76);
    }
    else
    {
        _S71 = int(i_2);
    }
    (&_S66)->j_0 = _S71;
    if((&_S66)->second_0)
    {
        _S71 = int(2);
    }
    else
    {
        _S71 = int(4);
    }
    int reach_0 = _S71 + int(2);
    (&_S66)->on_0 = ((&_S66)->j_0) < ((I32_min((int(64)), ((&_S66)->stride_1 - left_2))) + int(2) * reach_0);
    int column_0 = mirror_0(left_2 + (&_S66)->j_0 - reach_0, (&_S66)->stride_1, &(&_S66)->turned_0);
    bool _S72;
    if((&_S66)->turned_0)
    {
        _S72 = (&_S66)->second_0;
    }
    else
    {
        _S72 = false;
    }
    (&_S66)->turned_0 = _S72;
    uint area_0 = uint((&_S66)->rows_3 * (&_S66)->stride_1);
    uint _S73 = __ldg(&(&(globalParams_0->tiles_0)[tile_1])->coefs_0);
    uint subbands_0 = _S73 + uint(_S65) * area_0;
    uint _S74;
    if((&_S66)->second_0)
    {
        _S74 = subbands_0;
    }
    else
    {
        uint _S75 = __ldg(&(&(globalParams_0->tiles_0)[tile_1])->depthStart_0[_S68]);
        _S74 = _S75;
    }
    uint _S76 = uint(column_0);
    (&_S66)->low_1 = _S74 + c_3 * area_0 + _S76;
    if((&_S66)->second_0)
    {
        _S71 = int(2);
    }
    else
    {
        _S71 = int(1);
    }
    (&_S66)->high_0 = subbands_0 + (uint(_S71 * _S65) + c_3) * area_0 + _S76;
    return _S66;
}

static __device__ int mirrored_0(int i_3, int n_1)
{
    int j_2 = (I32_abs((i_3)));
    int _S77;
    if(j_2 < n_1)
    {
        _S77 = j_2;
    }
    else
    {
        _S77 = int(2) * (n_1 - int(1)) - j_2;
    }
    return _S77;
}

struct five_rows_0
{
    FixedArray<uint, 5>  row_1;
    uint sum_11;
};

static __device__ five_rows_0 five_rows_x24init_0()
{
    five_rows_0 _S78;
    (&_S78)->row_1[0U] = 0U;
    (&_S78)->row_1[1U] = 0U;
    (&_S78)->row_1[2U] = 0U;
    (&_S78)->row_1[3U] = 0U;
    (&_S78)->row_1[4U] = 0U;
    (&_S78)->sum_11 = 0U;
    return _S78;
}

static __device__ int mirror_1(int i_4, int n_2)
{
    bool odd_1;
    int _S79 = mirror_0(i_4, n_2, &odd_1);
    return _S79;
}

static __device__ int own_memory_load_0(uint at_1)
{
    return *(&(globalParams_0->samples_0)[at_1]);
}

static __device__ int column_of_low_at_0(column_of_0 * this_2, int y_2)
{
    int _S80 = this_2->rows_3;
    bool _S81;
    if(y_2 < (this_2->rows_3))
    {
        _S81 = y_2 >= int(0);
    }
    else
    {
        _S81 = false;
    }
    int row_2;
    if(_S81)
    {
        row_2 = y_2;
    }
    else
    {
        int _S82 = mirror_1(y_2, _S80);
        row_2 = _S82;
    }
    if(this_2->on_0)
    {
        row_2 = own_memory_load_0(this_2->low_1 + uint(row_2 * this_2->stride_1));
    }
    else
    {
        row_2 = int(0);
    }
    return row_2;
}

static __device__ int column_of_high_at_0(column_of_0 * this_3, int y_3)
{
    bool odd_2 = false;
    bool _S83;
    if(y_3 < int(0))
    {
        _S83 = true;
    }
    else
    {
        _S83 = y_3 >= (this_3->rows_3);
    }
    int v_4;
    if(_S83)
    {
        int _S84 = mirror_0(y_3, this_3->rows_3, &odd_2);
        v_4 = _S84;
    }
    else
    {
        v_4 = y_3;
    }
    if(this_3->on_0)
    {
        v_4 = own_memory_load_0(this_3->high_0 + uint(v_4 * this_3->stride_1));
    }
    else
    {
        v_4 = int(0);
    }
    if(odd_2)
    {
        v_4 = - v_4;
    }
    return v_4;
}

static __device__ void column_of_move_0(column_of_0 * this_4, int p_0, bool anywhere_0)
{
    int _S85;
    if(anywhere_0)
    {
        int _S86 = p_0 - int(4);
        column_of_0 _S87 = *this_4;
        int _S88 = column_of_low_at_0(&_S87, _S86);
        _S85 = _S88;
    }
    else
    {
        _S85 = this_4->l_0[int(1)];
    }
    this_4->l_0[int(0)] = _S85;
    if(anywhere_0)
    {
        int _S89 = p_0 + int(1) - int(4);
        column_of_0 _S90 = *this_4;
        int _S91 = column_of_low_at_0(&_S90, _S89);
        _S85 = _S91;
    }
    else
    {
        _S85 = this_4->l_0[int(2)];
    }
    this_4->l_0[int(1)] = _S85;
    if(anywhere_0)
    {
        int _S92 = p_0 + int(2) - int(4);
        column_of_0 _S93 = *this_4;
        int _S94 = column_of_low_at_0(&_S93, _S92);
        _S85 = _S94;
    }
    else
    {
        _S85 = this_4->l_0[int(3)];
    }
    this_4->l_0[int(2)] = _S85;
    if(anywhere_0)
    {
        int _S95 = p_0 + int(3) - int(4);
        column_of_0 _S96 = *this_4;
        int _S97 = column_of_low_at_0(&_S96, _S95);
        _S85 = _S97;
    }
    else
    {
        _S85 = this_4->l_0[int(4)];
    }
    this_4->l_0[int(3)] = _S85;
    if(anywhere_0)
    {
        int _S98 = p_0 + int(4) - int(4);
        column_of_0 _S99 = *this_4;
        int _S100 = column_of_low_at_0(&_S99, _S98);
        _S85 = _S100;
    }
    else
    {
        _S85 = this_4->l_0[int(5)];
    }
    this_4->l_0[int(4)] = _S85;
    if(anywhere_0)
    {
        int _S101 = p_0 + int(5) - int(4);
        column_of_0 _S102 = *this_4;
        int _S103 = column_of_low_at_0(&_S102, _S101);
        _S85 = _S103;
    }
    else
    {
        _S85 = this_4->l_0[int(6)];
    }
    this_4->l_0[int(5)] = _S85;
    if(anywhere_0)
    {
        int _S104 = p_0 + int(6) - int(4);
        column_of_0 _S105 = *this_4;
        int _S106 = column_of_low_at_0(&_S105, _S104);
        _S85 = _S106;
    }
    else
    {
        _S85 = this_4->l_0[int(7)];
    }
    this_4->l_0[int(6)] = _S85;
    if(anywhere_0)
    {
        int _S107 = p_0 + int(7) - int(4);
        column_of_0 _S108 = *this_4;
        int _S109 = column_of_low_at_0(&_S108, _S107);
        _S85 = _S109;
    }
    else
    {
        _S85 = this_4->l_0[int(8)];
    }
    this_4->l_0[int(7)] = _S85;
    if(anywhere_0)
    {
        int _S110 = p_0 - int(2);
        column_of_0 _S111 = *this_4;
        int _S112 = column_of_high_at_0(&_S111, _S110);
        _S85 = _S112;
    }
    else
    {
        _S85 = this_4->a_25[int(1)];
    }
    this_4->a_25[int(0)] = _S85;
    if(anywhere_0)
    {
        int _S113 = p_0 + int(1) - int(2);
        column_of_0 _S114 = *this_4;
        int _S115 = column_of_high_at_0(&_S114, _S113);
        _S85 = _S115;
    }
    else
    {
        _S85 = this_4->a_25[int(2)];
    }
    this_4->a_25[int(1)] = _S85;
    if(anywhere_0)
    {
        int _S116 = p_0 + int(2) - int(2);
        column_of_0 _S117 = *this_4;
        int _S118 = column_of_high_at_0(&_S117, _S116);
        _S85 = _S118;
    }
    else
    {
        _S85 = this_4->a_25[int(3)];
    }
    this_4->a_25[int(2)] = _S85;
    if(anywhere_0)
    {
        int _S119 = p_0 + int(3) - int(2);
        column_of_0 _S120 = *this_4;
        int _S121 = column_of_high_at_0(&_S120, _S119);
        _S85 = _S121;
    }
    else
    {
        _S85 = this_4->a_25[int(4)];
    }
    this_4->a_25[int(3)] = _S85;
    int _S122 = p_0 + int(4);
    column_of_0 _S123 = *this_4;
    int _S124 = column_of_low_at_0(&_S123, _S122);
    this_4->l_0[int(8)] = _S124;
    int _S125 = p_0 + int(2);
    column_of_0 _S126 = *this_4;
    int _S127 = column_of_high_at_0(&_S126, _S125);
    this_4->a_25[int(4)] = _S127;
    return;
}

struct long_sum_0
{
    longlong v_5;
};

static __device__ long_sum_0 long_sum_x24init_0(longlong v_6)
{
    long_sum_0 _S128;
    (&_S128)->v_5 = v_6;
    return _S128;
}

static __device__ void long_sum_add_0(long_sum_0 * this_5, int tap_0, int x_4)
{
    this_5->v_5 = this_5->v_5 + longlong(tap_0) * longlong(x_4);
    return;
}

static __device__ int2  both_0(long_sum_0 * a_26, long_sum_0 * b_25)
{
    return make_int2 (int((a_26->v_5 + b_25->v_5 + 32768LL) >> int(16)), int((a_26->v_5 - b_25->v_5 + 32768LL) >> int(16)));
}

static __device__ int2  pair_of_0(FixedArray<int, 9>  * l_1, FixedArray<int, 5>  * h_0)
{
    long_sum_0 _S129 = long_sum_x24init_0(0LL);
    long_sum_0 sum_12 = _S129;
    long_sum_0 apart_0 = _S129;
    long_sum_add_0(&sum_12, int(60490), (*l_1)[int(4)]);
    long_sum_add_0(&sum_12, int(2101), (*l_1)[int(5)] + (*l_1)[int(3)]);
    long_sum_add_0(&sum_12, int(988), (*l_1)[int(6)] + (*l_1)[int(2)]);
    long_sum_add_0(&sum_12, int(-619), (*l_1)[int(7)] + (*l_1)[int(1)]);
    long_sum_add_0(&sum_12, int(53), (*l_1)[int(8)] + (*l_1)[int(0)]);
    long_sum_add_0(&sum_12, int(-8960), (*h_0)[int(3)] - (*h_0)[int(1)]);
    long_sum_add_0(&sum_12, int(1552), (*h_0)[int(4)] - (*h_0)[int(0)]);
    long_sum_add_0(&apart_0, int(-10867), (*l_1)[int(5)] - (*l_1)[int(3)]);
    long_sum_add_0(&apart_0, int(1502), (*l_1)[int(6)] - (*l_1)[int(2)]);
    long_sum_add_0(&apart_0, int(-203), (*l_1)[int(7)] - (*l_1)[int(1)]);
    long_sum_add_0(&apart_0, int(27), (*l_1)[int(8)] - (*l_1)[int(0)]);
    long_sum_add_0(&apart_0, int(49364), (*h_0)[int(2)]);
    long_sum_add_0(&apart_0, int(-1210), (*h_0)[int(3)] + (*h_0)[int(1)]);
    long_sum_add_0(&apart_0, int(802), (*h_0)[int(4)] + (*h_0)[int(0)]);
    long_sum_0 _S130 = sum_12;
    long_sum_0 _S131 = apart_0;
    int2  _S132 = both_0(&_S130, &_S131);
    return _S132;
}

__device__ __shared__ FixedArray<FixedArray<int, 72> , 2>  row_high_0;

__device__ __shared__ FixedArray<FixedArray<int, 76> , 2>  row_low_0;

static __device__ void column_of_give_0(column_of_0 * this_6)
{
    if(!this_6->on_0)
    {
        return;
    }
    int2  _S133 = pair_of_0(&this_6->l_0, &this_6->a_25);
    if(this_6->second_0)
    {
        int _S134 = this_6->j_0;
        bool _S135 = this_6->turned_0;
        int _S136;
        if(this_6->turned_0)
        {
            _S136 = - _S133.x;
        }
        else
        {
            _S136 = _S133.x;
        }
        (*&row_high_0)[int(0)][this_6->j_0] = _S136;
        if(_S135)
        {
            _S136 = - _S133.y;
        }
        else
        {
            _S136 = _S133.y;
        }
        (*&row_high_0)[int(1)][_S134] = _S136;
    }
    else
    {
        int _S137 = this_6->j_0;
        (*&row_low_0)[int(0)][this_6->j_0] = _S133.x;
        (*&row_low_0)[int(1)][_S137] = _S133.y;
    }
    return;
}

static __device__ int2  pair_at_0(int r_5, int q_0)
{
    FixedArray<int, 9>  l_2;
    l_2[int(0)] = (*&row_low_0)[r_5][q_0];
    int _S138 = q_0 + int(1);
    l_2[int(1)] = (*&row_low_0)[r_5][_S138];
    int _S139 = q_0 + int(2);
    l_2[int(2)] = (*&row_low_0)[r_5][_S139];
    int _S140 = q_0 + int(3);
    l_2[int(3)] = (*&row_low_0)[r_5][_S140];
    int _S141 = q_0 + int(4);
    l_2[int(4)] = (*&row_low_0)[r_5][_S141];
    l_2[int(5)] = (*&row_low_0)[r_5][q_0 + int(5)];
    l_2[int(6)] = (*&row_low_0)[r_5][q_0 + int(6)];
    l_2[int(7)] = (*&row_low_0)[r_5][q_0 + int(7)];
    l_2[int(8)] = (*&row_low_0)[r_5][q_0 + int(8)];
    FixedArray<int, 5>  h_1;
    h_1[int(0)] = (*&row_high_0)[r_5][q_0];
    h_1[int(1)] = (*&row_high_0)[r_5][_S138];
    h_1[int(2)] = (*&row_high_0)[r_5][_S139];
    h_1[int(3)] = (*&row_high_0)[r_5][_S140];
    h_1[int(4)] = (*&row_high_0)[r_5][_S141];
    FixedArray<int, 9>  _S142 = l_2;
    FixedArray<int, 5>  _S143 = h_1;
    int2  _S144 = pair_of_0(&_S142, &_S143);
    return _S144;
}

__device__ __shared__ FixedArray<FixedArray<int, 136> , 2>  fresh_0;

__device__ __shared__ FixedArray<FixedArray<uint, 136> , 2>  steep_0;

static __device__ uint gradient_0(float a_27, float b_26, float c_4)
{
    return (U32_min(((uint((F32_abs((a_27 - c_4 + (b_26 - c_4))))) + 1U) >> int(1)), (1310U)));
}

static __device__ void five_rows_add_0(five_rows_0 * this_7, uint newest_0)
{
    this_7->sum_11 = this_7->sum_11 + (newest_0 - this_7->row_1[int(0)]);
    this_7->row_1[0U] = this_7->row_1[1U];
    this_7->row_1[1U] = this_7->row_1[2U];
    this_7->row_1[2U] = this_7->row_1[3U];
    this_7->row_1[3U] = this_7->row_1[4U];
    this_7->row_1[int(4)] = newest_0;
    return;
}

static __device__ uint activity_of_0(uint sum_13, FixedArray<int, 7>  * limits_1)
{
    int _S145 = int(sum_13);
    int _S146;
    if(_S145 >= (*limits_1)[0U])
    {
        _S146 = int(1);
    }
    else
    {
        _S146 = int(0);
    }
    uint _S147 = uint(_S146);
    if(_S145 >= (*limits_1)[1U])
    {
        _S146 = int(1);
    }
    else
    {
        _S146 = int(0);
    }
    uint reached_0 = _S147 + uint(_S146);
    if(_S145 >= (*limits_1)[2U])
    {
        _S146 = int(1);
    }
    else
    {
        _S146 = int(0);
    }
    uint reached_1 = reached_0 + uint(_S146);
    if(_S145 >= (*limits_1)[3U])
    {
        _S146 = int(1);
    }
    else
    {
        _S146 = int(0);
    }
    uint reached_2 = reached_1 + uint(_S146);
    if(_S145 >= (*limits_1)[4U])
    {
        _S146 = int(1);
    }
    else
    {
        _S146 = int(0);
    }
    uint reached_3 = reached_2 + uint(_S146);
    if(_S145 >= (*limits_1)[5U])
    {
        _S146 = int(1);
    }
    else
    {
        _S146 = int(0);
    }
    uint reached_4 = reached_3 + uint(_S146);
    if(_S145 >= (*limits_1)[6U])
    {
        _S146 = int(1);
    }
    else
    {
        _S146 = int(0);
    }
    uint reached_5 = reached_4 + uint(_S146);
    return reached_5;
}

static __device__ void wave_up_smooth_0(uint i_5, uint tile_2, uint c_5, int left_3)
{
    int _S148;
    bool _S149;
    column_of_0 _S150 = column_of_x24init_0(i_5, tile_2, c_5, 1U, left_3);
    column_of_0 col_0 = _S150;
    int half_0 = (&col_0)->rows_3;
    int rows_4 = int(2) * (&col_0)->rows_3;
    int cols_3 = int(2) * (&col_0)->stride_1;
    int _S151 = (I32_min((int(64)), ((&col_0)->stride_1 - left_3)));
    uint _S152 = __ldg(&(&(globalParams_0->tiles_0)[tile_2])->depthStart_0[int(1)]);
    uint _S153 = _S152 + c_5 * uint(rows_4) * uint(cols_3) + uint(int(2) * left_3);
    int pairs_0 = _S151 + int(4);
    int _S154 = int(i_5);
    int r_6;
    if(_S154 >= pairs_0)
    {
        r_6 = int(1);
    }
    else
    {
        r_6 = int(0);
    }
    int q_1 = _S154 - r_6 * pairs_0 - int(2);
    int _S155 = int(2) * (left_3 + q_1);
    int _S156 = mirrored_0(_S155, cols_3) / int(2) - left_3 + int(2);
    int _S157 = mirrored_0(_S155 + int(1), cols_3) / int(2) - left_3 + int(2);
    int _S158 = __ldg(&(&(globalParams_0->tiles_0)[tile_2])->limits_0[int(15)]);
    float _S159 = float(_S158);
    uint _S160 = (U32_min((c_5), (2U))) * 8U;
    FixedArray<int, 7>  limits_2;
    int _S161 = __ldg(&(&(globalParams_0->tiles_0)[tile_2])->limits_0[8U]);
    limits_2[0U] = _S161;
    int _S162 = __ldg(&(&(globalParams_0->tiles_0)[tile_2])->limits_0[9U]);
    limits_2[1U] = _S162;
    int _S163 = __ldg(&(&(globalParams_0->tiles_0)[tile_2])->limits_0[10U]);
    limits_2[2U] = _S163;
    int _S164 = __ldg(&(&(globalParams_0->tiles_0)[tile_2])->limits_0[11U]);
    limits_2[3U] = _S164;
    int _S165 = __ldg(&(&(globalParams_0->tiles_0)[tile_2])->limits_0[12U]);
    limits_2[4U] = _S165;
    int _S166 = __ldg(&(&(globalParams_0->tiles_0)[tile_2])->limits_0[13U]);
    limits_2[5U] = _S166;
    int _S167 = __ldg(&(&(globalParams_0->tiles_0)[tile_2])->limits_0[14U]);
    limits_2[6U] = _S167;
    int _S168 = _S154 + int(4);
    five_rows_0 gradients_0 = five_rows_x24init_0();
    int s_0 = int(-2);
    int before_0 = int(0);
    int now_0 = int(0);
    int next_0 = int(0);
    for(;;)
    {
        if(s_0 < (half_0 + int(2)))
        {
        }
        else
        {
            break;
        }
        if(s_0 < half_0)
        {
            bool _S169 = s_0 < int(0);
            int p_1;
            if(_S169)
            {
                p_1 = int(-1) - s_0;
            }
            else
            {
                p_1 = s_0;
            }
            column_of_move_0(&col_0, p_1, s_0 <= int(0));
            column_of_0 _S170 = col_0;
            column_of_give_0(&_S170);
            __syncthreads();
            if(i_5 < uint(int(2) * pairs_0))
            {
                int2  o_0 = pair_at_0(r_6, _S156);
                if(_S157 != _S156)
                {
                    *&((&o_0)->y) = pair_at_0(r_6, _S157).y;
                }
                int _S171;
                if(_S169)
                {
                    _S171 = - (int(2) * p_1 + r_6);
                }
                else
                {
                    _S171 = int(2) * p_1 + r_6;
                }
                int first_0 = int(2) * q_1 + int(4);
                (*&smooth_0)[_S171 & int(7)][first_0] = float((o_0.x + int(2)) >> int(2));
                int _S172 = first_0 + int(1);
                (*&smooth_0)[_S171 & int(7)][_S172] = float((o_0.y + int(2)) >> int(2));
                (*&fresh_0)[r_6][first_0] = o_0.x;
                (*&fresh_0)[r_6][_S172] = o_0.y;
            }
        }
        else
        {
            __syncthreads();
            if(i_5 < 136U)
            {
                int y_4 = int(2) * s_0;
                int _S173 = int(2) * (rows_4 - int(1)) - y_4;
                (*&smooth_0)[y_4 & int(7)][i_5] = (*&smooth_0)[_S173 & int(7)][i_5];
                (*&smooth_0)[(y_4 + int(1)) & int(7)][i_5] = (*&smooth_0)[(_S173 - int(1)) & int(7)][i_5];
            }
        }
        __syncthreads();
        if(s_0 < int(-1))
        {
            s_0 = s_0 + int(1);
            continue;
        }
        int _S174 = int(2) * _S151;
        if(i_5 < uint(_S174 + int(4)))
        {
            int g_0 = _S154 + int(2);
            int4  at_2 = (make_int4 (int(2) * s_0) + make_int4 (int(-2), int(-1), int(0), int(1))) & make_int4 (int(7));
            int _S175 = g_0 - int(1);
            int _S176 = g_0 + int(1);
            (*&steep_0)[int(0)][g_0] = gradient_0((*&smooth_0)[at_2.y][_S175], (*&smooth_0)[at_2.y][_S176], (*&smooth_0)[at_2.y][g_0]) + gradient_0((*&smooth_0)[at_2.x][g_0], (*&smooth_0)[at_2.z][g_0], (*&smooth_0)[at_2.y][g_0]);
            (*&steep_0)[int(1)][g_0] = gradient_0((*&smooth_0)[at_2.z][_S175], (*&smooth_0)[at_2.z][_S176], (*&smooth_0)[at_2.z][g_0]) + gradient_0((*&smooth_0)[at_2.y][g_0], (*&smooth_0)[at_2.w][g_0], (*&smooth_0)[at_2.z][g_0]);
        }
        __syncthreads();
        if(i_5 >= uint(_S174))
        {
            s_0 = s_0 + int(1);
            continue;
        }
        for(;;)
        {
            for(;;)
            {
                for(;;)
                {
                    int _S177 = int(2) * s_0 - int(3);
                    _S148 = _S177;
                    if(_S177 < int(-4))
                    {
                        break;
                    }
                    five_rows_add_0(&gradients_0, (*&steep_0)[int(0)][_S168 - int(2)] + (*&steep_0)[int(0)][_S168 - int(1)] + (*&steep_0)[int(0)][_S168] + (*&steep_0)[int(0)][_S168 + int(1)] + (*&steep_0)[int(0)][_S168 + int(2)]);
                    if(_S177 < int(0))
                    {
                        _S149 = true;
                    }
                    else
                    {
                        _S149 = _S177 >= rows_4;
                    }
                    if(_S149)
                    {
                        break;
                    }
                    FixedArray<int, 7>  _S178 = limits_2;
                    uint _S179 = activity_of_0((&gradients_0)->sum_11, &_S178);
                    int change_0 = smooth_change_0((_S160 + _S179) * 6U, _S177, _S168, _S158, _S159);
                    int * _S180 = (&(globalParams_0->samples_0)[_S153 + uint(_S177 * cols_3) + i_5]);
                    *_S180 = before_0 + change_0;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    int y_5 = _S148 + int(1);
                    if(y_5 < int(-4))
                    {
                        break;
                    }
                    five_rows_add_0(&gradients_0, (*&steep_0)[int(1)][_S168 - int(2)] + (*&steep_0)[int(1)][_S168 - int(1)] + (*&steep_0)[int(1)][_S168] + (*&steep_0)[int(1)][_S168 + int(1)] + (*&steep_0)[int(1)][_S168 + int(2)]);
                    if(y_5 < int(0))
                    {
                        _S149 = true;
                    }
                    else
                    {
                        _S149 = y_5 >= rows_4;
                    }
                    if(_S149)
                    {
                        break;
                    }
                    FixedArray<int, 7>  _S181 = limits_2;
                    uint _S182 = activity_of_0((&gradients_0)->sum_11, &_S181);
                    int change_1 = smooth_change_0((_S160 + _S182) * 6U, y_5, _S168, _S158, _S159);
                    int * _S183 = (&(globalParams_0->samples_0)[_S153 + uint(y_5 * cols_3) + i_5]);
                    *_S183 = now_0 + change_1;
                    break;
                }
                break;
            }
            break;
        }
        before_0 = next_0;
        now_0 = (*&fresh_0)[int(0)][_S168];
        next_0 = (*&fresh_0)[int(1)][_S168];
        s_0 = s_0 + int(1);
    }
    return;
}

static __device__ int smooth_change_1(uint table_1, int y_6, int x_5, int tau_2, float limit_1)
{
    float4  _S184 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[table_1]);
    float4  _S185 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[table_1 + 1U]);
    float4  _S186 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[table_1 + 2U]);
    float4  _S187 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[table_1 + 3U]);
    float4  _S188 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[table_1 + 4U]);
    float4  _S189 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->filterTaps_0[table_1 + 5U]);
    FixedArray<int, 7>  at_3;
    int _S190 = (y_6 - int(3)) & int(7);
    at_3[int(0)] = _S190;
    int _S191 = (y_6 + int(1) - int(3)) & int(7);
    at_3[int(1)] = _S191;
    int _S192 = (y_6 + int(2) - int(3)) & int(7);
    at_3[int(2)] = _S192;
    int _S193 = (y_6 + int(3) - int(3)) & int(7);
    at_3[int(3)] = _S193;
    int _S194 = (y_6 + int(4) - int(3)) & int(7);
    at_3[int(4)] = _S194;
    int _S195 = (y_6 + int(5) - int(3)) & int(7);
    at_3[int(5)] = _S195;
    int _S196 = (y_6 + int(6) - int(3)) & int(7);
    at_3[int(6)] = _S196;
    int _S197 = x_5 + int(1);
    float a_28 = (*&smooth_0)[_S193][_S197] - (*&smooth_0)[_S193][x_5];
    int _S198 = x_5 + int(-1);
    float b_27 = (*&smooth_0)[_S193][_S198] - (*&smooth_0)[_S193][x_5];
    float _S199 = - limit_1;
    int _S200 = x_5 + int(2);
    float a_29 = (*&smooth_0)[_S193][_S200] - (*&smooth_0)[_S193][x_5];
    int _S201 = x_5 + int(-2);
    float b_28 = (*&smooth_0)[_S193][_S201] - (*&smooth_0)[_S193][x_5];
    float a_30 = (*&smooth_0)[_S193][x_5 + int(3)] - (*&smooth_0)[_S193][x_5];
    float b_29 = (*&smooth_0)[_S193][x_5 + int(-3)] - (*&smooth_0)[_S193][x_5];
    float a_31 = (*&smooth_0)[_S194][x_5] - (*&smooth_0)[_S193][x_5];
    float b_30 = (*&smooth_0)[_S192][x_5] - (*&smooth_0)[_S193][x_5];
    float a_32 = (*&smooth_0)[_S195][x_5] - (*&smooth_0)[_S193][x_5];
    float b_31 = (*&smooth_0)[_S191][x_5] - (*&smooth_0)[_S193][x_5];
    float a_33 = (*&smooth_0)[_S196][x_5] - (*&smooth_0)[_S193][x_5];
    float b_32 = (*&smooth_0)[_S190][x_5] - (*&smooth_0)[_S193][x_5];
    float a_34 = (*&smooth_0)[_S194][_S197] - (*&smooth_0)[_S193][x_5];
    float b_33 = (*&smooth_0)[_S192][_S198] - (*&smooth_0)[_S193][x_5];
    float a_35 = (*&smooth_0)[_S194][_S198] - (*&smooth_0)[_S193][x_5];
    float b_34 = (*&smooth_0)[_S192][_S197] - (*&smooth_0)[_S193][x_5];
    float a_36 = (*&smooth_0)[_S194][_S200] - (*&smooth_0)[_S193][x_5];
    float b_35 = (*&smooth_0)[_S192][_S201] - (*&smooth_0)[_S193][x_5];
    float a_37 = (*&smooth_0)[_S194][_S201] - (*&smooth_0)[_S193][x_5];
    float b_36 = (*&smooth_0)[_S192][_S200] - (*&smooth_0)[_S193][x_5];
    float a_38 = (*&smooth_0)[_S195][_S197] - (*&smooth_0)[_S193][x_5];
    float b_37 = (*&smooth_0)[_S191][_S198] - (*&smooth_0)[_S193][x_5];
    float a_39 = (*&smooth_0)[_S195][_S198] - (*&smooth_0)[_S193][x_5];
    float b_38 = (*&smooth_0)[_S191][_S197] - (*&smooth_0)[_S193][x_5];
    float sum_14 = 64.0f + at4_0(_S184, int(0)) * (a_28 + b_27) + at4_0(_S187, int(0)) * (clamp_0(a_28, _S199, limit_1) + clamp_0(b_27, _S199, limit_1)) + at4_0(_S184, int(1)) * (a_29 + b_28) + at4_0(_S187, int(1)) * (clamp_0(a_29, _S199, limit_1) + clamp_0(b_28, _S199, limit_1)) + at4_0(_S184, int(2)) * (a_30 + b_29) + at4_0(_S187, int(2)) * (clamp_0(a_30, _S199, limit_1) + clamp_0(b_29, _S199, limit_1)) + at4_0(_S184, int(3)) * (a_31 + b_30) + at4_0(_S187, int(3)) * (clamp_0(a_31, _S199, limit_1) + clamp_0(b_30, _S199, limit_1)) + at4_0(_S185, int(0)) * (a_32 + b_31) + at4_0(_S188, int(0)) * (clamp_0(a_32, _S199, limit_1) + clamp_0(b_31, _S199, limit_1)) + at4_0(_S185, int(1)) * (a_33 + b_32) + at4_0(_S188, int(1)) * (clamp_0(a_33, _S199, limit_1) + clamp_0(b_32, _S199, limit_1)) + at4_0(_S185, int(2)) * (a_34 + b_33) + at4_0(_S188, int(2)) * (clamp_0(a_34, _S199, limit_1) + clamp_0(b_33, _S199, limit_1)) + at4_0(_S185, int(3)) * (a_35 + b_34) + at4_0(_S188, int(3)) * (clamp_0(a_35, _S199, limit_1) + clamp_0(b_34, _S199, limit_1)) + at4_0(_S186, int(0)) * (a_36 + b_35) + at4_0(_S189, int(0)) * (clamp_0(a_36, _S199, limit_1) + clamp_0(b_35, _S199, limit_1)) + at4_0(_S186, int(1)) * (a_37 + b_36) + at4_0(_S189, int(1)) * (clamp_0(a_37, _S199, limit_1) + clamp_0(b_36, _S199, limit_1)) + at4_0(_S186, int(2)) * (a_38 + b_37) + at4_0(_S189, int(2)) * (clamp_0(a_38, _S199, limit_1) + clamp_0(b_37, _S199, limit_1)) + at4_0(_S186, int(3)) * (a_39 + b_38) + at4_0(_S189, int(3)) * (clamp_0(a_39, _S199, limit_1) + clamp_0(b_38, _S199, limit_1));
    if((F32_max(((F32_max(((F32_max(((F32_max(((F32_max(((F32_max(((F32_max(((F32_max(((F32_max(((F32_max(((F32_max(((F32_max((0.0f), ((F32_abs((a_28))) + (F32_abs((b_27))))))), ((F32_abs((a_29))) + (F32_abs((b_28))))))), ((F32_abs((a_30))) + (F32_abs((b_29))))))), ((F32_abs((a_31))) + (F32_abs((b_30))))))), ((F32_abs((a_32))) + (F32_abs((b_31))))))), ((F32_abs((a_33))) + (F32_abs((b_32))))))), ((F32_abs((a_34))) + (F32_abs((b_33))))))), ((F32_abs((a_35))) + (F32_abs((b_34))))))), ((F32_abs((a_36))) + (F32_abs((b_35))))))), ((F32_abs((a_37))) + (F32_abs((b_36))))))), ((F32_abs((a_38))) + (F32_abs((b_37))))))), ((F32_abs((a_39))) + (F32_abs((b_38)))))) > 10800.0f)
    {
        return (far_sum_0(table_1, y_6, x_5, tau_2) + int(64)) >> int(7);
    }
    return int((F32_floor((sum_14 * 0.0078125f))));
}

static __device__ void wave_up_smooth_1(uint i_6, uint tile_3, uint c_6, int left_4)
{
    int _S202;
    bool _S203;
    column_of_0 _S204 = column_of_x24init_0(i_6, tile_3, c_6, 2U, left_4);
    column_of_0 col_1 = _S204;
    int half_1 = (&col_1)->rows_3;
    int rows_5 = int(2) * (&col_1)->rows_3;
    int cols_4 = int(2) * (&col_1)->stride_1;
    int _S205 = (I32_min((int(64)), ((&col_1)->stride_1 - left_4)));
    uint _S206 = __ldg(&(&(globalParams_0->tiles_0)[tile_3])->depthStart_0[int(2)]);
    uint _S207 = _S206 + c_6 * uint(rows_5) * uint(cols_4) + uint(int(2) * left_4);
    int pairs_1 = _S205 + int(4);
    int _S208 = int(i_6);
    int r_7;
    if(_S208 >= pairs_1)
    {
        r_7 = int(1);
    }
    else
    {
        r_7 = int(0);
    }
    int q_2 = _S208 - r_7 * pairs_1 - int(2);
    int _S209 = int(2) * (left_4 + q_2);
    int _S210 = mirrored_0(_S209, cols_4) / int(2) - left_4 + int(2);
    int _S211 = mirrored_0(_S209 + int(1), cols_4) / int(2) - left_4 + int(2);
    int _S212 = __ldg(&(&(globalParams_0->tiles_0)[tile_3])->limits_0[int(23)]);
    float _S213 = float(_S212);
    uint _S214 = (3U + (U32_min((c_6), (2U)))) * 8U;
    FixedArray<int, 7>  limits_3;
    int _S215 = __ldg(&(&(globalParams_0->tiles_0)[tile_3])->limits_0[16U]);
    limits_3[0U] = _S215;
    int _S216 = __ldg(&(&(globalParams_0->tiles_0)[tile_3])->limits_0[17U]);
    limits_3[1U] = _S216;
    int _S217 = __ldg(&(&(globalParams_0->tiles_0)[tile_3])->limits_0[18U]);
    limits_3[2U] = _S217;
    int _S218 = __ldg(&(&(globalParams_0->tiles_0)[tile_3])->limits_0[19U]);
    limits_3[3U] = _S218;
    int _S219 = __ldg(&(&(globalParams_0->tiles_0)[tile_3])->limits_0[20U]);
    limits_3[4U] = _S219;
    int _S220 = __ldg(&(&(globalParams_0->tiles_0)[tile_3])->limits_0[21U]);
    limits_3[5U] = _S220;
    int _S221 = __ldg(&(&(globalParams_0->tiles_0)[tile_3])->limits_0[22U]);
    limits_3[6U] = _S221;
    int _S222 = _S208 + int(4);
    five_rows_0 gradients_1 = five_rows_x24init_0();
    int s_1 = int(-2);
    int before_1 = int(0);
    int now_1 = int(0);
    int next_1 = int(0);
    for(;;)
    {
        if(s_1 < (half_1 + int(2)))
        {
        }
        else
        {
            break;
        }
        if(s_1 < half_1)
        {
            bool _S223 = s_1 < int(0);
            int p_2;
            if(_S223)
            {
                p_2 = int(-1) - s_1;
            }
            else
            {
                p_2 = s_1;
            }
            column_of_move_0(&col_1, p_2, s_1 <= int(0));
            column_of_0 _S224 = col_1;
            column_of_give_0(&_S224);
            __syncthreads();
            if(i_6 < uint(int(2) * pairs_1))
            {
                int2  o_1 = pair_at_0(r_7, _S210);
                if(_S211 != _S210)
                {
                    *&((&o_1)->y) = pair_at_0(r_7, _S211).y;
                }
                int _S225;
                if(_S223)
                {
                    _S225 = - (int(2) * p_2 + r_7);
                }
                else
                {
                    _S225 = int(2) * p_2 + r_7;
                }
                int first_1 = int(2) * q_2 + int(4);
                (*&smooth_0)[_S225 & int(7)][first_1] = float((o_1.x + int(1)) >> int(1));
                int _S226 = first_1 + int(1);
                (*&smooth_0)[_S225 & int(7)][_S226] = float((o_1.y + int(1)) >> int(1));
                (*&fresh_0)[r_7][first_1] = o_1.x;
                (*&fresh_0)[r_7][_S226] = o_1.y;
            }
        }
        else
        {
            __syncthreads();
            if(i_6 < 136U)
            {
                int y_7 = int(2) * s_1;
                int _S227 = int(2) * (rows_5 - int(1)) - y_7;
                (*&smooth_0)[y_7 & int(7)][i_6] = (*&smooth_0)[_S227 & int(7)][i_6];
                (*&smooth_0)[(y_7 + int(1)) & int(7)][i_6] = (*&smooth_0)[(_S227 - int(1)) & int(7)][i_6];
            }
        }
        __syncthreads();
        if(s_1 < int(-1))
        {
            s_1 = s_1 + int(1);
            continue;
        }
        int _S228 = int(2) * _S205;
        if(i_6 < uint(_S228 + int(4)))
        {
            int g_1 = _S208 + int(2);
            int4  at_4 = (make_int4 (int(2) * s_1) + make_int4 (int(-2), int(-1), int(0), int(1))) & make_int4 (int(7));
            int _S229 = g_1 - int(1);
            int _S230 = g_1 + int(1);
            (*&steep_0)[int(0)][g_1] = gradient_0((*&smooth_0)[at_4.y][_S229], (*&smooth_0)[at_4.y][_S230], (*&smooth_0)[at_4.y][g_1]) + gradient_0((*&smooth_0)[at_4.x][g_1], (*&smooth_0)[at_4.z][g_1], (*&smooth_0)[at_4.y][g_1]);
            (*&steep_0)[int(1)][g_1] = gradient_0((*&smooth_0)[at_4.z][_S229], (*&smooth_0)[at_4.z][_S230], (*&smooth_0)[at_4.z][g_1]) + gradient_0((*&smooth_0)[at_4.y][g_1], (*&smooth_0)[at_4.w][g_1], (*&smooth_0)[at_4.z][g_1]);
        }
        __syncthreads();
        if(i_6 >= uint(_S228))
        {
            s_1 = s_1 + int(1);
            continue;
        }
        for(;;)
        {
            for(;;)
            {
                for(;;)
                {
                    int _S231 = int(2) * s_1 - int(3);
                    _S202 = _S231;
                    if(_S231 < int(-4))
                    {
                        break;
                    }
                    five_rows_add_0(&gradients_1, (*&steep_0)[int(0)][_S222 - int(2)] + (*&steep_0)[int(0)][_S222 - int(1)] + (*&steep_0)[int(0)][_S222] + (*&steep_0)[int(0)][_S222 + int(1)] + (*&steep_0)[int(0)][_S222 + int(2)]);
                    if(_S231 < int(0))
                    {
                        _S203 = true;
                    }
                    else
                    {
                        _S203 = _S231 >= rows_5;
                    }
                    if(_S203)
                    {
                        break;
                    }
                    FixedArray<int, 7>  _S232 = limits_3;
                    uint _S233 = activity_of_0((&gradients_1)->sum_11, &_S232);
                    int change_2 = smooth_change_1((_S214 + _S233) * 6U, _S231, _S222, _S212, _S213);
                    int * _S234 = (&(globalParams_0->samples_0)[_S207 + uint(_S231 * cols_4) + i_6]);
                    *_S234 = before_1 + change_2;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    int y_8 = _S202 + int(1);
                    if(y_8 < int(-4))
                    {
                        break;
                    }
                    five_rows_add_0(&gradients_1, (*&steep_0)[int(1)][_S222 - int(2)] + (*&steep_0)[int(1)][_S222 - int(1)] + (*&steep_0)[int(1)][_S222] + (*&steep_0)[int(1)][_S222 + int(1)] + (*&steep_0)[int(1)][_S222 + int(2)]);
                    if(y_8 < int(0))
                    {
                        _S203 = true;
                    }
                    else
                    {
                        _S203 = y_8 >= rows_5;
                    }
                    if(_S203)
                    {
                        break;
                    }
                    FixedArray<int, 7>  _S235 = limits_3;
                    uint _S236 = activity_of_0((&gradients_1)->sum_11, &_S235);
                    int change_3 = smooth_change_1((_S214 + _S236) * 6U, y_8, _S222, _S212, _S213);
                    int * _S237 = (&(globalParams_0->samples_0)[_S207 + uint(y_8 * cols_4) + i_6]);
                    *_S237 = now_1 + change_3;
                    break;
                }
                break;
            }
            break;
        }
        before_1 = next_1;
        now_1 = (*&fresh_0)[int(0)][_S222];
        next_1 = (*&fresh_0)[int(1)][_S222];
        s_1 = s_1 + int(1);
    }
    return;
}

static __device__ int2  pair_of_1(FixedArray<int, 9>  * l_3, FixedArray<int, 5>  * h_2)
{
    long_sum_0 _S238 = long_sum_x24init_0(0LL);
    long_sum_0 sum_15 = _S238;
    long_sum_0 apart_1 = _S238;
    long_sum_add_0(&sum_15, int(56766), (*l_3)[int(4)]);
    long_sum_add_0(&sum_15, int(5029), (*l_3)[int(5)] + (*l_3)[int(3)]);
    long_sum_add_0(&sum_15, int(310), (*l_3)[int(6)] + (*l_3)[int(2)]);
    long_sum_add_0(&sum_15, int(-1089), (*l_3)[int(7)] + (*l_3)[int(1)]);
    long_sum_add_0(&sum_15, int(135), (*l_3)[int(8)] + (*l_3)[int(0)]);
    long_sum_add_0(&sum_15, int(-9540), (*h_2)[int(3)] - (*h_2)[int(1)]);
    long_sum_add_0(&sum_15, int(1931), (*h_2)[int(4)] - (*h_2)[int(0)]);
    long_sum_add_0(&apart_1, int(-11985), (*l_3)[int(5)] - (*l_3)[int(3)]);
    long_sum_add_0(&apart_1, int(2470), (*l_3)[int(6)] - (*l_3)[int(2)]);
    long_sum_add_0(&apart_1, int(-663), (*l_3)[int(7)] - (*l_3)[int(1)]);
    long_sum_add_0(&apart_1, int(131), (*l_3)[int(8)] - (*l_3)[int(0)]);
    long_sum_add_0(&apart_1, int(49020), (*h_2)[int(2)]);
    long_sum_add_0(&apart_1, int(-3608), (*h_2)[int(3)] + (*h_2)[int(1)]);
    long_sum_add_0(&apart_1, int(1877), (*h_2)[int(4)] + (*h_2)[int(0)]);
    long_sum_0 _S239 = sum_15;
    long_sum_0 _S240 = apart_1;
    int2  _S241 = both_0(&_S239, &_S240);
    return _S241;
}

static __device__ int2  pair_at_1(int r_8, int q_3)
{
    FixedArray<int, 9>  l_4;
    l_4[int(0)] = (*&row_low_0)[r_8][q_3];
    int _S242 = q_3 + int(1);
    l_4[int(1)] = (*&row_low_0)[r_8][_S242];
    int _S243 = q_3 + int(2);
    l_4[int(2)] = (*&row_low_0)[r_8][_S243];
    int _S244 = q_3 + int(3);
    l_4[int(3)] = (*&row_low_0)[r_8][_S244];
    int _S245 = q_3 + int(4);
    l_4[int(4)] = (*&row_low_0)[r_8][_S245];
    l_4[int(5)] = (*&row_low_0)[r_8][q_3 + int(5)];
    l_4[int(6)] = (*&row_low_0)[r_8][q_3 + int(6)];
    l_4[int(7)] = (*&row_low_0)[r_8][q_3 + int(7)];
    l_4[int(8)] = (*&row_low_0)[r_8][q_3 + int(8)];
    FixedArray<int, 5>  h_3;
    h_3[int(0)] = (*&row_high_0)[r_8][q_3];
    h_3[int(1)] = (*&row_high_0)[r_8][_S242];
    h_3[int(2)] = (*&row_high_0)[r_8][_S243];
    h_3[int(3)] = (*&row_high_0)[r_8][_S244];
    h_3[int(4)] = (*&row_high_0)[r_8][_S245];
    FixedArray<int, 9>  _S246 = l_4;
    FixedArray<int, 5>  _S247 = h_3;
    int2  _S248 = pair_of_1(&_S246, &_S247);
    return _S248;
}

static __device__ void column_of_give_1(column_of_0 * this_8)
{
    if(!this_8->on_0)
    {
        return;
    }
    int2  _S249 = pair_of_1(&this_8->l_0, &this_8->a_25);
    if(this_8->second_0)
    {
        int _S250 = this_8->j_0;
        bool _S251 = this_8->turned_0;
        int _S252;
        if(this_8->turned_0)
        {
            _S252 = - _S249.x;
        }
        else
        {
            _S252 = _S249.x;
        }
        (*&row_high_0)[int(0)][this_8->j_0] = _S252;
        if(_S251)
        {
            _S252 = - _S249.y;
        }
        else
        {
            _S252 = _S249.y;
        }
        (*&row_high_0)[int(1)][_S250] = _S252;
    }
    else
    {
        int _S253 = this_8->j_0;
        (*&row_low_0)[int(0)][this_8->j_0] = _S249.x;
        (*&row_low_0)[int(1)][_S253] = _S249.y;
    }
    return;
}

static __device__ int column_of_high_at_1(column_of_0 * this_9, int y_9)
{
    bool odd_3 = false;
    bool _S254;
    if(y_9 < int(0))
    {
        _S254 = true;
    }
    else
    {
        _S254 = y_9 >= (this_9->rows_3);
    }
    int v_7;
    if(_S254)
    {
        int _S255 = mirror_0(y_9, this_9->rows_3, &odd_3);
        v_7 = _S255;
    }
    else
    {
        v_7 = y_9;
    }
    if(this_9->on_0)
    {
        v_7 = own_memory_load_0(this_9->high_0 + uint(v_7 * this_9->stride_1));
    }
    else
    {
        v_7 = int(0);
    }
    if(odd_3)
    {
        v_7 = - v_7;
    }
    return v_7;
}

static __device__ int column_of_low_at_1(column_of_0 * this_10, int y_10)
{
    int _S256 = this_10->rows_3;
    bool _S257;
    if(y_10 < (this_10->rows_3))
    {
        _S257 = y_10 >= int(0);
    }
    else
    {
        _S257 = false;
    }
    int row_3;
    if(_S257)
    {
        row_3 = y_10;
    }
    else
    {
        int _S258 = mirror_1(y_10, _S256);
        row_3 = _S258;
    }
    if(this_10->on_0)
    {
        row_3 = own_memory_load_0(this_10->low_1 + uint(row_3 * this_10->stride_1));
    }
    else
    {
        row_3 = int(0);
    }
    return row_3;
}

static __device__ void column_of_give_2(column_of_0 * this_11)
{
    if(!this_11->on_0)
    {
        return;
    }
    int2  _S259 = pair_of_0(&this_11->l_0, &this_11->a_25);
    if(this_11->second_0)
    {
        int _S260 = this_11->j_0;
        bool _S261 = this_11->turned_0;
        int _S262;
        if(this_11->turned_0)
        {
            _S262 = - _S259.x;
        }
        else
        {
            _S262 = _S259.x;
        }
        (*&row_high_0)[int(0)][this_11->j_0] = _S262;
        if(_S261)
        {
            _S262 = - _S259.y;
        }
        else
        {
            _S262 = _S259.y;
        }
        (*&row_high_0)[int(1)][_S260] = _S262;
    }
    else
    {
        int _S263 = this_11->j_0;
        (*&row_low_0)[int(0)][this_11->j_0] = _S259.x;
        (*&row_low_0)[int(1)][_S263] = _S259.y;
    }
    return;
}

static __device__ void column_of_move_1(column_of_0 * this_12, int p_3, bool anywhere_1)
{
    int _S264;
    if(anywhere_1)
    {
        int _S265 = p_3 - int(4);
        column_of_0 _S266 = *this_12;
        int _S267 = column_of_low_at_1(&_S266, _S265);
        _S264 = _S267;
    }
    else
    {
        _S264 = this_12->l_0[int(1)];
    }
    this_12->l_0[int(0)] = _S264;
    if(anywhere_1)
    {
        int _S268 = p_3 + int(1) - int(4);
        column_of_0 _S269 = *this_12;
        int _S270 = column_of_low_at_1(&_S269, _S268);
        _S264 = _S270;
    }
    else
    {
        _S264 = this_12->l_0[int(2)];
    }
    this_12->l_0[int(1)] = _S264;
    if(anywhere_1)
    {
        int _S271 = p_3 + int(2) - int(4);
        column_of_0 _S272 = *this_12;
        int _S273 = column_of_low_at_1(&_S272, _S271);
        _S264 = _S273;
    }
    else
    {
        _S264 = this_12->l_0[int(3)];
    }
    this_12->l_0[int(2)] = _S264;
    if(anywhere_1)
    {
        int _S274 = p_3 + int(3) - int(4);
        column_of_0 _S275 = *this_12;
        int _S276 = column_of_low_at_1(&_S275, _S274);
        _S264 = _S276;
    }
    else
    {
        _S264 = this_12->l_0[int(4)];
    }
    this_12->l_0[int(3)] = _S264;
    if(anywhere_1)
    {
        int _S277 = p_3 + int(4) - int(4);
        column_of_0 _S278 = *this_12;
        int _S279 = column_of_low_at_1(&_S278, _S277);
        _S264 = _S279;
    }
    else
    {
        _S264 = this_12->l_0[int(5)];
    }
    this_12->l_0[int(4)] = _S264;
    if(anywhere_1)
    {
        int _S280 = p_3 + int(5) - int(4);
        column_of_0 _S281 = *this_12;
        int _S282 = column_of_low_at_1(&_S281, _S280);
        _S264 = _S282;
    }
    else
    {
        _S264 = this_12->l_0[int(6)];
    }
    this_12->l_0[int(5)] = _S264;
    if(anywhere_1)
    {
        int _S283 = p_3 + int(6) - int(4);
        column_of_0 _S284 = *this_12;
        int _S285 = column_of_low_at_1(&_S284, _S283);
        _S264 = _S285;
    }
    else
    {
        _S264 = this_12->l_0[int(7)];
    }
    this_12->l_0[int(6)] = _S264;
    if(anywhere_1)
    {
        int _S286 = p_3 + int(7) - int(4);
        column_of_0 _S287 = *this_12;
        int _S288 = column_of_low_at_1(&_S287, _S286);
        _S264 = _S288;
    }
    else
    {
        _S264 = this_12->l_0[int(8)];
    }
    this_12->l_0[int(7)] = _S264;
    if(anywhere_1)
    {
        int _S289 = p_3 - int(2);
        column_of_0 _S290 = *this_12;
        int _S291 = column_of_high_at_1(&_S290, _S289);
        _S264 = _S291;
    }
    else
    {
        _S264 = this_12->a_25[int(1)];
    }
    this_12->a_25[int(0)] = _S264;
    if(anywhere_1)
    {
        int _S292 = p_3 + int(1) - int(2);
        column_of_0 _S293 = *this_12;
        int _S294 = column_of_high_at_1(&_S293, _S292);
        _S264 = _S294;
    }
    else
    {
        _S264 = this_12->a_25[int(2)];
    }
    this_12->a_25[int(1)] = _S264;
    if(anywhere_1)
    {
        int _S295 = p_3 + int(2) - int(2);
        column_of_0 _S296 = *this_12;
        int _S297 = column_of_high_at_1(&_S296, _S295);
        _S264 = _S297;
    }
    else
    {
        _S264 = this_12->a_25[int(3)];
    }
    this_12->a_25[int(2)] = _S264;
    if(anywhere_1)
    {
        int _S298 = p_3 + int(3) - int(2);
        column_of_0 _S299 = *this_12;
        int _S300 = column_of_high_at_1(&_S299, _S298);
        _S264 = _S300;
    }
    else
    {
        _S264 = this_12->a_25[int(4)];
    }
    this_12->a_25[int(3)] = _S264;
    int _S301 = p_3 + int(4);
    column_of_0 _S302 = *this_12;
    int _S303 = column_of_low_at_1(&_S302, _S301);
    this_12->l_0[int(8)] = _S303;
    int _S304 = p_3 + int(2);
    column_of_0 _S305 = *this_12;
    int _S306 = column_of_high_at_1(&_S305, _S304);
    this_12->a_25[int(4)] = _S306;
    return;
}

static __device__ column_of_0 column_of_x24init_1(uint i_7, uint tile_4, uint c_7, uint depth_1, int left_5)
{
    int _S307 = __ldg(&(&(globalParams_0->tiles_0)[tile_4])->components_0);
    column_of_0 _S308;
    int _S309 = __ldg(&(&(globalParams_0->tiles_0)[tile_4])->paddedRows_0);
    uint _S310 = depth_1 + 1U;
    (&_S308)->rows_3 = _S309 >> _S310;
    int _S311 = __ldg(&(&(globalParams_0->tiles_0)[tile_4])->paddedCols_0);
    (&_S308)->stride_1 = _S311 >> _S310;
    bool _S312 = i_7 >= 72U;
    (&_S308)->second_0 = _S312;
    int _S313;
    if(_S312)
    {
        _S313 = int(i_7) - int(72);
    }
    else
    {
        _S313 = int(i_7);
    }
    (&_S308)->j_0 = _S313;
    if((&_S308)->second_0)
    {
        _S313 = int(2);
    }
    else
    {
        _S313 = int(4);
    }
    (&_S308)->on_0 = ((&_S308)->j_0) < ((I32_min((int(64)), ((&_S308)->stride_1 - left_5))) + int(2) * _S313);
    int column_1 = mirror_0(left_5 + (&_S308)->j_0 - _S313, (&_S308)->stride_1, &(&_S308)->turned_0);
    bool _S314;
    if((&_S308)->turned_0)
    {
        _S314 = (&_S308)->second_0;
    }
    else
    {
        _S314 = false;
    }
    (&_S308)->turned_0 = _S314;
    uint area_1 = uint((&_S308)->rows_3 * (&_S308)->stride_1);
    uint _S315 = __ldg(&(&(globalParams_0->tiles_0)[tile_4])->coefs_0);
    uint subbands_1 = _S315 + uint(_S307) * area_1;
    uint _S316;
    if((&_S308)->second_0)
    {
        _S316 = subbands_1;
    }
    else
    {
        uint _S317 = __ldg(&(&(globalParams_0->tiles_0)[tile_4])->depthStart_0[_S310]);
        _S316 = _S317;
    }
    uint _S318 = uint(column_1);
    (&_S308)->low_1 = _S316 + c_7 * area_1 + _S318;
    if((&_S308)->second_0)
    {
        _S313 = int(2);
    }
    else
    {
        _S313 = int(1);
    }
    (&_S308)->high_0 = subbands_1 + (uint(_S313 * _S307) + c_7) * area_1 + _S318;
    return _S308;
}

static __device__ int shared_memory_load_0(uint at_5)
{
    return *(&(globalParams_0->sharedSamples_0)[at_5]);
}

static __device__ int column_of_high_at_2(column_of_0 * this_13, int y_11)
{
    bool odd_4 = false;
    bool _S319;
    if(y_11 < int(0))
    {
        _S319 = true;
    }
    else
    {
        _S319 = y_11 >= (this_13->rows_3);
    }
    int v_8;
    if(_S319)
    {
        int _S320 = mirror_0(y_11, this_13->rows_3, &odd_4);
        v_8 = _S320;
    }
    else
    {
        v_8 = y_11;
    }
    if(this_13->on_0)
    {
        v_8 = shared_memory_load_0(this_13->high_0 + uint(v_8 * this_13->stride_1));
    }
    else
    {
        v_8 = int(0);
    }
    if(odd_4)
    {
        v_8 = - v_8;
    }
    return v_8;
}

static __device__ int column_of_low_at_2(column_of_0 * this_14, int y_12)
{
    int _S321 = this_14->rows_3;
    bool _S322;
    if(y_12 < (this_14->rows_3))
    {
        _S322 = y_12 >= int(0);
    }
    else
    {
        _S322 = false;
    }
    int row_4;
    if(_S322)
    {
        row_4 = y_12;
    }
    else
    {
        int _S323 = mirror_1(y_12, _S321);
        row_4 = _S323;
    }
    if(this_14->on_0)
    {
        row_4 = shared_memory_load_0(this_14->low_1 + uint(row_4 * this_14->stride_1));
    }
    else
    {
        row_4 = int(0);
    }
    return row_4;
}

static __device__ void column_of_give_3(column_of_0 * this_15)
{
    if(!this_15->on_0)
    {
        return;
    }
    int2  _S324 = pair_of_0(&this_15->l_0, &this_15->a_25);
    if(this_15->second_0)
    {
        int _S325 = this_15->j_0;
        bool _S326 = this_15->turned_0;
        int _S327;
        if(this_15->turned_0)
        {
            _S327 = - _S324.x;
        }
        else
        {
            _S327 = _S324.x;
        }
        (*&row_high_0)[int(0)][this_15->j_0] = _S327;
        if(_S326)
        {
            _S327 = - _S324.y;
        }
        else
        {
            _S327 = _S324.y;
        }
        (*&row_high_0)[int(1)][_S325] = _S327;
    }
    else
    {
        int _S328 = this_15->j_0;
        (*&row_low_0)[int(0)][this_15->j_0] = _S324.x;
        (*&row_low_0)[int(1)][_S328] = _S324.y;
    }
    return;
}

static __device__ void column_of_move_2(column_of_0 * this_16, int p_4, bool anywhere_2)
{
    int _S329;
    if(anywhere_2)
    {
        int _S330 = p_4 - int(4);
        column_of_0 _S331 = *this_16;
        int _S332 = column_of_low_at_2(&_S331, _S330);
        _S329 = _S332;
    }
    else
    {
        _S329 = this_16->l_0[int(1)];
    }
    this_16->l_0[int(0)] = _S329;
    if(anywhere_2)
    {
        int _S333 = p_4 + int(1) - int(4);
        column_of_0 _S334 = *this_16;
        int _S335 = column_of_low_at_2(&_S334, _S333);
        _S329 = _S335;
    }
    else
    {
        _S329 = this_16->l_0[int(2)];
    }
    this_16->l_0[int(1)] = _S329;
    if(anywhere_2)
    {
        int _S336 = p_4 + int(2) - int(4);
        column_of_0 _S337 = *this_16;
        int _S338 = column_of_low_at_2(&_S337, _S336);
        _S329 = _S338;
    }
    else
    {
        _S329 = this_16->l_0[int(3)];
    }
    this_16->l_0[int(2)] = _S329;
    if(anywhere_2)
    {
        int _S339 = p_4 + int(3) - int(4);
        column_of_0 _S340 = *this_16;
        int _S341 = column_of_low_at_2(&_S340, _S339);
        _S329 = _S341;
    }
    else
    {
        _S329 = this_16->l_0[int(4)];
    }
    this_16->l_0[int(3)] = _S329;
    if(anywhere_2)
    {
        int _S342 = p_4 + int(4) - int(4);
        column_of_0 _S343 = *this_16;
        int _S344 = column_of_low_at_2(&_S343, _S342);
        _S329 = _S344;
    }
    else
    {
        _S329 = this_16->l_0[int(5)];
    }
    this_16->l_0[int(4)] = _S329;
    if(anywhere_2)
    {
        int _S345 = p_4 + int(5) - int(4);
        column_of_0 _S346 = *this_16;
        int _S347 = column_of_low_at_2(&_S346, _S345);
        _S329 = _S347;
    }
    else
    {
        _S329 = this_16->l_0[int(6)];
    }
    this_16->l_0[int(5)] = _S329;
    if(anywhere_2)
    {
        int _S348 = p_4 + int(6) - int(4);
        column_of_0 _S349 = *this_16;
        int _S350 = column_of_low_at_2(&_S349, _S348);
        _S329 = _S350;
    }
    else
    {
        _S329 = this_16->l_0[int(7)];
    }
    this_16->l_0[int(6)] = _S329;
    if(anywhere_2)
    {
        int _S351 = p_4 + int(7) - int(4);
        column_of_0 _S352 = *this_16;
        int _S353 = column_of_low_at_2(&_S352, _S351);
        _S329 = _S353;
    }
    else
    {
        _S329 = this_16->l_0[int(8)];
    }
    this_16->l_0[int(7)] = _S329;
    if(anywhere_2)
    {
        int _S354 = p_4 - int(2);
        column_of_0 _S355 = *this_16;
        int _S356 = column_of_high_at_2(&_S355, _S354);
        _S329 = _S356;
    }
    else
    {
        _S329 = this_16->a_25[int(1)];
    }
    this_16->a_25[int(0)] = _S329;
    if(anywhere_2)
    {
        int _S357 = p_4 + int(1) - int(2);
        column_of_0 _S358 = *this_16;
        int _S359 = column_of_high_at_2(&_S358, _S357);
        _S329 = _S359;
    }
    else
    {
        _S329 = this_16->a_25[int(2)];
    }
    this_16->a_25[int(1)] = _S329;
    if(anywhere_2)
    {
        int _S360 = p_4 + int(2) - int(2);
        column_of_0 _S361 = *this_16;
        int _S362 = column_of_high_at_2(&_S361, _S360);
        _S329 = _S362;
    }
    else
    {
        _S329 = this_16->a_25[int(3)];
    }
    this_16->a_25[int(2)] = _S329;
    if(anywhere_2)
    {
        int _S363 = p_4 + int(3) - int(2);
        column_of_0 _S364 = *this_16;
        int _S365 = column_of_high_at_2(&_S364, _S363);
        _S329 = _S365;
    }
    else
    {
        _S329 = this_16->a_25[int(4)];
    }
    this_16->a_25[int(3)] = _S329;
    int _S366 = p_4 + int(4);
    column_of_0 _S367 = *this_16;
    int _S368 = column_of_low_at_2(&_S367, _S366);
    this_16->l_0[int(8)] = _S368;
    int _S369 = p_4 + int(2);
    column_of_0 _S370 = *this_16;
    int _S371 = column_of_high_at_2(&_S370, _S369);
    this_16->a_25[int(4)] = _S371;
    return;
}

static __device__ column_of_0 column_of_x24init_2(uint i_8, uint tile_5, uint c_8, uint depth_2, int left_6)
{
    int _S372 = __ldg(&(&(globalParams_0->tiles_0)[tile_5])->components_0);
    column_of_0 _S373;
    int _S374 = __ldg(&(&(globalParams_0->tiles_0)[tile_5])->paddedRows_0);
    uint _S375 = depth_2 + 1U;
    (&_S373)->rows_3 = _S374 >> _S375;
    int _S376 = __ldg(&(&(globalParams_0->tiles_0)[tile_5])->paddedCols_0);
    (&_S373)->stride_1 = _S376 >> _S375;
    bool _S377 = i_8 >= 40U;
    (&_S373)->second_0 = _S377;
    int _S378;
    if(_S377)
    {
        _S378 = int(i_8) - int(40);
    }
    else
    {
        _S378 = int(i_8);
    }
    (&_S373)->j_0 = _S378;
    if((&_S373)->second_0)
    {
        _S378 = int(2);
    }
    else
    {
        _S378 = int(4);
    }
    (&_S373)->on_0 = ((&_S373)->j_0) < ((I32_min((int(32)), ((&_S373)->stride_1 - left_6))) + int(2) * _S378);
    int column_2 = mirror_0(left_6 + (&_S373)->j_0 - _S378, (&_S373)->stride_1, &(&_S373)->turned_0);
    bool _S379;
    if((&_S373)->turned_0)
    {
        _S379 = (&_S373)->second_0;
    }
    else
    {
        _S379 = false;
    }
    (&_S373)->turned_0 = _S379;
    uint area_2 = uint((&_S373)->rows_3 * (&_S373)->stride_1);
    uint _S380 = __ldg(&(&(globalParams_0->tiles_0)[tile_5])->coefs_0);
    uint subbands_2 = _S380 + uint(_S372) * area_2;
    uint _S381;
    if((&_S373)->second_0)
    {
        _S381 = subbands_2;
    }
    else
    {
        uint _S382 = __ldg(&(&(globalParams_0->tiles_0)[tile_5])->depthStart_0[_S375]);
        _S381 = _S382;
    }
    uint _S383 = uint(column_2);
    (&_S373)->low_1 = _S381 + c_8 * area_2 + _S383;
    if((&_S373)->second_0)
    {
        _S378 = int(2);
    }
    else
    {
        _S378 = int(1);
    }
    (&_S373)->high_0 = subbands_2 + (uint(_S378 * _S372) + c_8) * area_2 + _S383;
    return _S373;
}

static __device__ int pick_0(int4  v_9, uint i_9)
{
    int _S384;
    if(i_9 == 0U)
    {
        _S384 = v_9.x;
    }
    else
    {
        if(i_9 == 1U)
        {
            _S384 = v_9.y;
        }
        else
        {
            if(i_9 == 2U)
            {
                _S384 = v_9.z;
            }
            else
            {
                _S384 = v_9.w;
            }
        }
    }
    return _S384;
}

static __device__ void unmix_classes_0(FixedArray<int2 , 8>  * v_10, uint first_2)
{
    int2  _S385 = make_int2 (int(8192));
    int4  _S386 = __ldg((&(globalParams_0->matrices_0)[first_2]));
    int e_0 = pick_0(_S386, 0U);
    int2  _S387 = make_int2 (e_0) * (((*v_10)[0U]) >> make_int2 (int(14)));
    int2  low_2 = _S385 + make_int2 (e_0) * (((*v_10)[0U]) & make_int2 (int(16383)));
    int4  _S388 = __ldg((&(globalParams_0->matrices_0)[first_2]));
    int e_1 = pick_0(_S388, 1U);
    int2  high_1 = _S387 + make_int2 (e_1) * (((*v_10)[1U]) >> make_int2 (int(14)));
    int2  low_3 = low_2 + make_int2 (e_1) * (((*v_10)[1U]) & make_int2 (int(16383)));
    int4  _S389 = __ldg((&(globalParams_0->matrices_0)[first_2]));
    int e_2 = pick_0(_S389, 2U);
    int2  high_2 = high_1 + make_int2 (e_2) * (((*v_10)[2U]) >> make_int2 (int(14)));
    int2  low_4 = low_3 + make_int2 (e_2) * (((*v_10)[2U]) & make_int2 (int(16383)));
    int4  _S390 = __ldg((&(globalParams_0->matrices_0)[first_2]));
    int e_3 = pick_0(_S390, 3U);
    int2  high_3 = high_2 + make_int2 (e_3) * (((*v_10)[3U]) >> make_int2 (int(14)));
    int2  low_5 = low_4 + make_int2 (e_3) * (((*v_10)[3U]) & make_int2 (int(16383)));
    uint _S391 = first_2 + 1U;
    int4  _S392 = __ldg((&(globalParams_0->matrices_0)[_S391]));
    int e_4 = pick_0(_S392, 0U);
    int2  high_4 = high_3 + make_int2 (e_4) * (((*v_10)[4U]) >> make_int2 (int(14)));
    int2  low_6 = low_5 + make_int2 (e_4) * (((*v_10)[4U]) & make_int2 (int(16383)));
    int4  _S393 = __ldg((&(globalParams_0->matrices_0)[_S391]));
    int e_5 = pick_0(_S393, 1U);
    int2  high_5 = high_4 + make_int2 (e_5) * (((*v_10)[5U]) >> make_int2 (int(14)));
    int2  low_7 = low_6 + make_int2 (e_5) * (((*v_10)[5U]) & make_int2 (int(16383)));
    int4  _S394 = __ldg((&(globalParams_0->matrices_0)[_S391]));
    int e_6 = pick_0(_S394, 2U);
    int2  high_6 = high_5 + make_int2 (e_6) * (((*v_10)[6U]) >> make_int2 (int(14)));
    int2  low_8 = low_7 + make_int2 (e_6) * (((*v_10)[6U]) & make_int2 (int(16383)));
    int4  _S395 = __ldg((&(globalParams_0->matrices_0)[_S391]));
    int e_7 = pick_0(_S395, 3U);
    FixedArray<int2 , 8>  mixed_0;
    mixed_0[0U] = high_6 + make_int2 (e_7) * (((*v_10)[7U]) >> make_int2 (int(14))) + ((low_8 + make_int2 (e_7) * (((*v_10)[7U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    uint _S396 = first_2 + 2U;
    int4  _S397 = __ldg((&(globalParams_0->matrices_0)[_S396]));
    int e_8 = pick_0(_S397, 0U);
    int2  _S398 = make_int2 (e_8) * (((*v_10)[0U]) >> make_int2 (int(14)));
    int2  low_9 = _S385 + make_int2 (e_8) * (((*v_10)[0U]) & make_int2 (int(16383)));
    int4  _S399 = __ldg((&(globalParams_0->matrices_0)[_S396]));
    int e_9 = pick_0(_S399, 1U);
    int2  high_7 = _S398 + make_int2 (e_9) * (((*v_10)[1U]) >> make_int2 (int(14)));
    int2  low_10 = low_9 + make_int2 (e_9) * (((*v_10)[1U]) & make_int2 (int(16383)));
    int4  _S400 = __ldg((&(globalParams_0->matrices_0)[_S396]));
    int e_10 = pick_0(_S400, 2U);
    int2  high_8 = high_7 + make_int2 (e_10) * (((*v_10)[2U]) >> make_int2 (int(14)));
    int2  low_11 = low_10 + make_int2 (e_10) * (((*v_10)[2U]) & make_int2 (int(16383)));
    int4  _S401 = __ldg((&(globalParams_0->matrices_0)[_S396]));
    int e_11 = pick_0(_S401, 3U);
    int2  high_9 = high_8 + make_int2 (e_11) * (((*v_10)[3U]) >> make_int2 (int(14)));
    int2  low_12 = low_11 + make_int2 (e_11) * (((*v_10)[3U]) & make_int2 (int(16383)));
    uint _S402 = _S396 + 1U;
    int4  _S403 = __ldg((&(globalParams_0->matrices_0)[_S402]));
    int e_12 = pick_0(_S403, 0U);
    int2  high_10 = high_9 + make_int2 (e_12) * (((*v_10)[4U]) >> make_int2 (int(14)));
    int2  low_13 = low_12 + make_int2 (e_12) * (((*v_10)[4U]) & make_int2 (int(16383)));
    int4  _S404 = __ldg((&(globalParams_0->matrices_0)[_S402]));
    int e_13 = pick_0(_S404, 1U);
    int2  high_11 = high_10 + make_int2 (e_13) * (((*v_10)[5U]) >> make_int2 (int(14)));
    int2  low_14 = low_13 + make_int2 (e_13) * (((*v_10)[5U]) & make_int2 (int(16383)));
    int4  _S405 = __ldg((&(globalParams_0->matrices_0)[_S402]));
    int e_14 = pick_0(_S405, 2U);
    int2  high_12 = high_11 + make_int2 (e_14) * (((*v_10)[6U]) >> make_int2 (int(14)));
    int2  low_15 = low_14 + make_int2 (e_14) * (((*v_10)[6U]) & make_int2 (int(16383)));
    int4  _S406 = __ldg((&(globalParams_0->matrices_0)[_S402]));
    int e_15 = pick_0(_S406, 3U);
    mixed_0[1U] = high_12 + make_int2 (e_15) * (((*v_10)[7U]) >> make_int2 (int(14))) + ((low_15 + make_int2 (e_15) * (((*v_10)[7U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    uint _S407 = first_2 + 4U;
    int4  _S408 = __ldg((&(globalParams_0->matrices_0)[_S407]));
    int e_16 = pick_0(_S408, 0U);
    int2  _S409 = make_int2 (e_16) * (((*v_10)[0U]) >> make_int2 (int(14)));
    int2  low_16 = _S385 + make_int2 (e_16) * (((*v_10)[0U]) & make_int2 (int(16383)));
    int4  _S410 = __ldg((&(globalParams_0->matrices_0)[_S407]));
    int e_17 = pick_0(_S410, 1U);
    int2  high_13 = _S409 + make_int2 (e_17) * (((*v_10)[1U]) >> make_int2 (int(14)));
    int2  low_17 = low_16 + make_int2 (e_17) * (((*v_10)[1U]) & make_int2 (int(16383)));
    int4  _S411 = __ldg((&(globalParams_0->matrices_0)[_S407]));
    int e_18 = pick_0(_S411, 2U);
    int2  high_14 = high_13 + make_int2 (e_18) * (((*v_10)[2U]) >> make_int2 (int(14)));
    int2  low_18 = low_17 + make_int2 (e_18) * (((*v_10)[2U]) & make_int2 (int(16383)));
    int4  _S412 = __ldg((&(globalParams_0->matrices_0)[_S407]));
    int e_19 = pick_0(_S412, 3U);
    int2  high_15 = high_14 + make_int2 (e_19) * (((*v_10)[3U]) >> make_int2 (int(14)));
    int2  low_19 = low_18 + make_int2 (e_19) * (((*v_10)[3U]) & make_int2 (int(16383)));
    uint _S413 = _S407 + 1U;
    int4  _S414 = __ldg((&(globalParams_0->matrices_0)[_S413]));
    int e_20 = pick_0(_S414, 0U);
    int2  high_16 = high_15 + make_int2 (e_20) * (((*v_10)[4U]) >> make_int2 (int(14)));
    int2  low_20 = low_19 + make_int2 (e_20) * (((*v_10)[4U]) & make_int2 (int(16383)));
    int4  _S415 = __ldg((&(globalParams_0->matrices_0)[_S413]));
    int e_21 = pick_0(_S415, 1U);
    int2  high_17 = high_16 + make_int2 (e_21) * (((*v_10)[5U]) >> make_int2 (int(14)));
    int2  low_21 = low_20 + make_int2 (e_21) * (((*v_10)[5U]) & make_int2 (int(16383)));
    int4  _S416 = __ldg((&(globalParams_0->matrices_0)[_S413]));
    int e_22 = pick_0(_S416, 2U);
    int2  high_18 = high_17 + make_int2 (e_22) * (((*v_10)[6U]) >> make_int2 (int(14)));
    int2  low_22 = low_21 + make_int2 (e_22) * (((*v_10)[6U]) & make_int2 (int(16383)));
    int4  _S417 = __ldg((&(globalParams_0->matrices_0)[_S413]));
    int e_23 = pick_0(_S417, 3U);
    mixed_0[2U] = high_18 + make_int2 (e_23) * (((*v_10)[7U]) >> make_int2 (int(14))) + ((low_22 + make_int2 (e_23) * (((*v_10)[7U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    uint _S418 = first_2 + 6U;
    int4  _S419 = __ldg((&(globalParams_0->matrices_0)[_S418]));
    int e_24 = pick_0(_S419, 0U);
    int2  _S420 = make_int2 (e_24) * (((*v_10)[0U]) >> make_int2 (int(14)));
    int2  low_23 = _S385 + make_int2 (e_24) * (((*v_10)[0U]) & make_int2 (int(16383)));
    int4  _S421 = __ldg((&(globalParams_0->matrices_0)[_S418]));
    int e_25 = pick_0(_S421, 1U);
    int2  high_19 = _S420 + make_int2 (e_25) * (((*v_10)[1U]) >> make_int2 (int(14)));
    int2  low_24 = low_23 + make_int2 (e_25) * (((*v_10)[1U]) & make_int2 (int(16383)));
    int4  _S422 = __ldg((&(globalParams_0->matrices_0)[_S418]));
    int e_26 = pick_0(_S422, 2U);
    int2  high_20 = high_19 + make_int2 (e_26) * (((*v_10)[2U]) >> make_int2 (int(14)));
    int2  low_25 = low_24 + make_int2 (e_26) * (((*v_10)[2U]) & make_int2 (int(16383)));
    int4  _S423 = __ldg((&(globalParams_0->matrices_0)[_S418]));
    int e_27 = pick_0(_S423, 3U);
    int2  high_21 = high_20 + make_int2 (e_27) * (((*v_10)[3U]) >> make_int2 (int(14)));
    int2  low_26 = low_25 + make_int2 (e_27) * (((*v_10)[3U]) & make_int2 (int(16383)));
    uint _S424 = _S418 + 1U;
    int4  _S425 = __ldg((&(globalParams_0->matrices_0)[_S424]));
    int e_28 = pick_0(_S425, 0U);
    int2  high_22 = high_21 + make_int2 (e_28) * (((*v_10)[4U]) >> make_int2 (int(14)));
    int2  low_27 = low_26 + make_int2 (e_28) * (((*v_10)[4U]) & make_int2 (int(16383)));
    int4  _S426 = __ldg((&(globalParams_0->matrices_0)[_S424]));
    int e_29 = pick_0(_S426, 1U);
    int2  high_23 = high_22 + make_int2 (e_29) * (((*v_10)[5U]) >> make_int2 (int(14)));
    int2  low_28 = low_27 + make_int2 (e_29) * (((*v_10)[5U]) & make_int2 (int(16383)));
    int4  _S427 = __ldg((&(globalParams_0->matrices_0)[_S424]));
    int e_30 = pick_0(_S427, 2U);
    int2  high_24 = high_23 + make_int2 (e_30) * (((*v_10)[6U]) >> make_int2 (int(14)));
    int2  low_29 = low_28 + make_int2 (e_30) * (((*v_10)[6U]) & make_int2 (int(16383)));
    int4  _S428 = __ldg((&(globalParams_0->matrices_0)[_S424]));
    int e_31 = pick_0(_S428, 3U);
    mixed_0[3U] = high_24 + make_int2 (e_31) * (((*v_10)[7U]) >> make_int2 (int(14))) + ((low_29 + make_int2 (e_31) * (((*v_10)[7U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    uint _S429 = first_2 + 8U;
    int4  _S430 = __ldg((&(globalParams_0->matrices_0)[_S429]));
    int e_32 = pick_0(_S430, 0U);
    int2  _S431 = make_int2 (e_32) * (((*v_10)[0U]) >> make_int2 (int(14)));
    int2  low_30 = _S385 + make_int2 (e_32) * (((*v_10)[0U]) & make_int2 (int(16383)));
    int4  _S432 = __ldg((&(globalParams_0->matrices_0)[_S429]));
    int e_33 = pick_0(_S432, 1U);
    int2  high_25 = _S431 + make_int2 (e_33) * (((*v_10)[1U]) >> make_int2 (int(14)));
    int2  low_31 = low_30 + make_int2 (e_33) * (((*v_10)[1U]) & make_int2 (int(16383)));
    int4  _S433 = __ldg((&(globalParams_0->matrices_0)[_S429]));
    int e_34 = pick_0(_S433, 2U);
    int2  high_26 = high_25 + make_int2 (e_34) * (((*v_10)[2U]) >> make_int2 (int(14)));
    int2  low_32 = low_31 + make_int2 (e_34) * (((*v_10)[2U]) & make_int2 (int(16383)));
    int4  _S434 = __ldg((&(globalParams_0->matrices_0)[_S429]));
    int e_35 = pick_0(_S434, 3U);
    int2  high_27 = high_26 + make_int2 (e_35) * (((*v_10)[3U]) >> make_int2 (int(14)));
    int2  low_33 = low_32 + make_int2 (e_35) * (((*v_10)[3U]) & make_int2 (int(16383)));
    uint _S435 = _S429 + 1U;
    int4  _S436 = __ldg((&(globalParams_0->matrices_0)[_S435]));
    int e_36 = pick_0(_S436, 0U);
    int2  high_28 = high_27 + make_int2 (e_36) * (((*v_10)[4U]) >> make_int2 (int(14)));
    int2  low_34 = low_33 + make_int2 (e_36) * (((*v_10)[4U]) & make_int2 (int(16383)));
    int4  _S437 = __ldg((&(globalParams_0->matrices_0)[_S435]));
    int e_37 = pick_0(_S437, 1U);
    int2  high_29 = high_28 + make_int2 (e_37) * (((*v_10)[5U]) >> make_int2 (int(14)));
    int2  low_35 = low_34 + make_int2 (e_37) * (((*v_10)[5U]) & make_int2 (int(16383)));
    int4  _S438 = __ldg((&(globalParams_0->matrices_0)[_S435]));
    int e_38 = pick_0(_S438, 2U);
    int2  high_30 = high_29 + make_int2 (e_38) * (((*v_10)[6U]) >> make_int2 (int(14)));
    int2  low_36 = low_35 + make_int2 (e_38) * (((*v_10)[6U]) & make_int2 (int(16383)));
    int4  _S439 = __ldg((&(globalParams_0->matrices_0)[_S435]));
    int e_39 = pick_0(_S439, 3U);
    mixed_0[4U] = high_30 + make_int2 (e_39) * (((*v_10)[7U]) >> make_int2 (int(14))) + ((low_36 + make_int2 (e_39) * (((*v_10)[7U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    uint _S440 = first_2 + 10U;
    int4  _S441 = __ldg((&(globalParams_0->matrices_0)[_S440]));
    int e_40 = pick_0(_S441, 0U);
    int2  _S442 = make_int2 (e_40) * (((*v_10)[0U]) >> make_int2 (int(14)));
    int2  low_37 = _S385 + make_int2 (e_40) * (((*v_10)[0U]) & make_int2 (int(16383)));
    int4  _S443 = __ldg((&(globalParams_0->matrices_0)[_S440]));
    int e_41 = pick_0(_S443, 1U);
    int2  high_31 = _S442 + make_int2 (e_41) * (((*v_10)[1U]) >> make_int2 (int(14)));
    int2  low_38 = low_37 + make_int2 (e_41) * (((*v_10)[1U]) & make_int2 (int(16383)));
    int4  _S444 = __ldg((&(globalParams_0->matrices_0)[_S440]));
    int e_42 = pick_0(_S444, 2U);
    int2  high_32 = high_31 + make_int2 (e_42) * (((*v_10)[2U]) >> make_int2 (int(14)));
    int2  low_39 = low_38 + make_int2 (e_42) * (((*v_10)[2U]) & make_int2 (int(16383)));
    int4  _S445 = __ldg((&(globalParams_0->matrices_0)[_S440]));
    int e_43 = pick_0(_S445, 3U);
    int2  high_33 = high_32 + make_int2 (e_43) * (((*v_10)[3U]) >> make_int2 (int(14)));
    int2  low_40 = low_39 + make_int2 (e_43) * (((*v_10)[3U]) & make_int2 (int(16383)));
    uint _S446 = _S440 + 1U;
    int4  _S447 = __ldg((&(globalParams_0->matrices_0)[_S446]));
    int e_44 = pick_0(_S447, 0U);
    int2  high_34 = high_33 + make_int2 (e_44) * (((*v_10)[4U]) >> make_int2 (int(14)));
    int2  low_41 = low_40 + make_int2 (e_44) * (((*v_10)[4U]) & make_int2 (int(16383)));
    int4  _S448 = __ldg((&(globalParams_0->matrices_0)[_S446]));
    int e_45 = pick_0(_S448, 1U);
    int2  high_35 = high_34 + make_int2 (e_45) * (((*v_10)[5U]) >> make_int2 (int(14)));
    int2  low_42 = low_41 + make_int2 (e_45) * (((*v_10)[5U]) & make_int2 (int(16383)));
    int4  _S449 = __ldg((&(globalParams_0->matrices_0)[_S446]));
    int e_46 = pick_0(_S449, 2U);
    int2  high_36 = high_35 + make_int2 (e_46) * (((*v_10)[6U]) >> make_int2 (int(14)));
    int2  low_43 = low_42 + make_int2 (e_46) * (((*v_10)[6U]) & make_int2 (int(16383)));
    int4  _S450 = __ldg((&(globalParams_0->matrices_0)[_S446]));
    int e_47 = pick_0(_S450, 3U);
    mixed_0[5U] = high_36 + make_int2 (e_47) * (((*v_10)[7U]) >> make_int2 (int(14))) + ((low_43 + make_int2 (e_47) * (((*v_10)[7U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    uint _S451 = first_2 + 12U;
    int4  _S452 = __ldg((&(globalParams_0->matrices_0)[_S451]));
    int e_48 = pick_0(_S452, 0U);
    int2  _S453 = make_int2 (e_48) * (((*v_10)[0U]) >> make_int2 (int(14)));
    int2  low_44 = _S385 + make_int2 (e_48) * (((*v_10)[0U]) & make_int2 (int(16383)));
    int4  _S454 = __ldg((&(globalParams_0->matrices_0)[_S451]));
    int e_49 = pick_0(_S454, 1U);
    int2  high_37 = _S453 + make_int2 (e_49) * (((*v_10)[1U]) >> make_int2 (int(14)));
    int2  low_45 = low_44 + make_int2 (e_49) * (((*v_10)[1U]) & make_int2 (int(16383)));
    int4  _S455 = __ldg((&(globalParams_0->matrices_0)[_S451]));
    int e_50 = pick_0(_S455, 2U);
    int2  high_38 = high_37 + make_int2 (e_50) * (((*v_10)[2U]) >> make_int2 (int(14)));
    int2  low_46 = low_45 + make_int2 (e_50) * (((*v_10)[2U]) & make_int2 (int(16383)));
    int4  _S456 = __ldg((&(globalParams_0->matrices_0)[_S451]));
    int e_51 = pick_0(_S456, 3U);
    int2  high_39 = high_38 + make_int2 (e_51) * (((*v_10)[3U]) >> make_int2 (int(14)));
    int2  low_47 = low_46 + make_int2 (e_51) * (((*v_10)[3U]) & make_int2 (int(16383)));
    uint _S457 = _S451 + 1U;
    int4  _S458 = __ldg((&(globalParams_0->matrices_0)[_S457]));
    int e_52 = pick_0(_S458, 0U);
    int2  high_40 = high_39 + make_int2 (e_52) * (((*v_10)[4U]) >> make_int2 (int(14)));
    int2  low_48 = low_47 + make_int2 (e_52) * (((*v_10)[4U]) & make_int2 (int(16383)));
    int4  _S459 = __ldg((&(globalParams_0->matrices_0)[_S457]));
    int e_53 = pick_0(_S459, 1U);
    int2  high_41 = high_40 + make_int2 (e_53) * (((*v_10)[5U]) >> make_int2 (int(14)));
    int2  low_49 = low_48 + make_int2 (e_53) * (((*v_10)[5U]) & make_int2 (int(16383)));
    int4  _S460 = __ldg((&(globalParams_0->matrices_0)[_S457]));
    int e_54 = pick_0(_S460, 2U);
    int2  high_42 = high_41 + make_int2 (e_54) * (((*v_10)[6U]) >> make_int2 (int(14)));
    int2  low_50 = low_49 + make_int2 (e_54) * (((*v_10)[6U]) & make_int2 (int(16383)));
    int4  _S461 = __ldg((&(globalParams_0->matrices_0)[_S457]));
    int e_55 = pick_0(_S461, 3U);
    mixed_0[6U] = high_42 + make_int2 (e_55) * (((*v_10)[7U]) >> make_int2 (int(14))) + ((low_50 + make_int2 (e_55) * (((*v_10)[7U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    uint _S462 = first_2 + 14U;
    int4  _S463 = __ldg((&(globalParams_0->matrices_0)[_S462]));
    int e_56 = pick_0(_S463, 0U);
    int2  _S464 = make_int2 (e_56) * (((*v_10)[0U]) >> make_int2 (int(14)));
    int2  low_51 = _S385 + make_int2 (e_56) * (((*v_10)[0U]) & make_int2 (int(16383)));
    int4  _S465 = __ldg((&(globalParams_0->matrices_0)[_S462]));
    int e_57 = pick_0(_S465, 1U);
    int2  high_43 = _S464 + make_int2 (e_57) * (((*v_10)[1U]) >> make_int2 (int(14)));
    int2  low_52 = low_51 + make_int2 (e_57) * (((*v_10)[1U]) & make_int2 (int(16383)));
    int4  _S466 = __ldg((&(globalParams_0->matrices_0)[_S462]));
    int e_58 = pick_0(_S466, 2U);
    int2  high_44 = high_43 + make_int2 (e_58) * (((*v_10)[2U]) >> make_int2 (int(14)));
    int2  low_53 = low_52 + make_int2 (e_58) * (((*v_10)[2U]) & make_int2 (int(16383)));
    int4  _S467 = __ldg((&(globalParams_0->matrices_0)[_S462]));
    int e_59 = pick_0(_S467, 3U);
    int2  high_45 = high_44 + make_int2 (e_59) * (((*v_10)[3U]) >> make_int2 (int(14)));
    int2  low_54 = low_53 + make_int2 (e_59) * (((*v_10)[3U]) & make_int2 (int(16383)));
    uint _S468 = _S462 + 1U;
    int4  _S469 = __ldg((&(globalParams_0->matrices_0)[_S468]));
    int e_60 = pick_0(_S469, 0U);
    int2  high_46 = high_45 + make_int2 (e_60) * (((*v_10)[4U]) >> make_int2 (int(14)));
    int2  low_55 = low_54 + make_int2 (e_60) * (((*v_10)[4U]) & make_int2 (int(16383)));
    int4  _S470 = __ldg((&(globalParams_0->matrices_0)[_S468]));
    int e_61 = pick_0(_S470, 1U);
    int2  high_47 = high_46 + make_int2 (e_61) * (((*v_10)[5U]) >> make_int2 (int(14)));
    int2  low_56 = low_55 + make_int2 (e_61) * (((*v_10)[5U]) & make_int2 (int(16383)));
    int4  _S471 = __ldg((&(globalParams_0->matrices_0)[_S468]));
    int e_62 = pick_0(_S471, 2U);
    int2  high_48 = high_47 + make_int2 (e_62) * (((*v_10)[6U]) >> make_int2 (int(14)));
    int2  low_57 = low_56 + make_int2 (e_62) * (((*v_10)[6U]) & make_int2 (int(16383)));
    int4  _S472 = __ldg((&(globalParams_0->matrices_0)[_S468]));
    int e_63 = pick_0(_S472, 3U);
    mixed_0[7U] = high_48 + make_int2 (e_63) * (((*v_10)[7U]) >> make_int2 (int(14))) + ((low_57 + make_int2 (e_63) * (((*v_10)[7U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    *v_10 = mixed_0;
    return;
}

static __device__ void unmix_classes_1(FixedArray<int2 , 6>  * v_11, uint first_3)
{
    int2  _S473 = make_int2 (int(8192));
    int4  _S474 = __ldg((&(globalParams_0->matrices_0)[first_3]));
    int e_64 = pick_0(_S474, 0U);
    int2  _S475 = make_int2 (e_64) * (((*v_11)[0U]) >> make_int2 (int(14)));
    int2  low_58 = _S473 + make_int2 (e_64) * (((*v_11)[0U]) & make_int2 (int(16383)));
    int4  _S476 = __ldg((&(globalParams_0->matrices_0)[first_3]));
    int e_65 = pick_0(_S476, 1U);
    int2  high_49 = _S475 + make_int2 (e_65) * (((*v_11)[1U]) >> make_int2 (int(14)));
    int2  low_59 = low_58 + make_int2 (e_65) * (((*v_11)[1U]) & make_int2 (int(16383)));
    int4  _S477 = __ldg((&(globalParams_0->matrices_0)[first_3]));
    int e_66 = pick_0(_S477, 2U);
    int2  high_50 = high_49 + make_int2 (e_66) * (((*v_11)[2U]) >> make_int2 (int(14)));
    int2  low_60 = low_59 + make_int2 (e_66) * (((*v_11)[2U]) & make_int2 (int(16383)));
    int4  _S478 = __ldg((&(globalParams_0->matrices_0)[first_3]));
    int e_67 = pick_0(_S478, 3U);
    int2  high_51 = high_50 + make_int2 (e_67) * (((*v_11)[3U]) >> make_int2 (int(14)));
    int2  low_61 = low_60 + make_int2 (e_67) * (((*v_11)[3U]) & make_int2 (int(16383)));
    uint _S479 = first_3 + 1U;
    int4  _S480 = __ldg((&(globalParams_0->matrices_0)[_S479]));
    int e_68 = pick_0(_S480, 0U);
    int2  high_52 = high_51 + make_int2 (e_68) * (((*v_11)[4U]) >> make_int2 (int(14)));
    int2  low_62 = low_61 + make_int2 (e_68) * (((*v_11)[4U]) & make_int2 (int(16383)));
    int4  _S481 = __ldg((&(globalParams_0->matrices_0)[_S479]));
    int e_69 = pick_0(_S481, 1U);
    FixedArray<int2 , 6>  mixed_1;
    mixed_1[0U] = high_52 + make_int2 (e_69) * (((*v_11)[5U]) >> make_int2 (int(14))) + ((low_62 + make_int2 (e_69) * (((*v_11)[5U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    uint _S482 = first_3 + 2U;
    int4  _S483 = __ldg((&(globalParams_0->matrices_0)[_S482]));
    int e_70 = pick_0(_S483, 0U);
    int2  _S484 = make_int2 (e_70) * (((*v_11)[0U]) >> make_int2 (int(14)));
    int2  low_63 = _S473 + make_int2 (e_70) * (((*v_11)[0U]) & make_int2 (int(16383)));
    int4  _S485 = __ldg((&(globalParams_0->matrices_0)[_S482]));
    int e_71 = pick_0(_S485, 1U);
    int2  high_53 = _S484 + make_int2 (e_71) * (((*v_11)[1U]) >> make_int2 (int(14)));
    int2  low_64 = low_63 + make_int2 (e_71) * (((*v_11)[1U]) & make_int2 (int(16383)));
    int4  _S486 = __ldg((&(globalParams_0->matrices_0)[_S482]));
    int e_72 = pick_0(_S486, 2U);
    int2  high_54 = high_53 + make_int2 (e_72) * (((*v_11)[2U]) >> make_int2 (int(14)));
    int2  low_65 = low_64 + make_int2 (e_72) * (((*v_11)[2U]) & make_int2 (int(16383)));
    int4  _S487 = __ldg((&(globalParams_0->matrices_0)[_S482]));
    int e_73 = pick_0(_S487, 3U);
    int2  high_55 = high_54 + make_int2 (e_73) * (((*v_11)[3U]) >> make_int2 (int(14)));
    int2  low_66 = low_65 + make_int2 (e_73) * (((*v_11)[3U]) & make_int2 (int(16383)));
    uint _S488 = _S482 + 1U;
    int4  _S489 = __ldg((&(globalParams_0->matrices_0)[_S488]));
    int e_74 = pick_0(_S489, 0U);
    int2  high_56 = high_55 + make_int2 (e_74) * (((*v_11)[4U]) >> make_int2 (int(14)));
    int2  low_67 = low_66 + make_int2 (e_74) * (((*v_11)[4U]) & make_int2 (int(16383)));
    int4  _S490 = __ldg((&(globalParams_0->matrices_0)[_S488]));
    int e_75 = pick_0(_S490, 1U);
    mixed_1[1U] = high_56 + make_int2 (e_75) * (((*v_11)[5U]) >> make_int2 (int(14))) + ((low_67 + make_int2 (e_75) * (((*v_11)[5U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    uint _S491 = first_3 + 4U;
    int4  _S492 = __ldg((&(globalParams_0->matrices_0)[_S491]));
    int e_76 = pick_0(_S492, 0U);
    int2  _S493 = make_int2 (e_76) * (((*v_11)[0U]) >> make_int2 (int(14)));
    int2  low_68 = _S473 + make_int2 (e_76) * (((*v_11)[0U]) & make_int2 (int(16383)));
    int4  _S494 = __ldg((&(globalParams_0->matrices_0)[_S491]));
    int e_77 = pick_0(_S494, 1U);
    int2  high_57 = _S493 + make_int2 (e_77) * (((*v_11)[1U]) >> make_int2 (int(14)));
    int2  low_69 = low_68 + make_int2 (e_77) * (((*v_11)[1U]) & make_int2 (int(16383)));
    int4  _S495 = __ldg((&(globalParams_0->matrices_0)[_S491]));
    int e_78 = pick_0(_S495, 2U);
    int2  high_58 = high_57 + make_int2 (e_78) * (((*v_11)[2U]) >> make_int2 (int(14)));
    int2  low_70 = low_69 + make_int2 (e_78) * (((*v_11)[2U]) & make_int2 (int(16383)));
    int4  _S496 = __ldg((&(globalParams_0->matrices_0)[_S491]));
    int e_79 = pick_0(_S496, 3U);
    int2  high_59 = high_58 + make_int2 (e_79) * (((*v_11)[3U]) >> make_int2 (int(14)));
    int2  low_71 = low_70 + make_int2 (e_79) * (((*v_11)[3U]) & make_int2 (int(16383)));
    uint _S497 = _S491 + 1U;
    int4  _S498 = __ldg((&(globalParams_0->matrices_0)[_S497]));
    int e_80 = pick_0(_S498, 0U);
    int2  high_60 = high_59 + make_int2 (e_80) * (((*v_11)[4U]) >> make_int2 (int(14)));
    int2  low_72 = low_71 + make_int2 (e_80) * (((*v_11)[4U]) & make_int2 (int(16383)));
    int4  _S499 = __ldg((&(globalParams_0->matrices_0)[_S497]));
    int e_81 = pick_0(_S499, 1U);
    mixed_1[2U] = high_60 + make_int2 (e_81) * (((*v_11)[5U]) >> make_int2 (int(14))) + ((low_72 + make_int2 (e_81) * (((*v_11)[5U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    uint _S500 = first_3 + 6U;
    int4  _S501 = __ldg((&(globalParams_0->matrices_0)[_S500]));
    int e_82 = pick_0(_S501, 0U);
    int2  _S502 = make_int2 (e_82) * (((*v_11)[0U]) >> make_int2 (int(14)));
    int2  low_73 = _S473 + make_int2 (e_82) * (((*v_11)[0U]) & make_int2 (int(16383)));
    int4  _S503 = __ldg((&(globalParams_0->matrices_0)[_S500]));
    int e_83 = pick_0(_S503, 1U);
    int2  high_61 = _S502 + make_int2 (e_83) * (((*v_11)[1U]) >> make_int2 (int(14)));
    int2  low_74 = low_73 + make_int2 (e_83) * (((*v_11)[1U]) & make_int2 (int(16383)));
    int4  _S504 = __ldg((&(globalParams_0->matrices_0)[_S500]));
    int e_84 = pick_0(_S504, 2U);
    int2  high_62 = high_61 + make_int2 (e_84) * (((*v_11)[2U]) >> make_int2 (int(14)));
    int2  low_75 = low_74 + make_int2 (e_84) * (((*v_11)[2U]) & make_int2 (int(16383)));
    int4  _S505 = __ldg((&(globalParams_0->matrices_0)[_S500]));
    int e_85 = pick_0(_S505, 3U);
    int2  high_63 = high_62 + make_int2 (e_85) * (((*v_11)[3U]) >> make_int2 (int(14)));
    int2  low_76 = low_75 + make_int2 (e_85) * (((*v_11)[3U]) & make_int2 (int(16383)));
    uint _S506 = _S500 + 1U;
    int4  _S507 = __ldg((&(globalParams_0->matrices_0)[_S506]));
    int e_86 = pick_0(_S507, 0U);
    int2  high_64 = high_63 + make_int2 (e_86) * (((*v_11)[4U]) >> make_int2 (int(14)));
    int2  low_77 = low_76 + make_int2 (e_86) * (((*v_11)[4U]) & make_int2 (int(16383)));
    int4  _S508 = __ldg((&(globalParams_0->matrices_0)[_S506]));
    int e_87 = pick_0(_S508, 1U);
    mixed_1[3U] = high_64 + make_int2 (e_87) * (((*v_11)[5U]) >> make_int2 (int(14))) + ((low_77 + make_int2 (e_87) * (((*v_11)[5U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    uint _S509 = first_3 + 8U;
    int4  _S510 = __ldg((&(globalParams_0->matrices_0)[_S509]));
    int e_88 = pick_0(_S510, 0U);
    int2  _S511 = make_int2 (e_88) * (((*v_11)[0U]) >> make_int2 (int(14)));
    int2  low_78 = _S473 + make_int2 (e_88) * (((*v_11)[0U]) & make_int2 (int(16383)));
    int4  _S512 = __ldg((&(globalParams_0->matrices_0)[_S509]));
    int e_89 = pick_0(_S512, 1U);
    int2  high_65 = _S511 + make_int2 (e_89) * (((*v_11)[1U]) >> make_int2 (int(14)));
    int2  low_79 = low_78 + make_int2 (e_89) * (((*v_11)[1U]) & make_int2 (int(16383)));
    int4  _S513 = __ldg((&(globalParams_0->matrices_0)[_S509]));
    int e_90 = pick_0(_S513, 2U);
    int2  high_66 = high_65 + make_int2 (e_90) * (((*v_11)[2U]) >> make_int2 (int(14)));
    int2  low_80 = low_79 + make_int2 (e_90) * (((*v_11)[2U]) & make_int2 (int(16383)));
    int4  _S514 = __ldg((&(globalParams_0->matrices_0)[_S509]));
    int e_91 = pick_0(_S514, 3U);
    int2  high_67 = high_66 + make_int2 (e_91) * (((*v_11)[3U]) >> make_int2 (int(14)));
    int2  low_81 = low_80 + make_int2 (e_91) * (((*v_11)[3U]) & make_int2 (int(16383)));
    uint _S515 = _S509 + 1U;
    int4  _S516 = __ldg((&(globalParams_0->matrices_0)[_S515]));
    int e_92 = pick_0(_S516, 0U);
    int2  high_68 = high_67 + make_int2 (e_92) * (((*v_11)[4U]) >> make_int2 (int(14)));
    int2  low_82 = low_81 + make_int2 (e_92) * (((*v_11)[4U]) & make_int2 (int(16383)));
    int4  _S517 = __ldg((&(globalParams_0->matrices_0)[_S515]));
    int e_93 = pick_0(_S517, 1U);
    mixed_1[4U] = high_68 + make_int2 (e_93) * (((*v_11)[5U]) >> make_int2 (int(14))) + ((low_82 + make_int2 (e_93) * (((*v_11)[5U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    uint _S518 = first_3 + 10U;
    int4  _S519 = __ldg((&(globalParams_0->matrices_0)[_S518]));
    int e_94 = pick_0(_S519, 0U);
    int2  _S520 = make_int2 (e_94) * (((*v_11)[0U]) >> make_int2 (int(14)));
    int2  low_83 = _S473 + make_int2 (e_94) * (((*v_11)[0U]) & make_int2 (int(16383)));
    int4  _S521 = __ldg((&(globalParams_0->matrices_0)[_S518]));
    int e_95 = pick_0(_S521, 1U);
    int2  high_69 = _S520 + make_int2 (e_95) * (((*v_11)[1U]) >> make_int2 (int(14)));
    int2  low_84 = low_83 + make_int2 (e_95) * (((*v_11)[1U]) & make_int2 (int(16383)));
    int4  _S522 = __ldg((&(globalParams_0->matrices_0)[_S518]));
    int e_96 = pick_0(_S522, 2U);
    int2  high_70 = high_69 + make_int2 (e_96) * (((*v_11)[2U]) >> make_int2 (int(14)));
    int2  low_85 = low_84 + make_int2 (e_96) * (((*v_11)[2U]) & make_int2 (int(16383)));
    int4  _S523 = __ldg((&(globalParams_0->matrices_0)[_S518]));
    int e_97 = pick_0(_S523, 3U);
    int2  high_71 = high_70 + make_int2 (e_97) * (((*v_11)[3U]) >> make_int2 (int(14)));
    int2  low_86 = low_85 + make_int2 (e_97) * (((*v_11)[3U]) & make_int2 (int(16383)));
    uint _S524 = _S518 + 1U;
    int4  _S525 = __ldg((&(globalParams_0->matrices_0)[_S524]));
    int e_98 = pick_0(_S525, 0U);
    int2  high_72 = high_71 + make_int2 (e_98) * (((*v_11)[4U]) >> make_int2 (int(14)));
    int2  low_87 = low_86 + make_int2 (e_98) * (((*v_11)[4U]) & make_int2 (int(16383)));
    int4  _S526 = __ldg((&(globalParams_0->matrices_0)[_S524]));
    int e_99 = pick_0(_S526, 1U);
    mixed_1[5U] = high_72 + make_int2 (e_99) * (((*v_11)[5U]) >> make_int2 (int(14))) + ((low_87 + make_int2 (e_99) * (((*v_11)[5U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    *v_11 = mixed_1;
    return;
}

static __device__ void unmix_classes_2(FixedArray<int2 , 4>  * v_12, uint first_4)
{
    int2  _S527 = make_int2 (int(8192));
    int4  _S528 = __ldg((&(globalParams_0->matrices_0)[first_4]));
    int e_100 = pick_0(_S528, 0U);
    int2  _S529 = make_int2 (e_100) * (((*v_12)[0U]) >> make_int2 (int(14)));
    int2  low_88 = _S527 + make_int2 (e_100) * (((*v_12)[0U]) & make_int2 (int(16383)));
    int4  _S530 = __ldg((&(globalParams_0->matrices_0)[first_4]));
    int e_101 = pick_0(_S530, 1U);
    int2  high_73 = _S529 + make_int2 (e_101) * (((*v_12)[1U]) >> make_int2 (int(14)));
    int2  low_89 = low_88 + make_int2 (e_101) * (((*v_12)[1U]) & make_int2 (int(16383)));
    int4  _S531 = __ldg((&(globalParams_0->matrices_0)[first_4]));
    int e_102 = pick_0(_S531, 2U);
    int2  high_74 = high_73 + make_int2 (e_102) * (((*v_12)[2U]) >> make_int2 (int(14)));
    int2  low_90 = low_89 + make_int2 (e_102) * (((*v_12)[2U]) & make_int2 (int(16383)));
    int4  _S532 = __ldg((&(globalParams_0->matrices_0)[first_4]));
    int e_103 = pick_0(_S532, 3U);
    FixedArray<int2 , 4>  mixed_2;
    mixed_2[0U] = high_74 + make_int2 (e_103) * (((*v_12)[3U]) >> make_int2 (int(14))) + ((low_90 + make_int2 (e_103) * (((*v_12)[3U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    uint _S533 = first_4 + 2U;
    int4  _S534 = __ldg((&(globalParams_0->matrices_0)[_S533]));
    int e_104 = pick_0(_S534, 0U);
    int2  _S535 = make_int2 (e_104) * (((*v_12)[0U]) >> make_int2 (int(14)));
    int2  low_91 = _S527 + make_int2 (e_104) * (((*v_12)[0U]) & make_int2 (int(16383)));
    int4  _S536 = __ldg((&(globalParams_0->matrices_0)[_S533]));
    int e_105 = pick_0(_S536, 1U);
    int2  high_75 = _S535 + make_int2 (e_105) * (((*v_12)[1U]) >> make_int2 (int(14)));
    int2  low_92 = low_91 + make_int2 (e_105) * (((*v_12)[1U]) & make_int2 (int(16383)));
    int4  _S537 = __ldg((&(globalParams_0->matrices_0)[_S533]));
    int e_106 = pick_0(_S537, 2U);
    int2  high_76 = high_75 + make_int2 (e_106) * (((*v_12)[2U]) >> make_int2 (int(14)));
    int2  low_93 = low_92 + make_int2 (e_106) * (((*v_12)[2U]) & make_int2 (int(16383)));
    int4  _S538 = __ldg((&(globalParams_0->matrices_0)[_S533]));
    int e_107 = pick_0(_S538, 3U);
    mixed_2[1U] = high_76 + make_int2 (e_107) * (((*v_12)[3U]) >> make_int2 (int(14))) + ((low_93 + make_int2 (e_107) * (((*v_12)[3U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    uint _S539 = first_4 + 4U;
    int4  _S540 = __ldg((&(globalParams_0->matrices_0)[_S539]));
    int e_108 = pick_0(_S540, 0U);
    int2  _S541 = make_int2 (e_108) * (((*v_12)[0U]) >> make_int2 (int(14)));
    int2  low_94 = _S527 + make_int2 (e_108) * (((*v_12)[0U]) & make_int2 (int(16383)));
    int4  _S542 = __ldg((&(globalParams_0->matrices_0)[_S539]));
    int e_109 = pick_0(_S542, 1U);
    int2  high_77 = _S541 + make_int2 (e_109) * (((*v_12)[1U]) >> make_int2 (int(14)));
    int2  low_95 = low_94 + make_int2 (e_109) * (((*v_12)[1U]) & make_int2 (int(16383)));
    int4  _S543 = __ldg((&(globalParams_0->matrices_0)[_S539]));
    int e_110 = pick_0(_S543, 2U);
    int2  high_78 = high_77 + make_int2 (e_110) * (((*v_12)[2U]) >> make_int2 (int(14)));
    int2  low_96 = low_95 + make_int2 (e_110) * (((*v_12)[2U]) & make_int2 (int(16383)));
    int4  _S544 = __ldg((&(globalParams_0->matrices_0)[_S539]));
    int e_111 = pick_0(_S544, 3U);
    mixed_2[2U] = high_78 + make_int2 (e_111) * (((*v_12)[3U]) >> make_int2 (int(14))) + ((low_96 + make_int2 (e_111) * (((*v_12)[3U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    uint _S545 = first_4 + 6U;
    int4  _S546 = __ldg((&(globalParams_0->matrices_0)[_S545]));
    int e_112 = pick_0(_S546, 0U);
    int2  _S547 = make_int2 (e_112) * (((*v_12)[0U]) >> make_int2 (int(14)));
    int2  low_97 = _S527 + make_int2 (e_112) * (((*v_12)[0U]) & make_int2 (int(16383)));
    int4  _S548 = __ldg((&(globalParams_0->matrices_0)[_S545]));
    int e_113 = pick_0(_S548, 1U);
    int2  high_79 = _S547 + make_int2 (e_113) * (((*v_12)[1U]) >> make_int2 (int(14)));
    int2  low_98 = low_97 + make_int2 (e_113) * (((*v_12)[1U]) & make_int2 (int(16383)));
    int4  _S549 = __ldg((&(globalParams_0->matrices_0)[_S545]));
    int e_114 = pick_0(_S549, 2U);
    int2  high_80 = high_79 + make_int2 (e_114) * (((*v_12)[2U]) >> make_int2 (int(14)));
    int2  low_99 = low_98 + make_int2 (e_114) * (((*v_12)[2U]) & make_int2 (int(16383)));
    int4  _S550 = __ldg((&(globalParams_0->matrices_0)[_S545]));
    int e_115 = pick_0(_S550, 3U);
    mixed_2[3U] = high_80 + make_int2 (e_115) * (((*v_12)[3U]) >> make_int2 (int(14))) + ((low_99 + make_int2 (e_115) * (((*v_12)[3U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    *v_12 = mixed_2;
    return;
}

static __device__ void unmix_classes_3(FixedArray<int2 , 2>  * v_13, uint first_5)
{
    int2  _S551 = make_int2 (int(8192));
    int4  _S552 = __ldg((&(globalParams_0->matrices_0)[first_5]));
    int e_116 = pick_0(_S552, 0U);
    int2  _S553 = make_int2 (e_116) * (((*v_13)[0U]) >> make_int2 (int(14)));
    int2  low_100 = _S551 + make_int2 (e_116) * (((*v_13)[0U]) & make_int2 (int(16383)));
    int4  _S554 = __ldg((&(globalParams_0->matrices_0)[first_5]));
    int e_117 = pick_0(_S554, 1U);
    FixedArray<int2 , 2>  mixed_3;
    mixed_3[0U] = _S553 + make_int2 (e_117) * (((*v_13)[1U]) >> make_int2 (int(14))) + ((low_100 + make_int2 (e_117) * (((*v_13)[1U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    uint _S555 = first_5 + 2U;
    int4  _S556 = __ldg((&(globalParams_0->matrices_0)[_S555]));
    int e_118 = pick_0(_S556, 0U);
    int2  _S557 = make_int2 (e_118) * (((*v_13)[0U]) >> make_int2 (int(14)));
    int2  low_101 = _S551 + make_int2 (e_118) * (((*v_13)[0U]) & make_int2 (int(16383)));
    int4  _S558 = __ldg((&(globalParams_0->matrices_0)[_S555]));
    int e_119 = pick_0(_S558, 1U);
    mixed_3[1U] = _S557 + make_int2 (e_119) * (((*v_13)[1U]) >> make_int2 (int(14))) + ((low_101 + make_int2 (e_119) * (((*v_13)[1U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    *v_13 = mixed_3;
    return;
}

static __device__ void unmix_classes_4(FixedArray<int2 , 1>  * v_14, uint first_6)
{
    int2  _S559 = make_int2 (int(8192));
    int4  _S560 = __ldg((&(globalParams_0->matrices_0)[first_6]));
    int e_120 = pick_0(_S560, 0U);
    FixedArray<int2 , 1>  mixed_4;
    mixed_4[0U] = make_int2 (e_120) * (((*v_14)[0U]) >> make_int2 (int(14))) + ((_S559 + make_int2 (e_120) * (((*v_14)[0U]) & make_int2 (int(16383)))) >> make_int2 (int(14)));
    *v_14 = mixed_4;
    return;
}

struct bit_stream_0
{
    uint next_2;
    uint last_0;
    uint raw_0;
    uint lane_0;
    uint below_0;
    uint states_0;
};

static __device__ uint context_of_0(uint v_15)
{
    return uint(clamp_1(int((F32_asuint((float(v_15)))) >> int(21)) - int(528), int(0), int(63)));
}

static __device__ uint octet_sum_0(uint v_16, uint lane_1)
{
    uint _S561 = (__shfl_sync(0xffffffffu, (v_16), (lane_1 ^ 1U)));
    uint _S562 = v_16 + _S561;
    uint _S563 = (__shfl_sync(0xffffffffu, (_S562), (lane_1 ^ 2U)));
    uint _S564 = _S562 + _S563;
    uint _S565 = (__shfl_sync(0xffffffffu, (_S564), (lane_1 ^ 4U)));
    return _S564 + _S565;
}

__device__ __shared__ FixedArray<uint, 32>  state_0;

static __device__ uint refill_0(bit_stream_0 * d_0, uint x_6, bool on_1)
{
    bool need_0;
    if(on_1)
    {
        need_0 = x_6 < 65536U;
    }
    else
    {
        need_0 = false;
    }
    uint who_0 = (__ballot_sync(0xffffffffu, (need_0)));
    uint _S566;
    if(need_0)
    {
        uint _S567 = x_6 << int(16);
        ushort _S568 = __ldg((&(globalParams_0->words_0)[(U32_min((d_0->next_2 + (U32_countbits((who_0 & (d_0->below_0))))), (d_0->last_0)))]));
        _S566 = _S567 | uint(_S568);
    }
    else
    {
        _S566 = x_6;
    }
    d_0->next_2 = d_0->next_2 + (U32_countbits((who_0)));
    return _S566;
}

static __device__ bool read_choices_0(bit_stream_0 * d_1, uint zero_0, bool on_2)
{
    uint who_1 = (__ballot_sync(0xffffffffu, (on_2)));
    uint rank_0 = (U32_countbits((who_1 & (d_1->below_0))));
    uint _S569 = (U32_countbits((who_1)));
    uint _S570 = rank_0 & (d_1->states_0 - 1U);
    bool result_1 = false;
    uint from_0 = 0U;
    for(;;)
    {
        if(from_0 < _S569)
        {
        }
        else
        {
            break;
        }
        bool now_2;
        if(on_2)
        {
            now_2 = (rank_0 - from_0) < (d_1->states_0);
        }
        else
        {
            now_2 = false;
        }
        uint x_7;
        if(now_2)
        {
            x_7 = (*&state_0)[_S570];
        }
        else
        {
            x_7 = 0U;
        }
        uint slot_0 = x_7 & 4095U;
        bool one_0 = slot_0 >= zero_0;
        uint _S571;
        if(one_0)
        {
            _S571 = 4096U - zero_0;
        }
        else
        {
            _S571 = zero_0;
        }
        uint _S572 = _S571 * (x_7 >> int(12)) + slot_0;
        uint _S573;
        if(one_0)
        {
            _S573 = zero_0;
        }
        else
        {
            _S573 = 0U;
        }
        uint x_8 = refill_0(d_1, _S572 - _S573, now_2);
        if(now_2)
        {
            (*&state_0)[_S570] = x_8;
            result_1 = one_0;
        }
        __syncthreads();
        from_0 = from_0 + d_1->states_0;
    }
    return result_1;
}

static __device__ bool read_flags_0(bit_stream_0 * d_2, uint v_17, bool on_3, bool * after_0)
{
    uint sum_16 = octet_sum_0(v_17, d_2->lane_0);
    bool ask_0 = sum_16 < 4915U;
    *after_0 = false;
    bool leads_0;
    if(on_3)
    {
        leads_0 = ask_0;
    }
    else
    {
        leads_0 = false;
    }
    uint _S574 = (__ballot_sync(0xffffffffu, (leads_0)));
    if(_S574 == 0U)
    {
        return on_3;
    }
    if(on_3)
    {
        leads_0 = ask_0;
    }
    else
    {
        leads_0 = false;
    }
    if(leads_0)
    {
        leads_0 = ((d_2->lane_0) & 7U) == 0U;
    }
    else
    {
        leads_0 = false;
    }
    ushort _S575 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->flags_0[context_of_0(sum_16)]);
    bool _S576 = read_choices_0(d_2, uint(_S575), leads_0);
    uint said_0 = (__ballot_sync(0xffffffffu, (_S576)));
    if(on_3)
    {
        leads_0 = ask_0;
    }
    else
    {
        leads_0 = false;
    }
    if(leads_0)
    {
        leads_0 = ((said_0 >> ((d_2->lane_0) & 24U)) & 1U) != 0U;
    }
    else
    {
        leads_0 = false;
    }
    *after_0 = leads_0;
    if(on_3)
    {
        if(!ask_0)
        {
            leads_0 = true;
        }
        else
        {
            leads_0 = *after_0;
        }
    }
    else
    {
        leads_0 = false;
    }
    return leads_0;
}

struct found_symbol_0
{
    uint symbol_0;
    uint size_0;
    uint from_1;
};

static __device__ found_symbol_0 walk_0(uint context_0, uint slot_1)
{
    uint at_6 = context_0 * 16U;
    found_symbol_0 f_0;
    (&f_0)->from_1 = 0U;
    (&f_0)->symbol_0 = 0U;
    ushort _S577 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->symbols_0[at_6]);
    (&f_0)->size_0 = uint(_S577);
    for(;;)
    {
        bool _S578;
        if((slot_1 - (&f_0)->from_1) >= ((&f_0)->size_0))
        {
            _S578 = ((&f_0)->symbol_0) < 15U;
        }
        else
        {
            _S578 = false;
        }
        if(_S578)
        {
        }
        else
        {
            break;
        }
        (&f_0)->from_1 = (&f_0)->from_1 + (&f_0)->size_0;
        uint _S579 = (&f_0)->symbol_0 + 1U;
        (&f_0)->symbol_0 = _S579;
        ushort _S580 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->symbols_0[at_6 + _S579]);
        (&f_0)->size_0 = uint(_S580);
    }
    return f_0;
}

static __device__ uint bucket_of_0(uint x_9)
{
    return ((F32_asuint((float(((~x_9) & 4095U) | 1U)))) >> int(21)) - 508U;
}

static __device__ uint read_symbols_0(bit_stream_0 * d_3, uint context_1, bool on_4, bool rare_0)
{
    uint who_2 = (__ballot_sync(0xffffffffu, (on_4)));
    uint rank_1 = (U32_countbits((who_2 & (d_3->below_0))));
    uint _S581 = (U32_countbits((who_2)));
    uint _S582 = rank_1 & (d_3->states_0 - 1U);
    uint symbol_1 = 0U;
    uint from_2 = 0U;
    for(;;)
    {
        if(from_2 < _S581)
        {
        }
        else
        {
            break;
        }
        bool now_3;
        if(on_4)
        {
            now_3 = (rank_1 - from_2) < (d_3->states_0);
        }
        else
        {
            now_3 = false;
        }
        uint x_10;
        if(now_3)
        {
            x_10 = (*&state_0)[_S582];
        }
        else
        {
            x_10 = 0U;
        }
        uint slot_2 = x_10 & 4095U;
        found_symbol_0 f_1;
        if(rare_0)
        {
            f_1 = walk_0(context_1, slot_2);
        }
        else
        {
            uint2  _S583 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->buckets_0[context_1 * 48U + bucket_of_0(x_10)]);
            uint _S584 = _S583.x;
            uint at_7 = _S584 & 65535U;
            bool second_1 = slot_2 >= at_7;
            uint _S585;
            if(second_1)
            {
                _S585 = (_S583.y) & 65535U;
            }
            else
            {
                _S585 = _S584 >> int(16);
            }
            (&f_1)->size_0 = _S585;
            uint _S586 = (_S583.y) >> int(16);
            int _S587;
            if(second_1)
            {
                _S587 = int(0);
            }
            else
            {
                _S587 = int(1);
            }
            (&f_1)->symbol_0 = _S586 - uint(_S587);
            uint _S588;
            if(second_1)
            {
                _S588 = 0U;
            }
            else
            {
                _S588 = _S584 >> int(16);
            }
            (&f_1)->from_1 = at_7 - _S588;
            bool _S589;
            if(now_3)
            {
                _S589 = ((&f_1)->size_0) == 0U;
            }
            else
            {
                _S589 = false;
            }
            if(_S589)
            {
                f_1 = walk_0(context_1, slot_2);
            }
        }
        uint x_11 = refill_0(d_3, (&f_1)->size_0 * (x_10 >> int(12)) + slot_2 - (&f_1)->from_1, now_3);
        if(now_3)
        {
            (*&state_0)[_S582] = x_11;
            symbol_1 = (&f_1)->symbol_0;
        }
        __syncthreads();
        from_2 = from_2 + d_3->states_0;
    }
    return symbol_1;
}

static __device__ uint raw_bits_0(uint context_2)
{
    return ((U32_max((context_2), (41U))) - 41U) >> int(2);
}

static __device__ bool some_0(bool on_5)
{
    uint _S590 = (__ballot_sync(0xffffffffu, (on_5)));
    return _S590 != 0U;
}

__device__ __shared__ FixedArray<uint, 3>  ends_0;

static __device__ uint swapped_0(uint v_18)
{
    return (((v_18 << int(24)) | ((v_18 & 65280U) << int(8))) | ((v_18 >> int(8)) & 65280U)) | (v_18 >> int(24));
}

static __device__ uint raw_window_0(uint p_5)
{
    uint _S591 = p_5 + (*&ends_0)[int(2)];
    int j_3 = int((*&ends_0)[int(1)] - 1U - (_S591 >> int(5)));
    int least_0 = int((*&ends_0)[int(0)]);
    uint _S592 = (globalParams_0->payload_0).Load<uint >(uint(int(4U * uint((I32_max((j_3), (least_0)))))));
    uint _S593 = (globalParams_0->payload_0).Load<uint >(uint(int(4U * uint((I32_max((j_3 - int(1)), (least_0)))))));
    uint _S594 = _S591 & 31U;
    return ((swapped_0(_S592)) >> _S594) | (((swapped_0(_S593)) << int(1)) << (31U - _S594));
}

static __device__ uint finish_0(bit_stream_0 * d_4, uint w_0, uint shift_1, bool on_6)
{
    bool _S595;
    if(on_6)
    {
        if(w_0 == 15U)
        {
            _S595 = true;
        }
        else
        {
            _S595 = shift_1 != 0U;
        }
    }
    else
    {
        _S595 = false;
    }
    bool _S596 = some_0(_S595);
    if(!_S596)
    {
        return w_0;
    }
    if(on_6)
    {
        _S595 = w_0 == 15U;
    }
    else
    {
        _S595 = false;
    }
    uint _S597 = (__ballot_sync(0xffffffffu, (_S595)));
    uint need_1;
    if(on_6)
    {
        need_1 = shift_1;
    }
    else
    {
        need_1 = 0U;
    }
    uint _S598 = d_4->raw_0;
    uint has_0 = (__ballot_sync(0xffffffffu, (((need_1 >> 0U) & 1U) != 0U)));
    uint p_6 = _S598 + ((U32_countbits((has_0 & (d_4->below_0)))) << 0U);
    uint _S599 = (U32_countbits((has_0))) << 0U;
    uint has_1 = (__ballot_sync(0xffffffffu, (((need_1 >> 1U) & 1U) != 0U)));
    uint p_7 = p_6 + ((U32_countbits((has_1 & (d_4->below_0)))) << 1U);
    uint all_0 = _S599 + ((U32_countbits((has_1))) << 1U);
    uint has_2 = (__ballot_sync(0xffffffffu, (((need_1 >> 2U) & 1U) != 0U)));
    uint p_8 = p_7 + ((U32_countbits((has_2 & (d_4->below_0)))) << 2U);
    uint all_1 = all_0 + ((U32_countbits((has_2))) << 2U);
    uint open_0 = _S597;
    uint p_9 = p_8;
    uint _S600 = w_0;
    uint all_2 = all_1;
    for(;;)
    {
        if(open_0 != 0U)
        {
        }
        else
        {
            break;
        }
        uint who_3 = (U32_firstbitlow((open_0)));
        uint used_0;
        uint p_10;
        if((d_4->lane_0) == who_3)
        {
            uint n_3 = (U32_firstbitlow(((raw_window_0(p_9)) | 16777216U)));
            if(n_3 < 24U)
            {
                used_0 = n_3 + 1U;
            }
            else
            {
                used_0 = n_3;
            }
            uint _S601 = 1U << n_3;
            uint _S602 = _S600 + ((_S601 | ((raw_window_0(p_9 + used_0)) & (_S601 - 1U))) - 1U);
            uint used_1 = used_0 + n_3;
            uint p_11 = p_9 + used_1;
            used_0 = used_1;
            p_10 = p_11;
            _S600 = _S602;
        }
        else
        {
            used_0 = 0U;
            p_10 = p_9;
        }
        uint length_3 = (__shfl_sync(0xffffffffu, (used_0), (who_3)));
        if((d_4->lane_0) > who_3)
        {
            p_9 = p_10 + length_3;
        }
        else
        {
            p_9 = p_10;
        }
        uint all_3 = all_2 + length_3;
        open_0 = open_0 & (open_0 - 1U);
        all_2 = all_3;
    }
    d_4->raw_0 = d_4->raw_0 + all_2;
    if(need_1 != 0U)
    {
        need_1 = (_S600 << shift_1) | ((raw_window_0(p_9)) & ((1U << shift_1) - 1U));
    }
    else
    {
        need_1 = _S600;
    }
    return need_1;
}

static __device__ uint read_half_0(bit_stream_0 * d_5, uint v_19, bool on_7, uint * trellis_0, uint * context_3)
{
    uint _S603;
    if(on_7)
    {
        _S603 = (U32_min((v_19), (16777215U)));
    }
    else
    {
        _S603 = 0U;
    }
    uint row_5 = context_of_0(_S603);
    uint _S604 = (*trellis_0) & 1U;
    bool after_1;
    bool here_0 = read_flags_0(d_5, _S603, on_7, &after_1);
    uint _S605 = row_5 | (_S604 << int(6));
    *context_3 = _S605;
    int _S606;
    if(after_1)
    {
        _S606 = int(128);
    }
    else
    {
        _S606 = int(0);
    }
    uint got_0 = read_symbols_0(d_5, _S605 | uint(_S606), here_0, false);
    uint _S607 = finish_0(d_5, got_0, raw_bits_0(row_5), here_0);
    uint _S608 = (U32_min((_S607), (16384U)));
    uint _S609 = (*trellis_0) >> int(1);
    if(_S604 != 0U)
    {
        _S606 = int(18);
    }
    else
    {
        _S606 = int(0);
    }
    uint _S610 = _S609 ^ uint(_S606);
    if((_S608 & 1U) != 0U)
    {
        _S606 = int(4);
    }
    else
    {
        _S606 = int(0);
    }
    *trellis_0 = _S610 ^ uint(_S606);
    if(_S608 != 0U)
    {
        _S603 = 2U * _S608 - _S604;
    }
    else
    {
        _S603 = 0U;
    }
    return _S603;
}

static __device__ uint low_band_raw_bits_0(uint context_4)
{
    return ((U32_max((context_4), (40U))) - 37U) >> int(2);
}

static __device__ uint read_half_1(bit_stream_0 * d_6, uint v_20, bool on_8, uint * trellis_1, uint * context_5)
{
    uint _S611;
    if(on_8)
    {
        _S611 = (U32_min((v_20), (16777215U)));
    }
    else
    {
        _S611 = 0U;
    }
    uint row_6 = context_of_0(_S611);
    bool after_2;
    bool here_1 = read_flags_0(d_6, _S611, on_8, &after_2);
    *context_5 = row_6 | 0U;
    uint got_1 = read_symbols_0(d_6, 256U + row_6, here_1, true);
    uint _S612 = finish_0(d_6, got_1, low_band_raw_bits_0(row_6), here_1);
    return (U32_min((_S612), (268435456U)));
}

struct cloud_line_0
{
    uint first_7;
    int side_0;
    int fraction_0;
    int blocks_0;
    int sides_0;
    int blockStep_0;
    int sideStep_0;
    int length_4;
    int shift_2;
    int height_0;
    int change_4;
};

static __device__ cloud_line_0 cloud_line_x24init_0(uint tile_6, bool down_0, int line_0, int shift_3)
{
    int _S613 = __ldg(&(&(globalParams_0->tiles_0)[tile_6])->paddedRows_0);
    int rows_6 = _S613 / int(64);
    int _S614 = __ldg(&(&(globalParams_0->tiles_0)[tile_6])->paddedCols_0);
    int cols_5 = _S614 / int(64);
    cloud_line_0 _S615;
    uint _S616 = __ldg(&(&(globalParams_0->tiles_0)[tile_6])->cloudHeight_0);
    (&_S615)->first_7 = _S616;
    int _S617;
    if(down_0)
    {
        _S617 = rows_6;
    }
    else
    {
        _S617 = cols_5;
    }
    (&_S615)->blocks_0 = _S617;
    if(down_0)
    {
        _S617 = cols_5;
    }
    else
    {
        _S617 = rows_6;
    }
    (&_S615)->sides_0 = _S617;
    if(down_0)
    {
        _S617 = cols_5;
    }
    else
    {
        _S617 = int(1);
    }
    (&_S615)->blockStep_0 = _S617;
    if(down_0)
    {
        _S617 = int(1);
    }
    else
    {
        _S617 = cols_5;
    }
    (&_S615)->sideStep_0 = _S617;
    (&_S615)->length_4 = int(64) * (&_S615)->blocks_0;
    int at_8 = clamp_1(int(2) * line_0 - int(63), int(0), int(128) * ((&_S615)->sides_0 - int(1)));
    int _S618 = (I32_min((at_8 >> int(7)), ((I32_max(((&_S615)->sides_0 - int(2)), (int(0)))))));
    (&_S615)->side_0 = _S618;
    (&_S615)->fraction_0 = at_8 - int(128) * _S618;
    (&_S615)->shift_2 = shift_3;
    (&_S615)->change_4 = int(0);
    (&_S615)->height_0 = int(0);
    return _S615;
}

static __device__ int cloud_line_height_of_0(cloud_line_0 * this_17, int block_0)
{
    int _S619 = this_17->sideStep_0;
    uint at_9 = this_17->first_7 + uint(block_0 * this_17->blockStep_0) + uint(this_17->side_0 * this_17->sideStep_0);
    int _S620 = this_17->fraction_0;
    int _S621 = int(128) - this_17->fraction_0;
    uchar _S622 = __ldg((&(globalParams_0->maps_0)[at_9]));
    int v_21 = _S621 * int(_S622);
    int _S623;
    if((this_17->sides_0) > int(1))
    {
        uchar _S624 = __ldg((&(globalParams_0->maps_0)[at_9 + uint(_S619)]));
        _S623 = v_21 + _S620 * int(_S624);
    }
    else
    {
        _S623 = v_21;
    }
    return _S623;
}

__device__ static const FixedArray<int, 12>  fading_0 = { {
    int(0), int(645), int(2427), int(5120), int(8495), int(12326), int(16384), int(20442), int(24273), int(27648), int(30341), int(32123)
} };
static __device__ int cloud_line_at_0(cloud_line_0 * this_18, int p_12)
{
    int last_1 = this_18->height_0;
    int v_22;
    if((p_12 & int(31)) == int(31))
    {
        int q_4 = int(2) * p_12 - int(63);
        int most_0 = int(128) * (this_18->blocks_0 - int(1));
        int block_1 = clamp_1(q_4 >> int(7), int(0), (I32_max((this_18->blocks_0 - int(2)), (int(0)))));
        cloud_line_0 _S625 = *this_18;
        int _S626 = cloud_line_height_of_0(&_S625, block_1);
        if((this_18->blocks_0) > int(1))
        {
            int _S627 = block_1 + int(1);
            cloud_line_0 _S628 = *this_18;
            int _S629 = cloud_line_height_of_0(&_S628, _S627);
            v_22 = _S629;
        }
        else
        {
            v_22 = int(0);
        }
        int f_2 = clamp_1(q_4, int(0), most_0) - int(128) * block_1;
        this_18->height_0 = (int(128) - f_2) * _S626 + f_2 * v_22;
        bool _S630;
        if(q_4 > int(0))
        {
            _S630 = q_4 < most_0;
        }
        else
        {
            _S630 = false;
        }
        if(_S630)
        {
            v_22 = int(2) * (v_22 - _S626);
        }
        else
        {
            v_22 = int(0);
        }
        this_18->change_4 = v_22;
    }
    else
    {
        this_18->height_0 = this_18->height_0 - this_18->change_4;
    }
    if(p_12 == (this_18->length_4 - int(1)))
    {
        v_22 = int(2) * this_18->height_0;
    }
    else
    {
        v_22 = this_18->height_0 + last_1;
    }
    int v_23 = v_22 >> int(3);
    int _S631 = (I32_min((p_12), (this_18->length_4 - int(1) - p_12)));
    if(_S631 < int(12))
    {
        v_22 = (fading_0[_S631] * v_23 + int(16384)) >> int(15);
    }
    else
    {
        v_22 = v_23;
    }
    int w_1 = int(2) * ((v_22 * this_18->shift_2 + int(16384)) >> int(15));
    int w2_0 = (w_1 * w_1 + int(16384)) >> int(15);
    return w2_0 - w_1 - ((w2_0 * w_1 + int(16384)) >> int(15)) + ((w2_0 * w2_0 + int(16384)) >> int(15));
}

static __device__ void shift_row_0(uint tile_7, uint first_8, int row_7, int shift_4, int count_3)
{
    int _S632;
    int4  done_0;
    int4  done_1;
    int4  done_2;
    int _S633 = __ldg(&(&(globalParams_0->tiles_0)[tile_7])->paddedCols_0);
    cloud_line_0 line_1 = cloud_line_x24init_0(tile_7, false, row_7, shift_4);
    cloud_passes_0 passes_1 = cloud_passes_x24init_0(count_3, _S633);
    int4  _S634 = make_int4 (int(0));
    int t_2 = _S633;
    int4  done_3 = _S634;
    for(;;)
    {
        if(t_2 > (- count_3))
        {
        }
        else
        {
            break;
        }
        FixedArray<int4 , 4>  v_24;
        bool _S635 = t_2 > int(0);
        int4  _S636;
        if(_S635)
        {
            _S636 = *(&(globalParams_0->samples4_0)[first_8 / 4U + uint((t_2 - int(16)) / int(4))]);
        }
        else
        {
            _S636 = _S634;
        }
        v_24[int(0)] = _S636;
        int4  _S637;
        if(_S635)
        {
            _S637 = *(&(globalParams_0->samples4_0)[first_8 / 4U + uint((t_2 - int(16)) / int(4)) + 1U]);
        }
        else
        {
            _S637 = _S634;
        }
        v_24[int(1)] = _S637;
        int4  _S638;
        if(_S635)
        {
            _S638 = *(&(globalParams_0->samples4_0)[first_8 / 4U + uint((t_2 - int(16)) / int(4)) + 2U]);
        }
        else
        {
            _S638 = _S634;
        }
        v_24[int(2)] = _S638;
        int4  _S639;
        if(_S635)
        {
            _S639 = *(&(globalParams_0->samples4_0)[first_8 / 4U + uint((t_2 - int(16)) / int(4)) + 3U]);
        }
        else
        {
            _S639 = _S634;
        }
        v_24[int(3)] = _S639;
        int e_121 = int(3);
        int4  done_4 = done_3;
        for(;;)
        {
            if(e_121 >= int(0))
            {
            }
            else
            {
                break;
            }
            int4  _S640;
            if(e_121 == int(3))
            {
                _S640 = v_24[int(3)];
            }
            else
            {
                if(e_121 == int(2))
                {
                    _S640 = v_24[int(2)];
                }
                else
                {
                    if(e_121 == int(1))
                    {
                        _S640 = v_24[int(1)];
                    }
                    else
                    {
                        _S640 = v_24[int(0)];
                    }
                }
            }
            for(;;)
            {
                for(;;)
                {
                    for(;;)
                    {
                        int _S641 = t_2 - int(4) * (int(3) - e_121);
                        _S632 = _S641;
                        int to_0 = _S641 + count_3 - int(1);
                        int4  _S642 = _S640;
                        bool _S643;
                        if(_S641 > int(0))
                        {
                            _S643 = _S641 < _S633;
                        }
                        else
                        {
                            _S643 = false;
                        }
                        int _S644;
                        if(_S643)
                        {
                            int _S645 = cloud_line_at_0(&line_1, _S641);
                            _S644 = _S645;
                        }
                        else
                        {
                            _S644 = int(0);
                        }
                        int r_9 = cloud_passes_next_0(&passes_1, _S641, _S642.w, _S644);
                        bool _S646;
                        if(to_0 < int(0))
                        {
                            _S646 = true;
                        }
                        else
                        {
                            _S646 = to_0 >= _S633;
                        }
                        if(_S646)
                        {
                            done_0 = done_4;
                            break;
                        }
                        int4  _S647 = done_4;
                        int4  done_5 = make_int4 (r_9, int3 {_S647.x, _S647.y, _S647.z}.x, int3 {_S647.x, _S647.y, _S647.z}.y, int3 {_S647.x, _S647.y, _S647.z}.z);
                        if((to_0 & int(3)) == int(0))
                        {
                            *(&(globalParams_0->samples4_0)[first_8 / 4U + uint(to_0 / int(4))]) = done_5;
                        }
                        done_0 = done_5;
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        int p_13 = _S632 - int(1);
                        int to_1 = p_13 + count_3 - int(1);
                        int4  _S648 = _S640;
                        bool _S649;
                        if(p_13 > int(0))
                        {
                            _S649 = p_13 < _S633;
                        }
                        else
                        {
                            _S649 = false;
                        }
                        int _S650;
                        if(_S649)
                        {
                            int _S651 = cloud_line_at_0(&line_1, p_13);
                            _S650 = _S651;
                        }
                        else
                        {
                            _S650 = int(0);
                        }
                        int r_10 = cloud_passes_next_0(&passes_1, p_13, _S648.z, _S650);
                        bool _S652;
                        if(to_1 < int(0))
                        {
                            _S652 = true;
                        }
                        else
                        {
                            _S652 = to_1 >= _S633;
                        }
                        if(_S652)
                        {
                            done_1 = done_0;
                            break;
                        }
                        int4  _S653 = done_0;
                        int4  done_6 = make_int4 (r_10, int3 {_S653.x, _S653.y, _S653.z}.x, int3 {_S653.x, _S653.y, _S653.z}.y, int3 {_S653.x, _S653.y, _S653.z}.z);
                        if((to_1 & int(3)) == int(0))
                        {
                            *(&(globalParams_0->samples4_0)[first_8 / 4U + uint(to_1 / int(4))]) = done_6;
                        }
                        done_1 = done_6;
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        int p_14 = _S632 - int(2);
                        int to_2 = p_14 + count_3 - int(1);
                        int4  _S654 = _S640;
                        bool _S655;
                        if(p_14 > int(0))
                        {
                            _S655 = p_14 < _S633;
                        }
                        else
                        {
                            _S655 = false;
                        }
                        int _S656;
                        if(_S655)
                        {
                            int _S657 = cloud_line_at_0(&line_1, p_14);
                            _S656 = _S657;
                        }
                        else
                        {
                            _S656 = int(0);
                        }
                        int r_11 = cloud_passes_next_0(&passes_1, p_14, _S654.y, _S656);
                        bool _S658;
                        if(to_2 < int(0))
                        {
                            _S658 = true;
                        }
                        else
                        {
                            _S658 = to_2 >= _S633;
                        }
                        if(_S658)
                        {
                            done_2 = done_1;
                            break;
                        }
                        int4  _S659 = done_1;
                        int4  done_7 = make_int4 (r_11, int3 {_S659.x, _S659.y, _S659.z}.x, int3 {_S659.x, _S659.y, _S659.z}.y, int3 {_S659.x, _S659.y, _S659.z}.z);
                        if((to_2 & int(3)) == int(0))
                        {
                            *(&(globalParams_0->samples4_0)[first_8 / 4U + uint(to_2 / int(4))]) = done_7;
                        }
                        done_2 = done_7;
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        int p_15 = _S632 - int(3);
                        int to_3 = p_15 + count_3 - int(1);
                        int4  _S660 = _S640;
                        bool _S661;
                        if(p_15 > int(0))
                        {
                            _S661 = p_15 < _S633;
                        }
                        else
                        {
                            _S661 = false;
                        }
                        int _S662;
                        if(_S661)
                        {
                            int _S663 = cloud_line_at_0(&line_1, p_15);
                            _S662 = _S663;
                        }
                        else
                        {
                            _S662 = int(0);
                        }
                        int r_12 = cloud_passes_next_0(&passes_1, p_15, _S660.x, _S662);
                        bool _S664;
                        if(to_3 < int(0))
                        {
                            _S664 = true;
                        }
                        else
                        {
                            _S664 = to_3 >= _S633;
                        }
                        if(_S664)
                        {
                            done_4 = done_2;
                            break;
                        }
                        int4  _S665 = done_2;
                        int4  done_8 = make_int4 (r_12, int3 {_S665.x, _S665.y, _S665.z}.x, int3 {_S665.x, _S665.y, _S665.z}.y, int3 {_S665.x, _S665.y, _S665.z}.z);
                        if((to_3 & int(3)) == int(0))
                        {
                            *(&(globalParams_0->samples4_0)[first_8 / 4U + uint(to_3 / int(4))]) = done_8;
                        }
                        done_4 = done_8;
                        break;
                    }
                    break;
                }
                break;
            }
            e_121 = e_121 - int(1);
        }
        t_2 = t_2 - int(16);
        done_3 = done_4;
    }
    return;
}

static __device__ void shift_row_1(uint tile_8, uint first_9, int row_8, int shift_5, int count_4)
{
    int _S666;
    int4  done_9;
    int4  done_10;
    int4  done_11;
    int _S667 = __ldg(&(&(globalParams_0->tiles_0)[tile_8])->paddedCols_0);
    cloud_line_0 line_2 = cloud_line_x24init_0(tile_8, false, row_8, shift_5);
    cloud_passes_1 passes_2 = cloud_passes_x24init_1(count_4, _S667);
    int4  _S668 = make_int4 (int(0));
    int t_3 = _S667;
    int4  done_12 = _S668;
    for(;;)
    {
        if(t_3 > (- count_4))
        {
        }
        else
        {
            break;
        }
        FixedArray<int4 , 4>  v_25;
        bool _S669 = t_3 > int(0);
        int4  _S670;
        if(_S669)
        {
            _S670 = *(&(globalParams_0->samples4_0)[first_9 / 4U + uint((t_3 - int(16)) / int(4))]);
        }
        else
        {
            _S670 = _S668;
        }
        v_25[int(0)] = _S670;
        int4  _S671;
        if(_S669)
        {
            _S671 = *(&(globalParams_0->samples4_0)[first_9 / 4U + uint((t_3 - int(16)) / int(4)) + 1U]);
        }
        else
        {
            _S671 = _S668;
        }
        v_25[int(1)] = _S671;
        int4  _S672;
        if(_S669)
        {
            _S672 = *(&(globalParams_0->samples4_0)[first_9 / 4U + uint((t_3 - int(16)) / int(4)) + 2U]);
        }
        else
        {
            _S672 = _S668;
        }
        v_25[int(2)] = _S672;
        int4  _S673;
        if(_S669)
        {
            _S673 = *(&(globalParams_0->samples4_0)[first_9 / 4U + uint((t_3 - int(16)) / int(4)) + 3U]);
        }
        else
        {
            _S673 = _S668;
        }
        v_25[int(3)] = _S673;
        int e_122 = int(3);
        int4  done_13 = done_12;
        for(;;)
        {
            if(e_122 >= int(0))
            {
            }
            else
            {
                break;
            }
            int4  _S674;
            if(e_122 == int(3))
            {
                _S674 = v_25[int(3)];
            }
            else
            {
                if(e_122 == int(2))
                {
                    _S674 = v_25[int(2)];
                }
                else
                {
                    if(e_122 == int(1))
                    {
                        _S674 = v_25[int(1)];
                    }
                    else
                    {
                        _S674 = v_25[int(0)];
                    }
                }
            }
            for(;;)
            {
                for(;;)
                {
                    for(;;)
                    {
                        int _S675 = t_3 - int(4) * (int(3) - e_122);
                        _S666 = _S675;
                        int to_4 = _S675 + count_4 - int(1);
                        int4  _S676 = _S674;
                        bool _S677;
                        if(_S675 > int(0))
                        {
                            _S677 = _S675 < _S667;
                        }
                        else
                        {
                            _S677 = false;
                        }
                        int _S678;
                        if(_S677)
                        {
                            int _S679 = cloud_line_at_0(&line_2, _S675);
                            _S678 = _S679;
                        }
                        else
                        {
                            _S678 = int(0);
                        }
                        int r_13 = cloud_passes_next_1(&passes_2, _S675, _S676.w, _S678);
                        bool _S680;
                        if(to_4 < int(0))
                        {
                            _S680 = true;
                        }
                        else
                        {
                            _S680 = to_4 >= _S667;
                        }
                        if(_S680)
                        {
                            done_9 = done_13;
                            break;
                        }
                        int4  _S681 = done_13;
                        int4  done_14 = make_int4 (r_13, int3 {_S681.x, _S681.y, _S681.z}.x, int3 {_S681.x, _S681.y, _S681.z}.y, int3 {_S681.x, _S681.y, _S681.z}.z);
                        if((to_4 & int(3)) == int(0))
                        {
                            *(&(globalParams_0->samples4_0)[first_9 / 4U + uint(to_4 / int(4))]) = done_14;
                        }
                        done_9 = done_14;
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        int p_16 = _S666 - int(1);
                        int to_5 = p_16 + count_4 - int(1);
                        int4  _S682 = _S674;
                        bool _S683;
                        if(p_16 > int(0))
                        {
                            _S683 = p_16 < _S667;
                        }
                        else
                        {
                            _S683 = false;
                        }
                        int _S684;
                        if(_S683)
                        {
                            int _S685 = cloud_line_at_0(&line_2, p_16);
                            _S684 = _S685;
                        }
                        else
                        {
                            _S684 = int(0);
                        }
                        int r_14 = cloud_passes_next_1(&passes_2, p_16, _S682.z, _S684);
                        bool _S686;
                        if(to_5 < int(0))
                        {
                            _S686 = true;
                        }
                        else
                        {
                            _S686 = to_5 >= _S667;
                        }
                        if(_S686)
                        {
                            done_10 = done_9;
                            break;
                        }
                        int4  _S687 = done_9;
                        int4  done_15 = make_int4 (r_14, int3 {_S687.x, _S687.y, _S687.z}.x, int3 {_S687.x, _S687.y, _S687.z}.y, int3 {_S687.x, _S687.y, _S687.z}.z);
                        if((to_5 & int(3)) == int(0))
                        {
                            *(&(globalParams_0->samples4_0)[first_9 / 4U + uint(to_5 / int(4))]) = done_15;
                        }
                        done_10 = done_15;
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        int p_17 = _S666 - int(2);
                        int to_6 = p_17 + count_4 - int(1);
                        int4  _S688 = _S674;
                        bool _S689;
                        if(p_17 > int(0))
                        {
                            _S689 = p_17 < _S667;
                        }
                        else
                        {
                            _S689 = false;
                        }
                        int _S690;
                        if(_S689)
                        {
                            int _S691 = cloud_line_at_0(&line_2, p_17);
                            _S690 = _S691;
                        }
                        else
                        {
                            _S690 = int(0);
                        }
                        int r_15 = cloud_passes_next_1(&passes_2, p_17, _S688.y, _S690);
                        bool _S692;
                        if(to_6 < int(0))
                        {
                            _S692 = true;
                        }
                        else
                        {
                            _S692 = to_6 >= _S667;
                        }
                        if(_S692)
                        {
                            done_11 = done_10;
                            break;
                        }
                        int4  _S693 = done_10;
                        int4  done_16 = make_int4 (r_15, int3 {_S693.x, _S693.y, _S693.z}.x, int3 {_S693.x, _S693.y, _S693.z}.y, int3 {_S693.x, _S693.y, _S693.z}.z);
                        if((to_6 & int(3)) == int(0))
                        {
                            *(&(globalParams_0->samples4_0)[first_9 / 4U + uint(to_6 / int(4))]) = done_16;
                        }
                        done_11 = done_16;
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        int p_18 = _S666 - int(3);
                        int to_7 = p_18 + count_4 - int(1);
                        int4  _S694 = _S674;
                        bool _S695;
                        if(p_18 > int(0))
                        {
                            _S695 = p_18 < _S667;
                        }
                        else
                        {
                            _S695 = false;
                        }
                        int _S696;
                        if(_S695)
                        {
                            int _S697 = cloud_line_at_0(&line_2, p_18);
                            _S696 = _S697;
                        }
                        else
                        {
                            _S696 = int(0);
                        }
                        int r_16 = cloud_passes_next_1(&passes_2, p_18, _S694.x, _S696);
                        bool _S698;
                        if(to_7 < int(0))
                        {
                            _S698 = true;
                        }
                        else
                        {
                            _S698 = to_7 >= _S667;
                        }
                        if(_S698)
                        {
                            done_13 = done_11;
                            break;
                        }
                        int4  _S699 = done_11;
                        int4  done_17 = make_int4 (r_16, int3 {_S699.x, _S699.y, _S699.z}.x, int3 {_S699.x, _S699.y, _S699.z}.y, int3 {_S699.x, _S699.y, _S699.z}.z);
                        if((to_7 & int(3)) == int(0))
                        {
                            *(&(globalParams_0->samples4_0)[first_9 / 4U + uint(to_7 / int(4))]) = done_17;
                        }
                        done_13 = done_17;
                        break;
                    }
                    break;
                }
                break;
            }
            e_122 = e_122 - int(1);
        }
        t_3 = t_3 - int(16);
        done_12 = done_13;
    }
    return;
}

static __device__ void shift_column_0(uint tile_9, uint first_10, int stride_2, int column_3, int shift_6, int count_5)
{
    int _S700 = __ldg(&(&(globalParams_0->tiles_0)[tile_9])->paddedRows_0);
    cloud_line_0 line_3 = cloud_line_x24init_0(tile_9, true, column_3, shift_6);
    cloud_passes_0 passes_3 = cloud_passes_x24init_0(count_5, _S700);
    int t_4 = _S700;
    for(;;)
    {
        if(t_4 > (- count_5))
        {
        }
        else
        {
            break;
        }
        FixedArray<int, 8>  v_26;
        bool _S701 = t_4 > int(0);
        int _S702;
        if(_S701)
        {
            _S702 = *(&(globalParams_0->samples_0)[first_10 + uint((t_4 - int(1)) * stride_2)]);
        }
        else
        {
            _S702 = int(0);
        }
        v_26[int(0)] = _S702;
        int _S703 = t_4 - int(1);
        bool _S704 = _S703 > int(0);
        int _S705;
        if(_S704)
        {
            _S705 = *(&(globalParams_0->samples_0)[first_10 + uint((_S703 - int(1)) * stride_2)]);
        }
        else
        {
            _S705 = int(0);
        }
        v_26[int(1)] = _S705;
        int _S706 = t_4 - int(2);
        bool _S707 = _S706 > int(0);
        int _S708;
        if(_S707)
        {
            _S708 = *(&(globalParams_0->samples_0)[first_10 + uint((_S706 - int(1)) * stride_2)]);
        }
        else
        {
            _S708 = int(0);
        }
        v_26[int(2)] = _S708;
        int _S709 = t_4 - int(3);
        bool _S710 = _S709 > int(0);
        int _S711;
        if(_S710)
        {
            _S711 = *(&(globalParams_0->samples_0)[first_10 + uint((_S709 - int(1)) * stride_2)]);
        }
        else
        {
            _S711 = int(0);
        }
        v_26[int(3)] = _S711;
        int _S712 = t_4 - int(4);
        bool _S713 = _S712 > int(0);
        int _S714;
        if(_S713)
        {
            _S714 = *(&(globalParams_0->samples_0)[first_10 + uint((_S712 - int(1)) * stride_2)]);
        }
        else
        {
            _S714 = int(0);
        }
        v_26[int(4)] = _S714;
        int _S715 = t_4 - int(5);
        bool _S716 = _S715 > int(0);
        int _S717;
        if(_S716)
        {
            _S717 = *(&(globalParams_0->samples_0)[first_10 + uint((_S715 - int(1)) * stride_2)]);
        }
        else
        {
            _S717 = int(0);
        }
        v_26[int(5)] = _S717;
        int _S718 = t_4 - int(6);
        bool _S719 = _S718 > int(0);
        int _S720;
        if(_S719)
        {
            _S720 = *(&(globalParams_0->samples_0)[first_10 + uint((_S718 - int(1)) * stride_2)]);
        }
        else
        {
            _S720 = int(0);
        }
        v_26[int(6)] = _S720;
        int _S721 = t_4 - int(7);
        bool _S722 = _S721 > int(0);
        int _S723;
        if(_S722)
        {
            _S723 = *(&(globalParams_0->samples_0)[first_10 + uint((_S721 - int(1)) * stride_2)]);
        }
        else
        {
            _S723 = int(0);
        }
        v_26[int(7)] = _S723;
        int to_8 = t_4 + count_5 - int(1);
        int _S724 = v_26[int(0)];
        bool _S725;
        if(_S701)
        {
            _S725 = t_4 < _S700;
        }
        else
        {
            _S725 = false;
        }
        int _S726;
        if(_S725)
        {
            int _S727 = cloud_line_at_0(&line_3, t_4);
            _S726 = _S727;
        }
        else
        {
            _S726 = int(0);
        }
        int r_17 = cloud_passes_next_0(&passes_3, t_4, _S724, _S726);
        bool _S728;
        if(to_8 >= int(0))
        {
            _S728 = to_8 < _S700;
        }
        else
        {
            _S728 = false;
        }
        if(_S728)
        {
            *(&(globalParams_0->samples_0)[first_10 + uint(to_8 * stride_2)]) = r_17;
        }
        int to_9 = _S703 + count_5 - int(1);
        int _S729 = v_26[int(1)];
        bool _S730;
        if(_S704)
        {
            _S730 = _S703 < _S700;
        }
        else
        {
            _S730 = false;
        }
        int _S731;
        if(_S730)
        {
            int _S732 = cloud_line_at_0(&line_3, _S703);
            _S731 = _S732;
        }
        else
        {
            _S731 = int(0);
        }
        int r_18 = cloud_passes_next_0(&passes_3, _S703, _S729, _S731);
        bool _S733;
        if(to_9 >= int(0))
        {
            _S733 = to_9 < _S700;
        }
        else
        {
            _S733 = false;
        }
        if(_S733)
        {
            *(&(globalParams_0->samples_0)[first_10 + uint(to_9 * stride_2)]) = r_18;
        }
        int to_10 = _S706 + count_5 - int(1);
        int _S734 = v_26[int(2)];
        bool _S735;
        if(_S707)
        {
            _S735 = _S706 < _S700;
        }
        else
        {
            _S735 = false;
        }
        int _S736;
        if(_S735)
        {
            int _S737 = cloud_line_at_0(&line_3, _S706);
            _S736 = _S737;
        }
        else
        {
            _S736 = int(0);
        }
        int r_19 = cloud_passes_next_0(&passes_3, _S706, _S734, _S736);
        bool _S738;
        if(to_10 >= int(0))
        {
            _S738 = to_10 < _S700;
        }
        else
        {
            _S738 = false;
        }
        if(_S738)
        {
            *(&(globalParams_0->samples_0)[first_10 + uint(to_10 * stride_2)]) = r_19;
        }
        int to_11 = _S709 + count_5 - int(1);
        int _S739 = v_26[int(3)];
        bool _S740;
        if(_S710)
        {
            _S740 = _S709 < _S700;
        }
        else
        {
            _S740 = false;
        }
        int _S741;
        if(_S740)
        {
            int _S742 = cloud_line_at_0(&line_3, _S709);
            _S741 = _S742;
        }
        else
        {
            _S741 = int(0);
        }
        int r_20 = cloud_passes_next_0(&passes_3, _S709, _S739, _S741);
        bool _S743;
        if(to_11 >= int(0))
        {
            _S743 = to_11 < _S700;
        }
        else
        {
            _S743 = false;
        }
        if(_S743)
        {
            *(&(globalParams_0->samples_0)[first_10 + uint(to_11 * stride_2)]) = r_20;
        }
        int to_12 = _S712 + count_5 - int(1);
        int _S744 = v_26[int(4)];
        bool _S745;
        if(_S713)
        {
            _S745 = _S712 < _S700;
        }
        else
        {
            _S745 = false;
        }
        int _S746;
        if(_S745)
        {
            int _S747 = cloud_line_at_0(&line_3, _S712);
            _S746 = _S747;
        }
        else
        {
            _S746 = int(0);
        }
        int r_21 = cloud_passes_next_0(&passes_3, _S712, _S744, _S746);
        bool _S748;
        if(to_12 >= int(0))
        {
            _S748 = to_12 < _S700;
        }
        else
        {
            _S748 = false;
        }
        if(_S748)
        {
            *(&(globalParams_0->samples_0)[first_10 + uint(to_12 * stride_2)]) = r_21;
        }
        int to_13 = _S715 + count_5 - int(1);
        int _S749 = v_26[int(5)];
        bool _S750;
        if(_S716)
        {
            _S750 = _S715 < _S700;
        }
        else
        {
            _S750 = false;
        }
        int _S751;
        if(_S750)
        {
            int _S752 = cloud_line_at_0(&line_3, _S715);
            _S751 = _S752;
        }
        else
        {
            _S751 = int(0);
        }
        int r_22 = cloud_passes_next_0(&passes_3, _S715, _S749, _S751);
        bool _S753;
        if(to_13 >= int(0))
        {
            _S753 = to_13 < _S700;
        }
        else
        {
            _S753 = false;
        }
        if(_S753)
        {
            *(&(globalParams_0->samples_0)[first_10 + uint(to_13 * stride_2)]) = r_22;
        }
        int to_14 = _S718 + count_5 - int(1);
        int _S754 = v_26[int(6)];
        bool _S755;
        if(_S719)
        {
            _S755 = _S718 < _S700;
        }
        else
        {
            _S755 = false;
        }
        int _S756;
        if(_S755)
        {
            int _S757 = cloud_line_at_0(&line_3, _S718);
            _S756 = _S757;
        }
        else
        {
            _S756 = int(0);
        }
        int r_23 = cloud_passes_next_0(&passes_3, _S718, _S754, _S756);
        bool _S758;
        if(to_14 >= int(0))
        {
            _S758 = to_14 < _S700;
        }
        else
        {
            _S758 = false;
        }
        if(_S758)
        {
            *(&(globalParams_0->samples_0)[first_10 + uint(to_14 * stride_2)]) = r_23;
        }
        int to_15 = _S721 + count_5 - int(1);
        int _S759 = v_26[int(7)];
        bool _S760;
        if(_S722)
        {
            _S760 = _S721 < _S700;
        }
        else
        {
            _S760 = false;
        }
        int _S761;
        if(_S760)
        {
            int _S762 = cloud_line_at_0(&line_3, _S721);
            _S761 = _S762;
        }
        else
        {
            _S761 = int(0);
        }
        int r_24 = cloud_passes_next_0(&passes_3, _S721, _S759, _S761);
        bool _S763;
        if(to_15 >= int(0))
        {
            _S763 = to_15 < _S700;
        }
        else
        {
            _S763 = false;
        }
        if(_S763)
        {
            *(&(globalParams_0->samples_0)[first_10 + uint(to_15 * stride_2)]) = r_24;
        }
        t_4 = t_4 - int(8);
    }
    return;
}

static __device__ void shift_column_1(uint tile_10, uint first_11, int stride_3, int column_4, int shift_7, int count_6)
{
    int _S764 = __ldg(&(&(globalParams_0->tiles_0)[tile_10])->paddedRows_0);
    cloud_line_0 line_4 = cloud_line_x24init_0(tile_10, true, column_4, shift_7);
    cloud_passes_1 passes_4 = cloud_passes_x24init_1(count_6, _S764);
    int t_5 = _S764;
    for(;;)
    {
        if(t_5 > (- count_6))
        {
        }
        else
        {
            break;
        }
        FixedArray<int, 8>  v_27;
        bool _S765 = t_5 > int(0);
        int _S766;
        if(_S765)
        {
            _S766 = *(&(globalParams_0->samples_0)[first_11 + uint((t_5 - int(1)) * stride_3)]);
        }
        else
        {
            _S766 = int(0);
        }
        v_27[int(0)] = _S766;
        int _S767 = t_5 - int(1);
        bool _S768 = _S767 > int(0);
        int _S769;
        if(_S768)
        {
            _S769 = *(&(globalParams_0->samples_0)[first_11 + uint((_S767 - int(1)) * stride_3)]);
        }
        else
        {
            _S769 = int(0);
        }
        v_27[int(1)] = _S769;
        int _S770 = t_5 - int(2);
        bool _S771 = _S770 > int(0);
        int _S772;
        if(_S771)
        {
            _S772 = *(&(globalParams_0->samples_0)[first_11 + uint((_S770 - int(1)) * stride_3)]);
        }
        else
        {
            _S772 = int(0);
        }
        v_27[int(2)] = _S772;
        int _S773 = t_5 - int(3);
        bool _S774 = _S773 > int(0);
        int _S775;
        if(_S774)
        {
            _S775 = *(&(globalParams_0->samples_0)[first_11 + uint((_S773 - int(1)) * stride_3)]);
        }
        else
        {
            _S775 = int(0);
        }
        v_27[int(3)] = _S775;
        int _S776 = t_5 - int(4);
        bool _S777 = _S776 > int(0);
        int _S778;
        if(_S777)
        {
            _S778 = *(&(globalParams_0->samples_0)[first_11 + uint((_S776 - int(1)) * stride_3)]);
        }
        else
        {
            _S778 = int(0);
        }
        v_27[int(4)] = _S778;
        int _S779 = t_5 - int(5);
        bool _S780 = _S779 > int(0);
        int _S781;
        if(_S780)
        {
            _S781 = *(&(globalParams_0->samples_0)[first_11 + uint((_S779 - int(1)) * stride_3)]);
        }
        else
        {
            _S781 = int(0);
        }
        v_27[int(5)] = _S781;
        int _S782 = t_5 - int(6);
        bool _S783 = _S782 > int(0);
        int _S784;
        if(_S783)
        {
            _S784 = *(&(globalParams_0->samples_0)[first_11 + uint((_S782 - int(1)) * stride_3)]);
        }
        else
        {
            _S784 = int(0);
        }
        v_27[int(6)] = _S784;
        int _S785 = t_5 - int(7);
        bool _S786 = _S785 > int(0);
        int _S787;
        if(_S786)
        {
            _S787 = *(&(globalParams_0->samples_0)[first_11 + uint((_S785 - int(1)) * stride_3)]);
        }
        else
        {
            _S787 = int(0);
        }
        v_27[int(7)] = _S787;
        int to_16 = t_5 + count_6 - int(1);
        int _S788 = v_27[int(0)];
        bool _S789;
        if(_S765)
        {
            _S789 = t_5 < _S764;
        }
        else
        {
            _S789 = false;
        }
        int _S790;
        if(_S789)
        {
            int _S791 = cloud_line_at_0(&line_4, t_5);
            _S790 = _S791;
        }
        else
        {
            _S790 = int(0);
        }
        int r_25 = cloud_passes_next_1(&passes_4, t_5, _S788, _S790);
        bool _S792;
        if(to_16 >= int(0))
        {
            _S792 = to_16 < _S764;
        }
        else
        {
            _S792 = false;
        }
        if(_S792)
        {
            *(&(globalParams_0->samples_0)[first_11 + uint(to_16 * stride_3)]) = r_25;
        }
        int to_17 = _S767 + count_6 - int(1);
        int _S793 = v_27[int(1)];
        bool _S794;
        if(_S768)
        {
            _S794 = _S767 < _S764;
        }
        else
        {
            _S794 = false;
        }
        int _S795;
        if(_S794)
        {
            int _S796 = cloud_line_at_0(&line_4, _S767);
            _S795 = _S796;
        }
        else
        {
            _S795 = int(0);
        }
        int r_26 = cloud_passes_next_1(&passes_4, _S767, _S793, _S795);
        bool _S797;
        if(to_17 >= int(0))
        {
            _S797 = to_17 < _S764;
        }
        else
        {
            _S797 = false;
        }
        if(_S797)
        {
            *(&(globalParams_0->samples_0)[first_11 + uint(to_17 * stride_3)]) = r_26;
        }
        int to_18 = _S770 + count_6 - int(1);
        int _S798 = v_27[int(2)];
        bool _S799;
        if(_S771)
        {
            _S799 = _S770 < _S764;
        }
        else
        {
            _S799 = false;
        }
        int _S800;
        if(_S799)
        {
            int _S801 = cloud_line_at_0(&line_4, _S770);
            _S800 = _S801;
        }
        else
        {
            _S800 = int(0);
        }
        int r_27 = cloud_passes_next_1(&passes_4, _S770, _S798, _S800);
        bool _S802;
        if(to_18 >= int(0))
        {
            _S802 = to_18 < _S764;
        }
        else
        {
            _S802 = false;
        }
        if(_S802)
        {
            *(&(globalParams_0->samples_0)[first_11 + uint(to_18 * stride_3)]) = r_27;
        }
        int to_19 = _S773 + count_6 - int(1);
        int _S803 = v_27[int(3)];
        bool _S804;
        if(_S774)
        {
            _S804 = _S773 < _S764;
        }
        else
        {
            _S804 = false;
        }
        int _S805;
        if(_S804)
        {
            int _S806 = cloud_line_at_0(&line_4, _S773);
            _S805 = _S806;
        }
        else
        {
            _S805 = int(0);
        }
        int r_28 = cloud_passes_next_1(&passes_4, _S773, _S803, _S805);
        bool _S807;
        if(to_19 >= int(0))
        {
            _S807 = to_19 < _S764;
        }
        else
        {
            _S807 = false;
        }
        if(_S807)
        {
            *(&(globalParams_0->samples_0)[first_11 + uint(to_19 * stride_3)]) = r_28;
        }
        int to_20 = _S776 + count_6 - int(1);
        int _S808 = v_27[int(4)];
        bool _S809;
        if(_S777)
        {
            _S809 = _S776 < _S764;
        }
        else
        {
            _S809 = false;
        }
        int _S810;
        if(_S809)
        {
            int _S811 = cloud_line_at_0(&line_4, _S776);
            _S810 = _S811;
        }
        else
        {
            _S810 = int(0);
        }
        int r_29 = cloud_passes_next_1(&passes_4, _S776, _S808, _S810);
        bool _S812;
        if(to_20 >= int(0))
        {
            _S812 = to_20 < _S764;
        }
        else
        {
            _S812 = false;
        }
        if(_S812)
        {
            *(&(globalParams_0->samples_0)[first_11 + uint(to_20 * stride_3)]) = r_29;
        }
        int to_21 = _S779 + count_6 - int(1);
        int _S813 = v_27[int(5)];
        bool _S814;
        if(_S780)
        {
            _S814 = _S779 < _S764;
        }
        else
        {
            _S814 = false;
        }
        int _S815;
        if(_S814)
        {
            int _S816 = cloud_line_at_0(&line_4, _S779);
            _S815 = _S816;
        }
        else
        {
            _S815 = int(0);
        }
        int r_30 = cloud_passes_next_1(&passes_4, _S779, _S813, _S815);
        bool _S817;
        if(to_21 >= int(0))
        {
            _S817 = to_21 < _S764;
        }
        else
        {
            _S817 = false;
        }
        if(_S817)
        {
            *(&(globalParams_0->samples_0)[first_11 + uint(to_21 * stride_3)]) = r_30;
        }
        int to_22 = _S782 + count_6 - int(1);
        int _S818 = v_27[int(6)];
        bool _S819;
        if(_S783)
        {
            _S819 = _S782 < _S764;
        }
        else
        {
            _S819 = false;
        }
        int _S820;
        if(_S819)
        {
            int _S821 = cloud_line_at_0(&line_4, _S782);
            _S820 = _S821;
        }
        else
        {
            _S820 = int(0);
        }
        int r_31 = cloud_passes_next_1(&passes_4, _S782, _S818, _S820);
        bool _S822;
        if(to_22 >= int(0))
        {
            _S822 = to_22 < _S764;
        }
        else
        {
            _S822 = false;
        }
        if(_S822)
        {
            *(&(globalParams_0->samples_0)[first_11 + uint(to_22 * stride_3)]) = r_31;
        }
        int to_23 = _S785 + count_6 - int(1);
        int _S823 = v_27[int(7)];
        bool _S824;
        if(_S786)
        {
            _S824 = _S785 < _S764;
        }
        else
        {
            _S824 = false;
        }
        int _S825;
        if(_S824)
        {
            int _S826 = cloud_line_at_0(&line_4, _S785);
            _S825 = _S826;
        }
        else
        {
            _S825 = int(0);
        }
        int r_32 = cloud_passes_next_1(&passes_4, _S785, _S823, _S825);
        bool _S827;
        if(to_23 >= int(0))
        {
            _S827 = to_23 < _S764;
        }
        else
        {
            _S827 = false;
        }
        if(_S827)
        {
            *(&(globalParams_0->samples_0)[first_11 + uint(to_23 * stride_3)]) = r_32;
        }
        t_5 = t_5 - int(8);
    }
    return;
}

static __device__ FixedArray<uint, 3>  slang_ldg_0(FixedArray<uint, 3>  * ptr_0)
{
    uint _S828 = __ldg(&(*ptr_0)[int(0)]);
    uint _S829 = __ldg(&(*ptr_0)[int(1)]);
    uint _S830 = __ldg(&(*ptr_0)[int(2)]);
    FixedArray<uint, 3>  _S831 = { {
        _S828, _S829, _S830
    } };
    return _S831;
}

static __device__ int rounded_0(int v_28, int n_4)
{
    int _S832;
    if(n_4 > int(0))
    {
        _S832 = (v_28 + (int(1) << (n_4 - int(1)))) >> n_4;
    }
    else
    {
        _S832 = v_28 << (- n_4);
    }
    return _S832;
}

static __device__ uint to_pixel_0(int v_29, int pixelShift_1, int minPixel_1, int maxPixel_1)
{
    return uint(clamp_1(rounded_0(v_29, pixelShift_1), minPixel_1, maxPixel_1));
}

static __device__ void store_pixel_0(uint tile_11, uint band_0, int y_13, int x_12, uint v_30)
{
    int _S833 = __ldg(&(&(globalParams_0->tiles_0)[tile_11])->repeat_0);
    int _S834 = __ldg(&(&(globalParams_0->tiles_0)[tile_11])->tensorCols_0);
    int _S835 = __ldg(&(&(globalParams_0->tiles_0)[tile_11])->top_0);
    int top_2 = _S835 + y_13 * _S833;
    int _S836 = __ldg(&(&(globalParams_0->tiles_0)[tile_11])->left_0);
    int left_7 = _S836 + x_12 * _S833;
    int _S837 = top_2 + _S833;
    int _S838 = __ldg(&(&(globalParams_0->tiles_0)[tile_11])->tensorRows_0);
    int _S839 = (I32_min((_S837), (_S838)));
    int _S840 = (I32_min((left_7 + _S833), (_S834)));
    int row_9 = (I32_max((top_2), (int(0))));
    for(;;)
    {
        if(row_9 < _S839)
        {
        }
        else
        {
            break;
        }
        int col_2 = (I32_max((left_7), (int(0))));
        for(;;)
        {
            if(col_2 < _S840)
            {
            }
            else
            {
                break;
            }
            uint _S841 = __ldg(&(&(globalParams_0->tiles_0)[tile_11])->plane_0[band_0]);
            *(&(globalParams_0->output_0)[_S841 + uint(row_9) * uint(_S834) + uint(col_2)]) = ushort(v_30);
            col_2 = col_2 + int(1);
        }
        row_9 = row_9 + int(1);
    }
    return;
}

static __device__ void mix_part_0(uint tile_12, uint first_12, uint i_10)
{
    int _S842 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->components_0);
    int _S843 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->bands_0);
    int _S844 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->rows_0);
    int _S845 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->cols_0);
    int _S846 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->paddedCols_0);
    int _S847 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->paddedRows_0);
    uint area_3 = uint(_S847 * _S846);
    uint _S848 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->depthStart_0[int(0)]);
    int _S849 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->pixelShift_0);
    int _S850 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->minPixel_0);
    int _S851 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->maxPixel_0);
    int _S852 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->aligned_0);
    bool _S853 = _S852 != int(0);
    uint _S854 = (U32_min((first_12 + 4096U), (area_3)));
    uint _S855 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->window_0);
    int window_1 = int(_S855);
    int _S856 = window_1 | int(1);
    int reducedCols_1 = _S845 + _S856 - int(1);
    uint _S857 = uint((_S844 + _S856 - int(1)) * reducedCols_1);
    FixedArray<int, 8>  mean_1;
    FixedArray<uint, 3>  _S858 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_12])->filtered_0);
    FixedArray<uint, 8>  from_3;
    uint n_5;
    if((((_S858[int(0)]) >> 0U) & 1U) != 0U)
    {
        uint _S859 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->coefs_0);
        n_5 = _S859;
    }
    else
    {
        n_5 = _S848;
    }
    from_3[0U] = n_5;
    int _S860 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mean_0[0U]);
    mean_1[0U] = _S860;
    FixedArray<uint, 3>  _S861 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_12])->filtered_0);
    if((((_S861[int(0)]) >> 1U) & 1U) != 0U)
    {
        uint _S862 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->coefs_0);
        n_5 = _S862;
    }
    else
    {
        n_5 = _S848;
    }
    from_3[1U] = area_3 + n_5;
    int _S863 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mean_0[1U]);
    mean_1[1U] = _S863;
    FixedArray<uint, 3>  _S864 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_12])->filtered_0);
    uint _S865 = 2U * area_3;
    if((((_S864[int(0)]) >> 2U) & 1U) != 0U)
    {
        uint _S866 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->coefs_0);
        n_5 = _S866;
    }
    else
    {
        n_5 = _S848;
    }
    from_3[2U] = _S865 + n_5;
    int _S867 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mean_0[2U]);
    mean_1[2U] = _S867;
    FixedArray<uint, 3>  _S868 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_12])->filtered_0);
    uint _S869 = 3U * area_3;
    if((((_S868[int(0)]) >> 3U) & 1U) != 0U)
    {
        uint _S870 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->coefs_0);
        n_5 = _S870;
    }
    else
    {
        n_5 = _S848;
    }
    from_3[3U] = _S869 + n_5;
    int _S871 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mean_0[3U]);
    mean_1[3U] = _S871;
    FixedArray<uint, 3>  _S872 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_12])->filtered_0);
    uint _S873 = 4U * area_3;
    if((((_S872[int(0)]) >> 4U) & 1U) != 0U)
    {
        uint _S874 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->coefs_0);
        n_5 = _S874;
    }
    else
    {
        n_5 = _S848;
    }
    from_3[4U] = _S873 + n_5;
    int _S875 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mean_0[4U]);
    mean_1[4U] = _S875;
    FixedArray<uint, 3>  _S876 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_12])->filtered_0);
    uint _S877 = 5U * area_3;
    if((((_S876[int(0)]) >> 5U) & 1U) != 0U)
    {
        uint _S878 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->coefs_0);
        n_5 = _S878;
    }
    else
    {
        n_5 = _S848;
    }
    from_3[5U] = _S877 + n_5;
    int _S879 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mean_0[5U]);
    mean_1[5U] = _S879;
    FixedArray<uint, 3>  _S880 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_12])->filtered_0);
    uint _S881 = 6U * area_3;
    if((((_S880[int(0)]) >> 6U) & 1U) != 0U)
    {
        uint _S882 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->coefs_0);
        n_5 = _S882;
    }
    else
    {
        n_5 = _S848;
    }
    from_3[6U] = _S881 + n_5;
    int _S883 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mean_0[6U]);
    mean_1[6U] = _S883;
    FixedArray<uint, 3>  _S884 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_12])->filtered_0);
    uint _S885 = 7U * area_3;
    if((((_S884[int(0)]) >> 7U) & 1U) != 0U)
    {
        uint _S886 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->coefs_0);
        n_5 = _S886;
    }
    else
    {
        n_5 = _S848;
    }
    from_3[7U] = _S885 + n_5;
    int _S887 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mean_0[7U]);
    mean_1[7U] = _S887;
    n_5 = first_12 + i_10;
    for(;;)
    {
        if(n_5 < _S854)
        {
        }
        else
        {
            break;
        }
        uint _S888 = uint(_S846);
        uint _S889 = n_5 / _S888;
        int y_14 = int(_S889);
        uint _S890 = n_5 % _S888;
        int x_13 = int(_S890);
        bool _S891;
        if(!_S853)
        {
            if(y_14 >= _S844)
            {
                _S891 = true;
            }
            else
            {
                _S891 = x_13 >= _S845;
            }
        }
        else
        {
            _S891 = false;
        }
        if(_S891)
        {
            n_5 = n_5 + 256U;
            continue;
        }
        FixedArray<int, 8>  component_0;
        FixedArray<int, 8>  mixed_5;
        uint _S892 = uint(_S842);
        int _S893;
        if(0U < _S892)
        {
            _S893 = *(&(globalParams_0->samples_0)[from_3[0U] + n_5]);
        }
        else
        {
            _S893 = int(0);
        }
        component_0[0U] = _S893;
        int _S894;
        if(1U < _S892)
        {
            _S894 = *(&(globalParams_0->samples_0)[from_3[1U] + n_5]);
        }
        else
        {
            _S894 = int(0);
        }
        component_0[1U] = _S894;
        int _S895;
        if(2U < _S892)
        {
            _S895 = *(&(globalParams_0->samples_0)[from_3[2U] + n_5]);
        }
        else
        {
            _S895 = int(0);
        }
        component_0[2U] = _S895;
        int _S896;
        if(3U < _S892)
        {
            _S896 = *(&(globalParams_0->samples_0)[from_3[3U] + n_5]);
        }
        else
        {
            _S896 = int(0);
        }
        component_0[3U] = _S896;
        int _S897;
        if(4U < _S892)
        {
            _S897 = *(&(globalParams_0->samples_0)[from_3[4U] + n_5]);
        }
        else
        {
            _S897 = int(0);
        }
        component_0[4U] = _S897;
        int _S898;
        if(5U < _S892)
        {
            _S898 = *(&(globalParams_0->samples_0)[from_3[5U] + n_5]);
        }
        else
        {
            _S898 = int(0);
        }
        component_0[5U] = _S898;
        int _S899;
        if(6U < _S892)
        {
            _S899 = *(&(globalParams_0->samples_0)[from_3[6U] + n_5]);
        }
        else
        {
            _S899 = int(0);
        }
        component_0[6U] = _S899;
        int _S900;
        if(7U < _S892)
        {
            _S900 = *(&(globalParams_0->samples_0)[from_3[7U] + n_5]);
        }
        else
        {
            _S900 = int(0);
        }
        component_0[7U] = _S900;
        uint _S901 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mix_0);
        int4  _S902 = __ldg((&(globalParams_0->matrices_0)[_S901]));
        int _S903 = pick_0(_S902, 0U);
        int _S904 = pick_0(_S902, 1U);
        int _S905 = pick_0(_S902, 2U);
        int _S906 = pick_0(_S902, 3U);
        int high_81 = _S903 * ((component_0[0U]) >> int(14)) + _S904 * ((component_0[1U]) >> int(14)) + _S905 * ((component_0[2U]) >> int(14)) + _S906 * ((component_0[3U]) >> int(14));
        int low_102 = int(8192) + _S903 * ((component_0[0U]) & int(16383)) + _S904 * ((component_0[1U]) & int(16383)) + _S905 * ((component_0[2U]) & int(16383)) + _S906 * ((component_0[3U]) & int(16383));
        uint _S907 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mix_0);
        int4  _S908 = __ldg((&(globalParams_0->matrices_0)[_S907 + 1U]));
        int _S909 = pick_0(_S908, 0U);
        int _S910 = pick_0(_S908, 1U);
        int _S911 = pick_0(_S908, 2U);
        int _S912 = pick_0(_S908, 3U);
        mixed_5[0U] = high_81 + _S909 * ((component_0[4U]) >> int(14)) + _S910 * ((component_0[5U]) >> int(14)) + _S911 * ((component_0[6U]) >> int(14)) + _S912 * ((component_0[7U]) >> int(14)) + ((low_102 + _S909 * ((component_0[4U]) & int(16383)) + _S910 * ((component_0[5U]) & int(16383)) + _S911 * ((component_0[6U]) & int(16383)) + _S912 * ((component_0[7U]) & int(16383))) >> int(14)) + mean_1[0U];
        uint _S913 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mix_0);
        int4  _S914 = __ldg((&(globalParams_0->matrices_0)[_S913 + 2U]));
        int _S915 = pick_0(_S914, 0U);
        int _S916 = pick_0(_S914, 1U);
        int _S917 = pick_0(_S914, 2U);
        int _S918 = pick_0(_S914, 3U);
        int high_82 = _S915 * ((component_0[0U]) >> int(14)) + _S916 * ((component_0[1U]) >> int(14)) + _S917 * ((component_0[2U]) >> int(14)) + _S918 * ((component_0[3U]) >> int(14));
        int low_103 = int(8192) + _S915 * ((component_0[0U]) & int(16383)) + _S916 * ((component_0[1U]) & int(16383)) + _S917 * ((component_0[2U]) & int(16383)) + _S918 * ((component_0[3U]) & int(16383));
        uint _S919 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mix_0);
        int4  _S920 = __ldg((&(globalParams_0->matrices_0)[_S919 + 2U + 1U]));
        int _S921 = pick_0(_S920, 0U);
        int _S922 = pick_0(_S920, 1U);
        int _S923 = pick_0(_S920, 2U);
        int _S924 = pick_0(_S920, 3U);
        mixed_5[1U] = high_82 + _S921 * ((component_0[4U]) >> int(14)) + _S922 * ((component_0[5U]) >> int(14)) + _S923 * ((component_0[6U]) >> int(14)) + _S924 * ((component_0[7U]) >> int(14)) + ((low_103 + _S921 * ((component_0[4U]) & int(16383)) + _S922 * ((component_0[5U]) & int(16383)) + _S923 * ((component_0[6U]) & int(16383)) + _S924 * ((component_0[7U]) & int(16383))) >> int(14)) + mean_1[1U];
        uint _S925 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mix_0);
        int4  _S926 = __ldg((&(globalParams_0->matrices_0)[_S925 + 4U]));
        int _S927 = pick_0(_S926, 0U);
        int _S928 = pick_0(_S926, 1U);
        int _S929 = pick_0(_S926, 2U);
        int _S930 = pick_0(_S926, 3U);
        int high_83 = _S927 * ((component_0[0U]) >> int(14)) + _S928 * ((component_0[1U]) >> int(14)) + _S929 * ((component_0[2U]) >> int(14)) + _S930 * ((component_0[3U]) >> int(14));
        int low_104 = int(8192) + _S927 * ((component_0[0U]) & int(16383)) + _S928 * ((component_0[1U]) & int(16383)) + _S929 * ((component_0[2U]) & int(16383)) + _S930 * ((component_0[3U]) & int(16383));
        uint _S931 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mix_0);
        int4  _S932 = __ldg((&(globalParams_0->matrices_0)[_S931 + 4U + 1U]));
        int _S933 = pick_0(_S932, 0U);
        int _S934 = pick_0(_S932, 1U);
        int _S935 = pick_0(_S932, 2U);
        int _S936 = pick_0(_S932, 3U);
        mixed_5[2U] = high_83 + _S933 * ((component_0[4U]) >> int(14)) + _S934 * ((component_0[5U]) >> int(14)) + _S935 * ((component_0[6U]) >> int(14)) + _S936 * ((component_0[7U]) >> int(14)) + ((low_104 + _S933 * ((component_0[4U]) & int(16383)) + _S934 * ((component_0[5U]) & int(16383)) + _S935 * ((component_0[6U]) & int(16383)) + _S936 * ((component_0[7U]) & int(16383))) >> int(14)) + mean_1[2U];
        uint _S937 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mix_0);
        int4  _S938 = __ldg((&(globalParams_0->matrices_0)[_S937 + 6U]));
        int _S939 = pick_0(_S938, 0U);
        int _S940 = pick_0(_S938, 1U);
        int _S941 = pick_0(_S938, 2U);
        int _S942 = pick_0(_S938, 3U);
        int high_84 = _S939 * ((component_0[0U]) >> int(14)) + _S940 * ((component_0[1U]) >> int(14)) + _S941 * ((component_0[2U]) >> int(14)) + _S942 * ((component_0[3U]) >> int(14));
        int low_105 = int(8192) + _S939 * ((component_0[0U]) & int(16383)) + _S940 * ((component_0[1U]) & int(16383)) + _S941 * ((component_0[2U]) & int(16383)) + _S942 * ((component_0[3U]) & int(16383));
        uint _S943 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mix_0);
        int4  _S944 = __ldg((&(globalParams_0->matrices_0)[_S943 + 6U + 1U]));
        int _S945 = pick_0(_S944, 0U);
        int _S946 = pick_0(_S944, 1U);
        int _S947 = pick_0(_S944, 2U);
        int _S948 = pick_0(_S944, 3U);
        mixed_5[3U] = high_84 + _S945 * ((component_0[4U]) >> int(14)) + _S946 * ((component_0[5U]) >> int(14)) + _S947 * ((component_0[6U]) >> int(14)) + _S948 * ((component_0[7U]) >> int(14)) + ((low_105 + _S945 * ((component_0[4U]) & int(16383)) + _S946 * ((component_0[5U]) & int(16383)) + _S947 * ((component_0[6U]) & int(16383)) + _S948 * ((component_0[7U]) & int(16383))) >> int(14)) + mean_1[3U];
        uint _S949 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mix_0);
        int4  _S950 = __ldg((&(globalParams_0->matrices_0)[_S949 + 8U]));
        int _S951 = pick_0(_S950, 0U);
        int _S952 = pick_0(_S950, 1U);
        int _S953 = pick_0(_S950, 2U);
        int _S954 = pick_0(_S950, 3U);
        int high_85 = _S951 * ((component_0[0U]) >> int(14)) + _S952 * ((component_0[1U]) >> int(14)) + _S953 * ((component_0[2U]) >> int(14)) + _S954 * ((component_0[3U]) >> int(14));
        int low_106 = int(8192) + _S951 * ((component_0[0U]) & int(16383)) + _S952 * ((component_0[1U]) & int(16383)) + _S953 * ((component_0[2U]) & int(16383)) + _S954 * ((component_0[3U]) & int(16383));
        uint _S955 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mix_0);
        int4  _S956 = __ldg((&(globalParams_0->matrices_0)[_S955 + 8U + 1U]));
        int _S957 = pick_0(_S956, 0U);
        int _S958 = pick_0(_S956, 1U);
        int _S959 = pick_0(_S956, 2U);
        int _S960 = pick_0(_S956, 3U);
        mixed_5[4U] = high_85 + _S957 * ((component_0[4U]) >> int(14)) + _S958 * ((component_0[5U]) >> int(14)) + _S959 * ((component_0[6U]) >> int(14)) + _S960 * ((component_0[7U]) >> int(14)) + ((low_106 + _S957 * ((component_0[4U]) & int(16383)) + _S958 * ((component_0[5U]) & int(16383)) + _S959 * ((component_0[6U]) & int(16383)) + _S960 * ((component_0[7U]) & int(16383))) >> int(14)) + mean_1[4U];
        uint _S961 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mix_0);
        int4  _S962 = __ldg((&(globalParams_0->matrices_0)[_S961 + 10U]));
        int _S963 = pick_0(_S962, 0U);
        int _S964 = pick_0(_S962, 1U);
        int _S965 = pick_0(_S962, 2U);
        int _S966 = pick_0(_S962, 3U);
        int high_86 = _S963 * ((component_0[0U]) >> int(14)) + _S964 * ((component_0[1U]) >> int(14)) + _S965 * ((component_0[2U]) >> int(14)) + _S966 * ((component_0[3U]) >> int(14));
        int low_107 = int(8192) + _S963 * ((component_0[0U]) & int(16383)) + _S964 * ((component_0[1U]) & int(16383)) + _S965 * ((component_0[2U]) & int(16383)) + _S966 * ((component_0[3U]) & int(16383));
        uint _S967 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mix_0);
        int4  _S968 = __ldg((&(globalParams_0->matrices_0)[_S967 + 10U + 1U]));
        int _S969 = pick_0(_S968, 0U);
        int _S970 = pick_0(_S968, 1U);
        int _S971 = pick_0(_S968, 2U);
        int _S972 = pick_0(_S968, 3U);
        mixed_5[5U] = high_86 + _S969 * ((component_0[4U]) >> int(14)) + _S970 * ((component_0[5U]) >> int(14)) + _S971 * ((component_0[6U]) >> int(14)) + _S972 * ((component_0[7U]) >> int(14)) + ((low_107 + _S969 * ((component_0[4U]) & int(16383)) + _S970 * ((component_0[5U]) & int(16383)) + _S971 * ((component_0[6U]) & int(16383)) + _S972 * ((component_0[7U]) & int(16383))) >> int(14)) + mean_1[5U];
        uint _S973 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mix_0);
        int4  _S974 = __ldg((&(globalParams_0->matrices_0)[_S973 + 12U]));
        int _S975 = pick_0(_S974, 0U);
        int _S976 = pick_0(_S974, 1U);
        int _S977 = pick_0(_S974, 2U);
        int _S978 = pick_0(_S974, 3U);
        int high_87 = _S975 * ((component_0[0U]) >> int(14)) + _S976 * ((component_0[1U]) >> int(14)) + _S977 * ((component_0[2U]) >> int(14)) + _S978 * ((component_0[3U]) >> int(14));
        int low_108 = int(8192) + _S975 * ((component_0[0U]) & int(16383)) + _S976 * ((component_0[1U]) & int(16383)) + _S977 * ((component_0[2U]) & int(16383)) + _S978 * ((component_0[3U]) & int(16383));
        uint _S979 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mix_0);
        int4  _S980 = __ldg((&(globalParams_0->matrices_0)[_S979 + 12U + 1U]));
        int _S981 = pick_0(_S980, 0U);
        int _S982 = pick_0(_S980, 1U);
        int _S983 = pick_0(_S980, 2U);
        int _S984 = pick_0(_S980, 3U);
        mixed_5[6U] = high_87 + _S981 * ((component_0[4U]) >> int(14)) + _S982 * ((component_0[5U]) >> int(14)) + _S983 * ((component_0[6U]) >> int(14)) + _S984 * ((component_0[7U]) >> int(14)) + ((low_108 + _S981 * ((component_0[4U]) & int(16383)) + _S982 * ((component_0[5U]) & int(16383)) + _S983 * ((component_0[6U]) & int(16383)) + _S984 * ((component_0[7U]) & int(16383))) >> int(14)) + mean_1[6U];
        uint _S985 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mix_0);
        int4  _S986 = __ldg((&(globalParams_0->matrices_0)[_S985 + 14U]));
        int _S987 = pick_0(_S986, 0U);
        int _S988 = pick_0(_S986, 1U);
        int _S989 = pick_0(_S986, 2U);
        int _S990 = pick_0(_S986, 3U);
        int high_88 = _S987 * ((component_0[0U]) >> int(14)) + _S988 * ((component_0[1U]) >> int(14)) + _S989 * ((component_0[2U]) >> int(14)) + _S990 * ((component_0[3U]) >> int(14));
        int low_109 = int(8192) + _S987 * ((component_0[0U]) & int(16383)) + _S988 * ((component_0[1U]) & int(16383)) + _S989 * ((component_0[2U]) & int(16383)) + _S990 * ((component_0[3U]) & int(16383));
        uint _S991 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->mix_0);
        int4  _S992 = __ldg((&(globalParams_0->matrices_0)[_S991 + 14U + 1U]));
        int _S993 = pick_0(_S992, 0U);
        int _S994 = pick_0(_S992, 1U);
        int _S995 = pick_0(_S992, 2U);
        int _S996 = pick_0(_S992, 3U);
        mixed_5[7U] = high_88 + _S993 * ((component_0[4U]) >> int(14)) + _S994 * ((component_0[5U]) >> int(14)) + _S995 * ((component_0[6U]) >> int(14)) + _S996 * ((component_0[7U]) >> int(14)) + ((low_109 + _S993 * ((component_0[4U]) & int(16383)) + _S994 * ((component_0[5U]) & int(16383)) + _S995 * ((component_0[6U]) & int(16383)) + _S996 * ((component_0[7U]) & int(16383))) >> int(14)) + mean_1[7U];
        if(window_1 != int(0))
        {
            FixedArray<int, 8>  sum_17;
            sum_17[0U] = int(256);
            sum_17[1U] = int(256);
            sum_17[2U] = int(256);
            sum_17[3U] = int(256);
            sum_17[4U] = int(256);
            sum_17[5U] = int(256);
            sum_17[6U] = int(256);
            sum_17[7U] = int(256);
            uint _S997 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->reduced_0);
            uint _S998 = _S997 + uint((I32_min((y_14), (_S844 - int(1)))) * reducedCols_1) + uint((I32_min((x_13), (_S845 - int(1)))));
            uint _S999 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->refWeights_0);
            uint r_33 = 0U;
            uint w_2 = _S999;
            for(;;)
            {
                uint _S1000 = __ldg(&(&(globalParams_0->tiles_0)[tile_12])->refs_0);
                if(r_33 < _S1000)
                {
                }
                else
                {
                    break;
                }
                int dy_0 = int(0);
                for(;;)
                {
                    if(dy_0 < window_1)
                    {
                    }
                    else
                    {
                        break;
                    }
                    int dx_0 = int(0);
                    uint w_3 = w_2;
                    for(;;)
                    {
                        if(dx_0 < window_1)
                        {
                        }
                        else
                        {
                            break;
                        }
                        int _S1001 = int(*(&(globalParams_0->reduced_2)[_S998 + r_33 * _S857 + uint(dy_0 * reducedCols_1) + uint(dx_0)]));
                        uint4  _S1002 = __ldg((&(globalParams_0->refWeights_1)[w_3]));
                        int4  _S1003 = make_int4 ((int)_S1002.x, (int)_S1002.y, (int)_S1002.z, (int)_S1002.w);
                        int two_0 = pick_0(_S1003, 0U);
                        sum_17[0U] = sum_17[0U] + ((two_0 << int(16)) >> int(16)) * _S1001;
                        sum_17[1U] = sum_17[1U] + (two_0 >> int(16)) * _S1001;
                        int two_1 = pick_0(_S1003, 1U);
                        sum_17[2U] = sum_17[2U] + ((two_1 << int(16)) >> int(16)) * _S1001;
                        sum_17[3U] = sum_17[3U] + (two_1 >> int(16)) * _S1001;
                        int two_2 = pick_0(_S1003, 2U);
                        sum_17[4U] = sum_17[4U] + ((two_2 << int(16)) >> int(16)) * _S1001;
                        sum_17[5U] = sum_17[5U] + (two_2 >> int(16)) * _S1001;
                        int two_3 = pick_0(_S1003, 3U);
                        sum_17[6U] = sum_17[6U] + ((two_3 << int(16)) >> int(16)) * _S1001;
                        sum_17[7U] = sum_17[7U] + (two_3 >> int(16)) * _S1001;
                        uint w_4 = w_3 + 1U;
                        dx_0 = dx_0 + int(1);
                        w_3 = w_4;
                    }
                    dy_0 = dy_0 + int(1);
                    w_2 = w_3;
                }
                r_33 = r_33 + 1U;
            }
            int _S1004 = - _S849;
            mixed_5[0U] = mixed_5[0U] + rounded_0((sum_17[0U]) >> int(9), _S1004);
            mixed_5[1U] = mixed_5[1U] + rounded_0((sum_17[1U]) >> int(9), _S1004);
            mixed_5[2U] = mixed_5[2U] + rounded_0((sum_17[2U]) >> int(9), _S1004);
            mixed_5[3U] = mixed_5[3U] + rounded_0((sum_17[3U]) >> int(9), _S1004);
            mixed_5[4U] = mixed_5[4U] + rounded_0((sum_17[4U]) >> int(9), _S1004);
            mixed_5[5U] = mixed_5[5U] + rounded_0((sum_17[5U]) >> int(9), _S1004);
            mixed_5[6U] = mixed_5[6U] + rounded_0((sum_17[6U]) >> int(9), _S1004);
            mixed_5[7U] = mixed_5[7U] + rounded_0((sum_17[7U]) >> int(9), _S1004);
        }
        uint _S1005 = uint(_S843);
        if(0U < _S1005)
        {
            if(_S853)
            {
                *(&(globalParams_0->samples_0)[_S848 + n_5]) = mixed_5[0U];
            }
            else
            {
                store_pixel_0(tile_12, 0U, y_14, x_13, to_pixel_0(mixed_5[0U], _S849, _S850, _S851));
            }
        }
        if(1U < _S1005)
        {
            if(_S853)
            {
                *(&(globalParams_0->samples_0)[_S848 + area_3 + n_5]) = mixed_5[1U];
            }
            else
            {
                store_pixel_0(tile_12, 1U, y_14, x_13, to_pixel_0(mixed_5[1U], _S849, _S850, _S851));
            }
        }
        if(2U < _S1005)
        {
            if(_S853)
            {
                *(&(globalParams_0->samples_0)[_S848 + _S865 + n_5]) = mixed_5[2U];
            }
            else
            {
                store_pixel_0(tile_12, 2U, y_14, x_13, to_pixel_0(mixed_5[2U], _S849, _S850, _S851));
            }
        }
        if(3U < _S1005)
        {
            if(_S853)
            {
                *(&(globalParams_0->samples_0)[_S848 + _S869 + n_5]) = mixed_5[3U];
            }
            else
            {
                store_pixel_0(tile_12, 3U, y_14, x_13, to_pixel_0(mixed_5[3U], _S849, _S850, _S851));
            }
        }
        if(4U < _S1005)
        {
            if(_S853)
            {
                *(&(globalParams_0->samples_0)[_S848 + _S873 + n_5]) = mixed_5[4U];
            }
            else
            {
                store_pixel_0(tile_12, 4U, y_14, x_13, to_pixel_0(mixed_5[4U], _S849, _S850, _S851));
            }
        }
        if(5U < _S1005)
        {
            if(_S853)
            {
                *(&(globalParams_0->samples_0)[_S848 + _S877 + n_5]) = mixed_5[5U];
            }
            else
            {
                store_pixel_0(tile_12, 5U, y_14, x_13, to_pixel_0(mixed_5[5U], _S849, _S850, _S851));
            }
        }
        if(6U < _S1005)
        {
            if(_S853)
            {
                *(&(globalParams_0->samples_0)[_S848 + _S881 + n_5]) = mixed_5[6U];
            }
            else
            {
                store_pixel_0(tile_12, 6U, y_14, x_13, to_pixel_0(mixed_5[6U], _S849, _S850, _S851));
            }
        }
        if(7U < _S1005)
        {
            if(_S853)
            {
                *(&(globalParams_0->samples_0)[_S848 + _S885 + n_5]) = mixed_5[7U];
            }
            else
            {
                store_pixel_0(tile_12, 7U, y_14, x_13, to_pixel_0(mixed_5[7U], _S849, _S850, _S851));
            }
        }
        n_5 = n_5 + 256U;
    }
    return;
}

static __device__ void mix_part_1(uint tile_13, uint first_13, uint i_11)
{
    int _S1006 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->components_0);
    int _S1007 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->bands_0);
    int _S1008 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->rows_0);
    int _S1009 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->cols_0);
    int _S1010 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->paddedCols_0);
    int _S1011 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->paddedRows_0);
    uint area_4 = uint(_S1011 * _S1010);
    uint _S1012 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->depthStart_0[int(0)]);
    int _S1013 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->pixelShift_0);
    int _S1014 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->minPixel_0);
    int _S1015 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->maxPixel_0);
    int _S1016 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->aligned_0);
    bool _S1017 = _S1016 != int(0);
    uint _S1018 = (U32_min((first_13 + 4096U), (area_4)));
    uint _S1019 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->window_0);
    int window_2 = int(_S1019);
    int _S1020 = window_2 | int(1);
    int reducedCols_2 = _S1009 + _S1020 - int(1);
    uint _S1021 = uint((_S1008 + _S1020 - int(1)) * reducedCols_2);
    FixedArray<int, 6>  mean_2;
    FixedArray<uint, 3>  _S1022 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_13])->filtered_0);
    FixedArray<uint, 6>  from_4;
    uint n_6;
    if((((_S1022[int(0)]) >> 0U) & 1U) != 0U)
    {
        uint _S1023 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->coefs_0);
        n_6 = _S1023;
    }
    else
    {
        n_6 = _S1012;
    }
    from_4[0U] = n_6;
    int _S1024 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mean_0[0U]);
    mean_2[0U] = _S1024;
    FixedArray<uint, 3>  _S1025 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_13])->filtered_0);
    if((((_S1025[int(0)]) >> 1U) & 1U) != 0U)
    {
        uint _S1026 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->coefs_0);
        n_6 = _S1026;
    }
    else
    {
        n_6 = _S1012;
    }
    from_4[1U] = area_4 + n_6;
    int _S1027 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mean_0[1U]);
    mean_2[1U] = _S1027;
    FixedArray<uint, 3>  _S1028 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_13])->filtered_0);
    uint _S1029 = 2U * area_4;
    if((((_S1028[int(0)]) >> 2U) & 1U) != 0U)
    {
        uint _S1030 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->coefs_0);
        n_6 = _S1030;
    }
    else
    {
        n_6 = _S1012;
    }
    from_4[2U] = _S1029 + n_6;
    int _S1031 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mean_0[2U]);
    mean_2[2U] = _S1031;
    FixedArray<uint, 3>  _S1032 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_13])->filtered_0);
    uint _S1033 = 3U * area_4;
    if((((_S1032[int(0)]) >> 3U) & 1U) != 0U)
    {
        uint _S1034 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->coefs_0);
        n_6 = _S1034;
    }
    else
    {
        n_6 = _S1012;
    }
    from_4[3U] = _S1033 + n_6;
    int _S1035 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mean_0[3U]);
    mean_2[3U] = _S1035;
    FixedArray<uint, 3>  _S1036 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_13])->filtered_0);
    uint _S1037 = 4U * area_4;
    if((((_S1036[int(0)]) >> 4U) & 1U) != 0U)
    {
        uint _S1038 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->coefs_0);
        n_6 = _S1038;
    }
    else
    {
        n_6 = _S1012;
    }
    from_4[4U] = _S1037 + n_6;
    int _S1039 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mean_0[4U]);
    mean_2[4U] = _S1039;
    FixedArray<uint, 3>  _S1040 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_13])->filtered_0);
    uint _S1041 = 5U * area_4;
    if((((_S1040[int(0)]) >> 5U) & 1U) != 0U)
    {
        uint _S1042 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->coefs_0);
        n_6 = _S1042;
    }
    else
    {
        n_6 = _S1012;
    }
    from_4[5U] = _S1041 + n_6;
    int _S1043 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mean_0[5U]);
    mean_2[5U] = _S1043;
    n_6 = first_13 + i_11;
    for(;;)
    {
        if(n_6 < _S1018)
        {
        }
        else
        {
            break;
        }
        uint _S1044 = uint(_S1010);
        uint _S1045 = n_6 / _S1044;
        int y_15 = int(_S1045);
        uint _S1046 = n_6 % _S1044;
        int x_14 = int(_S1046);
        bool _S1047;
        if(!_S1017)
        {
            if(y_15 >= _S1008)
            {
                _S1047 = true;
            }
            else
            {
                _S1047 = x_14 >= _S1009;
            }
        }
        else
        {
            _S1047 = false;
        }
        if(_S1047)
        {
            n_6 = n_6 + 256U;
            continue;
        }
        FixedArray<int, 6>  component_1;
        FixedArray<int, 6>  mixed_6;
        uint _S1048 = uint(_S1006);
        int _S1049;
        if(0U < _S1048)
        {
            _S1049 = *(&(globalParams_0->samples_0)[from_4[0U] + n_6]);
        }
        else
        {
            _S1049 = int(0);
        }
        component_1[0U] = _S1049;
        int _S1050;
        if(1U < _S1048)
        {
            _S1050 = *(&(globalParams_0->samples_0)[from_4[1U] + n_6]);
        }
        else
        {
            _S1050 = int(0);
        }
        component_1[1U] = _S1050;
        int _S1051;
        if(2U < _S1048)
        {
            _S1051 = *(&(globalParams_0->samples_0)[from_4[2U] + n_6]);
        }
        else
        {
            _S1051 = int(0);
        }
        component_1[2U] = _S1051;
        int _S1052;
        if(3U < _S1048)
        {
            _S1052 = *(&(globalParams_0->samples_0)[from_4[3U] + n_6]);
        }
        else
        {
            _S1052 = int(0);
        }
        component_1[3U] = _S1052;
        int _S1053;
        if(4U < _S1048)
        {
            _S1053 = *(&(globalParams_0->samples_0)[from_4[4U] + n_6]);
        }
        else
        {
            _S1053 = int(0);
        }
        component_1[4U] = _S1053;
        int _S1054;
        if(5U < _S1048)
        {
            _S1054 = *(&(globalParams_0->samples_0)[from_4[5U] + n_6]);
        }
        else
        {
            _S1054 = int(0);
        }
        component_1[5U] = _S1054;
        uint _S1055 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mix_0);
        int4  _S1056 = __ldg((&(globalParams_0->matrices_0)[_S1055]));
        int _S1057 = pick_0(_S1056, 0U);
        int _S1058 = pick_0(_S1056, 1U);
        int _S1059 = pick_0(_S1056, 2U);
        int _S1060 = pick_0(_S1056, 3U);
        int high_89 = _S1057 * ((component_1[0U]) >> int(14)) + _S1058 * ((component_1[1U]) >> int(14)) + _S1059 * ((component_1[2U]) >> int(14)) + _S1060 * ((component_1[3U]) >> int(14));
        int low_110 = int(8192) + _S1057 * ((component_1[0U]) & int(16383)) + _S1058 * ((component_1[1U]) & int(16383)) + _S1059 * ((component_1[2U]) & int(16383)) + _S1060 * ((component_1[3U]) & int(16383));
        uint _S1061 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mix_0);
        int4  _S1062 = __ldg((&(globalParams_0->matrices_0)[_S1061 + 1U]));
        int _S1063 = pick_0(_S1062, 0U);
        int _S1064 = pick_0(_S1062, 1U);
        mixed_6[0U] = high_89 + _S1063 * ((component_1[4U]) >> int(14)) + _S1064 * ((component_1[5U]) >> int(14)) + ((low_110 + _S1063 * ((component_1[4U]) & int(16383)) + _S1064 * ((component_1[5U]) & int(16383))) >> int(14)) + mean_2[0U];
        uint _S1065 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mix_0);
        int4  _S1066 = __ldg((&(globalParams_0->matrices_0)[_S1065 + 2U]));
        int _S1067 = pick_0(_S1066, 0U);
        int _S1068 = pick_0(_S1066, 1U);
        int _S1069 = pick_0(_S1066, 2U);
        int _S1070 = pick_0(_S1066, 3U);
        int high_90 = _S1067 * ((component_1[0U]) >> int(14)) + _S1068 * ((component_1[1U]) >> int(14)) + _S1069 * ((component_1[2U]) >> int(14)) + _S1070 * ((component_1[3U]) >> int(14));
        int low_111 = int(8192) + _S1067 * ((component_1[0U]) & int(16383)) + _S1068 * ((component_1[1U]) & int(16383)) + _S1069 * ((component_1[2U]) & int(16383)) + _S1070 * ((component_1[3U]) & int(16383));
        uint _S1071 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mix_0);
        int4  _S1072 = __ldg((&(globalParams_0->matrices_0)[_S1071 + 2U + 1U]));
        int _S1073 = pick_0(_S1072, 0U);
        int _S1074 = pick_0(_S1072, 1U);
        mixed_6[1U] = high_90 + _S1073 * ((component_1[4U]) >> int(14)) + _S1074 * ((component_1[5U]) >> int(14)) + ((low_111 + _S1073 * ((component_1[4U]) & int(16383)) + _S1074 * ((component_1[5U]) & int(16383))) >> int(14)) + mean_2[1U];
        uint _S1075 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mix_0);
        int4  _S1076 = __ldg((&(globalParams_0->matrices_0)[_S1075 + 4U]));
        int _S1077 = pick_0(_S1076, 0U);
        int _S1078 = pick_0(_S1076, 1U);
        int _S1079 = pick_0(_S1076, 2U);
        int _S1080 = pick_0(_S1076, 3U);
        int high_91 = _S1077 * ((component_1[0U]) >> int(14)) + _S1078 * ((component_1[1U]) >> int(14)) + _S1079 * ((component_1[2U]) >> int(14)) + _S1080 * ((component_1[3U]) >> int(14));
        int low_112 = int(8192) + _S1077 * ((component_1[0U]) & int(16383)) + _S1078 * ((component_1[1U]) & int(16383)) + _S1079 * ((component_1[2U]) & int(16383)) + _S1080 * ((component_1[3U]) & int(16383));
        uint _S1081 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mix_0);
        int4  _S1082 = __ldg((&(globalParams_0->matrices_0)[_S1081 + 4U + 1U]));
        int _S1083 = pick_0(_S1082, 0U);
        int _S1084 = pick_0(_S1082, 1U);
        mixed_6[2U] = high_91 + _S1083 * ((component_1[4U]) >> int(14)) + _S1084 * ((component_1[5U]) >> int(14)) + ((low_112 + _S1083 * ((component_1[4U]) & int(16383)) + _S1084 * ((component_1[5U]) & int(16383))) >> int(14)) + mean_2[2U];
        uint _S1085 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mix_0);
        int4  _S1086 = __ldg((&(globalParams_0->matrices_0)[_S1085 + 6U]));
        int _S1087 = pick_0(_S1086, 0U);
        int _S1088 = pick_0(_S1086, 1U);
        int _S1089 = pick_0(_S1086, 2U);
        int _S1090 = pick_0(_S1086, 3U);
        int high_92 = _S1087 * ((component_1[0U]) >> int(14)) + _S1088 * ((component_1[1U]) >> int(14)) + _S1089 * ((component_1[2U]) >> int(14)) + _S1090 * ((component_1[3U]) >> int(14));
        int low_113 = int(8192) + _S1087 * ((component_1[0U]) & int(16383)) + _S1088 * ((component_1[1U]) & int(16383)) + _S1089 * ((component_1[2U]) & int(16383)) + _S1090 * ((component_1[3U]) & int(16383));
        uint _S1091 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mix_0);
        int4  _S1092 = __ldg((&(globalParams_0->matrices_0)[_S1091 + 6U + 1U]));
        int _S1093 = pick_0(_S1092, 0U);
        int _S1094 = pick_0(_S1092, 1U);
        mixed_6[3U] = high_92 + _S1093 * ((component_1[4U]) >> int(14)) + _S1094 * ((component_1[5U]) >> int(14)) + ((low_113 + _S1093 * ((component_1[4U]) & int(16383)) + _S1094 * ((component_1[5U]) & int(16383))) >> int(14)) + mean_2[3U];
        uint _S1095 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mix_0);
        int4  _S1096 = __ldg((&(globalParams_0->matrices_0)[_S1095 + 8U]));
        int _S1097 = pick_0(_S1096, 0U);
        int _S1098 = pick_0(_S1096, 1U);
        int _S1099 = pick_0(_S1096, 2U);
        int _S1100 = pick_0(_S1096, 3U);
        int high_93 = _S1097 * ((component_1[0U]) >> int(14)) + _S1098 * ((component_1[1U]) >> int(14)) + _S1099 * ((component_1[2U]) >> int(14)) + _S1100 * ((component_1[3U]) >> int(14));
        int low_114 = int(8192) + _S1097 * ((component_1[0U]) & int(16383)) + _S1098 * ((component_1[1U]) & int(16383)) + _S1099 * ((component_1[2U]) & int(16383)) + _S1100 * ((component_1[3U]) & int(16383));
        uint _S1101 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mix_0);
        int4  _S1102 = __ldg((&(globalParams_0->matrices_0)[_S1101 + 8U + 1U]));
        int _S1103 = pick_0(_S1102, 0U);
        int _S1104 = pick_0(_S1102, 1U);
        mixed_6[4U] = high_93 + _S1103 * ((component_1[4U]) >> int(14)) + _S1104 * ((component_1[5U]) >> int(14)) + ((low_114 + _S1103 * ((component_1[4U]) & int(16383)) + _S1104 * ((component_1[5U]) & int(16383))) >> int(14)) + mean_2[4U];
        uint _S1105 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mix_0);
        int4  _S1106 = __ldg((&(globalParams_0->matrices_0)[_S1105 + 10U]));
        int _S1107 = pick_0(_S1106, 0U);
        int _S1108 = pick_0(_S1106, 1U);
        int _S1109 = pick_0(_S1106, 2U);
        int _S1110 = pick_0(_S1106, 3U);
        int high_94 = _S1107 * ((component_1[0U]) >> int(14)) + _S1108 * ((component_1[1U]) >> int(14)) + _S1109 * ((component_1[2U]) >> int(14)) + _S1110 * ((component_1[3U]) >> int(14));
        int low_115 = int(8192) + _S1107 * ((component_1[0U]) & int(16383)) + _S1108 * ((component_1[1U]) & int(16383)) + _S1109 * ((component_1[2U]) & int(16383)) + _S1110 * ((component_1[3U]) & int(16383));
        uint _S1111 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->mix_0);
        int4  _S1112 = __ldg((&(globalParams_0->matrices_0)[_S1111 + 10U + 1U]));
        int _S1113 = pick_0(_S1112, 0U);
        int _S1114 = pick_0(_S1112, 1U);
        mixed_6[5U] = high_94 + _S1113 * ((component_1[4U]) >> int(14)) + _S1114 * ((component_1[5U]) >> int(14)) + ((low_115 + _S1113 * ((component_1[4U]) & int(16383)) + _S1114 * ((component_1[5U]) & int(16383))) >> int(14)) + mean_2[5U];
        if(window_2 != int(0))
        {
            FixedArray<int, 6>  sum_18;
            sum_18[0U] = int(256);
            sum_18[1U] = int(256);
            sum_18[2U] = int(256);
            sum_18[3U] = int(256);
            sum_18[4U] = int(256);
            sum_18[5U] = int(256);
            uint _S1115 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->reduced_0);
            uint _S1116 = _S1115 + uint((I32_min((y_15), (_S1008 - int(1)))) * reducedCols_2) + uint((I32_min((x_14), (_S1009 - int(1)))));
            uint _S1117 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->refWeights_0);
            uint r_34 = 0U;
            uint w_5 = _S1117;
            for(;;)
            {
                uint _S1118 = __ldg(&(&(globalParams_0->tiles_0)[tile_13])->refs_0);
                if(r_34 < _S1118)
                {
                }
                else
                {
                    break;
                }
                int dy_1 = int(0);
                for(;;)
                {
                    if(dy_1 < window_2)
                    {
                    }
                    else
                    {
                        break;
                    }
                    int dx_1 = int(0);
                    uint w_6 = w_5;
                    for(;;)
                    {
                        if(dx_1 < window_2)
                        {
                        }
                        else
                        {
                            break;
                        }
                        int _S1119 = int(*(&(globalParams_0->reduced_2)[_S1116 + r_34 * _S1021 + uint(dy_1 * reducedCols_2) + uint(dx_1)]));
                        uint4  _S1120 = __ldg((&(globalParams_0->refWeights_1)[w_6]));
                        int4  _S1121 = make_int4 ((int)_S1120.x, (int)_S1120.y, (int)_S1120.z, (int)_S1120.w);
                        int two_4 = pick_0(_S1121, 0U);
                        sum_18[0U] = sum_18[0U] + ((two_4 << int(16)) >> int(16)) * _S1119;
                        sum_18[1U] = sum_18[1U] + (two_4 >> int(16)) * _S1119;
                        int two_5 = pick_0(_S1121, 1U);
                        sum_18[2U] = sum_18[2U] + ((two_5 << int(16)) >> int(16)) * _S1119;
                        sum_18[3U] = sum_18[3U] + (two_5 >> int(16)) * _S1119;
                        int two_6 = pick_0(_S1121, 2U);
                        sum_18[4U] = sum_18[4U] + ((two_6 << int(16)) >> int(16)) * _S1119;
                        sum_18[5U] = sum_18[5U] + (two_6 >> int(16)) * _S1119;
                        uint w_7 = w_6 + 1U;
                        dx_1 = dx_1 + int(1);
                        w_6 = w_7;
                    }
                    dy_1 = dy_1 + int(1);
                    w_5 = w_6;
                }
                r_34 = r_34 + 1U;
            }
            int _S1122 = - _S1013;
            mixed_6[0U] = mixed_6[0U] + rounded_0((sum_18[0U]) >> int(9), _S1122);
            mixed_6[1U] = mixed_6[1U] + rounded_0((sum_18[1U]) >> int(9), _S1122);
            mixed_6[2U] = mixed_6[2U] + rounded_0((sum_18[2U]) >> int(9), _S1122);
            mixed_6[3U] = mixed_6[3U] + rounded_0((sum_18[3U]) >> int(9), _S1122);
            mixed_6[4U] = mixed_6[4U] + rounded_0((sum_18[4U]) >> int(9), _S1122);
            mixed_6[5U] = mixed_6[5U] + rounded_0((sum_18[5U]) >> int(9), _S1122);
        }
        uint _S1123 = uint(_S1007);
        if(0U < _S1123)
        {
            if(_S1017)
            {
                *(&(globalParams_0->samples_0)[_S1012 + n_6]) = mixed_6[0U];
            }
            else
            {
                store_pixel_0(tile_13, 0U, y_15, x_14, to_pixel_0(mixed_6[0U], _S1013, _S1014, _S1015));
            }
        }
        if(1U < _S1123)
        {
            if(_S1017)
            {
                *(&(globalParams_0->samples_0)[_S1012 + area_4 + n_6]) = mixed_6[1U];
            }
            else
            {
                store_pixel_0(tile_13, 1U, y_15, x_14, to_pixel_0(mixed_6[1U], _S1013, _S1014, _S1015));
            }
        }
        if(2U < _S1123)
        {
            if(_S1017)
            {
                *(&(globalParams_0->samples_0)[_S1012 + _S1029 + n_6]) = mixed_6[2U];
            }
            else
            {
                store_pixel_0(tile_13, 2U, y_15, x_14, to_pixel_0(mixed_6[2U], _S1013, _S1014, _S1015));
            }
        }
        if(3U < _S1123)
        {
            if(_S1017)
            {
                *(&(globalParams_0->samples_0)[_S1012 + _S1033 + n_6]) = mixed_6[3U];
            }
            else
            {
                store_pixel_0(tile_13, 3U, y_15, x_14, to_pixel_0(mixed_6[3U], _S1013, _S1014, _S1015));
            }
        }
        if(4U < _S1123)
        {
            if(_S1017)
            {
                *(&(globalParams_0->samples_0)[_S1012 + _S1037 + n_6]) = mixed_6[4U];
            }
            else
            {
                store_pixel_0(tile_13, 4U, y_15, x_14, to_pixel_0(mixed_6[4U], _S1013, _S1014, _S1015));
            }
        }
        if(5U < _S1123)
        {
            if(_S1017)
            {
                *(&(globalParams_0->samples_0)[_S1012 + _S1041 + n_6]) = mixed_6[5U];
            }
            else
            {
                store_pixel_0(tile_13, 5U, y_15, x_14, to_pixel_0(mixed_6[5U], _S1013, _S1014, _S1015));
            }
        }
        n_6 = n_6 + 256U;
    }
    return;
}

static __device__ void mix_part_2(uint tile_14, uint first_14, uint i_12)
{
    int _S1124 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->components_0);
    int _S1125 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->bands_0);
    int _S1126 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->rows_0);
    int _S1127 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->cols_0);
    int _S1128 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->paddedCols_0);
    int _S1129 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->paddedRows_0);
    uint area_5 = uint(_S1129 * _S1128);
    uint _S1130 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->depthStart_0[int(0)]);
    int _S1131 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->pixelShift_0);
    int _S1132 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->minPixel_0);
    int _S1133 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->maxPixel_0);
    int _S1134 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->aligned_0);
    bool _S1135 = _S1134 != int(0);
    uint _S1136 = (U32_min((first_14 + 4096U), (area_5)));
    uint _S1137 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->window_0);
    int window_3 = int(_S1137);
    int _S1138 = window_3 | int(1);
    int reducedCols_3 = _S1127 + _S1138 - int(1);
    uint _S1139 = uint((_S1126 + _S1138 - int(1)) * reducedCols_3);
    FixedArray<int, 4>  mean_3;
    FixedArray<uint, 3>  _S1140 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_14])->filtered_0);
    FixedArray<uint, 4>  from_5;
    uint n_7;
    if((((_S1140[int(0)]) >> 0U) & 1U) != 0U)
    {
        uint _S1141 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->coefs_0);
        n_7 = _S1141;
    }
    else
    {
        n_7 = _S1130;
    }
    from_5[0U] = n_7;
    int _S1142 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->mean_0[0U]);
    mean_3[0U] = _S1142;
    FixedArray<uint, 3>  _S1143 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_14])->filtered_0);
    if((((_S1143[int(0)]) >> 1U) & 1U) != 0U)
    {
        uint _S1144 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->coefs_0);
        n_7 = _S1144;
    }
    else
    {
        n_7 = _S1130;
    }
    from_5[1U] = area_5 + n_7;
    int _S1145 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->mean_0[1U]);
    mean_3[1U] = _S1145;
    FixedArray<uint, 3>  _S1146 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_14])->filtered_0);
    uint _S1147 = 2U * area_5;
    if((((_S1146[int(0)]) >> 2U) & 1U) != 0U)
    {
        uint _S1148 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->coefs_0);
        n_7 = _S1148;
    }
    else
    {
        n_7 = _S1130;
    }
    from_5[2U] = _S1147 + n_7;
    int _S1149 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->mean_0[2U]);
    mean_3[2U] = _S1149;
    FixedArray<uint, 3>  _S1150 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_14])->filtered_0);
    uint _S1151 = 3U * area_5;
    if((((_S1150[int(0)]) >> 3U) & 1U) != 0U)
    {
        uint _S1152 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->coefs_0);
        n_7 = _S1152;
    }
    else
    {
        n_7 = _S1130;
    }
    from_5[3U] = _S1151 + n_7;
    int _S1153 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->mean_0[3U]);
    mean_3[3U] = _S1153;
    n_7 = first_14 + i_12;
    for(;;)
    {
        if(n_7 < _S1136)
        {
        }
        else
        {
            break;
        }
        uint _S1154 = uint(_S1128);
        uint _S1155 = n_7 / _S1154;
        int y_16 = int(_S1155);
        uint _S1156 = n_7 % _S1154;
        int x_15 = int(_S1156);
        bool _S1157;
        if(!_S1135)
        {
            if(y_16 >= _S1126)
            {
                _S1157 = true;
            }
            else
            {
                _S1157 = x_15 >= _S1127;
            }
        }
        else
        {
            _S1157 = false;
        }
        if(_S1157)
        {
            n_7 = n_7 + 256U;
            continue;
        }
        FixedArray<int, 4>  component_2;
        FixedArray<int, 4>  mixed_7;
        uint _S1158 = uint(_S1124);
        int _S1159;
        if(0U < _S1158)
        {
            _S1159 = *(&(globalParams_0->samples_0)[from_5[0U] + n_7]);
        }
        else
        {
            _S1159 = int(0);
        }
        component_2[0U] = _S1159;
        int _S1160;
        if(1U < _S1158)
        {
            _S1160 = *(&(globalParams_0->samples_0)[from_5[1U] + n_7]);
        }
        else
        {
            _S1160 = int(0);
        }
        component_2[1U] = _S1160;
        int _S1161;
        if(2U < _S1158)
        {
            _S1161 = *(&(globalParams_0->samples_0)[from_5[2U] + n_7]);
        }
        else
        {
            _S1161 = int(0);
        }
        component_2[2U] = _S1161;
        int _S1162;
        if(3U < _S1158)
        {
            _S1162 = *(&(globalParams_0->samples_0)[from_5[3U] + n_7]);
        }
        else
        {
            _S1162 = int(0);
        }
        component_2[3U] = _S1162;
        uint _S1163 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->mix_0);
        int4  _S1164 = __ldg((&(globalParams_0->matrices_0)[_S1163]));
        int _S1165 = pick_0(_S1164, 0U);
        int _S1166 = pick_0(_S1164, 1U);
        int _S1167 = pick_0(_S1164, 2U);
        int _S1168 = pick_0(_S1164, 3U);
        mixed_7[0U] = _S1165 * ((component_2[0U]) >> int(14)) + _S1166 * ((component_2[1U]) >> int(14)) + _S1167 * ((component_2[2U]) >> int(14)) + _S1168 * ((component_2[3U]) >> int(14)) + ((int(8192) + _S1165 * ((component_2[0U]) & int(16383)) + _S1166 * ((component_2[1U]) & int(16383)) + _S1167 * ((component_2[2U]) & int(16383)) + _S1168 * ((component_2[3U]) & int(16383))) >> int(14)) + mean_3[0U];
        uint _S1169 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->mix_0);
        int4  _S1170 = __ldg((&(globalParams_0->matrices_0)[_S1169 + 2U]));
        int _S1171 = pick_0(_S1170, 0U);
        int _S1172 = pick_0(_S1170, 1U);
        int _S1173 = pick_0(_S1170, 2U);
        int _S1174 = pick_0(_S1170, 3U);
        mixed_7[1U] = _S1171 * ((component_2[0U]) >> int(14)) + _S1172 * ((component_2[1U]) >> int(14)) + _S1173 * ((component_2[2U]) >> int(14)) + _S1174 * ((component_2[3U]) >> int(14)) + ((int(8192) + _S1171 * ((component_2[0U]) & int(16383)) + _S1172 * ((component_2[1U]) & int(16383)) + _S1173 * ((component_2[2U]) & int(16383)) + _S1174 * ((component_2[3U]) & int(16383))) >> int(14)) + mean_3[1U];
        uint _S1175 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->mix_0);
        int4  _S1176 = __ldg((&(globalParams_0->matrices_0)[_S1175 + 4U]));
        int _S1177 = pick_0(_S1176, 0U);
        int _S1178 = pick_0(_S1176, 1U);
        int _S1179 = pick_0(_S1176, 2U);
        int _S1180 = pick_0(_S1176, 3U);
        mixed_7[2U] = _S1177 * ((component_2[0U]) >> int(14)) + _S1178 * ((component_2[1U]) >> int(14)) + _S1179 * ((component_2[2U]) >> int(14)) + _S1180 * ((component_2[3U]) >> int(14)) + ((int(8192) + _S1177 * ((component_2[0U]) & int(16383)) + _S1178 * ((component_2[1U]) & int(16383)) + _S1179 * ((component_2[2U]) & int(16383)) + _S1180 * ((component_2[3U]) & int(16383))) >> int(14)) + mean_3[2U];
        uint _S1181 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->mix_0);
        int4  _S1182 = __ldg((&(globalParams_0->matrices_0)[_S1181 + 6U]));
        int _S1183 = pick_0(_S1182, 0U);
        int _S1184 = pick_0(_S1182, 1U);
        int _S1185 = pick_0(_S1182, 2U);
        int _S1186 = pick_0(_S1182, 3U);
        mixed_7[3U] = _S1183 * ((component_2[0U]) >> int(14)) + _S1184 * ((component_2[1U]) >> int(14)) + _S1185 * ((component_2[2U]) >> int(14)) + _S1186 * ((component_2[3U]) >> int(14)) + ((int(8192) + _S1183 * ((component_2[0U]) & int(16383)) + _S1184 * ((component_2[1U]) & int(16383)) + _S1185 * ((component_2[2U]) & int(16383)) + _S1186 * ((component_2[3U]) & int(16383))) >> int(14)) + mean_3[3U];
        if(window_3 != int(0))
        {
            FixedArray<int, 4>  sum_19;
            sum_19[0U] = int(256);
            sum_19[1U] = int(256);
            sum_19[2U] = int(256);
            sum_19[3U] = int(256);
            uint _S1187 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->reduced_0);
            uint _S1188 = _S1187 + uint((I32_min((y_16), (_S1126 - int(1)))) * reducedCols_3) + uint((I32_min((x_15), (_S1127 - int(1)))));
            uint _S1189 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->refWeights_0);
            uint r_35 = 0U;
            uint w_8 = _S1189;
            for(;;)
            {
                uint _S1190 = __ldg(&(&(globalParams_0->tiles_0)[tile_14])->refs_0);
                if(r_35 < _S1190)
                {
                }
                else
                {
                    break;
                }
                int dy_2 = int(0);
                for(;;)
                {
                    if(dy_2 < window_3)
                    {
                    }
                    else
                    {
                        break;
                    }
                    int dx_2 = int(0);
                    uint w_9 = w_8;
                    for(;;)
                    {
                        if(dx_2 < window_3)
                        {
                        }
                        else
                        {
                            break;
                        }
                        int _S1191 = int(*(&(globalParams_0->reduced_2)[_S1188 + r_35 * _S1139 + uint(dy_2 * reducedCols_3) + uint(dx_2)]));
                        uint4  _S1192 = __ldg((&(globalParams_0->refWeights_1)[w_9]));
                        int4  _S1193 = make_int4 ((int)_S1192.x, (int)_S1192.y, (int)_S1192.z, (int)_S1192.w);
                        int two_7 = pick_0(_S1193, 0U);
                        sum_19[0U] = sum_19[0U] + ((two_7 << int(16)) >> int(16)) * _S1191;
                        sum_19[1U] = sum_19[1U] + (two_7 >> int(16)) * _S1191;
                        int two_8 = pick_0(_S1193, 1U);
                        sum_19[2U] = sum_19[2U] + ((two_8 << int(16)) >> int(16)) * _S1191;
                        sum_19[3U] = sum_19[3U] + (two_8 >> int(16)) * _S1191;
                        uint w_10 = w_9 + 1U;
                        dx_2 = dx_2 + int(1);
                        w_9 = w_10;
                    }
                    dy_2 = dy_2 + int(1);
                    w_8 = w_9;
                }
                r_35 = r_35 + 1U;
            }
            int _S1194 = - _S1131;
            mixed_7[0U] = mixed_7[0U] + rounded_0((sum_19[0U]) >> int(9), _S1194);
            mixed_7[1U] = mixed_7[1U] + rounded_0((sum_19[1U]) >> int(9), _S1194);
            mixed_7[2U] = mixed_7[2U] + rounded_0((sum_19[2U]) >> int(9), _S1194);
            mixed_7[3U] = mixed_7[3U] + rounded_0((sum_19[3U]) >> int(9), _S1194);
        }
        uint _S1195 = uint(_S1125);
        if(0U < _S1195)
        {
            if(_S1135)
            {
                *(&(globalParams_0->samples_0)[_S1130 + n_7]) = mixed_7[0U];
            }
            else
            {
                store_pixel_0(tile_14, 0U, y_16, x_15, to_pixel_0(mixed_7[0U], _S1131, _S1132, _S1133));
            }
        }
        if(1U < _S1195)
        {
            if(_S1135)
            {
                *(&(globalParams_0->samples_0)[_S1130 + area_5 + n_7]) = mixed_7[1U];
            }
            else
            {
                store_pixel_0(tile_14, 1U, y_16, x_15, to_pixel_0(mixed_7[1U], _S1131, _S1132, _S1133));
            }
        }
        if(2U < _S1195)
        {
            if(_S1135)
            {
                *(&(globalParams_0->samples_0)[_S1130 + _S1147 + n_7]) = mixed_7[2U];
            }
            else
            {
                store_pixel_0(tile_14, 2U, y_16, x_15, to_pixel_0(mixed_7[2U], _S1131, _S1132, _S1133));
            }
        }
        if(3U < _S1195)
        {
            if(_S1135)
            {
                *(&(globalParams_0->samples_0)[_S1130 + _S1151 + n_7]) = mixed_7[3U];
            }
            else
            {
                store_pixel_0(tile_14, 3U, y_16, x_15, to_pixel_0(mixed_7[3U], _S1131, _S1132, _S1133));
            }
        }
        n_7 = n_7 + 256U;
    }
    return;
}

static __device__ void mix_part_3(uint tile_15, uint first_15, uint i_13)
{
    int _S1196 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->components_0);
    int _S1197 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->bands_0);
    int _S1198 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->rows_0);
    int _S1199 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->cols_0);
    int _S1200 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->paddedCols_0);
    int _S1201 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->paddedRows_0);
    uint area_6 = uint(_S1201 * _S1200);
    uint _S1202 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->depthStart_0[int(0)]);
    int _S1203 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->pixelShift_0);
    int _S1204 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->minPixel_0);
    int _S1205 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->maxPixel_0);
    int _S1206 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->aligned_0);
    bool _S1207 = _S1206 != int(0);
    uint _S1208 = (U32_min((first_15 + 4096U), (area_6)));
    uint _S1209 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->window_0);
    int window_4 = int(_S1209);
    int _S1210 = window_4 | int(1);
    int reducedCols_4 = _S1199 + _S1210 - int(1);
    uint _S1211 = uint((_S1198 + _S1210 - int(1)) * reducedCols_4);
    FixedArray<int, 2>  mean_4;
    FixedArray<uint, 3>  _S1212 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_15])->filtered_0);
    FixedArray<uint, 2>  from_6;
    uint n_8;
    if((((_S1212[int(0)]) >> 0U) & 1U) != 0U)
    {
        uint _S1213 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->coefs_0);
        n_8 = _S1213;
    }
    else
    {
        n_8 = _S1202;
    }
    from_6[0U] = n_8;
    int _S1214 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->mean_0[0U]);
    mean_4[0U] = _S1214;
    FixedArray<uint, 3>  _S1215 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_15])->filtered_0);
    if((((_S1215[int(0)]) >> 1U) & 1U) != 0U)
    {
        uint _S1216 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->coefs_0);
        n_8 = _S1216;
    }
    else
    {
        n_8 = _S1202;
    }
    from_6[1U] = area_6 + n_8;
    int _S1217 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->mean_0[1U]);
    mean_4[1U] = _S1217;
    n_8 = first_15 + i_13;
    for(;;)
    {
        if(n_8 < _S1208)
        {
        }
        else
        {
            break;
        }
        uint _S1218 = uint(_S1200);
        uint _S1219 = n_8 / _S1218;
        int y_17 = int(_S1219);
        uint _S1220 = n_8 % _S1218;
        int x_16 = int(_S1220);
        bool _S1221;
        if(!_S1207)
        {
            if(y_17 >= _S1198)
            {
                _S1221 = true;
            }
            else
            {
                _S1221 = x_16 >= _S1199;
            }
        }
        else
        {
            _S1221 = false;
        }
        if(_S1221)
        {
            n_8 = n_8 + 256U;
            continue;
        }
        FixedArray<int, 2>  component_3;
        FixedArray<int, 2>  mixed_8;
        uint _S1222 = uint(_S1196);
        int _S1223;
        if(0U < _S1222)
        {
            _S1223 = *(&(globalParams_0->samples_0)[from_6[0U] + n_8]);
        }
        else
        {
            _S1223 = int(0);
        }
        component_3[0U] = _S1223;
        int _S1224;
        if(1U < _S1222)
        {
            _S1224 = *(&(globalParams_0->samples_0)[from_6[1U] + n_8]);
        }
        else
        {
            _S1224 = int(0);
        }
        component_3[1U] = _S1224;
        uint _S1225 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->mix_0);
        int4  _S1226 = __ldg((&(globalParams_0->matrices_0)[_S1225]));
        int _S1227 = pick_0(_S1226, 0U);
        int _S1228 = pick_0(_S1226, 1U);
        mixed_8[0U] = _S1227 * ((component_3[0U]) >> int(14)) + _S1228 * ((component_3[1U]) >> int(14)) + ((int(8192) + _S1227 * ((component_3[0U]) & int(16383)) + _S1228 * ((component_3[1U]) & int(16383))) >> int(14)) + mean_4[0U];
        uint _S1229 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->mix_0);
        int4  _S1230 = __ldg((&(globalParams_0->matrices_0)[_S1229 + 2U]));
        int _S1231 = pick_0(_S1230, 0U);
        int _S1232 = pick_0(_S1230, 1U);
        mixed_8[1U] = _S1231 * ((component_3[0U]) >> int(14)) + _S1232 * ((component_3[1U]) >> int(14)) + ((int(8192) + _S1231 * ((component_3[0U]) & int(16383)) + _S1232 * ((component_3[1U]) & int(16383))) >> int(14)) + mean_4[1U];
        if(window_4 != int(0))
        {
            FixedArray<int, 2>  sum_20;
            sum_20[0U] = int(256);
            sum_20[1U] = int(256);
            uint _S1233 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->reduced_0);
            uint _S1234 = _S1233 + uint((I32_min((y_17), (_S1198 - int(1)))) * reducedCols_4) + uint((I32_min((x_16), (_S1199 - int(1)))));
            uint _S1235 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->refWeights_0);
            uint r_36 = 0U;
            uint w_11 = _S1235;
            for(;;)
            {
                uint _S1236 = __ldg(&(&(globalParams_0->tiles_0)[tile_15])->refs_0);
                if(r_36 < _S1236)
                {
                }
                else
                {
                    break;
                }
                int dy_3 = int(0);
                for(;;)
                {
                    if(dy_3 < window_4)
                    {
                    }
                    else
                    {
                        break;
                    }
                    int dx_3 = int(0);
                    uint w_12 = w_11;
                    for(;;)
                    {
                        if(dx_3 < window_4)
                        {
                        }
                        else
                        {
                            break;
                        }
                        int _S1237 = int(*(&(globalParams_0->reduced_2)[_S1234 + r_36 * _S1211 + uint(dy_3 * reducedCols_4) + uint(dx_3)]));
                        uint4  _S1238 = __ldg((&(globalParams_0->refWeights_1)[w_12]));
                        int4  _S1239 = make_int4 ((int)_S1238.x, (int)_S1238.y, (int)_S1238.z, (int)_S1238.w);
                        int two_9 = pick_0(_S1239, 0U);
                        sum_20[0U] = sum_20[0U] + ((two_9 << int(16)) >> int(16)) * _S1237;
                        sum_20[1U] = sum_20[1U] + (two_9 >> int(16)) * _S1237;
                        uint w_13 = w_12 + 1U;
                        dx_3 = dx_3 + int(1);
                        w_12 = w_13;
                    }
                    dy_3 = dy_3 + int(1);
                    w_11 = w_12;
                }
                r_36 = r_36 + 1U;
            }
            int _S1240 = - _S1203;
            mixed_8[0U] = mixed_8[0U] + rounded_0((sum_20[0U]) >> int(9), _S1240);
            mixed_8[1U] = mixed_8[1U] + rounded_0((sum_20[1U]) >> int(9), _S1240);
        }
        uint _S1241 = uint(_S1197);
        if(0U < _S1241)
        {
            if(_S1207)
            {
                *(&(globalParams_0->samples_0)[_S1202 + n_8]) = mixed_8[0U];
            }
            else
            {
                store_pixel_0(tile_15, 0U, y_17, x_16, to_pixel_0(mixed_8[0U], _S1203, _S1204, _S1205));
            }
        }
        if(1U < _S1241)
        {
            if(_S1207)
            {
                *(&(globalParams_0->samples_0)[_S1202 + area_6 + n_8]) = mixed_8[1U];
            }
            else
            {
                store_pixel_0(tile_15, 1U, y_17, x_16, to_pixel_0(mixed_8[1U], _S1203, _S1204, _S1205));
            }
        }
        n_8 = n_8 + 256U;
    }
    return;
}

static __device__ void mix_part_4(uint tile_16, uint first_16, uint i_14)
{
    int _S1242 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->components_0);
    int _S1243 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->bands_0);
    int _S1244 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->rows_0);
    int _S1245 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->cols_0);
    int _S1246 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->paddedCols_0);
    int _S1247 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->paddedRows_0);
    uint area_7 = uint(_S1247 * _S1246);
    uint _S1248 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->depthStart_0[int(0)]);
    int _S1249 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->pixelShift_0);
    int _S1250 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->minPixel_0);
    int _S1251 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->maxPixel_0);
    int _S1252 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->aligned_0);
    bool _S1253 = _S1252 != int(0);
    uint _S1254 = (U32_min((first_16 + 4096U), (area_7)));
    uint _S1255 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->window_0);
    int window_5 = int(_S1255);
    int _S1256 = window_5 | int(1);
    int reducedCols_5 = _S1245 + _S1256 - int(1);
    uint _S1257 = uint((_S1244 + _S1256 - int(1)) * reducedCols_5);
    FixedArray<int, 1>  mean_5;
    FixedArray<uint, 3>  _S1258 = slang_ldg_0(&(&(globalParams_0->tiles_0)[tile_16])->filtered_0);
    FixedArray<uint, 1>  from_7;
    uint n_9;
    if((((_S1258[int(0)]) >> 0U) & 1U) != 0U)
    {
        uint _S1259 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->coefs_0);
        n_9 = _S1259;
    }
    else
    {
        n_9 = _S1248;
    }
    from_7[0U] = n_9;
    int _S1260 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->mean_0[0U]);
    mean_5[0U] = _S1260;
    n_9 = first_16 + i_14;
    for(;;)
    {
        if(n_9 < _S1254)
        {
        }
        else
        {
            break;
        }
        uint _S1261 = uint(_S1246);
        uint _S1262 = n_9 / _S1261;
        int y_18 = int(_S1262);
        uint _S1263 = n_9 % _S1261;
        int x_17 = int(_S1263);
        bool _S1264;
        if(!_S1253)
        {
            if(y_18 >= _S1244)
            {
                _S1264 = true;
            }
            else
            {
                _S1264 = x_17 >= _S1245;
            }
        }
        else
        {
            _S1264 = false;
        }
        if(_S1264)
        {
            n_9 = n_9 + 256U;
            continue;
        }
        FixedArray<int, 1>  component_4;
        FixedArray<int, 1>  mixed_9;
        int _S1265;
        if(0U < uint(_S1242))
        {
            _S1265 = *(&(globalParams_0->samples_0)[from_7[0U] + n_9]);
        }
        else
        {
            _S1265 = int(0);
        }
        component_4[0U] = _S1265;
        uint _S1266 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->mix_0);
        int4  _S1267 = __ldg((&(globalParams_0->matrices_0)[_S1266]));
        int _S1268 = pick_0(_S1267, 0U);
        mixed_9[0U] = _S1268 * ((component_4[0U]) >> int(14)) + ((int(8192) + _S1268 * ((component_4[0U]) & int(16383))) >> int(14)) + mean_5[0U];
        if(window_5 != int(0))
        {
            FixedArray<int, 1>  sum_21;
            sum_21[0U] = int(256);
            uint _S1269 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->reduced_0);
            uint _S1270 = _S1269 + uint((I32_min((y_18), (_S1244 - int(1)))) * reducedCols_5) + uint((I32_min((x_17), (_S1245 - int(1)))));
            uint _S1271 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->refWeights_0);
            uint r_37 = 0U;
            uint w_14 = _S1271;
            for(;;)
            {
                uint _S1272 = __ldg(&(&(globalParams_0->tiles_0)[tile_16])->refs_0);
                if(r_37 < _S1272)
                {
                }
                else
                {
                    break;
                }
                int dy_4 = int(0);
                for(;;)
                {
                    if(dy_4 < window_5)
                    {
                    }
                    else
                    {
                        break;
                    }
                    int dx_4 = int(0);
                    uint w_15 = w_14;
                    for(;;)
                    {
                        if(dx_4 < window_5)
                        {
                        }
                        else
                        {
                            break;
                        }
                        int _S1273 = int(*(&(globalParams_0->reduced_2)[_S1270 + r_37 * _S1257 + uint(dy_4 * reducedCols_5) + uint(dx_4)]));
                        uint4  _S1274 = __ldg((&(globalParams_0->refWeights_1)[w_15]));
                        int4  _S1275 = make_int4 ((int)_S1274.x, (int)_S1274.y, (int)_S1274.z, (int)_S1274.w);
                        sum_21[0U] = sum_21[0U] + (((pick_0(_S1275, 0U)) << int(16)) >> int(16)) * _S1273;
                        uint w_16 = w_15 + 1U;
                        dx_4 = dx_4 + int(1);
                        w_15 = w_16;
                    }
                    dy_4 = dy_4 + int(1);
                    w_14 = w_15;
                }
                r_37 = r_37 + 1U;
            }
            mixed_9[0U] = mixed_9[0U] + rounded_0((sum_21[0U]) >> int(9), - _S1249);
        }
        if(0U < uint(_S1243))
        {
            if(_S1253)
            {
                *(&(globalParams_0->samples_0)[_S1248 + n_9]) = mixed_9[0U];
            }
            else
            {
                store_pixel_0(tile_16, 0U, y_18, x_17, to_pixel_0(mixed_9[0U], _S1249, _S1250, _S1251));
            }
        }
        n_9 = n_9 + 256U;
    }
    return;
}

static __device__ void own_memory_store_0(uint at_10, int v_31)
{
    *(&(globalParams_0->samples_0)[at_10]) = v_31;
    return;
}

static __device__ void wave_up_0(uint i_15, uint tile_17, uint c_9, uint depth_3, int left_8)
{
    column_of_0 _S1276 = column_of_x24init_1(i_15, tile_17, c_9, depth_3, left_8);
    column_of_0 col_3 = _S1276;
    int _S1277 = (I32_min((int(64)), ((&col_3)->stride_1 - left_8)));
    int _S1278 = int(i_15);
    int r_38;
    if(_S1278 >= _S1277)
    {
        r_38 = int(1);
    }
    else
    {
        r_38 = int(0);
    }
    int _S1279 = _S1278 - r_38 * _S1277;
    uint _S1280 = __ldg(&(&(globalParams_0->tiles_0)[tile_17])->depthStart_0[depth_3]);
    uint _S1281 = _S1280 + c_9 * 4U * uint((&col_3)->rows_3) * uint((&col_3)->stride_1) + uint(int(2) * left_8);
    int p_19 = int(0);
    for(;;)
    {
        if(p_19 < ((&col_3)->rows_3))
        {
        }
        else
        {
            break;
        }
        column_of_move_1(&col_3, p_19, p_19 == int(0));
        column_of_0 _S1282 = col_3;
        column_of_give_1(&_S1282);
        __syncthreads();
        if(_S1279 < _S1277)
        {
            int2  o_2 = pair_at_1(r_38, _S1279);
            uint at_11 = _S1281 + uint((int(2) * p_19 + r_38) * int(2) * (&col_3)->stride_1) + uint(int(2) * _S1279);
            own_memory_store_0(at_11, o_2.x);
            own_memory_store_0(at_11 + 1U, o_2.y);
        }
        __syncthreads();
        p_19 = p_19 + int(1);
    }
    return;
}

struct component_job_0
{
    uint tile_18;
    uint component_5;
    int left_9;
};

static __device__ uint job_at_0(uint kernel_0, uint number_0)
{
    uint _S1283 = __ldg((&(globalParams_0->jobs_0)[kernel_0]));
    uint _S1284 = __ldg((&(globalParams_0->jobs_0)[_S1283 + number_0]));
    return _S1284;
}

static __device__ uint tile_of_0(uint job_0)
{
    return job_0 & 65535U;
}

static __device__ uint plane_of_0(uint job_1)
{
    return (job_1 >> int(16)) & 15U;
}

static __device__ uint part_of_0(uint job_2)
{
    return (job_2 >> int(20)) & 2047U;
}

static __device__ component_job_0 component_job_at_0(uint kernel_1, uint number_1)
{
    uint job_3 = job_at_0(kernel_1, number_1);
    component_job_0 j_4;
    (&j_4)->tile_18 = tile_of_0(job_3);
    (&j_4)->component_5 = plane_of_0(job_3);
    (&j_4)->left_9 = int(uint(int(part_of_0(job_3))) * 128U);
    return j_4;
}

static __device__ void wave_up_1(uint i_16, uint tile_19, uint c_10, uint depth_4, int left_10)
{
    column_of_0 _S1285 = column_of_x24init_1(i_16, tile_19, c_10, depth_4, left_10);
    column_of_0 col_4 = _S1285;
    int _S1286 = (I32_min((int(64)), ((&col_4)->stride_1 - left_10)));
    int _S1287 = int(i_16);
    int r_39;
    if(_S1287 >= _S1286)
    {
        r_39 = int(1);
    }
    else
    {
        r_39 = int(0);
    }
    int _S1288 = _S1287 - r_39 * _S1286;
    uint _S1289 = __ldg(&(&(globalParams_0->tiles_0)[tile_19])->depthStart_0[depth_4]);
    uint _S1290 = _S1289 + c_10 * 4U * uint((&col_4)->rows_3) * uint((&col_4)->stride_1) + uint(int(2) * left_10);
    int p_20 = int(0);
    for(;;)
    {
        if(p_20 < ((&col_4)->rows_3))
        {
        }
        else
        {
            break;
        }
        column_of_move_1(&col_4, p_20, p_20 == int(0));
        column_of_0 _S1291 = col_4;
        column_of_give_2(&_S1291);
        __syncthreads();
        if(_S1288 < _S1286)
        {
            int2  o_3 = pair_at_0(r_39, _S1288);
            uint at_12 = _S1290 + uint((int(2) * p_20 + r_39) * int(2) * (&col_4)->stride_1) + uint(int(2) * _S1288);
            own_memory_store_0(at_12, o_3.x);
            own_memory_store_0(at_12 + 1U, o_3.y);
        }
        __syncthreads();
        p_20 = p_20 + int(1);
    }
    return;
}

static __device__ void wave_up_any_0(uint i_17, uint number_2)
{
    component_job_0 j_5 = component_job_at_0(4U, number_2);
    FixedArray<uint, 3>  _S1292 = slang_ldg_0(&(&(globalParams_0->tiles_0)[j_5.tile_18])->filtered_0);
    if((((_S1292[int(1)]) >> (j_5.component_5)) & 1U) != 0U)
    {
        wave_up_smooth_0(i_17, j_5.tile_18, j_5.component_5, j_5.left_9 / int(2));
    }
    else
    {
        wave_up_1(i_17, j_5.tile_18, j_5.component_5, 1U, j_5.left_9 / int(2));
    }
    return;
}

static __device__ void wave_up_any_1(uint i_18, uint number_3)
{
    component_job_0 j_6 = component_job_at_0(3U, number_3);
    FixedArray<uint, 3>  _S1293 = slang_ldg_0(&(&(globalParams_0->tiles_0)[j_6.tile_18])->filtered_0);
    if((((_S1293[int(2)]) >> (j_6.component_5)) & 1U) != 0U)
    {
        wave_up_smooth_1(i_18, j_6.tile_18, j_6.component_5, j_6.left_9 / int(2));
    }
    else
    {
        wave_up_1(i_18, j_6.tile_18, j_6.component_5, 2U, j_6.left_9 / int(2));
    }
    return;
}

static __device__ void shared_memory_store_0(uint at_13, int v_32)
{
    *(&(globalParams_0->sharedSamples_0)[at_13]) = v_32;
    return;
}

static __device__ void wave_up_2(uint i_19, uint tile_20, uint c_11, uint depth_5, int left_11)
{
    column_of_0 _S1294 = column_of_x24init_2(i_19, tile_20, c_11, depth_5, left_11);
    column_of_0 col_5 = _S1294;
    int _S1295 = (I32_min((int(32)), ((&col_5)->stride_1 - left_11)));
    int _S1296 = int(i_19);
    int r_40;
    if(_S1296 >= _S1295)
    {
        r_40 = int(1);
    }
    else
    {
        r_40 = int(0);
    }
    int _S1297 = _S1296 - r_40 * _S1295;
    uint _S1298 = __ldg(&(&(globalParams_0->tiles_0)[tile_20])->depthStart_0[depth_5]);
    uint _S1299 = _S1298 + c_11 * 4U * uint((&col_5)->rows_3) * uint((&col_5)->stride_1) + uint(int(2) * left_11);
    int p_21 = int(0);
    for(;;)
    {
        if(p_21 < ((&col_5)->rows_3))
        {
        }
        else
        {
            break;
        }
        column_of_move_2(&col_5, p_21, p_21 == int(0));
        column_of_0 _S1300 = col_5;
        column_of_give_3(&_S1300);
        __syncthreads();
        if(_S1297 < _S1295)
        {
            int2  o_4 = pair_at_0(r_40, _S1297);
            uint at_14 = _S1299 + uint((int(2) * p_21 + r_40) * int(2) * (&col_5)->stride_1) + uint(int(2) * _S1297);
            shared_memory_store_0(at_14, o_4.x);
            shared_memory_store_0(at_14 + 1U, o_4.y);
        }
        __syncthreads();
        p_21 = p_21 + int(1);
    }
    return;
}

static __device__ int byte_of_0(uint v_33, uint i_20)
{
    return int(v_33 << (24U - 8U * i_20)) >> int(24);
}

static __device__ int scaled_0(int r_41, int step_0, int shift_8)
{
    return ((r_41 >> int(11)) * step_0 + (((r_41 & int(2047)) * step_0 + (int(1) << (shift_8 - int(1)))) >> int(11))) >> (shift_8 - int(11));
}

static __device__ int coefficient_0(uint level_0, uint context_6, uint step_1)
{
    uint v_34 = level_0 & 32767U;
    if(v_34 == 0U)
    {
        return int(0);
    }
    uint size_1 = (U32_min(((v_34 + 1U) >> int(1)), (3U))) - 1U;
    int _S1301 = int(64U * v_34);
    uint _S1302 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->offsets_0[((context_6 >> int(6)) & 1U) * 16U + (context_6 & 63U) / 4U]);
    int r_42 = _S1301 + byte_of_0(_S1302, size_1);
    int _S1303;
    if((level_0 & 32768U) != 0U)
    {
        _S1303 = - r_42;
    }
    else
    {
        _S1303 = r_42;
    }
    return scaled_0(_S1303, int(step_1 & 65535U), int(step_1 >> int(16)));
}

static __device__ void coefficients_0(wavelet_strip_0 * s_2, uint i_21)
{
    uint n_10;
    uint _S1304 = s_2->components_1;
    uint _S1305 = s_2->tile_0;
    int _S1306 = __ldg(&(&(globalParams_0->tiles_0)[s_2->tile_0])->paddedCols_0);
    uint _S1307 = uint(_S1306);
    uint _S1308 = __ldg(&(&(globalParams_0->tiles_0)[_S1305])->classMix_0);
    uint _S1309 = s_2->index_0 * 128U;
    uint _S1310 = s_2->rows_1;
    uint _S1311 = s_2->depths_1;
    uint _S1312 = _S1304 * ((s_2->rows_1) >> (s_2->depths_1));
    uint _S1313 = s_2->cols_1;
    uint _S1314 = (s_2->cols_1) >> (s_2->depths_1);
    uint _S1315 = s_2->pair_0 + _S1312 * ((_S1314 + 1U) / 2U);
    int depth_6 = int(s_2->depths_1) - int(1);
    uint at_15 = _S1315;
    for(;;)
    {
        if(depth_6 >= int(0))
        {
        }
        else
        {
            break;
        }
        int _S1316 = depth_6 + int(1);
        uint rows_7 = _S1310 >> _S1316;
        uint cols_6 = _S1313 >> _S1316;
        uint tileCols_0 = _S1307 >> _S1316;
        uint left_12 = _S1309 >> _S1316;
        uint pairs_2 = (cols_6 + 1U) / 2U;
        uint _S1317 = rows_7 * pairs_2;
        uint _S1318 = __ldg(&(&(globalParams_0->tiles_0)[_S1305])->coefs_0);
        uint _S1319 = _S1318 + _S1304 * rows_7 * tileCols_0 + left_12;
        if(depth_6 == int(0))
        {
            int _S1320 = __ldg(&(&(globalParams_0->tiles_0)[_S1305])->classes_0);
            n_10 = 16U * uint(_S1320);
        }
        else
        {
            n_10 = 0U;
        }
        uint _S1321 = _S1308 + n_10;
        uint o_5 = 0U;
        for(;;)
        {
            if(o_5 < 3U)
            {
            }
            else
            {
                break;
            }
            uint _S1322 = __ldg(&(&(globalParams_0->tiles_0)[_S1305])->highStep_0[uint(int(2) * depth_6) + o_5 / 2U]);
            uint n_11 = i_21;
            for(;;)
            {
                if(n_11 < _S1317)
                {
                }
                else
                {
                    break;
                }
                uint y_19 = n_11 / pairs_2;
                uint x_18 = n_11 % pairs_2;
                FixedArray<int2 , 8>  v_35;
                int2  _S1323 = make_int2 (int(0));
                v_35[0U] = _S1323;
                bool _S1324 = 0U < _S1304;
                uint pair_1;
                if(_S1324)
                {
                    pair_1 = *(&(globalParams_0->levels_0)[at_15 + n_11]);
                }
                else
                {
                    pair_1 = 0U;
                }
                uint any_0 = 0U | pair_1;
                if(pair_1 != 0U)
                {
                    uint both_1 = uint(*(&(globalParams_0->contexts_0)[at_15 + n_11]));
                    *&((&v_35[0U])->x) = coefficient_0(pair_1 & 65535U, both_1 & 255U, _S1322);
                    *&((&v_35[0U])->y) = coefficient_0(pair_1 >> int(16), both_1 >> int(8), _S1322);
                }
                v_35[1U] = _S1323;
                bool _S1325 = 1U < _S1304;
                uint pair_2;
                if(_S1325)
                {
                    pair_2 = *(&(globalParams_0->levels_0)[at_15 + _S1317 + n_11]);
                }
                else
                {
                    pair_2 = 0U;
                }
                uint any_1 = any_0 | pair_2;
                if(pair_2 != 0U)
                {
                    uint both_2 = uint(*(&(globalParams_0->contexts_0)[at_15 + _S1317 + n_11]));
                    *&((&v_35[1U])->x) = coefficient_0(pair_2 & 65535U, both_2 & 255U, _S1322);
                    *&((&v_35[1U])->y) = coefficient_0(pair_2 >> int(16), both_2 >> int(8), _S1322);
                }
                v_35[2U] = _S1323;
                bool _S1326 = 2U < _S1304;
                uint pair_3;
                if(_S1326)
                {
                    pair_3 = *(&(globalParams_0->levels_0)[at_15 + 2U * _S1317 + n_11]);
                }
                else
                {
                    pair_3 = 0U;
                }
                uint any_2 = any_1 | pair_3;
                if(pair_3 != 0U)
                {
                    uint both_3 = uint(*(&(globalParams_0->contexts_0)[at_15 + 2U * _S1317 + n_11]));
                    *&((&v_35[2U])->x) = coefficient_0(pair_3 & 65535U, both_3 & 255U, _S1322);
                    *&((&v_35[2U])->y) = coefficient_0(pair_3 >> int(16), both_3 >> int(8), _S1322);
                }
                v_35[3U] = _S1323;
                bool _S1327 = 3U < _S1304;
                uint pair_4;
                if(_S1327)
                {
                    pair_4 = *(&(globalParams_0->levels_0)[at_15 + 3U * _S1317 + n_11]);
                }
                else
                {
                    pair_4 = 0U;
                }
                uint any_3 = any_2 | pair_4;
                if(pair_4 != 0U)
                {
                    uint both_4 = uint(*(&(globalParams_0->contexts_0)[at_15 + 3U * _S1317 + n_11]));
                    *&((&v_35[3U])->x) = coefficient_0(pair_4 & 65535U, both_4 & 255U, _S1322);
                    *&((&v_35[3U])->y) = coefficient_0(pair_4 >> int(16), both_4 >> int(8), _S1322);
                }
                v_35[4U] = _S1323;
                bool _S1328 = 4U < _S1304;
                uint pair_5;
                if(_S1328)
                {
                    pair_5 = *(&(globalParams_0->levels_0)[at_15 + 4U * _S1317 + n_11]);
                }
                else
                {
                    pair_5 = 0U;
                }
                uint any_4 = any_3 | pair_5;
                if(pair_5 != 0U)
                {
                    uint both_5 = uint(*(&(globalParams_0->contexts_0)[at_15 + 4U * _S1317 + n_11]));
                    *&((&v_35[4U])->x) = coefficient_0(pair_5 & 65535U, both_5 & 255U, _S1322);
                    *&((&v_35[4U])->y) = coefficient_0(pair_5 >> int(16), both_5 >> int(8), _S1322);
                }
                v_35[5U] = _S1323;
                bool _S1329 = 5U < _S1304;
                uint pair_6;
                if(_S1329)
                {
                    pair_6 = *(&(globalParams_0->levels_0)[at_15 + 5U * _S1317 + n_11]);
                }
                else
                {
                    pair_6 = 0U;
                }
                uint any_5 = any_4 | pair_6;
                if(pair_6 != 0U)
                {
                    uint both_6 = uint(*(&(globalParams_0->contexts_0)[at_15 + 5U * _S1317 + n_11]));
                    *&((&v_35[5U])->x) = coefficient_0(pair_6 & 65535U, both_6 & 255U, _S1322);
                    *&((&v_35[5U])->y) = coefficient_0(pair_6 >> int(16), both_6 >> int(8), _S1322);
                }
                v_35[6U] = _S1323;
                bool _S1330 = 6U < _S1304;
                uint pair_7;
                if(_S1330)
                {
                    pair_7 = *(&(globalParams_0->levels_0)[at_15 + 6U * _S1317 + n_11]);
                }
                else
                {
                    pair_7 = 0U;
                }
                uint any_6 = any_5 | pair_7;
                if(pair_7 != 0U)
                {
                    uint both_7 = uint(*(&(globalParams_0->contexts_0)[at_15 + 6U * _S1317 + n_11]));
                    *&((&v_35[6U])->x) = coefficient_0(pair_7 & 65535U, both_7 & 255U, _S1322);
                    *&((&v_35[6U])->y) = coefficient_0(pair_7 >> int(16), both_7 >> int(8), _S1322);
                }
                v_35[7U] = _S1323;
                bool _S1331 = 7U < _S1304;
                uint pair_8;
                if(_S1331)
                {
                    pair_8 = *(&(globalParams_0->levels_0)[at_15 + 7U * _S1317 + n_11]);
                }
                else
                {
                    pair_8 = 0U;
                }
                uint any_7 = any_6 | pair_8;
                if(pair_8 != 0U)
                {
                    uint both_8 = uint(*(&(globalParams_0->contexts_0)[at_15 + 7U * _S1317 + n_11]));
                    *&((&v_35[7U])->x) = coefficient_0(pair_8 & 65535U, both_8 & 255U, _S1322);
                    *&((&v_35[7U])->y) = coefficient_0(pair_8 >> int(16), both_8 >> int(8), _S1322);
                }
                bool _S1332;
                if(any_7 != 0U)
                {
                    _S1332 = _S1308 != 4294967295U;
                }
                else
                {
                    _S1332 = false;
                }
                bool _S1333;
                if(_S1332)
                {
                    _S1333 = depth_6 < int(3);
                }
                else
                {
                    _S1333 = false;
                }
                if(_S1333)
                {
                    uint _S1334 = __ldg(&(&(globalParams_0->tiles_0)[_S1305])->classMap_0);
                    int _S1335 = int(3) - depth_6;
                    uchar _S1336 = __ldg((&(globalParams_0->maps_0)[_S1334 + (y_19 >> _S1335) * (_S1307 / 16U) + ((left_12 + 2U * x_18) >> _S1335)]));
                    unmix_classes_0(&v_35, _S1321 + 16U * uint(_S1336));
                }
                if(_S1324)
                {
                    uint first_17 = _S1319 + (o_5 * _S1304 * rows_7 + y_19) * tileCols_0 + 2U * x_18;
                    *(&(globalParams_0->samples_0)[first_17]) = v_35[0U].x;
                    if(cols_6 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_17 + 1U]) = v_35[0U].y;
                    }
                }
                if(_S1325)
                {
                    uint first_18 = _S1319 + ((o_5 * _S1304 + 1U) * rows_7 + y_19) * tileCols_0 + 2U * x_18;
                    *(&(globalParams_0->samples_0)[first_18]) = v_35[1U].x;
                    if(cols_6 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_18 + 1U]) = v_35[1U].y;
                    }
                }
                if(_S1326)
                {
                    uint first_19 = _S1319 + ((o_5 * _S1304 + 2U) * rows_7 + y_19) * tileCols_0 + 2U * x_18;
                    *(&(globalParams_0->samples_0)[first_19]) = v_35[2U].x;
                    if(cols_6 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_19 + 1U]) = v_35[2U].y;
                    }
                }
                if(_S1327)
                {
                    uint first_20 = _S1319 + ((o_5 * _S1304 + 3U) * rows_7 + y_19) * tileCols_0 + 2U * x_18;
                    *(&(globalParams_0->samples_0)[first_20]) = v_35[3U].x;
                    if(cols_6 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_20 + 1U]) = v_35[3U].y;
                    }
                }
                if(_S1328)
                {
                    uint first_21 = _S1319 + ((o_5 * _S1304 + 4U) * rows_7 + y_19) * tileCols_0 + 2U * x_18;
                    *(&(globalParams_0->samples_0)[first_21]) = v_35[4U].x;
                    if(cols_6 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_21 + 1U]) = v_35[4U].y;
                    }
                }
                if(_S1329)
                {
                    uint first_22 = _S1319 + ((o_5 * _S1304 + 5U) * rows_7 + y_19) * tileCols_0 + 2U * x_18;
                    *(&(globalParams_0->samples_0)[first_22]) = v_35[5U].x;
                    if(cols_6 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_22 + 1U]) = v_35[5U].y;
                    }
                }
                if(_S1330)
                {
                    uint first_23 = _S1319 + ((o_5 * _S1304 + 6U) * rows_7 + y_19) * tileCols_0 + 2U * x_18;
                    *(&(globalParams_0->samples_0)[first_23]) = v_35[6U].x;
                    if(cols_6 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_23 + 1U]) = v_35[6U].y;
                    }
                }
                if(_S1331)
                {
                    uint first_24 = _S1319 + ((o_5 * _S1304 + 7U) * rows_7 + y_19) * tileCols_0 + 2U * x_18;
                    *(&(globalParams_0->samples_0)[first_24]) = v_35[7U].x;
                    if(cols_6 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_24 + 1U]) = v_35[7U].y;
                    }
                }
                n_11 = n_11 + 256U;
            }
            uint at_16 = at_15 + _S1304 * _S1317;
            o_5 = o_5 + 1U;
            at_15 = at_16;
        }
        depth_6 = depth_6 - int(1);
    }
    uint _S1337 = __ldg(&(&(globalParams_0->tiles_0)[_S1305])->lowShift_0);
    uint _S1338 = __ldg(&(&(globalParams_0->tiles_0)[_S1305])->depthStart_0[_S1311]);
    uint _S1339 = __ldg(&(&(globalParams_0->tiles_0)[_S1305])->lowStep_0);
    longlong _S1340 = longlong(_S1339);
    longlong _S1341 = 1LL << (_S1337 - 1U);
    n_10 = i_21;
    for(;;)
    {
        if(n_10 < (_S1312 * _S1314))
        {
        }
        else
        {
            break;
        }
        uint _S1342 = n_10 / _S1314;
        uint _S1343 = _S1338 + _S1342 * (_S1307 >> _S1311) + (_S1309 >> _S1311);
        uint _S1344 = n_10 % _S1314;
        *(&(globalParams_0->samples_0)[_S1343 + _S1344]) = int((longlong(*(&(globalParams_0->lows_0)[s_2->low_0 + n_10])) * _S1340 + _S1341) >> _S1337);
        n_10 = n_10 + 256U;
    }
    return;
}

static __device__ void coefficients_1(wavelet_strip_0 * s_3, uint i_22)
{
    uint n_12;
    uint _S1345 = s_3->components_1;
    uint _S1346 = s_3->tile_0;
    int _S1347 = __ldg(&(&(globalParams_0->tiles_0)[s_3->tile_0])->paddedCols_0);
    uint _S1348 = uint(_S1347);
    uint _S1349 = __ldg(&(&(globalParams_0->tiles_0)[_S1346])->classMix_0);
    uint _S1350 = s_3->index_0 * 128U;
    uint _S1351 = s_3->rows_1;
    uint _S1352 = s_3->depths_1;
    uint _S1353 = _S1345 * ((s_3->rows_1) >> (s_3->depths_1));
    uint _S1354 = s_3->cols_1;
    uint _S1355 = (s_3->cols_1) >> (s_3->depths_1);
    uint _S1356 = s_3->pair_0 + _S1353 * ((_S1355 + 1U) / 2U);
    int depth_7 = int(s_3->depths_1) - int(1);
    uint at_17 = _S1356;
    for(;;)
    {
        if(depth_7 >= int(0))
        {
        }
        else
        {
            break;
        }
        int _S1357 = depth_7 + int(1);
        uint rows_8 = _S1351 >> _S1357;
        uint cols_7 = _S1354 >> _S1357;
        uint tileCols_1 = _S1348 >> _S1357;
        uint left_13 = _S1350 >> _S1357;
        uint pairs_3 = (cols_7 + 1U) / 2U;
        uint _S1358 = rows_8 * pairs_3;
        uint _S1359 = __ldg(&(&(globalParams_0->tiles_0)[_S1346])->coefs_0);
        uint _S1360 = _S1359 + _S1345 * rows_8 * tileCols_1 + left_13;
        if(depth_7 == int(0))
        {
            int _S1361 = __ldg(&(&(globalParams_0->tiles_0)[_S1346])->classes_0);
            n_12 = 16U * uint(_S1361);
        }
        else
        {
            n_12 = 0U;
        }
        uint _S1362 = _S1349 + n_12;
        uint o_6 = 0U;
        for(;;)
        {
            if(o_6 < 3U)
            {
            }
            else
            {
                break;
            }
            uint _S1363 = __ldg(&(&(globalParams_0->tiles_0)[_S1346])->highStep_0[uint(int(2) * depth_7) + o_6 / 2U]);
            uint n_13 = i_22;
            for(;;)
            {
                if(n_13 < _S1358)
                {
                }
                else
                {
                    break;
                }
                uint y_20 = n_13 / pairs_3;
                uint x_19 = n_13 % pairs_3;
                FixedArray<int2 , 6>  v_36;
                int2  _S1364 = make_int2 (int(0));
                v_36[0U] = _S1364;
                bool _S1365 = 0U < _S1345;
                uint pair_9;
                if(_S1365)
                {
                    pair_9 = *(&(globalParams_0->levels_0)[at_17 + n_13]);
                }
                else
                {
                    pair_9 = 0U;
                }
                uint any_8 = 0U | pair_9;
                if(pair_9 != 0U)
                {
                    uint both_9 = uint(*(&(globalParams_0->contexts_0)[at_17 + n_13]));
                    *&((&v_36[0U])->x) = coefficient_0(pair_9 & 65535U, both_9 & 255U, _S1363);
                    *&((&v_36[0U])->y) = coefficient_0(pair_9 >> int(16), both_9 >> int(8), _S1363);
                }
                v_36[1U] = _S1364;
                bool _S1366 = 1U < _S1345;
                uint pair_10;
                if(_S1366)
                {
                    pair_10 = *(&(globalParams_0->levels_0)[at_17 + _S1358 + n_13]);
                }
                else
                {
                    pair_10 = 0U;
                }
                uint any_9 = any_8 | pair_10;
                if(pair_10 != 0U)
                {
                    uint both_10 = uint(*(&(globalParams_0->contexts_0)[at_17 + _S1358 + n_13]));
                    *&((&v_36[1U])->x) = coefficient_0(pair_10 & 65535U, both_10 & 255U, _S1363);
                    *&((&v_36[1U])->y) = coefficient_0(pair_10 >> int(16), both_10 >> int(8), _S1363);
                }
                v_36[2U] = _S1364;
                bool _S1367 = 2U < _S1345;
                uint pair_11;
                if(_S1367)
                {
                    pair_11 = *(&(globalParams_0->levels_0)[at_17 + 2U * _S1358 + n_13]);
                }
                else
                {
                    pair_11 = 0U;
                }
                uint any_10 = any_9 | pair_11;
                if(pair_11 != 0U)
                {
                    uint both_11 = uint(*(&(globalParams_0->contexts_0)[at_17 + 2U * _S1358 + n_13]));
                    *&((&v_36[2U])->x) = coefficient_0(pair_11 & 65535U, both_11 & 255U, _S1363);
                    *&((&v_36[2U])->y) = coefficient_0(pair_11 >> int(16), both_11 >> int(8), _S1363);
                }
                v_36[3U] = _S1364;
                bool _S1368 = 3U < _S1345;
                uint pair_12;
                if(_S1368)
                {
                    pair_12 = *(&(globalParams_0->levels_0)[at_17 + 3U * _S1358 + n_13]);
                }
                else
                {
                    pair_12 = 0U;
                }
                uint any_11 = any_10 | pair_12;
                if(pair_12 != 0U)
                {
                    uint both_12 = uint(*(&(globalParams_0->contexts_0)[at_17 + 3U * _S1358 + n_13]));
                    *&((&v_36[3U])->x) = coefficient_0(pair_12 & 65535U, both_12 & 255U, _S1363);
                    *&((&v_36[3U])->y) = coefficient_0(pair_12 >> int(16), both_12 >> int(8), _S1363);
                }
                v_36[4U] = _S1364;
                bool _S1369 = 4U < _S1345;
                uint pair_13;
                if(_S1369)
                {
                    pair_13 = *(&(globalParams_0->levels_0)[at_17 + 4U * _S1358 + n_13]);
                }
                else
                {
                    pair_13 = 0U;
                }
                uint any_12 = any_11 | pair_13;
                if(pair_13 != 0U)
                {
                    uint both_13 = uint(*(&(globalParams_0->contexts_0)[at_17 + 4U * _S1358 + n_13]));
                    *&((&v_36[4U])->x) = coefficient_0(pair_13 & 65535U, both_13 & 255U, _S1363);
                    *&((&v_36[4U])->y) = coefficient_0(pair_13 >> int(16), both_13 >> int(8), _S1363);
                }
                v_36[5U] = _S1364;
                bool _S1370 = 5U < _S1345;
                uint pair_14;
                if(_S1370)
                {
                    pair_14 = *(&(globalParams_0->levels_0)[at_17 + 5U * _S1358 + n_13]);
                }
                else
                {
                    pair_14 = 0U;
                }
                uint any_13 = any_12 | pair_14;
                if(pair_14 != 0U)
                {
                    uint both_14 = uint(*(&(globalParams_0->contexts_0)[at_17 + 5U * _S1358 + n_13]));
                    *&((&v_36[5U])->x) = coefficient_0(pair_14 & 65535U, both_14 & 255U, _S1363);
                    *&((&v_36[5U])->y) = coefficient_0(pair_14 >> int(16), both_14 >> int(8), _S1363);
                }
                bool _S1371;
                if(any_13 != 0U)
                {
                    _S1371 = _S1349 != 4294967295U;
                }
                else
                {
                    _S1371 = false;
                }
                bool _S1372;
                if(_S1371)
                {
                    _S1372 = depth_7 < int(3);
                }
                else
                {
                    _S1372 = false;
                }
                if(_S1372)
                {
                    uint _S1373 = __ldg(&(&(globalParams_0->tiles_0)[_S1346])->classMap_0);
                    int _S1374 = int(3) - depth_7;
                    uchar _S1375 = __ldg((&(globalParams_0->maps_0)[_S1373 + (y_20 >> _S1374) * (_S1348 / 16U) + ((left_13 + 2U * x_19) >> _S1374)]));
                    unmix_classes_1(&v_36, _S1362 + 16U * uint(_S1375));
                }
                if(_S1365)
                {
                    uint first_25 = _S1360 + (o_6 * _S1345 * rows_8 + y_20) * tileCols_1 + 2U * x_19;
                    *(&(globalParams_0->samples_0)[first_25]) = v_36[0U].x;
                    if(cols_7 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_25 + 1U]) = v_36[0U].y;
                    }
                }
                if(_S1366)
                {
                    uint first_26 = _S1360 + ((o_6 * _S1345 + 1U) * rows_8 + y_20) * tileCols_1 + 2U * x_19;
                    *(&(globalParams_0->samples_0)[first_26]) = v_36[1U].x;
                    if(cols_7 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_26 + 1U]) = v_36[1U].y;
                    }
                }
                if(_S1367)
                {
                    uint first_27 = _S1360 + ((o_6 * _S1345 + 2U) * rows_8 + y_20) * tileCols_1 + 2U * x_19;
                    *(&(globalParams_0->samples_0)[first_27]) = v_36[2U].x;
                    if(cols_7 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_27 + 1U]) = v_36[2U].y;
                    }
                }
                if(_S1368)
                {
                    uint first_28 = _S1360 + ((o_6 * _S1345 + 3U) * rows_8 + y_20) * tileCols_1 + 2U * x_19;
                    *(&(globalParams_0->samples_0)[first_28]) = v_36[3U].x;
                    if(cols_7 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_28 + 1U]) = v_36[3U].y;
                    }
                }
                if(_S1369)
                {
                    uint first_29 = _S1360 + ((o_6 * _S1345 + 4U) * rows_8 + y_20) * tileCols_1 + 2U * x_19;
                    *(&(globalParams_0->samples_0)[first_29]) = v_36[4U].x;
                    if(cols_7 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_29 + 1U]) = v_36[4U].y;
                    }
                }
                if(_S1370)
                {
                    uint first_30 = _S1360 + ((o_6 * _S1345 + 5U) * rows_8 + y_20) * tileCols_1 + 2U * x_19;
                    *(&(globalParams_0->samples_0)[first_30]) = v_36[5U].x;
                    if(cols_7 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_30 + 1U]) = v_36[5U].y;
                    }
                }
                n_13 = n_13 + 256U;
            }
            uint at_18 = at_17 + _S1345 * _S1358;
            o_6 = o_6 + 1U;
            at_17 = at_18;
        }
        depth_7 = depth_7 - int(1);
    }
    uint _S1376 = __ldg(&(&(globalParams_0->tiles_0)[_S1346])->lowShift_0);
    uint _S1377 = __ldg(&(&(globalParams_0->tiles_0)[_S1346])->depthStart_0[_S1352]);
    uint _S1378 = __ldg(&(&(globalParams_0->tiles_0)[_S1346])->lowStep_0);
    longlong _S1379 = longlong(_S1378);
    longlong _S1380 = 1LL << (_S1376 - 1U);
    n_12 = i_22;
    for(;;)
    {
        if(n_12 < (_S1353 * _S1355))
        {
        }
        else
        {
            break;
        }
        uint _S1381 = n_12 / _S1355;
        uint _S1382 = _S1377 + _S1381 * (_S1348 >> _S1352) + (_S1350 >> _S1352);
        uint _S1383 = n_12 % _S1355;
        *(&(globalParams_0->samples_0)[_S1382 + _S1383]) = int((longlong(*(&(globalParams_0->lows_0)[s_3->low_0 + n_12])) * _S1379 + _S1380) >> _S1376);
        n_12 = n_12 + 256U;
    }
    return;
}

static __device__ void coefficients_2(wavelet_strip_0 * s_4, uint i_23)
{
    uint n_14;
    uint _S1384 = s_4->components_1;
    uint _S1385 = s_4->tile_0;
    int _S1386 = __ldg(&(&(globalParams_0->tiles_0)[s_4->tile_0])->paddedCols_0);
    uint _S1387 = uint(_S1386);
    uint _S1388 = __ldg(&(&(globalParams_0->tiles_0)[_S1385])->classMix_0);
    uint _S1389 = s_4->index_0 * 128U;
    uint _S1390 = s_4->rows_1;
    uint _S1391 = s_4->depths_1;
    uint _S1392 = _S1384 * ((s_4->rows_1) >> (s_4->depths_1));
    uint _S1393 = s_4->cols_1;
    uint _S1394 = (s_4->cols_1) >> (s_4->depths_1);
    uint _S1395 = s_4->pair_0 + _S1392 * ((_S1394 + 1U) / 2U);
    int depth_8 = int(s_4->depths_1) - int(1);
    uint at_19 = _S1395;
    for(;;)
    {
        if(depth_8 >= int(0))
        {
        }
        else
        {
            break;
        }
        int _S1396 = depth_8 + int(1);
        uint rows_9 = _S1390 >> _S1396;
        uint cols_8 = _S1393 >> _S1396;
        uint tileCols_2 = _S1387 >> _S1396;
        uint left_14 = _S1389 >> _S1396;
        uint pairs_4 = (cols_8 + 1U) / 2U;
        uint _S1397 = rows_9 * pairs_4;
        uint _S1398 = __ldg(&(&(globalParams_0->tiles_0)[_S1385])->coefs_0);
        uint _S1399 = _S1398 + _S1384 * rows_9 * tileCols_2 + left_14;
        if(depth_8 == int(0))
        {
            int _S1400 = __ldg(&(&(globalParams_0->tiles_0)[_S1385])->classes_0);
            n_14 = 16U * uint(_S1400);
        }
        else
        {
            n_14 = 0U;
        }
        uint _S1401 = _S1388 + n_14;
        uint o_7 = 0U;
        for(;;)
        {
            if(o_7 < 3U)
            {
            }
            else
            {
                break;
            }
            uint _S1402 = __ldg(&(&(globalParams_0->tiles_0)[_S1385])->highStep_0[uint(int(2) * depth_8) + o_7 / 2U]);
            uint n_15 = i_23;
            for(;;)
            {
                if(n_15 < _S1397)
                {
                }
                else
                {
                    break;
                }
                uint y_21 = n_15 / pairs_4;
                uint x_20 = n_15 % pairs_4;
                FixedArray<int2 , 4>  v_37;
                int2  _S1403 = make_int2 (int(0));
                v_37[0U] = _S1403;
                bool _S1404 = 0U < _S1384;
                uint pair_15;
                if(_S1404)
                {
                    pair_15 = *(&(globalParams_0->levels_0)[at_19 + n_15]);
                }
                else
                {
                    pair_15 = 0U;
                }
                uint any_14 = 0U | pair_15;
                if(pair_15 != 0U)
                {
                    uint both_15 = uint(*(&(globalParams_0->contexts_0)[at_19 + n_15]));
                    *&((&v_37[0U])->x) = coefficient_0(pair_15 & 65535U, both_15 & 255U, _S1402);
                    *&((&v_37[0U])->y) = coefficient_0(pair_15 >> int(16), both_15 >> int(8), _S1402);
                }
                v_37[1U] = _S1403;
                bool _S1405 = 1U < _S1384;
                uint pair_16;
                if(_S1405)
                {
                    pair_16 = *(&(globalParams_0->levels_0)[at_19 + _S1397 + n_15]);
                }
                else
                {
                    pair_16 = 0U;
                }
                uint any_15 = any_14 | pair_16;
                if(pair_16 != 0U)
                {
                    uint both_16 = uint(*(&(globalParams_0->contexts_0)[at_19 + _S1397 + n_15]));
                    *&((&v_37[1U])->x) = coefficient_0(pair_16 & 65535U, both_16 & 255U, _S1402);
                    *&((&v_37[1U])->y) = coefficient_0(pair_16 >> int(16), both_16 >> int(8), _S1402);
                }
                v_37[2U] = _S1403;
                bool _S1406 = 2U < _S1384;
                uint pair_17;
                if(_S1406)
                {
                    pair_17 = *(&(globalParams_0->levels_0)[at_19 + 2U * _S1397 + n_15]);
                }
                else
                {
                    pair_17 = 0U;
                }
                uint any_16 = any_15 | pair_17;
                if(pair_17 != 0U)
                {
                    uint both_17 = uint(*(&(globalParams_0->contexts_0)[at_19 + 2U * _S1397 + n_15]));
                    *&((&v_37[2U])->x) = coefficient_0(pair_17 & 65535U, both_17 & 255U, _S1402);
                    *&((&v_37[2U])->y) = coefficient_0(pair_17 >> int(16), both_17 >> int(8), _S1402);
                }
                v_37[3U] = _S1403;
                bool _S1407 = 3U < _S1384;
                uint pair_18;
                if(_S1407)
                {
                    pair_18 = *(&(globalParams_0->levels_0)[at_19 + 3U * _S1397 + n_15]);
                }
                else
                {
                    pair_18 = 0U;
                }
                uint any_17 = any_16 | pair_18;
                if(pair_18 != 0U)
                {
                    uint both_18 = uint(*(&(globalParams_0->contexts_0)[at_19 + 3U * _S1397 + n_15]));
                    *&((&v_37[3U])->x) = coefficient_0(pair_18 & 65535U, both_18 & 255U, _S1402);
                    *&((&v_37[3U])->y) = coefficient_0(pair_18 >> int(16), both_18 >> int(8), _S1402);
                }
                bool _S1408;
                if(any_17 != 0U)
                {
                    _S1408 = _S1388 != 4294967295U;
                }
                else
                {
                    _S1408 = false;
                }
                bool _S1409;
                if(_S1408)
                {
                    _S1409 = depth_8 < int(3);
                }
                else
                {
                    _S1409 = false;
                }
                if(_S1409)
                {
                    uint _S1410 = __ldg(&(&(globalParams_0->tiles_0)[_S1385])->classMap_0);
                    int _S1411 = int(3) - depth_8;
                    uchar _S1412 = __ldg((&(globalParams_0->maps_0)[_S1410 + (y_21 >> _S1411) * (_S1387 / 16U) + ((left_14 + 2U * x_20) >> _S1411)]));
                    unmix_classes_2(&v_37, _S1401 + 16U * uint(_S1412));
                }
                if(_S1404)
                {
                    uint first_31 = _S1399 + (o_7 * _S1384 * rows_9 + y_21) * tileCols_2 + 2U * x_20;
                    *(&(globalParams_0->samples_0)[first_31]) = v_37[0U].x;
                    if(cols_8 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_31 + 1U]) = v_37[0U].y;
                    }
                }
                if(_S1405)
                {
                    uint first_32 = _S1399 + ((o_7 * _S1384 + 1U) * rows_9 + y_21) * tileCols_2 + 2U * x_20;
                    *(&(globalParams_0->samples_0)[first_32]) = v_37[1U].x;
                    if(cols_8 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_32 + 1U]) = v_37[1U].y;
                    }
                }
                if(_S1406)
                {
                    uint first_33 = _S1399 + ((o_7 * _S1384 + 2U) * rows_9 + y_21) * tileCols_2 + 2U * x_20;
                    *(&(globalParams_0->samples_0)[first_33]) = v_37[2U].x;
                    if(cols_8 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_33 + 1U]) = v_37[2U].y;
                    }
                }
                if(_S1407)
                {
                    uint first_34 = _S1399 + ((o_7 * _S1384 + 3U) * rows_9 + y_21) * tileCols_2 + 2U * x_20;
                    *(&(globalParams_0->samples_0)[first_34]) = v_37[3U].x;
                    if(cols_8 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_34 + 1U]) = v_37[3U].y;
                    }
                }
                n_15 = n_15 + 256U;
            }
            uint at_20 = at_19 + _S1384 * _S1397;
            o_7 = o_7 + 1U;
            at_19 = at_20;
        }
        depth_8 = depth_8 - int(1);
    }
    uint _S1413 = __ldg(&(&(globalParams_0->tiles_0)[_S1385])->lowShift_0);
    uint _S1414 = __ldg(&(&(globalParams_0->tiles_0)[_S1385])->depthStart_0[_S1391]);
    uint _S1415 = __ldg(&(&(globalParams_0->tiles_0)[_S1385])->lowStep_0);
    longlong _S1416 = longlong(_S1415);
    longlong _S1417 = 1LL << (_S1413 - 1U);
    n_14 = i_23;
    for(;;)
    {
        if(n_14 < (_S1392 * _S1394))
        {
        }
        else
        {
            break;
        }
        uint _S1418 = n_14 / _S1394;
        uint _S1419 = _S1414 + _S1418 * (_S1387 >> _S1391) + (_S1389 >> _S1391);
        uint _S1420 = n_14 % _S1394;
        *(&(globalParams_0->samples_0)[_S1419 + _S1420]) = int((longlong(*(&(globalParams_0->lows_0)[s_4->low_0 + n_14])) * _S1416 + _S1417) >> _S1413);
        n_14 = n_14 + 256U;
    }
    return;
}

static __device__ void coefficients_3(wavelet_strip_0 * s_5, uint i_24)
{
    uint n_16;
    uint _S1421 = s_5->components_1;
    uint _S1422 = s_5->tile_0;
    int _S1423 = __ldg(&(&(globalParams_0->tiles_0)[s_5->tile_0])->paddedCols_0);
    uint _S1424 = uint(_S1423);
    uint _S1425 = __ldg(&(&(globalParams_0->tiles_0)[_S1422])->classMix_0);
    uint _S1426 = s_5->index_0 * 128U;
    uint _S1427 = s_5->rows_1;
    uint _S1428 = s_5->depths_1;
    uint _S1429 = _S1421 * ((s_5->rows_1) >> (s_5->depths_1));
    uint _S1430 = s_5->cols_1;
    uint _S1431 = (s_5->cols_1) >> (s_5->depths_1);
    uint _S1432 = s_5->pair_0 + _S1429 * ((_S1431 + 1U) / 2U);
    int depth_9 = int(s_5->depths_1) - int(1);
    uint at_21 = _S1432;
    for(;;)
    {
        if(depth_9 >= int(0))
        {
        }
        else
        {
            break;
        }
        int _S1433 = depth_9 + int(1);
        uint rows_10 = _S1427 >> _S1433;
        uint cols_9 = _S1430 >> _S1433;
        uint tileCols_3 = _S1424 >> _S1433;
        uint left_15 = _S1426 >> _S1433;
        uint pairs_5 = (cols_9 + 1U) / 2U;
        uint _S1434 = rows_10 * pairs_5;
        uint _S1435 = __ldg(&(&(globalParams_0->tiles_0)[_S1422])->coefs_0);
        uint _S1436 = _S1435 + _S1421 * rows_10 * tileCols_3 + left_15;
        if(depth_9 == int(0))
        {
            int _S1437 = __ldg(&(&(globalParams_0->tiles_0)[_S1422])->classes_0);
            n_16 = 16U * uint(_S1437);
        }
        else
        {
            n_16 = 0U;
        }
        uint _S1438 = _S1425 + n_16;
        uint o_8 = 0U;
        for(;;)
        {
            if(o_8 < 3U)
            {
            }
            else
            {
                break;
            }
            uint _S1439 = __ldg(&(&(globalParams_0->tiles_0)[_S1422])->highStep_0[uint(int(2) * depth_9) + o_8 / 2U]);
            uint n_17 = i_24;
            for(;;)
            {
                if(n_17 < _S1434)
                {
                }
                else
                {
                    break;
                }
                uint y_22 = n_17 / pairs_5;
                uint x_21 = n_17 % pairs_5;
                FixedArray<int2 , 2>  v_38;
                int2  _S1440 = make_int2 (int(0));
                v_38[0U] = _S1440;
                bool _S1441 = 0U < _S1421;
                uint pair_19;
                if(_S1441)
                {
                    pair_19 = *(&(globalParams_0->levels_0)[at_21 + n_17]);
                }
                else
                {
                    pair_19 = 0U;
                }
                uint any_18 = 0U | pair_19;
                if(pair_19 != 0U)
                {
                    uint both_19 = uint(*(&(globalParams_0->contexts_0)[at_21 + n_17]));
                    *&((&v_38[0U])->x) = coefficient_0(pair_19 & 65535U, both_19 & 255U, _S1439);
                    *&((&v_38[0U])->y) = coefficient_0(pair_19 >> int(16), both_19 >> int(8), _S1439);
                }
                v_38[1U] = _S1440;
                bool _S1442 = 1U < _S1421;
                uint pair_20;
                if(_S1442)
                {
                    pair_20 = *(&(globalParams_0->levels_0)[at_21 + _S1434 + n_17]);
                }
                else
                {
                    pair_20 = 0U;
                }
                uint any_19 = any_18 | pair_20;
                if(pair_20 != 0U)
                {
                    uint both_20 = uint(*(&(globalParams_0->contexts_0)[at_21 + _S1434 + n_17]));
                    *&((&v_38[1U])->x) = coefficient_0(pair_20 & 65535U, both_20 & 255U, _S1439);
                    *&((&v_38[1U])->y) = coefficient_0(pair_20 >> int(16), both_20 >> int(8), _S1439);
                }
                bool _S1443;
                if(any_19 != 0U)
                {
                    _S1443 = _S1425 != 4294967295U;
                }
                else
                {
                    _S1443 = false;
                }
                bool _S1444;
                if(_S1443)
                {
                    _S1444 = depth_9 < int(3);
                }
                else
                {
                    _S1444 = false;
                }
                if(_S1444)
                {
                    uint _S1445 = __ldg(&(&(globalParams_0->tiles_0)[_S1422])->classMap_0);
                    int _S1446 = int(3) - depth_9;
                    uchar _S1447 = __ldg((&(globalParams_0->maps_0)[_S1445 + (y_22 >> _S1446) * (_S1424 / 16U) + ((left_15 + 2U * x_21) >> _S1446)]));
                    unmix_classes_3(&v_38, _S1438 + 16U * uint(_S1447));
                }
                if(_S1441)
                {
                    uint first_35 = _S1436 + (o_8 * _S1421 * rows_10 + y_22) * tileCols_3 + 2U * x_21;
                    *(&(globalParams_0->samples_0)[first_35]) = v_38[0U].x;
                    if(cols_9 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_35 + 1U]) = v_38[0U].y;
                    }
                }
                if(_S1442)
                {
                    uint first_36 = _S1436 + ((o_8 * _S1421 + 1U) * rows_10 + y_22) * tileCols_3 + 2U * x_21;
                    *(&(globalParams_0->samples_0)[first_36]) = v_38[1U].x;
                    if(cols_9 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_36 + 1U]) = v_38[1U].y;
                    }
                }
                n_17 = n_17 + 256U;
            }
            uint at_22 = at_21 + _S1421 * _S1434;
            o_8 = o_8 + 1U;
            at_21 = at_22;
        }
        depth_9 = depth_9 - int(1);
    }
    uint _S1448 = __ldg(&(&(globalParams_0->tiles_0)[_S1422])->lowShift_0);
    uint _S1449 = __ldg(&(&(globalParams_0->tiles_0)[_S1422])->depthStart_0[_S1428]);
    uint _S1450 = __ldg(&(&(globalParams_0->tiles_0)[_S1422])->lowStep_0);
    longlong _S1451 = longlong(_S1450);
    longlong _S1452 = 1LL << (_S1448 - 1U);
    n_16 = i_24;
    for(;;)
    {
        if(n_16 < (_S1429 * _S1431))
        {
        }
        else
        {
            break;
        }
        uint _S1453 = n_16 / _S1431;
        uint _S1454 = _S1449 + _S1453 * (_S1424 >> _S1428) + (_S1426 >> _S1428);
        uint _S1455 = n_16 % _S1431;
        *(&(globalParams_0->samples_0)[_S1454 + _S1455]) = int((longlong(*(&(globalParams_0->lows_0)[s_5->low_0 + n_16])) * _S1451 + _S1452) >> _S1448);
        n_16 = n_16 + 256U;
    }
    return;
}

static __device__ void coefficients_4(wavelet_strip_0 * s_6, uint i_25)
{
    uint n_18;
    uint _S1456 = s_6->components_1;
    uint _S1457 = s_6->tile_0;
    int _S1458 = __ldg(&(&(globalParams_0->tiles_0)[s_6->tile_0])->paddedCols_0);
    uint _S1459 = uint(_S1458);
    uint _S1460 = __ldg(&(&(globalParams_0->tiles_0)[_S1457])->classMix_0);
    uint _S1461 = s_6->index_0 * 128U;
    uint _S1462 = s_6->rows_1;
    uint _S1463 = s_6->depths_1;
    uint _S1464 = _S1456 * ((s_6->rows_1) >> (s_6->depths_1));
    uint _S1465 = s_6->cols_1;
    uint _S1466 = (s_6->cols_1) >> (s_6->depths_1);
    uint _S1467 = s_6->pair_0 + _S1464 * ((_S1466 + 1U) / 2U);
    int depth_10 = int(s_6->depths_1) - int(1);
    uint at_23 = _S1467;
    for(;;)
    {
        if(depth_10 >= int(0))
        {
        }
        else
        {
            break;
        }
        int _S1468 = depth_10 + int(1);
        uint rows_11 = _S1462 >> _S1468;
        uint cols_10 = _S1465 >> _S1468;
        uint tileCols_4 = _S1459 >> _S1468;
        uint left_16 = _S1461 >> _S1468;
        uint pairs_6 = (cols_10 + 1U) / 2U;
        uint _S1469 = rows_11 * pairs_6;
        uint _S1470 = __ldg(&(&(globalParams_0->tiles_0)[_S1457])->coefs_0);
        uint _S1471 = _S1470 + _S1456 * rows_11 * tileCols_4 + left_16;
        if(depth_10 == int(0))
        {
            int _S1472 = __ldg(&(&(globalParams_0->tiles_0)[_S1457])->classes_0);
            n_18 = 16U * uint(_S1472);
        }
        else
        {
            n_18 = 0U;
        }
        uint _S1473 = _S1460 + n_18;
        uint o_9 = 0U;
        for(;;)
        {
            if(o_9 < 3U)
            {
            }
            else
            {
                break;
            }
            uint _S1474 = __ldg(&(&(globalParams_0->tiles_0)[_S1457])->highStep_0[uint(int(2) * depth_10) + o_9 / 2U]);
            uint n_19 = i_25;
            for(;;)
            {
                if(n_19 < _S1469)
                {
                }
                else
                {
                    break;
                }
                uint y_23 = n_19 / pairs_6;
                uint x_22 = n_19 % pairs_6;
                FixedArray<int2 , 1>  v_39;
                v_39[0U] = make_int2 (int(0));
                bool _S1475 = 0U < _S1456;
                uint pair_21;
                if(_S1475)
                {
                    pair_21 = *(&(globalParams_0->levels_0)[at_23 + n_19]);
                }
                else
                {
                    pair_21 = 0U;
                }
                uint any_20 = 0U | pair_21;
                if(pair_21 != 0U)
                {
                    uint both_21 = uint(*(&(globalParams_0->contexts_0)[at_23 + n_19]));
                    *&((&v_39[0U])->x) = coefficient_0(pair_21 & 65535U, both_21 & 255U, _S1474);
                    *&((&v_39[0U])->y) = coefficient_0(pair_21 >> int(16), both_21 >> int(8), _S1474);
                }
                bool _S1476;
                if(any_20 != 0U)
                {
                    _S1476 = _S1460 != 4294967295U;
                }
                else
                {
                    _S1476 = false;
                }
                bool _S1477;
                if(_S1476)
                {
                    _S1477 = depth_10 < int(3);
                }
                else
                {
                    _S1477 = false;
                }
                if(_S1477)
                {
                    uint _S1478 = __ldg(&(&(globalParams_0->tiles_0)[_S1457])->classMap_0);
                    int _S1479 = int(3) - depth_10;
                    uchar _S1480 = __ldg((&(globalParams_0->maps_0)[_S1478 + (y_23 >> _S1479) * (_S1459 / 16U) + ((left_16 + 2U * x_22) >> _S1479)]));
                    unmix_classes_4(&v_39, _S1473 + 16U * uint(_S1480));
                }
                if(_S1475)
                {
                    uint first_37 = _S1471 + (o_9 * _S1456 * rows_11 + y_23) * tileCols_4 + 2U * x_22;
                    *(&(globalParams_0->samples_0)[first_37]) = v_39[0U].x;
                    if(cols_10 > 1U)
                    {
                        *(&(globalParams_0->samples_0)[first_37 + 1U]) = v_39[0U].y;
                    }
                }
                n_19 = n_19 + 256U;
            }
            uint at_24 = at_23 + _S1456 * _S1469;
            o_9 = o_9 + 1U;
            at_23 = at_24;
        }
        depth_10 = depth_10 - int(1);
    }
    uint _S1481 = __ldg(&(&(globalParams_0->tiles_0)[_S1457])->lowShift_0);
    uint _S1482 = __ldg(&(&(globalParams_0->tiles_0)[_S1457])->depthStart_0[_S1463]);
    uint _S1483 = __ldg(&(&(globalParams_0->tiles_0)[_S1457])->lowStep_0);
    longlong _S1484 = longlong(_S1483);
    longlong _S1485 = 1LL << (_S1481 - 1U);
    n_18 = i_25;
    for(;;)
    {
        if(n_18 < (_S1464 * _S1466))
        {
        }
        else
        {
            break;
        }
        uint _S1486 = n_18 / _S1466;
        uint _S1487 = _S1482 + _S1486 * (_S1459 >> _S1463) + (_S1461 >> _S1463);
        uint _S1488 = n_18 % _S1466;
        *(&(globalParams_0->samples_0)[_S1487 + _S1488]) = int((longlong(*(&(globalParams_0->lows_0)[s_6->low_0 + n_18])) * _S1484 + _S1485) >> _S1481);
        n_18 = n_18 + 256U;
    }
    return;
}

__device__ __shared__ FixedArray<uint, 176>  known_0;

static __device__ uint scale_at_0(uint of_0)
{
    return ((*&known_0)[of_0]) & 63U;
}

static __device__ uint peak_at_0(uint of_1)
{
    return ((*&known_0)[of_1]) >> int(6);
}

static __device__ uint helpers_0(uint component_6, uint subband_0)
{
    uint kind_1;
    if(subband_0 != 0U)
    {
        kind_1 = (subband_0 - 1U) % 3U;
    }
    else
    {
        kind_1 = 0U;
    }
    uint own_0 = component_6 * 22U + subband_0;
    bool _S1489;
    if(subband_0 > 3U)
    {
        _S1489 = (scale_at_0(own_0 - 3U)) != 0U;
    }
    else
    {
        _S1489 = false;
    }
    uint has_3;
    uint bits_0;
    if(_S1489)
    {
        uint bits_1 = 0U | (peak_at_0(own_0 - 3U));
        has_3 = 1U;
        bits_0 = bits_1;
    }
    else
    {
        has_3 = 0U;
        bits_0 = 0U;
    }
    if(component_6 > 0U)
    {
        _S1489 = (scale_at_0(own_0 - 22U)) != 0U;
    }
    else
    {
        _S1489 = false;
    }
    if(_S1489)
    {
        uint bits_2 = bits_0 | (peak_at_0(own_0 - 22U));
        has_3 = has_3 | 2U;
        bits_0 = bits_2;
    }
    if(component_6 > 1U)
    {
        _S1489 = (scale_at_0(own_0 - 44U)) != 0U;
    }
    else
    {
        _S1489 = false;
    }
    if(_S1489)
    {
        uint bits_3 = bits_0 | (peak_at_0(own_0 - 44U));
        has_3 = has_3 | 4U;
        bits_0 = bits_3;
    }
    if(kind_1 > 0U)
    {
        _S1489 = (scale_at_0(own_0 - 1U)) != 0U;
    }
    else
    {
        _S1489 = false;
    }
    if(_S1489)
    {
        uint bits_4 = bits_0 | (peak_at_0(own_0 - 1U));
        has_3 = has_3 | 8U;
        bits_0 = bits_4;
    }
    if(kind_1 > 1U)
    {
        _S1489 = (scale_at_0(own_0 - 2U)) != 0U;
    }
    else
    {
        _S1489 = false;
    }
    if(_S1489)
    {
        uint has_4 = has_3 | 16U;
        bits_0 = bits_0 | (peak_at_0(own_0 - 2U));
        has_3 = has_4;
    }
    if(bits_0 > 1023U)
    {
        kind_1 = has_3 | 32U;
    }
    else
    {
        kind_1 = has_3;
    }
    return kind_1;
}

struct strip_band_0
{
    uint rows_12;
    uint half_2;
    uint keep_0;
    uint area_8;
    uint at_25;
};

static __device__ uint halvings_of_0(wavelet_strip_0 * s_7, uint subband_1)
{
    uint _S1490 = s_7->depths_1;
    uint _S1491;
    if(subband_1 != 0U)
    {
        _S1491 = (U32_min(((subband_1 - 1U) / 3U), (_S1490)));
    }
    else
    {
        _S1491 = 0U;
    }
    return _S1490 - _S1491;
}

__device__ __shared__ FixedArray<uint, 22>  first_38;

static __device__ strip_band_0 band_of_0(uint lane_2, wavelet_strip_0 * s_8, uint component_7, uint subband_2)
{
    uint _S1492 = halvings_of_0(s_8, subband_2);
    uint cols_11 = (s_8->cols_1) >> _S1492;
    strip_band_0 h_4;
    (&h_4)->rows_12 = (s_8->rows_1) >> _S1492;
    (&h_4)->half_2 = (cols_11 + 1U) / 2U;
    uint _S1493 = 2U * lane_2;
    int _S1494;
    if(_S1493 < cols_11)
    {
        _S1494 = int(32767);
    }
    else
    {
        _S1494 = int(0);
    }
    int _S1495;
    if((_S1493 + 1U) < cols_11)
    {
        _S1495 = int(2147418112);
    }
    else
    {
        _S1495 = int(0);
    }
    (&h_4)->keep_0 = uint(_S1494 | _S1495);
    uint _S1496 = (&h_4)->rows_12 * (&h_4)->half_2;
    (&h_4)->area_8 = _S1496;
    (&h_4)->at_25 = s_8->pair_0 + (*&first_38)[subband_2] + component_7 * _S1496;
    return h_4;
}

struct sign_weights_0
{
    FixedArray<uint, 5>  w_17;
    int left_17;
    int right_1;
};

static __device__ sign_weights_0 read_sign_weights_0(bit_stream_0 * d_7, uint depth_11, uint area_9, uint component_8, uint subband_3, uint past_0)
{
    bool _S1497;
    int _S1498;
    bool _S1499;
    bool _S1500;
    uint _S1501 = ((U32_min((depth_11 - (subband_3 + 2U) / 3U), (3U))) * 3U + (subband_3 - 1U) % 3U) * 21U;
    int e_123 = (int(scale_at_0(component_8 * 22U + subband_3)) - int(34)) >> int(1);
    FixedArray<int, 21>  w_18;
    char _S1502 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501]);
    w_18[0U] = int(_S1502);
    char _S1503 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 1U]);
    w_18[1U] = int(_S1503);
    char _S1504 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 2U]);
    w_18[2U] = int(_S1504);
    char _S1505 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 3U]);
    w_18[3U] = int(_S1505);
    char _S1506 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 4U]);
    w_18[4U] = int(_S1506);
    char _S1507 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 5U]);
    w_18[5U] = int(_S1507);
    char _S1508 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 6U]);
    w_18[6U] = int(_S1508);
    char _S1509 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 7U]);
    w_18[7U] = int(_S1509);
    char _S1510 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 8U]);
    w_18[8U] = int(_S1510);
    char _S1511 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 9U]);
    w_18[9U] = int(_S1511);
    char _S1512 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 10U]);
    w_18[10U] = int(_S1512);
    char _S1513 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 11U]);
    w_18[11U] = int(_S1513);
    char _S1514 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 12U]);
    w_18[12U] = int(_S1514);
    char _S1515 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 13U]);
    w_18[13U] = int(_S1515);
    char _S1516 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 14U]);
    w_18[14U] = int(_S1516);
    char _S1517 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 15U]);
    w_18[15U] = int(_S1517);
    char _S1518 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 16U]);
    w_18[16U] = int(_S1518);
    char _S1519 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 17U]);
    w_18[17U] = int(_S1519);
    char _S1520 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 18U]);
    w_18[18U] = int(_S1520);
    char _S1521 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 19U]);
    w_18[19U] = int(_S1521);
    char _S1522 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->signs_0[_S1501 + 20U]);
    w_18[20U] = int(_S1522);
    uint _S1523;
    if(e_123 < int(0))
    {
        _S1523 = area_9 >> (- e_123);
    }
    else
    {
        _S1523 = area_9 << e_123;
    }
    bool _S1524;
    if(_S1523 >= 256U)
    {
        uint _S1525 = d_7->raw_0;
        d_7->raw_0 = d_7->raw_0 + 1U;
        _S1524 = ((raw_window_0(_S1525)) & 1U) != 0U;
    }
    else
    {
        _S1524 = false;
    }
    if(_S1524)
    {
        for(;;)
        {
            for(;;)
            {
                for(;;)
                {
                    bool _S1526 = ((past_0 >> 0U) & 1U) == 0U;
                    _S1497 = _S1526;
                    if(_S1526)
                    {
                        break;
                    }
                    uint p_22 = raw_window_0(d_7->raw_0);
                    uint n_20 = (U32_firstbitlow((p_22 | 64U)));
                    uint _S1527 = 1U << n_20;
                    uint _S1528 = 2U * n_20;
                    uint x_23 = (((_S1527 | ((p_22 >> (n_20 + 1U)) & (_S1527 - 1U))) - 1U) << int(3)) | ((p_22 >> (_S1528 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1528 + 4U);
                    int _S1529 = w_18[0U];
                    if((x_23 & 1U) != 0U)
                    {
                        _S1498 = - int(x_23 / 2U) - int(1);
                    }
                    else
                    {
                        _S1498 = int(x_23 / 2U);
                    }
                    w_18[0U] = clamp_1(_S1529 + _S1498, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1497)
                    {
                        break;
                    }
                    uint p_23 = raw_window_0(d_7->raw_0);
                    uint n_21 = (U32_firstbitlow((p_23 | 64U)));
                    uint _S1530 = 1U << n_21;
                    uint _S1531 = 2U * n_21;
                    uint x_24 = (((_S1530 | ((p_23 >> (n_21 + 1U)) & (_S1530 - 1U))) - 1U) << int(3)) | ((p_23 >> (_S1531 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1531 + 4U);
                    int _S1532 = w_18[1U];
                    if((x_24 & 1U) != 0U)
                    {
                        _S1498 = - int(x_24 / 2U) - int(1);
                    }
                    else
                    {
                        _S1498 = int(x_24 / 2U);
                    }
                    w_18[1U] = clamp_1(_S1532 + _S1498, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1497)
                    {
                        break;
                    }
                    uint p_24 = raw_window_0(d_7->raw_0);
                    uint n_22 = (U32_firstbitlow((p_24 | 64U)));
                    uint _S1533 = 1U << n_22;
                    uint _S1534 = 2U * n_22;
                    uint x_25 = (((_S1533 | ((p_24 >> (n_22 + 1U)) & (_S1533 - 1U))) - 1U) << int(3)) | ((p_24 >> (_S1534 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1534 + 4U);
                    int _S1535 = w_18[2U];
                    if((x_25 & 1U) != 0U)
                    {
                        _S1498 = - int(x_25 / 2U) - int(1);
                    }
                    else
                    {
                        _S1498 = int(x_25 / 2U);
                    }
                    w_18[2U] = clamp_1(_S1535 + _S1498, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1497)
                    {
                        break;
                    }
                    uint p_25 = raw_window_0(d_7->raw_0);
                    uint n_23 = (U32_firstbitlow((p_25 | 64U)));
                    uint _S1536 = 1U << n_23;
                    uint _S1537 = 2U * n_23;
                    uint x_26 = (((_S1536 | ((p_25 >> (n_23 + 1U)) & (_S1536 - 1U))) - 1U) << int(3)) | ((p_25 >> (_S1537 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1537 + 4U);
                    int _S1538 = w_18[3U];
                    if((x_26 & 1U) != 0U)
                    {
                        _S1498 = - int(x_26 / 2U) - int(1);
                    }
                    else
                    {
                        _S1498 = int(x_26 / 2U);
                    }
                    w_18[3U] = clamp_1(_S1538 + _S1498, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1497)
                    {
                        break;
                    }
                    uint p_26 = raw_window_0(d_7->raw_0);
                    uint n_24 = (U32_firstbitlow((p_26 | 64U)));
                    uint _S1539 = 1U << n_24;
                    uint _S1540 = 2U * n_24;
                    uint x_27 = (((_S1539 | ((p_26 >> (n_24 + 1U)) & (_S1539 - 1U))) - 1U) << int(3)) | ((p_26 >> (_S1540 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1540 + 4U);
                    int _S1541 = w_18[4U];
                    if((x_27 & 1U) != 0U)
                    {
                        _S1498 = - int(x_27 / 2U) - int(1);
                    }
                    else
                    {
                        _S1498 = int(x_27 / 2U);
                    }
                    w_18[4U] = clamp_1(_S1541 + _S1498, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    bool _S1542 = ((past_0 >> 1U) & 1U) == 0U;
                    _S1499 = _S1542;
                    if(_S1542)
                    {
                        break;
                    }
                    uint p_27 = raw_window_0(d_7->raw_0);
                    uint n_25 = (U32_firstbitlow((p_27 | 64U)));
                    uint _S1543 = 1U << n_25;
                    uint _S1544 = 2U * n_25;
                    uint x_28 = (((_S1543 | ((p_27 >> (n_25 + 1U)) & (_S1543 - 1U))) - 1U) << int(3)) | ((p_27 >> (_S1544 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1544 + 4U);
                    int _S1545 = w_18[5U];
                    if((x_28 & 1U) != 0U)
                    {
                        _S1498 = - int(x_28 / 2U) - int(1);
                    }
                    else
                    {
                        _S1498 = int(x_28 / 2U);
                    }
                    w_18[5U] = clamp_1(_S1545 + _S1498, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1499)
                    {
                        break;
                    }
                    uint p_28 = raw_window_0(d_7->raw_0);
                    uint n_26 = (U32_firstbitlow((p_28 | 64U)));
                    uint _S1546 = 1U << n_26;
                    uint _S1547 = 2U * n_26;
                    uint x_29 = (((_S1546 | ((p_28 >> (n_26 + 1U)) & (_S1546 - 1U))) - 1U) << int(3)) | ((p_28 >> (_S1547 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1547 + 4U);
                    int _S1548 = w_18[6U];
                    if((x_29 & 1U) != 0U)
                    {
                        _S1498 = - int(x_29 / 2U) - int(1);
                    }
                    else
                    {
                        _S1498 = int(x_29 / 2U);
                    }
                    w_18[6U] = clamp_1(_S1548 + _S1498, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1499)
                    {
                        break;
                    }
                    uint p_29 = raw_window_0(d_7->raw_0);
                    uint n_27 = (U32_firstbitlow((p_29 | 64U)));
                    uint _S1549 = 1U << n_27;
                    uint _S1550 = 2U * n_27;
                    uint x_30 = (((_S1549 | ((p_29 >> (n_27 + 1U)) & (_S1549 - 1U))) - 1U) << int(3)) | ((p_29 >> (_S1550 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1550 + 4U);
                    int _S1551 = w_18[7U];
                    if((x_30 & 1U) != 0U)
                    {
                        _S1498 = - int(x_30 / 2U) - int(1);
                    }
                    else
                    {
                        _S1498 = int(x_30 / 2U);
                    }
                    w_18[7U] = clamp_1(_S1551 + _S1498, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1499)
                    {
                        break;
                    }
                    uint p_30 = raw_window_0(d_7->raw_0);
                    uint n_28 = (U32_firstbitlow((p_30 | 64U)));
                    uint _S1552 = 1U << n_28;
                    uint _S1553 = 2U * n_28;
                    uint x_31 = (((_S1552 | ((p_30 >> (n_28 + 1U)) & (_S1552 - 1U))) - 1U) << int(3)) | ((p_30 >> (_S1553 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1553 + 4U);
                    int _S1554 = w_18[8U];
                    if((x_31 & 1U) != 0U)
                    {
                        _S1498 = - int(x_31 / 2U) - int(1);
                    }
                    else
                    {
                        _S1498 = int(x_31 / 2U);
                    }
                    w_18[8U] = clamp_1(_S1554 + _S1498, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1499)
                    {
                        break;
                    }
                    uint p_31 = raw_window_0(d_7->raw_0);
                    uint n_29 = (U32_firstbitlow((p_31 | 64U)));
                    uint _S1555 = 1U << n_29;
                    uint _S1556 = 2U * n_29;
                    uint x_32 = (((_S1555 | ((p_31 >> (n_29 + 1U)) & (_S1555 - 1U))) - 1U) << int(3)) | ((p_31 >> (_S1556 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1556 + 4U);
                    int _S1557 = w_18[9U];
                    if((x_32 & 1U) != 0U)
                    {
                        _S1498 = - int(x_32 / 2U) - int(1);
                    }
                    else
                    {
                        _S1498 = int(x_32 / 2U);
                    }
                    w_18[9U] = clamp_1(_S1557 + _S1498, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    bool _S1558 = ((past_0 >> 2U) & 1U) == 0U;
                    _S1500 = _S1558;
                    if(_S1558)
                    {
                        break;
                    }
                    uint p_32 = raw_window_0(d_7->raw_0);
                    uint n_30 = (U32_firstbitlow((p_32 | 64U)));
                    uint _S1559 = 1U << n_30;
                    uint _S1560 = 2U * n_30;
                    uint x_33 = (((_S1559 | ((p_32 >> (n_30 + 1U)) & (_S1559 - 1U))) - 1U) << int(3)) | ((p_32 >> (_S1560 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1560 + 4U);
                    int _S1561 = w_18[10U];
                    if((x_33 & 1U) != 0U)
                    {
                        _S1498 = - int(x_33 / 2U) - int(1);
                    }
                    else
                    {
                        _S1498 = int(x_33 / 2U);
                    }
                    w_18[10U] = clamp_1(_S1561 + _S1498, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1500)
                    {
                        break;
                    }
                    uint p_33 = raw_window_0(d_7->raw_0);
                    uint n_31 = (U32_firstbitlow((p_33 | 64U)));
                    uint _S1562 = 1U << n_31;
                    uint _S1563 = 2U * n_31;
                    uint x_34 = (((_S1562 | ((p_33 >> (n_31 + 1U)) & (_S1562 - 1U))) - 1U) << int(3)) | ((p_33 >> (_S1563 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1563 + 4U);
                    int _S1564 = w_18[11U];
                    if((x_34 & 1U) != 0U)
                    {
                        _S1498 = - int(x_34 / 2U) - int(1);
                    }
                    else
                    {
                        _S1498 = int(x_34 / 2U);
                    }
                    w_18[11U] = clamp_1(_S1564 + _S1498, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1500)
                    {
                        break;
                    }
                    uint p_34 = raw_window_0(d_7->raw_0);
                    uint n_32 = (U32_firstbitlow((p_34 | 64U)));
                    uint _S1565 = 1U << n_32;
                    uint _S1566 = 2U * n_32;
                    uint x_35 = (((_S1565 | ((p_34 >> (n_32 + 1U)) & (_S1565 - 1U))) - 1U) << int(3)) | ((p_34 >> (_S1566 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1566 + 4U);
                    int _S1567 = w_18[12U];
                    if((x_35 & 1U) != 0U)
                    {
                        _S1498 = - int(x_35 / 2U) - int(1);
                    }
                    else
                    {
                        _S1498 = int(x_35 / 2U);
                    }
                    w_18[12U] = clamp_1(_S1567 + _S1498, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1500)
                    {
                        break;
                    }
                    uint p_35 = raw_window_0(d_7->raw_0);
                    uint n_33 = (U32_firstbitlow((p_35 | 64U)));
                    uint _S1568 = 1U << n_33;
                    uint _S1569 = 2U * n_33;
                    uint x_36 = (((_S1568 | ((p_35 >> (n_33 + 1U)) & (_S1568 - 1U))) - 1U) << int(3)) | ((p_35 >> (_S1569 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1569 + 4U);
                    int _S1570 = w_18[13U];
                    if((x_36 & 1U) != 0U)
                    {
                        _S1498 = - int(x_36 / 2U) - int(1);
                    }
                    else
                    {
                        _S1498 = int(x_36 / 2U);
                    }
                    w_18[13U] = clamp_1(_S1570 + _S1498, int(-127), int(127));
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(_S1500)
                    {
                        break;
                    }
                    uint p_36 = raw_window_0(d_7->raw_0);
                    uint n_34 = (U32_firstbitlow((p_36 | 64U)));
                    uint _S1571 = 1U << n_34;
                    uint _S1572 = 2U * n_34;
                    uint x_37 = (((_S1571 | ((p_36 >> (n_34 + 1U)) & (_S1571 - 1U))) - 1U) << int(3)) | ((p_36 >> (_S1572 + 1U)) & 7U);
                    d_7->raw_0 = d_7->raw_0 + (_S1572 + 4U);
                    int _S1573 = w_18[14U];
                    if((x_37 & 1U) != 0U)
                    {
                        _S1498 = - int(x_37 / 2U) - int(1);
                    }
                    else
                    {
                        _S1498 = int(x_37 / 2U);
                    }
                    w_18[14U] = clamp_1(_S1573 + _S1498, int(-127), int(127));
                    break;
                }
                break;
            }
            uint p_37 = raw_window_0(d_7->raw_0);
            uint n_35 = (U32_firstbitlow((p_37 | 64U)));
            uint _S1574 = 1U << n_35;
            uint _S1575 = 2U * n_35;
            uint x_38 = (((_S1574 | ((p_37 >> (n_35 + 1U)) & (_S1574 - 1U))) - 1U) << int(3)) | ((p_37 >> (_S1575 + 1U)) & 7U);
            d_7->raw_0 = d_7->raw_0 + (_S1575 + 4U);
            int _S1576 = w_18[15U];
            if((x_38 & 1U) != 0U)
            {
                _S1498 = - int(x_38 / 2U) - int(1);
            }
            else
            {
                _S1498 = int(x_38 / 2U);
            }
            w_18[15U] = clamp_1(_S1576 + _S1498, int(-127), int(127));
            uint p_38 = raw_window_0(d_7->raw_0);
            uint n_36 = (U32_firstbitlow((p_38 | 64U)));
            uint _S1577 = 1U << n_36;
            uint _S1578 = 2U * n_36;
            uint x_39 = (((_S1577 | ((p_38 >> (n_36 + 1U)) & (_S1577 - 1U))) - 1U) << int(3)) | ((p_38 >> (_S1578 + 1U)) & 7U);
            d_7->raw_0 = d_7->raw_0 + (_S1578 + 4U);
            int _S1579 = w_18[16U];
            if((x_39 & 1U) != 0U)
            {
                _S1498 = - int(x_39 / 2U) - int(1);
            }
            else
            {
                _S1498 = int(x_39 / 2U);
            }
            w_18[16U] = clamp_1(_S1579 + _S1498, int(-127), int(127));
            uint p_39 = raw_window_0(d_7->raw_0);
            uint n_37 = (U32_firstbitlow((p_39 | 64U)));
            uint _S1580 = 1U << n_37;
            uint _S1581 = 2U * n_37;
            uint x_40 = (((_S1580 | ((p_39 >> (n_37 + 1U)) & (_S1580 - 1U))) - 1U) << int(3)) | ((p_39 >> (_S1581 + 1U)) & 7U);
            d_7->raw_0 = d_7->raw_0 + (_S1581 + 4U);
            int _S1582 = w_18[17U];
            if((x_40 & 1U) != 0U)
            {
                _S1498 = - int(x_40 / 2U) - int(1);
            }
            else
            {
                _S1498 = int(x_40 / 2U);
            }
            w_18[17U] = clamp_1(_S1582 + _S1498, int(-127), int(127));
            uint p_40 = raw_window_0(d_7->raw_0);
            uint n_38 = (U32_firstbitlow((p_40 | 64U)));
            uint _S1583 = 1U << n_38;
            uint _S1584 = 2U * n_38;
            uint x_41 = (((_S1583 | ((p_40 >> (n_38 + 1U)) & (_S1583 - 1U))) - 1U) << int(3)) | ((p_40 >> (_S1584 + 1U)) & 7U);
            d_7->raw_0 = d_7->raw_0 + (_S1584 + 4U);
            int _S1585 = w_18[18U];
            if((x_41 & 1U) != 0U)
            {
                _S1498 = - int(x_41 / 2U) - int(1);
            }
            else
            {
                _S1498 = int(x_41 / 2U);
            }
            w_18[18U] = clamp_1(_S1585 + _S1498, int(-127), int(127));
            uint p_41 = raw_window_0(d_7->raw_0);
            uint n_39 = (U32_firstbitlow((p_41 | 64U)));
            uint _S1586 = 1U << n_39;
            uint _S1587 = 2U * n_39;
            uint x_42 = (((_S1586 | ((p_41 >> (n_39 + 1U)) & (_S1586 - 1U))) - 1U) << int(3)) | ((p_41 >> (_S1587 + 1U)) & 7U);
            d_7->raw_0 = d_7->raw_0 + (_S1587 + 4U);
            int _S1588 = w_18[19U];
            if((x_42 & 1U) != 0U)
            {
                _S1498 = - int(x_42 / 2U) - int(1);
            }
            else
            {
                _S1498 = int(x_42 / 2U);
            }
            w_18[19U] = clamp_1(_S1588 + _S1498, int(-127), int(127));
            uint p_42 = raw_window_0(d_7->raw_0);
            uint n_40 = (U32_firstbitlow((p_42 | 64U)));
            uint _S1589 = 1U << n_40;
            uint _S1590 = 2U * n_40;
            uint x_43 = (((_S1589 | ((p_42 >> (n_40 + 1U)) & (_S1589 - 1U))) - 1U) << int(3)) | ((p_42 >> (_S1590 + 1U)) & 7U);
            d_7->raw_0 = d_7->raw_0 + (_S1590 + 4U);
            int _S1591 = w_18[20U];
            if((x_43 & 1U) != 0U)
            {
                _S1498 = - int(x_43 / 2U) - int(1);
            }
            else
            {
                _S1498 = int(x_43 / 2U);
            }
            w_18[20U] = clamp_1(_S1591 + _S1498, int(-127), int(127));
            break;
        }
    }
    sign_weights_0 t_6;
    (&t_6)->w_17[0U] = ((uint((w_18[0U]) & int(255)) | (uint((w_18[5U]) & int(255)) << int(8))) | (uint((w_18[10U]) & int(255)) << int(16))) | (uint(w_18[15U]) << int(24));
    (&t_6)->w_17[1U] = ((uint((w_18[1U]) & int(255)) | (uint((w_18[6U]) & int(255)) << int(8))) | (uint((w_18[11U]) & int(255)) << int(16))) | (uint(w_18[16U]) << int(24));
    (&t_6)->w_17[2U] = ((uint((w_18[2U]) & int(255)) | (uint((w_18[7U]) & int(255)) << int(8))) | (uint((w_18[12U]) & int(255)) << int(16))) | (uint(w_18[17U]) << int(24));
    (&t_6)->w_17[3U] = ((uint((w_18[3U]) & int(255)) | (uint((w_18[8U]) & int(255)) << int(8))) | (uint((w_18[13U]) & int(255)) << int(16))) | (uint(w_18[18U]) << int(24));
    (&t_6)->w_17[4U] = ((uint((w_18[4U]) & int(255)) | (uint((w_18[9U]) & int(255)) << int(8))) | (uint((w_18[14U]) & int(255)) << int(16))) | 0U;
    (&t_6)->left_17 = w_18[int(19)];
    (&t_6)->right_1 = w_18[int(20)];
    return t_6;
}

static __device__ uint scale_of_0(uint component_9, uint subband_4, bool there_0)
{
    uint _S1592;
    if(there_0)
    {
        _S1592 = scale_at_0(component_9 * 22U + subband_4);
    }
    else
    {
        _S1592 = 0U;
    }
    return _S1592;
}

static __device__ uint scaled_weight_0(uint w_19, int h_5)
{
    ulonglong _S1593 = ulonglong(w_19);
    int _S1594;
    if((h_5 & int(1)) != int(0))
    {
        _S1594 = int(46341);
    }
    else
    {
        _S1594 = int(32768);
    }
    ulonglong v_40 = _S1593 * ulonglong(_S1594);
    int s_9 = int(21) - (h_5 >> int(1));
    ulonglong r_43;
    if(s_9 > int(0))
    {
        r_43 = (v_40 + (1ULL << (s_9 - int(1)))) >> s_9;
    }
    else
    {
        r_43 = v_40 << (- s_9);
    }
    uint _S1595;
    if(r_43 < 4000000ULL)
    {
        _S1595 = uint(r_43);
    }
    else
    {
        _S1595 = 4000000U;
    }
    return _S1595;
}

static __device__ uint weight_of_0(uint i_26, uint depths_2, uint component_10, uint subband_5)
{
    bool _S1596 = subband_5 != 0U;
    uint kind_2;
    if(_S1596)
    {
        kind_2 = (subband_5 - 1U) % 3U;
    }
    else
    {
        kind_2 = 0U;
    }
    uint row_10;
    if(_S1596)
    {
        row_10 = 1U + kind_2 * 3U + (U32_min((depths_2 - (subband_5 + 2U) / 3U), (2U)));
    }
    else
    {
        row_10 = 0U;
    }
    uint first_39 = row_10 * 29U;
    int own_1 = int(scale_at_0(component_10 * 22U + subband_5));
    uint other_0;
    if(i_26 < 15U)
    {
        if(i_26 < 3U)
        {
            other_0 = scale_of_0(component_10, subband_5 - 3U, subband_5 > 3U);
        }
        else
        {
            if(i_26 < 7U)
            {
                kind_2 = scale_of_0(component_10 - 1U, subband_5, component_10 > 0U);
            }
            else
            {
                if(i_26 < 9U)
                {
                    kind_2 = scale_of_0(component_10 - 2U, subband_5, component_10 > 1U);
                }
                else
                {
                    if(i_26 < 12U)
                    {
                        kind_2 = scale_of_0(component_10, subband_5 - 1U, kind_2 > 0U);
                    }
                    else
                    {
                        kind_2 = scale_of_0(component_10, subband_5 - 2U, kind_2 > 1U);
                    }
                }
            }
            other_0 = kind_2;
        }
        uint _S1597 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->weights_0[first_39 + 2U + i_26]);
        if(other_0 != 0U)
        {
            kind_2 = (U32_min((scaled_weight_0(_S1597, own_1 - int(other_0))), (65535U)));
        }
        else
        {
            kind_2 = 0U;
        }
        return kind_2;
    }
    if(i_26 <= 16U)
    {
        bool _S1598 = i_26 == 15U;
        if(_S1598)
        {
            other_0 = first_39;
        }
        else
        {
            other_0 = first_39 + 22U;
        }
        int _S1599;
        if(_S1598)
        {
            _S1599 = int(1);
        }
        else
        {
            _S1599 = int(0);
        }
        uint _S1600 = uint(_S1599);
        uint _S1601 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->weights_0[other_0]);
        uint _S1602 = _S1600 + scaled_weight_0(_S1601, int(0));
        uint _S1603 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->weights_0[other_0 + 1U]);
        return _S1602 + scaled_weight_0(_S1603, own_1 - int(34));
    }
    if(i_26 == 17U)
    {
        uint _S1604 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->weights_0[first_39 + 21U]);
        return (U32_min(((_S1604 + 512U) >> int(10)), (1023U)));
    }
    if(i_26 < 27U)
    {
        if(i_26 < 22U)
        {
            other_0 = 17U + i_26 - 18U;
        }
        else
        {
            other_0 = 24U + i_26 - 22U;
        }
        uint _S1605 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->weights_0[first_39 + other_0]);
        return (U32_min(((_S1605 + 32U) >> int(6)), (65535U)));
    }
    return 0U;
}

static __device__ int2  min_0(int2  x_44, int2  y_24)
{
    int2  result_2;
    int i_27 = int(0);
    for(;;)
    {
        if(i_27 < int(2))
        {
        }
        else
        {
            break;
        }
        *_slang_vector_get_element_ptr(&result_2, i_27) = (I32_min((_slang_vector_get_element(x_44, i_27)), (_slang_vector_get_element(y_24, i_27))));
        i_27 = i_27 + int(1);
    }
    return result_2;
}

static __device__ uint2  near_of_0(uint pair_22, uint at_26)
{
    int2  m_0 = min_0(make_int2 (int(pair_22 & 32767U), int((pair_22 >> int(16)) & 32767U)), make_int2 (int(16)));
    int _S1606;
    if((pair_22 & 32768U) != 0U)
    {
        _S1606 = - m_0.x;
    }
    else
    {
        _S1606 = m_0.x;
    }
    int _S1607;
    if((pair_22 & 2147483648U) != 0U)
    {
        _S1607 = - m_0.y;
    }
    else
    {
        _S1607 = m_0.y;
    }
    int2  n_41 = make_int2 (_S1606, _S1607);
    uint2  _S1608 = make_uint2 ((uint)n_41.x, (uint)n_41.y);
    return (_S1608 & make_uint2 (255U)) << make_uint2 (8U * at_26);
}

static __device__ uint low_116(uint pair_23)
{
    return pair_23 & 65535U;
}

static __device__ uint high_95(uint pair_24)
{
    return pair_24 >> int(16);
}

static __device__ uint clipped_0(uint pair_25)
{
    return (U32_min((low_116(pair_25)), (1023U))) | ((U32_min((high_95(pair_25)), (1023U))) << int(16));
}

static __device__ uint side_1(uint v_41, uint lane_3, int n_42)
{
    int from_8 = int(lane_3) + n_42;
    uint got_2 = (__shfl_sync(0xffffffffu, (v_41), (uint(from_8) & 31U)));
    bool _S1609;
    if(from_8 < int(0))
    {
        _S1609 = true;
    }
    else
    {
        _S1609 = from_8 > int(31);
    }
    uint _S1610;
    if(_S1609)
    {
        _S1610 = 0U;
    }
    else
    {
        _S1610 = got_2;
    }
    return _S1610;
}

static __device__ uint weigh_0(uint w_20, uint i_28, uint v_42)
{
    uint _S1611 = (__shfl_sync(0xffffffffu, (w_20), (i_28)));
    return _S1611 * v_42;
}

static __device__ uint beside_0(uint left_18, uint v_43, uint right_2)
{
    return high_95(left_18) + high_95(v_43) + ((v_43 + right_2) << int(16));
}

static __device__ uint beside_1(uint v_44, uint lane_4)
{
    uint _S1612 = side_1(v_44, lane_4, int(-1));
    uint _S1613 = side_1(v_44, lane_4, int(1));
    return beside_0(_S1612, v_44, _S1613);
}

static __device__ int dot4_0(uint a_40, uint b_39, int c_12)
{
    return c_12 + (int(a_40 << int(24)) >> int(24)) * (int(b_39 << int(24)) >> int(24)) + (int(a_40 << int(16)) >> int(24)) * (int(b_39 << int(16)) >> int(24)) + (int(a_40 << int(8)) >> int(24)) * (int(b_39 << int(8)) >> int(24)) + (int(a_40 << int(0)) >> int(24)) * (int(b_39 << int(0)) >> int(24));
}

static __device__ bool read_sign_0(bit_stream_0 * d_8, int sum_22, uint level_1, uint context_7, uint sure_0, uint scale_1)
{
    int _S1614 = (sum_22 << int(16)) >> int(16);
    uint _S1615 = (U32_min((4U * uint((I32_abs((_S1614))))), (65535U)));
    uint _S1616 = (__shfl_sync(0xffffffffu, (scale_1), (context_7 & 31U)));
    int _S1617;
    if((context_7 & 32U) != 0U)
    {
        _S1617 = int(16);
    }
    else
    {
        _S1617 = int(0);
    }
    uint _S1618 = (__shfl_sync(0xffffffffu, (sure_0), ((U32_min(((_S1615 * ((((U32_min((level_1), (64U))) << int(9)) * ((_S1616 >> _S1617) & 65535U)) >> int(16))) >> int(16)), (31U))))));
    bool _S1619 = level_1 != 0U;
    bool wrong_0 = read_choices_0(d_8, _S1618, _S1619);
    bool _S1620;
    if(_S1619)
    {
        _S1620 = wrong_0 != (_S1614 < int(0));
    }
    else
    {
        _S1620 = false;
    }
    return _S1620;
}

static __device__ uint any_bits_0(uint v_45, uint lane_5)
{
    uint _S1621 = (__shfl_sync(0xffffffffu, (v_45), (lane_5 ^ 1U)));
    uint _S1622 = v_45 | _S1621;
    uint _S1623 = (__shfl_sync(0xffffffffu, (_S1622), (lane_5 ^ 2U)));
    uint _S1624 = _S1622 | _S1623;
    uint _S1625 = (__shfl_sync(0xffffffffu, (_S1624), (lane_5 ^ 4U)));
    uint _S1626 = _S1624 | _S1625;
    uint _S1627 = (__shfl_sync(0xffffffffu, (_S1626), (lane_5 ^ 8U)));
    uint _S1628 = _S1626 | _S1627;
    uint _S1629 = (__shfl_sync(0xffffffffu, (_S1628), (lane_5 ^ 16U)));
    return _S1628 | _S1629;
}

static __device__ bool read_band_0(bit_stream_0 * d_9, wavelet_strip_0 * s_10, uint component_11, uint subband_6)
{
    uint lane_6 = d_9->lane_0;
    uint has_5 = helpers_0(component_11, subband_6);
    strip_band_0 _S1630 = band_of_0(d_9->lane_0, s_10, component_11, subband_6);
    uint _S1631 = s_10->components_1 * _S1630.area_8;
    uint evenState_0 = 0U;
    uint oddState_0 = 0U;
    uint _S1632 = _S1630.at_25 + lane_6;
    uint i_29 = 0U;
    uint past_1 = 0U;
    for(;;)
    {
        if(i_29 < (U32_min((component_11), (3U))))
        {
        }
        else
        {
            break;
        }
        if((scale_at_0((component_11 - 1U - i_29) * 22U + subband_6)) != 0U)
        {
            past_1 = past_1 | (1U << i_29);
        }
        i_29 = i_29 + 1U;
    }
    ushort _S1633 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->right_0[lane_6]);
    uint _S1634 = uint(_S1633);
    ushort _S1635 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->inverse_0[lane_6]);
    uint _S1636 = uint(_S1635);
    ushort _S1637 = __ldg(&(&(globalParams_0->tables_0)[int(0)])->inverse_0[32U + lane_6]);
    uint _S1638 = _S1636 | (uint(_S1637) << int(16));
    uint _S1639 = (_S1630.keep_0) | (((_S1630.keep_0) << int(1)) & 2147516416U);
    uint _S1640 = s_10->cols_1;
    uint _S1641 = halvings_of_0(s_10, subband_6);
    uint cols_12 = _S1640 >> _S1641;
    uint _S1642 = s_10->depths_1;
    sign_weights_0 _S1643 = read_sign_weights_0(d_9, s_10->depths_1, _S1630.rows_12 * cols_12, component_11, subband_6, past_1);
    int2  _S1644 = make_int2 (int(0));
    uint2  _S1645 = make_uint2 ((uint)_S1644.x, (uint)_S1644.y);
    uint w_21 = weight_of_0(lane_6, _S1642, component_11, subband_6);
    uint bias_0 = (__shfl_sync(0xffffffffu, (w_21), (15U)));
    bool _S1646 = (has_5 & 1U) != 0U;
    uint parentAt_0;
    if(_S1646)
    {
        strip_band_0 _S1647 = band_of_0(lane_6, s_10, component_11, subband_6 - 3U);
        parentAt_0 = _S1647.at_25 + (lane_6 >> int(1));
    }
    else
    {
        parentAt_0 = 0U;
    }
    uint y_25 = 0U;
    uint2  nearDown_0 = _S1645;
    uint2  mine_0 = _S1645;
    uint at_27 = _S1632;
    uint subband1_0 = 0U;
    uint subband1Down_0 = 0U;
    uint subband1Up_0 = 0U;
    uint subband2_0 = 0U;
    uint subband2Down_0 = 0U;
    uint subband2Up_0 = 0U;
    uint parentDown_0 = 0U;
    uint parent_0 = 0U;
    uint joint_0 = bias_0;
    uint parentUp_0 = 0U;
    uint sides_1 = 0U;
    uint up_0 = 0U;
    uint up2_0 = 0U;
    uint seen_0 = 0U;
    uint component1_0 = 0U;
    uint component1Down_0 = 0U;
    uint component2Down_0 = 0U;
    uint component2_0 = 0U;
    uint2  near_0 = _S1645;
    for(;;)
    {
        if(y_25 <= (_S1630.rows_12))
        {
        }
        else
        {
            break;
        }
        bool _S1648 = y_25 < (_S1630.rows_12);
        uint keep_1;
        if(_S1648)
        {
            keep_1 = _S1630.keep_0;
        }
        else
        {
            keep_1 = 0U;
        }
        uint2  near_1 = (nearDown_0 & make_uint2 (16777215U)) | mine_0;
        FixedArray<uint, 3>  behind_0;
        behind_0[int(0)] = 0U;
        behind_0[int(1)] = 0U;
        behind_0[int(2)] = 0U;
        uint2  mine_1;
        if(_S1648)
        {
            if(((past_1 >> 0U) & 1U) != 0U)
            {
                uint _S1649 = (*(&(globalParams_0->levels_0)[at_27 - _S1630.area_8])) & _S1639;
                behind_0[0U] = _S1649;
                mine_1 = _S1645 | (near_of_0(_S1649, 0U));
            }
            else
            {
                mine_1 = _S1645;
            }
            uint2  nearDown_1;
            if(((past_1 >> 1U) & 1U) != 0U)
            {
                uint _S1650 = (*(&(globalParams_0->levels_0)[at_27 - 2U * _S1630.area_8])) & _S1639;
                behind_0[1U] = _S1650;
                nearDown_1 = mine_1 | (near_of_0(_S1650, 1U));
            }
            else
            {
                nearDown_1 = mine_1;
            }
            uint2  nearDown_2;
            if(((past_1 >> 2U) & 1U) != 0U)
            {
                uint _S1651 = (*(&(globalParams_0->levels_0)[at_27 - 3U * _S1630.area_8])) & _S1639;
                behind_0[2U] = _S1651;
                nearDown_2 = nearDown_1 | (near_of_0(_S1651, 2U));
            }
            else
            {
                nearDown_2 = nearDown_1;
            }
            nearDown_0 = nearDown_2;
        }
        else
        {
            nearDown_0 = _S1645;
        }
        uint component1Down_1 = (behind_0[int(0)]) & keep_1;
        uint component2Down_1 = (behind_0[int(1)]) & keep_1;
        bool _S1652 = (has_5 & 8U) != 0U;
        uint subband1Down_1;
        if(_S1652)
        {
            uint _S1653 = subband1_0;
            subband1Down_1 = (*(&(globalParams_0->levels_0)[at_27 - _S1631])) & keep_1;
            subband1_0 = subband1Down_0;
            subband1Up_0 = _S1653;
        }
        else
        {
            subband1Down_1 = subband1Down_0;
        }
        bool _S1654 = (has_5 & 16U) != 0U;
        uint subband2Down_1;
        if(_S1654)
        {
            uint _S1655 = subband2_0;
            subband2Down_1 = (*(&(globalParams_0->levels_0)[at_27 - 2U * _S1631])) & keep_1;
            subband2_0 = subband2Down_0;
            subband2Up_0 = _S1655;
        }
        else
        {
            subband2Down_1 = subband2Down_0;
        }
        uint component1Down_2;
        uint component2Down_2;
        if((has_5 & 32U) != 0U)
        {
            uint _S1656 = clipped_0(component2Down_1);
            uint _S1657 = clipped_0(subband1Down_1);
            uint _S1658 = clipped_0(subband2Down_1);
            component1Down_2 = clipped_0(component1Down_1);
            component2Down_2 = _S1656;
            subband1Down_0 = _S1657;
            subband2Down_0 = _S1658;
        }
        else
        {
            component1Down_2 = component1Down_1;
            component2Down_2 = component2Down_1;
            subband1Down_0 = subband1Down_1;
            subband2Down_0 = subband2Down_1;
        }
        int e_124;
        bool _S1659;
        if(_S1646)
        {
            uint _S1660 = y_25 & 1U;
            if(y_25 == 0U)
            {
                e_124 = int(1);
            }
            else
            {
                e_124 = int(0);
            }
            _S1659 = _S1660 != uint(e_124);
        }
        else
        {
            _S1659 = false;
        }
        uint parentUp_1;
        uint parentDown_1;
        uint joint_1;
        if(_S1659)
        {
            bool _S1661;
            if(lane_6 < (_S1630.half_2))
            {
                _S1661 = (y_25 + 1U) < (_S1630.rows_12);
            }
            else
            {
                _S1661 = false;
            }
            if(_S1661)
            {
                parentUp_1 = (U32_min((((*(&(globalParams_0->levels_0)[parentAt_0])) >> (16U * (lane_6 & 1U))) & 32767U), (1023U)));
            }
            else
            {
                parentUp_1 = 0U;
            }
            uint parentAt_1 = parentAt_0 + (_S1630.half_2 + 1U) / 2U;
            uint left_19 = side_1(parentDown_0, lane_6, int(-1));
            uint right_3 = side_1(parentDown_0, lane_6, int(1));
            uint _S1662 = left_19 | (right_3 << int(16));
            uint _S1663 = weigh_0(w_21, 0U, parentDown_0);
            uint _S1664 = bias_0 + _S1663;
            uint _S1665 = weigh_0(w_21, 1U, left_19 + right_3 + parent_0 + parentUp_1);
            uint _S1666 = _S1664 + _S1665;
            uint _S1667 = parentUp_1;
            parentUp_1 = parent_0;
            parentDown_1 = _S1667;
            sides_1 = _S1662;
            joint_1 = _S1666;
            parent_0 = parentDown_0;
            parentAt_0 = parentAt_1;
        }
        else
        {
            parentUp_1 = parentUp_0;
            parentDown_1 = parentDown_0;
            joint_1 = joint_0;
        }
        if(y_25 == 0U)
        {
            at_27 = at_27 + _S1630.half_2;
            y_25 = y_25 + 1U;
            parentDown_0 = parentDown_1;
            joint_0 = joint_1;
            parentUp_0 = parentUp_1;
            component1_0 = component1Down_0;
            component1Down_0 = component1Down_2;
            component2_0 = component2Down_0;
            component2Down_0 = component2Down_2;
            near_0 = near_1;
            continue;
        }
        uint even_0;
        uint odd_5;
        if(_S1646)
        {
            if((y_25 & 1U) != 0U)
            {
                even_0 = parentUp_1;
            }
            else
            {
                even_0 = parentDown_1;
            }
            uint p_43 = sides_1 + even_0 * 65537U;
            uint f_3 = (__shfl_sync(0xffffffffu, (w_21), (2U)));
            uint odd_6 = joint_1 + f_3 * high_95(p_43);
            even_0 = joint_1 + f_3 * low_116(p_43);
            odd_5 = odd_6;
        }
        else
        {
            even_0 = joint_1;
            odd_5 = joint_1;
        }
        uint even_1;
        uint odd_7;
        if((has_5 & 2U) != 0U)
        {
            uint rows_13 = component1_0 + component1Down_2;
            uint f_4 = (__shfl_sync(0xffffffffu, (w_21), (3U)));
            uint even_2 = even_0 + f_4 * low_116(component1Down_0);
            uint odd_8 = odd_5 + f_4 * high_95(component1Down_0);
            uint p_44 = beside_1(component1Down_0, lane_6);
            uint f_5 = (__shfl_sync(0xffffffffu, (w_21), (4U)));
            uint even_3 = even_2 + f_5 * low_116(p_44);
            uint odd_9 = odd_8 + f_5 * high_95(p_44);
            uint f_6 = (__shfl_sync(0xffffffffu, (w_21), (5U)));
            uint even_4 = even_3 + f_6 * low_116(rows_13);
            uint odd_10 = odd_9 + f_6 * high_95(rows_13);
            uint p_45 = beside_1(rows_13, lane_6);
            uint f_7 = (__shfl_sync(0xffffffffu, (w_21), (6U)));
            uint odd_11 = odd_10 + f_7 * high_95(p_45);
            even_1 = even_4 + f_7 * low_116(p_45);
            odd_7 = odd_11;
        }
        else
        {
            even_1 = even_0;
            odd_7 = odd_5;
        }
        uint even_5;
        uint odd_12;
        if((has_5 & 4U) != 0U)
        {
            uint f_8 = (__shfl_sync(0xffffffffu, (w_21), (7U)));
            uint even_6 = even_1 + f_8 * low_116(component2Down_0);
            uint odd_13 = odd_7 + f_8 * high_95(component2Down_0);
            uint _S1668 = component2_0 + component2Down_2;
            uint _S1669 = beside_1(component2Down_0, lane_6);
            uint p_46 = _S1668 + _S1669;
            uint f_9 = (__shfl_sync(0xffffffffu, (w_21), (8U)));
            uint odd_14 = odd_13 + f_9 * high_95(p_46);
            even_5 = even_6 + f_9 * low_116(p_46);
            odd_12 = odd_14;
        }
        else
        {
            even_5 = even_1;
            odd_12 = odd_7;
        }
        uint even_7;
        uint odd_15;
        if(_S1652)
        {
            uint f_10 = (__shfl_sync(0xffffffffu, (w_21), (9U)));
            uint even_8 = even_5 + f_10 * low_116(subband1_0);
            uint odd_16 = odd_12 + f_10 * high_95(subband1_0);
            uint p_47 = beside_1(subband1_0, lane_6);
            uint f_11 = (__shfl_sync(0xffffffffu, (w_21), (10U)));
            uint even_9 = even_8 + f_11 * low_116(p_47);
            uint odd_17 = odd_16 + f_11 * high_95(p_47);
            uint p_48 = subband1Up_0 + subband1Down_0;
            uint f_12 = (__shfl_sync(0xffffffffu, (w_21), (11U)));
            uint odd_18 = odd_17 + f_12 * high_95(p_48);
            even_7 = even_9 + f_12 * low_116(p_48);
            odd_15 = odd_18;
        }
        else
        {
            even_7 = even_5;
            odd_15 = odd_12;
        }
        uint even_10;
        uint odd_19;
        if(_S1654)
        {
            uint f_13 = (__shfl_sync(0xffffffffu, (w_21), (12U)));
            uint even_11 = even_7 + f_13 * low_116(subband2_0);
            uint odd_20 = odd_15 + f_13 * high_95(subband2_0);
            uint p_49 = beside_1(subband2_0, lane_6);
            uint f_14 = (__shfl_sync(0xffffffffu, (w_21), (13U)));
            uint even_12 = even_11 + f_14 * low_116(p_49);
            uint odd_21 = odd_20 + f_14 * high_95(p_49);
            uint p_50 = subband2Up_0 + subband2Down_0;
            uint f_15 = (__shfl_sync(0xffffffffu, (w_21), (14U)));
            uint odd_22 = odd_21 + f_15 * high_95(p_50);
            even_10 = even_12 + f_15 * low_116(p_50);
            odd_19 = odd_22;
        }
        else
        {
            even_10 = even_7;
            odd_19 = odd_15;
        }
        uint _S1670 = (U32_min((even_10), (4194303U)));
        uint _S1671 = (__shfl_sync(0xffffffffu, (w_21), (16U)));
        uint _S1672 = weigh_0(w_21, 17U, (U32_min((odd_19), (4194303U))));
        uint odd_23 = _S1671 + (_S1672 >> int(10));
        uint l_5 = side_1(up_0, lane_6, int(-1));
        uint r_44 = side_1(up_0, lane_6, int(1));
        uint close_0 = beside_0(l_5, up_0, r_44);
        uint far_0 = l_5 + r_44;
        uint _S1673 = weigh_0(w_21, 18U, low_116(up_0));
        uint _S1674 = weigh_0(w_21, 19U, low_116(close_0));
        uint _S1675 = _S1673 + _S1674;
        uint _S1676 = weigh_0(w_21, 20U, low_116(up2_0));
        uint _S1677 = _S1675 + _S1676;
        uint _S1678 = weigh_0(w_21, 21U, low_116(far_0));
        uint even_13 = _S1670 + (_S1677 + _S1678);
        uint _S1679 = weigh_0(w_21, 22U, high_95(up_0));
        uint _S1680 = weigh_0(w_21, 23U, high_95(close_0));
        uint _S1681 = _S1679 + _S1680;
        uint _S1682 = weigh_0(w_21, 24U, high_95(up2_0));
        uint _S1683 = _S1681 + _S1682;
        uint _S1684 = weigh_0(w_21, 25U, high_95(far_0));
        uint odd_24 = odd_23 + (_S1683 + _S1684);
        uint evenContext_0;
        uint evenLevel_0 = read_half_0(d_9, even_13, (low_116(_S1630.keep_0)) != 0U, &evenState_0, &evenContext_0);
        uint _S1685 = (U32_min((evenLevel_0), (1023U)));
        uint _S1686 = side_1(_S1685, lane_6, int(1));
        uint _S1687 = weigh_0(w_21, 26U, _S1685 + _S1686);
        uint oddContext_0;
        uint oddLevel_0 = read_half_0(d_9, odd_24 + _S1687, (high_95(_S1630.keep_0)) != 0U, &oddState_0, &oddContext_0);
        uint row_11 = evenLevel_0 | (oddLevel_0 << int(16));
        uint seen_1 = seen_0 | (evenLevel_0 | oddLevel_0);
        bool _S1688 = some_0(row_11 != 0U);
        uint row_12;
        if(_S1688)
        {
            uint _S1689 = near_1.y;
            uint left_20 = side_1(_S1689, lane_6, int(-1));
            uint _S1690 = near_1.x;
            uint right_4 = side_1(_S1690, lane_6, int(1));
            int o_10 = dot4_0(_S1689, _S1643.w_17[int(0)], dot4_0(_S1690, _S1643.w_17[int(1)], dot4_0(right_4, _S1643.w_17[int(2)], dot4_0(near_0.y, _S1643.w_17[int(3)], dot4_0(nearDown_0.y, _S1643.w_17[int(4)], int(0))))));
            bool minus_0 = read_sign_0(d_9, dot4_0(_S1690, _S1643.w_17[int(0)], dot4_0(left_20, _S1643.w_17[int(1)], dot4_0(_S1689, _S1643.w_17[int(2)], dot4_0(near_0.x, _S1643.w_17[int(3)], dot4_0(nearDown_0.x, _S1643.w_17[int(4)], int(0)))))), evenLevel_0, evenContext_0 & 63U, _S1634, _S1638);
            int _S1691 = (I32_min((int(evenLevel_0)), (int(16))));
            if(minus_0)
            {
                e_124 = - _S1691;
            }
            else
            {
                e_124 = _S1691;
            }
            int _S1692 = _S1643.left_17 * e_124;
            uint _S1693 = uint(e_124);
            uint _S1694 = side_1(_S1693, lane_6, int(1));
            bool oddMinus_0 = read_sign_0(d_9, o_10 + (_S1692 + _S1643.right_1 * int(_S1694)), oddLevel_0, oddContext_0 & 63U, _S1634, _S1638);
            int _S1695 = (I32_min((int(oddLevel_0)), (int(16))));
            int o_11;
            if(oddMinus_0)
            {
                o_11 = - _S1695;
            }
            else
            {
                o_11 = _S1695;
            }
            uint2  _S1696 = make_uint2 (_S1693, uint(o_11)) << make_uint2 (int(24));
            int _S1697;
            if(minus_0)
            {
                _S1697 = int(32768);
            }
            else
            {
                _S1697 = int(0);
            }
            uint _S1698 = uint(_S1697);
            if(oddMinus_0)
            {
                i_29 = 2147483648U;
            }
            else
            {
                i_29 = 0U;
            }
            row_12 = row_11 | (_S1698 | i_29);
            mine_1 = _S1696;
        }
        else
        {
            row_12 = row_11;
            mine_1 = _S1645;
        }
        if(lane_6 < (_S1630.half_2))
        {
            uint _S1699 = at_27 - _S1630.half_2;
            *(&(globalParams_0->levels_0)[_S1699]) = row_12;
            *(&(globalParams_0->contexts_0)[_S1699]) = ushort(evenContext_0 | (oddContext_0 << int(8)));
        }
        uint at_28 = at_27 + _S1630.half_2;
        uint _S1700 = _S1685 | ((U32_min((oddLevel_0), (1023U))) << int(16));
        uint _S1701 = up_0;
        mine_0 = mine_1;
        up_0 = _S1700;
        up2_0 = _S1701;
        at_27 = at_28;
        seen_0 = seen_1;
        y_25 = y_25 + 1U;
        parentDown_0 = parentDown_1;
        joint_0 = joint_1;
        parentUp_0 = parentUp_1;
        component1_0 = component1Down_0;
        component1Down_0 = component1Down_2;
        component2_0 = component2Down_0;
        component2Down_0 = component2Down_2;
        near_0 = near_1;
    }
    uint _S1702 = any_bits_0(seen_0, lane_6);
    __syncthreads();
    if(lane_6 == 0U)
    {
        (*&known_0)[component_11 * 22U + subband_6] = ((*&known_0)[component_11 * 22U + subband_6]) | ((U32_min((_S1702), (65535U))) << int(6));
    }
    __syncthreads();
    uint _S1703 = (__ballot_sync(0xffffffffu, (_S1702 > 32767U)));
    return _S1703 == 0U;
}

static __device__ uint running_sum_0(uint v_46, uint lane_7)
{
    uint got_3 = (__shfl_sync(0xffffffffu, (v_46), ((lane_7 - 1U) & 31U)));
    uint _S1704;
    if(lane_7 >= 1U)
    {
        _S1704 = got_3;
    }
    else
    {
        _S1704 = 0U;
    }
    uint _S1705 = v_46 + _S1704;
    uint got_4 = (__shfl_sync(0xffffffffu, (_S1705), ((lane_7 - 2U) & 31U)));
    if(lane_7 >= 2U)
    {
        _S1704 = got_4;
    }
    else
    {
        _S1704 = 0U;
    }
    uint _S1706 = _S1705 + _S1704;
    uint got_5 = (__shfl_sync(0xffffffffu, (_S1706), ((lane_7 - 4U) & 31U)));
    if(lane_7 >= 4U)
    {
        _S1704 = got_5;
    }
    else
    {
        _S1704 = 0U;
    }
    uint _S1707 = _S1706 + _S1704;
    uint got_6 = (__shfl_sync(0xffffffffu, (_S1707), ((lane_7 - 8U) & 31U)));
    if(lane_7 >= 8U)
    {
        _S1704 = got_6;
    }
    else
    {
        _S1704 = 0U;
    }
    uint _S1708 = _S1707 + _S1704;
    uint got_7 = (__shfl_sync(0xffffffffu, (_S1708), ((lane_7 - 16U) & 31U)));
    if(lane_7 >= 16U)
    {
        _S1704 = got_7;
    }
    else
    {
        _S1704 = 0U;
    }
    uint _S1709 = _S1708 + _S1704;
    return _S1709;
}

static __device__ bool read_band_1(bit_stream_0 * d_10, wavelet_strip_0 * s_11, uint component_12, uint subband_7)
{
    uint lane_8 = d_10->lane_0;
    uint has_6 = helpers_0(component_12, subband_7);
    strip_band_0 _S1710 = band_of_0(d_10->lane_0, s_11, component_12, subband_7);
    uint _S1711 = s_11->components_1 * _S1710.area_8;
    uint evenState_1 = 0U;
    uint oddState_1 = 0U;
    uint _S1712 = _S1710.at_25 + lane_8;
    uint i_30 = 0U;
    uint past_2 = 0U;
    for(;;)
    {
        if(i_30 < (U32_min((component_12), (2U))))
        {
        }
        else
        {
            break;
        }
        if((scale_at_0((component_12 - 1U - i_30) * 22U + subband_7)) != 0U)
        {
            past_2 = past_2 | (1U << i_30);
        }
        i_30 = i_30 + 1U;
    }
    uint _S1713 = (_S1710.keep_0) | (((_S1710.keep_0) << int(1)) & 2147516416U);
    uint _S1714 = s_11->cols_1;
    uint _S1715 = halvings_of_0(s_11, subband_7);
    uint cols_13 = _S1714 >> _S1715;
    int2  _S1716 = make_int2 (int(0));
    uint w_22 = weight_of_0(lane_8, s_11->depths_1, component_12, subband_7);
    uint bias_1 = (__shfl_sync(0xffffffffu, (w_22), (15U)));
    bool _S1717 = (has_6 & 1U) != 0U;
    uint parentAt_2;
    if(_S1717)
    {
        strip_band_0 _S1718 = band_of_0(lane_8, s_11, component_12, subband_7 - 3U);
        parentAt_2 = _S1718.at_25 + (lane_8 >> int(1));
    }
    else
    {
        parentAt_2 = 0U;
    }
    uint y_26 = 0U;
    uint at_29 = _S1712;
    uint subband1_1 = 0U;
    uint subband1Down_2 = 0U;
    uint subband1Up_1 = 0U;
    uint subband2_1 = 0U;
    uint subband2Down_2 = 0U;
    uint subband2Up_1 = 0U;
    uint parentDown_2 = 0U;
    uint parent_1 = 0U;
    uint joint_2 = bias_1;
    uint parentUp_2 = 0U;
    uint sides_2 = 0U;
    uint up_1 = 0U;
    uint up2_1 = 0U;
    bool good_0 = true;
    int2  above_0 = _S1716;
    uint component1_1 = 0U;
    uint component1Down_3 = 0U;
    uint component2Down_3 = 0U;
    uint component2_1 = 0U;
    for(;;)
    {
        if(y_26 <= (_S1710.rows_12))
        {
        }
        else
        {
            break;
        }
        bool _S1719 = y_26 < (_S1710.rows_12);
        uint keep_2;
        if(_S1719)
        {
            keep_2 = _S1710.keep_0;
        }
        else
        {
            keep_2 = 0U;
        }
        FixedArray<uint, 3>  behind_1;
        behind_1[int(0)] = 0U;
        behind_1[int(1)] = 0U;
        behind_1[int(2)] = 0U;
        if(_S1719)
        {
            if(((past_2 >> 0U) & 1U) != 0U)
            {
                behind_1[0U] = (*(&(globalParams_0->levels_0)[at_29 - _S1710.area_8])) & _S1713;
            }
            if(((past_2 >> 1U) & 1U) != 0U)
            {
                behind_1[1U] = (*(&(globalParams_0->levels_0)[at_29 - 2U * _S1710.area_8])) & _S1713;
            }
            if(((past_2 >> 2U) & 1U) != 0U)
            {
                behind_1[2U] = (*(&(globalParams_0->levels_0)[at_29 - 3U * _S1710.area_8])) & _S1713;
            }
        }
        uint component1Down_4 = (behind_1[int(0)]) & keep_2;
        uint component2Down_4 = (behind_1[int(1)]) & keep_2;
        bool _S1720 = (has_6 & 8U) != 0U;
        uint subband1Down_3;
        if(_S1720)
        {
            uint _S1721 = subband1_1;
            subband1Down_3 = (*(&(globalParams_0->levels_0)[at_29 - _S1711])) & keep_2;
            subband1_1 = subband1Down_2;
            subband1Up_1 = _S1721;
        }
        else
        {
            subband1Down_3 = subband1Down_2;
        }
        bool _S1722 = (has_6 & 16U) != 0U;
        uint subband2Down_3;
        if(_S1722)
        {
            uint _S1723 = subband2_1;
            subband2Down_3 = (*(&(globalParams_0->levels_0)[at_29 - 2U * _S1711])) & keep_2;
            subband2_1 = subband2Down_2;
            subband2Up_1 = _S1723;
        }
        else
        {
            subband2Down_3 = subband2Down_2;
        }
        uint component1Down_5;
        uint component2Down_5;
        if((has_6 & 32U) != 0U)
        {
            uint _S1724 = clipped_0(component2Down_4);
            uint _S1725 = clipped_0(subband1Down_3);
            uint _S1726 = clipped_0(subband2Down_3);
            component1Down_5 = clipped_0(component1Down_4);
            component2Down_5 = _S1724;
            subband1Down_2 = _S1725;
            subband2Down_2 = _S1726;
        }
        else
        {
            component1Down_5 = component1Down_4;
            component2Down_5 = component2Down_4;
            subband1Down_2 = subband1Down_3;
            subband2Down_2 = subband2Down_3;
        }
        bool _S1727;
        int _S1728;
        if(_S1717)
        {
            uint _S1729 = y_26 & 1U;
            if(y_26 == 0U)
            {
                _S1728 = int(1);
            }
            else
            {
                _S1728 = int(0);
            }
            _S1727 = _S1729 != uint(_S1728);
        }
        else
        {
            _S1727 = false;
        }
        uint parentUp_3;
        uint parentDown_3;
        uint joint_3;
        bool _S1730;
        if(_S1727)
        {
            if(lane_8 < (_S1710.half_2))
            {
                _S1730 = (y_26 + 1U) < (_S1710.rows_12);
            }
            else
            {
                _S1730 = false;
            }
            if(_S1730)
            {
                parentUp_3 = (U32_min((((*(&(globalParams_0->levels_0)[parentAt_2])) >> (16U * (lane_8 & 1U))) & 32767U), (1023U)));
            }
            else
            {
                parentUp_3 = 0U;
            }
            uint parentAt_3 = parentAt_2 + (_S1710.half_2 + 1U) / 2U;
            uint left_21 = side_1(parentDown_2, lane_8, int(-1));
            uint right_5 = side_1(parentDown_2, lane_8, int(1));
            uint _S1731 = left_21 | (right_5 << int(16));
            uint _S1732 = weigh_0(w_22, 0U, parentDown_2);
            uint _S1733 = bias_1 + _S1732;
            uint _S1734 = weigh_0(w_22, 1U, left_21 + right_5 + parent_1 + parentUp_3);
            uint _S1735 = _S1733 + _S1734;
            uint _S1736 = parentUp_3;
            parentUp_3 = parent_1;
            parentDown_3 = _S1736;
            sides_2 = _S1731;
            joint_3 = _S1735;
            parent_1 = parentDown_2;
            parentAt_2 = parentAt_3;
        }
        else
        {
            parentUp_3 = parentUp_2;
            parentDown_3 = parentDown_2;
            joint_3 = joint_2;
        }
        if(y_26 == 0U)
        {
            at_29 = at_29 + _S1710.half_2;
            y_26 = y_26 + 1U;
            parentDown_2 = parentDown_3;
            joint_2 = joint_3;
            parentUp_2 = parentUp_3;
            component1_1 = component1Down_3;
            component1Down_3 = component1Down_5;
            component2_1 = component2Down_3;
            component2Down_3 = component2Down_5;
            continue;
        }
        uint even_14;
        uint odd_25;
        if(_S1717)
        {
            if((y_26 & 1U) != 0U)
            {
                even_14 = parentUp_3;
            }
            else
            {
                even_14 = parentDown_3;
            }
            uint p_51 = sides_2 + even_14 * 65537U;
            uint f_16 = (__shfl_sync(0xffffffffu, (w_22), (2U)));
            uint odd_26 = joint_3 + f_16 * high_95(p_51);
            even_14 = joint_3 + f_16 * low_116(p_51);
            odd_25 = odd_26;
        }
        else
        {
            even_14 = joint_3;
            odd_25 = joint_3;
        }
        uint even_15;
        uint odd_27;
        if((has_6 & 2U) != 0U)
        {
            uint rows_14 = component1_1 + component1Down_5;
            uint f_17 = (__shfl_sync(0xffffffffu, (w_22), (3U)));
            uint even_16 = even_14 + f_17 * low_116(component1Down_3);
            uint odd_28 = odd_25 + f_17 * high_95(component1Down_3);
            uint p_52 = beside_1(component1Down_3, lane_8);
            uint f_18 = (__shfl_sync(0xffffffffu, (w_22), (4U)));
            uint even_17 = even_16 + f_18 * low_116(p_52);
            uint odd_29 = odd_28 + f_18 * high_95(p_52);
            uint f_19 = (__shfl_sync(0xffffffffu, (w_22), (5U)));
            uint even_18 = even_17 + f_19 * low_116(rows_14);
            uint odd_30 = odd_29 + f_19 * high_95(rows_14);
            uint p_53 = beside_1(rows_14, lane_8);
            uint f_20 = (__shfl_sync(0xffffffffu, (w_22), (6U)));
            uint odd_31 = odd_30 + f_20 * high_95(p_53);
            even_15 = even_18 + f_20 * low_116(p_53);
            odd_27 = odd_31;
        }
        else
        {
            even_15 = even_14;
            odd_27 = odd_25;
        }
        uint even_19;
        uint odd_32;
        if((has_6 & 4U) != 0U)
        {
            uint f_21 = (__shfl_sync(0xffffffffu, (w_22), (7U)));
            uint even_20 = even_15 + f_21 * low_116(component2Down_3);
            uint odd_33 = odd_27 + f_21 * high_95(component2Down_3);
            uint _S1737 = component2_1 + component2Down_5;
            uint _S1738 = beside_1(component2Down_3, lane_8);
            uint p_54 = _S1737 + _S1738;
            uint f_22 = (__shfl_sync(0xffffffffu, (w_22), (8U)));
            uint odd_34 = odd_33 + f_22 * high_95(p_54);
            even_19 = even_20 + f_22 * low_116(p_54);
            odd_32 = odd_34;
        }
        else
        {
            even_19 = even_15;
            odd_32 = odd_27;
        }
        uint even_21;
        uint odd_35;
        if(_S1720)
        {
            uint f_23 = (__shfl_sync(0xffffffffu, (w_22), (9U)));
            uint even_22 = even_19 + f_23 * low_116(subband1_1);
            uint odd_36 = odd_32 + f_23 * high_95(subband1_1);
            uint p_55 = beside_1(subband1_1, lane_8);
            uint f_24 = (__shfl_sync(0xffffffffu, (w_22), (10U)));
            uint even_23 = even_22 + f_24 * low_116(p_55);
            uint odd_37 = odd_36 + f_24 * high_95(p_55);
            uint p_56 = subband1Up_1 + subband1Down_2;
            uint f_25 = (__shfl_sync(0xffffffffu, (w_22), (11U)));
            uint odd_38 = odd_37 + f_25 * high_95(p_56);
            even_21 = even_23 + f_25 * low_116(p_56);
            odd_35 = odd_38;
        }
        else
        {
            even_21 = even_19;
            odd_35 = odd_32;
        }
        uint even_24;
        uint odd_39;
        if(_S1722)
        {
            uint f_26 = (__shfl_sync(0xffffffffu, (w_22), (12U)));
            uint even_25 = even_21 + f_26 * low_116(subband2_1);
            uint odd_40 = odd_35 + f_26 * high_95(subband2_1);
            uint p_57 = beside_1(subband2_1, lane_8);
            uint f_27 = (__shfl_sync(0xffffffffu, (w_22), (13U)));
            uint even_26 = even_25 + f_27 * low_116(p_57);
            uint odd_41 = odd_40 + f_27 * high_95(p_57);
            uint p_58 = subband2Up_1 + subband2Down_2;
            uint f_28 = (__shfl_sync(0xffffffffu, (w_22), (14U)));
            uint odd_42 = odd_41 + f_28 * high_95(p_58);
            even_24 = even_26 + f_28 * low_116(p_58);
            odd_39 = odd_42;
        }
        else
        {
            even_24 = even_21;
            odd_39 = odd_35;
        }
        uint _S1739 = (U32_min((even_24), (4194303U)));
        uint _S1740 = (__shfl_sync(0xffffffffu, (w_22), (16U)));
        uint _S1741 = weigh_0(w_22, 17U, (U32_min((odd_39), (4194303U))));
        uint odd_43 = _S1740 + (_S1741 >> int(10));
        uint l_6 = side_1(up_1, lane_8, int(-1));
        uint r_45 = side_1(up_1, lane_8, int(1));
        uint close_1 = beside_0(l_6, up_1, r_45);
        uint far_1 = l_6 + r_45;
        uint _S1742 = weigh_0(w_22, 18U, low_116(up_1));
        uint _S1743 = weigh_0(w_22, 19U, low_116(close_1));
        uint _S1744 = _S1742 + _S1743;
        uint _S1745 = weigh_0(w_22, 20U, low_116(up2_1));
        uint _S1746 = _S1744 + _S1745;
        uint _S1747 = weigh_0(w_22, 21U, low_116(far_1));
        uint even_27 = _S1739 + (_S1746 + _S1747);
        uint _S1748 = weigh_0(w_22, 22U, high_95(up_1));
        uint _S1749 = weigh_0(w_22, 23U, high_95(close_1));
        uint _S1750 = _S1748 + _S1749;
        uint _S1751 = weigh_0(w_22, 24U, high_95(up2_1));
        uint _S1752 = _S1750 + _S1751;
        uint _S1753 = weigh_0(w_22, 25U, high_95(far_1));
        uint odd_44 = odd_43 + (_S1752 + _S1753);
        uint evenContext_1;
        uint evenLevel_1 = read_half_1(d_10, even_27, (low_116(_S1710.keep_0)) != 0U, &evenState_1, &evenContext_1);
        uint _S1754 = (U32_min((evenLevel_1), (1023U)));
        uint _S1755 = side_1(_S1754, lane_8, int(1));
        uint _S1756 = weigh_0(w_22, 26U, _S1754 + _S1755);
        uint oddContext_1;
        uint oddLevel_1 = read_half_1(d_10, odd_44 + _S1756, (high_95(_S1710.keep_0)) != 0U, &oddState_1, &oddContext_1);
        bool _S1757 = evenLevel_1 != 0U;
        uint who_4 = (__ballot_sync(0xffffffffu, (_S1757)));
        uint oddWho_0 = (__ballot_sync(0xffffffffu, (oddLevel_1 != 0U)));
        uint minus_1 = raw_window_0(d_10->raw_0 + (U32_countbits((who_4 & (d_10->below_0)))) + (U32_countbits((oddWho_0 & (d_10->below_0)))));
        int2  v_47 = make_int2 (int(evenLevel_1), int(oddLevel_1));
        if((minus_1 & 1U) != 0U)
        {
            *&((&v_47)->x) = - v_47.x;
        }
        if(_S1757)
        {
            _S1728 = int(1);
        }
        else
        {
            _S1728 = int(0);
        }
        if(((minus_1 >> _S1728) & 1U) != 0U)
        {
            *&((&v_47)->y) = - v_47.y;
        }
        d_10->raw_0 = d_10->raw_0 + ((U32_countbits((who_4))) + (U32_countbits((oddWho_0))));
        uint _S1758 = running_sum_0(uint(v_47.x + v_47.y), lane_8);
        int right_6 = int(_S1758);
        int2  above_1 = above_0 + make_int2 (right_6 - v_47.y, right_6);
        if(good_0)
        {
            _S1730 = (I32_abs((above_1.x))) <= int(268435456);
        }
        else
        {
            _S1730 = false;
        }
        bool _S1759;
        if(_S1730)
        {
            _S1759 = (I32_abs((above_1.y))) <= int(268435456);
        }
        else
        {
            _S1759 = false;
        }
        uint _S1760 = 2U * lane_8;
        uint to_24 = s_11->low_0 + (component_12 * _S1710.rows_12 + y_26 - 1U) * cols_13 + _S1760;
        if(_S1760 < cols_13)
        {
            *(&(globalParams_0->lows_0)[to_24]) = above_1.x;
        }
        if((_S1760 + 1U) < cols_13)
        {
            *(&(globalParams_0->lows_0)[to_24 + 1U]) = above_1.y;
        }
        uint _S1761 = _S1754 | ((U32_min((oddLevel_1), (1023U))) << int(16));
        if(lane_8 < (_S1710.half_2))
        {
            uint _S1762 = at_29 - _S1710.half_2;
            *(&(globalParams_0->levels_0)[_S1762]) = _S1761;
            *(&(globalParams_0->contexts_0)[_S1762]) = ushort(evenContext_1 | (oddContext_1 << int(8)));
        }
        uint at_30 = at_29 + _S1710.half_2;
        uint _S1763 = up_1;
        up_1 = _S1761;
        up2_1 = _S1763;
        good_0 = _S1759;
        at_29 = at_30;
        above_0 = above_1;
        y_26 = y_26 + 1U;
        parentDown_2 = parentDown_3;
        joint_2 = joint_3;
        parentUp_2 = parentUp_3;
        component1_1 = component1Down_3;
        component1Down_3 = component1Down_5;
        component2_1 = component2Down_3;
        component2Down_3 = component2Down_5;
    }
    __syncthreads();
    if(lane_8 == 0U)
    {
        (*&known_0)[component_12 * 22U + subband_7] = ((*&known_0)[component_12 * 22U + subband_7]) | ((U32_min((0U), (65535U))) << int(6));
    }
    __syncthreads();
    bool _S1764 = !good_0;
    uint _S1765 = (__ballot_sync(0xffffffffu, (_S1764)));
    return _S1765 == 0U;
}

static __device__ wavelet_strip_0 slang_ldg_1(wavelet_strip_0 * ptr_1)
{
    uint _S1766 = __ldg(&ptr_1->word_0);
    uint _S1767 = __ldg(&ptr_1->bytes_0);
    uint _S1768 = __ldg(&ptr_1->lanes_0);
    uint _S1769 = __ldg(&ptr_1->components_1);
    uint _S1770 = __ldg(&ptr_1->rows_1);
    uint _S1771 = __ldg(&ptr_1->cols_1);
    uint _S1772 = __ldg(&ptr_1->depths_1);
    uint _S1773 = __ldg(&ptr_1->pair_0);
    uint _S1774 = __ldg(&ptr_1->low_0);
    uint _S1775 = __ldg(&ptr_1->tile_0);
    uint _S1776 = __ldg(&ptr_1->index_0);
    uint _S1777 = __ldg(&ptr_1->parts_0);
    wavelet_strip_0 _S1778 = { _S1766, _S1767, _S1768, _S1769, _S1770, _S1771, _S1772, _S1773, _S1774, _S1775, _S1776, _S1777 };
    return _S1778;
}

static __device__ uint pairs_before_0(wavelet_strip_0 * s_12, uint subband_8)
{
    uint b_40 = 0U;
    uint pairs_7 = 0U;
    for(;;)
    {
        if(b_40 < subband_8)
        {
        }
        else
        {
            break;
        }
        uint _S1779 = halvings_of_0(s_12, b_40);
        uint pairs_8 = pairs_7 + s_12->components_1 * ((s_12->rows_1) >> _S1779) * ((((s_12->cols_1) >> _S1779) + 1U) / 2U);
        b_40 = b_40 + 1U;
        pairs_7 = pairs_8;
    }
    return pairs_7;
}

static __device__ bit_stream_0 begin_strip_0(wavelet_strip_0 * s_13, uint lane_9)
{
    bit_stream_0 d_11;
    uint _S1780 = s_13->word_0;
    (&d_11)->last_0 = 2U * (s_13->word_0 + (s_13->bytes_0 + 3U) / 4U) - 1U;
    (&d_11)->next_2 = 2U * (s_13->word_0 + s_13->lanes_0);
    (&d_11)->raw_0 = 0U;
    (&d_11)->lane_0 = lane_9;
    (&d_11)->below_0 = (1U << lane_9) - 1U;
    (&d_11)->states_0 = s_13->lanes_0;
    uint i_31;
    if(lane_9 < (s_13->lanes_0))
    {
        uint _S1781 = (globalParams_0->payload_0).Load<uint >(uint(int(4U * (_S1780 + lane_9))));
        i_31 = _S1781;
    }
    else
    {
        i_31 = 65536U;
    }
    (*&state_0)[lane_9] = i_31;
    i_31 = lane_9;
    for(;;)
    {
        if(i_31 < 176U)
        {
        }
        else
        {
            break;
        }
        uint _S1782 = __ldg(&(&(globalParams_0->tiles_0)[s_13->tile_0])->scale_0[i_31 / 4U]);
        (*&known_0)[i_31] = (_S1782 >> (8U * (i_31 & 3U))) & 63U;
        i_31 = i_31 + 32U;
    }
    return d_11;
}

static __device__ void restore_strip_0(bit_stream_0 * d_12, uint keep_3)
{
    d_12->next_2 = *(&(globalParams_0->stripStates_0)[keep_3 + 32U]);
    d_12->raw_0 = *(&(globalParams_0->stripStates_0)[keep_3 + 33U]);
    (*&state_0)[d_12->lane_0] = *(&(globalParams_0->stripStates_0)[keep_3 + d_12->lane_0]);
    uint i_32 = d_12->lane_0;
    for(;;)
    {
        if(i_32 < 176U)
        {
        }
        else
        {
            break;
        }
        (*&known_0)[i_32] = *(&(globalParams_0->stripStates_0)[keep_3 + 34U + i_32]);
        i_32 = i_32 + 32U;
    }
    return;
}

static __device__ uint bytes_read_0(bit_stream_0 * d_13, wavelet_strip_0 * s_14)
{
    return 2U * (d_13->next_2 - 2U * s_14->word_0) + (d_13->raw_0 + 7U) / 8U;
}

static __device__ uint read_parts_0(bit_stream_0 * d_14, wavelet_strip_0 * s_15, uint start_0, uint stop_0)
{
    bool _S1783;
    uint _S1784 = s_15->depths_1;
    uint _S1785 = 1U + 3U * s_15->depths_1;
    uint _S1786 = s_15->components_1;
    uint _S1787 = (U32_min((s_15->components_1), ((stop_0 + 3U) / 4U)));
    uint component_13 = start_0 / 4U;
    for(;;)
    {
        if(component_13 < _S1787)
        {
        }
        else
        {
            break;
        }
        uint subband_9 = 0U;
        for(;;)
        {
            if(subband_9 < _S1785)
            {
            }
            else
            {
                break;
            }
            uint part_0 = 4U * component_13 + (U32_max((subband_9 + 4U), (_S1785))) - _S1785;
            if(part_0 < start_0)
            {
                _S1783 = true;
            }
            else
            {
                _S1783 = part_0 >= stop_0;
            }
            if(_S1783)
            {
                subband_9 = subband_9 + 1U;
                continue;
            }
            if((scale_at_0(component_13 * 22U + subband_9)) == 0U)
            {
                strip_band_0 _S1788 = band_of_0(d_14->lane_0, s_15, component_13, subband_9);
                uint i_33 = d_14->lane_0;
                for(;;)
                {
                    if(i_33 < (_S1788.area_8))
                    {
                    }
                    else
                    {
                        break;
                    }
                    *(&(globalParams_0->levels_0)[_S1788.at_25 + i_33]) = 0U;
                    i_33 = i_33 + 32U;
                }
                uint _S1789;
                if(subband_9 == 0U)
                {
                    _S1789 = _S1788.rows_12 * ((s_15->cols_1) >> _S1784);
                }
                else
                {
                    _S1789 = 0U;
                }
                uint i_34 = d_14->lane_0;
                for(;;)
                {
                    if(i_34 < _S1789)
                    {
                    }
                    else
                    {
                        break;
                    }
                    *(&(globalParams_0->lows_0)[s_15->low_0 + component_13 * _S1789 + i_34]) = int(0);
                    i_34 = i_34 + 32U;
                }
                __syncthreads();
            }
            else
            {
                bool _S1790;
                if(subband_9 == 0U)
                {
                    bool _S1791 = read_band_1(d_14, s_15, component_13, subband_9);
                    _S1790 = _S1791;
                }
                else
                {
                    bool _S1792 = read_band_0(d_14, s_15, component_13, subband_9);
                    _S1790 = _S1792;
                }
                if(!_S1790)
                {
                    return 65U;
                }
            }
            bit_stream_0 _S1793 = *d_14;
            uint _S1794 = bytes_read_0(&_S1793, s_15);
            if(_S1794 > (s_15->bytes_0))
            {
                return 65U;
            }
            subband_9 = subband_9 + 1U;
        }
        component_13 = component_13 + 1U;
    }
    if(stop_0 < (4U * _S1786))
    {
        return stop_0;
    }
    uint _S1795 = (__ballot_sync(0xffffffffu, (((*&state_0)[d_14->lane_0]) != 65536U)));
    if(_S1795 == 0U)
    {
        bit_stream_0 _S1796 = *d_14;
        uint _S1797 = bytes_read_0(&_S1796, s_15);
        _S1783 = _S1797 == (s_15->bytes_0);
    }
    else
    {
        _S1783 = false;
    }
    if(_S1783)
    {
        component_13 = 64U;
    }
    else
    {
        component_13 = 65U;
    }
    return component_13;
}

static __device__ void save_strip_0(bit_stream_0 * d_15, uint keep_4)
{
    uint _S1798 = d_15->lane_0;
    *(&(globalParams_0->stripStates_0)[keep_4 + d_15->lane_0]) = (*&state_0)[d_15->lane_0];
    if(_S1798 == 0U)
    {
        *(&(globalParams_0->stripStates_0)[keep_4 + 32U]) = d_15->next_2;
    }
    if(_S1798 == 1U)
    {
        *(&(globalParams_0->stripStates_0)[keep_4 + 33U]) = d_15->raw_0;
    }
    uint i_35 = _S1798;
    for(;;)
    {
        if(i_35 < 176U)
        {
        }
        else
        {
            break;
        }
        *(&(globalParams_0->stripStates_0)[keep_4 + 34U + i_35]) = (*&known_0)[i_35];
        i_35 = i_35 + 32U;
    }
    return;
}

extern "C" __global__ void unpack()
{
    uint number_4 = blockIdx.x;
    uint lane_10 = threadIdx.x;
    uint _S1799 = 1U + number_4;
    uint * _S1800 = (&(globalParams_0->status_0)[_S1799]);
    uint start_1 = *_S1800;
    uint keep_5 = number_4 * 210U;
    if((*_S1800) >= 64U)
    {
        return;
    }
    uint _S1801 = __ldg((&(globalParams_0->jobs_0)[0U]));
    wavelet_strip_0 _S1802 = slang_ldg_1((&(globalParams_0->strips_0)[_S1801 + number_4]));
    bool _S1803 = lane_10 == 0U;
    if(_S1803)
    {
        (*&ends_0)[int(0)] = _S1802.word_0;
        (*&ends_0)[int(1)] = _S1802.word_0 + (_S1802.bytes_0 + 3U) / 4U;
        (*&ends_0)[int(2)] = 8U * ((0U - _S1802.bytes_0) & 3U);
    }
    if(lane_10 < 22U)
    {
        wavelet_strip_0 _S1804 = _S1802;
        uint _S1805 = pairs_before_0(&_S1804, lane_10);
        (*&first_38)[lane_10] = _S1805;
    }
    wavelet_strip_0 _S1806 = _S1802;
    bit_stream_0 _S1807 = begin_strip_0(&_S1806, lane_10);
    bit_stream_0 d_16 = _S1807;
    if(start_1 != 0U)
    {
        restore_strip_0(&d_16, keep_5);
    }
    __syncthreads();
    uint _S1808 = start_1 + _S1802.parts_0;
    wavelet_strip_0 _S1809 = _S1802;
    uint _S1810 = read_parts_0(&d_16, &_S1809, start_1, _S1808);
    if(_S1810 < 64U)
    {
        bit_stream_0 _S1811 = d_16;
        save_strip_0(&_S1811, keep_5);
    }
    if(_S1803)
    {
        *(&(globalParams_0->status_0)[_S1799]) = _S1810;
    }
    return;
}

extern "C" __global__ void dequantize()
{
    uint _S1812 = __ldg((&(globalParams_0->jobs_0)[1U]));
    wavelet_strip_0 _S1813 = slang_ldg_1((&(globalParams_0->strips_0)[_S1812 + blockIdx.x]));
    if((_S1813.components_1) == 1U)
    {
        uint _S1814 = threadIdx.x;
        wavelet_strip_0 _S1815 = _S1813;
        coefficients_4(&_S1815, _S1814);
    }
    else
    {
        if((_S1813.components_1) == 2U)
        {
            uint _S1816 = threadIdx.x;
            wavelet_strip_0 _S1817 = _S1813;
            coefficients_3(&_S1817, _S1816);
        }
        else
        {
            if((_S1813.components_1) <= 4U)
            {
                uint _S1818 = threadIdx.x;
                wavelet_strip_0 _S1819 = _S1813;
                coefficients_2(&_S1819, _S1818);
            }
            else
            {
                if((_S1813.components_1) <= 6U)
                {
                    uint _S1820 = threadIdx.x;
                    wavelet_strip_0 _S1821 = _S1813;
                    coefficients_1(&_S1821, _S1820);
                }
                else
                {
                    uint _S1822 = threadIdx.x;
                    wavelet_strip_0 _S1823 = _S1813;
                    coefficients_0(&_S1823, _S1822);
                }
            }
        }
    }
    return;
}

extern "C" __global__ void synth_coarse()
{
    component_job_0 j_7 = component_job_at_0(2U, blockIdx.x);
    int _S1824 = __ldg(&(&(globalParams_0->tiles_0)[j_7.tile_18])->depths_0);
    int depth_12 = _S1824 - int(1);
    for(;;)
    {
        if(depth_12 > int(2))
        {
        }
        else
        {
            break;
        }
        wave_up_2(threadIdx.x, j_7.tile_18, j_7.component_5, uint(depth_12), int(0));
        __syncthreads();
        depth_12 = depth_12 - int(1);
    }
    return;
}

extern "C" __global__ void synth_2()
{
    wave_up_any_1(threadIdx.x, blockIdx.x);
    return;
}

extern "C" __global__ void synth_1()
{
    wave_up_any_0(threadIdx.x, blockIdx.x);
    return;
}

extern "C" __global__ void synth_0()
{
    component_job_0 j_8 = component_job_at_0(5U, blockIdx.x);
    wave_up_0(threadIdx.x, j_8.tile_18, j_8.component_5, 0U, j_8.left_9 / int(2));
    return;
}

__device__ __shared__ FixedArray<FixedArray<int, 134> , 8>  ring_0;

__device__ __shared__ FixedArray<FixedArray<FixedArray<int2 , 134> , 3> , 2>  others_0;

__device__ __shared__ FixedArray<uint, 134>  slopes_0;

static __device__ uint slope_0(int a_41, int b_41, int twice_0)
{
    return (U32_min(((uint((I32_abs((a_41 + b_41 - twice_0)))) + 1U) >> int(1)), (1310U)));
}

extern "C" __global__ void filter_own()
{
    uint i_36 = threadIdx.x;
    component_job_0 j_9 = component_job_at_0(6U, blockIdx.x);
    int _S1825 = __ldg(&(&(globalParams_0->tiles_0)[j_9.tile_18])->paddedRows_0);
    int _S1826 = __ldg(&(&(globalParams_0->tiles_0)[j_9.tile_18])->paddedCols_0);
    int _S1827 = (I32_min((int(128)), (_S1826 - j_9.left_9)));
    uint area_10 = uint(_S1825 * _S1826);
    uint _S1828 = __ldg(&(&(globalParams_0->tiles_0)[j_9.tile_18])->depthStart_0[int(0)]);
    uint _S1829 = j_9.component_5 * area_10;
    uint _S1830 = _S1828 + _S1829;
    uint _S1831 = __ldg(&(&(globalParams_0->tiles_0)[j_9.tile_18])->coefs_0);
    uint _S1832 = _S1831 + _S1829 + uint(j_9.left_9);
    uint _S1833 = __ldg(&(&(globalParams_0->tiles_0)[j_9.tile_18])->ownFilter_0[j_9.component_5]);
    uint _S1834 = _S1833 & 15U;
    uint _S1835 = (_S1833 >> int(4)) & 15U;
    uint _S1836 = __ldg(&(&(globalParams_0->tiles_0)[j_9.tile_18])->ownTaps_0);
    uint _S1837 = _S1836 + (_S1833 >> int(20)) * 9U;
    int _S1838 = __ldg(&(&(globalParams_0->tiles_0)[j_9.tile_18])->limits_0[int(7)]);
    FixedArray<int, 7>  limits_4;
    int _S1839 = __ldg(&(&(globalParams_0->tiles_0)[j_9.tile_18])->limits_0[0U]);
    limits_4[0U] = _S1839;
    int _S1840 = __ldg(&(&(globalParams_0->tiles_0)[j_9.tile_18])->limits_0[1U]);
    limits_4[1U] = _S1840;
    int _S1841 = __ldg(&(&(globalParams_0->tiles_0)[j_9.tile_18])->limits_0[2U]);
    limits_4[2U] = _S1841;
    int _S1842 = __ldg(&(&(globalParams_0->tiles_0)[j_9.tile_18])->limits_0[3U]);
    limits_4[3U] = _S1842;
    int _S1843 = __ldg(&(&(globalParams_0->tiles_0)[j_9.tile_18])->limits_0[4U]);
    limits_4[4U] = _S1843;
    int _S1844 = __ldg(&(&(globalParams_0->tiles_0)[j_9.tile_18])->limits_0[5U]);
    limits_4[5U] = _S1844;
    int _S1845 = __ldg(&(&(globalParams_0->tiles_0)[j_9.tile_18])->limits_0[6U]);
    limits_4[6U] = _S1845;
    FixedArray<uint, 3>  other_1;
    other_1[0U] = _S1828 + ((_S1833 >> 8U) & 15U) * area_10;
    other_1[1U] = _S1828 + ((_S1833 >> 12U) & 15U) * area_10;
    other_1[2U] = _S1828 + ((_S1833 >> 16U) & 15U) * area_10;
    bool _S1846 = i_36 < uint(_S1827 + int(6));
    bool _S1847;
    if(i_36 >= 3U)
    {
        _S1847 = i_36 < uint(_S1827 + int(3));
    }
    else
    {
        _S1847 = false;
    }
    int _S1848 = int(i_36);
    uint _S1849 = uint(mirrored_0(j_9.left_9 + _S1848 - int(3), _S1826));
    FixedArray<int, 7>  mine_2;
    mine_2[int(0)] = int(0);
    mine_2[int(1)] = int(0);
    mine_2[int(2)] = int(0);
    mine_2[int(3)] = int(0);
    mine_2[int(4)] = int(0);
    mine_2[int(5)] = int(0);
    mine_2[int(6)] = int(0);
    FixedArray<int, 4>  sample_0;
    sample_0[int(0)] = int(0);
    sample_0[int(1)] = int(0);
    sample_0[int(2)] = int(0);
    sample_0[int(3)] = int(0);
    FixedArray<int, 3>  _S1850 = { {
        int(0), int(0), int(0)
    } };
    FixedArray<FixedArray<int, 3> , 3>  around_0;
    around_0[int(0)] = _S1850;
    around_0[int(1)] = _S1850;
    around_0[int(2)] = _S1850;
    five_rows_0 gradients_2 = five_rows_x24init_0();
    int y_27 = int(-6);
    for(;;)
    {
        if(y_27 < _S1825)
        {
        }
        else
        {
            break;
        }
        mine_2[0U] = mine_2[1U];
        mine_2[1U] = mine_2[2U];
        mine_2[2U] = mine_2[3U];
        mine_2[3U] = mine_2[4U];
        mine_2[4U] = mine_2[5U];
        mine_2[5U] = mine_2[6U];
        sample_0[0U] = sample_0[1U];
        sample_0[1U] = sample_0[2U];
        sample_0[2U] = sample_0[3U];
        if(_S1846)
        {
            int _S1851 = y_27 + int(3);
            int * _S1852 = (&(globalParams_0->samples_0)[_S1830 + uint(mirrored_0(_S1851, _S1825) * _S1826) + _S1849]);
            sample_0[int(3)] = *_S1852;
            int _S1853 = (*_S1852 + int(4)) >> int(3);
            mine_2[int(6)] = _S1853;
            (*&ring_0)[_S1851 & int(7)][i_36] = _S1853;
        }
        bool _S1854;
        if(y_27 >= int(-2))
        {
            _S1854 = _S1846;
        }
        else
        {
            _S1854 = false;
        }
        if(_S1854)
        {
            uint _S1855 = uint(mirrored_0(y_27 + int(1), _S1825) * _S1826);
            if(0U < _S1835)
            {
                around_0[0U][int(0)] = around_0[0U][int(1)];
                around_0[0U][int(1)] = around_0[0U][int(2)];
                int _S1856 = (*(&(globalParams_0->samples_0)[other_1[0U] + _S1855 + _S1849]) + int(4)) >> int(3);
                around_0[0U][int(2)] = _S1856;
                (*&others_0)[y_27 & int(1)][0U][i_36] = make_int2 (around_0[0U][int(0)] + _S1856, around_0[0U][int(1)]);
            }
            if(1U < _S1835)
            {
                around_0[1U][int(0)] = around_0[1U][int(1)];
                around_0[1U][int(1)] = around_0[1U][int(2)];
                int _S1857 = (*(&(globalParams_0->samples_0)[other_1[1U] + _S1855 + _S1849]) + int(4)) >> int(3);
                around_0[1U][int(2)] = _S1857;
                (*&others_0)[y_27 & int(1)][1U][i_36] = make_int2 (around_0[1U][int(0)] + _S1857, around_0[1U][int(1)]);
            }
            if(2U < _S1835)
            {
                around_0[2U][int(0)] = around_0[2U][int(1)];
                around_0[2U][int(1)] = around_0[2U][int(2)];
                int _S1858 = (*(&(globalParams_0->samples_0)[other_1[2U] + _S1855 + _S1849]) + int(4)) >> int(3);
                around_0[2U][int(2)] = _S1858;
                (*&others_0)[y_27 & int(1)][2U][i_36] = make_int2 (around_0[2U][int(0)] + _S1858, around_0[2U][int(1)]);
            }
        }
        __syncthreads();
        bool _S1859 = _S1834 > 1U;
        bool _S1860;
        if(_S1859)
        {
            if(y_27 >= int(-4))
            {
                _S1860 = i_36 > 0U;
            }
            else
            {
                _S1860 = false;
            }
            bool _S1861;
            if(_S1860)
            {
                _S1861 = i_36 < uint(_S1827 + int(5));
            }
            else
            {
                _S1861 = false;
            }
            if(_S1861)
            {
                int twice_1 = int(2) * mine_2[int(5)];
                (*&slopes_0)[i_36] = slope_0((*&ring_0)[uint((y_27 + int(2)) & int(7))][i_36 - 1U], (*&ring_0)[uint((y_27 + int(2)) & int(7))][i_36 + 1U], twice_1) + slope_0(mine_2[int(4)], mine_2[int(6)], twice_1);
            }
            __syncthreads();
        }
        if(!_S1847)
        {
            _S1860 = true;
        }
        else
        {
            _S1860 = y_27 < int(-4);
        }
        if(_S1860)
        {
            y_27 = y_27 + int(1);
            continue;
        }
        uint activity_0;
        if(_S1859)
        {
            five_rows_add_0(&gradients_2, (*&slopes_0)[i_36 - 2U] + (*&slopes_0)[i_36 - 1U] + (*&slopes_0)[i_36] + (*&slopes_0)[i_36 + 1U] + (*&slopes_0)[i_36 + 2U]);
            FixedArray<int, 7>  _S1862 = limits_4;
            uint _S1863 = activity_of_0((&gradients_2)->sum_11, &_S1862);
            activity_0 = _S1863;
        }
        else
        {
            activity_0 = 0U;
        }
        if(y_27 < int(0))
        {
            y_27 = y_27 + int(1);
            continue;
        }
        FixedArray<uint, 9>  taps_0;
        uint _S1864 = _S1837 + 9U * activity_0;
        uint _S1865 = __ldg((&(globalParams_0->ownTaps_1)[_S1864]));
        taps_0[0U] = _S1865;
        uint _S1866 = __ldg((&(globalParams_0->ownTaps_1)[_S1864 + 1U]));
        taps_0[1U] = _S1866;
        uint _S1867 = __ldg((&(globalParams_0->ownTaps_1)[_S1864 + 2U]));
        taps_0[2U] = _S1867;
        uint _S1868 = __ldg((&(globalParams_0->ownTaps_1)[_S1864 + 3U]));
        taps_0[3U] = _S1868;
        uint _S1869 = __ldg((&(globalParams_0->ownTaps_1)[_S1864 + 4U]));
        taps_0[4U] = _S1869;
        uint _S1870 = __ldg((&(globalParams_0->ownTaps_1)[_S1864 + 5U]));
        taps_0[5U] = _S1870;
        uint _S1871 = __ldg((&(globalParams_0->ownTaps_1)[_S1864 + 6U]));
        taps_0[6U] = _S1871;
        uint _S1872 = __ldg((&(globalParams_0->ownTaps_1)[_S1864 + 7U]));
        taps_0[7U] = _S1872;
        uint _S1873 = __ldg((&(globalParams_0->ownTaps_1)[_S1864 + 8U]));
        taps_0[8U] = _S1873;
        uint _S1874 = i_36 + 1U;
        int a_42 = saturated_0((*&ring_0)[y_27 & int(7)][_S1874] - mine_2[int(3)]);
        uint _S1875 = i_36 + 4294967295U;
        int b_42 = saturated_0((*&ring_0)[y_27 & int(7)][_S1875] - mine_2[int(3)]);
        int _S1876 = - _S1838;
        uint _S1877 = i_36 + 2U;
        int a_43 = saturated_0((*&ring_0)[y_27 & int(7)][_S1877] - mine_2[int(3)]);
        uint _S1878 = i_36 + 4294967294U;
        int b_43 = saturated_0((*&ring_0)[y_27 & int(7)][_S1878] - mine_2[int(3)]);
        int a_44 = saturated_0((*&ring_0)[y_27 & int(7)][i_36 + 3U] - mine_2[int(3)]);
        int b_44 = saturated_0((*&ring_0)[y_27 & int(7)][i_36 + 4294967293U] - mine_2[int(3)]);
        int a_45 = saturated_0(mine_2[int(4)] - mine_2[int(3)]);
        int b_45 = saturated_0(mine_2[int(2)] - mine_2[int(3)]);
        int a_46 = saturated_0(mine_2[int(5)] - mine_2[int(3)]);
        int b_46 = saturated_0(mine_2[int(1)] - mine_2[int(3)]);
        int a_47 = saturated_0(mine_2[int(6)] - mine_2[int(3)]);
        int b_47 = saturated_0(mine_2[int(0)] - mine_2[int(3)]);
        int a_48 = saturated_0((*&ring_0)[(y_27 + int(1)) & int(7)][_S1874] - mine_2[int(3)]);
        int b_48 = saturated_0((*&ring_0)[(y_27 + int(-1)) & int(7)][_S1875] - mine_2[int(3)]);
        int a_49 = saturated_0((*&ring_0)[(y_27 + int(1)) & int(7)][_S1875] - mine_2[int(3)]);
        int b_49 = saturated_0((*&ring_0)[(y_27 + int(-1)) & int(7)][_S1874] - mine_2[int(3)]);
        int a_50 = saturated_0((*&ring_0)[(y_27 + int(1)) & int(7)][_S1877] - mine_2[int(3)]);
        int b_50 = saturated_0((*&ring_0)[(y_27 + int(-1)) & int(7)][_S1878] - mine_2[int(3)]);
        int a_51 = saturated_0((*&ring_0)[(y_27 + int(1)) & int(7)][_S1878] - mine_2[int(3)]);
        int b_51 = saturated_0((*&ring_0)[(y_27 + int(-1)) & int(7)][_S1877] - mine_2[int(3)]);
        int a_52 = saturated_0((*&ring_0)[(y_27 + int(2)) & int(7)][_S1874] - mine_2[int(3)]);
        int b_52 = saturated_0((*&ring_0)[(y_27 + int(-2)) & int(7)][_S1875] - mine_2[int(3)]);
        int a_53 = saturated_0((*&ring_0)[(y_27 + int(2)) & int(7)][_S1875] - mine_2[int(3)]);
        int b_53 = saturated_0((*&ring_0)[(y_27 + int(-2)) & int(7)][_S1874] - mine_2[int(3)]);
        int sum_23 = int(16) + (byte_of_0(taps_0[int(0)], 0U) * saturated_0(a_42 + b_42) + byte_of_0(taps_0[int(3)], 0U) * (clamp_1(a_42, _S1876, _S1838) + clamp_1(b_42, _S1876, _S1838))) + (byte_of_0(taps_0[int(0)], 1U) * saturated_0(a_43 + b_43) + byte_of_0(taps_0[int(3)], 1U) * (clamp_1(a_43, _S1876, _S1838) + clamp_1(b_43, _S1876, _S1838))) + (byte_of_0(taps_0[int(0)], 2U) * saturated_0(a_44 + b_44) + byte_of_0(taps_0[int(3)], 2U) * (clamp_1(a_44, _S1876, _S1838) + clamp_1(b_44, _S1876, _S1838))) + (byte_of_0(taps_0[int(0)], 3U) * saturated_0(a_45 + b_45) + byte_of_0(taps_0[int(3)], 3U) * (clamp_1(a_45, _S1876, _S1838) + clamp_1(b_45, _S1876, _S1838))) + (byte_of_0(taps_0[int(1)], 0U) * saturated_0(a_46 + b_46) + byte_of_0(taps_0[int(4)], 0U) * (clamp_1(a_46, _S1876, _S1838) + clamp_1(b_46, _S1876, _S1838))) + (byte_of_0(taps_0[int(1)], 1U) * saturated_0(a_47 + b_47) + byte_of_0(taps_0[int(4)], 1U) * (clamp_1(a_47, _S1876, _S1838) + clamp_1(b_47, _S1876, _S1838))) + (byte_of_0(taps_0[int(1)], 2U) * saturated_0(a_48 + b_48) + byte_of_0(taps_0[int(4)], 2U) * (clamp_1(a_48, _S1876, _S1838) + clamp_1(b_48, _S1876, _S1838))) + (byte_of_0(taps_0[int(1)], 3U) * saturated_0(a_49 + b_49) + byte_of_0(taps_0[int(4)], 3U) * (clamp_1(a_49, _S1876, _S1838) + clamp_1(b_49, _S1876, _S1838))) + (byte_of_0(taps_0[int(2)], 0U) * saturated_0(a_50 + b_50) + byte_of_0(taps_0[int(5)], 0U) * (clamp_1(a_50, _S1876, _S1838) + clamp_1(b_50, _S1876, _S1838))) + (byte_of_0(taps_0[int(2)], 1U) * saturated_0(a_51 + b_51) + byte_of_0(taps_0[int(5)], 1U) * (clamp_1(a_51, _S1876, _S1838) + clamp_1(b_51, _S1876, _S1838))) + (byte_of_0(taps_0[int(2)], 2U) * saturated_0(a_52 + b_52) + byte_of_0(taps_0[int(5)], 2U) * (clamp_1(a_52, _S1876, _S1838) + clamp_1(b_52, _S1876, _S1838))) + (byte_of_0(taps_0[int(2)], 3U) * saturated_0(a_53 + b_53) + byte_of_0(taps_0[int(5)], 3U) * (clamp_1(a_53, _S1876, _S1838) + clamp_1(b_53, _S1876, _S1838)));
        int sum_24;
        if(0U < _S1835)
        {
            int _S1879 = (*&others_0)[y_27 & int(1)][0U][i_36].y;
            int _S1880 = int(2) * _S1879;
            sum_24 = sum_23 + (byte_of_0(taps_0[6U], 0U) * saturated_0((*&others_0)[y_27 & int(1)][0U][i_36 - 1U].y + (*&others_0)[y_27 & int(1)][0U][_S1874].y - _S1880) + byte_of_0(taps_0[6U], 1U) * saturated_0((*&others_0)[y_27 & int(1)][0U][i_36].x - _S1880) + byte_of_0(taps_0[6U], 2U) * saturated_0((*&others_0)[y_27 & int(1)][0U][i_36 - 1U].x + (*&others_0)[y_27 & int(1)][0U][_S1874].x - int(4) * _S1879));
        }
        else
        {
            sum_24 = sum_23;
        }
        int sum_25;
        if(1U < _S1835)
        {
            int _S1881 = (*&others_0)[y_27 & int(1)][1U][i_36].y;
            int _S1882 = int(2) * _S1881;
            sum_25 = sum_24 + (byte_of_0(taps_0[6U], 3U) * saturated_0((*&others_0)[y_27 & int(1)][1U][i_36 - 1U].y + (*&others_0)[y_27 & int(1)][1U][_S1874].y - _S1882) + byte_of_0(taps_0[7U], 0U) * saturated_0((*&others_0)[y_27 & int(1)][1U][i_36].x - _S1882) + byte_of_0(taps_0[7U], 1U) * saturated_0((*&others_0)[y_27 & int(1)][1U][i_36 - 1U].x + (*&others_0)[y_27 & int(1)][1U][_S1874].x - int(4) * _S1881));
        }
        else
        {
            sum_25 = sum_24;
        }
        int sum_26;
        if(2U < _S1835)
        {
            int _S1883 = (*&others_0)[y_27 & int(1)][2U][i_36].y;
            int _S1884 = int(2) * _S1883;
            sum_26 = sum_25 + (byte_of_0(taps_0[7U], 2U) * saturated_0((*&others_0)[y_27 & int(1)][2U][i_36 - 1U].y + (*&others_0)[y_27 & int(1)][2U][_S1874].y - _S1884) + byte_of_0(taps_0[7U], 3U) * saturated_0((*&others_0)[y_27 & int(1)][2U][i_36].x - _S1884) + byte_of_0(taps_0[8U], 0U) * saturated_0((*&others_0)[y_27 & int(1)][2U][i_36 - 1U].x + (*&others_0)[y_27 & int(1)][2U][_S1874].x - int(4) * _S1883));
        }
        else
        {
            sum_26 = sum_25;
        }
        *(&(globalParams_0->samples_0)[_S1832 + uint(y_27 * _S1826) + uint(_S1848) - 3U]) = sample_0[int(0)] + (sum_26 >> int(5));
        y_27 = y_27 + int(1);
    }
    return;
}

static __device__ wavelet_ref_0 slang_ldg_2(wavelet_ref_0 * ptr_2)
{
    uint _S1885 = __ldg(&ptr_2->plane_1);
    int _S1886 = __ldg(&ptr_2->stride_0);
    int _S1887 = __ldg(&ptr_2->rows_2);
    int _S1888 = __ldg(&ptr_2->cols_2);
    int _S1889 = __ldg(&ptr_2->repeat_1);
    int _S1890 = __ldg(&ptr_2->top_1);
    int _S1891 = __ldg(&ptr_2->left_1);
    int _S1892 = __ldg(&ptr_2->ratio_0);
    int _S1893 = __ldg(&ptr_2->centerRow_0);
    int _S1894 = __ldg(&ptr_2->centerCol_0);
    uint _S1895 = __ldg(&ptr_2->reduced_1);
    int _S1896 = __ldg(&ptr_2->reducedRows_0);
    int _S1897 = __ldg(&ptr_2->reducedCols_0);
    wavelet_ref_0 _S1898 = { _S1885, _S1886, _S1887, _S1888, _S1889, _S1890, _S1891, _S1892, _S1893, _S1894, _S1895, _S1896, _S1897 };
    return _S1898;
}

extern "C" __global__ void reduce()
{
    uint job_4 = job_at_0(7U, blockIdx.x);
    uint _S1899 = __ldg(&(&(globalParams_0->tiles_0)[tile_of_0(job_4)])->firstRef_0);
    wavelet_ref_0 _S1900 = slang_ldg_2((&(globalParams_0->refs_1)[_S1899 + plane_of_0(job_4)]));
    uint first_40 = part_of_0(job_4) * 4096U;
    uint _S1901 = (U32_min((first_40 + 4096U), (uint(_S1900.reducedRows_0 * _S1900.reducedCols_0))));
    int _S1902 = int(2) * _S1900.ratio_0;
    uint _S1903 = 2U * uint(_S1900.ratio_0 * _S1900.ratio_0 * _S1900.ratio_0 * _S1900.ratio_0);
    uint n_43 = first_40 + threadIdx.x;
    for(;;)
    {
        if(n_43 < _S1901)
        {
        }
        else
        {
            break;
        }
        uint _S1904 = uint(_S1900.reducedCols_0);
        uint _S1905 = n_43 / _S1904;
        int centerRow_1 = _S1900.centerRow_0 + _S1902 * int(_S1905);
        uint _S1906 = n_43 % _S1904;
        int _S1907 = _S1900.centerCol_0 + _S1902 * int(_S1906);
        int y_28 = ((centerRow_1 - _S1902) >> int(1)) + int(1);
        uint sum_27 = _S1903;
        for(;;)
        {
            int _S1908 = int(2) * y_28;
            if(_S1908 < (centerRow_1 + _S1902))
            {
            }
            else
            {
                break;
            }
            int _S1909 = mirror_1(y_28, _S1900.rows_2);
            uint _S1910 = _S1900.plane_1 + uint((I32_max((_S1909 * _S1900.repeat_1 + _S1900.top_1), (int(0)))) * _S1900.stride_0);
            int x_45 = ((_S1907 - _S1902) >> int(1)) + int(1);
            uint rowSum_0 = 0U;
            for(;;)
            {
                int _S1911 = int(2) * x_45;
                if(_S1911 < (_S1907 + _S1902))
                {
                }
                else
                {
                    break;
                }
                int _S1912 = mirror_1(x_45, _S1900.cols_2);
                uint rowSum_1 = rowSum_0 + uint(_S1902 - (I32_abs((_S1911 - _S1907)))) * uint(*(&(globalParams_0->output_0)[_S1910 + uint((I32_max((_S1912 * _S1900.repeat_1 + _S1900.left_1), (int(0)))))]));
                x_45 = x_45 + int(1);
                rowSum_0 = rowSum_1;
            }
            uint sum_28 = sum_27 + uint(_S1902 - (I32_abs((_S1908 - centerRow_1)))) * rowSum_0;
            y_28 = y_28 + int(1);
            sum_27 = sum_28;
        }
        ushort * _S1913 = (&(globalParams_0->reduced_2)[_S1900.reduced_1 + n_43]);
        uint _S1914 = sum_27 / (2U * _S1903);
        *_S1913 = ushort(_S1914);
        n_43 = n_43 + 256U;
    }
    return;
}

extern "C" __global__ void mix()
{
    uint job_5 = job_at_0(8U, blockIdx.x);
    uint tile_21 = tile_of_0(job_5);
    uint first_41 = part_of_0(job_5) * 4096U;
    int _S1915 = __ldg(&(&(globalParams_0->tiles_0)[tile_21])->bands_0);
    if(_S1915 == int(1))
    {
        mix_part_4(tile_21, first_41, threadIdx.x);
    }
    else
    {
        int _S1916 = __ldg(&(&(globalParams_0->tiles_0)[tile_21])->bands_0);
        if(_S1916 == int(2))
        {
            mix_part_3(tile_21, first_41, threadIdx.x);
        }
        else
        {
            int _S1917 = __ldg(&(&(globalParams_0->tiles_0)[tile_21])->bands_0);
            if(_S1917 <= int(4))
            {
                mix_part_2(tile_21, first_41, threadIdx.x);
            }
            else
            {
                int _S1918 = __ldg(&(&(globalParams_0->tiles_0)[tile_21])->bands_0);
                if(_S1918 <= int(6))
                {
                    mix_part_1(tile_21, first_41, threadIdx.x);
                }
                else
                {
                    mix_part_0(tile_21, first_41, threadIdx.x);
                }
            }
        }
    }
    return;
}

extern "C" __global__ void align_cols()
{
    uint job_6 = job_at_0(9U, blockIdx.x);
    uint tile_22 = tile_of_0(job_6);
    uint band_1 = plane_of_0(job_6);
    int column_5 = int(part_of_0(job_6)) * int(128) + int(threadIdx.x);
    int _S1919 = __ldg(&(&(globalParams_0->tiles_0)[tile_22])->paddedCols_0);
    if(column_5 >= _S1919)
    {
        return;
    }
    uint _S1920 = __ldg(&(&(globalParams_0->tiles_0)[tile_22])->depthStart_0[int(0)]);
    int _S1921 = __ldg(&(&(globalParams_0->tiles_0)[tile_22])->paddedRows_0);
    uint first_42 = _S1920 + band_1 * uint(_S1921) * uint(_S1919) + uint(column_5);
    uint _S1922 = 2U * band_1;
    int _S1923 = __ldg(&(&(globalParams_0->tiles_0)[tile_22])->shift_0[_S1922]);
    int _S1924 = __ldg(&(&(globalParams_0->tiles_0)[tile_22])->passes_0[_S1922]);
    if(_S1924 == int(1))
    {
        shift_column_1(tile_22, first_42, _S1919, column_5, _S1923, int(1));
    }
    else
    {
        int left_22 = _S1924;
        for(;;)
        {
            if(left_22 > int(0))
            {
            }
            else
            {
                break;
            }
            shift_column_0(tile_22, first_42, _S1919, column_5, _S1923, (I32_min((left_22), (int(4)))));
            left_22 = left_22 - int(4);
        }
    }
    return;
}

extern "C" __global__ void align_rows()
{
    uint job_7 = job_at_0(10U, blockIdx.x);
    uint tile_23 = tile_of_0(job_7);
    uint band_2 = plane_of_0(job_7);
    int row_13 = int(part_of_0(job_7)) * int(64) + int(threadIdx.x);
    uint _S1925 = __ldg(&(&(globalParams_0->tiles_0)[tile_23])->depthStart_0[int(0)]);
    int _S1926 = __ldg(&(&(globalParams_0->tiles_0)[tile_23])->paddedRows_0);
    uint _S1927 = band_2 * uint(_S1926) + uint(row_13);
    int _S1928 = __ldg(&(&(globalParams_0->tiles_0)[tile_23])->paddedCols_0);
    uint first_43 = _S1925 + _S1927 * uint(_S1928);
    uint _S1929 = 2U * band_2 + 1U;
    int _S1930 = __ldg(&(&(globalParams_0->tiles_0)[tile_23])->shift_0[_S1929]);
    int _S1931 = __ldg(&(&(globalParams_0->tiles_0)[tile_23])->passes_0[_S1929]);
    if(_S1931 == int(1))
    {
        shift_row_1(tile_23, first_43, row_13, _S1930, int(1));
    }
    else
    {
        int left_23 = _S1931;
        for(;;)
        {
            if(left_23 > int(0))
            {
            }
            else
            {
                break;
            }
            shift_row_0(tile_23, first_43, row_13, _S1930, (I32_min((left_23), (int(4)))));
            left_23 = left_23 - int(4);
        }
    }
    return;
}

static __device__ bool only_holes_0(uint job_8)
{
    return (job_8 >> int(31)) != 0U;
}

extern "C" __global__ void store()
{
    uint job_9 = job_at_0(11U, blockIdx.x);
    uint tile_24 = tile_of_0(job_9);
    uint band_3 = plane_of_0(job_9);
    uint first_44 = part_of_0(job_9) * 4096U;
    int _S1932 = __ldg(&(&(globalParams_0->tiles_0)[tile_24])->cols_0);
    uint cols_14 = uint(_S1932);
    int _S1933 = __ldg(&(&(globalParams_0->tiles_0)[tile_24])->rows_0);
    uint _S1934 = uint(_S1933) * cols_14;
    uint _S1935 = __ldg(&(&(globalParams_0->tiles_0)[tile_24])->kind_0);
    int _S1936 = __ldg(&(&(globalParams_0->tiles_0)[tile_24])->paddedCols_0);
    uint paddedCols_1 = uint(_S1936);
    uint _S1937 = __ldg(&(&(globalParams_0->tiles_0)[tile_24])->depthStart_0[int(0)]);
    int _S1938 = __ldg(&(&(globalParams_0->tiles_0)[tile_24])->paddedRows_0);
    uint _S1939 = _S1937 + band_3 * uint(_S1938) * paddedCols_1;
    uint n_44 = first_44 + threadIdx.x;
    for(;;)
    {
        if(n_44 < (U32_min((first_44 + 4096U), (_S1934))))
        {
        }
        else
        {
            break;
        }
        uint y_29 = n_44 / cols_14;
        uint x_46 = n_44 % cols_14;
        uint v_48;
        if(only_holes_0(job_9))
        {
            uint at_31 = band_3 * _S1934 + n_44;
            uint _S1940 = __ldg(&(&(globalParams_0->tiles_0)[tile_24])->holes_0);
            uint _S1941 = __ldg((&(globalParams_0->holes_1)[_S1940 + at_31 / 32U]));
            if(((_S1941 >> (at_31 & 31U)) & 1U) == 0U)
            {
                n_44 = n_44 + 256U;
                continue;
            }
            v_48 = 0U;
        }
        else
        {
            if(_S1935 == 0U)
            {
                int _S1942 = *(&(globalParams_0->samples_0)[_S1939 + y_29 * paddedCols_1 + x_46]);
                int _S1943 = __ldg(&(&(globalParams_0->tiles_0)[tile_24])->pixelShift_0);
                int _S1944 = __ldg(&(&(globalParams_0->tiles_0)[tile_24])->minPixel_0);
                int _S1945 = __ldg(&(&(globalParams_0->tiles_0)[tile_24])->maxPixel_0);
                v_48 = to_pixel_0(_S1942, _S1943, _S1944, _S1945);
            }
            else
            {
                if(_S1935 == 1U)
                {
                    uint _S1946 = __ldg(&(&(globalParams_0->tiles_0)[tile_24])->stored_0);
                    ushort _S1947 = __ldg((&(globalParams_0->words_0)[_S1946 + band_3 * _S1934 + n_44]));
                    v_48 = uint(_S1947);
                }
                else
                {
                    v_48 = 0U;
                }
            }
        }
        store_pixel_0(tile_24, band_3, int(y_29), int(x_46), v_48);
        n_44 = n_44 + 256U;
    }
    return;
}

