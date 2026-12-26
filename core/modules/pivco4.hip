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

struct tree_node_0
{
    uint links_0;
    uint leaf_0;
};

struct node_bits_0
{
    uint offset_0;
    uint count_0;
    uint output_0;
};

struct pivco_block_0
{
    uint nodeBase_0;
    uint treeBase_0;
    uint symbolBase_0;
    uint outBase_0;
    uint length_0;
    uint nodeCount_0;
};

struct lane_block_0
{
    uint payOff_0;
    uint outBase_1;
};

struct join_task_0
{
    uint laneBase_0;
    uint laneStride_0;
    uint count_1;
    uint outBase_2;
    uint start_0;
    uint transform_0;
};

struct plane_task_0
{
    uint outBase_3;
    uint width_0;
    uint rows_0;
};

struct raw_copy_0
{
    uint source_0;
    uint destination_0;
    uint count_2;
};

struct GlobalParams_0
{
    ByteAddressBuffer payload_0;
    ByteAddressBuffer symbols_0;
    StructuredBuffer<tree_node_0> trees_0;
    StructuredBuffer<node_bits_0> nodes_0;
    StructuredBuffer<pivco_block_0> pivcoBlocks_0;
    RWByteAddressBuffer lanes_0;
    RWStructuredBuffer<uchar> laneBytes_0;
    StructuredBuffer<lane_block_0> laneBlocks_0;
    StructuredBuffer<join_task_0> joins_0;
    StructuredBuffer<plane_task_0> planes_0;
    RWStructuredBuffer<uint> output_1;
    RWByteAddressBuffer outputBytes_0;
    RWByteAddressBuffer scratch_0;
    StructuredBuffer<uint> rawValues_0;
    StructuredBuffer<raw_copy_0> rawCopies_0;
};

extern "C" { __constant__ GlobalParams_0 SLANG_globalParams; }
#define globalParams_0 (&SLANG_globalParams)
static __device__ uint WaveGetActiveMask_0(uint _S1)
{
    return _S1;
}

static __device__ uint WaveActiveBitOr_0(uint expr_0, uint _S2)
{
    uint _S3 = (_waveOr((make_uint4 (WaveGetActiveMask_0(_S2), 0U, 0U, 0U)).x, (expr_0)));
    return _S3;
}

static __device__ uint WavePrefixSum_0(uint expr_1, uint _S4)
{
    uint _S5 = (_wavePrefixSum((make_uint4 (WaveGetActiveMask_0(_S4), 0U, 0U, 0U)).x, (expr_1)) );
    return _S5;
}

static __device__ uint WaveReadLaneAt_0(uint value_0, int lane_0, uint _S6)
{
    uint _S7 = (__shfl_sync((WaveGetActiveMask_0(_S6)), (value_0), (lane_0)));
    return _S7;
}

static __device__ uint WaveActiveSum_0(uint expr_2, uint _S8)
{
    uint _S9 = (_waveSum((make_uint4 (WaveGetActiveMask_0(_S8), 0U, 0U, 0U)).x, (expr_2)));
    return _S9;
}

static __device__ pivco_block_0 slang_ldg_0(pivco_block_0 * ptr_0)
{
    uint _S10 = __ldg(&ptr_0->nodeBase_0);
    uint _S11 = __ldg(&ptr_0->treeBase_0);
    uint _S12 = __ldg(&ptr_0->symbolBase_0);
    uint _S13 = __ldg(&ptr_0->outBase_0);
    uint _S14 = __ldg(&ptr_0->length_0);
    uint _S15 = __ldg(&ptr_0->nodeCount_0);
    pivco_block_0 _S16 = { _S10, _S11, _S12, _S13, _S14, _S15 };
    return _S16;
}

__device__ __shared__ FixedArray<uint, 13>  levelFirst_0;

__device__ __shared__ FixedArray<uint, 13>  levelEnd_0;

static __device__ tree_node_0 slang_ldg_1(tree_node_0 * ptr_1)
{
    uint _S17 = __ldg(&ptr_1->links_0);
    uint _S18 = __ldg(&ptr_1->leaf_0);
    tree_node_0 _S19 = { _S17, _S18 };
    return _S19;
}

static __device__ node_bits_0 slang_ldg_2(node_bits_0 * ptr_2)
{
    uint _S20 = __ldg(&ptr_2->offset_0);
    uint _S21 = __ldg(&ptr_2->count_0);
    uint _S22 = __ldg(&ptr_2->output_0);
    node_bits_0 _S23 = { _S20, _S21, _S22 };
    return _S23;
}

__device__ __shared__ FixedArray<uint, 511>  treeLinks_0;

__device__ __shared__ FixedArray<uint, 511>  treeLeaf_0;

__device__ __shared__ FixedArray<uint, 511>  nodeOffset_0;

__device__ __shared__ FixedArray<uint, 511>  nodeCount_1;

__device__ __shared__ FixedArray<uint, 511>  nodeOutput_0;

static __device__ uint symbol_at_0(uint symbolBase_1, uint rank_0)
{
    uint a_0 = symbolBase_1 + rank_0;
    uint _S24 = (globalParams_0->symbols_0).Load<uint >(uint(int(a_0 & 4294967292U)));
    return (_S24 >> ((a_0 & 3U) * 8U)) & 255U;
}

__device__ __shared__ FixedArray<uint, 64>  blockSymbols_0;

__device__ __shared__ FixedArray<uint, 16>  mergeSelect_0;

static __device__ bool is_split_0(uint node_0)
{
    return ((*&nodeCount_1)[node_0]) > 1024U;
}

static __device__ bool is_leaf_0(uint node_1)
{
    return (((*&treeLeaf_0)[node_1]) & 65536U) != 0U;
}

static __device__ uint4  WaveActiveBallot_0(bool condition_0, uint _S25)
{
    uint _S26 = (__ballot_sync((WaveGetActiveMask_0(_S25)), (condition_0)));
    return make_uint4 (_S26);
}

static __device__ uint2  part_range_0(uint count_3, uint wave_0)
{
    uint size_0 = ((count_3 + 4U - 1U) / 4U + 256U - 1U) / 256U * 256U;
    uint _S27 = (U32_min((wave_0 * size_0), (count_3)));
    return make_uint2 (_S27, (U32_min((_S27 + size_0), (count_3))));
}

static __device__ uint load32_0(uint a_1)
{
    uint shift_0 = (a_1 & 3U) * 8U;
    uint _S28 = a_1 & 4294967292U;
    uint _S29 = (globalParams_0->payload_0).Load<uint >(uint(int(_S28)));
    if(shift_0 == 0U)
    {
        return _S29;
    }
    uint _S30 = (globalParams_0->payload_0).Load<uint >(uint(int(_S28 + 4U)));
    return (_S29 >> shift_0) | (_S30 << (32U - shift_0));
}

static __device__ uint low_mask_0(uint b_0)
{
    uint _S31;
    if(b_0 >= 32U)
    {
        _S31 = 4294967295U;
    }
    else
    {
        _S31 = (1U << b_0) - 1U;
    }
    return _S31;
}

static __device__ uint range_ones_0(uint node_2, uint begin_0, uint end_0, uint lane_1, uint _S32)
{
    uint _S33;
    uint bit_0 = begin_0 + lane_1 * 32U;
    uint ones_0 = 0U;
    uint _S34 = _S32;
    for(;;)
    {
        bool _S35 = bit_0 < end_0;
        uint _S36 = __ballot_sync(_S34, _S35);
        if(_S35)
        {
            uint _S37 = __ballot_sync(_S34, true);
        }
        else
        {
            uint _S38 = __ballot_sync(_S34, false);
            uint _S39 = __ballot_sync(_S34, false);
            uint _S40 = __ballot_sync(_S32, true);
            _S33 = _S40;
            break;
        }
        uint ones_1 = ones_0 + (U32_countbits(((load32_0((*&nodeOffset_0)[node_2] + (bit_0 >> int(3)))) & (low_mask_0((U32_min((32U), (end_0 - bit_0))))))));
        uint _S41 = __ballot_sync(_S34, true);
        bit_0 = bit_0 + 1024U;
        ones_0 = ones_1;
        _S34 = _S41;
    }
    uint _S42 = WaveActiveSum_0(ones_0, _S33);
    return _S42;
}

__device__ __shared__ FixedArray<uint, 256>  partOnes_0;

static __device__ bool constant_leaf_0(uint leaf_1)
{
    bool _S43;
    if((leaf_1 & 65536U) != 0U)
    {
        _S43 = ((leaf_1 >> int(8)) & 255U) == 0U;
    }
    else
    {
        _S43 = false;
    }
    return _S43;
}

static __device__ uint leaf_symbol_0(uint rank_1)
{
    return (((*&blockSymbols_0)[rank_1 >> int(2)]) >> ((rank_1 & 3U) * 8U)) & 255U;
}

static __device__ uint funnel_0(uint lo_0, uint hi_0, uint sh_0)
{
    return (lo_0 >> sh_0) | ((hi_0 << (31U - sh_0)) << 1U);
}

static __device__ uint2  window_words_0(uint w0_0, uint w1_0, uint w2_0, uint a_2)
{
    uint sh_1 = (a_2 & 3U) * 8U;
    return make_uint2 (funnel_0(w0_0, w1_0, sh_1), funnel_0(w1_0, w2_0, sh_1));
}

static __device__ uint2  leaf_group_0(uint node_3, uint leaf_2, uint p0_0)
{
    uint flatDepth_0 = (leaf_2 >> int(8)) & 255U;
    uint first_0 = leaf_2 & 255U;
    if(flatDepth_0 == 0U)
    {
        uint _S44 = leaf_symbol_0(first_0) * 16843009U;
        return make_uint2 (_S44, _S44);
    }
    uint2  v_0 = make_uint2 (0U, 0U);
    uint a_3 = (*&nodeOffset_0)[node_3] + p0_0 / 8U * flatDepth_0;
    uint base_0 = a_3 & 4294967292U;
    uint2  w_0 = window_words_0(load32_0(base_0), load32_0(base_0 + 4U), load32_0(base_0 + 8U), a_3);
    ulonglong _S45 = ulonglong(w_0.x) | (ulonglong(w_0.y) << int(32));
    uint _S46 = low_mask_0(flatDepth_0);
    *&((&v_0)->x) = ((((*&((&v_0)->x)) | ((leaf_symbol_0(first_0 + (uint(_S45 >> 0U) & _S46))) << 0U)) | ((leaf_symbol_0(first_0 + (uint(_S45 >> flatDepth_0) & _S46))) << 8U)) | ((leaf_symbol_0(first_0 + (uint(_S45 >> (2U * flatDepth_0)) & _S46))) << 16U)) | ((leaf_symbol_0(first_0 + (uint(_S45 >> (3U * flatDepth_0)) & _S46))) << 24U);
    *&((&v_0)->y) = ((((*&((&v_0)->y)) | ((leaf_symbol_0(first_0 + (uint(_S45 >> (4U * flatDepth_0)) & _S46))) << 0U)) | ((leaf_symbol_0(first_0 + (uint(_S45 >> (5U * flatDepth_0)) & _S46))) << 8U)) | ((leaf_symbol_0(first_0 + (uint(_S45 >> (6U * flatDepth_0)) & _S46))) << 16U)) | ((leaf_symbol_0(first_0 + (uint(_S45 >> (7U * flatDepth_0)) & _S46))) << 24U);
    return v_0;
}

