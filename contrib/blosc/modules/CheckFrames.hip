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

struct zs_CheckFrames_Consts_0
{
    uint frameCount_0;
};

struct GlobalParams_0
{
    StructuredBuffer<uint> ZsCompressedData_0;
    StructuredBuffer<zs_Range_0> ZsFramesRefs_0;
    StructuredBuffer<zs_Range_0> ZsUnCompressedFramesRefs_0;
    RWStructuredBuffer<uint> ZsFrameStatus_0;
    RWStructuredBuffer<uint> ZsFrameInfo_0;
    StructuredBuffer<zs_CheckFrames_Consts_0> ZsConsts_0;
};

extern "C" { __constant__ GlobalParams_0 SLANG_globalParams; }
#define globalParams_0 (&SLANG_globalParams)
static __device__ zs_CheckFrames_Consts_0 slang_ldg_0(zs_CheckFrames_Consts_0 * ptr_0)
{
    uint _S1 = __ldg(&ptr_0->frameCount_0);
    zs_CheckFrames_Consts_0 _S2 = { _S1 };
    return _S2;
}

static __device__ zs_Range_0 slang_ldg_1(zs_Range_0 * ptr_1)
{
    uint _S3 = __ldg(&ptr_1->offs_0);
    uint _S4 = __ldg(&ptr_1->size_0);
    zs_Range_0 _S5 = { _S3, _S4 };
    return _S5;
}

static __device__ uint zs_Load_0(StructuredBuffer<uint> data_0, uint pos_0)
{
    uint shift_0 = (pos_0 & 3U) * 8U;
    uint _S6 = pos_0 >> 2U;
    uint _S7 = __ldg((&(data_0)[_S6]));
    if(shift_0 == 0U)
    {
        return _S7;
    }
    uint _S8 = _S7 >> shift_0;
    uint _S9 = __ldg((&(data_0)[_S6 + 1U]));
    return _S8 | (_S9 << (32U - shift_0));
}

static __device__ uint zs_Byte_0(StructuredBuffer<uint> data_1, uint pos_1)
{
    uint _S10 = __ldg((&(data_1)[pos_1 >> 2U]));
    return (_S10 >> ((pos_1 & 3U) * 8U)) & 255U;
}

static __device__ uint zs_BlockLimit_0(uint content_0)
{
    return 16U + (content_0 >> 9U);
}

__device__ __shared__ FixedArray<uint, 2048>  zs_Count_0;

static __device__ uint zs_HighBit_0(uint x_0)
{
    return (U32_firstbithigh((x_0)));
}

