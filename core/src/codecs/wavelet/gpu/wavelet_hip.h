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