static __device__ void emit8_0(bool toLanes_0, uint outputBase_0, uint begin_1, uint end_1, uint p0_1, uint2  v_1, uint lane_2, uint * carry_0)
{
    uint _S47 = v_1.x;
    uint b_1 = (_S47 >> 0U) & 255U;
    if(p0_1 < end_1)
    {
        if(toLanes_0)
        {
            *(&(globalParams_0->laneBytes_0)[outputBase_0 + p0_1]) = uchar(b_1);
        }
        else
        {
            globalParams_0->scratch_0.Store(outputBase_0 + p0_1,uchar(b_1));
        }
    }
    uint p_0 = p0_1 + 1U;
    uint b_2 = (_S47 >> 8U) & 255U;
    if(p_0 < end_1)
    {
        if(toLanes_0)
        {
            *(&(globalParams_0->laneBytes_0)[outputBase_0 + p_0]) = uchar(b_2);
        }
        else
        {
            globalParams_0->scratch_0.Store(outputBase_0 + p_0,uchar(b_2));
        }
    }
    uint p_1 = p0_1 + 2U;
    uint b_3 = (_S47 >> 16U) & 255U;
    if(p_1 < end_1)
    {
        if(toLanes_0)
        {
            *(&(globalParams_0->laneBytes_0)[outputBase_0 + p_1]) = uchar(b_3);
        }
        else
        {
            globalParams_0->scratch_0.Store(outputBase_0 + p_1,uchar(b_3));
        }
    }
    uint p_2 = p0_1 + 3U;
    uint b_4 = (_S47 >> 24U) & 255U;
    if(p_2 < end_1)
    {
        if(toLanes_0)
        {
            *(&(globalParams_0->laneBytes_0)[outputBase_0 + p_2]) = uchar(b_4);
        }
        else
        {
            globalParams_0->scratch_0.Store(outputBase_0 + p_2,uchar(b_4));
        }
    }
    uint p_3 = p0_1 + 4U;
    uint _S48 = v_1.y;
    uint b_5 = (_S48 >> 0U) & 255U;
    if(p_3 < end_1)
    {
        if(toLanes_0)
        {
            *(&(globalParams_0->laneBytes_0)[outputBase_0 + p_3]) = uchar(b_5);
        }
        else
        {
            globalParams_0->scratch_0.Store(outputBase_0 + p_3,uchar(b_5));
        }
    }
    uint p_4 = p0_1 + 5U;
    uint b_6 = (_S48 >> 8U) & 255U;
    if(p_4 < end_1)
    {
        if(toLanes_0)
        {
            *(&(globalParams_0->laneBytes_0)[outputBase_0 + p_4]) = uchar(b_6);
        }
        else
        {
            globalParams_0->scratch_0.Store(outputBase_0 + p_4,uchar(b_6));
        }
    }
    uint p_5 = p0_1 + 6U;
    uint b_7 = (_S48 >> 16U) & 255U;
    if(p_5 < end_1)
    {
        if(toLanes_0)
        {
            *(&(globalParams_0->laneBytes_0)[outputBase_0 + p_5]) = uchar(b_7);
        }
        else
        {
            globalParams_0->scratch_0.Store(outputBase_0 + p_5,uchar(b_7));
        }
    }
    uint p_6 = p0_1 + 7U;
    uint b_8 = (_S48 >> 24U) & 255U;
    if(p_6 < end_1)
    {
        if(toLanes_0)
        {
            *(&(globalParams_0->laneBytes_0)[outputBase_0 + p_6]) = uchar(b_8);
        }
        else
        {
            globalParams_0->scratch_0.Store(outputBase_0 + p_6,uchar(b_8));
        }
    }
    return;
}

static __device__ uint load8_0(uint a_4)
{
    uint _S49 = (globalParams_0->payload_0).Load<uint >(uint(int(a_4 & 4294967292U)));
    return (_S49 >> ((a_4 & 3U) * 8U)) & 255U;
}

static __device__ uint2  load_window_0(bool fromLanes_0, uint a_5)
{
    uint2  v_2 = make_uint2 (0U, 0U);
    uint _S50;
    if(fromLanes_0)
    {
        _S50 = uint(*(&(globalParams_0->laneBytes_0)[a_5]));
    }
    else
    {
        uchar _S51 = (globalParams_0->scratch_0).Load<uchar >(a_5);
        _S50 = uint(_S51);
    }
    *&((&v_2)->x) = (*&((&v_2)->x)) | (_S50 << 0U);
    if(fromLanes_0)
    {
        _S50 = uint(*(&(globalParams_0->laneBytes_0)[a_5 + 4U]));
    }
    else
    {
        uchar _S52 = (globalParams_0->scratch_0).Load<uchar >(a_5 + 4U);
        _S50 = uint(_S52);
    }
    *&((&v_2)->y) = (*&((&v_2)->y)) | (_S50 << 0U);
    if(fromLanes_0)
    {
        _S50 = uint(*(&(globalParams_0->laneBytes_0)[a_5 + 1U]));
    }
    else
    {
        uchar _S53 = (globalParams_0->scratch_0).Load<uchar >(a_5 + 1U);
        _S50 = uint(_S53);
    }
    *&((&v_2)->x) = (*&((&v_2)->x)) | (_S50 << 8U);
    if(fromLanes_0)
    {
        _S50 = uint(*(&(globalParams_0->laneBytes_0)[a_5 + 4U + 1U]));
    }
    else
    {
        uchar _S54 = (globalParams_0->scratch_0).Load<uchar >(a_5 + 4U + 1U);
        _S50 = uint(_S54);
    }
    *&((&v_2)->y) = (*&((&v_2)->y)) | (_S50 << 8U);
    if(fromLanes_0)
    {
        _S50 = uint(*(&(globalParams_0->laneBytes_0)[a_5 + 2U]));
    }
    else
    {
        uchar _S55 = (globalParams_0->scratch_0).Load<uchar >(a_5 + 2U);
        _S50 = uint(_S55);
    }
    *&((&v_2)->x) = (*&((&v_2)->x)) | (_S50 << 16U);
    if(fromLanes_0)
    {
        _S50 = uint(*(&(globalParams_0->laneBytes_0)[a_5 + 4U + 2U]));
    }
    else
    {
        uchar _S56 = (globalParams_0->scratch_0).Load<uchar >(a_5 + 4U + 2U);
        _S50 = uint(_S56);
    }
    *&((&v_2)->y) = (*&((&v_2)->y)) | (_S50 << 16U);
    if(fromLanes_0)
    {
        _S50 = uint(*(&(globalParams_0->laneBytes_0)[a_5 + 3U]));
    }
    else
    {
        uchar _S57 = (globalParams_0->scratch_0).Load<uchar >(a_5 + 3U);
        _S50 = uint(_S57);
    }
    *&((&v_2)->x) = (*&((&v_2)->x)) | (_S50 << 24U);
    if(fromLanes_0)
    {
        _S50 = uint(*(&(globalParams_0->laneBytes_0)[a_5 + 4U + 3U]));
    }
    else
    {
        uchar _S58 = (globalParams_0->scratch_0).Load<uchar >(a_5 + 4U + 3U);
        _S50 = uint(_S58);
    }
    *&((&v_2)->y) = (*&((&v_2)->y)) | (_S50 << 24U);
    return v_2;
}

static __device__ uint2  merge8_0(uint2  left_0, uint2  right_0, uint bits_0)
{
    uint _S59 = left_0.x;
    uint _S60 = right_0.x;
    uint _S61 = bits_0 & 15U;
    uint lo_1 = (__byte_perm((_S59), (_S60), ((*&mergeSelect_0)[_S61])));
    uint ones_2 = (U32_countbits((_S61)));
    uint l_0;
    if(ones_2 == 0U)
    {
        l_0 = left_0.y;
    }
    else
    {
        l_0 = funnel_0(_S59, left_0.y, ((4U - ones_2) & 3U) * 8U);
    }
    uint r_0;
    if(ones_2 == 4U)
    {
        r_0 = right_0.y;
    }
    else
    {
        r_0 = funnel_0(_S60, right_0.y, (ones_2 & 3U) * 8U);
    }
    uint _S62 = (__byte_perm((l_0), (r_0), ((*&mergeSelect_0)[(bits_0 >> 4U) & 15U])));
    return make_uint2 (lo_1, _S62);
}

static __device__ void decode_range_0(uint node_4, uint begin_2, uint end_2, uint onesStart_0, uint lane_3, uint _S63)
{
    uint _S64 = 0U;
    uint leaf_3 = (*&treeLeaf_0)[node_4];
    uint depth_0 = ((*&treeLeaf_0)[node_4]) >> int(24);
    uint outputBase_1 = (*&nodeOutput_0)[node_4];
    bool toLanes_1 = (depth_0 & 1U) == 0U;
    uint chunks_0 = (end_2 - begin_2 + 256U - 1U) / 256U;
    uint carry_1 = 0U;
    bool _S65 = (((*&treeLeaf_0)[node_4]) & 65536U) != 0U;
    uint _S66 = __ballot_sync(_S63, _S65);
    uint chunk_0;
    uint2  v_3;
    if(_S65)
    {
        bool _S67;
        if(depth_0 != 0U)
        {
            _S67 = constant_leaf_0(leaf_3);
        }
        else
        {
            _S67 = false;
        }
        if(_S67)
        {
            return;
        }
        chunk_0 = 0U;
        for(;;)
        {
            if(chunk_0 < chunks_0)
            {
            }
            else
            {
                break;
            }
            uint p0_2 = begin_2 + (chunk_0 * 32U + lane_3) * 8U;
            uint2  _S68 = make_uint2 (0U, 0U);
            if(p0_2 < end_2)
            {
                v_3 = leaf_group_0(node_4, leaf_3, p0_2);
            }
            else
            {
                v_3 = _S68;
            }
            emit8_0(toLanes_1, outputBase_1, begin_2, end_2, p0_2, v_3, lane_3, &carry_1);
            chunk_0 = chunk_0 + 1U;
        }
        return;
    }
    else
    {
        uint _S69 = __ballot_sync(_S63, true);
        _S64 = _S69;
    }
    uint left_1 = ((*&treeLinks_0)[node_4]) & 65535U;
    uint _S70 = (*&nodeCount_1)[left_1];
    bool leftConst_0 = constant_leaf_0((*&treeLeaf_0)[left_1]);
    bool rightConst_0 = constant_leaf_0((*&treeLeaf_0)[((*&treeLinks_0)[node_4]) >> int(16)]);
    uint _S71 = __ballot_sync(_S64, leftConst_0);
    uint _S72;
    uint _S73;
    if(leftConst_0)
    {
        uint _S74 = leaf_symbol_0(((*&treeLeaf_0)[left_1]) & 255U);
        uint _S75 = __ballot_sync(_S64, true);
        _S72 = _S74;
        _S73 = _S75;
    }
    else
    {
        uint _S76 = __ballot_sync(_S64, true);
        _S72 = 0U;
        _S73 = _S76;
    }
    uint _S77 = __ballot_sync(_S73, rightConst_0);
    uint ones_3;
    if(rightConst_0)
    {
        uint _S78 = leaf_symbol_0(((*&treeLeaf_0)[((*&treeLinks_0)[node_4]) >> int(16)]) & 255U);
        uint _S79 = __ballot_sync(_S73, true);
        _S73 = _S78;
        ones_3 = _S79;
    }
    else
    {
        uint _S80 = __ballot_sync(_S73, true);
        _S73 = 0U;
        ones_3 = _S80;
    }
    uint _S81 = (end_2 - 1U) >> int(3);
    uint _S82 = ones_3;
    ones_3 = onesStart_0;
    chunk_0 = 0U;
    uint _S83 = _S82;
    for(;;)
    {
        uint _S84 = 0U;
        bool _S85 = chunk_0 < chunks_0;
        uint _S86 = __ballot_sync(_S83, _S85);
        if(_S85)
        {
            uint _S87 = __ballot_sync(_S83, true);
            _S84 = _S87;
        }
        else
        {
            break;
        }
        uint byteIndex_0 = (begin_2 >> int(3)) + chunk_0 * 32U + lane_3;
        uint p0_3 = byteIndex_0 * 8U;
        uint bits_1 = (load8_0((*&nodeOffset_0)[node_4] + (U32_min((byteIndex_0), (_S81))))) & (low_mask_0((U32_min((8U), (end_2 - (U32_min((p0_3), (end_2))))))));
        uint laneOnes_0 = (U32_countbits((bits_1)));
        uint _S88 = WavePrefixSum_0(laneOnes_0, _S84);
        uint onesBefore_0 = ones_3 + _S88;
        uint zerosBefore_0 = p0_3 - onesBefore_0;
        uint2  _S89 = make_uint2 (0U, 0U);
        bool _S90 = p0_3 < end_2;
        uint _S91 = __ballot_sync(_S84, _S90);
        uint _S92;
        if(_S90)
        {
            uint _S93 = __ballot_sync(_S91, leftConst_0);
            if(leftConst_0)
            {
                uint _S94 = _S72 * 16843009U;
                uint2  _S95 = make_uint2 (_S94, _S94);
                uint _S96 = __ballot_sync(_S91, true);
                v_3 = _S95;
                _S92 = _S96;
            }
            else
            {
                uint2  _S97 = load_window_0(!toLanes_1, outputBase_1 + zerosBefore_0);
                uint _S98 = __ballot_sync(_S91, true);
                v_3 = _S97;
                _S92 = _S98;
            }
            uint _S99 = __ballot_sync(_S92, rightConst_0);
            uint2  rw_0;
            if(rightConst_0)
            {
                uint _S100 = _S73 * 16843009U;
                uint2  _S101 = make_uint2 (_S100, _S100);
                uint _S102 = __ballot_sync(_S92, true);
                rw_0 = _S101;
            }
            else
            {
                uint2  _S103 = load_window_0(!toLanes_1, outputBase_1 + _S70 + onesBefore_0);
                uint _S104 = __ballot_sync(_S92, true);
                rw_0 = _S103;
            }
            uint2  _S105 = merge8_0(v_3, rw_0, bits_1);
            uint _S106 = __ballot_sync(_S84, true);
            v_3 = _S105;
            _S92 = _S106;
        }
        else
        {
            uint _S107 = __ballot_sync(_S84, true);
            v_3 = _S89;
            _S92 = _S107;
        }
        emit8_0(toLanes_1, outputBase_1, begin_2, end_2, p0_3, v_3, lane_3, &carry_1);
        uint _S108 = WaveReadLaneAt_0(onesBefore_0 + laneOnes_0, int(31), _S92);
        uint _S109 = __ballot_sync(_S83, true);
        uint chunk_1 = chunk_0 + 1U;
        ones_3 = _S108;
        chunk_0 = chunk_1;
        _S83 = _S109;
    }
    return;
}