static __device__ uint zs_FseHeader_0(StructuredBuffer<uint> data_2, uint * pos_2, uint end_0, uint logMax_0, uint symbolMax_0, uint base_0, bool keep_0)
{
    uint log_0 = 5U + ((zs_Byte_0(data_2, *pos_2)) & 15U);
    if(log_0 > logMax_0)
    {
        return 0U;
    }
    uint remain_0 = 1U << log_0;
    uint symbol_0 = 0U;
    uint bit_0 = 4U;
    for(;;)
    {
        if(remain_0 > 0U)
        {
        }
        else
        {
            break;
        }
        if(symbol_0 >= symbolMax_0)
        {
            return 0U;
        }
        uint width_0 = zs_HighBit_0(remain_0 + 1U) + 1U;
        uint _S11 = width_0 - 1U;
        uint half_0 = 1U << _S11;
        uint _S12 = 2U * half_0;
        uint spare_0 = _S12 - 2U - remain_0;
        uint value_0 = ((zs_Load_0(data_2, *pos_2)) >> bit_0) & (_S12 - 1U);
        uint _S13 = value_0 & (half_0 - 1U);
        uint bit_1;
        uint value_1;
        if(_S13 < spare_0)
        {
            bit_1 = bit_0 + _S11;
            value_1 = _S13;
        }
        else
        {
            if(value_0 >= half_0)
            {
                bit_1 = value_0 - spare_0;
            }
            else
            {
                bit_1 = value_0;
            }
            uint _S14 = bit_1;
            bit_1 = bit_0 + width_0;
            value_1 = _S14;
        }
        uint _S15 = *pos_2 + (bit_1 >> 3U);
        *pos_2 = _S15;
        uint bit_2 = bit_1 & 7U;
        uint _S16;
        if(bit_2 > 0U)
        {
            _S16 = 1U;
        }
        else
        {
            _S16 = 0U;
        }
        if((_S15 + _S16) > end_0)
        {
            return 0U;
        }
        bool _S17 = value_1 == 0U;
        uint cells_0;
        if(_S17)
        {
            cells_0 = 1U;
        }
        else
        {
            cells_0 = value_1 - 1U;
        }
        uint run_0;
        if(keep_0)
        {
            if(_S17)
            {
                run_0 = 65535U;
            }
            else
            {
                run_0 = cells_0;
            }
            (*&zs_Count_0)[base_0 + symbol_0] = run_0;
        }
        uint remain_1 = remain_0 - cells_0;
        uint symbol_1 = symbol_0 + 1U;
        if(value_1 == 1U)
        {
            run_0 = 3U;
            uint bit_3 = bit_2;
            uint symbol_2 = symbol_1;
            for(;;)
            {
                if(run_0 == 3U)
                {
                }
                else
                {
                    break;
                }
                uint run_1 = ((zs_Load_0(data_2, *pos_2)) >> bit_3) & 3U;
                uint symbol_3 = symbol_2 + run_1;
                uint bit_4 = bit_3 + 2U;
                uint _S18 = *pos_2 + (bit_4 >> 3U);
                *pos_2 = _S18;
                uint bit_5 = bit_4 & 7U;
                uint _S19;
                if(bit_5 > 0U)
                {
                    _S19 = 1U;
                }
                else
                {
                    _S19 = 0U;
                }
                if((_S18 + _S19) > end_0)
                {
                    return 0U;
                }
                run_0 = run_1;
                bit_3 = bit_5;
                symbol_2 = symbol_3;
            }
            symbol_0 = symbol_2;
            bit_0 = bit_3;
        }
        else
        {
            symbol_0 = symbol_1;
            bit_0 = bit_2;
        }
        remain_0 = remain_1;
    }
    if(bit_0 > 0U)
    {
        remain_0 = 1U;
    }
    else
    {
        remain_0 = 0U;
    }
    *pos_2 = *pos_2 + remain_0;
    return log_0;
}

__device__ __shared__ FixedArray<uint, 2048>  zs_Cell_0;

static __device__ void zs_FseBuild_0(uint log_1, uint base_1)
{
    uint size_1 = 1U << log_1;
    uint s_0 = 0U;
    uint free_0 = size_1;
    for(;;)
    {
        if(s_0 < 63U)
        {
        }
        else
        {
            break;
        }
        if(((*&zs_Count_0)[base_1 + s_0]) == 65535U)
        {
            uint free_1 = free_0 - 1U;
            (*&zs_Cell_0)[base_1 + free_1] = s_0;
            free_0 = free_1;
        }
        s_0 = s_0 + 1U;
    }
    uint _S20 = (size_1 >> 1U) + (size_1 >> 3U) + 3U;
    s_0 = 0U;
    uint cell_0 = 0U;
    for(;;)
    {
        if(s_0 < 63U)
        {
        }
        else
        {
            break;
        }
        if(((*&zs_Count_0)[base_1 + s_0]) == 65535U)
        {
            (*&zs_Count_0)[base_1 + s_0] = 1U;
            s_0 = s_0 + 1U;
            continue;
        }
        uint i_0 = (*&zs_Count_0)[base_1 + s_0];
        uint cell_1 = cell_0;
        for(;;)
        {
            if(i_0 > 0U)
            {
            }
            else
            {
                break;
            }
            (*&zs_Cell_0)[base_1 + cell_1] = s_0;
            uint _S21 = size_1 - 1U;
            cell_1 = (cell_1 + _S20) & _S21;
            for(;;)
            {
                if(cell_1 >= free_0)
                {
                }
                else
                {
                    break;
                }
                cell_1 = (cell_1 + _S20) & _S21;
            }
            i_0 = i_0 - 1U;
        }
        cell_0 = cell_1;
        s_0 = s_0 + 1U;
    }
    cell_0 = 0U;
    for(;;)
    {
        if(cell_0 < size_1)
        {
        }
        else
        {
            break;
        }
        uint next_0 = (*&zs_Count_0)[base_1 + (*&zs_Cell_0)[base_1 + cell_0]];
        (*&zs_Count_0)[base_1 + (*&zs_Cell_0)[base_1 + cell_0]] = (*&zs_Count_0)[base_1 + (*&zs_Cell_0)[base_1 + cell_0]] + 1U;
        uint bits_0 = log_1 - zs_HighBit_0(next_0);
        (*&zs_Cell_0)[base_1 + cell_0] = (((*&zs_Cell_0)[base_1 + cell_0]) | (bits_0 << 8U)) | (((next_0 << bits_0) - size_1) << 16U);
        cell_0 = cell_0 + 1U;
    }
    return;
}

