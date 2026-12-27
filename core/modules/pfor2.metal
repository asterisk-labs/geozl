#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
struct block_task_0
{
    uint payOff_0;
    uint outBase_0;
    uint count_0;
    uint pad_0;
};

struct KernelContext_0
{
    block_task_0 device* blocks_0;
    uint32_t device* payload_0;
    uint32_t device* outputBytes_0;
    ushort device* output_0;
};

uint load8_0(uint a_0, KernelContext_0 thread* kernelContext_0)
{
    uint _S1 = as_type<uint>(kernelContext_0->payload_0[(uint(int(a_0 & 4294967292U)))>>2]);
    return (_S1 >> ((a_0 & 3U) * 8U)) & 255U;
}

uint load32_0(uint a_1, KernelContext_0 thread* kernelContext_1)
{
    uint shift_0 = (a_1 & 3U) * 8U;
    uint _S2 = a_1 & 4294967292U;
    uint _S3 = as_type<uint>(kernelContext_1->payload_0[(uint(int(_S2)))>>2]);
    if(shift_0 == 0U)
    {
        return _S3;
    }
    uint _S4 = as_type<uint>(kernelContext_1->payload_0[(uint(int(_S2 + 4U)))>>2]);
    return (_S3 >> shift_0) | (_S4 << (32U - shift_0));
}

uint low_mask_0(uint b_0)
{
    uint _S5;
    if(b_0 >= 32U)
    {
        _S5 = 4294967295U;
    }
    else
    {
        _S5 = (1U << b_0) - 1U;
    }
    return _S5;
}

void load128_0(uint a_2, array<uint, int(4)> thread* w_0, KernelContext_0 thread* kernelContext_2)
{
    uint base_0 = a_2 & 4294967292U;
    uint shift_1 = (a_2 & 3U) * 8U;
    uint _S6 = as_type<uint>(kernelContext_2->payload_0[(base_0)>>2]);
    uint _S7 = as_type<uint>(kernelContext_2->payload_0[(base_0 + 4U)>>2]);
    uint _S8 = as_type<uint>(kernelContext_2->payload_0[(base_0 + 8U)>>2]);
    uint _S9 = as_type<uint>(kernelContext_2->payload_0[(base_0 + 12U)>>2]);
    uint _S10 = as_type<uint>(kernelContext_2->payload_0[(uint(int(base_0 + 16U)))>>2]);
    if(shift_1 == 0U)
    {
        (*w_0)[int(0)] = _S6;
        (*w_0)[int(1)] = _S7;
        (*w_0)[int(2)] = _S8;
        (*w_0)[int(3)] = _S9;
        return;
    }
    uint _S11 = 32U - shift_1;
    (*w_0)[int(0)] = (_S6 >> shift_1) | (_S7 << _S11);
    (*w_0)[int(1)] = (_S7 >> shift_1) | (_S8 << _S11);
    (*w_0)[int(2)] = (_S8 >> shift_1) | (_S9 << _S11);
    (*w_0)[int(3)] = (_S9 >> shift_1) | (_S10 << _S11);
    return;
}

uint body_word_0(const array<uint, int(8)> thread* row_0, uint c_0)
{
    return (((*row_0)[c_0 >> 1U]) >> ((c_0 & 1U) * 16U)) & 65535U;
}