extern "C" __global__ void decode_symbols()
{
    uint _S110;
    uint _S111;
    bool hit_0;
    bool hit_1;
    uint _S112;
    uint _S113;
    uint _S114;
    uint _S115 = __ballot_sync(4294967295U, true);
    pivco_block_0 _S116 = slang_ldg_0((&(globalParams_0->pivcoBlocks_0)[blockIdx.x]));
    uint _S117 = threadIdx.x;
    bool _S118 = _S117 <= 12U;
    uint _S119 = __ballot_sync(_S115, _S118);
    uint _S120;
    if(_S118)
    {
        (*&levelFirst_0)[_S117] = 0U;
        (*&levelEnd_0)[_S117] = 0U;
        uint _S121 = __ballot_sync(_S115, true);
        _S120 = _S121;
    }
    else
    {
        uint _S122 = __ballot_sync(_S115, true);
        _S120 = _S122;
    }
    uint n_0 = _S117;
    uint first_1 = _S120;
    for(;;)
    {
        _S110 = _S116.nodeCount_0;
        bool _S123 = n_0 < (_S116.nodeCount_0);
        uint _S124 = __ballot_sync(first_1, _S123);
        if(_S123)
        {
            uint _S125 = __ballot_sync(first_1, true);
        }
        else
        {
            uint _S126 = __ballot_sync(first_1, false);
            uint _S127 = __ballot_sync(first_1, false);
            uint _S128 = __ballot_sync(_S120, true);
            _S111 = _S128;
            break;
        }
        tree_node_0 _S129 = slang_ldg_1((&(globalParams_0->trees_0)[_S116.treeBase_0 + n_0]));
        node_bits_0 _S130 = slang_ldg_2((&(globalParams_0->nodes_0)[_S116.nodeBase_0 + n_0]));
        (*&treeLinks_0)[n_0] = _S129.links_0;
        (*&treeLeaf_0)[n_0] = _S129.leaf_0;
        (*&nodeOffset_0)[n_0] = _S130.offset_0;
        (*&nodeCount_1)[n_0] = _S130.count_0;
        (*&nodeOutput_0)[n_0] = _S130.output_0;
        uint _S131 = __ballot_sync(first_1, true);
        n_0 = n_0 + 128U;
        first_1 = _S131;
    }
    bool _S132 = _S117 < 64U;
    uint _S133 = __ballot_sync(_S111, _S132);
    if(_S132)
    {
        uint _S134 = _S117 * 4U;
        uint word_0 = (((0U | ((symbol_at_0(_S116.symbolBase_0, _S134)) << 0U)) | ((symbol_at_0(_S116.symbolBase_0, _S134 + 1U)) << 8U)) | ((symbol_at_0(_S116.symbolBase_0, _S134 + 2U)) << 16U)) | ((symbol_at_0(_S116.symbolBase_0, _S134 + 3U)) << 24U);
        uint _S135 = __ballot_sync(_S133, false);
        uint _S136 = __ballot_sync(_S133, false);
        uint _S137 = __ballot_sync(_S133, true);
        (*&blockSymbols_0)[_S117] = word_0;
        uint _S138 = __ballot_sync(_S111, true);
        _S120 = _S138;
    }
    else
    {
        uint _S139 = __ballot_sync(_S111, true);
        _S120 = _S139;
    }
    bool _S140 = _S117 < 16U;
    uint _S141 = __ballot_sync(_S120, _S140);
    uint slot_0;
    uint first_2;
    uint select_0;
    uint slot_1;
    uint node_5;
    uint mask_0;
    uint _S142;
    uint slot_2;
    if(_S140)
    {
        first_1 = 0U;
        n_0 = _S141;
        slot_0 = 4U;
        first_2 = 0U;
        select_0 = 0U;
        for(;;)
        {
            uint _S143 = 0U;
            bool _S144 = first_1 < 4U;
            uint _S145 = __ballot_sync(n_0, _S144);
            if(_S144)
            {
                uint _S146 = __ballot_sync(n_0, true);
                _S143 = _S146;
            }
            else
            {
                uint _S147 = __ballot_sync(n_0, false);
                uint _S148 = __ballot_sync(n_0, false);
                uint _S149 = __ballot_sync(_S141, true);
                break;
            }
            bool takeRight_0 = ((_S117 >> first_1) & 1U) != 0U;
            uint _S150 = __ballot_sync(_S143, takeRight_0);
            if(takeRight_0)
            {
                uint _S151 = __ballot_sync(_S143, true);
                slot_1 = slot_0;
                node_5 = _S151;
            }
            else
            {
                uint _S152 = __ballot_sync(_S143, true);
                slot_1 = first_2;
                node_5 = _S152;
            }
            uint select_1 = select_0 | (slot_1 << (4U * first_1));
            uint _S153 = __ballot_sync(node_5, takeRight_0);
            if(takeRight_0)
            {
                uint _S154 = __ballot_sync(node_5, true);
                mask_0 = 1U;
                _S142 = _S154;
            }
            else
            {
                uint _S155 = __ballot_sync(node_5, true);
                mask_0 = 0U;
                _S142 = _S155;
            }
            uint r_1 = slot_0 + mask_0;
            uint _S156 = __ballot_sync(_S142, takeRight_0);
            if(takeRight_0)
            {
                uint _S157 = __ballot_sync(_S142, true);
                slot_2 = 0U;
            }
            else
            {
                uint _S158 = __ballot_sync(_S142, true);
                slot_2 = 1U;
            }
            uint l_1 = first_2 + slot_2;
            uint _S159 = __ballot_sync(n_0, true);
            first_1 = first_1 + 1U;
            n_0 = _S159;
            slot_0 = r_1;
            first_2 = l_1;
            select_0 = select_1;
        }
        (*&mergeSelect_0)[_S117] = select_0;
        uint _S160 = __ballot_sync(_S120, true);
        _S120 = _S160;
    }
    else
    {
        uint _S161 = __ballot_sync(_S120, true);
        _S120 = _S161;
    }
    __syncthreads();
    n_0 = _S117;
    first_1 = _S120;
    for(;;)
    {
        uint _S162 = 0U;
        bool _S163 = n_0 < _S110;
        uint _S164 = __ballot_sync(first_1, _S163);
        if(_S163)
        {
            uint _S165 = __ballot_sync(first_1, true);
            _S162 = _S165;
        }
        else
        {
            uint _S166 = __ballot_sync(first_1, false);
            uint _S167 = __ballot_sync(first_1, false);
            uint _S168 = __ballot_sync(_S120, true);
            _S112 = _S168;
            break;
        }
        uint d_0 = ((*&treeLeaf_0)[n_0]) >> int(24);
        bool _S169 = n_0 == 0U;
        uint _S170 = __ballot_sync(_S162, _S169);
        if(_S169)
        {
            uint _S171 = __ballot_sync(_S162, true);
            hit_0 = true;
            slot_0 = _S171;
        }
        else
        {
            bool _S172 = (((*&treeLeaf_0)[n_0 - 1U]) >> int(24)) != d_0;
            uint _S173 = __ballot_sync(_S162, true);
            hit_0 = _S172;
            slot_0 = _S173;
        }
        uint _S174 = __ballot_sync(slot_0, hit_0);
        if(hit_0)
        {
            (*&levelFirst_0)[d_0] = n_0;
            uint _S175 = __ballot_sync(slot_0, true);
            first_2 = _S175;
        }
        else
        {
            uint _S176 = __ballot_sync(slot_0, true);
            first_2 = _S176;
        }
        uint _S177 = n_0 + 1U;
        bool _S178 = _S177 == _S110;
        uint _S179 = __ballot_sync(first_2, _S178);
        if(_S178)
        {
            uint _S180 = __ballot_sync(first_2, true);
            hit_1 = true;
            select_0 = _S180;
        }
        else
        {
            bool _S181 = (((*&treeLeaf_0)[_S177]) >> int(24)) != d_0;
            uint _S182 = __ballot_sync(first_2, true);
            hit_1 = _S181;
            select_0 = _S182;
        }
        uint _S183 = __ballot_sync(select_0, hit_1);
        if(hit_1)
        {
            (*&levelEnd_0)[d_0] = _S177;
            uint _S184 = __ballot_sync(select_0, true);
        }
        else
        {
            uint _S185 = __ballot_sync(select_0, true);
        }
        uint _S186 = __ballot_sync(first_1, true);
        n_0 = n_0 + 128U;
        first_1 = _S186;
    }
    __syncthreads();
    uint _S187 = _S117 / 32U;
    uint _S188 = _S117 % 32U;
    int depth_1 = int(12);
    _S120 = _S112;
    for(;;)
    {
        uint _S189 = 0U;
        bool _S190 = depth_1 >= int(0);
        uint _S191 = __ballot_sync(_S120, _S190);
        if(_S190)
        {
            uint _S192 = __ballot_sync(_S120, true);
            _S189 = _S192;
        }
        else
        {
            break;
        }
        uint lo_2 = (*&levelFirst_0)[depth_1];
        uint _S193 = (*&levelEnd_0)[depth_1];
        first_1 = (*&levelFirst_0)[depth_1];
        n_0 = _S189;
        slot_0 = 0U;
        for(;;)
        {
            uint _S194 = 0U;
            bool _S195 = first_1 < _S193;
            uint _S196 = __ballot_sync(n_0, _S195);
            if(_S195)
            {
                uint _S197 = __ballot_sync(n_0, true);
                _S194 = _S197;
            }
            else
            {
                uint _S198 = __ballot_sync(n_0, false);
                uint _S199 = __ballot_sync(n_0, false);
                uint _S200 = __ballot_sync(_S189, true);
                _S113 = _S200;
                break;
            }
            uint n_1 = first_1 + _S188;
            bool _S201 = n_1 < _S193;
            uint _S202 = __ballot_sync(_S194, _S201);
            if(_S201)
            {
                bool _S203 = is_split_0(n_1);
                uint _S204 = __ballot_sync(_S194, true);
                hit_0 = _S203;
                first_2 = _S204;
            }
            else
            {
                uint _S205 = __ballot_sync(_S194, true);
                hit_0 = false;
                first_2 = _S205;
            }
            uint _S206 = __ballot_sync(first_2, hit_0);
            if(hit_0)
            {
                bool _S207 = !is_leaf_0(n_1);
                uint _S208 = __ballot_sync(first_2, true);
                hit_1 = _S207;
                select_0 = _S208;
            }
            else
            {
                uint _S209 = __ballot_sync(first_2, true);
                hit_1 = false;
                select_0 = _S209;
            }
            uint4  _S210 = WaveActiveBallot_0(hit_1, select_0);
            mask_0 = _S210.x;
            slot_1 = select_0;
            slot_2 = slot_0;
            for(;;)
            {
                uint _S211 = 0U;
                bool _S212 = mask_0 != 0U;
                uint _S213 = __ballot_sync(slot_1, _S212);
                if(_S212)
                {
                    uint _S214 = __ballot_sync(slot_1, true);
                    _S211 = _S214;
                }
                else
                {
                    uint _S215 = __ballot_sync(slot_1, false);
                    uint _S216 = __ballot_sync(slot_1, false);
                    uint _S217 = __ballot_sync(select_0, true);
                    break;
                }
                uint node_6 = first_1 + (U32_firstbitlow((mask_0)));
                bool _S218 = slot_2 < 64U;
                uint _S219 = __ballot_sync(_S211, _S218);
                if(_S218)
                {
                    uint2  r_2 = part_range_0((*&nodeCount_1)[node_6], _S187);
                    uint _S220 = range_ones_0(node_6, r_2.x, r_2.y, _S188, _S219);
                    bool _S221 = _S188 == 0U;
                    uint _S222 = __ballot_sync(_S219, _S221);
                    if(_S221)
                    {
                        (*&partOnes_0)[slot_2 * 4U + _S187] = _S220;
                        uint _S223 = __ballot_sync(_S219, true);
                    }
                    else
                    {
                        uint _S224 = __ballot_sync(_S219, true);
                    }
                    uint _S225 = __ballot_sync(_S211, true);
                }
                else
                {
                    uint _S226 = __ballot_sync(_S211, true);
                }
                uint slot_3 = slot_2 + 1U;
                uint _S227 = __ballot_sync(slot_1, true);
                mask_0 = mask_0 & (mask_0 - 1U);
                slot_1 = _S227;
                slot_2 = slot_3;
            }
            uint _S228 = __ballot_sync(n_0, true);
            first_1 = first_1 + 32U;
            n_0 = _S228;
            slot_0 = slot_2;
        }
        __syncthreads();
        first_2 = lo_2;
        select_0 = _S113;
        slot_1 = 0U;
        for(;;)
        {
            uint _S229 = 0U;
            bool _S230 = first_2 < _S193;
            uint _S231 = __ballot_sync(select_0, _S230);
            if(_S230)
            {
                uint _S232 = __ballot_sync(select_0, true);
                _S229 = _S232;
            }
            else
            {
                uint _S233 = __ballot_sync(select_0, false);
                uint _S234 = __ballot_sync(select_0, false);
                uint _S235 = __ballot_sync(_S113, true);
                _S114 = _S235;
                break;
            }
            uint n_2 = first_2 + _S188;
            bool _S236 = n_2 < _S193;
            uint _S237 = __ballot_sync(_S229, _S236);
            if(_S236)
            {
                bool _S238 = is_split_0(n_2);
                uint _S239 = __ballot_sync(_S229, true);
                hit_0 = _S238;
                node_5 = _S239;
            }
            else
            {
                uint _S240 = __ballot_sync(_S229, true);
                hit_0 = false;
                node_5 = _S240;
            }
            uint4  _S241 = WaveActiveBallot_0(hit_0, node_5);
            mask_0 = _S241.x;
            _S142 = node_5;
            slot_2 = slot_1;
            for(;;)
            {
                uint _S242 = 0U;
                bool _S243 = mask_0 != 0U;
                uint _S244 = __ballot_sync(_S142, _S243);
                if(_S243)
                {
                    uint _S245 = __ballot_sync(_S142, true);
                    _S242 = _S245;
                }
                else
                {
                    uint _S246 = __ballot_sync(_S142, false);
                    uint _S247 = __ballot_sync(_S142, false);
                    uint _S248 = __ballot_sync(node_5, true);
                    break;
                }
                uint node_7 = first_2 + (U32_firstbitlow((mask_0)));
                bool _S249 = !is_leaf_0(node_7);
                uint _S250 = __ballot_sync(_S242, _S249);
                uint w_1;
                uint slot_4;
                uint carry_2;
                if(_S249)
                {
                    uint _S251 = 0U;
                    bool _S252 = slot_2 >= 64U;
                    uint _S253 = __ballot_sync(_S250, _S252);
                    if(_S252)
                    {
                        bool _S254 = _S187 == (slot_2 % 4U);
                        uint _S255 = __ballot_sync(_S253, _S254);
                        if(_S254)
                        {
                            decode_range_0(node_7, 0U, (*&nodeCount_1)[node_7], 0U, _S188, _S255);
                            uint _S256 = __ballot_sync(_S253, true);
                        }
                        else
                        {
                            uint _S257 = __ballot_sync(_S253, true);
                        }
                        uint slot_5 = slot_2 + 1U;
                        uint _S258 = __ballot_sync(_S250, false);
                        uint _S259 = __ballot_sync(_S242, false);
                        uint _S260 = __ballot_sync(_S142, true);
                        slot_2 = slot_5;
                        _S142 = _S260;
                        mask_0 = mask_0 & (mask_0 - 1U);
                        continue;
                    }
                    else
                    {
                        uint _S261 = __ballot_sync(_S250, true);
                        _S251 = _S261;
                    }
                    w_1 = 0U;
                    slot_4 = _S251;
                    carry_2 = 0U;
                    for(;;)
                    {
                        bool _S262 = w_1 < _S187;
                        uint _S263 = __ballot_sync(slot_4, _S262);
                        if(_S262)
                        {
                            uint _S264 = __ballot_sync(slot_4, true);
                        }
                        else
                        {
                            uint _S265 = __ballot_sync(slot_4, false);
                            uint _S266 = __ballot_sync(slot_4, false);
                            uint _S267 = __ballot_sync(_S251, true);
                            break;
                        }
                        uint carry_3 = carry_2 + (*&partOnes_0)[slot_2 * 4U + w_1];
                        uint _S268 = __ballot_sync(slot_4, true);
                        w_1 = w_1 + 1U;
                        slot_4 = _S268;
                        carry_2 = carry_3;
                    }
                    uint slot_6 = slot_2 + 1U;
                    uint _S269 = __ballot_sync(_S242, true);
                    w_1 = _S269;
                    slot_4 = slot_6;
                }
                else
                {
                    uint _S270 = __ballot_sync(_S242, true);
                    w_1 = _S270;
                    carry_2 = 0U;
                    slot_4 = slot_2;
                }
                uint2  r_3 = part_range_0((*&nodeCount_1)[node_7], _S187);
                uint _S271 = r_3.x;
                uint _S272 = r_3.y;
                bool _S273 = _S271 < _S272;
                uint _S274 = __ballot_sync(w_1, _S273);
                if(_S273)
                {
                    decode_range_0(node_7, _S271, _S272, carry_2, _S188, _S274);
                    uint _S275 = __ballot_sync(w_1, true);
                }
                else
                {
                    uint _S276 = __ballot_sync(w_1, true);
                }
                uint _S277 = __ballot_sync(_S142, true);
                slot_2 = slot_4;
                _S142 = _S277;
                mask_0 = mask_0 & (mask_0 - 1U);
            }
            uint _S278 = __ballot_sync(select_0, true);
            first_2 = first_2 + 32U;
            select_0 = _S278;
            slot_1 = slot_2;
        }
        node_5 = lo_2 + _S187;
        mask_0 = _S114;
        for(;;)
        {
            uint _S279 = 0U;
            bool _S280 = node_5 < _S193;
            uint _S281 = __ballot_sync(mask_0, _S280);
            if(_S280)
            {
                uint _S282 = __ballot_sync(mask_0, true);
                _S279 = _S282;
            }
            else
            {
                uint _S283 = __ballot_sync(mask_0, false);
                uint _S284 = __ballot_sync(mask_0, false);
                uint _S285 = __ballot_sync(_S114, true);
                break;
            }
            bool _S286 = !is_split_0(node_5);
            uint _S287 = __ballot_sync(_S279, _S286);
            if(_S286)
            {
                bool _S288 = ((*&nodeCount_1)[node_5]) != 0U;
                uint _S289 = __ballot_sync(_S279, true);
                hit_0 = _S288;
                _S142 = _S289;
            }
            else
            {
                uint _S290 = __ballot_sync(_S279, true);
                hit_0 = false;
                _S142 = _S290;
            }
            uint _S291 = __ballot_sync(_S142, hit_0);
            if(hit_0)
            {
                decode_range_0(node_5, 0U, (*&nodeCount_1)[node_5], 0U, _S188, _S291);
                uint _S292 = __ballot_sync(_S142, true);
            }
            else
            {
                uint _S293 = __ballot_sync(_S142, true);
            }
            uint _S294 = __ballot_sync(mask_0, true);
            node_5 = node_5 + 4U;
            mask_0 = _S294;
        }
        __syncthreads();
        uint _S295 = __ballot_sync(_S120, true);
        depth_1 = depth_1 - int(1);
        _S120 = _S295;
    }
    return;
}