static __device__ bool zs_CheckTree_0(StructuredBuffer<uint> data_3, uint * pos_3, uint end_1, uint lane_0)
{
    if((*pos_3) >= end_1)
    {
        return false;
    }
    uint first_0 = zs_Byte_0(data_3, *pos_3);
    *pos_3 = *pos_3 + 1U;
    uint i_1;
    uint symbolMax_1;
    uint state_0;
    uint sum_0;
    uint ones_0;
    bool more_0;
    if(first_0 >= 128U)
    {
        uint count_0 = first_0 - 127U;
        uint bytes_0 = (count_0 + 1U) >> 1U;
        if(bytes_0 > (end_1 - *pos_3))
        {
            return false;
        }
        i_1 = 0U;
        sum_0 = 0U;
        ones_0 = 0U;
        for(;;)
        {
            if(i_1 < count_0)
            {
            }
            else
            {
                break;
            }
            uint _S22 = zs_Byte_0(data_3, *pos_3 + (i_1 >> 1U));
            if((i_1 & 1U) != 0U)
            {
                symbolMax_1 = 0U;
            }
            else
            {
                symbolMax_1 = 4U;
            }
            uint weight_0 = (_S22 >> symbolMax_1) & 15U;
            uint sum_1 = sum_0 + ((1U << weight_0) >> 1U);
            if(weight_0 == 1U)
            {
                state_0 = 1U;
            }
            else
            {
                state_0 = 0U;
            }
            uint ones_1 = ones_0 + state_0;
            i_1 = i_1 + 1U;
            sum_0 = sum_1;
            ones_0 = ones_1;
        }
        *pos_3 = *pos_3 + bytes_0;
    }
    else
    {
        if(first_0 > (end_1 - *pos_3))
        {
            return false;
        }
        uint stop_0 = *pos_3 + first_0;
        uint base_2 = lane_0 * 64U;
        i_1 = 0U;
        for(;;)
        {
            if(i_1 < 64U)
            {
            }
            else
            {
                break;
            }
            (*&zs_Count_0)[base_2 + i_1] = 0U;
            i_1 = i_1 + 1U;
        }
        if(((zs_Byte_0(data_3, *pos_3)) & 15U) == 1U)
        {
            symbolMax_1 = 12U;
        }
        else
        {
            symbolMax_1 = 63U;
        }
        uint log_2 = zs_FseHeader_0(data_3, pos_3, stop_0, 6U, symbolMax_1, base_2, true);
        if(log_2 == 0U)
        {
            return false;
        }
        zs_FseBuild_0(log_2, base_2);
        if((*pos_3) >= stop_0)
        {
            return false;
        }
        uint _S23 = stop_0 - 1U;
        uint last_0 = zs_Byte_0(data_3, _S23);
        if(last_0 == 0U)
        {
            return false;
        }
        uint left_0 = (_S23 - *pos_3) * 8U + zs_HighBit_0(last_0);
        if(left_0 < (2U * log_2))
        {
            return false;
        }
        uint left_1 = left_0 - log_2;
        uint _S24 = (1U << log_2) - 1U;
        uint _S25 = ((zs_Load_0(data_3, *pos_3 + (left_1 >> 3U))) >> (left_1 & 7U)) & _S24;
        uint left_2 = left_1 - log_2;
        uint _S26 = ((zs_Load_0(data_3, *pos_3 + (left_2 >> 3U))) >> (left_2 & 7U)) & _S24;
        more_0 = true;
        state_0 = _S25;
        uint other_0 = _S26;
        uint count_1 = 0U;
        sum_0 = 0U;
        ones_0 = 0U;
        uint left_3 = left_2;
        for(;;)
        {
            if(more_0)
            {
            }
            else
            {
                break;
            }
            if(count_1 > 253U)
            {
                return false;
            }
            uint cell_2 = (*&zs_Cell_0)[base_2 + state_0];
            uint weight_1 = ((*&zs_Cell_0)[base_2 + state_0]) & 255U;
            if(weight_1 > 11U)
            {
                return false;
            }
            uint sum_2 = sum_0 + ((1U << weight_1) >> 1U);
            if(weight_1 == 1U)
            {
                i_1 = 1U;
            }
            else
            {
                i_1 = 0U;
            }
            uint ones_2 = ones_0 + i_1;
            uint count_2 = count_1 + 1U;
            uint bits_1 = (cell_2 >> 8U) & 255U;
            if(bits_1 > left_3)
            {
                uint weight_2 = ((*&zs_Cell_0)[base_2 + other_0]) & 255U;
                if(weight_2 > 11U)
                {
                    return false;
                }
                uint sum_3 = sum_2 + ((1U << weight_2) >> 1U);
                if(weight_2 == 1U)
                {
                    symbolMax_1 = 1U;
                }
                else
                {
                    symbolMax_1 = 0U;
                }
                uint ones_3 = ones_2 + symbolMax_1;
                more_0 = false;
                sum_0 = sum_3;
                ones_0 = ones_3;
            }
            else
            {
                uint left_4 = left_3 - bits_1;
                uint _S27 = (cell_2 >> 16U) + (((zs_Load_0(data_3, *pos_3 + (left_4 >> 3U))) >> (left_4 & 7U)) & ((1U << bits_1) - 1U));
                state_0 = other_0;
                other_0 = _S27;
                sum_0 = sum_2;
                ones_0 = ones_2;
                left_3 = left_4;
            }
            count_1 = count_2;
        }
        *pos_3 = stop_0;
    }
    if(sum_0 == 0U)
    {
        return false;
    }
    uint treeLog_0 = zs_HighBit_0(sum_0) + 1U;
    if(treeLog_0 > 11U)
    {
        return false;
    }
    uint rest_0 = (1U << treeLog_0) - sum_0;
    if((rest_0 & (rest_0 - 1U)) != 0U)
    {
        return false;
    }
    if(rest_0 == 1U)
    {
        i_1 = 1U;
    }
    else
    {
        i_1 = 0U;
    }
    uint ones_4 = ones_0 + i_1;
    if(ones_4 >= 2U)
    {
        more_0 = (ones_4 & 1U) == 0U;
    }
    else
    {
        more_0 = false;
    }
    return more_0;
}

