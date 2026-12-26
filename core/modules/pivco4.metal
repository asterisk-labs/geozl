#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
uint firstbitlow_0(uint value_0)
{
    uint _S1;
    if(value_0 == 0U)
    {
        _S1 = 4294967295U;
    }
    else
    {
        uint _S2 = ctz(value_0);
        _S1 = _S2;
    }
    return _S1;
}

struct pivco_block_0
{
    uint nodeBase_0;
    uint treeBase_0;
    uint symbolBase_0;
    uint outBase_0;
    uint length_0;
    uint nodeCount_0;
};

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

struct KernelContext_0
{
    pivco_block_0 device* pivcoBlocks_0;
    tree_node_0 device* trees_0;
    node_bits_0 device* nodes_0;
    uint32_t device* symbols_0;
    uint32_t device* payload_0;
    uint32_t device* scratch_0;
    uint32_t device* lanes_0;
    lane_block_0 device* laneBlocks_0;
    join_task_0 device* joins_0;
    uint32_t device* outputBytes_0;
    uint device* output_1;
    plane_task_0 device* planes_0;
    raw_copy_0 device* rawCopies_0;
    uint device* rawValues_0;
    array<uint, int(13)> threadgroup* levelFirst_0;
    array<uint, int(13)> threadgroup* levelEnd_0;
    array<uint, int(511)> threadgroup* treeLinks_0;
    array<uint, int(511)> threadgroup* treeLeaf_0;
    array<uint, int(511)> threadgroup* nodeOffset_0;
    array<uint, int(511)> threadgroup* nodeCount_1;
    array<uint, int(511)> threadgroup* nodeOutput_0;
    array<uint, int(64)> threadgroup* blockSymbols_0;
    array<uint, int(16)> threadgroup* mergeSelect_0;
    array<uint, int(256)> threadgroup* partOnes_0;
};

uint symbol_at_0(uint symbolBase_1, uint rank_0, KernelContext_0 thread* kernelContext_0)
{
    uint a_0 = symbolBase_1 + rank_0;
    uint _S3 = as_type<uint>(kernelContext_0->symbols_0[(uint(int(a_0 & 4294967292U)))>>2]);
    return (_S3 >> ((a_0 & 3U) * 8U)) & 255U;
}

bool is_split_0(uint node_0, KernelContext_0 thread* kernelContext_1)
{
    return ((*kernelContext_1->nodeCount_1)[node_0]) > 1024U;
}

bool is_leaf_0(uint node_1, KernelContext_0 thread* kernelContext_2)
{
    return (((*kernelContext_2->treeLeaf_0)[node_1]) & 65536U) != 0U;
}

uint4 WaveActiveBallot_0(bool condition_0)
{
    ulong _S4 = (uint64_t(simd_ballot((condition_0))));
    return uint4(uint(_S4 & 4294967295ULL), uint(_S4 >> 32U), 0U, 0U);
}

uint2 part_range_0(uint count_3, uint wave_0)
{
    uint size_0 = ((count_3 + 4U - 1U) / 4U + 256U - 1U) / 256U * 256U;
    uint _S5 = min(wave_0 * size_0, count_3);
    return uint2(_S5, min(_S5 + size_0, count_3));
}

uint load32_0(uint a_1, KernelContext_0 thread* kernelContext_3)
{
    uint shift_0 = (a_1 & 3U) * 8U;
    uint _S6 = a_1 & 4294967292U;
    uint _S7 = as_type<uint>(kernelContext_3->payload_0[(uint(int(_S6)))>>2]);
    if(shift_0 == 0U)
    {
        return _S7;
    }
    uint _S8 = as_type<uint>(kernelContext_3->payload_0[(uint(int(_S6 + 4U)))>>2]);
    return (_S7 >> shift_0) | (_S8 << (32U - shift_0));
}

uint low_mask_0(uint b_0)
{
    uint _S9;
    if(b_0 >= 32U)
    {
        _S9 = 4294967295U;
    }
    else
    {
        _S9 = (1U << b_0) - 1U;
    }
    return _S9;
}

uint range_ones_0(uint node_2, uint begin_0, uint end_0, uint lane_0, KernelContext_0 thread* kernelContext_4)
{
    uint bit_0 = begin_0 + lane_0 * 32U;
    uint ones_0 = 0U;
    for(;;)
    {
        if(bit_0 < end_0)
        {
        }
        else
        {
            break;
        }
        uint _S10 = load32_0((*kernelContext_4->nodeOffset_0)[node_2] + (bit_0 >> 3U), kernelContext_4);
        uint ones_1 = ones_0 + ((uint)popcount((_S10 & (low_mask_0(min(32U, end_0 - bit_0))))));
        bit_0 = bit_0 + 1024U;
        ones_0 = ones_1;
    }
    uint _S11 = simd_sum(ones_0);
    return _S11;
}

bool constant_leaf_0(uint leaf_1)
{
    bool _S12;
    if((leaf_1 & 65536U) != 0U)
    {
        _S12 = ((leaf_1 >> 8U) & 255U) == 0U;
    }
    else
    {
        _S12 = false;
    }
    return _S12;
}

uint leaf_symbol_0(uint rank_1, KernelContext_0 thread* kernelContext_5)
{
    return (((*kernelContext_5->blockSymbols_0)[rank_1 >> 2U]) >> ((rank_1 & 3U) * 8U)) & 255U;
}

uint funnel_0(uint lo_0, uint hi_0, uint sh_0)
{
    return (lo_0 >> sh_0) | ((hi_0 << (31U - sh_0)) << 1U);
}

uint2 window_words_0(uint w0_0, uint w1_0, uint w2_0, uint a_2)
{
    uint sh_1 = (a_2 & 3U) * 8U;
    return uint2(funnel_0(w0_0, w1_0, sh_1), funnel_0(w1_0, w2_0, sh_1));
}

uint2 leaf_group_0(uint node_3, uint leaf_2, uint p0_0, KernelContext_0 thread* kernelContext_6)
{
    uint flatDepth_0 = (leaf_2 >> 8U) & 255U;
    uint first_0 = leaf_2 & 255U;
    if(flatDepth_0 == 0U)
    {
        uint _S13 = leaf_symbol_0(first_0, kernelContext_6);
        uint _S14 = _S13 * 16843009U;
        return uint2(_S14, _S14);
    }
    thread uint2 v_0 = uint2(0U, 0U);
    uint a_3 = (*kernelContext_6->nodeOffset_0)[node_3] + p0_0 / 8U * flatDepth_0;
    uint base_0 = a_3 & 4294967292U;
    uint _S15 = load32_0(base_0, kernelContext_6);
    uint _S16 = load32_0(base_0 + 4U, kernelContext_6);
    uint _S17 = load32_0(base_0 + 8U, kernelContext_6);
    uint2 w_0 = window_words_0(_S15, _S16, _S17, a_3);
    ulong _S18 = ulong(w_0.x) | (ulong(w_0.y) << 32U);
    uint _S19 = low_mask_0(flatDepth_0);
    uint _S20 = leaf_symbol_0(first_0 + (uint(_S18 >> 0U) & _S19), kernelContext_6);
    uint _S21 = (v_0.x) | (_S20 << 0U);
    uint _S22 = leaf_symbol_0(first_0 + (uint(_S18 >> flatDepth_0) & _S19), kernelContext_6);
    uint _S23 = _S21 | (_S22 << 8U);
    uint _S24 = leaf_symbol_0(first_0 + (uint(_S18 >> (2U * flatDepth_0)) & _S19), kernelContext_6);
    uint _S25 = _S23 | (_S24 << 16U);
    uint _S26 = leaf_symbol_0(first_0 + (uint(_S18 >> (3U * flatDepth_0)) & _S19), kernelContext_6);
    v_0.x = _S25 | (_S26 << 24U);
    uint _S27 = leaf_symbol_0(first_0 + (uint(_S18 >> (4U * flatDepth_0)) & _S19), kernelContext_6);
    uint _S28 = (v_0.y) | (_S27 << 0U);
    uint _S29 = leaf_symbol_0(first_0 + (uint(_S18 >> (5U * flatDepth_0)) & _S19), kernelContext_6);
    uint _S30 = _S28 | (_S29 << 8U);
    uint _S31 = leaf_symbol_0(first_0 + (uint(_S18 >> (6U * flatDepth_0)) & _S19), kernelContext_6);
    uint _S32 = _S30 | (_S31 << 16U);
    uint _S33 = leaf_symbol_0(first_0 + (uint(_S18 >> (7U * flatDepth_0)) & _S19), kernelContext_6);
    v_0.y = _S32 | (_S33 << 24U);
    return v_0;
}

uint word_mask_0(int q_0, uint begin_1, uint end_1)
{
    int first_1 = clamp(int(begin_1) - q_0, int(0), int(4));
    int last_0 = clamp(int(end_1) - q_0, int(0), int(4));
    if(first_1 >= last_0)
    {
        return 0U;
    }
    uint hiMask_0;
    if(last_0 >= int(4))
    {
        hiMask_0 = 4294967295U;
    }
    else
    {
        hiMask_0 = (1U << (uint(last_0) * 8U)) - 1U;
    }
    return hiMask_0 & (~((1U << (uint(first_1) * 8U)) - 1U));
}

void store_word_0(bool toLanes_0, uint a_4, uint value_1, uint mask_0, KernelContext_0 thread* kernelContext_7)
{
    if(mask_0 == 4294967295U)
    {
        if(toLanes_0)
        {
            kernelContext_7->lanes_0[(a_4)>>2] = as_type<uint32_t>(value_1);
        }
        else
        {
            kernelContext_7->scratch_0[(a_4)>>2] = as_type<uint32_t>(value_1);
        }
    }
    else
    {
        if(mask_0 != 0U)
        {
            if(toLanes_0)
            {
                uint _S34 = atomic_fetch_and_explicit(((atomic_uint device*)(kernelContext_7->lanes_0+a_4 / 4U)), ~mask_0, memory_order_relaxed);
                uint _S35 = atomic_fetch_or_explicit(((atomic_uint device*)(kernelContext_7->lanes_0+a_4 / 4U)), value_1 & mask_0, memory_order_relaxed);
            }
            else
            {
                uint _S36 = atomic_fetch_and_explicit(((atomic_uint device*)(kernelContext_7->scratch_0+a_4 / 4U)), ~mask_0, memory_order_relaxed);
                uint _S37 = atomic_fetch_or_explicit(((atomic_uint device*)(kernelContext_7->scratch_0+a_4 / 4U)), value_1 & mask_0, memory_order_relaxed);
            }
        }
    }
    return;
}

void emit8_0(bool toLanes_1, uint outputBase_0, uint begin_2, uint end_2, uint p0_1, uint2 v_1, uint lane_1, uint thread* carry_0, KernelContext_0 thread* kernelContext_8)
{
    uint s_0 = outputBase_0 & 3U;
    uint sh_2 = s_0 * 8U;
    uint _S38 = v_1.y;
    uint prev_0 = (simd_shuffle((_S38), ushort((int((lane_1 + 32U - 1U) % 32U)))));
    uint prev_1;
    if(lane_1 == 0U)
    {
        prev_1 = *carry_0;
    }
    else
    {
        prev_1 = prev_0;
    }
    uint _S39 = (simd_shuffle((_S38), ushort((int(31)))));
    *carry_0 = _S39;
    uint _S40 = v_1.x;
    uint _S41 = 31U - sh_2;
    uint w1_1 = (_S38 << sh_2) | ((_S40 >> _S41) >> 1U);
    int q_1 = int(p0_1) - int(s_0);
    uint a_5 = (outputBase_0 & 4294967292U) + p0_1;
    store_word_0(toLanes_1, a_5, (_S40 << sh_2) | ((prev_1 >> _S41) >> 1U), word_mask_0(q_1, begin_2, end_2), kernelContext_8);
    store_word_0(toLanes_1, a_5 + 4U, w1_1, word_mask_0(q_1 + int(4), begin_2, end_2), kernelContext_8);
    return;
}