static __device__ lane_block_0 slang_ldg_3(lane_block_0 * ptr_3)
{
    uint _S296 = __ldg(&ptr_3->payOff_0);
    uint _S297 = __ldg(&ptr_3->outBase_1);
    lane_block_0 _S298 = { _S296, _S297 };
    return _S298;
}

static __device__ void load128_0(uint a_6, FixedArray<uint, 4>  * w_2)
{
    uint base_1 = a_6 & 4294967292U;
    uint shift_1 = (a_6 & 3U) * 8U;
    ByteAddressBuffer _S299 = globalParams_0->payload_0;
    uint _S300 = (globalParams_0->payload_0).Load<uint >(base_1);
    uint _S301 = (_S299).Load<uint >(base_1 + 4U);
    uint _S302 = (_S299).Load<uint >(base_1 + 8U);
    uint _S303 = (_S299).Load<uint >(base_1 + 12U);
    uint _S304 = (globalParams_0->payload_0).Load<uint >(uint(int(base_1 + 16U)));
    if(shift_1 == 0U)
    {
        (*w_2)[int(0)] = _S300;
        (*w_2)[int(1)] = _S301;
        (*w_2)[int(2)] = _S302;
        (*w_2)[int(3)] = _S303;
        return;
    }
    uint _S305 = 32U - shift_1;
    (*w_2)[int(0)] = (_S300 >> shift_1) | (_S301 << _S305);
    (*w_2)[int(1)] = (_S301 >> shift_1) | (_S302 << _S305);
    (*w_2)[int(2)] = (_S302 >> shift_1) | (_S303 << _S305);
    (*w_2)[int(3)] = (_S303 >> shift_1) | (_S304 << _S305);
    return;
}