static __device__ uint zs_CheckBlock_0(StructuredBuffer<uint> data_4, uint pos_4, uint end_2, uint blockMax_0, uint lane_1, uint * seen_0, uint * size_2)
{
    uint _S28 = pos_4;
    uint head_0 = zs_Load_0(data_4, pos_4);
    uint type_0 = head_0 & 3U;
    uint format_0 = (head_0 >> 2U) & 3U;
    uint literals_0;
    uint count_3;
    uint field_0;
    bool _S29;
    if(type_0 < 2U)
    {
        uint _S30 = (head_0 >> 3U) & 31U;
        if(format_0 == 1U)
        {
            literals_0 = (head_0 >> 4U) & 4095U;
            count_3 = 2U;
        }
        else
        {
            literals_0 = _S30;
            count_3 = 1U;
        }
        if(format_0 == 3U)
        {
            literals_0 = (head_0 >> 4U) & 1048575U;
            count_3 = 3U;
        }
        if(literals_0 > blockMax_0)
        {
            return 2692349972U;
        }
        if(type_0 == 0U)
        {
            field_0 = literals_0;
        }
        else
        {
            field_0 = 1U;
        }
        uint bytes_1 = count_3 + field_0;
        if(bytes_1 > (end_2 - _S28))
        {
            return 2692349972U;
        }
        _S28 = _S28 + bytes_1;
    }
    else
    {
        uint _S31 = (head_0 >> 14U) & 1023U;
        uint _S32 = head_0 >> 4U;
        uint _S33 = _S32 & 1023U;
        if(format_0 == 2U)
        {
            uint _S34 = head_0 >> 18U;
            literals_0 = _S32 & 16383U;
            count_3 = 4U;
            field_0 = _S34;
        }
        else
        {
            literals_0 = _S33;
            count_3 = 3U;
            field_0 = _S31;
        }
        if(format_0 == 3U)
        {
            uint _S35 = (head_0 >> 22U) | ((zs_Byte_0(data_4, _S28 + 4U)) << 10U);
            literals_0 = _S32 & 262143U;
            count_3 = 5U;
            field_0 = _S35;
        }
        if(literals_0 > blockMax_0)
        {
            _S29 = true;
        }
        else
        {
            _S29 = (count_3 + field_0) > (end_2 - _S28);
        }
        if(_S29)
        {
            return 2692349972U;
        }
        uint _S36 = _S28 + count_3;
        _S28 = _S36;
        uint stop_1 = _S36 + field_0;
        if(type_0 == 2U)
        {
            bool _S37 = zs_CheckTree_0(data_4, &_S28, stop_1, lane_1);
            if(!_S37)
            {
                return 2692349973U;
            }
        }
        else
        {
            if(((*seen_0) & 1U) == 0U)
            {
                return 2692349973U;
            }
        }
        if(_S28 >= stop_1)
        {
            _S29 = true;
        }
        else
        {
            _S29 = (zs_Byte_0(data_4, stop_1 - 1U)) == 0U;
        }
        if(_S29)
        {
            return 2692349972U;
        }
        if(format_0 != 0U)
        {
            if(literals_0 < 6U)
            {
                _S29 = true;
            }
            else
            {
                _S29 = (stop_1 - _S28) < 10U;
            }
            if(_S29)
            {
                return 2692349972U;
            }
            uint jump_0 = zs_Load_0(data_4, _S28);
            uint end0_0 = jump_0 & 65535U;
            uint end1_0 = end0_0 + (jump_0 >> 16U);
            uint end2_0 = end1_0 + ((zs_Load_0(data_4, _S28 + 4U)) & 65535U);
            _S28 = _S28 + 6U;
            if(end0_0 == 0U)
            {
                _S29 = true;
            }
            else
            {
                _S29 = end1_0 == end0_0;
            }
            if(_S29)
            {
                _S29 = true;
            }
            else
            {
                _S29 = end2_0 == end1_0;
            }
            if(_S29)
            {
                _S29 = true;
            }
            else
            {
                _S29 = end2_0 >= (stop_1 - _S28);
            }
            if(_S29)
            {
                return 2692349972U;
            }
            if((zs_Byte_0(data_4, _S28 + end0_0 - 1U)) == 0U)
            {
                _S29 = true;
            }
            else
            {
                _S29 = (zs_Byte_0(data_4, _S28 + end1_0 - 1U)) == 0U;
            }
            if(_S29)
            {
                _S29 = true;
            }
            else
            {
                _S29 = (zs_Byte_0(data_4, _S28 + end2_0 - 1U)) == 0U;
            }
            if(_S29)
            {
                return 2692349972U;
            }
        }
        _S28 = stop_1;
        *seen_0 = (*seen_0) | 1U;
    }
    if(_S28 >= end_2)
    {
        return 2692349974U;
    }
    uint count_4 = zs_Byte_0(data_4, _S28);
    _S28 = _S28 + 1U;
    if(count_4 == 255U)
    {
        if((end_2 - _S28) < 2U)
        {
            return 2692349974U;
        }
        uint _S38 = 32512U + ((zs_Load_0(data_4, _S28)) & 65535U);
        _S28 = _S28 + 2U;
        count_3 = _S38;
    }
    else
    {
        if(count_4 >= 128U)
        {
            if(_S28 >= end_2)
            {
                return 2692349974U;
            }
            uint _S39 = ((count_4 - 128U) << 8U) + zs_Byte_0(data_4, _S28);
            _S28 = _S28 + 1U;
            count_3 = _S39;
        }
        else
        {
            count_3 = count_4;
        }
    }
    uint _S40 = literals_0 + 3U * count_3;
    *size_2 = _S40;
    if(_S40 > blockMax_0)
    {
        return 2692349974U;
    }
    if(count_3 == 0U)
    {
        if(_S28 == end_2)
        {
            literals_0 = 0U;
        }
        else
        {
            literals_0 = 2692349974U;
        }
        return literals_0;
    }
    if(_S28 >= end_2)
    {
        return 2692349974U;
    }
    uint modes_0 = zs_Byte_0(data_4, _S28);
    _S28 = _S28 + 1U;
    if((modes_0 & 3U) != 0U)
    {
        return 2692349974U;
    }
    field_0 = 0U;
    for(;;)
    {
        if(field_0 < 3U)
        {
        }
        else
        {
            break;
        }
        uint mode_0 = (modes_0 >> (6U - 2U * field_0)) & 3U;
        uint symbolMax_2;
        if(field_0 == 0U)
        {
            symbolMax_2 = 36U;
        }
        else
        {
            if(field_0 == 1U)
            {
                literals_0 = 29U;
            }
            else
            {
                literals_0 = 53U;
            }
            symbolMax_2 = literals_0;
        }
        if(mode_0 == 1U)
        {
            if(_S28 >= end_2)
            {
                _S29 = true;
            }
            else
            {
                _S29 = (zs_Byte_0(data_4, _S28)) >= symbolMax_2;
            }
            if(_S29)
            {
                return 2692349975U;
            }
            _S28 = _S28 + 1U;
        }
        if(mode_0 == 2U)
        {
            if(field_0 == 1U)
            {
                literals_0 = 8U;
            }
            else
            {
                literals_0 = 9U;
            }
            uint _S41 = zs_FseHeader_0(data_4, &_S28, end_2, literals_0, symbolMax_2, 0U, false);
            _S29 = _S41 == 0U;
        }
        else
        {
            _S29 = false;
        }
        if(_S29)
        {
            return 2692349975U;
        }
        bool _S42;
        if(mode_0 == 3U)
        {
            _S42 = ((*seen_0) & 2U) == 0U;
        }
        else
        {
            _S42 = false;
        }
        if(_S42)
        {
            return 2692349975U;
        }
        field_0 = field_0 + 1U;
    }
    if(_S28 >= end_2)
    {
        _S29 = true;
    }
    else
    {
        _S29 = (zs_Byte_0(data_4, end_2 - 1U)) == 0U;
    }
    if(_S29)
    {
        return 2692349974U;
    }
    *seen_0 = (*seen_0) | 2U;
    return 0U;
}

