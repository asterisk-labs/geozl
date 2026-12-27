#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
struct frame_rest_0
{
    bool bad_0;
    uint bytes_0;
    uint cap_0;
};

struct band_frame_0
{
    uint payOff_0;
    uint paySize_0;
    uint blockCount_0;
    uint firstBlock_0;
    uint frame_0;
    uint pad0_0;
    uint pad1_0;
    uint pad2_0;
};

frame_rest_0 rest_of_0(const band_frame_0 thread* f_0)
{
    thread frame_rest_0 r_0;
    uint _S1 = f_0->blockCount_0;
    uint _S2 = f_0->paySize_0;
    bool _S3 = (f_0->blockCount_0) > (f_0->paySize_0 / 3U);
    (&r_0)->bad_0 = _S3;
    uint _S4;
    if(_S3)
    {
        _S4 = 0U;
    }
    else
    {
        _S4 = _S2 - 3U * _S1;
    }
    (&r_0)->bytes_0 = _S4;
    (&r_0)->cap_0 = _S4 + 1U;
    return r_0;
}

struct block_chunk_0
{
    uint frame_1;
    uint first_0;
    uint count_0;
    uint firstChunk_0;
};

struct block_ref_0
{
    uint hdr_0;
    uint rest_0;
};

struct strip_task_0
{
    uint firstBlock_1;
    uint blockCount_1;
    uint outBase_0;
    uint width_0;
    uint height_0;
    uint frame_2;
    uint columns_0;
    uint pad_0;
};

struct KernelContext_0
{
    block_chunk_0 device* blockChunks_0;
    band_frame_0 device* bandFrames_0;
    uint32_t device* payload_0;
    uint device* chunkSizes_0;
    block_ref_0 device* bandBlocks_0;
    uint device* status_0;
    strip_task_0 device* strips_0;
    uint32_t device* outputBytes_0;
    ushort device* output_0;
};

uint load8_0(uint a_0, KernelContext_0 thread* kernelContext_0)
{
    uint _S5 = as_type<uint>(kernelContext_0->payload_0[(uint(int(a_0 & 4294967292U)))>>2]);
    return (_S5 >> ((a_0 & 3U) * 8U)) & 255U;
}

uint load8_1(uint a_1, KernelContext_0 thread* kernelContext_1)
{
    uint _S6 = as_type<uint>(kernelContext_1->payload_0[(uint(int(a_1 & 4294967292U)))>>2]);
    return (_S6 >> ((a_1 & 3U) * 8U)) & 255U;
}

uint block_size_0(const band_frame_0 thread* f_1, uint k_0, bool thread* bad_1, KernelContext_0 thread* kernelContext_2)
{
    uint at_0 = f_1->payOff_0 + 3U * k_0;
    uint _S7 = load8_0(at_0, kernelContext_2);
    uint _S8 = load8_0(at_0 + 1U, kernelContext_2);
    uint _S9 = load8_0(at_0 + 2U, kernelContext_2);
    uint size_0 = 32U * _S7;
    if(_S7 > 16U)
    {
        *bad_1 = true;
    }
    uint size_1;
    if(_S8 != 0U)
    {
        uint eb_0 = _S9 & 127U;
        bool _S10;
        if(eb_0 == 0U)
        {
            _S10 = true;
        }
        else
        {
            _S10 = (_S7 + eb_0) > 16U;
        }
        if(_S10)
        {
            *bad_1 = true;
        }
        if((_S9 >> 7U) != 0U)
        {
            size_1 = _S8;
        }
        else
        {
            size_1 = 32U;
        }
        size_1 = size_0 + (size_1 + ((_S8 * eb_0 + 7U) >> 3U));
    }
    else
    {
        if(_S9 != 0U)
        {
            *bad_1 = true;
        }
        size_1 = size_0;
    }
    if(*bad_1)
    {
        size_1 = 0U;
    }
    return size_1;
}

void size_chunk_0(uint index_0, uint t_0, KernelContext_0 thread* kernelContext_3)
{
    block_chunk_0 c_0 = kernelContext_3->blockChunks_0[index_0];
    if((c_0.count_0) == 0U)
    {
        return;
    }
    band_frame_0 f_2 = kernelContext_3->bandFrames_0[c_0.frame_1];
    thread band_frame_0 _S11 = f_2;
    frame_rest_0 _S12 = rest_of_0(&_S11);
    uint total_0;
    if(!_S12.bad_0)
    {
        total_0 = 0U;
        uint k0_0 = 0U;
        for(;;)
        {
            if(k0_0 < (c_0.count_0))
            {
            }
            else
            {
                break;
            }
            uint k_1 = k0_0 + t_0;
            thread bool bad_2 = false;
            uint size_2;
            if(k_1 < (c_0.count_0))
            {
                uint _S13 = c_0.first_0 + k_1;
                thread band_frame_0 _S14 = f_2;
                uint _S15 = block_size_0(&_S14, _S13, &bad_2, kernelContext_3);
                size_2 = _S15;
            }
            else
            {
                size_2 = 0U;
            }
            uint _S16 = simd_sum(size_2);
            uint _S17 = min(total_0 + _S16, _S12.cap_0);
            uint k0_1 = k0_0 + 32U;
            total_0 = _S17;
            k0_0 = k0_1;
        }
    }
    else
    {
        total_0 = 0U;
    }
    if(t_0 == 0U)
    {
        *(kernelContext_3->chunkSizes_0+index_0) = total_0;
    }
    return;
}

[[kernel]] void size_chunks(uint3 group_0 [[threadgroup_position_in_grid]], uint3 thread_0 [[thread_position_in_threadgroup]], block_chunk_0 device* blockChunks_1 [[buffer(7)]], band_frame_0 device* bandFrames_1 [[buffer(3)]], uint32_t device* payload_1 [[buffer(0)]], uint device* chunkSizes_1 [[buffer(8)]], block_ref_0 device* bandBlocks_1 [[buffer(5)]], uint device* status_1 [[buffer(6)]], strip_task_0 device* strips_1 [[buffer(4)]], uint32_t device* outputBytes_1 [[buffer(2)]], ushort device* output_1 [[buffer(1)]])
{
    thread KernelContext_0 kernelContext_4;
    (&kernelContext_4)->blockChunks_0 = blockChunks_1;
    (&kernelContext_4)->bandFrames_0 = bandFrames_1;
    (&kernelContext_4)->payload_0 = payload_1;
    (&kernelContext_4)->chunkSizes_0 = chunkSizes_1;
    (&kernelContext_4)->bandBlocks_0 = bandBlocks_1;
    (&kernelContext_4)->status_0 = status_1;
    (&kernelContext_4)->strips_0 = strips_1;
    (&kernelContext_4)->outputBytes_0 = outputBytes_1;
    (&kernelContext_4)->output_0 = output_1;
    uint _S18 = thread_0.x;
    size_chunk_0(group_0.x * 4U + _S18 / 32U, _S18 % 32U, &kernelContext_4);
    return;
}

