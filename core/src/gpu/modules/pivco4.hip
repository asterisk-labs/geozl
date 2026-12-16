// Replaces Slang's CUDA prelude in generated HIP modules. On AMD wave64,
// wave intrinsics operate on one 32-lane half of the wave.
#include <hip/hip_runtime.h>
#include <stdint.h>
#include <string.h>

#define SLANG_CUDA_CALL __device__ __forceinline__

typedef unsigned int uint;
typedef unsigned short ushort;
typedef unsigned char uchar;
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
    memcpy(&v, (const char *)data + i, sizeof(T));
    return v;
  }
  const uint32_t *data;
  size_t sizeInBytes;
};

struct RWByteAddressBuffer {
  template <typename T> SLANG_CUDA_CALL T Load(size_t i) const {
    T v;
    memcpy(&v, (const char *)data + i, sizeof(T));
    return v;
  }
  template <typename T> SLANG_CUDA_CALL void Store(size_t i, T v) const {
    memcpy((char *)data + i, &v, sizeof(T));
  }
  uint32_t *data;
  size_t sizeInBytes;
};

SLANG_CUDA_CALL uint32_t geozl_ballot(uint32_t mask, int pred) {
  return (uint32_t)(__ballot(pred) >> (__lane_id() & 32u)) & mask;
}
SLANG_CUDA_CALL bool geozl_any(uint32_t mask, int pred) {
  return geozl_ballot(mask, pred) != 0;
}
template <typename T> SLANG_CUDA_CALL T geozl_shfl(uint32_t, T v, int src) {
  return __shfl(v, src, 32);
}
template <typename T>
SLANG_CUDA_CALL T geozl_shfl_up(uint32_t, T v, unsigned d) {
  return __shfl_up(v, d, 32);
}
template <typename T> SLANG_CUDA_CALL T geozl_shfl_xor(uint32_t, T v, int m) {
  return __shfl_xor(v, m, 32);
}

#define __ballot_sync geozl_ballot
#define __any_sync geozl_any
#define __shfl_sync geozl_shfl
#define __shfl_up_sync geozl_shfl_up
#define __shfl_xor_sync geozl_shfl_xor