void flush_tail_0(bool toLanes_2, uint outputBase_1, uint begin_3, uint end_3, uint pEnd_0, uint carry_1, uint lane_2, KernelContext_0 thread* kernelContext_9)
{
    uint s_1 = outputBase_1 & 3U;
    bool _S42;
    if(lane_2 == 0U)
    {
        _S42 = s_1 != 0U;
    }
    else
    {
        _S42 = false;
    }
    if(_S42)
    {
        store_word_0(toLanes_2, (outputBase_1 & 4294967292U) + pEnd_0, carry_1 >> (32U - s_1 * 8U), word_mask_0(int(pEnd_0) - int(s_1), begin_3, end_3), kernelContext_9);
    }
    return;
}

uint load8_0(uint a_6, KernelContext_0 thread* kernelContext_10)
{
    uint _S43 = as_type<uint>(kernelContext_10->payload_0[(uint(int(a_6 & 4294967292U)))>>2]);
    return (_S43 >> ((a_6 & 3U) * 8U)) & 255U;
}

uint2 load_window_0(bool fromLanes_0, uint a_7, KernelContext_0 thread* kernelContext_11)
{
    uint base_1 = a_7 & 4294967292U;
    if(fromLanes_0)
    {
        uint _S44 = as_type<uint>(kernelContext_11->lanes_0[(uint(int(base_1)))>>2]);
        uint _S45 = as_type<uint>(kernelContext_11->lanes_0[(uint(int(base_1 + 4U)))>>2]);
        uint _S46 = as_type<uint>(kernelContext_11->lanes_0[(uint(int(base_1 + 8U)))>>2]);
        return window_words_0(_S44, _S45, _S46, a_7);
    }
    uint _S47 = as_type<uint>(kernelContext_11->scratch_0[(uint(int(base_1)))>>2]);
    uint _S48 = as_type<uint>(kernelContext_11->scratch_0[(uint(int(base_1 + 4U)))>>2]);
    uint _S49 = as_type<uint>(kernelContext_11->scratch_0[(uint(int(base_1 + 8U)))>>2]);
    return window_words_0(_S47, _S48, _S49, a_7);
}

uint merge4_0(uint2 thread* left_0, uint2 thread* right_0, uint bits_0)
{
    uint _S50 = (*left_0).x;
    uint _S51 = (*right_0).x;
    bool takeRight_0 = ((bits_0 >> 0U) & 1U) != 0U;
    uint _S52;
    if(takeRight_0)
    {
        _S52 = _S51;
    }
    else
    {
        _S52 = _S50;
    }
    uint out_0 = 0U | ((_S52 & 255U) << 0U);
    if(takeRight_0)
    {
        _S52 = _S51 >> 8U;
    }
    else
    {
        _S52 = _S51;
    }
    uint _S53;
    if(takeRight_0)
    {
        _S53 = _S50;
    }
    else
    {
        _S53 = _S50 >> 8U;
    }
    bool takeRight_1 = ((bits_0 >> 1U) & 1U) != 0U;
    uint _S54;
    if(takeRight_1)
    {
        _S54 = _S52;
    }
    else
    {
        _S54 = _S53;
    }
    uint out_1 = out_0 | ((_S54 & 255U) << 8U);
    if(takeRight_1)
    {
        _S52 = _S52 >> 8U;
    }
    if(takeRight_1)
    {
    }
    else
    {
        _S53 = _S53 >> 8U;
    }
    bool takeRight_2 = ((bits_0 >> 2U) & 1U) != 0U;
    if(takeRight_2)
    {
        _S54 = _S52;
    }
    else
    {
        _S54 = _S53;
    }
    uint out_2 = out_1 | ((_S54 & 255U) << 16U);
    if(takeRight_2)
    {
        _S52 = _S52 >> 8U;
    }
    if(takeRight_2)
    {
    }
    else
    {
        _S53 = _S53 >> 8U;
    }
    if(((bits_0 >> 3U) & 1U) != 0U)
    {
    }
    else
    {
        _S52 = _S53;
    }
    uint out_3 = out_2 | ((_S52 & 255U) << 24U);
    uint ones_2 = ((uint)popcount((bits_0 & 15U)));
    if(ones_2 == 4U)
    {
        _S52 = (*right_0).y;
    }
    else
    {
        _S52 = funnel_0((*right_0).x, (*right_0).y, (ones_2 & 3U) * 8U);
    }
    (*right_0).x = _S52;
    if(ones_2 == 0U)
    {
        _S52 = (*left_0).y;
    }
    else
    {
        _S52 = funnel_0((*left_0).x, (*left_0).y, ((4U - ones_2) & 3U) * 8U);
    }
    (*left_0).x = _S52;
    return out_3;
}

uint2 merge8_0(uint2 left_1, uint2 right_1, uint bits_1)
{
    thread uint2 _S55 = left_1;
    thread uint2 _S56 = right_1;
    uint lo_1 = merge4_0(&_S55, &_S56, bits_1);
    uint hi_1 = merge4_0(&_S55, &_S56, bits_1 >> 4U);
    return uint2(lo_1, hi_1);
}

void decode_range_0(uint node_4, uint begin_4, uint end_4, uint onesStart_0, uint lane_3, KernelContext_0 thread* kernelContext_12)
{
    uint leaf_3 = (*kernelContext_12->treeLeaf_0)[node_4];
    uint depth_0 = ((*kernelContext_12->treeLeaf_0)[node_4]) >> 24U;
    uint outputBase_2 = (*kernelContext_12->nodeOutput_0)[node_4];
    bool toLanes_3 = (depth_0 & 1U) == 0U;
    uint chunks_0 = (end_4 - begin_4 + 256U - 1U) / 256U;
    uint pEnd_1 = begin_4 + chunks_0 * 256U;
    thread uint carry_2 = 0U;
    uint chunk_0;
    uint2 v_2;
    if((leaf_3 & 65536U) != 0U)
    {
        bool _S57;
        if(depth_0 != 0U)
        {
            _S57 = constant_leaf_0(leaf_3);
        }
        else
        {
            _S57 = false;
        }
        if(_S57)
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
            uint p0_2 = begin_4 + (chunk_0 * 32U + lane_3) * 8U;
            uint2 _S58 = uint2(0U, 0U);
            if(p0_2 < end_4)
            {
                uint2 _S59 = leaf_group_0(node_4, leaf_3, p0_2, kernelContext_12);
                v_2 = _S59;
            }
            else
            {
                v_2 = _S58;
            }
            emit8_0(toLanes_3, outputBase_2, begin_4, end_4, p0_2, v_2, lane_3, &carry_2, kernelContext_12);
            chunk_0 = chunk_0 + 1U;
        }
        flush_tail_0(toLanes_3, outputBase_2, begin_4, end_4, pEnd_1, carry_2, lane_3, kernelContext_12);
        return;
    }
    uint left_2 = ((*kernelContext_12->treeLinks_0)[node_4]) & 65535U;
    uint _S60 = (*kernelContext_12->nodeCount_1)[left_2];
    bool leftConst_0 = constant_leaf_0((*kernelContext_12->treeLeaf_0)[left_2]);
    bool rightConst_0 = constant_leaf_0((*kernelContext_12->treeLeaf_0)[((*kernelContext_12->treeLinks_0)[node_4]) >> 16U]);
    uint _S61;
    if(leftConst_0)
    {
        uint _S62 = leaf_symbol_0(((*kernelContext_12->treeLeaf_0)[left_2]) & 255U, kernelContext_12);
        _S61 = _S62;
    }
    else
    {
        _S61 = 0U;
    }
    uint _S63;
    if(rightConst_0)
    {
        uint _S64 = leaf_symbol_0(((*kernelContext_12->treeLeaf_0)[((*kernelContext_12->treeLinks_0)[node_4]) >> 16U]) & 255U, kernelContext_12);
        _S63 = _S64;
    }
    else
    {
        _S63 = 0U;
    }
    uint _S65 = (end_4 - 1U) >> 3U;
    uint ones_3 = onesStart_0;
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
        uint byteIndex_0 = (begin_4 >> 3U) + chunk_0 * 32U + lane_3;
        uint p0_3 = byteIndex_0 * 8U;
        uint _S66 = load8_0((*kernelContext_12->nodeOffset_0)[node_4] + min(byteIndex_0, _S65), kernelContext_12);
        uint bits_2 = _S66 & (low_mask_0(min(8U, end_4 - min(p0_3, end_4))));
        uint laneOnes_0 = ((uint)popcount((bits_2)));
        uint _S67 = simd_prefix_exclusive_sum(laneOnes_0);
        uint onesBefore_0 = ones_3 + _S67;
        uint zerosBefore_0 = p0_3 - onesBefore_0;
        uint2 _S68 = uint2(0U, 0U);
        if(p0_3 < end_4)
        {
            if(leftConst_0)
            {
                uint _S69 = _S61 * 16843009U;
                v_2 = uint2(_S69, _S69);
            }
            else
            {
                uint2 _S70 = load_window_0(!toLanes_3, outputBase_2 + zerosBefore_0, kernelContext_12);
                v_2 = _S70;
            }
            uint2 rw_0;
            if(rightConst_0)
            {
                uint _S71 = _S63 * 16843009U;
                rw_0 = uint2(_S71, _S71);
            }
            else
            {
                uint2 _S72 = load_window_0(!toLanes_3, outputBase_2 + _S60 + onesBefore_0, kernelContext_12);
                rw_0 = _S72;
            }
            v_2 = merge8_0(v_2, rw_0, bits_2);
        }
        else
        {
            v_2 = _S68;
        }
        emit8_0(toLanes_3, outputBase_2, begin_4, end_4, p0_3, v_2, lane_3, &carry_2, kernelContext_12);
        uint _S73 = (simd_shuffle((onesBefore_0 + laneOnes_0), ushort((int(31)))));
        uint chunk_1 = chunk_0 + 1U;
        ones_3 = _S73;
        chunk_0 = chunk_1;
    }
    flush_tail_0(toLanes_3, outputBase_2, begin_4, end_4, pEnd_1, carry_2, lane_3, kernelContext_12);
    return;
}