uint sat_add_0(uint a_2, uint b_0)
{
    uint sum_0 = a_2 + b_0;
    uint _S19;
    if(sum_0 < a_2)
    {
        _S19 = 4294967295U;
    }
    else
    {
        _S19 = sum_0;
    }
    return _S19;
}

void report_0(uint check_0, uint frame_3, KernelContext_0 thread* kernelContext_5)
{
    uint _S20 = atomic_fetch_min_explicit(((atomic_uint device*)(kernelContext_5->status_0+check_0)), frame_3, memory_order_relaxed);
    return;
}

void plan_chunk_0(uint index_1, uint t_1, KernelContext_0 thread* kernelContext_6)
{
    block_chunk_0 c_1 = kernelContext_6->blockChunks_0[index_1];
    if((c_1.count_0) == 0U)
    {
        return;
    }
    band_frame_0 f_3 = kernelContext_6->bandFrames_0[c_1.frame_1];
    thread band_frame_0 _S21 = f_3;
    frame_rest_0 _S22 = rest_of_0(&_S21);
    uint _S23 = f_3.payOff_0 + 3U * f_3.blockCount_0;
    uint j_0 = c_1.firstChunk_0 + t_1;
    uint carry_0 = 0U;
    for(;;)
    {
        if(j_0 < index_1)
        {
        }
        else
        {
            break;
        }
        uint _S24 = min(sat_add_0(carry_0, *(kernelContext_6->chunkSizes_0+j_0)), _S22.cap_0);
        j_0 = j_0 + 32U;
        carry_0 = _S24;
    }
    uint _S25 = (simd_shuffle_xor((carry_0), ushort((1U))));
    uint _S26 = min(sat_add_0(carry_0, _S25), _S22.cap_0);
    uint _S27 = (simd_shuffle_xor((_S26), ushort((2U))));
    uint _S28 = min(sat_add_0(_S26, _S27), _S22.cap_0);
    uint _S29 = (simd_shuffle_xor((_S28), ushort((4U))));
    uint _S30 = min(sat_add_0(_S28, _S29), _S22.cap_0);
    uint _S31 = (simd_shuffle_xor((_S30), ushort((8U))));
    uint _S32 = min(sat_add_0(_S30, _S31), _S22.cap_0);
    uint _S33 = (simd_shuffle_xor((_S32), ushort((16U))));
    uint _S34 = min(sat_add_0(_S32, _S33), _S22.cap_0);
    uint k0_2 = 0U;
    carry_0 = _S34;
    bool anyBad_0 = false;
    for(;;)
    {
        if(k0_2 < (c_1.count_0))
        {
        }
        else
        {
            break;
        }
        uint k_2 = k0_2 + t_1;
        thread bool bad_3 = _S22.bad_0;
        bool _S35 = k_2 < (c_1.count_0);
        bool _S36;
        if(_S35)
        {
            _S36 = !_S22.bad_0;
        }
        else
        {
            _S36 = false;
        }
        uint size_3;
        if(_S36)
        {
            uint _S37 = c_1.first_0 + k_2;
            thread band_frame_0 _S38 = f_3;
            uint _S39 = block_size_0(&_S38, _S37, &bad_3, kernelContext_6);
            size_3 = _S39;
        }
        else
        {
            size_3 = 0U;
        }
        uint _S40 = simd_prefix_exclusive_sum(size_3);
        uint start_0 = carry_0 + _S40;
        if((start_0 + size_3) > (_S22.bytes_0))
        {
            bad_3 = true;
        }
        if(_S35)
        {
            thread block_ref_0 ref_0;
            (&ref_0)->hdr_0 = f_3.payOff_0 + 3U * (c_1.first_0 + k_2);
            if(bad_3)
            {
                j_0 = 4294967295U;
            }
            else
            {
                j_0 = _S23 + start_0;
            }
            (&ref_0)->rest_0 = j_0;
            *(kernelContext_6->bandBlocks_0+(f_3.firstBlock_0 + c_1.first_0 + k_2)) = ref_0;
        }
        if(anyBad_0)
        {
            anyBad_0 = true;
        }
        else
        {
            bool _S41;
            if(bad_3)
            {
                _S41 = _S35;
            }
            else
            {
                _S41 = false;
            }
            bool _S42 = simd_any(_S41);
            anyBad_0 = _S42;
        }
        uint _S43 = simd_sum(size_3);
        uint _S44 = min(carry_0 + _S43, _S22.cap_0);
        k0_2 = k0_2 + 32U;
        carry_0 = _S44;
    }
    bool last_0 = (c_1.first_0 + c_1.count_0) == (f_3.blockCount_0);
    if(anyBad_0)
    {
        anyBad_0 = true;
    }
    else
    {
        anyBad_0 = _S22.bad_0;
    }
    if(anyBad_0)
    {
        anyBad_0 = true;
    }
    else
    {
        if(last_0)
        {
            anyBad_0 = carry_0 != (_S22.bytes_0);
        }
        else
        {
            anyBad_0 = false;
        }
    }
    if(anyBad_0)
    {
        anyBad_0 = t_1 == 0U;
    }
    else
    {
        anyBad_0 = false;
    }
    if(anyBad_0)
    {
        report_0(0U, f_3.frame_0, kernelContext_6);
    }
    return;
}

[[kernel]] void plan_blocks(uint3 group_1 [[threadgroup_position_in_grid]], uint3 thread_1 [[thread_position_in_threadgroup]], block_chunk_0 device* blockChunks_2 [[buffer(7)]], band_frame_0 device* bandFrames_2 [[buffer(3)]], uint32_t device* payload_2 [[buffer(0)]], uint device* chunkSizes_2 [[buffer(8)]], block_ref_0 device* bandBlocks_2 [[buffer(5)]], uint device* status_2 [[buffer(6)]], strip_task_0 device* strips_2 [[buffer(4)]], uint32_t device* outputBytes_2 [[buffer(2)]], ushort device* output_2 [[buffer(1)]])
{
    thread KernelContext_0 kernelContext_7;
    (&kernelContext_7)->blockChunks_0 = blockChunks_2;
    (&kernelContext_7)->bandFrames_0 = bandFrames_2;
    (&kernelContext_7)->payload_0 = payload_2;
    (&kernelContext_7)->chunkSizes_0 = chunkSizes_2;
    (&kernelContext_7)->bandBlocks_0 = bandBlocks_2;
    (&kernelContext_7)->status_0 = status_2;
    (&kernelContext_7)->strips_0 = strips_2;
    (&kernelContext_7)->outputBytes_0 = outputBytes_2;
    (&kernelContext_7)->output_0 = output_2;
    uint _S45 = thread_1.x;
    plan_chunk_0(group_1.x * 4U + _S45 / 32U, _S45 % 32U, &kernelContext_7);
    return;
}