static __device__ uint body_word_0(FixedArray<uint, 8>  * row_0, uint c_0)
{
    return (((*row_0)[c_0 >> int(2)]) >> ((c_0 & 3U) * 8U)) & 255U;
}

static __device__ void pfor_lane_0(uint base_2, uint t_0, FixedArray<uint, 8>  * v_4, uint _S306)
{
    uint b_9 = load8_0(base_2);
    uint nexc_0 = load8_0(base_2 + 1U);
    FixedArray<uint, 8>  bitmap_0;
    bitmap_0[0U] = 0U;
    bitmap_0[1U] = 0U;
    bitmap_0[2U] = 0U;
    bitmap_0[3U] = 0U;
    bitmap_0[4U] = 0U;
    bitmap_0[5U] = 0U;
    bitmap_0[6U] = 0U;
    bitmap_0[7U] = 0U;
    uint _S307 = __ballot_sync(_S306, false);
    uint _S308 = __ballot_sync(_S306, false);
    uint _S309 = __ballot_sync(_S306, true);
    uint _S310 = base_2 + 2U;
    bool _S311 = nexc_0 != 0U;
    uint _S312 = __ballot_sync(_S309, _S311);
    uint body_0;
    uint eb_0;
    uint excStart_0;
    uint rank_2;
    uint off_0;
    if(_S311)
    {
        uint ebMode_0 = load8_0(_S310);
        uint eb_1 = ebMode_0 & 127U;
        uint posStart_0 = base_2 + 3U;
        bool _S313 = (ebMode_0 >> int(7)) == 0U;
        uint _S314 = __ballot_sync(_S312, _S313);
        if(_S313)
        {
            bool _S315 = t_0 < 8U;
            uint _S316 = __ballot_sync(_S314, _S315);
            if(_S315)
            {
                uint _S317 = load32_0(posStart_0 + t_0 * 4U);
                uint _S318 = __ballot_sync(_S314, true);
                body_0 = _S317;
                eb_0 = _S318;
            }
            else
            {
                uint _S319 = __ballot_sync(_S314, true);
                body_0 = 0U;
                eb_0 = _S319;
            }
            uint _S320 = WaveReadLaneAt_0(body_0, int(0), eb_0);
            bitmap_0[0U] = _S320;
            uint _S321 = WaveReadLaneAt_0(body_0, int(1), eb_0);
            bitmap_0[1U] = _S321;
            uint _S322 = WaveReadLaneAt_0(body_0, int(2), eb_0);
            bitmap_0[2U] = _S322;
            uint _S323 = WaveReadLaneAt_0(body_0, int(3), eb_0);
            bitmap_0[3U] = _S323;
            uint _S324 = WaveReadLaneAt_0(body_0, int(4), eb_0);
            bitmap_0[4U] = _S324;
            uint _S325 = WaveReadLaneAt_0(body_0, int(5), eb_0);
            bitmap_0[5U] = _S325;
            uint _S326 = WaveReadLaneAt_0(body_0, int(6), eb_0);
            bitmap_0[6U] = _S326;
            uint _S327 = WaveReadLaneAt_0(body_0, int(7), eb_0);
            bitmap_0[7U] = _S327;
            body_0 = posStart_0 + 32U;
        }
        else
        {
            uint _S328 = _S312 & (~_S314);
            uint _S329 = (nexc_0 + 32U - 1U) / 32U;
            body_0 = 0U;
            eb_0 = _S328;
            for(;;)
            {
                uint _S330 = 0U;
                bool _S331 = body_0 < _S329;
                uint _S332 = __ballot_sync(eb_0, _S331);
                if(_S331)
                {
                    uint _S333 = __ballot_sync(eb_0, true);
                    _S330 = _S333;
                }
                else
                {
                    break;
                }
                uint i_0 = body_0 * 32U + t_0;
                bool _S334 = i_0 < nexc_0;
                uint _S335 = __ballot_sync(_S330, _S334);
                if(_S334)
                {
                    uint _S336 = load8_0(posStart_0 + i_0);
                    uint _S337 = __ballot_sync(_S330, true);
                    excStart_0 = _S336;
                    rank_2 = _S337;
                }
                else
                {
                    uint _S338 = __ballot_sync(_S330, true);
                    excStart_0 = 65535U;
                    rank_2 = _S338;
                }
                uint _S339 = excStart_0 >> int(5);
                bool _S340 = _S339 == 0U;
                uint _S341 = __ballot_sync(rank_2, _S340);
                uint _S342;
                if(_S340)
                {
                    uint _S343 = 1U << (excStart_0 & 31U);
                    uint _S344 = __ballot_sync(rank_2, true);
                    off_0 = _S343;
                    _S342 = _S344;
                }
                else
                {
                    uint _S345 = __ballot_sync(rank_2, true);
                    off_0 = 0U;
                    _S342 = _S345;
                }
                uint _S346 = WaveActiveBitOr_0(off_0, _S342);
                bitmap_0[0U] = (bitmap_0[0U]) | _S346;
                bool _S347 = _S339 == 1U;
                uint _S348 = __ballot_sync(_S342, _S347);
                uint _S349;
                uint _S350;
                if(_S347)
                {
                    uint _S351 = 1U << (excStart_0 & 31U);
                    uint _S352 = __ballot_sync(_S342, true);
                    _S349 = _S351;
                    _S350 = _S352;
                }
                else
                {
                    uint _S353 = __ballot_sync(_S342, true);
                    _S349 = 0U;
                    _S350 = _S353;
                }
                uint _S354 = WaveActiveBitOr_0(_S349, _S350);
                bitmap_0[1U] = (bitmap_0[1U]) | _S354;
                bool _S355 = _S339 == 2U;
                uint _S356 = __ballot_sync(_S350, _S355);
                uint _S357;
                uint _S358;
                if(_S355)
                {
                    uint _S359 = 1U << (excStart_0 & 31U);
                    uint _S360 = __ballot_sync(_S350, true);
                    _S357 = _S359;
                    _S358 = _S360;
                }
                else
                {
                    uint _S361 = __ballot_sync(_S350, true);
                    _S357 = 0U;
                    _S358 = _S361;
                }
                uint _S362 = WaveActiveBitOr_0(_S357, _S358);
                bitmap_0[2U] = (bitmap_0[2U]) | _S362;
                bool _S363 = _S339 == 3U;
                uint _S364 = __ballot_sync(_S358, _S363);
                uint _S365;
                uint _S366;
                if(_S363)
                {
                    uint _S367 = 1U << (excStart_0 & 31U);
                    uint _S368 = __ballot_sync(_S358, true);
                    _S365 = _S367;
                    _S366 = _S368;
                }
                else
                {
                    uint _S369 = __ballot_sync(_S358, true);
                    _S365 = 0U;
                    _S366 = _S369;
                }
                uint _S370 = WaveActiveBitOr_0(_S365, _S366);
                bitmap_0[3U] = (bitmap_0[3U]) | _S370;
                bool _S371 = _S339 == 4U;
                uint _S372 = __ballot_sync(_S366, _S371);
                uint _S373;
                uint _S374;
                if(_S371)
                {
                    uint _S375 = 1U << (excStart_0 & 31U);
                    uint _S376 = __ballot_sync(_S366, true);
                    _S373 = _S375;
                    _S374 = _S376;
                }
                else
                {
                    uint _S377 = __ballot_sync(_S366, true);
                    _S373 = 0U;
                    _S374 = _S377;
                }
                uint _S378 = WaveActiveBitOr_0(_S373, _S374);
                bitmap_0[4U] = (bitmap_0[4U]) | _S378;
                bool _S379 = _S339 == 5U;
                uint _S380 = __ballot_sync(_S374, _S379);
                uint _S381;
                uint _S382;
                if(_S379)
                {
                    uint _S383 = 1U << (excStart_0 & 31U);
                    uint _S384 = __ballot_sync(_S374, true);
                    _S381 = _S383;
                    _S382 = _S384;
                }
                else
                {
                    uint _S385 = __ballot_sync(_S374, true);
                    _S381 = 0U;
                    _S382 = _S385;
                }
                uint _S386 = WaveActiveBitOr_0(_S381, _S382);
                bitmap_0[5U] = (bitmap_0[5U]) | _S386;
                bool _S387 = _S339 == 6U;
                uint _S388 = __ballot_sync(_S382, _S387);
                uint _S389;
                uint _S390;
                if(_S387)
                {
                    uint _S391 = 1U << (excStart_0 & 31U);
                    uint _S392 = __ballot_sync(_S382, true);
                    _S389 = _S391;
                    _S390 = _S392;
                }
                else
                {
                    uint _S393 = __ballot_sync(_S382, true);
                    _S389 = 0U;
                    _S390 = _S393;
                }
                uint _S394 = WaveActiveBitOr_0(_S389, _S390);
                bitmap_0[6U] = (bitmap_0[6U]) | _S394;
                bool _S395 = _S339 == 7U;
                uint _S396 = __ballot_sync(_S390, _S395);
                uint _S397;
                uint _S398;
                if(_S395)
                {
                    uint _S399 = 1U << (excStart_0 & 31U);
                    uint _S400 = __ballot_sync(_S390, true);
                    _S397 = _S399;
                    _S398 = _S400;
                }
                else
                {
                    uint _S401 = __ballot_sync(_S390, true);
                    _S397 = 0U;
                    _S398 = _S401;
                }
                uint _S402 = WaveActiveBitOr_0(_S397, _S398);
                bitmap_0[7U] = (bitmap_0[7U]) | _S402;
                uint _S403 = __ballot_sync(_S398, false);
                uint _S404 = __ballot_sync(_S398, false);
                uint _S405 = __ballot_sync(rank_2, true);
                uint _S406 = __ballot_sync(eb_0, true);
                body_0 = body_0 + 1U;
                eb_0 = _S406;
            }
            body_0 = posStart_0 + nexc_0;
        }
        uint _S407 = body_0;
        body_0 = body_0 + ((nexc_0 * eb_1 + 7U) >> int(3));
        eb_0 = eb_1;
        excStart_0 = _S407;
    }
    else
    {
        body_0 = _S310;
        eb_0 = 0U;
        excStart_0 = _S310;
    }
    uint i0_0 = t_0 * 8U;
    uint _S408 = t_0 >> int(2);
    uint _S409 = (t_0 & 3U) * 8U;
    uint _S410 = ((bitmap_0[_S408]) >> _S409) & 255U;
    if(0U < _S408)
    {
        rank_2 = (U32_countbits((bitmap_0[0U])));
    }
    else
    {
        rank_2 = 0U;
    }
    if(1U < _S408)
    {
        rank_2 = rank_2 + (U32_countbits((bitmap_0[1U])));
    }
    if(2U < _S408)
    {
        rank_2 = rank_2 + (U32_countbits((bitmap_0[2U])));
    }
    if(3U < _S408)
    {
        rank_2 = rank_2 + (U32_countbits((bitmap_0[3U])));
    }
    if(4U < _S408)
    {
        rank_2 = rank_2 + (U32_countbits((bitmap_0[4U])));
    }
    if(5U < _S408)
    {
        rank_2 = rank_2 + (U32_countbits((bitmap_0[5U])));
    }
    if(6U < _S408)
    {
        rank_2 = rank_2 + (U32_countbits((bitmap_0[6U])));
    }
    if(7U < _S408)
    {
        rank_2 = rank_2 + (U32_countbits((bitmap_0[7U])));
    }
    uint rank_3 = rank_2 + (U32_countbits(((bitmap_0[_S408]) & (low_mask_0(_S409)))));
    FixedArray<uint, 8>  row_1;
    row_1[0U] = 0U;
    row_1[1U] = 0U;
    row_1[2U] = 0U;
    row_1[3U] = 0U;
    row_1[4U] = 0U;
    row_1[5U] = 0U;
    row_1[6U] = 0U;
    row_1[7U] = 0U;
    if(b_9 != 0U)
    {
        uint bitpos_0 = i0_0 / 16U * b_9;
        uint off_1 = bitpos_0 % 8U;
        uint a_7 = body_0 + bitpos_0 / 8U * 16U + i0_0 % 16U;
        FixedArray<uint, 4>  w_3;
        load128_0(a_7, &w_3);
        row_1[int(0)] = w_3[int(0)];
        row_1[int(1)] = w_3[int(1)];
        row_1[int(2)] = w_3[int(2)];
        row_1[int(3)] = w_3[int(3)];
        if((off_1 + b_9) > 8U)
        {
            load128_0(a_7 + 16U, &w_3);
            row_1[int(4)] = w_3[int(0)];
            row_1[int(5)] = w_3[int(1)];
            row_1[int(6)] = w_3[int(2)];
            row_1[int(7)] = w_3[int(3)];
        }
        off_0 = off_1;
    }
    else
    {
        off_0 = 0U;
    }
    uint _S411 = low_mask_0(b_9);
    FixedArray<uint, 8>  _S412 = row_1;
    uint _S413 = body_word_0(&_S412, 0U);
    FixedArray<uint, 8>  _S414 = row_1;
    uint _S415 = body_word_0(&_S414, 16U);
    (*v_4)[0U] = ((_S413 | (_S415 << 8U)) >> off_0) & _S411;
    FixedArray<uint, 8>  _S416 = row_1;
    uint _S417 = body_word_0(&_S416, 1U);
    FixedArray<uint, 8>  _S418 = row_1;
    uint _S419 = body_word_0(&_S418, 17U);
    (*v_4)[1U] = ((_S417 | (_S419 << 8U)) >> off_0) & _S411;
    FixedArray<uint, 8>  _S420 = row_1;
    uint _S421 = body_word_0(&_S420, 2U);
    FixedArray<uint, 8>  _S422 = row_1;
    uint _S423 = body_word_0(&_S422, 18U);
    (*v_4)[2U] = ((_S421 | (_S423 << 8U)) >> off_0) & _S411;
    FixedArray<uint, 8>  _S424 = row_1;
    uint _S425 = body_word_0(&_S424, 3U);
    FixedArray<uint, 8>  _S426 = row_1;
    uint _S427 = body_word_0(&_S426, 19U);
    (*v_4)[3U] = ((_S425 | (_S427 << 8U)) >> off_0) & _S411;
    FixedArray<uint, 8>  _S428 = row_1;
    uint _S429 = body_word_0(&_S428, 4U);
    FixedArray<uint, 8>  _S430 = row_1;
    uint _S431 = body_word_0(&_S430, 20U);
    (*v_4)[4U] = ((_S429 | (_S431 << 8U)) >> off_0) & _S411;
    FixedArray<uint, 8>  _S432 = row_1;
    uint _S433 = body_word_0(&_S432, 5U);
    FixedArray<uint, 8>  _S434 = row_1;
    uint _S435 = body_word_0(&_S434, 21U);
    (*v_4)[5U] = ((_S433 | (_S435 << 8U)) >> off_0) & _S411;
    FixedArray<uint, 8>  _S436 = row_1;
    uint _S437 = body_word_0(&_S436, 6U);
    FixedArray<uint, 8>  _S438 = row_1;
    uint _S439 = body_word_0(&_S438, 22U);
    (*v_4)[6U] = ((_S437 | (_S439 << 8U)) >> off_0) & _S411;
    FixedArray<uint, 8>  _S440 = row_1;
    uint _S441 = body_word_0(&_S440, 7U);
    FixedArray<uint, 8>  _S442 = row_1;
    uint _S443 = body_word_0(&_S442, 23U);
    (*v_4)[7U] = ((_S441 | (_S443 << 8U)) >> off_0) & _S411;
    if(((_S410 >> 0U) & 1U) != 0U)
    {
        uint bitpos_1 = (rank_3 + (U32_countbits((_S410 & (low_mask_0(0U)))))) * eb_0;
        (*v_4)[0U] = ((*v_4)[0U]) | ((((load32_0(excStart_0 + (bitpos_1 >> int(3)))) >> (bitpos_1 & 7U)) & (low_mask_0(eb_0))) << b_9);
    }
    if(((_S410 >> 1U) & 1U) != 0U)
    {
        uint bitpos_2 = (rank_3 + (U32_countbits((_S410 & (low_mask_0(1U)))))) * eb_0;
        (*v_4)[1U] = ((*v_4)[1U]) | ((((load32_0(excStart_0 + (bitpos_2 >> int(3)))) >> (bitpos_2 & 7U)) & (low_mask_0(eb_0))) << b_9);
    }
    if(((_S410 >> 2U) & 1U) != 0U)
    {
        uint bitpos_3 = (rank_3 + (U32_countbits((_S410 & (low_mask_0(2U)))))) * eb_0;
        (*v_4)[2U] = ((*v_4)[2U]) | ((((load32_0(excStart_0 + (bitpos_3 >> int(3)))) >> (bitpos_3 & 7U)) & (low_mask_0(eb_0))) << b_9);
    }
    if(((_S410 >> 3U) & 1U) != 0U)
    {
        uint bitpos_4 = (rank_3 + (U32_countbits((_S410 & (low_mask_0(3U)))))) * eb_0;
        (*v_4)[3U] = ((*v_4)[3U]) | ((((load32_0(excStart_0 + (bitpos_4 >> int(3)))) >> (bitpos_4 & 7U)) & (low_mask_0(eb_0))) << b_9);
    }
    if(((_S410 >> 4U) & 1U) != 0U)
    {
        uint bitpos_5 = (rank_3 + (U32_countbits((_S410 & (low_mask_0(4U)))))) * eb_0;
        (*v_4)[4U] = ((*v_4)[4U]) | ((((load32_0(excStart_0 + (bitpos_5 >> int(3)))) >> (bitpos_5 & 7U)) & (low_mask_0(eb_0))) << b_9);
    }
    if(((_S410 >> 5U) & 1U) != 0U)
    {
        uint bitpos_6 = (rank_3 + (U32_countbits((_S410 & (low_mask_0(5U)))))) * eb_0;
        (*v_4)[5U] = ((*v_4)[5U]) | ((((load32_0(excStart_0 + (bitpos_6 >> int(3)))) >> (bitpos_6 & 7U)) & (low_mask_0(eb_0))) << b_9);
    }
    if(((_S410 >> 6U) & 1U) != 0U)
    {
        uint bitpos_7 = (rank_3 + (U32_countbits((_S410 & (low_mask_0(6U)))))) * eb_0;
        (*v_4)[6U] = ((*v_4)[6U]) | ((((load32_0(excStart_0 + (bitpos_7 >> int(3)))) >> (bitpos_7 & 7U)) & (low_mask_0(eb_0))) << b_9);
    }
    if(((_S410 >> 7U) & 1U) != 0U)
    {
        uint bitpos_8 = (rank_3 + (U32_countbits((_S410 & (low_mask_0(7U)))))) * eb_0;
        (*v_4)[7U] = ((*v_4)[7U]) | ((((load32_0(excStart_0 + (bitpos_8 >> int(3)))) >> (bitpos_8 & 7U)) & (low_mask_0(eb_0))) << b_9);
    }
    return;
}