static __device__ uint zs_CheckFrame_0(StructuredBuffer<uint> data_5, uint pos_5, uint end_3, uint content_1, uint lane_2, uint * info_0)
{
    *info_0 = 0U;
    if(content_1 > 268435455U)
    {
        return 2692349958U;
    }
    if((end_3 - pos_5) < 4U)
    {
        return 2692349953U;
    }
    uint magic_0 = zs_Load_0(data_5, pos_5);
    uint sizeBytes_0 = pos_5;
    for(;;)
    {
        if((magic_0 & 4294967280U) == 407710288U)
        {
        }
        else
        {
            break;
        }
        if((end_3 - sizeBytes_0) < 8U)
        {
            return 2692349968U;
        }
        uint skip_0 = zs_Load_0(data_5, sizeBytes_0 + 4U);
        uint _S43 = sizeBytes_0 + 8U;
        if(skip_0 > (end_3 - _S43))
        {
            return 2692349968U;
        }
        uint _S44 = _S43 + skip_0;
        if((end_3 - _S44) < 4U)
        {
            return 2692349953U;
        }
        magic_0 = zs_Load_0(data_5, _S44);
        sizeBytes_0 = _S44;
    }
    if(magic_0 != 4247762216U)
    {
        return 2692349953U;
    }
    uint _S45 = sizeBytes_0 + 4U;
    if(_S45 >= end_3)
    {
        return 2692349968U;
    }
    uint descriptor_0 = zs_Byte_0(data_5, _S45);
    uint _S46 = _S45 + 1U;
    if((descriptor_0 & 8U) != 0U)
    {
        return 2692349954U;
    }
    bool single_0 = (descriptor_0 & 32U) != 0U;
    uint idBytes_0 = (1U << (descriptor_0 & 3U)) >> 1U;
    uint _S47 = descriptor_0 >> 6U;
    if(_S47 != 0U)
    {
        sizeBytes_0 = 1U << _S47;
    }
    else
    {
        if(single_0)
        {
            magic_0 = 1U;
        }
        else
        {
            magic_0 = 0U;
        }
        sizeBytes_0 = magic_0;
    }
    uint _S48 = end_3 - _S46;
    if(single_0)
    {
        magic_0 = 0U;
    }
    else
    {
        magic_0 = 1U;
    }
    if(_S48 < (magic_0 + idBytes_0 + sizeBytes_0))
    {
        return 2692349968U;
    }
    if(content_1 < 131072U)
    {
        magic_0 = content_1;
    }
    else
    {
        magic_0 = 131072U;
    }
    uint blockMax_1;
    if(!single_0)
    {
        uint window_0 = zs_Byte_0(data_5, _S46);
        uint exponent_0 = window_0 >> 3U;
        uint _S49 = _S46 + 1U;
        if(exponent_0 > 21U)
        {
            return 2692349956U;
        }
        if(exponent_0 >= 7U)
        {
            magic_0 = 131072U;
        }
        else
        {
            magic_0 = (1024U << exponent_0) + (128U << exponent_0) * (window_0 & 7U);
        }
        blockMax_1 = magic_0;
        magic_0 = _S49;
    }
    else
    {
        blockMax_1 = magic_0;
        magic_0 = _S46;
    }
    uint i_2 = 0U;
    for(;;)
    {
        if(i_2 < idBytes_0)
        {
        }
        else
        {
            break;
        }
        if((zs_Byte_0(data_5, magic_0)) != 0U)
        {
            return 2692349955U;
        }
        uint _S50 = magic_0 + 1U;
        i_2 = i_2 + 1U;
        magic_0 = _S50;
    }
    uint blocks_0;
    bool last_1;
    if(sizeBytes_0 != 0U)
    {
        uint size_3 = zs_Load_0(data_5, magic_0);
        if(sizeBytes_0 == 1U)
        {
            blocks_0 = size_3 & 255U;
        }
        else
        {
            blocks_0 = size_3;
        }
        if(sizeBytes_0 == 2U)
        {
            blocks_0 = (blocks_0 & 65535U) + 256U;
        }
        if(sizeBytes_0 == 8U)
        {
            last_1 = (zs_Load_0(data_5, magic_0 + 4U)) != 0U;
        }
        else
        {
            last_1 = false;
        }
        if(last_1)
        {
            return 2692349969U;
        }
        if(blocks_0 != content_1)
        {
            return 2692349969U;
        }
        magic_0 = magic_0 + sizeBytes_0;
    }
    uint _S51 = zs_BlockLimit_0(content_1);
    uint seen_1 = 0U;
    last_1 = false;
    blocks_0 = 0U;
    uint total_0 = 0U;
    for(;;)
    {
        if(!last_1)
        {
        }
        else
        {
            break;
        }
        if((end_3 - magic_0) < 3U)
        {
            return 2692349968U;
        }
        uint head_1 = (zs_Load_0(data_5, magic_0)) & 16777215U;
        uint type_1 = (head_1 >> 1U) & 3U;
        uint packed_0 = head_1 >> 3U;
        uint _S52 = magic_0 + 3U;
        bool _S53 = (head_1 & 1U) != 0U;
        bool _S54;
        if(type_1 == 3U)
        {
            _S54 = true;
        }
        else
        {
            _S54 = packed_0 > blockMax_1;
        }
        if(_S54)
        {
            return 2692349970U;
        }
        uint bytes_2;
        if(type_1 == 1U)
        {
            bytes_2 = 1U;
        }
        else
        {
            bytes_2 = packed_0;
        }
        if(bytes_2 > (end_3 - _S52))
        {
            return 2692349968U;
        }
        uint blocks_1 = blocks_0 + 1U;
        if(blocks_1 > _S51)
        {
            return 2692349971U;
        }
        uint size_4 = packed_0;
        if(type_1 == 2U)
        {
            uint status_0 = zs_CheckBlock_0(data_5, _S52, _S52 + packed_0, blockMax_1, lane_2, &seen_1, &size_4);
            if(status_0 != 0U)
            {
                return status_0;
            }
        }
        uint _S55 = _S52 + bytes_2;
        if(size_4 > (content_1 - total_0))
        {
            return 2692349969U;
        }
        uint total_1 = total_0 + size_4;
        last_1 = _S53;
        magic_0 = _S55;
        blocks_0 = blocks_1;
        total_0 = total_1;
    }
    bool checksum_0 = (descriptor_0 & 4U) != 0U;
    if(checksum_0)
    {
        sizeBytes_0 = 2147483648U;
    }
    else
    {
        sizeBytes_0 = 0U;
    }
    *info_0 = blockMax_1 | sizeBytes_0;
    uint _S56 = end_3 - magic_0;
    if(checksum_0)
    {
        magic_0 = 4U;
    }
    else
    {
        magic_0 = 0U;
    }
    if(_S56 == magic_0)
    {
        magic_0 = 0U;
    }
    else
    {
        magic_0 = 2692349968U;
    }
    return magic_0;
}

extern "C" __global__ void CheckFrames()
{
    uint _S57 = (threadIdx.z * blockDim.y + threadIdx.y) * blockDim.x + threadIdx.x;
    uint frame_0 = geozl_thread_id().x;
    zs_CheckFrames_Consts_0 _S58 = slang_ldg_0((&(globalParams_0->ZsConsts_0)[int(0)]));
    if(frame_0 < (_S58.frameCount_0))
    {
        zs_Range_0 _S59 = slang_ldg_1((&(globalParams_0->ZsFramesRefs_0)[frame_0]));
        zs_Range_0 _S60 = slang_ldg_1((&(globalParams_0->ZsUnCompressedFramesRefs_0)[frame_0]));
        uint * _S61 = (&(globalParams_0->ZsFrameStatus_0)[frame_0]);
        uint info_1;
        uint _S62 = zs_CheckFrame_0(globalParams_0->ZsCompressedData_0, _S59.offs_0, _S59.offs_0 + _S59.size_0, _S60.size_0, _S57, &info_1);
        *_S61 = _S62;
        *(&(globalParams_0->ZsFrameInfo_0)[frame_0]) = info_1;
    }
    return;
}