uint load32_0(uint a_3, KernelContext_0 thread* kernelContext_8)
{
    uint shift_0 = (a_3 & 3U) * 8U;
    uint _S46 = a_3 & 4294967292U;
    uint _S47 = as_type<uint>(kernelContext_8->payload_0[(uint(int(_S46)))>>2]);
    if(shift_0 == 0U)
    {
        return _S47;
    }
    uint _S48 = as_type<uint>(kernelContext_8->payload_0[(uint(int(_S46 + 4U)))>>2]);
    return (_S47 >> shift_0) | (_S48 << (32U - shift_0));
}

uint load32_1(uint a_4, KernelContext_0 thread* kernelContext_9)
{
    uint shift_1 = (a_4 & 3U) * 8U;
    uint _S49 = a_4 & 4294967292U;
    uint _S50 = as_type<uint>(kernelContext_9->payload_0[(uint(int(_S49)))>>2]);
    if(shift_1 == 0U)
    {
        return _S50;
    }
    uint _S51 = as_type<uint>(kernelContext_9->payload_0[(uint(int(_S49 + 4U)))>>2]);
    return (_S50 >> shift_1) | (_S51 << (32U - shift_1));
}

uint low_mask_0(uint b_1)
{
    uint _S52;
    if(b_1 >= 32U)
    {
        _S52 = 4294967295U;
    }
    else
    {
        _S52 = (1U << b_1) - 1U;
    }
    return _S52;
}

void load128_0(uint a_5, array<uint, int(4)> thread* w_0, KernelContext_0 thread* kernelContext_10)
{
    uint base_0 = a_5 & 4294967292U;
    uint shift_2 = (a_5 & 3U) * 8U;
    uint _S53 = as_type<uint>(kernelContext_10->payload_0[(base_0)>>2]);
    uint _S54 = as_type<uint>(kernelContext_10->payload_0[(base_0 + 4U)>>2]);
    uint _S55 = as_type<uint>(kernelContext_10->payload_0[(base_0 + 8U)>>2]);
    uint _S56 = as_type<uint>(kernelContext_10->payload_0[(base_0 + 12U)>>2]);
    uint _S57 = as_type<uint>(kernelContext_10->payload_0[(uint(int(base_0 + 16U)))>>2]);
    if(shift_2 == 0U)
    {
        (*w_0)[int(0)] = _S53;
        (*w_0)[int(1)] = _S54;
        (*w_0)[int(2)] = _S55;
        (*w_0)[int(3)] = _S56;
        return;
    }
    uint _S58 = 32U - shift_2;
    (*w_0)[int(0)] = (_S53 >> shift_2) | (_S54 << _S58);
    (*w_0)[int(1)] = (_S54 >> shift_2) | (_S55 << _S58);
    (*w_0)[int(2)] = (_S55 >> shift_2) | (_S56 << _S58);
    (*w_0)[int(3)] = (_S56 >> shift_2) | (_S57 << _S58);
    return;
}