extern "C" __global__ void unpack_lane_blocks()
{
    uint _S444 = __ballot_sync(4294967295U, true);
    uint _S445 = threadIdx.x;
    uint t_1 = _S445 % 32U;
    lane_block_0 _S446 = slang_ldg_3((&(globalParams_0->laneBlocks_0)[blockIdx.x * 4U + _S445 / 32U]));
    FixedArray<uint, 8>  v_5;
    pfor_lane_0(_S446.payOff_0, t_1, &v_5, _S444);
    uint _S447 = _S446.outBase_1 + t_1 * 8U;
    uint _S448 = (((v_5[int(4)]) | ((v_5[int(5)]) << int(8))) | ((v_5[int(6)]) << int(16))) | ((v_5[int(7)]) << int(24));
    RWByteAddressBuffer _S449 = globalParams_0->lanes_0;
    globalParams_0->lanes_0.Store(_S447,(((v_5[int(0)]) | ((v_5[int(1)]) << int(8))) | ((v_5[int(2)]) << int(16))) | ((v_5[int(3)]) << int(24)));
    _S449.Store(_S447 + 4U,_S448);
    return;
}

static __device__ join_task_0 slang_ldg_4(join_task_0 * ptr_4)
{
    uint _S450 = __ldg(&ptr_4->laneBase_0);
    uint _S451 = __ldg(&ptr_4->laneStride_0);
    uint _S452 = __ldg(&ptr_4->count_1);
    uint _S453 = __ldg(&ptr_4->outBase_2);
    uint _S454 = __ldg(&ptr_4->start_0);
    uint _S455 = __ldg(&ptr_4->transform_0);
    join_task_0 _S456 = { _S450, _S451, _S452, _S453, _S454, _S455 };
    return _S456;
}

static __device__ uint unzigzag_0(uint v_6)
{
    return ((v_6 >> int(1)) ^ (0U - (v_6 & 1U))) & (low_mask_0(32U));
}

static __device__ bool aligned_run_0(uint elt_0)
{
    return ((elt_0 * 4U) & 31U) == 0U;
}

static __device__ void store_run_0(uint elt_1, FixedArray<uint, 8>  * v_7)
{
    uint _S457 = elt_1 * 4U;
    uint _S458 = (*v_7)[int(1)];
    uint _S459 = (*v_7)[int(2)];
    uint _S460 = (*v_7)[int(3)];
    RWByteAddressBuffer _S461 = globalParams_0->outputBytes_0;
    globalParams_0->outputBytes_0.Store(_S457,(*v_7)[int(0)]);
    _S461.Store(_S457 + 4U,_S458);
    _S461.Store(_S457 + 8U,_S459);
    _S461.Store(_S457 + 12U,_S460);
    uint _S462 = _S457 + 16U;
    uint _S463 = (*v_7)[int(5)];
    uint _S464 = (*v_7)[int(6)];
    uint _S465 = (*v_7)[int(7)];
    RWByteAddressBuffer _S466 = globalParams_0->outputBytes_0;
    globalParams_0->outputBytes_0.Store(_S462,(*v_7)[int(4)]);
    _S466.Store(_S462 + 4U,_S463);
    _S466.Store(_S462 + 8U,_S464);
    _S466.Store(_S462 + 12U,_S465);
    return;
}