[[kernel]] void decode_symbols(uint3 group_0 [[threadgroup_position_in_grid]], uint3 thread_0 [[thread_position_in_threadgroup]], pivco_block_0 device* pivcoBlocks_1 [[buffer(4)]], tree_node_0 device* trees_1 [[buffer(2)]], node_bits_0 device* nodes_1 [[buffer(3)]], uint32_t device* symbols_1 [[buffer(1)]], uint32_t device* payload_1 [[buffer(0)]], uint32_t device* scratch_1 [[buffer(12)]], uint32_t device* lanes_1 [[buffer(5)]], lane_block_0 device* laneBlocks_1 [[buffer(7)]], join_task_0 device* joins_1 [[buffer(8)]], uint32_t device* outputBytes_1 [[buffer(11)]], uint device* output_2 [[buffer(10)]], plane_task_0 device* planes_1 [[buffer(9)]], raw_copy_0 device* rawCopies_1 [[buffer(14)]], uint device* rawValues_1 [[buffer(13)]])
{
    uint _S74;
    bool hit_0;
    bool hit_1;
    thread KernelContext_0 kernelContext_13;
    (&kernelContext_13)->pivcoBlocks_0 = pivcoBlocks_1;
    (&kernelContext_13)->trees_0 = trees_1;
    (&kernelContext_13)->nodes_0 = nodes_1;
    (&kernelContext_13)->symbols_0 = symbols_1;
    (&kernelContext_13)->payload_0 = payload_1;
    (&kernelContext_13)->scratch_0 = scratch_1;
    (&kernelContext_13)->lanes_0 = lanes_1;
    (&kernelContext_13)->laneBlocks_0 = laneBlocks_1;
    (&kernelContext_13)->joins_0 = joins_1;
    (&kernelContext_13)->outputBytes_0 = outputBytes_1;
    (&kernelContext_13)->output_1 = output_2;
    (&kernelContext_13)->planes_0 = planes_1;
    (&kernelContext_13)->rawCopies_0 = rawCopies_1;
    (&kernelContext_13)->rawValues_0 = rawValues_1;
    threadgroup array<uint, int(13)> levelFirst_1;
    (&kernelContext_13)->levelFirst_0 = &levelFirst_1;
    threadgroup array<uint, int(13)> levelEnd_1;
    (&kernelContext_13)->levelEnd_0 = &levelEnd_1;
    threadgroup array<uint, int(511)> treeLinks_1;
    (&kernelContext_13)->treeLinks_0 = &treeLinks_1;
    threadgroup array<uint, int(511)> treeLeaf_1;
    (&kernelContext_13)->treeLeaf_0 = &treeLeaf_1;
    threadgroup array<uint, int(511)> nodeOffset_1;
    (&kernelContext_13)->nodeOffset_0 = &nodeOffset_1;
    threadgroup array<uint, int(511)> nodeCount_2;
    (&kernelContext_13)->nodeCount_1 = &nodeCount_2;
    threadgroup array<uint, int(511)> nodeOutput_1;
    (&kernelContext_13)->nodeOutput_0 = &nodeOutput_1;
    threadgroup array<uint, int(64)> blockSymbols_1;
    (&kernelContext_13)->blockSymbols_0 = &blockSymbols_1;
    threadgroup array<uint, int(16)> mergeSelect_1;
    (&kernelContext_13)->mergeSelect_0 = &mergeSelect_1;
    threadgroup array<uint, int(256)> partOnes_1;
    (&kernelContext_13)->partOnes_0 = &partOnes_1;
    pivco_block_0 _S75 = pivcoBlocks_1[group_0.x];
    uint _S76 = thread_0.x;
    if(_S76 <= 12U)
    {
        (*(&kernelContext_13)->levelFirst_0)[_S76] = 0U;
        (*(&kernelContext_13)->levelEnd_0)[_S76] = 0U;
    }
    uint n_0 = _S76;
    for(;;)
    {
        _S74 = _S75.nodeCount_0;
        if(n_0 < (_S75.nodeCount_0))
        {
        }
        else
        {
            break;
        }
        tree_node_0 tn_0 = (&kernelContext_13)->trees_0[_S75.treeBase_0 + n_0];
        node_bits_0 nb_0 = (&kernelContext_13)->nodes_0[_S75.nodeBase_0 + n_0];
        (*(&kernelContext_13)->treeLinks_0)[n_0] = tn_0.links_0;
        (*(&kernelContext_13)->treeLeaf_0)[n_0] = tn_0.leaf_0;
        (*(&kernelContext_13)->nodeOffset_0)[n_0] = nb_0.offset_0;
        (*(&kernelContext_13)->nodeCount_1)[n_0] = nb_0.count_0;
        (*(&kernelContext_13)->nodeOutput_0)[n_0] = nb_0.output_0;
        n_0 = n_0 + 128U;
    }
    if(_S76 < 64U)
    {
        uint _S77 = _S76 * 4U;
        uint _S78 = symbol_at_0(_S75.symbolBase_0, _S77, &kernelContext_13);
        uint word_0 = 0U | (_S78 << 0U);
        uint _S79 = symbol_at_0(_S75.symbolBase_0, _S77 + 1U, &kernelContext_13);
        uint word_1 = word_0 | (_S79 << 8U);
        uint _S80 = symbol_at_0(_S75.symbolBase_0, _S77 + 2U, &kernelContext_13);
        uint word_2 = word_1 | (_S80 << 16U);
        uint _S81 = symbol_at_0(_S75.symbolBase_0, _S77 + 3U, &kernelContext_13);
        (*(&kernelContext_13)->blockSymbols_0)[_S76] = word_2 | (_S81 << 24U);
    }
    uint first_2;
    uint slot_0;
    uint first_3;
    uint slot_1;
    uint mask_1;
    uint slot_2;
    if(_S76 < 16U)
    {
        first_2 = 0U;
        slot_0 = 4U;
        first_3 = 0U;
        slot_1 = 0U;
        for(;;)
        {
            if(first_2 < 4U)
            {
            }
            else
            {
                break;
            }
            bool takeRight_3 = ((_S76 >> first_2) & 1U) != 0U;
            if(takeRight_3)
            {
                n_0 = slot_0;
            }
            else
            {
                n_0 = first_3;
            }
            uint select_0 = slot_1 | (n_0 << (4U * first_2));
            if(takeRight_3)
            {
                mask_1 = 1U;
            }
            else
            {
                mask_1 = 0U;
            }
            uint r_0 = slot_0 + mask_1;
            if(takeRight_3)
            {
                slot_2 = 0U;
            }
            else
            {
                slot_2 = 1U;
            }
            uint l_0 = first_3 + slot_2;
            first_2 = first_2 + 1U;
            slot_0 = r_0;
            first_3 = l_0;
            slot_1 = select_0;
        }
        (*(&kernelContext_13)->mergeSelect_0)[_S76] = slot_1;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    n_0 = _S76;
    for(;;)
    {
        if(n_0 < _S74)
        {
        }
        else
        {
            break;
        }
        uint d_0 = ((*(&kernelContext_13)->treeLeaf_0)[n_0]) >> 24U;
        if(n_0 == 0U)
        {
            hit_0 = true;
        }
        else
        {
            hit_0 = (((*(&kernelContext_13)->treeLeaf_0)[n_0 - 1U]) >> 24U) != d_0;
        }
        if(hit_0)
        {
            (*(&kernelContext_13)->levelFirst_0)[d_0] = n_0;
        }
        uint _S82 = n_0 + 1U;
        if(_S82 == _S74)
        {
            hit_1 = true;
        }
        else
        {
            hit_1 = (((*(&kernelContext_13)->treeLeaf_0)[_S82]) >> 24U) != d_0;
        }
        if(hit_1)
        {
            (*(&kernelContext_13)->levelEnd_0)[d_0] = _S82;
        }
        n_0 = n_0 + 128U;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint _S83 = _S76 / 32U;
    uint _S84 = _S76 % 32U;
    int depth_1 = int(12);
    for(;;)
    {
        if(depth_1 >= int(0))
        {
        }
        else
        {
            break;
        }
        uint lo_2 = (*(&kernelContext_13)->levelFirst_0)[depth_1];
        uint _S85 = (*(&kernelContext_13)->levelEnd_0)[depth_1];
        first_2 = (*(&kernelContext_13)->levelFirst_0)[depth_1];
        slot_0 = 0U;
        for(;;)
        {
            if(first_2 < _S85)
            {
            }
            else
            {
                break;
            }
            uint n_1 = first_2 + _S84;
            if(n_1 < _S85)
            {
                bool _S86 = is_split_0(n_1, &kernelContext_13);
                hit_0 = _S86;
            }
            else
            {
                hit_0 = false;
            }
            if(hit_0)
            {
                bool _S87 = is_leaf_0(n_1, &kernelContext_13);
                hit_1 = !_S87;
            }
            else
            {
                hit_1 = false;
            }
            uint4 _S88 = WaveActiveBallot_0(hit_1);
            mask_1 = _S88.x;
            slot_2 = slot_0;
            for(;;)
            {
                if(mask_1 != 0U)
                {
                }
                else
                {
                    break;
                }
                uint node_5 = first_2 + firstbitlow_0(mask_1);
                if(slot_2 < 64U)
                {
                    uint2 r_1 = part_range_0((*(&kernelContext_13)->nodeCount_1)[node_5], _S83);
                    uint _S89 = range_ones_0(node_5, r_1.x, r_1.y, _S84, &kernelContext_13);
                    if(_S84 == 0U)
                    {
                        (*(&kernelContext_13)->partOnes_0)[slot_2 * 4U + _S83] = _S89;
                    }
                }
                uint slot_3 = slot_2 + 1U;
                mask_1 = mask_1 & (mask_1 - 1U);
                slot_2 = slot_3;
            }
            first_2 = first_2 + 32U;
            slot_0 = slot_2;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        first_3 = lo_2;
        slot_1 = 0U;
        for(;;)
        {
            if(first_3 < _S85)
            {
            }
            else
            {
                break;
            }
            uint n_2 = first_3 + _S84;
            if(n_2 < _S85)
            {
                bool _S90 = is_split_0(n_2, &kernelContext_13);
                hit_0 = _S90;
            }
            else
            {
                hit_0 = false;
            }
            uint4 _S91 = WaveActiveBallot_0(hit_0);
            mask_1 = _S91.x;
            slot_2 = slot_1;
            for(;;)
            {
                if(mask_1 != 0U)
                {
                }
                else
                {
                    break;
                }
                uint node_6 = first_3 + firstbitlow_0(mask_1);
                bool _S92 = is_leaf_0(node_6, &kernelContext_13);
                uint slot_4;
                uint carry_3;
                if(!_S92)
                {
                    if(slot_2 >= 64U)
                    {
                        if(_S83 == (slot_2 % 4U))
                        {
                            decode_range_0(node_6, 0U, (*(&kernelContext_13)->nodeCount_1)[node_6], 0U, _S84, &kernelContext_13);
                        }
                        slot_2 = slot_2 + 1U;
                        mask_1 = mask_1 & (mask_1 - 1U);
                        continue;
                    }
                    slot_4 = 0U;
                    carry_3 = 0U;
                    for(;;)
                    {
                        if(slot_4 < _S83)
                        {
                        }
                        else
                        {
                            break;
                        }
                        uint carry_4 = carry_3 + (*(&kernelContext_13)->partOnes_0)[slot_2 * 4U + slot_4];
                        slot_4 = slot_4 + 1U;
                        carry_3 = carry_4;
                    }
                    slot_4 = slot_2 + 1U;
                }
                else
                {
                    carry_3 = 0U;
                    slot_4 = slot_2;
                }
                uint2 r_2 = part_range_0((*(&kernelContext_13)->nodeCount_1)[node_6], _S83);
                uint _S93 = r_2.x;
                uint _S94 = r_2.y;
                if(_S93 < _S94)
                {
                    decode_range_0(node_6, _S93, _S94, carry_3, _S84, &kernelContext_13);
                }
                slot_2 = slot_4;
                mask_1 = mask_1 & (mask_1 - 1U);
            }
            first_3 = first_3 + 32U;
            slot_1 = slot_2;
        }
        mask_1 = lo_2 + _S83;
        for(;;)
        {
            if(mask_1 < _S85)
            {
            }
            else
            {
                break;
            }
            bool _S95 = is_split_0(mask_1, &kernelContext_13);
            if(!_S95)
            {
                hit_0 = ((*(&kernelContext_13)->nodeCount_1)[mask_1]) != 0U;
            }
            else
            {
                hit_0 = false;
            }
            if(hit_0)
            {
                decode_range_0(mask_1, 0U, (*(&kernelContext_13)->nodeCount_1)[mask_1], 0U, _S84, &kernelContext_13);
            }
            mask_1 = mask_1 + 4U;
        }
        threadgroup_barrier(mem_flags::mem_device | mem_flags::mem_threadgroup | mem_flags::mem_texture | mem_flags::mem_threadgroup_imageblock);
        depth_1 = depth_1 - int(1);
    }
    return;
}

void load128_0(uint a_8, array<uint, int(4)> thread* w_1, KernelContext_0 thread* kernelContext_14)
{
    uint base_2 = a_8 & 4294967292U;
    uint shift_1 = (a_8 & 3U) * 8U;
    uint _S96 = as_type<uint>(kernelContext_14->payload_0[(base_2)>>2]);
    uint _S97 = as_type<uint>(kernelContext_14->payload_0[(base_2 + 4U)>>2]);
    uint _S98 = as_type<uint>(kernelContext_14->payload_0[(base_2 + 8U)>>2]);
    uint _S99 = as_type<uint>(kernelContext_14->payload_0[(base_2 + 12U)>>2]);
    uint _S100 = as_type<uint>(kernelContext_14->payload_0[(uint(int(base_2 + 16U)))>>2]);
    if(shift_1 == 0U)
    {
        (*w_1)[int(0)] = _S96;
        (*w_1)[int(1)] = _S97;
        (*w_1)[int(2)] = _S98;
        (*w_1)[int(3)] = _S99;
        return;
    }
    uint _S101 = 32U - shift_1;
    (*w_1)[int(0)] = (_S96 >> shift_1) | (_S97 << _S101);
    (*w_1)[int(1)] = (_S97 >> shift_1) | (_S98 << _S101);
    (*w_1)[int(2)] = (_S98 >> shift_1) | (_S99 << _S101);
    (*w_1)[int(3)] = (_S99 >> shift_1) | (_S100 << _S101);
    return;
}

uint body_word_0(const array<uint, int(8)> thread* row_0, uint c_0)
{
    return (((*row_0)[c_0 >> 2U]) >> ((c_0 & 3U) * 8U)) & 255U;
}

void pfor_lane_0(uint base_3, uint t_0, array<uint, int(8)> thread* v_3, KernelContext_0 thread* kernelContext_15)
{
    uint _S102 = load8_0(base_3, kernelContext_15);
    uint _S103 = load8_0(base_3 + 1U, kernelContext_15);
    thread array<uint, int(8)> bitmap_0;
    bitmap_0[0U] = 0U;
    bitmap_0[1U] = 0U;
    bitmap_0[2U] = 0U;
    bitmap_0[3U] = 0U;
    bitmap_0[4U] = 0U;
    bitmap_0[5U] = 0U;
    bitmap_0[6U] = 0U;
    bitmap_0[7U] = 0U;
    uint _S104 = base_3 + 2U;
    uint body_0;
    uint eb_0;
    uint excStart_0;
    uint rank_2;
    uint off_0;
    if(_S103 != 0U)
    {
        uint _S105 = load8_0(_S104, kernelContext_15);
        uint eb_1 = _S105 & 127U;
        uint posStart_0 = base_3 + 3U;
        if((_S105 >> 7U) == 0U)
        {
            if(t_0 < 8U)
            {
                uint _S106 = load32_0(posStart_0 + t_0 * 4U, kernelContext_15);
                body_0 = _S106;
            }
            else
            {
                body_0 = 0U;
            }
            uint _S107 = (simd_shuffle((body_0), ushort((int(0)))));
            bitmap_0[0U] = _S107;
            uint _S108 = (simd_shuffle((body_0), ushort((int(1)))));
            bitmap_0[1U] = _S108;
            uint _S109 = (simd_shuffle((body_0), ushort((int(2)))));
            bitmap_0[2U] = _S109;
            uint _S110 = (simd_shuffle((body_0), ushort((int(3)))));
            bitmap_0[3U] = _S110;
            uint _S111 = (simd_shuffle((body_0), ushort((int(4)))));
            bitmap_0[4U] = _S111;
            uint _S112 = (simd_shuffle((body_0), ushort((int(5)))));
            bitmap_0[5U] = _S112;
            uint _S113 = (simd_shuffle((body_0), ushort((int(6)))));
            bitmap_0[6U] = _S113;
            uint _S114 = (simd_shuffle((body_0), ushort((int(7)))));
            bitmap_0[7U] = _S114;
            body_0 = posStart_0 + 32U;
        }
        else
        {
            uint _S115 = (_S103 + 32U - 1U) / 32U;
            body_0 = 0U;
            for(;;)
            {
                if(body_0 < _S115)
                {
                }
                else
                {
                    break;
                }
                uint i_0 = body_0 * 32U + t_0;
                if(i_0 < _S103)
                {
                    uint _S116 = load8_0(posStart_0 + i_0, kernelContext_15);
                    eb_0 = _S116;
                }
                else
                {
                    eb_0 = 65535U;
                }
                uint _S117 = eb_0 >> 5U;
                if(_S117 == 0U)
                {
                    excStart_0 = 1U << (eb_0 & 31U);
                }
                else
                {
                    excStart_0 = 0U;
                }
                uint _S118 = simd_or(excStart_0);
                bitmap_0[0U] = (bitmap_0[0U]) | _S118;
                if(_S117 == 1U)
                {
                    rank_2 = 1U << (eb_0 & 31U);
                }
                else
                {
                    rank_2 = 0U;
                }
                uint _S119 = simd_or(rank_2);
                bitmap_0[1U] = (bitmap_0[1U]) | _S119;
                if(_S117 == 2U)
                {
                    off_0 = 1U << (eb_0 & 31U);
                }
                else
                {
                    off_0 = 0U;
                }
                uint _S120 = simd_or(off_0);
                bitmap_0[2U] = (bitmap_0[2U]) | _S120;
                uint _S121;
                if(_S117 == 3U)
                {
                    _S121 = 1U << (eb_0 & 31U);
                }
                else
                {
                    _S121 = 0U;
                }
                uint _S122 = simd_or(_S121);
                bitmap_0[3U] = (bitmap_0[3U]) | _S122;
                uint _S123;
                if(_S117 == 4U)
                {
                    _S123 = 1U << (eb_0 & 31U);
                }
                else
                {
                    _S123 = 0U;
                }
                uint _S124 = simd_or(_S123);
                bitmap_0[4U] = (bitmap_0[4U]) | _S124;
                uint _S125;
                if(_S117 == 5U)
                {
                    _S125 = 1U << (eb_0 & 31U);
                }
                else
                {
                    _S125 = 0U;
                }
                uint _S126 = simd_or(_S125);
                bitmap_0[5U] = (bitmap_0[5U]) | _S126;
                uint _S127;
                if(_S117 == 6U)
                {
                    _S127 = 1U << (eb_0 & 31U);
                }
                else
                {
                    _S127 = 0U;
                }
                uint _S128 = simd_or(_S127);
                bitmap_0[6U] = (bitmap_0[6U]) | _S128;
                uint _S129;
                if(_S117 == 7U)
                {
                    _S129 = 1U << (eb_0 & 31U);
                }
                else
                {
                    _S129 = 0U;
                }
                uint _S130 = simd_or(_S129);
                bitmap_0[7U] = (bitmap_0[7U]) | _S130;
                body_0 = body_0 + 1U;
            }
            body_0 = posStart_0 + _S103;
        }
        uint _S131 = body_0;
        body_0 = body_0 + ((_S103 * eb_1 + 7U) >> 3U);
        eb_0 = eb_1;
        excStart_0 = _S131;
    }
    else
    {
        body_0 = _S104;
        eb_0 = 0U;
        excStart_0 = _S104;
    }
    uint i0_0 = t_0 * 8U;
    uint _S132 = t_0 >> 2U;
    uint _S133 = (t_0 & 3U) * 8U;
    uint _S134 = ((bitmap_0[_S132]) >> _S133) & 255U;
    if(0U < _S132)
    {
        rank_2 = ((uint)popcount((bitmap_0[0U])));
    }
    else
    {
        rank_2 = 0U;
    }
    if(1U < _S132)
    {
        rank_2 = rank_2 + ((uint)popcount((bitmap_0[1U])));
    }
    if(2U < _S132)
    {
        rank_2 = rank_2 + ((uint)popcount((bitmap_0[2U])));
    }
    if(3U < _S132)
    {
        rank_2 = rank_2 + ((uint)popcount((bitmap_0[3U])));
    }
    if(4U < _S132)
    {
        rank_2 = rank_2 + ((uint)popcount((bitmap_0[4U])));
    }
    if(5U < _S132)
    {
        rank_2 = rank_2 + ((uint)popcount((bitmap_0[5U])));
    }
    if(6U < _S132)
    {
        rank_2 = rank_2 + ((uint)popcount((bitmap_0[6U])));
    }
    if(7U < _S132)
    {
        rank_2 = rank_2 + ((uint)popcount((bitmap_0[7U])));
    }
    uint rank_3 = rank_2 + ((uint)popcount(((bitmap_0[_S132]) & (low_mask_0(_S133)))));
    thread array<uint, int(8)> row_1;
    row_1[0U] = 0U;
    row_1[1U] = 0U;
    row_1[2U] = 0U;
    row_1[3U] = 0U;
    row_1[4U] = 0U;
    row_1[5U] = 0U;
    row_1[6U] = 0U;
    row_1[7U] = 0U;
    if(_S102 != 0U)
    {
        uint bitpos_0 = i0_0 / 16U * _S102;
        uint off_1 = bitpos_0 % 8U;
        uint a_9 = body_0 + bitpos_0 / 8U * 16U + i0_0 % 16U;
        thread array<uint, int(4)> w_2;
        load128_0(a_9, &w_2, kernelContext_15);
        row_1[int(0)] = w_2[int(0)];
        row_1[int(1)] = w_2[int(1)];
        row_1[int(2)] = w_2[int(2)];
        row_1[int(3)] = w_2[int(3)];
        if((off_1 + _S102) > 8U)
        {
            load128_0(a_9 + 16U, &w_2, kernelContext_15);
            row_1[int(4)] = w_2[int(0)];
            row_1[int(5)] = w_2[int(1)];
            row_1[int(6)] = w_2[int(2)];
            row_1[int(7)] = w_2[int(3)];
        }
        off_0 = off_1;
    }
    else
    {
        off_0 = 0U;
    }
    uint _S135 = low_mask_0(_S102);
    thread array<uint, int(8)> _S136 = row_1;
    uint _S137 = body_word_0(&_S136, 0U);
    thread array<uint, int(8)> _S138 = row_1;
    uint _S139 = body_word_0(&_S138, 16U);
    (*v_3)[0U] = ((_S137 | (_S139 << 8U)) >> off_0) & _S135;
    thread array<uint, int(8)> _S140 = row_1;
    uint _S141 = body_word_0(&_S140, 1U);
    thread array<uint, int(8)> _S142 = row_1;
    uint _S143 = body_word_0(&_S142, 17U);
    (*v_3)[1U] = ((_S141 | (_S143 << 8U)) >> off_0) & _S135;
    thread array<uint, int(8)> _S144 = row_1;
    uint _S145 = body_word_0(&_S144, 2U);
    thread array<uint, int(8)> _S146 = row_1;
    uint _S147 = body_word_0(&_S146, 18U);
    (*v_3)[2U] = ((_S145 | (_S147 << 8U)) >> off_0) & _S135;
    thread array<uint, int(8)> _S148 = row_1;
    uint _S149 = body_word_0(&_S148, 3U);
    thread array<uint, int(8)> _S150 = row_1;
    uint _S151 = body_word_0(&_S150, 19U);
    (*v_3)[3U] = ((_S149 | (_S151 << 8U)) >> off_0) & _S135;
    thread array<uint, int(8)> _S152 = row_1;
    uint _S153 = body_word_0(&_S152, 4U);
    thread array<uint, int(8)> _S154 = row_1;
    uint _S155 = body_word_0(&_S154, 20U);
    (*v_3)[4U] = ((_S153 | (_S155 << 8U)) >> off_0) & _S135;
    thread array<uint, int(8)> _S156 = row_1;
    uint _S157 = body_word_0(&_S156, 5U);
    thread array<uint, int(8)> _S158 = row_1;
    uint _S159 = body_word_0(&_S158, 21U);
    (*v_3)[5U] = ((_S157 | (_S159 << 8U)) >> off_0) & _S135;
    thread array<uint, int(8)> _S160 = row_1;
    uint _S161 = body_word_0(&_S160, 6U);
    thread array<uint, int(8)> _S162 = row_1;
    uint _S163 = body_word_0(&_S162, 22U);
    (*v_3)[6U] = ((_S161 | (_S163 << 8U)) >> off_0) & _S135;
    thread array<uint, int(8)> _S164 = row_1;
    uint _S165 = body_word_0(&_S164, 7U);
    thread array<uint, int(8)> _S166 = row_1;
    uint _S167 = body_word_0(&_S166, 23U);
    (*v_3)[7U] = ((_S165 | (_S167 << 8U)) >> off_0) & _S135;
    if(((_S134 >> 0U) & 1U) != 0U)
    {
        uint bitpos_1 = (rank_3 + ((uint)popcount((_S134 & (low_mask_0(0U)))))) * eb_0;
        uint _S168 = load32_0(excStart_0 + (bitpos_1 >> 3U), kernelContext_15);
        (*v_3)[0U] = ((*v_3)[0U]) | (((_S168 >> (bitpos_1 & 7U)) & (low_mask_0(eb_0))) << _S102);
    }
    if(((_S134 >> 1U) & 1U) != 0U)
    {
        uint bitpos_2 = (rank_3 + ((uint)popcount((_S134 & (low_mask_0(1U)))))) * eb_0;
        uint _S169 = load32_0(excStart_0 + (bitpos_2 >> 3U), kernelContext_15);
        (*v_3)[1U] = ((*v_3)[1U]) | (((_S169 >> (bitpos_2 & 7U)) & (low_mask_0(eb_0))) << _S102);
    }
    if(((_S134 >> 2U) & 1U) != 0U)
    {
        uint bitpos_3 = (rank_3 + ((uint)popcount((_S134 & (low_mask_0(2U)))))) * eb_0;
        uint _S170 = load32_0(excStart_0 + (bitpos_3 >> 3U), kernelContext_15);
        (*v_3)[2U] = ((*v_3)[2U]) | (((_S170 >> (bitpos_3 & 7U)) & (low_mask_0(eb_0))) << _S102);
    }
    if(((_S134 >> 3U) & 1U) != 0U)
    {
        uint bitpos_4 = (rank_3 + ((uint)popcount((_S134 & (low_mask_0(3U)))))) * eb_0;
        uint _S171 = load32_0(excStart_0 + (bitpos_4 >> 3U), kernelContext_15);
        (*v_3)[3U] = ((*v_3)[3U]) | (((_S171 >> (bitpos_4 & 7U)) & (low_mask_0(eb_0))) << _S102);
    }
    if(((_S134 >> 4U) & 1U) != 0U)
    {
        uint bitpos_5 = (rank_3 + ((uint)popcount((_S134 & (low_mask_0(4U)))))) * eb_0;
        uint _S172 = load32_0(excStart_0 + (bitpos_5 >> 3U), kernelContext_15);
        (*v_3)[4U] = ((*v_3)[4U]) | (((_S172 >> (bitpos_5 & 7U)) & (low_mask_0(eb_0))) << _S102);
    }
    if(((_S134 >> 5U) & 1U) != 0U)
    {
        uint bitpos_6 = (rank_3 + ((uint)popcount((_S134 & (low_mask_0(5U)))))) * eb_0;
        uint _S173 = load32_0(excStart_0 + (bitpos_6 >> 3U), kernelContext_15);
        (*v_3)[5U] = ((*v_3)[5U]) | (((_S173 >> (bitpos_6 & 7U)) & (low_mask_0(eb_0))) << _S102);
    }
    if(((_S134 >> 6U) & 1U) != 0U)
    {
        uint bitpos_7 = (rank_3 + ((uint)popcount((_S134 & (low_mask_0(6U)))))) * eb_0;
        uint _S174 = load32_0(excStart_0 + (bitpos_7 >> 3U), kernelContext_15);
        (*v_3)[6U] = ((*v_3)[6U]) | (((_S174 >> (bitpos_7 & 7U)) & (low_mask_0(eb_0))) << _S102);
    }
    if(((_S134 >> 7U) & 1U) != 0U)
    {
        uint bitpos_8 = (rank_3 + ((uint)popcount((_S134 & (low_mask_0(7U)))))) * eb_0;
        uint _S175 = load32_0(excStart_0 + (bitpos_8 >> 3U), kernelContext_15);
        (*v_3)[7U] = ((*v_3)[7U]) | (((_S175 >> (bitpos_8 & 7U)) & (low_mask_0(eb_0))) << _S102);
    }
    return;
}

[[kernel]] void unpack_lane_blocks(uint3 group_1 [[threadgroup_position_in_grid]], uint3 thread_1 [[thread_position_in_threadgroup]], pivco_block_0 device* pivcoBlocks_2 [[buffer(4)]], tree_node_0 device* trees_2 [[buffer(2)]], node_bits_0 device* nodes_2 [[buffer(3)]], uint32_t device* symbols_2 [[buffer(1)]], uint32_t device* payload_2 [[buffer(0)]], uint32_t device* scratch_2 [[buffer(12)]], uint32_t device* lanes_2 [[buffer(5)]], lane_block_0 device* laneBlocks_2 [[buffer(7)]], join_task_0 device* joins_2 [[buffer(8)]], uint32_t device* outputBytes_2 [[buffer(11)]], uint device* output_3 [[buffer(10)]], plane_task_0 device* planes_2 [[buffer(9)]], raw_copy_0 device* rawCopies_2 [[buffer(14)]], uint device* rawValues_2 [[buffer(13)]])
{
    thread KernelContext_0 kernelContext_16;
    (&kernelContext_16)->pivcoBlocks_0 = pivcoBlocks_2;
    (&kernelContext_16)->trees_0 = trees_2;
    (&kernelContext_16)->nodes_0 = nodes_2;
    (&kernelContext_16)->symbols_0 = symbols_2;
    (&kernelContext_16)->payload_0 = payload_2;
    (&kernelContext_16)->scratch_0 = scratch_2;
    (&kernelContext_16)->lanes_0 = lanes_2;
    (&kernelContext_16)->laneBlocks_0 = laneBlocks_2;
    (&kernelContext_16)->joins_0 = joins_2;
    (&kernelContext_16)->outputBytes_0 = outputBytes_2;
    (&kernelContext_16)->output_1 = output_3;
    (&kernelContext_16)->planes_0 = planes_2;
    (&kernelContext_16)->rawCopies_0 = rawCopies_2;
    (&kernelContext_16)->rawValues_0 = rawValues_2;
    threadgroup array<uint, int(13)> levelFirst_2;
    (&kernelContext_16)->levelFirst_0 = &levelFirst_2;
    threadgroup array<uint, int(13)> levelEnd_2;
    (&kernelContext_16)->levelEnd_0 = &levelEnd_2;
    threadgroup array<uint, int(511)> treeLinks_2;
    (&kernelContext_16)->treeLinks_0 = &treeLinks_2;
    threadgroup array<uint, int(511)> treeLeaf_2;
    (&kernelContext_16)->treeLeaf_0 = &treeLeaf_2;
    threadgroup array<uint, int(511)> nodeOffset_2;
    (&kernelContext_16)->nodeOffset_0 = &nodeOffset_2;
    threadgroup array<uint, int(511)> nodeCount_3;
    (&kernelContext_16)->nodeCount_1 = &nodeCount_3;
    threadgroup array<uint, int(511)> nodeOutput_2;
    (&kernelContext_16)->nodeOutput_0 = &nodeOutput_2;
    threadgroup array<uint, int(64)> blockSymbols_2;
    (&kernelContext_16)->blockSymbols_0 = &blockSymbols_2;
    threadgroup array<uint, int(16)> mergeSelect_2;
    (&kernelContext_16)->mergeSelect_0 = &mergeSelect_2;
    threadgroup array<uint, int(256)> partOnes_2;
    (&kernelContext_16)->partOnes_0 = &partOnes_2;
    uint _S176 = thread_1.x;
    uint t_1 = _S176 % 32U;
    lane_block_0 blk_0 = laneBlocks_2[group_1.x * 4U + _S176 / 32U];
    thread array<uint, int(8)> v_4;
    pfor_lane_0(blk_0.payOff_0, t_1, &v_4, &kernelContext_16);
    uint _S177 = blk_0.outBase_1 + t_1 * 8U;
    uint _S178 = (((v_4[int(4)]) | ((v_4[int(5)]) << 8U)) | ((v_4[int(6)]) << 16U)) | ((v_4[int(7)]) << 24U);
    (&kernelContext_16)->lanes_0[(_S177)>>2] = as_type<uint32_t>((((v_4[int(0)]) | ((v_4[int(1)]) << 8U)) | ((v_4[int(2)]) << 16U)) | ((v_4[int(3)]) << 24U));
    (&kernelContext_16)->lanes_0[(_S177 + 4U)>>2] = as_type<uint32_t>(_S178);
    return;
}

uint unzigzag_0(uint v_5)
{
    return ((v_5 >> 1U) ^ (0U - (v_5 & 1U))) & (low_mask_0(32U));
}

bool aligned_run_0(uint elt_0)
{
    return ((elt_0 * 4U) & 31U) == 0U;
}

void store_run_0(uint elt_1, const array<uint, int(8)> thread* v_6, KernelContext_0 thread* kernelContext_17)
{
    uint _S179 = elt_1 * 4U;
    uint _S180 = (*v_6)[int(1)];
    uint _S181 = (*v_6)[int(2)];
    uint _S182 = (*v_6)[int(3)];
    kernelContext_17->outputBytes_0[(_S179)>>2] = as_type<uint32_t>((*v_6)[int(0)]);
    kernelContext_17->outputBytes_0[(_S179 + 4U)>>2] = as_type<uint32_t>(_S180);
    kernelContext_17->outputBytes_0[(_S179 + 8U)>>2] = as_type<uint32_t>(_S181);
    kernelContext_17->outputBytes_0[(_S179 + 12U)>>2] = as_type<uint32_t>(_S182);
    uint _S183 = _S179 + 16U;
    uint _S184 = (*v_6)[int(5)];
    uint _S185 = (*v_6)[int(6)];
    uint _S186 = (*v_6)[int(7)];
    kernelContext_17->outputBytes_0[(_S183)>>2] = as_type<uint32_t>((*v_6)[int(4)]);
    kernelContext_17->outputBytes_0[(_S183 + 4U)>>2] = as_type<uint32_t>(_S184);
    kernelContext_17->outputBytes_0[(_S183 + 8U)>>2] = as_type<uint32_t>(_S185);
    kernelContext_17->outputBytes_0[(_S183 + 12U)>>2] = as_type<uint32_t>(_S186);
    return;
}

[[kernel]] void join_lanes(uint3 group_2 [[threadgroup_position_in_grid]], uint3 thread_2 [[thread_position_in_threadgroup]], pivco_block_0 device* pivcoBlocks_3 [[buffer(4)]], tree_node_0 device* trees_3 [[buffer(2)]], node_bits_0 device* nodes_3 [[buffer(3)]], uint32_t device* symbols_3 [[buffer(1)]], uint32_t device* payload_3 [[buffer(0)]], uint32_t device* scratch_3 [[buffer(12)]], uint32_t device* lanes_3 [[buffer(5)]], lane_block_0 device* laneBlocks_3 [[buffer(7)]], join_task_0 device* joins_3 [[buffer(8)]], uint32_t device* outputBytes_3 [[buffer(11)]], uint device* output_4 [[buffer(10)]], plane_task_0 device* planes_3 [[buffer(9)]], raw_copy_0 device* rawCopies_3 [[buffer(14)]], uint device* rawValues_3 [[buffer(13)]])
{
    thread KernelContext_0 kernelContext_18;
    (&kernelContext_18)->pivcoBlocks_0 = pivcoBlocks_3;
    (&kernelContext_18)->trees_0 = trees_3;
    (&kernelContext_18)->nodes_0 = nodes_3;
    (&kernelContext_18)->symbols_0 = symbols_3;
    (&kernelContext_18)->payload_0 = payload_3;
    (&kernelContext_18)->scratch_0 = scratch_3;
    (&kernelContext_18)->lanes_0 = lanes_3;
    (&kernelContext_18)->laneBlocks_0 = laneBlocks_3;
    (&kernelContext_18)->joins_0 = joins_3;
    (&kernelContext_18)->outputBytes_0 = outputBytes_3;
    (&kernelContext_18)->output_1 = output_4;
    (&kernelContext_18)->planes_0 = planes_3;
    (&kernelContext_18)->rawCopies_0 = rawCopies_3;
    (&kernelContext_18)->rawValues_0 = rawValues_3;
    threadgroup array<uint, int(13)> levelFirst_3;
    (&kernelContext_18)->levelFirst_0 = &levelFirst_3;
    threadgroup array<uint, int(13)> levelEnd_3;
    (&kernelContext_18)->levelEnd_0 = &levelEnd_3;
    threadgroup array<uint, int(511)> treeLinks_3;
    (&kernelContext_18)->treeLinks_0 = &treeLinks_3;
    threadgroup array<uint, int(511)> treeLeaf_3;
    (&kernelContext_18)->treeLeaf_0 = &treeLeaf_3;
    threadgroup array<uint, int(511)> nodeOffset_3;
    (&kernelContext_18)->nodeOffset_0 = &nodeOffset_3;
    threadgroup array<uint, int(511)> nodeCount_4;
    (&kernelContext_18)->nodeCount_1 = &nodeCount_4;
    threadgroup array<uint, int(511)> nodeOutput_3;
    (&kernelContext_18)->nodeOutput_0 = &nodeOutput_3;
    threadgroup array<uint, int(64)> blockSymbols_3;
    (&kernelContext_18)->blockSymbols_0 = &blockSymbols_3;
    threadgroup array<uint, int(16)> mergeSelect_3;
    (&kernelContext_18)->mergeSelect_0 = &mergeSelect_3;
    threadgroup array<uint, int(256)> partOnes_3;
    (&kernelContext_18)->partOnes_0 = &partOnes_3;
    join_task_0 f_0 = joins_3[group_2.x];
    uint i0_1 = f_0.start_0 + thread_2.x * 8U;
    if(i0_1 >= (f_0.count_1))
    {
        return;
    }
    thread array<uint, int(8)> v_7;
    v_7[0U] = 0U;
    v_7[1U] = 0U;
    v_7[2U] = 0U;
    v_7[3U] = 0U;
    v_7[4U] = 0U;
    v_7[5U] = 0U;
    v_7[6U] = 0U;
    v_7[7U] = 0U;
    uint _S187 = f_0.laneBase_0 + i0_1;
    uint _S188 = as_type<uint>((&kernelContext_18)->lanes_0[(_S187)>>2]);
    uint _S189 = as_type<uint>((&kernelContext_18)->lanes_0[(_S187 + 4U)>>2]);
    v_7[0U] = (v_7[0U]) | (((_S188 >> 0U) & 255U) << 0U);
    v_7[4U] = (v_7[4U]) | (((_S189 >> 0U) & 255U) << 0U);
    v_7[1U] = (v_7[1U]) | (((_S188 >> 8U) & 255U) << 0U);
    v_7[5U] = (v_7[5U]) | (((_S189 >> 8U) & 255U) << 0U);
    v_7[2U] = (v_7[2U]) | (((_S188 >> 16U) & 255U) << 0U);
    v_7[6U] = (v_7[6U]) | (((_S189 >> 16U) & 255U) << 0U);
    v_7[3U] = (v_7[3U]) | (((_S188 >> 24U) & 255U) << 0U);
    v_7[7U] = (v_7[7U]) | (((_S189 >> 24U) & 255U) << 0U);
    uint _S190 = f_0.laneBase_0 + f_0.laneStride_0 + i0_1;
    uint _S191 = as_type<uint>((&kernelContext_18)->lanes_0[(_S190)>>2]);
    uint _S192 = as_type<uint>((&kernelContext_18)->lanes_0[(_S190 + 4U)>>2]);
    v_7[0U] = (v_7[0U]) | (((_S191 >> 0U) & 255U) << 8U);
    v_7[4U] = (v_7[4U]) | (((_S192 >> 0U) & 255U) << 8U);
    v_7[1U] = (v_7[1U]) | (((_S191 >> 8U) & 255U) << 8U);
    v_7[5U] = (v_7[5U]) | (((_S192 >> 8U) & 255U) << 8U);
    v_7[2U] = (v_7[2U]) | (((_S191 >> 16U) & 255U) << 8U);
    v_7[6U] = (v_7[6U]) | (((_S192 >> 16U) & 255U) << 8U);
    v_7[3U] = (v_7[3U]) | (((_S191 >> 24U) & 255U) << 8U);
    v_7[7U] = (v_7[7U]) | (((_S192 >> 24U) & 255U) << 8U);
    uint _S193 = f_0.laneBase_0 + 2U * f_0.laneStride_0 + i0_1;
    uint _S194 = as_type<uint>((&kernelContext_18)->lanes_0[(_S193)>>2]);
    uint _S195 = as_type<uint>((&kernelContext_18)->lanes_0[(_S193 + 4U)>>2]);
    v_7[0U] = (v_7[0U]) | (((_S194 >> 0U) & 255U) << 16U);
    v_7[4U] = (v_7[4U]) | (((_S195 >> 0U) & 255U) << 16U);
    v_7[1U] = (v_7[1U]) | (((_S194 >> 8U) & 255U) << 16U);
    v_7[5U] = (v_7[5U]) | (((_S195 >> 8U) & 255U) << 16U);
    v_7[2U] = (v_7[2U]) | (((_S194 >> 16U) & 255U) << 16U);
    v_7[6U] = (v_7[6U]) | (((_S195 >> 16U) & 255U) << 16U);
    v_7[3U] = (v_7[3U]) | (((_S194 >> 24U) & 255U) << 16U);
    v_7[7U] = (v_7[7U]) | (((_S195 >> 24U) & 255U) << 16U);
    uint _S196 = f_0.laneBase_0 + 3U * f_0.laneStride_0 + i0_1;
    uint _S197 = as_type<uint>((&kernelContext_18)->lanes_0[(_S196)>>2]);
    uint _S198 = as_type<uint>((&kernelContext_18)->lanes_0[(_S196 + 4U)>>2]);
    v_7[0U] = (v_7[0U]) | (((_S197 >> 0U) & 255U) << 24U);
    v_7[4U] = (v_7[4U]) | (((_S198 >> 0U) & 255U) << 24U);
    v_7[1U] = (v_7[1U]) | (((_S197 >> 8U) & 255U) << 24U);
    v_7[5U] = (v_7[5U]) | (((_S198 >> 8U) & 255U) << 24U);
    v_7[2U] = (v_7[2U]) | (((_S197 >> 16U) & 255U) << 24U);
    v_7[6U] = (v_7[6U]) | (((_S198 >> 16U) & 255U) << 24U);
    v_7[3U] = (v_7[3U]) | (((_S197 >> 24U) & 255U) << 24U);
    v_7[7U] = (v_7[7U]) | (((_S198 >> 24U) & 255U) << 24U);
    if((f_0.transform_0) != 0U)
    {
        v_7[0U] = unzigzag_0(v_7[0U]);
        v_7[1U] = unzigzag_0(v_7[1U]);
        v_7[2U] = unzigzag_0(v_7[2U]);
        v_7[3U] = unzigzag_0(v_7[3U]);
        v_7[4U] = unzigzag_0(v_7[4U]);
        v_7[5U] = unzigzag_0(v_7[5U]);
        v_7[6U] = unzigzag_0(v_7[6U]);
        v_7[7U] = unzigzag_0(v_7[7U]);
    }
    uint elt_2 = f_0.outBase_2 + i0_1;
    bool _S199;
    if((i0_1 + 8U) <= (f_0.count_1))
    {
        _S199 = aligned_run_0(elt_2);
    }
    else
    {
        _S199 = false;
    }
    if(_S199)
    {
        thread array<uint, int(8)> _S200 = v_7;
        store_run_0(elt_2, &_S200, &kernelContext_18);
    }
    else
    {
        if(i0_1 < (f_0.count_1))
        {
            *((&kernelContext_18)->output_1+elt_2) = v_7[0U];
        }
        if((i0_1 + 1U) < (f_0.count_1))
        {
            *((&kernelContext_18)->output_1+(elt_2 + 1U)) = v_7[1U];
        }
        if((i0_1 + 2U) < (f_0.count_1))
        {
            *((&kernelContext_18)->output_1+(elt_2 + 2U)) = v_7[2U];
        }
        if((i0_1 + 3U) < (f_0.count_1))
        {
            *((&kernelContext_18)->output_1+(elt_2 + 3U)) = v_7[3U];
        }
        if((i0_1 + 4U) < (f_0.count_1))
        {
            *((&kernelContext_18)->output_1+(elt_2 + 4U)) = v_7[4U];
        }
        if((i0_1 + 5U) < (f_0.count_1))
        {
            *((&kernelContext_18)->output_1+(elt_2 + 5U)) = v_7[5U];
        }
        if((i0_1 + 6U) < (f_0.count_1))
        {
            *((&kernelContext_18)->output_1+(elt_2 + 6U)) = v_7[6U];
        }
        if((i0_1 + 7U) < (f_0.count_1))
        {
            *((&kernelContext_18)->output_1+(elt_2 + 7U)) = v_7[7U];
        }
    }
    return;
}

void load_run_0(uint elt_3, array<uint, int(8)> thread* v_8, KernelContext_0 thread* kernelContext_19)
{
    uint _S201 = elt_3 * 4U;
    uint _S202 = as_type<uint>(kernelContext_19->outputBytes_0[(_S201)>>2]);
    uint _S203 = as_type<uint>(kernelContext_19->outputBytes_0[(_S201 + 4U)>>2]);
    uint _S204 = as_type<uint>(kernelContext_19->outputBytes_0[(_S201 + 8U)>>2]);
    uint _S205 = as_type<uint>(kernelContext_19->outputBytes_0[(_S201 + 12U)>>2]);
    uint _S206 = _S201 + 16U;
    uint _S207 = as_type<uint>(kernelContext_19->outputBytes_0[(_S206)>>2]);
    uint _S208 = as_type<uint>(kernelContext_19->outputBytes_0[(_S206 + 4U)>>2]);
    uint _S209 = as_type<uint>(kernelContext_19->outputBytes_0[(_S206 + 8U)>>2]);
    uint _S210 = as_type<uint>(kernelContext_19->outputBytes_0[(_S206 + 12U)>>2]);
    (*v_8)[int(0)] = _S202;
    (*v_8)[int(1)] = _S203;
    (*v_8)[int(2)] = _S204;
    (*v_8)[int(3)] = _S205;
    (*v_8)[int(4)] = _S207;
    (*v_8)[int(5)] = _S208;
    (*v_8)[int(6)] = _S209;
    (*v_8)[int(7)] = _S210;
    return;
}

void load_row_0(uint o0_0, uint x0_0, uint width_1, array<uint, int(8)> thread* r_3, KernelContext_0 thread* kernelContext_20)
{
    bool _S211;
    if((x0_0 + 8U) <= width_1)
    {
        _S211 = aligned_run_0(o0_0 + x0_0);
    }
    else
    {
        _S211 = false;
    }
    if(_S211)
    {
        load_run_0(o0_0 + x0_0, r_3, kernelContext_20);
    }
    else
    {
        uint _S212;
        if(x0_0 < width_1)
        {
            _S212 = *(kernelContext_20->output_1+(o0_0 + x0_0));
        }
        else
        {
            _S212 = 0U;
        }
        (*r_3)[0U] = _S212;
        if((x0_0 + 1U) < width_1)
        {
            _S212 = *(kernelContext_20->output_1+(o0_0 + x0_0 + 1U));
        }
        else
        {
            _S212 = 0U;
        }
        (*r_3)[1U] = _S212;
        if((x0_0 + 2U) < width_1)
        {
            _S212 = *(kernelContext_20->output_1+(o0_0 + x0_0 + 2U));
        }
        else
        {
            _S212 = 0U;
        }
        (*r_3)[2U] = _S212;
        if((x0_0 + 3U) < width_1)
        {
            _S212 = *(kernelContext_20->output_1+(o0_0 + x0_0 + 3U));
        }
        else
        {
            _S212 = 0U;
        }
        (*r_3)[3U] = _S212;
        if((x0_0 + 4U) < width_1)
        {
            _S212 = *(kernelContext_20->output_1+(o0_0 + x0_0 + 4U));
        }
        else
        {
            _S212 = 0U;
        }
        (*r_3)[4U] = _S212;
        if((x0_0 + 5U) < width_1)
        {
            _S212 = *(kernelContext_20->output_1+(o0_0 + x0_0 + 5U));
        }
        else
        {
            _S212 = 0U;
        }
        (*r_3)[5U] = _S212;
        if((x0_0 + 6U) < width_1)
        {
            _S212 = *(kernelContext_20->output_1+(o0_0 + x0_0 + 6U));
        }
        else
        {
            _S212 = 0U;
        }
        (*r_3)[6U] = _S212;
        if((x0_0 + 7U) < width_1)
        {
            _S212 = *(kernelContext_20->output_1+(o0_0 + x0_0 + 7U));
        }
        else
        {
            _S212 = 0U;
        }
        (*r_3)[7U] = _S212;
    }
    return;
}

void store_row_0(uint o0_1, uint x0_1, uint width_2, const array<uint, int(8)> thread* r_4, KernelContext_0 thread* kernelContext_21)
{
    bool _S213;
    if((x0_1 + 8U) <= width_2)
    {
        _S213 = aligned_run_0(o0_1 + x0_1);
    }
    else
    {
        _S213 = false;
    }
    if(_S213)
    {
        store_run_0(o0_1 + x0_1, r_4, kernelContext_21);
    }
    else
    {
        if(x0_1 < width_2)
        {
            *(kernelContext_21->output_1+(o0_1 + x0_1)) = (*r_4)[0U];
        }
        if((x0_1 + 1U) < width_2)
        {
            *(kernelContext_21->output_1+(o0_1 + x0_1 + 1U)) = (*r_4)[1U];
        }
        if((x0_1 + 2U) < width_2)
        {
            *(kernelContext_21->output_1+(o0_1 + x0_1 + 2U)) = (*r_4)[2U];
        }
        if((x0_1 + 3U) < width_2)
        {
            *(kernelContext_21->output_1+(o0_1 + x0_1 + 3U)) = (*r_4)[3U];
        }
        if((x0_1 + 4U) < width_2)
        {
            *(kernelContext_21->output_1+(o0_1 + x0_1 + 4U)) = (*r_4)[4U];
        }
        if((x0_1 + 5U) < width_2)
        {
            *(kernelContext_21->output_1+(o0_1 + x0_1 + 5U)) = (*r_4)[5U];
        }
        if((x0_1 + 6U) < width_2)
        {
            *(kernelContext_21->output_1+(o0_1 + x0_1 + 6U)) = (*r_4)[6U];
        }
        if((x0_1 + 7U) < width_2)
        {
            *(kernelContext_21->output_1+(o0_1 + x0_1 + 7U)) = (*r_4)[7U];
        }
    }
    return;
}

[[kernel]] void scan_planes(uint3 group_3 [[threadgroup_position_in_grid]], uint3 thread_3 [[thread_position_in_threadgroup]], pivco_block_0 device* pivcoBlocks_4 [[buffer(4)]], tree_node_0 device* trees_4 [[buffer(2)]], node_bits_0 device* nodes_4 [[buffer(3)]], uint32_t device* symbols_4 [[buffer(1)]], uint32_t device* payload_4 [[buffer(0)]], uint32_t device* scratch_4 [[buffer(12)]], uint32_t device* lanes_4 [[buffer(5)]], lane_block_0 device* laneBlocks_4 [[buffer(7)]], join_task_0 device* joins_4 [[buffer(8)]], uint32_t device* outputBytes_4 [[buffer(11)]], uint device* output_5 [[buffer(10)]], plane_task_0 device* planes_4 [[buffer(9)]], raw_copy_0 device* rawCopies_4 [[buffer(14)]], uint device* rawValues_4 [[buffer(13)]])
{
    thread KernelContext_0 kernelContext_22;
    (&kernelContext_22)->pivcoBlocks_0 = pivcoBlocks_4;
    (&kernelContext_22)->trees_0 = trees_4;
    (&kernelContext_22)->nodes_0 = nodes_4;
    (&kernelContext_22)->symbols_0 = symbols_4;
    (&kernelContext_22)->payload_0 = payload_4;
    (&kernelContext_22)->scratch_0 = scratch_4;
    (&kernelContext_22)->lanes_0 = lanes_4;
    (&kernelContext_22)->laneBlocks_0 = laneBlocks_4;
    (&kernelContext_22)->joins_0 = joins_4;
    (&kernelContext_22)->outputBytes_0 = outputBytes_4;
    (&kernelContext_22)->output_1 = output_5;
    (&kernelContext_22)->planes_0 = planes_4;
    (&kernelContext_22)->rawCopies_0 = rawCopies_4;
    (&kernelContext_22)->rawValues_0 = rawValues_4;
    threadgroup array<uint, int(13)> levelFirst_4;
    (&kernelContext_22)->levelFirst_0 = &levelFirst_4;
    threadgroup array<uint, int(13)> levelEnd_4;
    (&kernelContext_22)->levelEnd_0 = &levelEnd_4;
    threadgroup array<uint, int(511)> treeLinks_4;
    (&kernelContext_22)->treeLinks_0 = &treeLinks_4;
    threadgroup array<uint, int(511)> treeLeaf_4;
    (&kernelContext_22)->treeLeaf_0 = &treeLeaf_4;
    threadgroup array<uint, int(511)> nodeOffset_4;
    (&kernelContext_22)->nodeOffset_0 = &nodeOffset_4;
    threadgroup array<uint, int(511)> nodeCount_5;
    (&kernelContext_22)->nodeCount_1 = &nodeCount_5;
    threadgroup array<uint, int(511)> nodeOutput_4;
    (&kernelContext_22)->nodeOutput_0 = &nodeOutput_4;
    threadgroup array<uint, int(64)> blockSymbols_4;
    (&kernelContext_22)->blockSymbols_0 = &blockSymbols_4;
    threadgroup array<uint, int(16)> mergeSelect_4;
    (&kernelContext_22)->mergeSelect_0 = &mergeSelect_4;
    threadgroup array<uint, int(256)> partOnes_4;
    (&kernelContext_22)->partOnes_0 = &partOnes_4;
    uint _S214 = thread_3.x;
    uint t_2 = _S214 % 32U;
    plane_task_0 task_0 = planes_4[group_3.x * 4U + _S214 / 32U];
    bool _S215;
    if((task_0.width_0) > 256U)
    {
        _S215 = true;
    }
    else
    {
        _S215 = (task_0.rows_0) == 0U;
    }
    if(_S215)
    {
        return;
    }
    uint x0_2 = t_2 * 8U;
    thread array<uint, int(8)> column_0;
    thread array<uint, int(8)> next_0;
    column_0[0U] = 0U;
    column_0[1U] = 0U;
    column_0[2U] = 0U;
    column_0[3U] = 0U;
    column_0[4U] = 0U;
    column_0[5U] = 0U;
    column_0[6U] = 0U;
    column_0[7U] = 0U;
    load_row_0(task_0.outBase_3, x0_2, task_0.width_0, &next_0, &kernelContext_22);
    uint y_0 = 0U;
    for(;;)
    {
        if(y_0 < (task_0.rows_0))
        {
        }
        else
        {
            break;
        }
        uint o0_2 = task_0.outBase_3 + y_0 * task_0.width_0;
        thread array<uint, int(8)> r_5;
        r_5[0U] = next_0[0U];
        r_5[1U] = next_0[1U];
        r_5[2U] = next_0[2U];
        r_5[3U] = next_0[3U];
        r_5[4U] = next_0[4U];
        r_5[5U] = next_0[5U];
        r_5[6U] = next_0[6U];
        r_5[7U] = next_0[7U];
        uint _S216 = y_0 + 1U;
        if(_S216 < (task_0.rows_0))
        {
            load_row_0(o0_2 + task_0.width_0, x0_2, task_0.width_0, &next_0, &kernelContext_22);
        }
        uint local_0 = r_5[0U] + r_5[1U];
        uint local_1 = local_0 + r_5[2U];
        uint local_2 = local_1 + r_5[3U];
        uint local_3 = local_2 + r_5[4U];
        uint local_4 = local_3 + r_5[5U];
        uint local_5 = local_4 + r_5[6U];
        uint local_6 = local_5 + r_5[7U];
        uint _S217 = simd_prefix_exclusive_sum(local_6);
        uint _S218 = column_0[0U] + (r_5[0U] + _S217);
        column_0[0U] = _S218;
        r_5[0U] = _S218;
        uint _S219 = column_0[1U] + (local_0 + _S217);
        column_0[1U] = _S219;
        r_5[1U] = _S219;
        uint _S220 = column_0[2U] + (local_1 + _S217);
        column_0[2U] = _S220;
        r_5[2U] = _S220;
        uint _S221 = column_0[3U] + (local_2 + _S217);
        column_0[3U] = _S221;
        r_5[3U] = _S221;
        uint _S222 = column_0[4U] + (local_3 + _S217);
        column_0[4U] = _S222;
        r_5[4U] = _S222;
        uint _S223 = column_0[5U] + (local_4 + _S217);
        column_0[5U] = _S223;
        r_5[5U] = _S223;
        uint _S224 = column_0[6U] + (local_5 + _S217);
        column_0[6U] = _S224;
        r_5[6U] = _S224;
        uint _S225 = column_0[7U] + (local_6 + _S217);
        column_0[7U] = _S225;
        r_5[7U] = _S225;
        thread array<uint, int(8)> _S226 = r_5;
        store_row_0(o0_2, x0_2, task_0.width_0, &_S226, &kernelContext_22);
        y_0 = _S216;
    }
    return;
}

[[kernel]] void scan_rows(uint3 group_4 [[threadgroup_position_in_grid]], uint3 thread_4 [[thread_position_in_threadgroup]], pivco_block_0 device* pivcoBlocks_5 [[buffer(4)]], tree_node_0 device* trees_5 [[buffer(2)]], node_bits_0 device* nodes_5 [[buffer(3)]], uint32_t device* symbols_5 [[buffer(1)]], uint32_t device* payload_5 [[buffer(0)]], uint32_t device* scratch_5 [[buffer(12)]], uint32_t device* lanes_5 [[buffer(5)]], lane_block_0 device* laneBlocks_5 [[buffer(7)]], join_task_0 device* joins_5 [[buffer(8)]], uint32_t device* outputBytes_5 [[buffer(11)]], uint device* output_6 [[buffer(10)]], plane_task_0 device* planes_5 [[buffer(9)]], raw_copy_0 device* rawCopies_5 [[buffer(14)]], uint device* rawValues_5 [[buffer(13)]])
{
    thread KernelContext_0 kernelContext_23;
    (&kernelContext_23)->pivcoBlocks_0 = pivcoBlocks_5;
    (&kernelContext_23)->trees_0 = trees_5;
    (&kernelContext_23)->nodes_0 = nodes_5;
    (&kernelContext_23)->symbols_0 = symbols_5;
    (&kernelContext_23)->payload_0 = payload_5;
    (&kernelContext_23)->scratch_0 = scratch_5;
    (&kernelContext_23)->lanes_0 = lanes_5;
    (&kernelContext_23)->laneBlocks_0 = laneBlocks_5;
    (&kernelContext_23)->joins_0 = joins_5;
    (&kernelContext_23)->outputBytes_0 = outputBytes_5;
    (&kernelContext_23)->output_1 = output_6;
    (&kernelContext_23)->planes_0 = planes_5;
    (&kernelContext_23)->rawCopies_0 = rawCopies_5;
    (&kernelContext_23)->rawValues_0 = rawValues_5;
    threadgroup array<uint, int(13)> levelFirst_5;
    (&kernelContext_23)->levelFirst_0 = &levelFirst_5;
    threadgroup array<uint, int(13)> levelEnd_5;
    (&kernelContext_23)->levelEnd_0 = &levelEnd_5;
    threadgroup array<uint, int(511)> treeLinks_5;
    (&kernelContext_23)->treeLinks_0 = &treeLinks_5;
    threadgroup array<uint, int(511)> treeLeaf_5;
    (&kernelContext_23)->treeLeaf_0 = &treeLeaf_5;
    threadgroup array<uint, int(511)> nodeOffset_5;
    (&kernelContext_23)->nodeOffset_0 = &nodeOffset_5;
    threadgroup array<uint, int(511)> nodeCount_6;
    (&kernelContext_23)->nodeCount_1 = &nodeCount_6;
    threadgroup array<uint, int(511)> nodeOutput_5;
    (&kernelContext_23)->nodeOutput_0 = &nodeOutput_5;
    threadgroup array<uint, int(64)> blockSymbols_5;
    (&kernelContext_23)->blockSymbols_0 = &blockSymbols_5;
    threadgroup array<uint, int(16)> mergeSelect_5;
    (&kernelContext_23)->mergeSelect_0 = &mergeSelect_5;
    threadgroup array<uint, int(256)> partOnes_5;
    (&kernelContext_23)->partOnes_0 = &partOnes_5;
    uint _S227 = thread_4.x;
    uint _S228 = _S227 % 32U;
    plane_task_0 task_1 = planes_5[group_4.x];
    uint y_1 = group_4.y * 4U + _S227 / 32U;
    bool _S229;
    if((task_1.width_0) <= 256U)
    {
        _S229 = true;
    }
    else
    {
        _S229 = y_1 >= (task_1.rows_0);
    }
    if(_S229)
    {
        return;
    }
    uint _S230 = task_1.outBase_3 + y_1 * task_1.width_0;
    uint _S231 = (task_1.width_0 + 256U - 1U) / 256U;
    uint segment_0 = 0U;
    uint rowCarry_0 = 0U;
    for(;;)
    {
        if(segment_0 < _S231)
        {
        }
        else
        {
            break;
        }
        uint xs_0 = segment_0 * 256U + _S228 * 8U;
        thread array<uint, int(8)> r_6;
        load_row_0(_S230, xs_0, task_1.width_0, &r_6, &kernelContext_23);
        uint local_7 = r_6[0U] + r_6[1U];
        uint local_8 = local_7 + r_6[2U];
        uint local_9 = local_8 + r_6[3U];
        uint local_10 = local_9 + r_6[4U];
        uint local_11 = local_10 + r_6[5U];
        uint local_12 = local_11 + r_6[6U];
        uint local_13 = local_12 + r_6[7U];
        uint _S232 = simd_prefix_exclusive_sum(local_13);
        uint _S233 = _S232 + rowCarry_0;
        uint _S234 = simd_sum(local_13);
        uint rowCarry_1 = rowCarry_0 + _S234;
        r_6[0U] = r_6[0U] + _S233;
        r_6[1U] = local_7 + _S233;
        r_6[2U] = local_8 + _S233;
        r_6[3U] = local_9 + _S233;
        r_6[4U] = local_10 + _S233;
        r_6[5U] = local_11 + _S233;
        r_6[6U] = local_12 + _S233;
        r_6[7U] = local_13 + _S233;
        thread array<uint, int(8)> _S235 = r_6;
        store_row_0(_S230, xs_0, task_1.width_0, &_S235, &kernelContext_23);
        segment_0 = segment_0 + 1U;
        rowCarry_0 = rowCarry_1;
    }
    return;
}

[[kernel]] void scan_columns(uint3 group_5 [[threadgroup_position_in_grid]], uint3 thread_5 [[thread_position_in_threadgroup]], pivco_block_0 device* pivcoBlocks_6 [[buffer(4)]], tree_node_0 device* trees_6 [[buffer(2)]], node_bits_0 device* nodes_6 [[buffer(3)]], uint32_t device* symbols_6 [[buffer(1)]], uint32_t device* payload_6 [[buffer(0)]], uint32_t device* scratch_6 [[buffer(12)]], uint32_t device* lanes_6 [[buffer(5)]], lane_block_0 device* laneBlocks_6 [[buffer(7)]], join_task_0 device* joins_6 [[buffer(8)]], uint32_t device* outputBytes_6 [[buffer(11)]], uint device* output_7 [[buffer(10)]], plane_task_0 device* planes_6 [[buffer(9)]], raw_copy_0 device* rawCopies_6 [[buffer(14)]], uint device* rawValues_6 [[buffer(13)]])
{
    thread KernelContext_0 kernelContext_24;
    (&kernelContext_24)->pivcoBlocks_0 = pivcoBlocks_6;
    (&kernelContext_24)->trees_0 = trees_6;
    (&kernelContext_24)->nodes_0 = nodes_6;
    (&kernelContext_24)->symbols_0 = symbols_6;
    (&kernelContext_24)->payload_0 = payload_6;
    (&kernelContext_24)->scratch_0 = scratch_6;
    (&kernelContext_24)->lanes_0 = lanes_6;
    (&kernelContext_24)->laneBlocks_0 = laneBlocks_6;
    (&kernelContext_24)->joins_0 = joins_6;
    (&kernelContext_24)->outputBytes_0 = outputBytes_6;
    (&kernelContext_24)->output_1 = output_7;
    (&kernelContext_24)->planes_0 = planes_6;
    (&kernelContext_24)->rawCopies_0 = rawCopies_6;
    (&kernelContext_24)->rawValues_0 = rawValues_6;
    threadgroup array<uint, int(13)> levelFirst_6;
    (&kernelContext_24)->levelFirst_0 = &levelFirst_6;
    threadgroup array<uint, int(13)> levelEnd_6;
    (&kernelContext_24)->levelEnd_0 = &levelEnd_6;
    threadgroup array<uint, int(511)> treeLinks_6;
    (&kernelContext_24)->treeLinks_0 = &treeLinks_6;
    threadgroup array<uint, int(511)> treeLeaf_6;
    (&kernelContext_24)->treeLeaf_0 = &treeLeaf_6;
    threadgroup array<uint, int(511)> nodeOffset_6;
    (&kernelContext_24)->nodeOffset_0 = &nodeOffset_6;
    threadgroup array<uint, int(511)> nodeCount_7;
    (&kernelContext_24)->nodeCount_1 = &nodeCount_7;
    threadgroup array<uint, int(511)> nodeOutput_6;
    (&kernelContext_24)->nodeOutput_0 = &nodeOutput_6;
    threadgroup array<uint, int(64)> blockSymbols_6;
    (&kernelContext_24)->blockSymbols_0 = &blockSymbols_6;
    threadgroup array<uint, int(16)> mergeSelect_6;
    (&kernelContext_24)->mergeSelect_0 = &mergeSelect_6;
    threadgroup array<uint, int(256)> partOnes_6;
    (&kernelContext_24)->partOnes_0 = &partOnes_6;
    plane_task_0 task_2 = planes_6[group_5.x];
    uint x_0 = group_5.y * 128U + thread_5.x;
    bool _S236;
    if((task_2.width_0) <= 256U)
    {
        _S236 = true;
    }
    else
    {
        _S236 = x_0 >= (task_2.width_0);
    }
    if(_S236)
    {
        return;
    }
    uint y_2 = 0U;
    uint carry_5 = 0U;
    for(;;)
    {
        if(y_2 < (task_2.rows_0))
        {
        }
        else
        {
            break;
        }
        uint o_0 = task_2.outBase_3 + y_2 * task_2.width_0 + x_0;
        uint carry_6 = carry_5 + *((&kernelContext_24)->output_1+o_0);
        *((&kernelContext_24)->output_1+o_0) = carry_6;
        y_2 = y_2 + 1U;
        carry_5 = carry_6;
    }
    return;
}

[[kernel]] void copy_raw(uint3 group_6 [[threadgroup_position_in_grid]], uint3 thread_6 [[thread_position_in_threadgroup]], pivco_block_0 device* pivcoBlocks_7 [[buffer(4)]], tree_node_0 device* trees_7 [[buffer(2)]], node_bits_0 device* nodes_7 [[buffer(3)]], uint32_t device* symbols_7 [[buffer(1)]], uint32_t device* payload_7 [[buffer(0)]], uint32_t device* scratch_7 [[buffer(12)]], uint32_t device* lanes_7 [[buffer(5)]], lane_block_0 device* laneBlocks_7 [[buffer(7)]], join_task_0 device* joins_7 [[buffer(8)]], uint32_t device* outputBytes_7 [[buffer(11)]], uint device* output_8 [[buffer(10)]], plane_task_0 device* planes_7 [[buffer(9)]], raw_copy_0 device* rawCopies_7 [[buffer(14)]], uint device* rawValues_7 [[buffer(13)]])
{
    thread KernelContext_0 kernelContext_25;
    (&kernelContext_25)->pivcoBlocks_0 = pivcoBlocks_7;
    (&kernelContext_25)->trees_0 = trees_7;
    (&kernelContext_25)->nodes_0 = nodes_7;
    (&kernelContext_25)->symbols_0 = symbols_7;
    (&kernelContext_25)->payload_0 = payload_7;
    (&kernelContext_25)->scratch_0 = scratch_7;
    (&kernelContext_25)->lanes_0 = lanes_7;
    (&kernelContext_25)->laneBlocks_0 = laneBlocks_7;
    (&kernelContext_25)->joins_0 = joins_7;
    (&kernelContext_25)->outputBytes_0 = outputBytes_7;
    (&kernelContext_25)->output_1 = output_8;
    (&kernelContext_25)->planes_0 = planes_7;
    (&kernelContext_25)->rawCopies_0 = rawCopies_7;
    (&kernelContext_25)->rawValues_0 = rawValues_7;
    threadgroup array<uint, int(13)> levelFirst_7;
    (&kernelContext_25)->levelFirst_0 = &levelFirst_7;
    threadgroup array<uint, int(13)> levelEnd_7;
    (&kernelContext_25)->levelEnd_0 = &levelEnd_7;
    threadgroup array<uint, int(511)> treeLinks_7;
    (&kernelContext_25)->treeLinks_0 = &treeLinks_7;
    threadgroup array<uint, int(511)> treeLeaf_7;
    (&kernelContext_25)->treeLeaf_0 = &treeLeaf_7;
    threadgroup array<uint, int(511)> nodeOffset_7;
    (&kernelContext_25)->nodeOffset_0 = &nodeOffset_7;
    threadgroup array<uint, int(511)> nodeCount_8;
    (&kernelContext_25)->nodeCount_1 = &nodeCount_8;
    threadgroup array<uint, int(511)> nodeOutput_7;
    (&kernelContext_25)->nodeOutput_0 = &nodeOutput_7;
    threadgroup array<uint, int(64)> blockSymbols_7;
    (&kernelContext_25)->blockSymbols_0 = &blockSymbols_7;
    threadgroup array<uint, int(16)> mergeSelect_7;
    (&kernelContext_25)->mergeSelect_0 = &mergeSelect_7;
    threadgroup array<uint, int(256)> partOnes_7;
    (&kernelContext_25)->partOnes_0 = &partOnes_7;
    raw_copy_0 _S237 = rawCopies_7[group_6.x];
    uint i_1 = thread_6.x;
    for(;;)
    {
        if(i_1 < (_S237.count_2))
        {
        }
        else
        {
            break;
        }
        *((&kernelContext_25)->output_1+(_S237.destination_0 + i_1)) = (&kernelContext_25)->rawValues_0[_S237.source_0 + i_1];
        i_1 = i_1 + 128U;
    }
    return;
}