void block_exceptions_0(uint rest_1, uint nexc_0, bool list_0, uint t_2, uint thread* flags_0, uint thread* rank_0, bool thread* bad_4, KernelContext_0 thread* kernelContext_11)
{
    *flags_0 = 0U;
    *rank_0 = 0U;
    uint _S59 = t_2 >> 2U;
    uint shift_3 = (t_2 & 3U) * 8U;
    uint chunk_0;
    uint total_1;
    uint mine_0;
    if(!list_0)
    {
        if(t_2 < 8U)
        {
            uint _S60 = load32_1(rest_1 + t_2 * 4U, kernelContext_11);
            chunk_0 = _S60;
        }
        else
        {
            chunk_0 = 0U;
        }
        uint m_0 = (simd_broadcast((chunk_0), ushort((0U))));
        uint n_0 = ((uint)popcount((m_0)));
        if(0U < _S59)
        {
            *rank_0 = *rank_0 + n_0;
        }
        if(0U == _S59)
        {
            mine_0 = m_0;
        }
        else
        {
            mine_0 = 0U;
        }
        uint m_1 = (simd_broadcast((chunk_0), ushort((1U))));
        uint n_1 = ((uint)popcount((m_1)));
        uint total_2 = n_0 + n_1;
        if(1U < _S59)
        {
            *rank_0 = *rank_0 + n_1;
        }
        if(1U == _S59)
        {
            mine_0 = m_1;
        }
        uint m_2 = (simd_broadcast((chunk_0), ushort((2U))));
        uint n_2 = ((uint)popcount((m_2)));
        uint total_3 = total_2 + n_2;
        if(2U < _S59)
        {
            *rank_0 = *rank_0 + n_2;
        }
        if(2U == _S59)
        {
            mine_0 = m_2;
        }
        uint m_3 = (simd_broadcast((chunk_0), ushort((3U))));
        uint n_3 = ((uint)popcount((m_3)));
        uint total_4 = total_3 + n_3;
        if(3U < _S59)
        {
            *rank_0 = *rank_0 + n_3;
        }
        if(3U == _S59)
        {
            mine_0 = m_3;
        }
        uint m_4 = (simd_broadcast((chunk_0), ushort((4U))));
        uint n_4 = ((uint)popcount((m_4)));
        uint total_5 = total_4 + n_4;
        if(4U < _S59)
        {
            *rank_0 = *rank_0 + n_4;
        }
        if(4U == _S59)
        {
            mine_0 = m_4;
        }
        uint m_5 = (simd_broadcast((chunk_0), ushort((5U))));
        uint n_5 = ((uint)popcount((m_5)));
        uint total_6 = total_5 + n_5;
        if(5U < _S59)
        {
            *rank_0 = *rank_0 + n_5;
        }
        if(5U == _S59)
        {
            mine_0 = m_5;
        }
        uint m_6 = (simd_broadcast((chunk_0), ushort((6U))));
        uint n_6 = ((uint)popcount((m_6)));
        uint total_7 = total_6 + n_6;
        if(6U < _S59)
        {
            *rank_0 = *rank_0 + n_6;
        }
        if(6U == _S59)
        {
            mine_0 = m_6;
        }
        uint m_7 = (simd_broadcast((chunk_0), ushort((7U))));
        uint n_7 = ((uint)popcount((m_7)));
        uint total_8 = total_7 + n_7;
        if(7U < _S59)
        {
            *rank_0 = *rank_0 + n_7;
        }
        if(7U == _S59)
        {
            mine_0 = m_7;
        }
        total_1 = total_8;
    }
    else
    {
        chunk_0 = 0U;
        uint last_1 = 0U;
        total_1 = 0U;
        mine_0 = 0U;
        for(;;)
        {
            uint _S61 = chunk_0 * 32U;
            if(_S61 < nexc_0)
            {
            }
            else
            {
                break;
            }
            uint i_0 = _S61 + t_2;
            bool _S62 = i_0 < nexc_0;
            uint p_0;
            if(_S62)
            {
                uint _S63 = load8_1(rest_1 + i_0, kernelContext_11);
                p_0 = _S63;
            }
            else
            {
                p_0 = 65535U;
            }
            uint _S64 = (simd_shuffle_up((p_0), ushort((1U))));
            uint prev_0;
            if(t_2 == 0U)
            {
                prev_0 = last_1;
            }
            else
            {
                prev_0 = _S64;
            }
            bool _S65;
            if(_S62)
            {
                _S65 = i_0 != 0U;
            }
            else
            {
                _S65 = false;
            }
            bool _S66;
            if(_S65)
            {
                _S66 = prev_0 >= p_0;
            }
            else
            {
                _S66 = false;
            }
            if(_S66)
            {
                *bad_4 = true;
            }
            uint _S67 = (simd_broadcast((p_0), ushort((31U))));
            uint _S68 = p_0 >> 5U;
            uint _S69;
            if(_S68 == 0U)
            {
                _S69 = 1U << (p_0 & 31U);
            }
            else
            {
                _S69 = 0U;
            }
            uint m_8 = (simd_or((_S69)));
            uint n_8 = ((uint)popcount((m_8)));
            uint total_9 = total_1 + n_8;
            if(0U < _S59)
            {
                *rank_0 = *rank_0 + n_8;
            }
            uint mine_1;
            if(0U == _S59)
            {
                mine_1 = mine_0 | m_8;
            }
            else
            {
                mine_1 = mine_0;
            }
            uint _S70;
            if(_S68 == 1U)
            {
                _S70 = 1U << (p_0 & 31U);
            }
            else
            {
                _S70 = 0U;
            }
            uint m_9 = (simd_or((_S70)));
            uint n_9 = ((uint)popcount((m_9)));
            uint total_10 = total_9 + n_9;
            if(1U < _S59)
            {
                *rank_0 = *rank_0 + n_9;
            }
            uint mine_2;
            if(1U == _S59)
            {
                mine_2 = mine_1 | m_9;
            }
            else
            {
                mine_2 = mine_1;
            }
            uint _S71;
            if(_S68 == 2U)
            {
                _S71 = 1U << (p_0 & 31U);
            }
            else
            {
                _S71 = 0U;
            }
            uint m_10 = (simd_or((_S71)));
            uint n_10 = ((uint)popcount((m_10)));
            uint total_11 = total_10 + n_10;
            if(2U < _S59)
            {
                *rank_0 = *rank_0 + n_10;
            }
            uint mine_3;
            if(2U == _S59)
            {
                mine_3 = mine_2 | m_10;
            }
            else
            {
                mine_3 = mine_2;
            }
            uint _S72;
            if(_S68 == 3U)
            {
                _S72 = 1U << (p_0 & 31U);
            }
            else
            {
                _S72 = 0U;
            }
            uint m_11 = (simd_or((_S72)));
            uint n_11 = ((uint)popcount((m_11)));
            uint total_12 = total_11 + n_11;
            if(3U < _S59)
            {
                *rank_0 = *rank_0 + n_11;
            }
            uint mine_4;
            if(3U == _S59)
            {
                mine_4 = mine_3 | m_11;
            }
            else
            {
                mine_4 = mine_3;
            }
            uint _S73;
            if(_S68 == 4U)
            {
                _S73 = 1U << (p_0 & 31U);
            }
            else
            {
                _S73 = 0U;
            }
            uint m_12 = (simd_or((_S73)));
            uint n_12 = ((uint)popcount((m_12)));
            uint total_13 = total_12 + n_12;
            if(4U < _S59)
            {
                *rank_0 = *rank_0 + n_12;
            }
            uint mine_5;
            if(4U == _S59)
            {
                mine_5 = mine_4 | m_12;
            }
            else
            {
                mine_5 = mine_4;
            }
            uint _S74;
            if(_S68 == 5U)
            {
                _S74 = 1U << (p_0 & 31U);
            }
            else
            {
                _S74 = 0U;
            }
            uint m_13 = (simd_or((_S74)));
            uint n_13 = ((uint)popcount((m_13)));
            uint total_14 = total_13 + n_13;
            if(5U < _S59)
            {
                *rank_0 = *rank_0 + n_13;
            }
            uint mine_6;
            if(5U == _S59)
            {
                mine_6 = mine_5 | m_13;
            }
            else
            {
                mine_6 = mine_5;
            }
            uint _S75;
            if(_S68 == 6U)
            {
                _S75 = 1U << (p_0 & 31U);
            }
            else
            {
                _S75 = 0U;
            }
            uint m_14 = (simd_or((_S75)));
            uint n_14 = ((uint)popcount((m_14)));
            uint total_15 = total_14 + n_14;
            if(6U < _S59)
            {
                *rank_0 = *rank_0 + n_14;
            }
            uint mine_7;
            if(6U == _S59)
            {
                mine_7 = mine_6 | m_14;
            }
            else
            {
                mine_7 = mine_6;
            }
            uint _S76;
            if(_S68 == 7U)
            {
                _S76 = 1U << (p_0 & 31U);
            }
            else
            {
                _S76 = 0U;
            }
            uint m_15 = (simd_or((_S76)));
            uint n_15 = ((uint)popcount((m_15)));
            uint total_16 = total_15 + n_15;
            if(7U < _S59)
            {
                *rank_0 = *rank_0 + n_15;
            }
            if(7U == _S59)
            {
                mine_0 = mine_7 | m_15;
            }
            else
            {
                mine_0 = mine_7;
            }
            chunk_0 = chunk_0 + 1U;
            last_1 = _S67;
            total_1 = total_16;
        }
    }
    if(total_1 != nexc_0)
    {
        *bad_4 = true;
    }
    *flags_0 = (mine_0 >> shift_3) & 255U;
    *rank_0 = *rank_0 + ((uint)popcount((mine_0 & (low_mask_0(shift_3)))));
    return;
}