extern "C" __global__ void join_lanes()
{
    join_task_0 _S467 = slang_ldg_4((&(globalParams_0->joins_0)[blockIdx.x]));
    uint i0_1 = _S467.start_0 + threadIdx.x * 8U;
    if(i0_1 >= (_S467.count_1))
    {
        return;
    }
    FixedArray<uint, 8>  v_8;
    v_8[0U] = 0U;
    v_8[1U] = 0U;
    v_8[2U] = 0U;
    v_8[3U] = 0U;
    v_8[4U] = 0U;
    v_8[5U] = 0U;
    v_8[6U] = 0U;
    v_8[7U] = 0U;
    uint _S468 = _S467.laneBase_0 + i0_1;
    RWByteAddressBuffer _S469 = globalParams_0->lanes_0;
    uint _S470 = (globalParams_0->lanes_0).Load<uint >(_S468);
    uint _S471 = (_S469).Load<uint >(_S468 + 4U);
    v_8[0U] = (v_8[0U]) | (((_S470 >> 0U) & 255U) << 0U);
    v_8[4U] = (v_8[4U]) | (((_S471 >> 0U) & 255U) << 0U);
    v_8[1U] = (v_8[1U]) | (((_S470 >> 8U) & 255U) << 0U);
    v_8[5U] = (v_8[5U]) | (((_S471 >> 8U) & 255U) << 0U);
    v_8[2U] = (v_8[2U]) | (((_S470 >> 16U) & 255U) << 0U);
    v_8[6U] = (v_8[6U]) | (((_S471 >> 16U) & 255U) << 0U);
    v_8[3U] = (v_8[3U]) | (((_S470 >> 24U) & 255U) << 0U);
    v_8[7U] = (v_8[7U]) | (((_S471 >> 24U) & 255U) << 0U);
    uint _S472 = _S467.laneBase_0 + _S467.laneStride_0 + i0_1;
    RWByteAddressBuffer _S473 = globalParams_0->lanes_0;
    uint _S474 = (globalParams_0->lanes_0).Load<uint >(_S472);
    uint _S475 = (_S473).Load<uint >(_S472 + 4U);
    v_8[0U] = (v_8[0U]) | (((_S474 >> 0U) & 255U) << 8U);
    v_8[4U] = (v_8[4U]) | (((_S475 >> 0U) & 255U) << 8U);
    v_8[1U] = (v_8[1U]) | (((_S474 >> 8U) & 255U) << 8U);
    v_8[5U] = (v_8[5U]) | (((_S475 >> 8U) & 255U) << 8U);
    v_8[2U] = (v_8[2U]) | (((_S474 >> 16U) & 255U) << 8U);
    v_8[6U] = (v_8[6U]) | (((_S475 >> 16U) & 255U) << 8U);
    v_8[3U] = (v_8[3U]) | (((_S474 >> 24U) & 255U) << 8U);
    v_8[7U] = (v_8[7U]) | (((_S475 >> 24U) & 255U) << 8U);
    uint _S476 = _S467.laneBase_0 + 2U * _S467.laneStride_0 + i0_1;
    RWByteAddressBuffer _S477 = globalParams_0->lanes_0;
    uint _S478 = (globalParams_0->lanes_0).Load<uint >(_S476);
    uint _S479 = (_S477).Load<uint >(_S476 + 4U);
    v_8[0U] = (v_8[0U]) | (((_S478 >> 0U) & 255U) << 16U);
    v_8[4U] = (v_8[4U]) | (((_S479 >> 0U) & 255U) << 16U);
    v_8[1U] = (v_8[1U]) | (((_S478 >> 8U) & 255U) << 16U);
    v_8[5U] = (v_8[5U]) | (((_S479 >> 8U) & 255U) << 16U);
    v_8[2U] = (v_8[2U]) | (((_S478 >> 16U) & 255U) << 16U);
    v_8[6U] = (v_8[6U]) | (((_S479 >> 16U) & 255U) << 16U);
    v_8[3U] = (v_8[3U]) | (((_S478 >> 24U) & 255U) << 16U);
    v_8[7U] = (v_8[7U]) | (((_S479 >> 24U) & 255U) << 16U);
    uint _S480 = _S467.laneBase_0 + 3U * _S467.laneStride_0 + i0_1;
    RWByteAddressBuffer _S481 = globalParams_0->lanes_0;
    uint _S482 = (globalParams_0->lanes_0).Load<uint >(_S480);
    uint _S483 = (_S481).Load<uint >(_S480 + 4U);
    v_8[0U] = (v_8[0U]) | (((_S482 >> 0U) & 255U) << 24U);
    v_8[4U] = (v_8[4U]) | (((_S483 >> 0U) & 255U) << 24U);
    v_8[1U] = (v_8[1U]) | (((_S482 >> 8U) & 255U) << 24U);
    v_8[5U] = (v_8[5U]) | (((_S483 >> 8U) & 255U) << 24U);
    v_8[2U] = (v_8[2U]) | (((_S482 >> 16U) & 255U) << 24U);
    v_8[6U] = (v_8[6U]) | (((_S483 >> 16U) & 255U) << 24U);
    v_8[3U] = (v_8[3U]) | (((_S482 >> 24U) & 255U) << 24U);
    v_8[7U] = (v_8[7U]) | (((_S483 >> 24U) & 255U) << 24U);
    if((_S467.transform_0) != 0U)
    {
        v_8[0U] = unzigzag_0(v_8[0U]);
        v_8[1U] = unzigzag_0(v_8[1U]);
        v_8[2U] = unzigzag_0(v_8[2U]);
        v_8[3U] = unzigzag_0(v_8[3U]);
        v_8[4U] = unzigzag_0(v_8[4U]);
        v_8[5U] = unzigzag_0(v_8[5U]);
        v_8[6U] = unzigzag_0(v_8[6U]);
        v_8[7U] = unzigzag_0(v_8[7U]);
    }
    uint elt_2 = _S467.outBase_2 + i0_1;
    bool _S484;
    if((i0_1 + 8U) <= (_S467.count_1))
    {
        _S484 = aligned_run_0(elt_2);
    }
    else
    {
        _S484 = false;
    }
    if(_S484)
    {
        FixedArray<uint, 8>  _S485 = v_8;
        store_run_0(elt_2, &_S485);
    }
    else
    {
        if(i0_1 < (_S467.count_1))
        {
            *(&(globalParams_0->output_1)[elt_2]) = v_8[0U];
        }
        if((i0_1 + 1U) < (_S467.count_1))
        {
            *(&(globalParams_0->output_1)[elt_2 + 1U]) = v_8[1U];
        }
        if((i0_1 + 2U) < (_S467.count_1))
        {
            *(&(globalParams_0->output_1)[elt_2 + 2U]) = v_8[2U];
        }
        if((i0_1 + 3U) < (_S467.count_1))
        {
            *(&(globalParams_0->output_1)[elt_2 + 3U]) = v_8[3U];
        }
        if((i0_1 + 4U) < (_S467.count_1))
        {
            *(&(globalParams_0->output_1)[elt_2 + 4U]) = v_8[4U];
        }
        if((i0_1 + 5U) < (_S467.count_1))
        {
            *(&(globalParams_0->output_1)[elt_2 + 5U]) = v_8[5U];
        }
        if((i0_1 + 6U) < (_S467.count_1))
        {
            *(&(globalParams_0->output_1)[elt_2 + 6U]) = v_8[6U];
        }
        if((i0_1 + 7U) < (_S467.count_1))
        {
            *(&(globalParams_0->output_1)[elt_2 + 7U]) = v_8[7U];
        }
    }
    return;
}

static __device__ plane_task_0 slang_ldg_5(plane_task_0 * ptr_5)
{
    uint _S486 = __ldg(&ptr_5->outBase_3);
    uint _S487 = __ldg(&ptr_5->width_0);
    uint _S488 = __ldg(&ptr_5->rows_0);
    plane_task_0 _S489 = { _S486, _S487, _S488 };
    return _S489;
}

static __device__ void load_run_0(uint elt_3, FixedArray<uint, 8>  * v_9)
{
    uint _S490 = elt_3 * 4U;
    RWByteAddressBuffer _S491 = globalParams_0->outputBytes_0;
    uint _S492 = (globalParams_0->outputBytes_0).Load<uint >(_S490);
    uint _S493 = (_S491).Load<uint >(_S490 + 4U);
    uint _S494 = (_S491).Load<uint >(_S490 + 8U);
    uint _S495 = (_S491).Load<uint >(_S490 + 12U);
    uint _S496 = _S490 + 16U;
    RWByteAddressBuffer _S497 = globalParams_0->outputBytes_0;
    uint _S498 = (globalParams_0->outputBytes_0).Load<uint >(_S496);
    uint _S499 = (_S497).Load<uint >(_S496 + 4U);
    uint _S500 = (_S497).Load<uint >(_S496 + 8U);
    uint _S501 = (_S497).Load<uint >(_S496 + 12U);
    (*v_9)[int(0)] = _S492;
    (*v_9)[int(1)] = _S493;
    (*v_9)[int(2)] = _S494;
    (*v_9)[int(3)] = _S495;
    (*v_9)[int(4)] = _S498;
    (*v_9)[int(5)] = _S499;
    (*v_9)[int(6)] = _S500;
    (*v_9)[int(7)] = _S501;
    return;
}

static __device__ void load_row_0(uint o0_0, uint x0_0, uint width_1, FixedArray<uint, 8>  * r_4)
{
    bool _S502;
    if((x0_0 + 8U) <= width_1)
    {
        _S502 = aligned_run_0(o0_0 + x0_0);
    }
    else
    {
        _S502 = false;
    }
    if(_S502)
    {
        load_run_0(o0_0 + x0_0, r_4);
    }
    else
    {
        uint _S503;
        if(x0_0 < width_1)
        {
            _S503 = *(&(globalParams_0->output_1)[o0_0 + x0_0]);
        }
        else
        {
            _S503 = 0U;
        }
        (*r_4)[0U] = _S503;
        if((x0_0 + 1U) < width_1)
        {
            _S503 = *(&(globalParams_0->output_1)[o0_0 + x0_0 + 1U]);
        }
        else
        {
            _S503 = 0U;
        }
        (*r_4)[1U] = _S503;
        if((x0_0 + 2U) < width_1)
        {
            _S503 = *(&(globalParams_0->output_1)[o0_0 + x0_0 + 2U]);
        }
        else
        {
            _S503 = 0U;
        }
        (*r_4)[2U] = _S503;
        if((x0_0 + 3U) < width_1)
        {
            _S503 = *(&(globalParams_0->output_1)[o0_0 + x0_0 + 3U]);
        }
        else
        {
            _S503 = 0U;
        }
        (*r_4)[3U] = _S503;
        if((x0_0 + 4U) < width_1)
        {
            _S503 = *(&(globalParams_0->output_1)[o0_0 + x0_0 + 4U]);
        }
        else
        {
            _S503 = 0U;
        }
        (*r_4)[4U] = _S503;
        if((x0_0 + 5U) < width_1)
        {
            _S503 = *(&(globalParams_0->output_1)[o0_0 + x0_0 + 5U]);
        }
        else
        {
            _S503 = 0U;
        }
        (*r_4)[5U] = _S503;
        if((x0_0 + 6U) < width_1)
        {
            _S503 = *(&(globalParams_0->output_1)[o0_0 + x0_0 + 6U]);
        }
        else
        {
            _S503 = 0U;
        }
        (*r_4)[6U] = _S503;
        if((x0_0 + 7U) < width_1)
        {
            _S503 = *(&(globalParams_0->output_1)[o0_0 + x0_0 + 7U]);
        }
        else
        {
            _S503 = 0U;
        }
        (*r_4)[7U] = _S503;
    }
    return;
}

static __device__ void store_row_0(uint o0_1, uint x0_1, uint width_2, FixedArray<uint, 8>  * r_5)
{
    bool _S504;
    if((x0_1 + 8U) <= width_2)
    {
        _S504 = aligned_run_0(o0_1 + x0_1);
    }
    else
    {
        _S504 = false;
    }
    if(_S504)
    {
        store_run_0(o0_1 + x0_1, r_5);
    }
    else
    {
        if(x0_1 < width_2)
        {
            *(&(globalParams_0->output_1)[o0_1 + x0_1]) = (*r_5)[0U];
        }
        if((x0_1 + 1U) < width_2)
        {
            *(&(globalParams_0->output_1)[o0_1 + x0_1 + 1U]) = (*r_5)[1U];
        }
        if((x0_1 + 2U) < width_2)
        {
            *(&(globalParams_0->output_1)[o0_1 + x0_1 + 2U]) = (*r_5)[2U];
        }
        if((x0_1 + 3U) < width_2)
        {
            *(&(globalParams_0->output_1)[o0_1 + x0_1 + 3U]) = (*r_5)[3U];
        }
        if((x0_1 + 4U) < width_2)
        {
            *(&(globalParams_0->output_1)[o0_1 + x0_1 + 4U]) = (*r_5)[4U];
        }
        if((x0_1 + 5U) < width_2)
        {
            *(&(globalParams_0->output_1)[o0_1 + x0_1 + 5U]) = (*r_5)[5U];
        }
        if((x0_1 + 6U) < width_2)
        {
            *(&(globalParams_0->output_1)[o0_1 + x0_1 + 6U]) = (*r_5)[6U];
        }
        if((x0_1 + 7U) < width_2)
        {
            *(&(globalParams_0->output_1)[o0_1 + x0_1 + 7U]) = (*r_5)[7U];
        }
    }
    return;
}