void pfor_lane_0(uint base_1, uint t_0, array<uint, int(8)> thread* v_0, KernelContext_0 thread* kernelContext_3)
{
    uint _S12 = load8_0(base_1, kernelContext_3);
    uint _S13 = load8_0(base_1 + 1U, kernelContext_3);
    thread array<uint, int(8)> bitmap_0;
    bitmap_0[0U] = 0U;
    bitmap_0[1U] = 0U;
    bitmap_0[2U] = 0U;
    bitmap_0[3U] = 0U;
    bitmap_0[4U] = 0U;
    bitmap_0[5U] = 0U;
    bitmap_0[6U] = 0U;
    bitmap_0[7U] = 0U;
    uint _S14 = base_1 + 2U;
    uint body_0;
    uint eb_0;
    uint excStart_0;
    uint rank_0;
    uint off_0;
    if(_S13 != 0U)
    {
        uint _S15 = load8_0(_S14, kernelContext_3);
        uint eb_1 = _S15 & 127U;
        uint posStart_0 = base_1 + 3U;
        if((_S15 >> 7U) == 0U)
        {
            if(t_0 < 8U)
            {
                uint _S16 = load32_0(posStart_0 + t_0 * 4U, kernelContext_3);
                body_0 = _S16;
            }
            else
            {
                body_0 = 0U;
            }
            uint _S17 = (simd_shuffle((body_0), ushort((int(0)))));
            bitmap_0[0U] = _S17;
            uint _S18 = (simd_shuffle((body_0), ushort((int(1)))));
            bitmap_0[1U] = _S18;
            uint _S19 = (simd_shuffle((body_0), ushort((int(2)))));
            bitmap_0[2U] = _S19;
            uint _S20 = (simd_shuffle((body_0), ushort((int(3)))));
            bitmap_0[3U] = _S20;
            uint _S21 = (simd_shuffle((body_0), ushort((int(4)))));
            bitmap_0[4U] = _S21;
            uint _S22 = (simd_shuffle((body_0), ushort((int(5)))));
            bitmap_0[5U] = _S22;
            uint _S23 = (simd_shuffle((body_0), ushort((int(6)))));
            bitmap_0[6U] = _S23;
            uint _S24 = (simd_shuffle((body_0), ushort((int(7)))));
            bitmap_0[7U] = _S24;
            body_0 = posStart_0 + 32U;
        }
        else
        {
            uint _S25 = (_S13 + 32U - 1U) / 32U;
            body_0 = 0U;
            for(;;)
            {
                if(body_0 < _S25)
                {
                }
                else
                {
                    break;
                }
                uint i_0 = body_0 * 32U + t_0;
                if(i_0 < _S13)
                {
                    uint _S26 = load8_0(posStart_0 + i_0, kernelContext_3);
                    eb_0 = _S26;
                }
                else
                {
                    eb_0 = 65535U;
                }
                uint _S27 = eb_0 >> 5U;
                if(_S27 == 0U)
                {
                    excStart_0 = 1U << (eb_0 & 31U);
                }
                else
                {
                    excStart_0 = 0U;
                }
                uint _S28 = simd_or(excStart_0);
                bitmap_0[0U] = (bitmap_0[0U]) | _S28;
                if(_S27 == 1U)
                {
                    rank_0 = 1U << (eb_0 & 31U);
                }
                else
                {
                    rank_0 = 0U;
                }
                uint _S29 = simd_or(rank_0);
                bitmap_0[1U] = (bitmap_0[1U]) | _S29;
                if(_S27 == 2U)
                {
                    off_0 = 1U << (eb_0 & 31U);
                }
                else
                {
                    off_0 = 0U;
                }
                uint _S30 = simd_or(off_0);
                bitmap_0[2U] = (bitmap_0[2U]) | _S30;
                uint _S31;
                if(_S27 == 3U)
                {
                    _S31 = 1U << (eb_0 & 31U);
                }
                else
                {
                    _S31 = 0U;
                }
                uint _S32 = simd_or(_S31);
                bitmap_0[3U] = (bitmap_0[3U]) | _S32;
                uint _S33;
                if(_S27 == 4U)
                {
                    _S33 = 1U << (eb_0 & 31U);
                }
                else
                {
                    _S33 = 0U;
                }
                uint _S34 = simd_or(_S33);
                bitmap_0[4U] = (bitmap_0[4U]) | _S34;
                uint _S35;
                if(_S27 == 5U)
                {
                    _S35 = 1U << (eb_0 & 31U);
                }
                else
                {
                    _S35 = 0U;
                }
                uint _S36 = simd_or(_S35);
                bitmap_0[5U] = (bitmap_0[5U]) | _S36;
                uint _S37;
                if(_S27 == 6U)
                {
                    _S37 = 1U << (eb_0 & 31U);
                }
                else
                {
                    _S37 = 0U;
                }
                uint _S38 = simd_or(_S37);
                bitmap_0[6U] = (bitmap_0[6U]) | _S38;
                uint _S39;
                if(_S27 == 7U)
                {
                    _S39 = 1U << (eb_0 & 31U);
                }
                else
                {
                    _S39 = 0U;
                }
                uint _S40 = simd_or(_S39);
                bitmap_0[7U] = (bitmap_0[7U]) | _S40;
                body_0 = body_0 + 1U;
            }
            body_0 = posStart_0 + _S13;
        }
        uint _S41 = body_0;
        body_0 = body_0 + ((_S13 * eb_1 + 7U) >> 3U);
        eb_0 = eb_1;
        excStart_0 = _S41;
    }
    else
    {
        body_0 = _S14;
        eb_0 = 0U;
        excStart_0 = _S14;
    }
    uint i0_0 = t_0 * 8U;
    uint _S42 = t_0 >> 2U;
    uint _S43 = (t_0 & 3U) * 8U;
    uint _S44 = ((bitmap_0[_S42]) >> _S43) & 255U;
    if(0U < _S42)
    {
        rank_0 = ((uint)popcount((bitmap_0[0U])));
    }
    else
    {
        rank_0 = 0U;
    }
    if(1U < _S42)
    {
        rank_0 = rank_0 + ((uint)popcount((bitmap_0[1U])));
    }
    if(2U < _S42)
    {
        rank_0 = rank_0 + ((uint)popcount((bitmap_0[2U])));
    }
    if(3U < _S42)
    {
        rank_0 = rank_0 + ((uint)popcount((bitmap_0[3U])));
    }
    if(4U < _S42)
    {
        rank_0 = rank_0 + ((uint)popcount((bitmap_0[4U])));
    }
    if(5U < _S42)
    {
        rank_0 = rank_0 + ((uint)popcount((bitmap_0[5U])));
    }
    if(6U < _S42)
    {
        rank_0 = rank_0 + ((uint)popcount((bitmap_0[6U])));
    }
    if(7U < _S42)
    {
        rank_0 = rank_0 + ((uint)popcount((bitmap_0[7U])));
    }
    uint rank_1 = rank_0 + ((uint)popcount(((bitmap_0[_S42]) & (low_mask_0(_S43)))));
    thread array<uint, int(8)> row_1;
    row_1[0U] = 0U;
    row_1[1U] = 0U;
    row_1[2U] = 0U;
    row_1[3U] = 0U;
    row_1[4U] = 0U;
    row_1[5U] = 0U;
    row_1[6U] = 0U;
    row_1[7U] = 0U;
    if(_S12 != 0U)
    {
        uint bitpos_0 = i0_0 / 8U * _S12;
        uint off_1 = bitpos_0 % 16U;
        uint a_3 = body_0 + bitpos_0 / 16U * 16U + i0_0 % 8U * 2U;
        thread array<uint, int(4)> w_1;
        load128_0(a_3, &w_1, kernelContext_3);
        row_1[int(0)] = w_1[int(0)];
        row_1[int(1)] = w_1[int(1)];
        row_1[int(2)] = w_1[int(2)];
        row_1[int(3)] = w_1[int(3)];
        if((off_1 + _S12) > 16U)
        {
            load128_0(a_3 + 16U, &w_1, kernelContext_3);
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
    uint _S45 = low_mask_0(_S12);
    thread array<uint, int(8)> _S46 = row_1;
    uint _S47 = body_word_0(&_S46, 0U);
    thread array<uint, int(8)> _S48 = row_1;
    uint _S49 = body_word_0(&_S48, 8U);
    (*v_0)[0U] = ((_S47 | (_S49 << 16U)) >> off_0) & _S45;
    thread array<uint, int(8)> _S50 = row_1;
    uint _S51 = body_word_0(&_S50, 1U);
    thread array<uint, int(8)> _S52 = row_1;
    uint _S53 = body_word_0(&_S52, 9U);
    (*v_0)[1U] = ((_S51 | (_S53 << 16U)) >> off_0) & _S45;
    thread array<uint, int(8)> _S54 = row_1;
    uint _S55 = body_word_0(&_S54, 2U);
    thread array<uint, int(8)> _S56 = row_1;
    uint _S57 = body_word_0(&_S56, 10U);
    (*v_0)[2U] = ((_S55 | (_S57 << 16U)) >> off_0) & _S45;
    thread array<uint, int(8)> _S58 = row_1;
    uint _S59 = body_word_0(&_S58, 3U);
    thread array<uint, int(8)> _S60 = row_1;
    uint _S61 = body_word_0(&_S60, 11U);
    (*v_0)[3U] = ((_S59 | (_S61 << 16U)) >> off_0) & _S45;
    thread array<uint, int(8)> _S62 = row_1;
    uint _S63 = body_word_0(&_S62, 4U);
    thread array<uint, int(8)> _S64 = row_1;
    uint _S65 = body_word_0(&_S64, 12U);
    (*v_0)[4U] = ((_S63 | (_S65 << 16U)) >> off_0) & _S45;
    thread array<uint, int(8)> _S66 = row_1;
    uint _S67 = body_word_0(&_S66, 5U);
    thread array<uint, int(8)> _S68 = row_1;
    uint _S69 = body_word_0(&_S68, 13U);
    (*v_0)[5U] = ((_S67 | (_S69 << 16U)) >> off_0) & _S45;
    thread array<uint, int(8)> _S70 = row_1;
    uint _S71 = body_word_0(&_S70, 6U);
    thread array<uint, int(8)> _S72 = row_1;
    uint _S73 = body_word_0(&_S72, 14U);
    (*v_0)[6U] = ((_S71 | (_S73 << 16U)) >> off_0) & _S45;
    thread array<uint, int(8)> _S74 = row_1;
    uint _S75 = body_word_0(&_S74, 7U);
    thread array<uint, int(8)> _S76 = row_1;
    uint _S77 = body_word_0(&_S76, 15U);
    (*v_0)[7U] = ((_S75 | (_S77 << 16U)) >> off_0) & _S45;
    if(((_S44 >> 0U) & 1U) != 0U)
    {
        uint bitpos_1 = (rank_1 + ((uint)popcount((_S44 & (low_mask_0(0U)))))) * eb_0;
        uint _S78 = load32_0(excStart_0 + (bitpos_1 >> 3U), kernelContext_3);
        (*v_0)[0U] = ((*v_0)[0U]) | (((_S78 >> (bitpos_1 & 7U)) & (low_mask_0(eb_0))) << _S12);
    }
    if(((_S44 >> 1U) & 1U) != 0U)
    {
        uint bitpos_2 = (rank_1 + ((uint)popcount((_S44 & (low_mask_0(1U)))))) * eb_0;
        uint _S79 = load32_0(excStart_0 + (bitpos_2 >> 3U), kernelContext_3);
        (*v_0)[1U] = ((*v_0)[1U]) | (((_S79 >> (bitpos_2 & 7U)) & (low_mask_0(eb_0))) << _S12);
    }
    if(((_S44 >> 2U) & 1U) != 0U)
    {
        uint bitpos_3 = (rank_1 + ((uint)popcount((_S44 & (low_mask_0(2U)))))) * eb_0;
        uint _S80 = load32_0(excStart_0 + (bitpos_3 >> 3U), kernelContext_3);
        (*v_0)[2U] = ((*v_0)[2U]) | (((_S80 >> (bitpos_3 & 7U)) & (low_mask_0(eb_0))) << _S12);
    }
    if(((_S44 >> 3U) & 1U) != 0U)
    {
        uint bitpos_4 = (rank_1 + ((uint)popcount((_S44 & (low_mask_0(3U)))))) * eb_0;
        uint _S81 = load32_0(excStart_0 + (bitpos_4 >> 3U), kernelContext_3);
        (*v_0)[3U] = ((*v_0)[3U]) | (((_S81 >> (bitpos_4 & 7U)) & (low_mask_0(eb_0))) << _S12);
    }
    if(((_S44 >> 4U) & 1U) != 0U)
    {
        uint bitpos_5 = (rank_1 + ((uint)popcount((_S44 & (low_mask_0(4U)))))) * eb_0;
        uint _S82 = load32_0(excStart_0 + (bitpos_5 >> 3U), kernelContext_3);
        (*v_0)[4U] = ((*v_0)[4U]) | (((_S82 >> (bitpos_5 & 7U)) & (low_mask_0(eb_0))) << _S12);
    }
    if(((_S44 >> 5U) & 1U) != 0U)
    {
        uint bitpos_6 = (rank_1 + ((uint)popcount((_S44 & (low_mask_0(5U)))))) * eb_0;
        uint _S83 = load32_0(excStart_0 + (bitpos_6 >> 3U), kernelContext_3);
        (*v_0)[5U] = ((*v_0)[5U]) | (((_S83 >> (bitpos_6 & 7U)) & (low_mask_0(eb_0))) << _S12);
    }
    if(((_S44 >> 6U) & 1U) != 0U)
    {
        uint bitpos_7 = (rank_1 + ((uint)popcount((_S44 & (low_mask_0(6U)))))) * eb_0;
        uint _S84 = load32_0(excStart_0 + (bitpos_7 >> 3U), kernelContext_3);
        (*v_0)[6U] = ((*v_0)[6U]) | (((_S84 >> (bitpos_7 & 7U)) & (low_mask_0(eb_0))) << _S12);
    }
    if(((_S44 >> 7U) & 1U) != 0U)
    {
        uint bitpos_8 = (rank_1 + ((uint)popcount((_S44 & (low_mask_0(7U)))))) * eb_0;
        uint _S85 = load32_0(excStart_0 + (bitpos_8 >> 3U), kernelContext_3);
        (*v_0)[7U] = ((*v_0)[7U]) | (((_S85 >> (bitpos_8 & 7U)) & (low_mask_0(eb_0))) << _S12);
    }
    return;
}

bool aligned_run_0(uint elt_0)
{
    return ((elt_0 * 2U) & 15U) == 0U;
}

void store_run_0(uint elt_1, const array<uint, int(8)> thread* v_1, KernelContext_0 thread* kernelContext_4)
{
    uint _S86 = elt_1 * 2U;
    uint _S87 = (((*v_1)[int(2)]) & 65535U) | (((*v_1)[int(3)]) << 16U);
    uint _S88 = (((*v_1)[int(4)]) & 65535U) | (((*v_1)[int(5)]) << 16U);
    uint _S89 = (((*v_1)[int(6)]) & 65535U) | (((*v_1)[int(7)]) << 16U);
    kernelContext_4->outputBytes_0[(_S86)>>2] = as_type<uint32_t>((((*v_1)[int(0)]) & 65535U) | (((*v_1)[int(1)]) << 16U));
    kernelContext_4->outputBytes_0[(_S86 + 4U)>>2] = as_type<uint32_t>(_S87);
    kernelContext_4->outputBytes_0[(_S86 + 8U)>>2] = as_type<uint32_t>(_S88);
    kernelContext_4->outputBytes_0[(_S86 + 12U)>>2] = as_type<uint32_t>(_S89);
    return;
}

[[kernel]] void unpack_blocks(uint3 group_0 [[threadgroup_position_in_grid]], uint3 thread_0 [[thread_position_in_threadgroup]], block_task_0 device* blocks_1 [[buffer(3)]], uint32_t device* payload_1 [[buffer(0)]], uint32_t device* outputBytes_1 [[buffer(2)]], ushort device* output_1 [[buffer(1)]])
{
    thread KernelContext_0 kernelContext_5;
    (&kernelContext_5)->blocks_0 = blocks_1;
    (&kernelContext_5)->payload_0 = payload_1;
    (&kernelContext_5)->outputBytes_0 = outputBytes_1;
    (&kernelContext_5)->output_0 = output_1;
    uint _S90 = thread_0.x;
    uint t_1 = _S90 % 32U;
    block_task_0 task_0 = blocks_1[group_0.x * 4U + _S90 / 32U];
    thread array<uint, int(8)> v_2;
    pfor_lane_0(task_0.payOff_0, t_1, &v_2, &kernelContext_5);
    uint i0_1 = t_1 * 8U;
    uint elt_2 = task_0.outBase_0 + i0_1;
    bool _S91;
    if((i0_1 + 8U) <= (task_0.count_0))
    {
        _S91 = aligned_run_0(elt_2);
    }
    else
    {
        _S91 = false;
    }
    if(_S91)
    {
        thread array<uint, int(8)> _S92 = v_2;
        store_run_0(elt_2, &_S92, &kernelContext_5);
    }
    else
    {
        if(i0_1 < (task_0.count_0))
        {
            *((&kernelContext_5)->output_0+elt_2) = ushort(v_2[0U]);
        }
        if((i0_1 + 1U) < (task_0.count_0))
        {
            *((&kernelContext_5)->output_0+(elt_2 + 1U)) = ushort(v_2[1U]);
        }
        if((i0_1 + 2U) < (task_0.count_0))
        {
            *((&kernelContext_5)->output_0+(elt_2 + 2U)) = ushort(v_2[2U]);
        }
        if((i0_1 + 3U) < (task_0.count_0))
        {
            *((&kernelContext_5)->output_0+(elt_2 + 3U)) = ushort(v_2[3U]);
        }
        if((i0_1 + 4U) < (task_0.count_0))
        {
            *((&kernelContext_5)->output_0+(elt_2 + 4U)) = ushort(v_2[4U]);
        }
        if((i0_1 + 5U) < (task_0.count_0))
        {
            *((&kernelContext_5)->output_0+(elt_2 + 5U)) = ushort(v_2[5U]);
        }
        if((i0_1 + 6U) < (task_0.count_0))
        {
            *((&kernelContext_5)->output_0+(elt_2 + 6U)) = ushort(v_2[6U]);
        }
        if((i0_1 + 7U) < (task_0.count_0))
        {
            *((&kernelContext_5)->output_0+(elt_2 + 7U)) = ushort(v_2[7U]);
        }
    }
    return;
}