uint body_word_0(const array<uint, int(8)> thread* row_0, uint c_2)
{
    return (((*row_0)[c_2 >> 1U]) >> ((c_2 & 1U) * 16U)) & 65535U;
}

void block_lane_0(uint hdr_1, uint rest_2, uint t_3, array<uint, int(8)> thread* v_0, bool thread* bad_5, KernelContext_0 thread* kernelContext_12)
{
    uint _S77 = load8_0(hdr_1, kernelContext_12);
    uint _S78 = load8_0(hdr_1 + 1U, kernelContext_12);
    thread uint flags_1 = 0U;
    thread uint rank_1 = 0U;
    uint body_0;
    uint eb_1;
    uint excStart_0;
    if(_S78 != 0U)
    {
        uint _S79 = load8_0(hdr_1 + 2U, kernelContext_12);
        uint eb_2 = _S79 & 127U;
        bool list_1 = (_S79 >> 7U) != 0U;
        block_exceptions_0(rest_2, _S78, list_1, t_3, &flags_1, &rank_1, bad_5, kernelContext_12);
        if(list_1)
        {
            body_0 = _S78;
        }
        else
        {
            body_0 = 32U;
        }
        uint excStart_1 = rest_2 + body_0;
        body_0 = excStart_1 + ((_S78 * eb_2 + 7U) >> 3U);
        eb_1 = eb_2;
        excStart_0 = excStart_1;
    }
    else
    {
        body_0 = rest_2;
        eb_1 = 0U;
        excStart_0 = rest_2;
    }
    uint i0_0 = t_3 * 8U;
    thread array<uint, int(8)> row_1;
    row_1[0U] = 0U;
    row_1[1U] = 0U;
    row_1[2U] = 0U;
    row_1[3U] = 0U;
    row_1[4U] = 0U;
    row_1[5U] = 0U;
    row_1[6U] = 0U;
    row_1[7U] = 0U;
    uint off_0;
    if(_S77 != 0U)
    {
        uint bitpos_0 = i0_0 / 8U * _S77;
        uint off_1 = bitpos_0 % 16U;
        uint a_6 = body_0 + bitpos_0 / 16U * 16U + i0_0 % 8U * 2U;
        thread array<uint, int(4)> w4_0;
        load128_0(a_6, &w4_0, kernelContext_12);
        row_1[int(0)] = w4_0[int(0)];
        row_1[int(1)] = w4_0[int(1)];
        row_1[int(2)] = w4_0[int(2)];
        row_1[int(3)] = w4_0[int(3)];
        if((off_1 + _S77) > 16U)
        {
            load128_0(a_6 + 16U, &w4_0, kernelContext_12);
            row_1[int(4)] = w4_0[int(0)];
            row_1[int(5)] = w4_0[int(1)];
            row_1[int(6)] = w4_0[int(2)];
            row_1[int(7)] = w4_0[int(3)];
        }
        off_0 = off_1;
    }
    else
    {
        off_0 = 0U;
    }
    uint _S80 = low_mask_0(_S77);
    thread array<uint, int(8)> _S81 = row_1;
    uint _S82 = body_word_0(&_S81, 0U);
    thread array<uint, int(8)> _S83 = row_1;
    uint _S84 = body_word_0(&_S83, 8U);
    (*v_0)[0U] = ((_S82 | (_S84 << 16U)) >> off_0) & _S80;
    thread array<uint, int(8)> _S85 = row_1;
    uint _S86 = body_word_0(&_S85, 1U);
    thread array<uint, int(8)> _S87 = row_1;
    uint _S88 = body_word_0(&_S87, 9U);
    (*v_0)[1U] = ((_S86 | (_S88 << 16U)) >> off_0) & _S80;
    thread array<uint, int(8)> _S89 = row_1;
    uint _S90 = body_word_0(&_S89, 2U);
    thread array<uint, int(8)> _S91 = row_1;
    uint _S92 = body_word_0(&_S91, 10U);
    (*v_0)[2U] = ((_S90 | (_S92 << 16U)) >> off_0) & _S80;
    thread array<uint, int(8)> _S93 = row_1;
    uint _S94 = body_word_0(&_S93, 3U);
    thread array<uint, int(8)> _S95 = row_1;
    uint _S96 = body_word_0(&_S95, 11U);
    (*v_0)[3U] = ((_S94 | (_S96 << 16U)) >> off_0) & _S80;
    thread array<uint, int(8)> _S97 = row_1;
    uint _S98 = body_word_0(&_S97, 4U);
    thread array<uint, int(8)> _S99 = row_1;
    uint _S100 = body_word_0(&_S99, 12U);
    (*v_0)[4U] = ((_S98 | (_S100 << 16U)) >> off_0) & _S80;
    thread array<uint, int(8)> _S101 = row_1;
    uint _S102 = body_word_0(&_S101, 5U);
    thread array<uint, int(8)> _S103 = row_1;
    uint _S104 = body_word_0(&_S103, 13U);
    (*v_0)[5U] = ((_S102 | (_S104 << 16U)) >> off_0) & _S80;
    thread array<uint, int(8)> _S105 = row_1;
    uint _S106 = body_word_0(&_S105, 6U);
    thread array<uint, int(8)> _S107 = row_1;
    uint _S108 = body_word_0(&_S107, 14U);
    (*v_0)[6U] = ((_S106 | (_S108 << 16U)) >> off_0) & _S80;
    thread array<uint, int(8)> _S109 = row_1;
    uint _S110 = body_word_0(&_S109, 7U);
    thread array<uint, int(8)> _S111 = row_1;
    uint _S112 = body_word_0(&_S111, 15U);
    (*v_0)[7U] = ((_S110 | (_S112 << 16U)) >> off_0) & _S80;
    if(flags_1 != 0U)
    {
        uint index_2 = rank_1 + ((uint)popcount((flags_1 & (low_mask_0(0U)))));
        bool _S113;
        if(((flags_1 >> 0U) & 1U) != 0U)
        {
            _S113 = index_2 < _S78;
        }
        else
        {
            _S113 = false;
        }
        if(_S113)
        {
            uint bitpos_1 = index_2 * eb_1;
            uint _S114 = load32_0(excStart_0 + (bitpos_1 >> 3U), kernelContext_12);
            (*v_0)[0U] = ((*v_0)[0U]) | (((_S114 >> (bitpos_1 & 7U)) & (low_mask_0(eb_1))) << _S77);
        }
        uint index_3 = rank_1 + ((uint)popcount((flags_1 & (low_mask_0(1U)))));
        if(((flags_1 >> 1U) & 1U) != 0U)
        {
            _S113 = index_3 < _S78;
        }
        else
        {
            _S113 = false;
        }
        if(_S113)
        {
            uint bitpos_2 = index_3 * eb_1;
            uint _S115 = load32_0(excStart_0 + (bitpos_2 >> 3U), kernelContext_12);
            (*v_0)[1U] = ((*v_0)[1U]) | (((_S115 >> (bitpos_2 & 7U)) & (low_mask_0(eb_1))) << _S77);
        }
        uint index_4 = rank_1 + ((uint)popcount((flags_1 & (low_mask_0(2U)))));
        if(((flags_1 >> 2U) & 1U) != 0U)
        {
            _S113 = index_4 < _S78;
        }
        else
        {
            _S113 = false;
        }
        if(_S113)
        {
            uint bitpos_3 = index_4 * eb_1;
            uint _S116 = load32_0(excStart_0 + (bitpos_3 >> 3U), kernelContext_12);
            (*v_0)[2U] = ((*v_0)[2U]) | (((_S116 >> (bitpos_3 & 7U)) & (low_mask_0(eb_1))) << _S77);
        }
        uint index_5 = rank_1 + ((uint)popcount((flags_1 & (low_mask_0(3U)))));
        if(((flags_1 >> 3U) & 1U) != 0U)
        {
            _S113 = index_5 < _S78;
        }
        else
        {
            _S113 = false;
        }
        if(_S113)
        {
            uint bitpos_4 = index_5 * eb_1;
            uint _S117 = load32_0(excStart_0 + (bitpos_4 >> 3U), kernelContext_12);
            (*v_0)[3U] = ((*v_0)[3U]) | (((_S117 >> (bitpos_4 & 7U)) & (low_mask_0(eb_1))) << _S77);
        }
        uint index_6 = rank_1 + ((uint)popcount((flags_1 & (low_mask_0(4U)))));
        if(((flags_1 >> 4U) & 1U) != 0U)
        {
            _S113 = index_6 < _S78;
        }
        else
        {
            _S113 = false;
        }
        if(_S113)
        {
            uint bitpos_5 = index_6 * eb_1;
            uint _S118 = load32_0(excStart_0 + (bitpos_5 >> 3U), kernelContext_12);
            (*v_0)[4U] = ((*v_0)[4U]) | (((_S118 >> (bitpos_5 & 7U)) & (low_mask_0(eb_1))) << _S77);
        }
        uint index_7 = rank_1 + ((uint)popcount((flags_1 & (low_mask_0(5U)))));
        if(((flags_1 >> 5U) & 1U) != 0U)
        {
            _S113 = index_7 < _S78;
        }
        else
        {
            _S113 = false;
        }
        if(_S113)
        {
            uint bitpos_6 = index_7 * eb_1;
            uint _S119 = load32_0(excStart_0 + (bitpos_6 >> 3U), kernelContext_12);
            (*v_0)[5U] = ((*v_0)[5U]) | (((_S119 >> (bitpos_6 & 7U)) & (low_mask_0(eb_1))) << _S77);
        }
        uint index_8 = rank_1 + ((uint)popcount((flags_1 & (low_mask_0(6U)))));
        if(((flags_1 >> 6U) & 1U) != 0U)
        {
            _S113 = index_8 < _S78;
        }
        else
        {
            _S113 = false;
        }
        if(_S113)
        {
            uint bitpos_7 = index_8 * eb_1;
            uint _S120 = load32_0(excStart_0 + (bitpos_7 >> 3U), kernelContext_12);
            (*v_0)[6U] = ((*v_0)[6U]) | (((_S120 >> (bitpos_7 & 7U)) & (low_mask_0(eb_1))) << _S77);
        }
        uint index_9 = rank_1 + ((uint)popcount((flags_1 & (low_mask_0(7U)))));
        if(((flags_1 >> 7U) & 1U) != 0U)
        {
            _S113 = index_9 < _S78;
        }
        else
        {
            _S113 = false;
        }
        if(_S113)
        {
            uint bitpos_8 = index_9 * eb_1;
            uint _S121 = load32_0(excStart_0 + (bitpos_8 >> 3U), kernelContext_12);
            (*v_0)[7U] = ((*v_0)[7U]) | (((_S121 >> (bitpos_8 & 7U)) & (low_mask_0(eb_1))) << _S77);
        }
    }
    return;
}