extern "C" __global__ void scan_planes()
{
    uint _S505 = __ballot_sync(4294967295U, true);
    uint _S506 = threadIdx.x;
    uint t_2 = _S506 % 32U;
    plane_task_0 _S507 = slang_ldg_5((&(globalParams_0->planes_0)[blockIdx.x * 4U + _S506 / 32U]));
    bool _S508 = (_S507.width_0) > 256U;
    uint _S509 = __ballot_sync(_S505, _S508);
    bool _S510;
    uint y_0;
    if(_S508)
    {
        uint _S511 = __ballot_sync(_S505, true);
        _S510 = true;
        y_0 = _S511;
    }
    else
    {
        bool _S512 = (_S507.rows_0) == 0U;
        uint _S513 = __ballot_sync(_S505, true);
        _S510 = _S512;
        y_0 = _S513;
    }
    uint _S514 = 0U;
    uint _S515 = __ballot_sync(y_0, _S510);
    if(_S510)
    {
        return;
    }
    else
    {
        uint _S516 = __ballot_sync(y_0, true);
        _S514 = _S516;
    }
    uint x0_2 = t_2 * 8U;
    FixedArray<uint, 8>  column_0;
    FixedArray<uint, 8>  next_0;
    column_0[0U] = 0U;
    column_0[1U] = 0U;
    column_0[2U] = 0U;
    column_0[3U] = 0U;
    column_0[4U] = 0U;
    column_0[5U] = 0U;
    column_0[6U] = 0U;
    column_0[7U] = 0U;
    uint _S517 = __ballot_sync(_S514, false);
    uint _S518 = __ballot_sync(_S514, false);
    uint _S519 = __ballot_sync(_S514, true);
    load_row_0(_S507.outBase_3, x0_2, _S507.width_0, &next_0);
    y_0 = 0U;
    uint _S520 = _S519;
    for(;;)
    {
        uint _S521 = 0U;
        bool _S522 = y_0 < (_S507.rows_0);
        uint _S523 = __ballot_sync(_S520, _S522);
        if(_S522)
        {
            uint _S524 = __ballot_sync(_S520, true);
            _S521 = _S524;
        }
        else
        {
            break;
        }
        uint o0_2 = _S507.outBase_3 + y_0 * _S507.width_0;
        FixedArray<uint, 8>  r_6;
        r_6[0U] = next_0[0U];
        r_6[1U] = next_0[1U];
        r_6[2U] = next_0[2U];
        r_6[3U] = next_0[3U];
        r_6[4U] = next_0[4U];
        r_6[5U] = next_0[5U];
        r_6[6U] = next_0[6U];
        r_6[7U] = next_0[7U];
        uint _S525 = __ballot_sync(_S521, false);
        uint _S526 = __ballot_sync(_S521, false);
        uint _S527 = __ballot_sync(_S521, true);
        uint _S528 = y_0 + 1U;
        bool _S529 = _S528 < (_S507.rows_0);
        uint _S530 = __ballot_sync(_S527, _S529);
        uint _S531;
        if(_S529)
        {
            load_row_0(o0_2 + _S507.width_0, x0_2, _S507.width_0, &next_0);
            uint _S532 = __ballot_sync(_S527, true);
            _S531 = _S532;
        }
        else
        {
            uint _S533 = __ballot_sync(_S527, true);
            _S531 = _S533;
        }
        uint local_0 = r_6[0U] + r_6[1U];
        r_6[1U] = local_0;
        uint local_1 = local_0 + r_6[2U];
        r_6[2U] = local_1;
        uint local_2 = local_1 + r_6[3U];
        r_6[3U] = local_2;
        uint local_3 = local_2 + r_6[4U];
        r_6[4U] = local_3;
        uint local_4 = local_3 + r_6[5U];
        r_6[5U] = local_4;
        uint local_5 = local_4 + r_6[6U];
        r_6[6U] = local_5;
        uint local_6 = local_5 + r_6[7U];
        r_6[7U] = local_6;
        uint _S534 = __ballot_sync(_S531, false);
        uint _S535 = __ballot_sync(_S531, false);
        uint _S536 = __ballot_sync(_S531, true);
        uint _S537 = WavePrefixSum_0(local_6, _S536);
        uint _S538 = column_0[0U] + (r_6[0U] + _S537);
        column_0[0U] = _S538;
        r_6[0U] = _S538;
        uint _S539 = column_0[1U] + (r_6[1U] + _S537);
        column_0[1U] = _S539;
        r_6[1U] = _S539;
        uint _S540 = column_0[2U] + (r_6[2U] + _S537);
        column_0[2U] = _S540;
        r_6[2U] = _S540;
        uint _S541 = column_0[3U] + (r_6[3U] + _S537);
        column_0[3U] = _S541;
        r_6[3U] = _S541;
        uint _S542 = column_0[4U] + (r_6[4U] + _S537);
        column_0[4U] = _S542;
        r_6[4U] = _S542;
        uint _S543 = column_0[5U] + (r_6[5U] + _S537);
        column_0[5U] = _S543;
        r_6[5U] = _S543;
        uint _S544 = column_0[6U] + (r_6[6U] + _S537);
        column_0[6U] = _S544;
        r_6[6U] = _S544;
        uint _S545 = column_0[7U] + (r_6[7U] + _S537);
        column_0[7U] = _S545;
        r_6[7U] = _S545;
        uint _S546 = __ballot_sync(_S536, false);
        uint _S547 = __ballot_sync(_S536, false);
        uint _S548 = __ballot_sync(_S536, true);
        FixedArray<uint, 8>  _S549 = r_6;
        store_row_0(o0_2, x0_2, _S507.width_0, &_S549);
        uint _S550 = __ballot_sync(_S520, true);
        y_0 = _S528;
        _S520 = _S550;
    }
    return;
}

extern "C" __global__ void scan_rows()
{
    uint _S551 = __ballot_sync(4294967295U, true);
    uint _S552 = threadIdx.x;
    uint _S553 = _S552 % 32U;
    plane_task_0 _S554 = slang_ldg_5((&(globalParams_0->planes_0)[blockIdx.x]));
    uint y_1 = blockIdx.y * 4U + _S552 / 32U;
    bool _S555 = (_S554.width_0) <= 256U;
    uint _S556 = __ballot_sync(_S551, _S555);
    bool _S557;
    uint segment_0;
    if(_S555)
    {
        uint _S558 = __ballot_sync(_S551, true);
        _S557 = true;
        segment_0 = _S558;
    }
    else
    {
        bool _S559 = y_1 >= (_S554.rows_0);
        uint _S560 = __ballot_sync(_S551, true);
        _S557 = _S559;
        segment_0 = _S560;
    }
    uint _S561 = 0U;
    uint _S562 = __ballot_sync(segment_0, _S557);
    if(_S557)
    {
        return;
    }
    else
    {
        uint _S563 = __ballot_sync(segment_0, true);
        _S561 = _S563;
    }
    uint _S564 = _S554.outBase_3 + y_1 * _S554.width_0;
    uint _S565 = (_S554.width_0 + 256U - 1U) / 256U;
    segment_0 = 0U;
    uint _S566;
    _S566 = _S561;
    uint rowCarry_0 = 0U;
    for(;;)
    {
        uint _S567 = 0U;
        bool _S568 = segment_0 < _S565;
        uint _S569 = __ballot_sync(_S566, _S568);
        if(_S568)
        {
            uint _S570 = __ballot_sync(_S566, true);
            _S567 = _S570;
        }
        else
        {
            break;
        }
        uint xs_0 = segment_0 * 256U + _S553 * 8U;
        FixedArray<uint, 8>  r_7;
        load_row_0(_S564, xs_0, _S554.width_0, &r_7);
        uint local_7 = r_7[0U] + r_7[1U];
        r_7[1U] = local_7;
        uint local_8 = local_7 + r_7[2U];
        r_7[2U] = local_8;
        uint local_9 = local_8 + r_7[3U];
        r_7[3U] = local_9;
        uint local_10 = local_9 + r_7[4U];
        r_7[4U] = local_10;
        uint local_11 = local_10 + r_7[5U];
        r_7[5U] = local_11;
        uint local_12 = local_11 + r_7[6U];
        r_7[6U] = local_12;
        uint local_13 = local_12 + r_7[7U];
        r_7[7U] = local_13;
        uint _S571 = __ballot_sync(_S567, false);
        uint _S572 = __ballot_sync(_S567, false);
        uint _S573 = __ballot_sync(_S567, true);
        uint _S574 = WavePrefixSum_0(local_13, _S573);
        uint _S575 = _S574 + rowCarry_0;
        uint _S576 = WaveActiveSum_0(local_13, _S573);
        uint rowCarry_1 = rowCarry_0 + _S576;
        r_7[0U] = r_7[0U] + _S575;
        r_7[1U] = r_7[1U] + _S575;
        r_7[2U] = r_7[2U] + _S575;
        r_7[3U] = r_7[3U] + _S575;
        r_7[4U] = r_7[4U] + _S575;
        r_7[5U] = r_7[5U] + _S575;
        r_7[6U] = r_7[6U] + _S575;
        r_7[7U] = r_7[7U] + _S575;
        uint _S577 = __ballot_sync(_S573, false);
        uint _S578 = __ballot_sync(_S573, false);
        uint _S579 = __ballot_sync(_S573, true);
        FixedArray<uint, 8>  _S580 = r_7;
        store_row_0(_S564, xs_0, _S554.width_0, &_S580);
        uint _S581 = __ballot_sync(_S566, true);
        segment_0 = segment_0 + 1U;
        _S566 = _S581;
        rowCarry_0 = rowCarry_1;
    }
    return;
}

extern "C" __global__ void scan_columns()
{
    plane_task_0 _S582 = slang_ldg_5((&(globalParams_0->planes_0)[blockIdx.x]));
    uint x_0 = blockIdx.y * 128U + threadIdx.x;
    bool _S583;
    if((_S582.width_0) <= 256U)
    {
        _S583 = true;
    }
    else
    {
        _S583 = x_0 >= (_S582.width_0);
    }
    if(_S583)
    {
        return;
    }
    uint y_2 = 0U;
    uint carry_4 = 0U;
    for(;;)
    {
        if(y_2 < (_S582.rows_0))
        {
        }
        else
        {
            break;
        }
        uint o_0 = _S582.outBase_3 + y_2 * _S582.width_0 + x_0;
        uint carry_5 = carry_4 + *(&(globalParams_0->output_1)[o_0]);
        *(&(globalParams_0->output_1)[o_0]) = carry_5;
        y_2 = y_2 + 1U;
        carry_4 = carry_5;
    }
    return;
}

static __device__ raw_copy_0 slang_ldg_6(raw_copy_0 * ptr_6)
{
    uint _S584 = __ldg(&ptr_6->source_0);
    uint _S585 = __ldg(&ptr_6->destination_0);
    uint _S586 = __ldg(&ptr_6->count_2);
    raw_copy_0 _S587 = { _S584, _S585, _S586 };
    return _S587;
}

extern "C" __global__ void copy_raw()
{
    raw_copy_0 _S588 = slang_ldg_6((&(globalParams_0->rawCopies_0)[blockIdx.x]));
    uint i_1 = threadIdx.x;
    for(;;)
    {
        if(i_1 < (_S588.count_2))
        {
        }
        else
        {
            break;
        }
        uint * _S589 = (&(globalParams_0->output_1)[_S588.destination_0 + i_1]);
        uint _S590 = __ldg((&(globalParams_0->rawValues_0)[_S588.source_0 + i_1]));
        *_S589 = _S590;
        i_1 = i_1 + 128U;
    }
    return;
}