// One shuffle per lane in mask, so partial masks work.
template <typename T> SLANG_CUDA_CALL T _waveSum(WarpMask mask, T val) {
  T acc = 0;
  for (uint32_t r = mask; r; r &= r - 1)
    acc += __shfl(val, __ffs(r) - 1, 32);
  return acc;
}
template <typename T> SLANG_CUDA_CALL T _waveOr(WarpMask mask, T val) {
  T acc = 0;
  for (uint32_t r = mask; r; r &= r - 1)
    acc |= __shfl(val, __ffs(r) - 1, 32);
  return acc;
}
template <typename T> SLANG_CUDA_CALL T _wavePrefixSum(WarpMask mask, T val) {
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
SLANG_CUDA_CALL uint32_t U32_countbits(uint32_t v) { return __popc(v); }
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
    RWStructuredBuffer<uchar> scratch_0;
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

static __device__ uint WaveReadLaneAt_0(uint value_0, int lane_0, uint _S4)
{
    uint _S5 = (__shfl_sync((WaveGetActiveMask_0(_S4)), (value_0), (lane_0)));
    return _S5;
}

static __device__ uint WaveActiveSum_0(uint expr_1, uint _S6)
{
    uint _S7 = (_waveSum((make_uint4 (WaveGetActiveMask_0(_S6), 0U, 0U, 0U)).x, (expr_1)));
    return _S7;
}

static __device__ uint WavePrefixSum_0(uint expr_2, uint _S8)
{
    uint _S9 = (_wavePrefixSum((make_uint4 (WaveGetActiveMask_0(_S8), 0U, 0U, 0U)).x, (expr_2)) );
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

static __device__ uint load32_0(uint a_0)
{
    uint shift_0 = (a_0 & 3U) * 8U;
    uint _S24 = a_0 & 4294967292U;
    uint _S25 = (globalParams_0->payload_0).Load<uint >(uint(int(_S24)));
    if(shift_0 == 0U)
    {
        return _S25;
    }
    uint _S26 = (globalParams_0->payload_0).Load<uint >(uint(int(_S24 + 4U)));
    return (_S25 >> shift_0) | (_S26 << (32U - shift_0));
}

static __device__ uint low_mask_0(uint b_0)
{
    uint _S27;
    if(b_0 >= 32U)
    {
        _S27 = 4294967295U;
    }
    else
    {
        _S27 = (1U << b_0) - 1U;
    }
    return _S27;
}

static __device__ uint symbol_at_0(uint symbolBase_1, uint rank_0)
{
    uint a_1 = symbolBase_1 + rank_0;
    uint _S28 = (globalParams_0->symbols_0).Load<uint >(uint(int(a_1 & 4294967292U)));
    return (_S28 >> ((a_1 & 3U) * 8U)) & 255U;
}

static __device__ void write_parity_0(bool toLanes_0, uint offset_1, uint value_1)
{
    if(toLanes_0)
    {
        *(&(globalParams_0->laneBytes_0)[offset_1]) = uchar(value_1);
    }
    else
    {
        *(&(globalParams_0->scratch_0)[offset_1]) = uchar(value_1);
    }
    return;
}

static __device__ void decode_leaf_0(pivco_block_0 * blk_0, uint node_0, uint leaf_1, uint count_3, uint outputBase_0, bool toLanes_1, uint lane_1)
{
    uint _S29 = (leaf_1 >> int(8)) & 255U;
    uint p0_0 = lane_1 * 8U;
    for(;;)
    {
        bool _S30 = p0_0 < count_3;
        if(_S30)
        {
        }
        else
        {
            break;
        }
        uint index_0;
        if(_S30)
        {
            if(_S29 != 0U)
            {
                uint bitpos_0 = p0_0 * _S29;
                index_0 = ((load32_0((*&nodeOffset_0)[node_0] + (bitpos_0 >> int(3)))) >> (bitpos_0 & 7U)) & (low_mask_0(_S29));
            }
            else
            {
                index_0 = 0U;
            }
            write_parity_0(toLanes_1, outputBase_0 + p0_0, symbol_at_0(blk_0->symbolBase_0, (leaf_1 & 255U) + index_0));
        }
        uint p_0 = p0_0 + 1U;
        if(p_0 < count_3)
        {
            if(_S29 != 0U)
            {
                uint bitpos_1 = p_0 * _S29;
                index_0 = ((load32_0((*&nodeOffset_0)[node_0] + (bitpos_1 >> int(3)))) >> (bitpos_1 & 7U)) & (low_mask_0(_S29));
            }
            else
            {
                index_0 = 0U;
            }
            write_parity_0(toLanes_1, outputBase_0 + p_0, symbol_at_0(blk_0->symbolBase_0, (leaf_1 & 255U) + index_0));
        }
        uint p_1 = p0_0 + 2U;
        if(p_1 < count_3)
        {
            if(_S29 != 0U)
            {
                uint bitpos_2 = p_1 * _S29;
                index_0 = ((load32_0((*&nodeOffset_0)[node_0] + (bitpos_2 >> int(3)))) >> (bitpos_2 & 7U)) & (low_mask_0(_S29));
            }
            else
            {
                index_0 = 0U;
            }
            write_parity_0(toLanes_1, outputBase_0 + p_1, symbol_at_0(blk_0->symbolBase_0, (leaf_1 & 255U) + index_0));
        }
        uint p_2 = p0_0 + 3U;
        if(p_2 < count_3)
        {
            if(_S29 != 0U)
            {
                uint bitpos_3 = p_2 * _S29;
                index_0 = ((load32_0((*&nodeOffset_0)[node_0] + (bitpos_3 >> int(3)))) >> (bitpos_3 & 7U)) & (low_mask_0(_S29));
            }
            else
            {
                index_0 = 0U;
            }
            write_parity_0(toLanes_1, outputBase_0 + p_2, symbol_at_0(blk_0->symbolBase_0, (leaf_1 & 255U) + index_0));
        }
        uint p_3 = p0_0 + 4U;
        if(p_3 < count_3)
        {
            if(_S29 != 0U)
            {
                uint bitpos_4 = p_3 * _S29;
                index_0 = ((load32_0((*&nodeOffset_0)[node_0] + (bitpos_4 >> int(3)))) >> (bitpos_4 & 7U)) & (low_mask_0(_S29));
            }
            else
            {
                index_0 = 0U;
            }
            write_parity_0(toLanes_1, outputBase_0 + p_3, symbol_at_0(blk_0->symbolBase_0, (leaf_1 & 255U) + index_0));
        }
        uint p_4 = p0_0 + 5U;
        if(p_4 < count_3)
        {
            if(_S29 != 0U)
            {
                uint bitpos_5 = p_4 * _S29;
                index_0 = ((load32_0((*&nodeOffset_0)[node_0] + (bitpos_5 >> int(3)))) >> (bitpos_5 & 7U)) & (low_mask_0(_S29));
            }
            else
            {
                index_0 = 0U;
            }
            write_parity_0(toLanes_1, outputBase_0 + p_4, symbol_at_0(blk_0->symbolBase_0, (leaf_1 & 255U) + index_0));
        }
        uint p_5 = p0_0 + 6U;
        if(p_5 < count_3)
        {
            if(_S29 != 0U)
            {
                uint bitpos_6 = p_5 * _S29;
                index_0 = ((load32_0((*&nodeOffset_0)[node_0] + (bitpos_6 >> int(3)))) >> (bitpos_6 & 7U)) & (low_mask_0(_S29));
            }
            else
            {
                index_0 = 0U;
            }
            write_parity_0(toLanes_1, outputBase_0 + p_5, symbol_at_0(blk_0->symbolBase_0, (leaf_1 & 255U) + index_0));
        }
        uint p_6 = p0_0 + 7U;
        if(p_6 < count_3)
        {
            if(_S29 != 0U)
            {
                uint bitpos_7 = p_6 * _S29;
                index_0 = ((load32_0((*&nodeOffset_0)[node_0] + (bitpos_7 >> int(3)))) >> (bitpos_7 & 7U)) & (low_mask_0(_S29));
            }
            else
            {
                index_0 = 0U;
            }
            write_parity_0(toLanes_1, outputBase_0 + p_6, symbol_at_0(blk_0->symbolBase_0, (leaf_1 & 255U) + index_0));
        }
        p0_0 = p0_0 + 256U;
    }
    return;
}

static __device__ uint read_parity_0(bool fromLanes_0, uint offset_2)
{
    uint _S31;
    if(fromLanes_0)
    {
        _S31 = uint(*(&(globalParams_0->laneBytes_0)[offset_2]));
    }
    else
    {
        _S31 = uint(*(&(globalParams_0->scratch_0)[offset_2]));
    }
    return _S31;
}

static __device__ void merge_byte_0(uint bits_0, uint p0_1, uint count_4, uint leftCount_0, uint onesBefore_0, uint zerosBefore_0, uint outputBase_1, bool toLanes_2)
{
    uint localOnes_0;
    uint localZeros_0;
    if(p0_1 < count_4)
    {
        bool right_0 = ((bits_0 >> 0U) & 1U) != 0U;
        write_parity_0(toLanes_2, outputBase_1 + p0_1, read_parity_0(!toLanes_2, outputBase_1 + _slang_select(right_0, leftCount_0 + onesBefore_0,zerosBefore_0)));
        if(right_0)
        {
            localOnes_0 = 1U;
        }
        else
        {
            localOnes_0 = 0U;
        }
        if(right_0)
        {
            localZeros_0 = 0U;
        }
        else
        {
            localZeros_0 = 1U;
        }
    }
    else
    {
        localOnes_0 = 0U;
        localZeros_0 = 0U;
    }
    uint p_7 = p0_1 + 1U;
    uint _S32;
    if(p_7 < count_4)
    {
        bool right_1 = ((bits_0 >> 1U) & 1U) != 0U;
        write_parity_0(toLanes_2, outputBase_1 + p_7, read_parity_0(!toLanes_2, outputBase_1 + _slang_select(right_1, leftCount_0 + onesBefore_0 + localOnes_0,zerosBefore_0 + localZeros_0)));
        if(right_1)
        {
            _S32 = 1U;
        }
        else
        {
            _S32 = 0U;
        }
        uint localOnes_1 = localOnes_0 + _S32;
        if(right_1)
        {
            localOnes_0 = 0U;
        }
        else
        {
            localOnes_0 = 1U;
        }
        uint localZeros_1 = localZeros_0 + localOnes_0;
        localOnes_0 = localOnes_1;
        localZeros_0 = localZeros_1;
    }
    uint p_8 = p0_1 + 2U;
    if(p_8 < count_4)
    {
        bool right_2 = ((bits_0 >> 2U) & 1U) != 0U;
        write_parity_0(toLanes_2, outputBase_1 + p_8, read_parity_0(!toLanes_2, outputBase_1 + _slang_select(right_2, leftCount_0 + onesBefore_0 + localOnes_0,zerosBefore_0 + localZeros_0)));
        if(right_2)
        {
            _S32 = 1U;
        }
        else
        {
            _S32 = 0U;
        }
        uint localOnes_2 = localOnes_0 + _S32;
        if(right_2)
        {
            localOnes_0 = 0U;
        }
        else
        {
            localOnes_0 = 1U;
        }
        uint localZeros_2 = localZeros_0 + localOnes_0;
        localOnes_0 = localOnes_2;
        localZeros_0 = localZeros_2;
    }
    uint p_9 = p0_1 + 3U;
    if(p_9 < count_4)
    {
        bool right_3 = ((bits_0 >> 3U) & 1U) != 0U;
        write_parity_0(toLanes_2, outputBase_1 + p_9, read_parity_0(!toLanes_2, outputBase_1 + _slang_select(right_3, leftCount_0 + onesBefore_0 + localOnes_0,zerosBefore_0 + localZeros_0)));
        if(right_3)
        {
            _S32 = 1U;
        }
        else
        {
            _S32 = 0U;
        }
        uint localOnes_3 = localOnes_0 + _S32;
        if(right_3)
        {
            localOnes_0 = 0U;
        }
        else
        {
            localOnes_0 = 1U;
        }
        uint localZeros_3 = localZeros_0 + localOnes_0;
        localOnes_0 = localOnes_3;
        localZeros_0 = localZeros_3;
    }
    uint p_10 = p0_1 + 4U;
    if(p_10 < count_4)
    {
        bool right_4 = ((bits_0 >> 4U) & 1U) != 0U;
        write_parity_0(toLanes_2, outputBase_1 + p_10, read_parity_0(!toLanes_2, outputBase_1 + _slang_select(right_4, leftCount_0 + onesBefore_0 + localOnes_0,zerosBefore_0 + localZeros_0)));
        if(right_4)
        {
            _S32 = 1U;
        }
        else
        {
            _S32 = 0U;
        }
        uint localOnes_4 = localOnes_0 + _S32;
        if(right_4)
        {
            localOnes_0 = 0U;
        }
        else
        {
            localOnes_0 = 1U;
        }
        uint localZeros_4 = localZeros_0 + localOnes_0;
        localOnes_0 = localOnes_4;
        localZeros_0 = localZeros_4;
    }
    uint p_11 = p0_1 + 5U;
    if(p_11 < count_4)
    {
        bool right_5 = ((bits_0 >> 5U) & 1U) != 0U;
        write_parity_0(toLanes_2, outputBase_1 + p_11, read_parity_0(!toLanes_2, outputBase_1 + _slang_select(right_5, leftCount_0 + onesBefore_0 + localOnes_0,zerosBefore_0 + localZeros_0)));
        if(right_5)
        {
            _S32 = 1U;
        }
        else
        {
            _S32 = 0U;
        }
        uint localOnes_5 = localOnes_0 + _S32;
        if(right_5)
        {
            localOnes_0 = 0U;
        }
        else
        {
            localOnes_0 = 1U;
        }
        uint localZeros_5 = localZeros_0 + localOnes_0;
        localOnes_0 = localOnes_5;
        localZeros_0 = localZeros_5;
    }
    uint p_12 = p0_1 + 6U;
    if(p_12 < count_4)
    {
        bool right_6 = ((bits_0 >> 6U) & 1U) != 0U;
        write_parity_0(toLanes_2, outputBase_1 + p_12, read_parity_0(!toLanes_2, outputBase_1 + _slang_select(right_6, leftCount_0 + onesBefore_0 + localOnes_0,zerosBefore_0 + localZeros_0)));
        if(right_6)
        {
            _S32 = 1U;
        }
        else
        {
            _S32 = 0U;
        }
        uint localOnes_6 = localOnes_0 + _S32;
        if(right_6)
        {
            localOnes_0 = 0U;
        }
        else
        {
            localOnes_0 = 1U;
        }
        uint localZeros_6 = localZeros_0 + localOnes_0;
        localOnes_0 = localOnes_6;
        localZeros_0 = localZeros_6;
    }
    uint p_13 = p0_1 + 7U;
    if(p_13 < count_4)
    {
        write_parity_0(toLanes_2, outputBase_1 + p_13, read_parity_0(!toLanes_2, outputBase_1 + _slang_select(((bits_0 >> 7U) & 1U) != 0U, leftCount_0 + onesBefore_0 + localOnes_0,zerosBefore_0 + localZeros_0)));
    }
    return;
}

static __device__ void decode_node_0(pivco_block_0 * blk_1, uint node_1, uint lane_2, uint _S33)
{
    uint _S34 = 0U;
    uint leaf_2 = (*&treeLeaf_0)[node_1];
    uint count_5 = (*&nodeCount_1)[node_1];
    uint outputBase_2 = (*&nodeOutput_0)[node_1];
    bool toLanes_3 = ((((*&treeLeaf_0)[node_1]) >> int(24)) & 1U) == 0U;
    bool _S35 = (((*&treeLeaf_0)[node_1]) & 65536U) != 0U;
    uint _S36 = __ballot_sync(_S33, _S35);
    if(_S35)
    {
        decode_leaf_0(blk_1, node_1, leaf_2, count_5, outputBase_2, toLanes_3, lane_2);
        return;
    }
    else
    {
        uint _S37 = __ballot_sync(_S33, true);
        _S34 = _S37;
    }
    uint _S38 = (*&nodeCount_1)[((*&treeLinks_0)[node_1]) & 65535U];
    uint bytes_0 = (count_5 + 8U - 1U) / 8U;
    uint _S39 = (bytes_0 + 32U - 1U) / 32U;
    uint chunk_0 = 0U;
    uint carry_0 = 0U;
    uint _S40;
    _S40 = _S34;
    for(;;)
    {
        uint _S41 = 0U;
        bool _S42 = chunk_0 < _S39;
        uint _S43 = __ballot_sync(_S40, _S42);
        if(_S42)
        {
            uint _S44 = __ballot_sync(_S40, true);
            _S41 = _S44;
        }
        else
        {
            break;
        }
        uint byteIndex_0 = chunk_0 * 32U + lane_2;
        uint p0_2 = byteIndex_0 * 8U;
        uint bits_1 = _slang_select(byteIndex_0 < bytes_0, ((load32_0((*&nodeOffset_0)[node_1] + (U32_min((byteIndex_0), (bytes_0 - 1U))))) & 255U) & (low_mask_0((U32_min((8U), (count_5 - (U32_min((p0_2), (count_5)))))))),0U);
        uint ones_0 = (U32_countbits((bits_1)));
        uint _S45 = WavePrefixSum_0(ones_0, _S41);
        uint onesBefore_1 = carry_0 + _S45;
        merge_byte_0(bits_1, p0_2, count_5, _S38, onesBefore_1, p0_2 - onesBefore_1, outputBase_2, toLanes_3);
        uint _S46 = WaveActiveSum_0(ones_0, _S41);
        uint carry_1 = carry_0 + _S46;
        uint _S47 = __ballot_sync(_S40, true);
        chunk_0 = chunk_0 + 1U;
        carry_0 = carry_1;
        _S40 = _S47;
    }
    return;
}

extern "C" __global__ void decode_symbols()
{
    uint _S48;
    uint _S49;
    uint _S50 = __ballot_sync(4294967295U, true);
    pivco_block_0 _S51 = slang_ldg_0((&(globalParams_0->pivcoBlocks_0)[blockIdx.x]));
    uint _S52 = threadIdx.x;
    uint n_0 = _S52;
    uint first_0 = _S50;
    for(;;)
    {
        _S48 = _S51.nodeCount_0;
        bool _S53 = n_0 < (_S51.nodeCount_0);
        uint _S54 = __ballot_sync(first_0, _S53);
        if(_S53)
        {
            uint _S55 = __ballot_sync(first_0, true);
        }
        else
        {
            uint _S56 = __ballot_sync(first_0, false);
            uint _S57 = __ballot_sync(first_0, false);
            uint _S58 = __ballot_sync(_S50, true);
            _S49 = _S58;
            break;
        }
        tree_node_0 _S59 = slang_ldg_1((&(globalParams_0->trees_0)[_S51.treeBase_0 + n_0]));
        node_bits_0 _S60 = slang_ldg_2((&(globalParams_0->nodes_0)[_S51.nodeBase_0 + n_0]));
        (*&treeLinks_0)[n_0] = _S59.links_0;
        (*&treeLeaf_0)[n_0] = _S59.leaf_0;
        (*&nodeOffset_0)[n_0] = _S60.offset_0;
        (*&nodeCount_1)[n_0] = _S60.count_0;
        (*&nodeOutput_0)[n_0] = _S60.output_0;
        uint _S61 = __ballot_sync(first_0, true);
        n_0 = n_0 + 128U;
        first_0 = _S61;
    }
    __syncthreads();
    uint _S62 = _S52 / 32U;
    uint _S63 = _S52 % 32U;
    int depth_0 = int(12);
    n_0 = _S49;
    for(;;)
    {
        uint _S64 = 0U;
        bool _S65 = depth_0 >= int(0);
        uint _S66 = __ballot_sync(n_0, _S65);
        if(_S65)
        {
            uint _S67 = __ballot_sync(n_0, true);
            _S64 = _S67;
        }
        else
        {
            break;
        }
        first_0 = 0U;
        uint _S68;
        _S68 = _S64;
        for(;;)
        {
            uint _S69 = 0U;
            bool _S70 = first_0 < _S48;
            uint _S71 = __ballot_sync(_S68, _S70);
            if(_S70)
            {
                uint _S72 = __ballot_sync(_S68, true);
                _S69 = _S72;
            }
            else
            {
                uint _S73 = __ballot_sync(_S68, false);
                uint _S74 = __ballot_sync(_S68, false);
                uint _S75 = __ballot_sync(_S64, true);
                break;
            }
            uint node_2 = first_0 + _S62;
            bool _S76 = node_2 < _S48;
            uint _S77 = __ballot_sync(_S69, _S76);
            uint _S78;
            bool _S79;
            if(_S76)
            {
                bool _S80 = int(((*&treeLeaf_0)[node_2]) >> int(24)) == depth_0;
                uint _S81 = __ballot_sync(_S69, true);
                _S79 = _S80;
                _S78 = _S81;
            }
            else
            {
                uint _S82 = __ballot_sync(_S69, true);
                _S79 = false;
                _S78 = _S82;
            }
            uint _S83 = __ballot_sync(_S78, _S79);
            if(_S79)
            {
                pivco_block_0 _S84 = _S51;
                decode_node_0(&_S84, node_2, _S63, _S83);
                uint _S85 = __ballot_sync(_S78, true);
            }
            else
            {
                uint _S86 = __ballot_sync(_S78, true);
            }
            uint _S87 = __ballot_sync(_S68, true);
            first_0 = first_0 + 4U;
            _S68 = _S87;
        }
        __syncthreads();
        uint _S88 = __ballot_sync(n_0, true);
        depth_0 = depth_0 - int(1);
        n_0 = _S88;
    }
    return;
}

static __device__ lane_block_0 slang_ldg_3(lane_block_0 * ptr_3)
{
    uint _S89 = __ldg(&ptr_3->payOff_0);
    uint _S90 = __ldg(&ptr_3->outBase_1);
    lane_block_0 _S91 = { _S89, _S90 };
    return _S91;
}

static __device__ uint load8_0(uint a_2)
{
    uint _S92 = (globalParams_0->payload_0).Load<uint >(uint(int(a_2 & 4294967292U)));
    return (_S92 >> ((a_2 & 3U) * 8U)) & 255U;
}

static __device__ void load128_0(uint a_3, FixedArray<uint, 4>  * w_0)
{
    uint base_0 = a_3 & 4294967292U;
    uint shift_1 = (a_3 & 3U) * 8U;
    ByteAddressBuffer _S93 = globalParams_0->payload_0;
    uint _S94 = (globalParams_0->payload_0).Load<uint >(base_0);
    uint _S95 = (_S93).Load<uint >(base_0 + 4U);
    uint _S96 = (_S93).Load<uint >(base_0 + 8U);
    uint _S97 = (_S93).Load<uint >(base_0 + 12U);
    uint _S98 = (globalParams_0->payload_0).Load<uint >(uint(int(base_0 + 16U)));
    if(shift_1 == 0U)
    {
        (*w_0)[int(0)] = _S94;
        (*w_0)[int(1)] = _S95;
        (*w_0)[int(2)] = _S96;
        (*w_0)[int(3)] = _S97;
        return;
    }
    uint _S99 = 32U - shift_1;
    (*w_0)[int(0)] = (_S94 >> shift_1) | (_S95 << _S99);
    (*w_0)[int(1)] = (_S95 >> shift_1) | (_S96 << _S99);
    (*w_0)[int(2)] = (_S96 >> shift_1) | (_S97 << _S99);
    (*w_0)[int(3)] = (_S97 >> shift_1) | (_S98 << _S99);
    return;
}

static __device__ uint body_word_0(FixedArray<uint, 8>  * row_0, uint c_0)
{
    return (((*row_0)[c_0 >> int(2)]) >> ((c_0 & 3U) * 8U)) & 255U;
}

static __device__ void pfor_lane_0(uint base_1, uint t_0, FixedArray<uint, 8>  * v_0, uint _S100)
{
    uint b_1 = load8_0(base_1);
    uint nexc_0 = load8_0(base_1 + 1U);
    FixedArray<uint, 8>  bitmap_0;
    bitmap_0[0U] = 0U;
    bitmap_0[1U] = 0U;
    bitmap_0[2U] = 0U;
    bitmap_0[3U] = 0U;
    bitmap_0[4U] = 0U;
    bitmap_0[5U] = 0U;
    bitmap_0[6U] = 0U;
    bitmap_0[7U] = 0U;
    uint _S101 = __ballot_sync(_S100, false);
    uint _S102 = __ballot_sync(_S100, false);
    uint _S103 = __ballot_sync(_S100, true);
    uint _S104 = base_1 + 2U;
    bool _S105 = nexc_0 != 0U;
    uint _S106 = __ballot_sync(_S103, _S105);
    uint body_0;
    uint eb_0;
    uint excStart_0;
    uint rank_1;
    uint off_0;
    if(_S105)
    {
        uint ebMode_0 = load8_0(_S104);
        uint eb_1 = ebMode_0 & 127U;
        uint posStart_0 = base_1 + 3U;
        bool _S107 = (ebMode_0 >> int(7)) == 0U;
        uint _S108 = __ballot_sync(_S106, _S107);
        if(_S107)
        {
            bool _S109 = t_0 < 8U;
            uint _S110 = __ballot_sync(_S108, _S109);
            if(_S109)
            {
                uint _S111 = load32_0(posStart_0 + t_0 * 4U);
                uint _S112 = __ballot_sync(_S108, true);
                body_0 = _S111;
                eb_0 = _S112;
            }
            else
            {
                uint _S113 = __ballot_sync(_S108, true);
                body_0 = 0U;
                eb_0 = _S113;
            }
            uint _S114 = WaveReadLaneAt_0(body_0, int(0), eb_0);
            bitmap_0[0U] = _S114;
            uint _S115 = WaveReadLaneAt_0(body_0, int(1), eb_0);
            bitmap_0[1U] = _S115;
            uint _S116 = WaveReadLaneAt_0(body_0, int(2), eb_0);
            bitmap_0[2U] = _S116;
            uint _S117 = WaveReadLaneAt_0(body_0, int(3), eb_0);
            bitmap_0[3U] = _S117;
            uint _S118 = WaveReadLaneAt_0(body_0, int(4), eb_0);
            bitmap_0[4U] = _S118;
            uint _S119 = WaveReadLaneAt_0(body_0, int(5), eb_0);
            bitmap_0[5U] = _S119;
            uint _S120 = WaveReadLaneAt_0(body_0, int(6), eb_0);
            bitmap_0[6U] = _S120;
            uint _S121 = WaveReadLaneAt_0(body_0, int(7), eb_0);
            bitmap_0[7U] = _S121;
            body_0 = posStart_0 + 32U;
        }
        else
        {
            uint _S122 = _S106 & (~_S108);
            uint _S123 = (nexc_0 + 32U - 1U) / 32U;
            body_0 = 0U;
            eb_0 = _S122;
            for(;;)
            {
                uint _S124 = 0U;
                bool _S125 = body_0 < _S123;
                uint _S126 = __ballot_sync(eb_0, _S125);
                if(_S125)
                {
                    uint _S127 = __ballot_sync(eb_0, true);
                    _S124 = _S127;
                }
                else
                {
                    break;
                }
                uint i_0 = body_0 * 32U + t_0;
                bool _S128 = i_0 < nexc_0;
                uint _S129 = __ballot_sync(_S124, _S128);
                if(_S128)
                {
                    uint _S130 = load8_0(posStart_0 + i_0);
                    uint _S131 = __ballot_sync(_S124, true);
                    excStart_0 = _S130;
                    rank_1 = _S131;
                }
                else
                {
                    uint _S132 = __ballot_sync(_S124, true);
                    excStart_0 = 65535U;
                    rank_1 = _S132;
                }
                uint _S133 = excStart_0 >> int(5);
                bool _S134 = _S133 == 0U;
                uint _S135 = __ballot_sync(rank_1, _S134);
                uint _S136;
                if(_S134)
                {
                    uint _S137 = 1U << (excStart_0 & 31U);
                    uint _S138 = __ballot_sync(rank_1, true);
                    off_0 = _S137;
                    _S136 = _S138;
                }
                else
                {
                    uint _S139 = __ballot_sync(rank_1, true);
                    off_0 = 0U;
                    _S136 = _S139;
                }
                uint _S140 = WaveActiveBitOr_0(off_0, _S136);
                bitmap_0[0U] = (bitmap_0[0U]) | _S140;
                bool _S141 = _S133 == 1U;
                uint _S142 = __ballot_sync(_S136, _S141);
                uint _S143;
                uint _S144;
                if(_S141)
                {
                    uint _S145 = 1U << (excStart_0 & 31U);
                    uint _S146 = __ballot_sync(_S136, true);
                    _S143 = _S145;
                    _S144 = _S146;
                }
                else
                {
                    uint _S147 = __ballot_sync(_S136, true);
                    _S143 = 0U;
                    _S144 = _S147;
                }
                uint _S148 = WaveActiveBitOr_0(_S143, _S144);
                bitmap_0[1U] = (bitmap_0[1U]) | _S148;
                bool _S149 = _S133 == 2U;
                uint _S150 = __ballot_sync(_S144, _S149);
                uint _S151;
                uint _S152;
                if(_S149)
                {
                    uint _S153 = 1U << (excStart_0 & 31U);
                    uint _S154 = __ballot_sync(_S144, true);
                    _S151 = _S153;
                    _S152 = _S154;
                }
                else
                {
                    uint _S155 = __ballot_sync(_S144, true);
                    _S151 = 0U;
                    _S152 = _S155;
                }
                uint _S156 = WaveActiveBitOr_0(_S151, _S152);
                bitmap_0[2U] = (bitmap_0[2U]) | _S156;
                bool _S157 = _S133 == 3U;
                uint _S158 = __ballot_sync(_S152, _S157);
                uint _S159;
                uint _S160;
                if(_S157)
                {
                    uint _S161 = 1U << (excStart_0 & 31U);
                    uint _S162 = __ballot_sync(_S152, true);
                    _S159 = _S161;
                    _S160 = _S162;
                }
                else
                {
                    uint _S163 = __ballot_sync(_S152, true);
                    _S159 = 0U;
                    _S160 = _S163;
                }
                uint _S164 = WaveActiveBitOr_0(_S159, _S160);
                bitmap_0[3U] = (bitmap_0[3U]) | _S164;
                bool _S165 = _S133 == 4U;
                uint _S166 = __ballot_sync(_S160, _S165);
                uint _S167;
                uint _S168;
                if(_S165)
                {
                    uint _S169 = 1U << (excStart_0 & 31U);
                    uint _S170 = __ballot_sync(_S160, true);
                    _S167 = _S169;
                    _S168 = _S170;
                }
                else
                {
                    uint _S171 = __ballot_sync(_S160, true);
                    _S167 = 0U;
                    _S168 = _S171;
                }
                uint _S172 = WaveActiveBitOr_0(_S167, _S168);
                bitmap_0[4U] = (bitmap_0[4U]) | _S172;
                bool _S173 = _S133 == 5U;
                uint _S174 = __ballot_sync(_S168, _S173);
                uint _S175;
                uint _S176;
                if(_S173)
                {
                    uint _S177 = 1U << (excStart_0 & 31U);
                    uint _S178 = __ballot_sync(_S168, true);
                    _S175 = _S177;
                    _S176 = _S178;
                }
                else
                {
                    uint _S179 = __ballot_sync(_S168, true);
                    _S175 = 0U;
                    _S176 = _S179;
                }
                uint _S180 = WaveActiveBitOr_0(_S175, _S176);
                bitmap_0[5U] = (bitmap_0[5U]) | _S180;
                bool _S181 = _S133 == 6U;
                uint _S182 = __ballot_sync(_S176, _S181);
                uint _S183;
                uint _S184;
                if(_S181)
                {
                    uint _S185 = 1U << (excStart_0 & 31U);
                    uint _S186 = __ballot_sync(_S176, true);
                    _S183 = _S185;
                    _S184 = _S186;
                }
                else
                {
                    uint _S187 = __ballot_sync(_S176, true);
                    _S183 = 0U;
                    _S184 = _S187;
                }
                uint _S188 = WaveActiveBitOr_0(_S183, _S184);
                bitmap_0[6U] = (bitmap_0[6U]) | _S188;
                bool _S189 = _S133 == 7U;
                uint _S190 = __ballot_sync(_S184, _S189);
                uint _S191;
                uint _S192;
                if(_S189)
                {
                    uint _S193 = 1U << (excStart_0 & 31U);
                    uint _S194 = __ballot_sync(_S184, true);
                    _S191 = _S193;
                    _S192 = _S194;
                }
                else
                {
                    uint _S195 = __ballot_sync(_S184, true);
                    _S191 = 0U;
                    _S192 = _S195;
                }
                uint _S196 = WaveActiveBitOr_0(_S191, _S192);
                bitmap_0[7U] = (bitmap_0[7U]) | _S196;
                uint _S197 = __ballot_sync(_S192, false);
                uint _S198 = __ballot_sync(_S192, false);
                uint _S199 = __ballot_sync(rank_1, true);
                uint _S200 = __ballot_sync(eb_0, true);
                body_0 = body_0 + 1U;
                eb_0 = _S200;
            }
            body_0 = posStart_0 + nexc_0;
        }
        uint _S201 = body_0;
        body_0 = body_0 + ((nexc_0 * eb_1 + 7U) >> int(3));
        eb_0 = eb_1;
        excStart_0 = _S201;
    }
    else
    {
        body_0 = _S104;
        eb_0 = 0U;
        excStart_0 = _S104;
    }
    uint i0_0 = t_0 * 8U;
    uint _S202 = t_0 >> int(2);
    uint _S203 = (t_0 & 3U) * 8U;
    uint _S204 = ((bitmap_0[_S202]) >> _S203) & 255U;
    if(0U < _S202)
    {
        rank_1 = (U32_countbits((bitmap_0[0U])));
    }
    else
    {
        rank_1 = 0U;
    }
    if(1U < _S202)
    {
        rank_1 = rank_1 + (U32_countbits((bitmap_0[1U])));
    }
    if(2U < _S202)
    {
        rank_1 = rank_1 + (U32_countbits((bitmap_0[2U])));
    }
    if(3U < _S202)
    {
        rank_1 = rank_1 + (U32_countbits((bitmap_0[3U])));
    }
    if(4U < _S202)
    {
        rank_1 = rank_1 + (U32_countbits((bitmap_0[4U])));
    }
    if(5U < _S202)
    {
        rank_1 = rank_1 + (U32_countbits((bitmap_0[5U])));
    }
    if(6U < _S202)
    {
        rank_1 = rank_1 + (U32_countbits((bitmap_0[6U])));
    }
    if(7U < _S202)
    {
        rank_1 = rank_1 + (U32_countbits((bitmap_0[7U])));
    }
    uint rank_2 = rank_1 + (U32_countbits(((bitmap_0[_S202]) & (low_mask_0(_S203)))));
    FixedArray<uint, 8>  row_1;
    row_1[0U] = 0U;
    row_1[1U] = 0U;
    row_1[2U] = 0U;
    row_1[3U] = 0U;
    row_1[4U] = 0U;
    row_1[5U] = 0U;
    row_1[6U] = 0U;
    row_1[7U] = 0U;
    if(b_1 != 0U)
    {
        uint bitpos_8 = i0_0 / 16U * b_1;
        uint off_1 = bitpos_8 % 8U;
        uint a_4 = body_0 + bitpos_8 / 8U * 16U + i0_0 % 16U;
        FixedArray<uint, 4>  w_1;
        load128_0(a_4, &w_1);
        row_1[int(0)] = w_1[int(0)];
        row_1[int(1)] = w_1[int(1)];
        row_1[int(2)] = w_1[int(2)];
        row_1[int(3)] = w_1[int(3)];
        if((off_1 + b_1) > 8U)
        {
            load128_0(a_4 + 16U, &w_1);
            row_1[int(4)] = w_1[int(0)];
            row_1[int(5)] = w_1[int(1)];
            row_1[int(6)] = w_1[int(2)];
            row_1[int(7)] = w_1[int(3)];
        }
        off_0 = off_1;
    }
    else
    {
        off_0 = 0U;
    }
    uint _S205 = low_mask_0(b_1);
    FixedArray<uint, 8>  _S206 = row_1;
    uint _S207 = body_word_0(&_S206, 0U);
    FixedArray<uint, 8>  _S208 = row_1;
    uint _S209 = body_word_0(&_S208, 16U);
    (*v_0)[0U] = ((_S207 | (_S209 << 8U)) >> off_0) & _S205;
    FixedArray<uint, 8>  _S210 = row_1;
    uint _S211 = body_word_0(&_S210, 1U);
    FixedArray<uint, 8>  _S212 = row_1;
    uint _S213 = body_word_0(&_S212, 17U);
    (*v_0)[1U] = ((_S211 | (_S213 << 8U)) >> off_0) & _S205;
    FixedArray<uint, 8>  _S214 = row_1;
    uint _S215 = body_word_0(&_S214, 2U);
    FixedArray<uint, 8>  _S216 = row_1;
    uint _S217 = body_word_0(&_S216, 18U);
    (*v_0)[2U] = ((_S215 | (_S217 << 8U)) >> off_0) & _S205;
    FixedArray<uint, 8>  _S218 = row_1;
    uint _S219 = body_word_0(&_S218, 3U);
    FixedArray<uint, 8>  _S220 = row_1;
    uint _S221 = body_word_0(&_S220, 19U);
    (*v_0)[3U] = ((_S219 | (_S221 << 8U)) >> off_0) & _S205;
    FixedArray<uint, 8>  _S222 = row_1;
    uint _S223 = body_word_0(&_S222, 4U);
    FixedArray<uint, 8>  _S224 = row_1;
    uint _S225 = body_word_0(&_S224, 20U);
    (*v_0)[4U] = ((_S223 | (_S225 << 8U)) >> off_0) & _S205;
    FixedArray<uint, 8>  _S226 = row_1;
    uint _S227 = body_word_0(&_S226, 5U);
    FixedArray<uint, 8>  _S228 = row_1;
    uint _S229 = body_word_0(&_S228, 21U);
    (*v_0)[5U] = ((_S227 | (_S229 << 8U)) >> off_0) & _S205;
    FixedArray<uint, 8>  _S230 = row_1;
    uint _S231 = body_word_0(&_S230, 6U);
    FixedArray<uint, 8>  _S232 = row_1;
    uint _S233 = body_word_0(&_S232, 22U);
    (*v_0)[6U] = ((_S231 | (_S233 << 8U)) >> off_0) & _S205;
    FixedArray<uint, 8>  _S234 = row_1;
    uint _S235 = body_word_0(&_S234, 7U);
    FixedArray<uint, 8>  _S236 = row_1;
    uint _S237 = body_word_0(&_S236, 23U);
    (*v_0)[7U] = ((_S235 | (_S237 << 8U)) >> off_0) & _S205;
    if(((_S204 >> 0U) & 1U) != 0U)
    {
        uint bitpos_9 = (rank_2 + (U32_countbits((_S204 & (low_mask_0(0U)))))) * eb_0;
        (*v_0)[0U] = ((*v_0)[0U]) | ((((load32_0(excStart_0 + (bitpos_9 >> int(3)))) >> (bitpos_9 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S204 >> 1U) & 1U) != 0U)
    {
        uint bitpos_10 = (rank_2 + (U32_countbits((_S204 & (low_mask_0(1U)))))) * eb_0;
        (*v_0)[1U] = ((*v_0)[1U]) | ((((load32_0(excStart_0 + (bitpos_10 >> int(3)))) >> (bitpos_10 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S204 >> 2U) & 1U) != 0U)
    {
        uint bitpos_11 = (rank_2 + (U32_countbits((_S204 & (low_mask_0(2U)))))) * eb_0;
        (*v_0)[2U] = ((*v_0)[2U]) | ((((load32_0(excStart_0 + (bitpos_11 >> int(3)))) >> (bitpos_11 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S204 >> 3U) & 1U) != 0U)
    {
        uint bitpos_12 = (rank_2 + (U32_countbits((_S204 & (low_mask_0(3U)))))) * eb_0;
        (*v_0)[3U] = ((*v_0)[3U]) | ((((load32_0(excStart_0 + (bitpos_12 >> int(3)))) >> (bitpos_12 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S204 >> 4U) & 1U) != 0U)
    {
        uint bitpos_13 = (rank_2 + (U32_countbits((_S204 & (low_mask_0(4U)))))) * eb_0;
        (*v_0)[4U] = ((*v_0)[4U]) | ((((load32_0(excStart_0 + (bitpos_13 >> int(3)))) >> (bitpos_13 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S204 >> 5U) & 1U) != 0U)
    {
        uint bitpos_14 = (rank_2 + (U32_countbits((_S204 & (low_mask_0(5U)))))) * eb_0;
        (*v_0)[5U] = ((*v_0)[5U]) | ((((load32_0(excStart_0 + (bitpos_14 >> int(3)))) >> (bitpos_14 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S204 >> 6U) & 1U) != 0U)
    {
        uint bitpos_15 = (rank_2 + (U32_countbits((_S204 & (low_mask_0(6U)))))) * eb_0;
        (*v_0)[6U] = ((*v_0)[6U]) | ((((load32_0(excStart_0 + (bitpos_15 >> int(3)))) >> (bitpos_15 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    if(((_S204 >> 7U) & 1U) != 0U)
    {
        uint bitpos_16 = (rank_2 + (U32_countbits((_S204 & (low_mask_0(7U)))))) * eb_0;
        (*v_0)[7U] = ((*v_0)[7U]) | ((((load32_0(excStart_0 + (bitpos_16 >> int(3)))) >> (bitpos_16 & 7U)) & (low_mask_0(eb_0))) << b_1);
    }
    return;
}

extern "C" __global__ void unpack_lane_blocks()
{
    uint _S238 = __ballot_sync(4294967295U, true);
    uint _S239 = threadIdx.x;
    uint t_1 = _S239 % 32U;
    lane_block_0 _S240 = slang_ldg_3((&(globalParams_0->laneBlocks_0)[blockIdx.x * 4U + _S239 / 32U]));
    FixedArray<uint, 8>  v_1;
    pfor_lane_0(_S240.payOff_0, t_1, &v_1, _S238);
    uint _S241 = _S240.outBase_1 + t_1 * 8U;
    uint _S242 = (((v_1[int(4)]) | ((v_1[int(5)]) << int(8))) | ((v_1[int(6)]) << int(16))) | ((v_1[int(7)]) << int(24));
    RWByteAddressBuffer _S243 = globalParams_0->lanes_0;
    globalParams_0->lanes_0.Store(_S241,(((v_1[int(0)]) | ((v_1[int(1)]) << int(8))) | ((v_1[int(2)]) << int(16))) | ((v_1[int(3)]) << int(24)));
    _S243.Store(_S241 + 4U,_S242);
    return;
}

static __device__ join_task_0 slang_ldg_4(join_task_0 * ptr_4)
{
    uint _S244 = __ldg(&ptr_4->laneBase_0);
    uint _S245 = __ldg(&ptr_4->laneStride_0);
    uint _S246 = __ldg(&ptr_4->count_1);
    uint _S247 = __ldg(&ptr_4->outBase_2);
    uint _S248 = __ldg(&ptr_4->start_0);
    uint _S249 = __ldg(&ptr_4->transform_0);
    join_task_0 _S250 = { _S244, _S245, _S246, _S247, _S248, _S249 };
    return _S250;
}

static __device__ uint unzigzag_0(uint v_2)
{
    return ((v_2 >> int(1)) ^ (0U - (v_2 & 1U))) & (low_mask_0(32U));
}

static __device__ bool aligned_run_0(uint elt_0)
{
    return ((elt_0 * 4U) & 31U) == 0U;
}

static __device__ void store_run_0(uint elt_1, FixedArray<uint, 8>  * v_3)
{
    uint _S251 = elt_1 * 4U;
    uint _S252 = (*v_3)[int(1)];
    uint _S253 = (*v_3)[int(2)];
    uint _S254 = (*v_3)[int(3)];
    RWByteAddressBuffer _S255 = globalParams_0->outputBytes_0;
    globalParams_0->outputBytes_0.Store(_S251,(*v_3)[int(0)]);
    _S255.Store(_S251 + 4U,_S252);
    _S255.Store(_S251 + 8U,_S253);
    _S255.Store(_S251 + 12U,_S254);
    uint _S256 = _S251 + 16U;
    uint _S257 = (*v_3)[int(5)];
    uint _S258 = (*v_3)[int(6)];
    uint _S259 = (*v_3)[int(7)];
    RWByteAddressBuffer _S260 = globalParams_0->outputBytes_0;
    globalParams_0->outputBytes_0.Store(_S256,(*v_3)[int(4)]);
    _S260.Store(_S256 + 4U,_S257);
    _S260.Store(_S256 + 8U,_S258);
    _S260.Store(_S256 + 12U,_S259);
    return;
}

extern "C" __global__ void join_lanes()
{
    join_task_0 _S261 = slang_ldg_4((&(globalParams_0->joins_0)[blockIdx.x]));
    uint i0_1 = _S261.start_0 + threadIdx.x * 8U;
    if(i0_1 >= (_S261.count_1))
    {
        return;
    }
    FixedArray<uint, 8>  v_4;
    v_4[0U] = 0U;
    v_4[1U] = 0U;
    v_4[2U] = 0U;
    v_4[3U] = 0U;
    v_4[4U] = 0U;
    v_4[5U] = 0U;
    v_4[6U] = 0U;
    v_4[7U] = 0U;
    uint _S262 = _S261.laneBase_0 + i0_1;
    RWByteAddressBuffer _S263 = globalParams_0->lanes_0;
    uint _S264 = (globalParams_0->lanes_0).Load<uint >(_S262);
    uint _S265 = (_S263).Load<uint >(_S262 + 4U);
    v_4[0U] = (v_4[0U]) | (((_S264 >> 0U) & 255U) << 0U);
    v_4[4U] = (v_4[4U]) | (((_S265 >> 0U) & 255U) << 0U);
    v_4[1U] = (v_4[1U]) | (((_S264 >> 8U) & 255U) << 0U);
    v_4[5U] = (v_4[5U]) | (((_S265 >> 8U) & 255U) << 0U);
    v_4[2U] = (v_4[2U]) | (((_S264 >> 16U) & 255U) << 0U);
    v_4[6U] = (v_4[6U]) | (((_S265 >> 16U) & 255U) << 0U);
    v_4[3U] = (v_4[3U]) | (((_S264 >> 24U) & 255U) << 0U);
    v_4[7U] = (v_4[7U]) | (((_S265 >> 24U) & 255U) << 0U);
    uint _S266 = _S261.laneBase_0 + _S261.laneStride_0 + i0_1;
    RWByteAddressBuffer _S267 = globalParams_0->lanes_0;
    uint _S268 = (globalParams_0->lanes_0).Load<uint >(_S266);
    uint _S269 = (_S267).Load<uint >(_S266 + 4U);
    v_4[0U] = (v_4[0U]) | (((_S268 >> 0U) & 255U) << 8U);
    v_4[4U] = (v_4[4U]) | (((_S269 >> 0U) & 255U) << 8U);
    v_4[1U] = (v_4[1U]) | (((_S268 >> 8U) & 255U) << 8U);
    v_4[5U] = (v_4[5U]) | (((_S269 >> 8U) & 255U) << 8U);
    v_4[2U] = (v_4[2U]) | (((_S268 >> 16U) & 255U) << 8U);
    v_4[6U] = (v_4[6U]) | (((_S269 >> 16U) & 255U) << 8U);
    v_4[3U] = (v_4[3U]) | (((_S268 >> 24U) & 255U) << 8U);
    v_4[7U] = (v_4[7U]) | (((_S269 >> 24U) & 255U) << 8U);
    uint _S270 = _S261.laneBase_0 + 2U * _S261.laneStride_0 + i0_1;
    RWByteAddressBuffer _S271 = globalParams_0->lanes_0;
    uint _S272 = (globalParams_0->lanes_0).Load<uint >(_S270);
    uint _S273 = (_S271).Load<uint >(_S270 + 4U);
    v_4[0U] = (v_4[0U]) | (((_S272 >> 0U) & 255U) << 16U);
    v_4[4U] = (v_4[4U]) | (((_S273 >> 0U) & 255U) << 16U);
    v_4[1U] = (v_4[1U]) | (((_S272 >> 8U) & 255U) << 16U);
    v_4[5U] = (v_4[5U]) | (((_S273 >> 8U) & 255U) << 16U);
    v_4[2U] = (v_4[2U]) | (((_S272 >> 16U) & 255U) << 16U);
    v_4[6U] = (v_4[6U]) | (((_S273 >> 16U) & 255U) << 16U);
    v_4[3U] = (v_4[3U]) | (((_S272 >> 24U) & 255U) << 16U);
    v_4[7U] = (v_4[7U]) | (((_S273 >> 24U) & 255U) << 16U);
    uint _S274 = _S261.laneBase_0 + 3U * _S261.laneStride_0 + i0_1;
    RWByteAddressBuffer _S275 = globalParams_0->lanes_0;
    uint _S276 = (globalParams_0->lanes_0).Load<uint >(_S274);
    uint _S277 = (_S275).Load<uint >(_S274 + 4U);
    v_4[0U] = (v_4[0U]) | (((_S276 >> 0U) & 255U) << 24U);
    v_4[4U] = (v_4[4U]) | (((_S277 >> 0U) & 255U) << 24U);
    v_4[1U] = (v_4[1U]) | (((_S276 >> 8U) & 255U) << 24U);
    v_4[5U] = (v_4[5U]) | (((_S277 >> 8U) & 255U) << 24U);
    v_4[2U] = (v_4[2U]) | (((_S276 >> 16U) & 255U) << 24U);
    v_4[6U] = (v_4[6U]) | (((_S277 >> 16U) & 255U) << 24U);
    v_4[3U] = (v_4[3U]) | (((_S276 >> 24U) & 255U) << 24U);
    v_4[7U] = (v_4[7U]) | (((_S277 >> 24U) & 255U) << 24U);
    if((_S261.transform_0) != 0U)
    {
        v_4[0U] = unzigzag_0(v_4[0U]);
        v_4[1U] = unzigzag_0(v_4[1U]);
        v_4[2U] = unzigzag_0(v_4[2U]);
        v_4[3U] = unzigzag_0(v_4[3U]);
        v_4[4U] = unzigzag_0(v_4[4U]);
        v_4[5U] = unzigzag_0(v_4[5U]);
        v_4[6U] = unzigzag_0(v_4[6U]);
        v_4[7U] = unzigzag_0(v_4[7U]);
    }
    uint elt_2 = _S261.outBase_2 + i0_1;
    bool _S278;
    if((i0_1 + 8U) <= (_S261.count_1))
    {
        _S278 = aligned_run_0(elt_2);
    }
    else
    {
        _S278 = false;
    }
    if(_S278)
    {
        FixedArray<uint, 8>  _S279 = v_4;
        store_run_0(elt_2, &_S279);
    }
    else
    {
        if(i0_1 < (_S261.count_1))
        {
            *(&(globalParams_0->output_1)[elt_2]) = v_4[0U];
        }
        if((i0_1 + 1U) < (_S261.count_1))
        {
            *(&(globalParams_0->output_1)[elt_2 + 1U]) = v_4[1U];
        }
        if((i0_1 + 2U) < (_S261.count_1))
        {
            *(&(globalParams_0->output_1)[elt_2 + 2U]) = v_4[2U];
        }
        if((i0_1 + 3U) < (_S261.count_1))
        {
            *(&(globalParams_0->output_1)[elt_2 + 3U]) = v_4[3U];
        }
        if((i0_1 + 4U) < (_S261.count_1))
        {
            *(&(globalParams_0->output_1)[elt_2 + 4U]) = v_4[4U];
        }
        if((i0_1 + 5U) < (_S261.count_1))
        {
            *(&(globalParams_0->output_1)[elt_2 + 5U]) = v_4[5U];
        }
        if((i0_1 + 6U) < (_S261.count_1))
        {
            *(&(globalParams_0->output_1)[elt_2 + 6U]) = v_4[6U];
        }
        if((i0_1 + 7U) < (_S261.count_1))
        {
            *(&(globalParams_0->output_1)[elt_2 + 7U]) = v_4[7U];
        }
    }
    return;
}

static __device__ plane_task_0 slang_ldg_5(plane_task_0 * ptr_5)
{
    uint _S280 = __ldg(&ptr_5->outBase_3);
    uint _S281 = __ldg(&ptr_5->width_0);
    uint _S282 = __ldg(&ptr_5->rows_0);
    plane_task_0 _S283 = { _S280, _S281, _S282 };
    return _S283;
}

static __device__ void load_run_0(uint elt_3, FixedArray<uint, 8>  * v_5)
{
    uint _S284 = elt_3 * 4U;
    RWByteAddressBuffer _S285 = globalParams_0->outputBytes_0;
    uint _S286 = (globalParams_0->outputBytes_0).Load<uint >(_S284);
    uint _S287 = (_S285).Load<uint >(_S284 + 4U);
    uint _S288 = (_S285).Load<uint >(_S284 + 8U);
    uint _S289 = (_S285).Load<uint >(_S284 + 12U);
    uint _S290 = _S284 + 16U;
    RWByteAddressBuffer _S291 = globalParams_0->outputBytes_0;
    uint _S292 = (globalParams_0->outputBytes_0).Load<uint >(_S290);
    uint _S293 = (_S291).Load<uint >(_S290 + 4U);
    uint _S294 = (_S291).Load<uint >(_S290 + 8U);
    uint _S295 = (_S291).Load<uint >(_S290 + 12U);
    (*v_5)[int(0)] = _S286;
    (*v_5)[int(1)] = _S287;
    (*v_5)[int(2)] = _S288;
    (*v_5)[int(3)] = _S289;
    (*v_5)[int(4)] = _S292;
    (*v_5)[int(5)] = _S293;
    (*v_5)[int(6)] = _S294;
    (*v_5)[int(7)] = _S295;
    return;
}

static __device__ void load_row_0(uint o0_0, uint x0_0, uint width_1, FixedArray<uint, 8>  * r_0)
{
    bool _S296;
    if((x0_0 + 8U) <= width_1)
    {
        _S296 = aligned_run_0(o0_0 + x0_0);
    }
    else
    {
        _S296 = false;
    }
    if(_S296)
    {
        load_run_0(o0_0 + x0_0, r_0);
    }
    else
    {
        uint _S297;
        if(x0_0 < width_1)
        {
            _S297 = *(&(globalParams_0->output_1)[o0_0 + x0_0]);
        }
        else
        {
            _S297 = 0U;
        }
        (*r_0)[0U] = _S297;
        if((x0_0 + 1U) < width_1)
        {
            _S297 = *(&(globalParams_0->output_1)[o0_0 + x0_0 + 1U]);
        }
        else
        {
            _S297 = 0U;
        }
        (*r_0)[1U] = _S297;
        if((x0_0 + 2U) < width_1)
        {
            _S297 = *(&(globalParams_0->output_1)[o0_0 + x0_0 + 2U]);
        }
        else
        {
            _S297 = 0U;
        }
        (*r_0)[2U] = _S297;
        if((x0_0 + 3U) < width_1)
        {
            _S297 = *(&(globalParams_0->output_1)[o0_0 + x0_0 + 3U]);
        }
        else
        {
            _S297 = 0U;
        }
        (*r_0)[3U] = _S297;
        if((x0_0 + 4U) < width_1)
        {
            _S297 = *(&(globalParams_0->output_1)[o0_0 + x0_0 + 4U]);
        }
        else
        {
            _S297 = 0U;
        }
        (*r_0)[4U] = _S297;
        if((x0_0 + 5U) < width_1)
        {
            _S297 = *(&(globalParams_0->output_1)[o0_0 + x0_0 + 5U]);
        }
        else
        {
            _S297 = 0U;
        }
        (*r_0)[5U] = _S297;
        if((x0_0 + 6U) < width_1)
        {
            _S297 = *(&(globalParams_0->output_1)[o0_0 + x0_0 + 6U]);
        }
        else
        {
            _S297 = 0U;
        }
        (*r_0)[6U] = _S297;
        if((x0_0 + 7U) < width_1)
        {
            _S297 = *(&(globalParams_0->output_1)[o0_0 + x0_0 + 7U]);
        }
        else
        {
            _S297 = 0U;
        }
        (*r_0)[7U] = _S297;
    }
    return;
}

static __device__ void store_row_0(uint o0_1, uint x0_1, uint width_2, FixedArray<uint, 8>  * r_1)
{
    bool _S298;
    if((x0_1 + 8U) <= width_2)
    {
        _S298 = aligned_run_0(o0_1 + x0_1);
    }
    else
    {
        _S298 = false;
    }
    if(_S298)
    {
        store_run_0(o0_1 + x0_1, r_1);
    }
    else
    {
        if(x0_1 < width_2)
        {
            *(&(globalParams_0->output_1)[o0_1 + x0_1]) = (*r_1)[0U];
        }
        if((x0_1 + 1U) < width_2)
        {
            *(&(globalParams_0->output_1)[o0_1 + x0_1 + 1U]) = (*r_1)[1U];
        }
        if((x0_1 + 2U) < width_2)
        {
            *(&(globalParams_0->output_1)[o0_1 + x0_1 + 2U]) = (*r_1)[2U];
        }
        if((x0_1 + 3U) < width_2)
        {
            *(&(globalParams_0->output_1)[o0_1 + x0_1 + 3U]) = (*r_1)[3U];
        }
        if((x0_1 + 4U) < width_2)
        {
            *(&(globalParams_0->output_1)[o0_1 + x0_1 + 4U]) = (*r_1)[4U];
        }
        if((x0_1 + 5U) < width_2)
        {
            *(&(globalParams_0->output_1)[o0_1 + x0_1 + 5U]) = (*r_1)[5U];
        }
        if((x0_1 + 6U) < width_2)
        {
            *(&(globalParams_0->output_1)[o0_1 + x0_1 + 6U]) = (*r_1)[6U];
        }
        if((x0_1 + 7U) < width_2)
        {
            *(&(globalParams_0->output_1)[o0_1 + x0_1 + 7U]) = (*r_1)[7U];
        }
    }
    return;
}

extern "C" __global__ void scan_planes()
{
    uint _S299 = __ballot_sync(4294967295U, true);
    uint _S300 = threadIdx.x;
    uint t_2 = _S300 % 32U;
    plane_task_0 _S301 = slang_ldg_5((&(globalParams_0->planes_0)[blockIdx.x * 4U + _S300 / 32U]));
    bool _S302 = (_S301.width_0) > 256U;
    uint _S303 = __ballot_sync(_S299, _S302);
    bool _S304;
    uint y_0;
    if(_S302)
    {
        uint _S305 = __ballot_sync(_S299, true);
        _S304 = true;
        y_0 = _S305;
    }
    else
    {
        bool _S306 = (_S301.rows_0) == 0U;
        uint _S307 = __ballot_sync(_S299, true);
        _S304 = _S306;
        y_0 = _S307;
    }
    uint _S308 = 0U;
    uint _S309 = __ballot_sync(y_0, _S304);
    if(_S304)
    {
        return;
    }
    else
    {
        uint _S310 = __ballot_sync(y_0, true);
        _S308 = _S310;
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
    uint _S311 = __ballot_sync(_S308, false);
    uint _S312 = __ballot_sync(_S308, false);
    uint _S313 = __ballot_sync(_S308, true);
    load_row_0(_S301.outBase_3, x0_2, _S301.width_0, &next_0);
    y_0 = 0U;
    uint _S314 = _S313;
    for(;;)
    {
        uint _S315 = 0U;
        bool _S316 = y_0 < (_S301.rows_0);
        uint _S317 = __ballot_sync(_S314, _S316);
        if(_S316)
        {
            uint _S318 = __ballot_sync(_S314, true);
            _S315 = _S318;
        }
        else
        {
            break;
        }
        uint o0_2 = _S301.outBase_3 + y_0 * _S301.width_0;
        FixedArray<uint, 8>  r_2;
        r_2[0U] = next_0[0U];
        r_2[1U] = next_0[1U];
        r_2[2U] = next_0[2U];
        r_2[3U] = next_0[3U];
        r_2[4U] = next_0[4U];
        r_2[5U] = next_0[5U];
        r_2[6U] = next_0[6U];
        r_2[7U] = next_0[7U];
        uint _S319 = __ballot_sync(_S315, false);
        uint _S320 = __ballot_sync(_S315, false);
        uint _S321 = __ballot_sync(_S315, true);
        uint _S322 = y_0 + 1U;
        bool _S323 = _S322 < (_S301.rows_0);
        uint _S324 = __ballot_sync(_S321, _S323);
        uint _S325;
        if(_S323)
        {
            load_row_0(o0_2 + _S301.width_0, x0_2, _S301.width_0, &next_0);
            uint _S326 = __ballot_sync(_S321, true);
            _S325 = _S326;
        }
        else
        {
            uint _S327 = __ballot_sync(_S321, true);
            _S325 = _S327;
        }
        uint local_0 = r_2[0U] + r_2[1U];
        r_2[1U] = local_0;
        uint local_1 = local_0 + r_2[2U];
        r_2[2U] = local_1;
        uint local_2 = local_1 + r_2[3U];
        r_2[3U] = local_2;
        uint local_3 = local_2 + r_2[4U];
        r_2[4U] = local_3;
        uint local_4 = local_3 + r_2[5U];
        r_2[5U] = local_4;
        uint local_5 = local_4 + r_2[6U];
        r_2[6U] = local_5;
        uint local_6 = local_5 + r_2[7U];
        r_2[7U] = local_6;
        uint _S328 = __ballot_sync(_S325, false);
        uint _S329 = __ballot_sync(_S325, false);
        uint _S330 = __ballot_sync(_S325, true);
        uint _S331 = WavePrefixSum_0(local_6, _S330);
        uint _S332 = column_0[0U] + (r_2[0U] + _S331);
        column_0[0U] = _S332;
        r_2[0U] = _S332;
        uint _S333 = column_0[1U] + (r_2[1U] + _S331);
        column_0[1U] = _S333;
        r_2[1U] = _S333;
        uint _S334 = column_0[2U] + (r_2[2U] + _S331);
        column_0[2U] = _S334;
        r_2[2U] = _S334;
        uint _S335 = column_0[3U] + (r_2[3U] + _S331);
        column_0[3U] = _S335;
        r_2[3U] = _S335;
        uint _S336 = column_0[4U] + (r_2[4U] + _S331);
        column_0[4U] = _S336;
        r_2[4U] = _S336;
        uint _S337 = column_0[5U] + (r_2[5U] + _S331);
        column_0[5U] = _S337;
        r_2[5U] = _S337;
        uint _S338 = column_0[6U] + (r_2[6U] + _S331);
        column_0[6U] = _S338;
        r_2[6U] = _S338;
        uint _S339 = column_0[7U] + (r_2[7U] + _S331);
        column_0[7U] = _S339;
        r_2[7U] = _S339;
        uint _S340 = __ballot_sync(_S330, false);
        uint _S341 = __ballot_sync(_S330, false);
        uint _S342 = __ballot_sync(_S330, true);
        FixedArray<uint, 8>  _S343 = r_2;
        store_row_0(o0_2, x0_2, _S301.width_0, &_S343);
        uint _S344 = __ballot_sync(_S314, true);
        y_0 = _S322;
        _S314 = _S344;
    }
    return;
}

extern "C" __global__ void scan_rows()
{
    uint _S345 = __ballot_sync(4294967295U, true);
    uint _S346 = threadIdx.x;
    uint _S347 = _S346 % 32U;
    plane_task_0 _S348 = slang_ldg_5((&(globalParams_0->planes_0)[blockIdx.x]));
    uint y_1 = blockIdx.y * 4U + _S346 / 32U;
    bool _S349 = (_S348.width_0) <= 256U;
    uint _S350 = __ballot_sync(_S345, _S349);
    bool _S351;
    uint segment_0;
    if(_S349)
    {
        uint _S352 = __ballot_sync(_S345, true);
        _S351 = true;
        segment_0 = _S352;
    }
    else
    {
        bool _S353 = y_1 >= (_S348.rows_0);
        uint _S354 = __ballot_sync(_S345, true);
        _S351 = _S353;
        segment_0 = _S354;
    }
    uint _S355 = 0U;
    uint _S356 = __ballot_sync(segment_0, _S351);
    if(_S351)
    {
        return;
    }
    else
    {
        uint _S357 = __ballot_sync(segment_0, true);
        _S355 = _S357;
    }
    uint _S358 = _S348.outBase_3 + y_1 * _S348.width_0;
    uint _S359 = (_S348.width_0 + 256U - 1U) / 256U;
    segment_0 = 0U;
    uint _S360;
    _S360 = _S355;
    uint rowCarry_0 = 0U;
    for(;;)
    {
        uint _S361 = 0U;
        bool _S362 = segment_0 < _S359;
        uint _S363 = __ballot_sync(_S360, _S362);
        if(_S362)
        {
            uint _S364 = __ballot_sync(_S360, true);
            _S361 = _S364;
        }
        else
        {
            break;
        }
        uint xs_0 = segment_0 * 256U + _S347 * 8U;
        FixedArray<uint, 8>  r_3;
        load_row_0(_S358, xs_0, _S348.width_0, &r_3);
        uint local_7 = r_3[0U] + r_3[1U];
        r_3[1U] = local_7;
        uint local_8 = local_7 + r_3[2U];
        r_3[2U] = local_8;
        uint local_9 = local_8 + r_3[3U];
        r_3[3U] = local_9;
        uint local_10 = local_9 + r_3[4U];
        r_3[4U] = local_10;
        uint local_11 = local_10 + r_3[5U];
        r_3[5U] = local_11;
        uint local_12 = local_11 + r_3[6U];
        r_3[6U] = local_12;
        uint local_13 = local_12 + r_3[7U];
        r_3[7U] = local_13;
        uint _S365 = __ballot_sync(_S361, false);
        uint _S366 = __ballot_sync(_S361, false);
        uint _S367 = __ballot_sync(_S361, true);
        uint _S368 = WavePrefixSum_0(local_13, _S367);
        uint _S369 = _S368 + rowCarry_0;
        uint _S370 = WaveActiveSum_0(local_13, _S367);
        uint rowCarry_1 = rowCarry_0 + _S370;
        r_3[0U] = r_3[0U] + _S369;
        r_3[1U] = r_3[1U] + _S369;
        r_3[2U] = r_3[2U] + _S369;
        r_3[3U] = r_3[3U] + _S369;
        r_3[4U] = r_3[4U] + _S369;
        r_3[5U] = r_3[5U] + _S369;
        r_3[6U] = r_3[6U] + _S369;
        r_3[7U] = r_3[7U] + _S369;
        uint _S371 = __ballot_sync(_S367, false);
        uint _S372 = __ballot_sync(_S367, false);
        uint _S373 = __ballot_sync(_S367, true);
        FixedArray<uint, 8>  _S374 = r_3;
        store_row_0(_S358, xs_0, _S348.width_0, &_S374);
        uint _S375 = __ballot_sync(_S360, true);
        segment_0 = segment_0 + 1U;
        _S360 = _S375;
        rowCarry_0 = rowCarry_1;
    }
    return;
}

extern "C" __global__ void scan_columns()
{
    plane_task_0 _S376 = slang_ldg_5((&(globalParams_0->planes_0)[blockIdx.x]));
    uint x_0 = blockIdx.y * 128U + threadIdx.x;
    bool _S377;
    if((_S376.width_0) <= 256U)
    {
        _S377 = true;
    }
    else
    {
        _S377 = x_0 >= (_S376.width_0);
    }
    if(_S377)
    {
        return;
    }
    uint y_2 = 0U;
    uint carry_2 = 0U;
    for(;;)
    {
        if(y_2 < (_S376.rows_0))
        {
        }
        else
        {
            break;
        }
        uint o_0 = _S376.outBase_3 + y_2 * _S376.width_0 + x_0;
        uint carry_3 = carry_2 + *(&(globalParams_0->output_1)[o_0]);
        *(&(globalParams_0->output_1)[o_0]) = carry_3;
        y_2 = y_2 + 1U;
        carry_2 = carry_3;
    }
    return;
}

static __device__ raw_copy_0 slang_ldg_6(raw_copy_0 * ptr_6)
{
    uint _S378 = __ldg(&ptr_6->source_0);
    uint _S379 = __ldg(&ptr_6->destination_0);
    uint _S380 = __ldg(&ptr_6->count_2);
    raw_copy_0 _S381 = { _S378, _S379, _S380 };
    return _S381;
}

extern "C" __global__ void copy_raw()
{
    raw_copy_0 _S382 = slang_ldg_6((&(globalParams_0->rawCopies_0)[blockIdx.x]));
    uint i_1 = threadIdx.x;
    for(;;)
    {
        if(i_1 < (_S382.count_2))
        {
        }
        else
        {
            break;
        }
        uint * _S383 = (&(globalParams_0->output_1)[_S382.destination_0 + i_1]);
        uint _S384 = __ldg((&(globalParams_0->rawValues_0)[_S382.source_0 + i_1]));
        *_S383 = _S384;
        i_1 = i_1 + 128U;
    }
    return;
}