uint unzigzag_0(uint v_1)
{
    return ((v_1 >> 1U) ^ (0U - (v_1 & 1U))) & (low_mask_0(16U));
}

void block_planar_0(uint t_4, uint h_0, array<uint, int(8)> thread* v_2)
{
    uint _S122 = (*v_2)[1U] + (*v_2)[0U];
    (*v_2)[1U] = _S122;
    uint _S123 = (*v_2)[2U] + _S122;
    (*v_2)[2U] = _S123;
    uint _S124 = (*v_2)[3U] + _S123;
    (*v_2)[3U] = _S124;
    uint _S125 = (*v_2)[4U] + _S124;
    (*v_2)[4U] = _S125;
    uint _S126 = (*v_2)[5U] + _S125;
    (*v_2)[5U] = _S126;
    uint _S127 = (*v_2)[6U] + _S126;
    (*v_2)[6U] = _S127;
    (*v_2)[7U] = (*v_2)[7U] + _S127;
    uint d_0;
    if(h_0 == 16U)
    {
        uint _S128 = (simd_shuffle_xor(((*v_2)[7U]), ushort((16U))));
        bool _S129 = t_4 >= 16U;
        if(_S129)
        {
            (*v_2)[0U] = (*v_2)[0U] + _S128;
            (*v_2)[1U] = (*v_2)[1U] + _S128;
            (*v_2)[2U] = (*v_2)[2U] + _S128;
            (*v_2)[3U] = (*v_2)[3U] + _S128;
            (*v_2)[4U] = (*v_2)[4U] + _S128;
            (*v_2)[5U] = (*v_2)[5U] + _S128;
            (*v_2)[6U] = (*v_2)[6U] + _S128;
            (*v_2)[7U] = (*v_2)[7U] + _S128;
        }
        uint p_1 = (simd_prefix_inclusive_sum(((*v_2)[0U])));
        uint top_0 = (simd_broadcast((p_1), ushort((15U))));
        if(_S129)
        {
            d_0 = p_1 - top_0;
        }
        else
        {
            d_0 = p_1;
        }
        (*v_2)[0U] = d_0;
        uint p_2 = (simd_prefix_inclusive_sum(((*v_2)[1U])));
        uint top_1 = (simd_broadcast((p_2), ushort((15U))));
        if(_S129)
        {
            d_0 = p_2 - top_1;
        }
        else
        {
            d_0 = p_2;
        }
        (*v_2)[1U] = d_0;
        uint p_3 = (simd_prefix_inclusive_sum(((*v_2)[2U])));
        uint top_2 = (simd_broadcast((p_3), ushort((15U))));
        if(_S129)
        {
            d_0 = p_3 - top_2;
        }
        else
        {
            d_0 = p_3;
        }
        (*v_2)[2U] = d_0;
        uint p_4 = (simd_prefix_inclusive_sum(((*v_2)[3U])));
        uint top_3 = (simd_broadcast((p_4), ushort((15U))));
        if(_S129)
        {
            d_0 = p_4 - top_3;
        }
        else
        {
            d_0 = p_4;
        }
        (*v_2)[3U] = d_0;
        uint p_5 = (simd_prefix_inclusive_sum(((*v_2)[4U])));
        uint top_4 = (simd_broadcast((p_5), ushort((15U))));
        if(_S129)
        {
            d_0 = p_5 - top_4;
        }
        else
        {
            d_0 = p_5;
        }
        (*v_2)[4U] = d_0;
        uint p_6 = (simd_prefix_inclusive_sum(((*v_2)[5U])));
        uint top_5 = (simd_broadcast((p_6), ushort((15U))));
        if(_S129)
        {
            d_0 = p_6 - top_5;
        }
        else
        {
            d_0 = p_6;
        }
        (*v_2)[5U] = d_0;
        uint p_7 = (simd_prefix_inclusive_sum(((*v_2)[6U])));
        uint top_6 = (simd_broadcast((p_7), ushort((15U))));
        if(_S129)
        {
            d_0 = p_7 - top_6;
        }
        else
        {
            d_0 = p_7;
        }
        (*v_2)[6U] = d_0;
        uint p_8 = (simd_prefix_inclusive_sum(((*v_2)[7U])));
        uint top_7 = (simd_broadcast((p_8), ushort((15U))));
        if(_S129)
        {
            d_0 = p_8 - top_7;
        }
        else
        {
            d_0 = p_8;
        }
        (*v_2)[7U] = d_0;
        return;
    }
    uint total_17 = (*v_2)[7U];
    d_0 = h_0;
    uint inclusive_0 = (*v_2)[7U];
    for(;;)
    {
        if(d_0 < 32U)
        {
        }
        else
        {
            break;
        }
        uint u_0 = (simd_shuffle_up((inclusive_0), ushort((d_0))));
        if(t_4 >= d_0)
        {
            inclusive_0 = inclusive_0 + u_0;
        }
        d_0 = d_0 * 2U;
    }
    uint _S130 = inclusive_0 - total_17;
    (*v_2)[0U] = (*v_2)[0U] + _S130;
    (*v_2)[1U] = (*v_2)[1U] + _S130;
    (*v_2)[2U] = (*v_2)[2U] + _S130;
    (*v_2)[3U] = (*v_2)[3U] + _S130;
    (*v_2)[4U] = (*v_2)[4U] + _S130;
    (*v_2)[5U] = (*v_2)[5U] + _S130;
    (*v_2)[6U] = (*v_2)[6U] + _S130;
    (*v_2)[7U] = (*v_2)[7U] + _S130;
    uint _S131 = t_4 % h_0;
    d_0 = 1U;
    for(;;)
    {
        if(d_0 < h_0)
        {
        }
        else
        {
            break;
        }
        uint u_1 = (simd_shuffle_up(((*v_2)[0U]), ushort((d_0))));
        bool _S132 = _S131 >= d_0;
        if(_S132)
        {
            (*v_2)[0U] = (*v_2)[0U] + u_1;
        }
        uint u_2 = (simd_shuffle_up(((*v_2)[1U]), ushort((d_0))));
        if(_S132)
        {
            (*v_2)[1U] = (*v_2)[1U] + u_2;
        }
        uint u_3 = (simd_shuffle_up(((*v_2)[2U]), ushort((d_0))));
        if(_S132)
        {
            (*v_2)[2U] = (*v_2)[2U] + u_3;
        }
        uint u_4 = (simd_shuffle_up(((*v_2)[3U]), ushort((d_0))));
        if(_S132)
        {
            (*v_2)[3U] = (*v_2)[3U] + u_4;
        }
        uint u_5 = (simd_shuffle_up(((*v_2)[4U]), ushort((d_0))));
        if(_S132)
        {
            (*v_2)[4U] = (*v_2)[4U] + u_5;
        }
        uint u_6 = (simd_shuffle_up(((*v_2)[5U]), ushort((d_0))));
        if(_S132)
        {
            (*v_2)[5U] = (*v_2)[5U] + u_6;
        }
        uint u_7 = (simd_shuffle_up(((*v_2)[6U]), ushort((d_0))));
        if(_S132)
        {
            (*v_2)[6U] = (*v_2)[6U] + u_7;
        }
        uint u_8 = (simd_shuffle_up(((*v_2)[7U]), ushort((d_0))));
        if(_S132)
        {
            (*v_2)[7U] = (*v_2)[7U] + u_8;
        }
        d_0 = d_0 * 2U;
    }
    return;
}

bool aligned_run_0(uint elt_0)
{
    return ((elt_0 * 2U) & 15U) == 0U;
}

void store_run_0(uint elt_1, const array<uint, int(8)> thread* v_3, KernelContext_0 thread* kernelContext_13)
{
    uint _S133 = elt_1 * 2U;
    uint _S134 = (((*v_3)[int(2)]) & 65535U) | (((*v_3)[int(3)]) << 16U);
    uint _S135 = (((*v_3)[int(4)]) & 65535U) | (((*v_3)[int(5)]) << 16U);
    uint _S136 = (((*v_3)[int(6)]) & 65535U) | (((*v_3)[int(7)]) << 16U);
    kernelContext_13->outputBytes_0[(_S133)>>2] = as_type<uint32_t>((((*v_3)[int(0)]) & 65535U) | (((*v_3)[int(1)]) << 16U));
    kernelContext_13->outputBytes_0[(_S133 + 4U)>>2] = as_type<uint32_t>(_S134);
    kernelContext_13->outputBytes_0[(_S133 + 8U)>>2] = as_type<uint32_t>(_S135);
    kernelContext_13->outputBytes_0[(_S133 + 12U)>>2] = as_type<uint32_t>(_S136);
    return;
}

void store_block_row_0(uint elt_2, uint n_16, const array<uint, int(8)> thread* v_4, KernelContext_0 thread* kernelContext_14)
{
    bool _S137;
    if(n_16 == 8U)
    {
        _S137 = aligned_run_0(elt_2);
    }
    else
    {
        _S137 = false;
    }
    if(_S137)
    {
        store_run_0(elt_2, v_4, kernelContext_14);
        return;
    }
    if(0U < n_16)
    {
        *(kernelContext_14->output_0+elt_2) = ushort((*v_4)[0U]);
    }
    if(1U < n_16)
    {
        *(kernelContext_14->output_0+(elt_2 + 1U)) = ushort((*v_4)[1U]);
    }
    if(2U < n_16)
    {
        *(kernelContext_14->output_0+(elt_2 + 2U)) = ushort((*v_4)[2U]);
    }
    if(3U < n_16)
    {
        *(kernelContext_14->output_0+(elt_2 + 3U)) = ushort((*v_4)[3U]);
    }
    if(4U < n_16)
    {
        *(kernelContext_14->output_0+(elt_2 + 4U)) = ushort((*v_4)[4U]);
    }
    if(5U < n_16)
    {
        *(kernelContext_14->output_0+(elt_2 + 5U)) = ushort((*v_4)[5U]);
    }
    if(6U < n_16)
    {
        *(kernelContext_14->output_0+(elt_2 + 6U)) = ushort((*v_4)[6U]);
    }
    if(7U < n_16)
    {
        *(kernelContext_14->output_0+(elt_2 + 7U)) = ushort((*v_4)[7U]);
    }
    return;
}

void decode_strip_0(uint index_10, uint t_5, KernelContext_0 thread* kernelContext_15)
{
    strip_task_0 strip_0 = kernelContext_15->strips_0[index_10];
    if((strip_0.blockCount_1) == 0U)
    {
        return;
    }
    uint _S138 = 256U / strip_0.height_0;
    uint _S139 = t_5 % strip_0.height_0;
    uint _S140 = t_5 / strip_0.height_0;
    uint _S141 = _S140 * 8U;
    thread bool bad_6 = false;
    uint k_3 = 0U;
    uint carry_1 = 0U;
    for(;;)
    {
        if(k_3 < (strip_0.blockCount_1))
        {
        }
        else
        {
            break;
        }
        block_ref_0 device* _S142 = kernelContext_15->bandBlocks_0+(strip_0.firstBlock_1 + k_3);
        block_ref_0 ref_1 = *_S142;
        thread array<uint, int(8)> v_5;
        if(((*_S142).rest_0) == 4294967295U)
        {
            v_5[0U] = 0U;
            v_5[1U] = 0U;
            v_5[2U] = 0U;
            v_5[3U] = 0U;
            v_5[4U] = 0U;
            v_5[5U] = 0U;
            v_5[6U] = 0U;
            v_5[7U] = 0U;
        }
        else
        {
            block_lane_0(ref_1.hdr_0, ref_1.rest_0, t_5, &v_5, &bad_6, kernelContext_15);
            v_5[0U] = unzigzag_0(v_5[0U]);
            v_5[1U] = unzigzag_0(v_5[1U]);
            v_5[2U] = unzigzag_0(v_5[2U]);
            v_5[3U] = unzigzag_0(v_5[3U]);
            v_5[4U] = unzigzag_0(v_5[4U]);
            v_5[5U] = unzigzag_0(v_5[5U]);
            v_5[6U] = unzigzag_0(v_5[6U]);
            v_5[7U] = unzigzag_0(v_5[7U]);
        }
        block_planar_0(t_5, strip_0.height_0, &v_5);
        v_5[0U] = v_5[0U] + carry_1;
        v_5[1U] = v_5[1U] + carry_1;
        v_5[2U] = v_5[2U] + carry_1;
        v_5[3U] = v_5[3U] + carry_1;
        v_5[4U] = v_5[4U] + carry_1;
        v_5[5U] = v_5[5U] + carry_1;
        v_5[6U] = v_5[6U] + carry_1;
        uint _S143 = v_5[7U] + carry_1;
        v_5[7U] = _S143;
        uint _S144 = (simd_shuffle((_S143), ushort((_S139 + 32U - strip_0.height_0))));
        uint x0_0 = k_3 * _S138;
        uint _S145 = min(_S138, strip_0.columns_0 - x0_0);
        if(_S141 < _S145)
        {
            uint _S146 = strip_0.outBase_0 + _S139 * strip_0.width_0 + x0_0 + _S141;
            uint _S147 = min(8U, _S145 - _S141);
            thread array<uint, int(8)> _S148 = v_5;
            store_block_row_0(_S146, _S147, &_S148, kernelContext_15);
        }
        k_3 = k_3 + 1U;
        carry_1 = _S144;
    }
    bool _S149 = simd_any(bad_6);
    bool _S150;
    if(_S149)
    {
        _S150 = t_5 == 0U;
    }
    else
    {
        _S150 = false;
    }
    if(_S150)
    {
        report_0(1U, strip_0.frame_2, kernelContext_15);
    }
    return;
}

[[kernel]] void decode_strips(uint3 group_2 [[threadgroup_position_in_grid]], uint3 thread_2 [[thread_position_in_threadgroup]], block_chunk_0 device* blockChunks_3 [[buffer(7)]], band_frame_0 device* bandFrames_3 [[buffer(3)]], uint32_t device* payload_3 [[buffer(0)]], uint device* chunkSizes_3 [[buffer(8)]], block_ref_0 device* bandBlocks_3 [[buffer(5)]], uint device* status_3 [[buffer(6)]], strip_task_0 device* strips_3 [[buffer(4)]], uint32_t device* outputBytes_3 [[buffer(2)]], ushort device* output_3 [[buffer(1)]])
{
    thread KernelContext_0 kernelContext_16;
    (&kernelContext_16)->blockChunks_0 = blockChunks_3;
    (&kernelContext_16)->bandFrames_0 = bandFrames_3;
    (&kernelContext_16)->payload_0 = payload_3;
    (&kernelContext_16)->chunkSizes_0 = chunkSizes_3;
    (&kernelContext_16)->bandBlocks_0 = bandBlocks_3;
    (&kernelContext_16)->status_0 = status_3;
    (&kernelContext_16)->strips_0 = strips_3;
    (&kernelContext_16)->outputBytes_0 = outputBytes_3;
    (&kernelContext_16)->output_0 = output_3;
    uint _S151 = thread_2.x;
    decode_strip_0(group_2.x * 4U + _S151 / 32U, _S151 % 32U, &kernelContext_16);
    return;
}

