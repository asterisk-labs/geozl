#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
uint firstbithigh_0(uint value_0)
{
    if(value_0 == 0U)
    {
        return 4294967295U;
    }
    uint _S1 = clz(value_0);
    return 31U - _S1;
}

uint zs_Load_0(uint device* data_0, uint pos_0)
{
    uint shift_0 = (pos_0 & 3U) * 8U;
    uint _S2 = pos_0 >> 2U;
    uint low_0 = data_0[_S2];
    if(shift_0 == 0U)
    {
        return low_0;
    }
    return (low_0 >> shift_0) | (data_0[_S2 + 1U] << (32U - shift_0));
}

uint zs_Byte_0(uint device* data_1, uint pos_1)
{
    return (data_1[pos_1 >> 2U] >> ((pos_1 & 3U) * 8U)) & 255U;
}

uint zs_BlockLimit_0(uint content_0)
{
    return 16U + (content_0 >> 9U);
}

uint zs_HighBit_0(uint x_0)
{
    return firstbithigh_0(x_0);
}

struct zs_CheckFrames_Consts_0
{
    uint frameCount_0;
};

struct zs_Range_0
{
    uint offs_0;
    uint size_0;
};

struct KernelContext_0
{
    zs_CheckFrames_Consts_0 device* ZsConsts_0;
    zs_Range_0 device* ZsFramesRefs_0;
    zs_Range_0 device* ZsUnCompressedFramesRefs_0;
    uint device* ZsFrameStatus_0;
    uint device* ZsCompressedData_0;
    uint device* ZsFrameInfo_0;
    array<uint, int(2048)> threadgroup* zs_Count_0;
    array<uint, int(2048)> threadgroup* zs_Cell_0;
};

uint zs_FseHeader_0(uint device* data_2, uint thread* pos_2, uint end_0, uint logMax_0, uint symbolMax_0, uint base_0, bool keep_0, KernelContext_0 thread* kernelContext_0)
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
        uint _S3 = width_0 - 1U;
        uint half_0 = 1U << _S3;
        uint _S4 = 2U * half_0;
        uint spare_0 = _S4 - 2U - remain_0;
        uint value_1 = ((zs_Load_0(data_2, *pos_2)) >> bit_0) & (_S4 - 1U);
        uint _S5 = value_1 & (half_0 - 1U);
        uint bit_1;
        uint value_2;
        if(_S5 < spare_0)
        {
            bit_1 = bit_0 + _S3;
            value_2 = _S5;
        }
        else
        {
            if(value_1 >= half_0)
            {
                bit_1 = value_1 - spare_0;
            }
            else
            {
                bit_1 = value_1;
            }
            uint _S6 = bit_1;
            bit_1 = bit_0 + width_0;
            value_2 = _S6;
        }
        uint _S7 = *pos_2 + (bit_1 >> 3U);
        *pos_2 = _S7;
        uint bit_2 = bit_1 & 7U;
        uint _S8;
        if(bit_2 > 0U)
        {
            _S8 = 1U;
        }
        else
        {
            _S8 = 0U;
        }
        if((_S7 + _S8) > end_0)
        {
            return 0U;
        }
        bool _S9 = value_2 == 0U;
        uint cells_0;
        if(_S9)
        {
            cells_0 = 1U;
        }
        else
        {
            cells_0 = value_2 - 1U;
        }
        uint run_0;
        if(keep_0)
        {
            if(_S9)
            {
                run_0 = 65535U;
            }
            else
            {
                run_0 = cells_0;
            }
            (*kernelContext_0->zs_Count_0)[base_0 + symbol_0] = run_0;
        }
        uint remain_1 = remain_0 - cells_0;
        uint symbol_1 = symbol_0 + 1U;
        if(value_2 == 1U)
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
                uint _S10 = *pos_2 + (bit_4 >> 3U);
                *pos_2 = _S10;
                uint bit_5 = bit_4 & 7U;
                uint _S11;
                if(bit_5 > 0U)
                {
                    _S11 = 1U;
                }
                else
                {
                    _S11 = 0U;
                }
                if((_S10 + _S11) > end_0)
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

void zs_FseBuild_0(uint log_1, uint base_1, KernelContext_0 thread* kernelContext_1)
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
        if(((*kernelContext_1->zs_Count_0)[base_1 + s_0]) == 65535U)
        {
            uint free_1 = free_0 - 1U;
            (*kernelContext_1->zs_Cell_0)[base_1 + free_1] = s_0;
            free_0 = free_1;
        }
        s_0 = s_0 + 1U;
    }
    uint _S12 = (size_1 >> 1U) + (size_1 >> 3U) + 3U;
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
        if(((*kernelContext_1->zs_Count_0)[base_1 + s_0]) == 65535U)
        {
            (*kernelContext_1->zs_Count_0)[base_1 + s_0] = 1U;
            s_0 = s_0 + 1U;
            continue;
        }
        uint i_0 = (*kernelContext_1->zs_Count_0)[base_1 + s_0];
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
            (*kernelContext_1->zs_Cell_0)[base_1 + cell_1] = s_0;
            uint _S13 = size_1 - 1U;
            cell_1 = (cell_1 + _S12) & _S13;
            for(;;)
            {
                if(cell_1 >= free_0)
                {
                }
                else
                {
                    break;
                }
                cell_1 = (cell_1 + _S12) & _S13;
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
        uint s_1 = (*kernelContext_1->zs_Cell_0)[base_1 + cell_0];
        uint next_0 = (*kernelContext_1->zs_Count_0)[base_1 + (*kernelContext_1->zs_Cell_0)[base_1 + cell_0]];
        (*kernelContext_1->zs_Count_0)[base_1 + (*kernelContext_1->zs_Cell_0)[base_1 + cell_0]] = (*kernelContext_1->zs_Count_0)[base_1 + (*kernelContext_1->zs_Cell_0)[base_1 + cell_0]] + 1U;
        uint bits_0 = log_1 - zs_HighBit_0(next_0);
        (*kernelContext_1->zs_Cell_0)[base_1 + cell_0] = (s_1 | (bits_0 << 8U)) | (((next_0 << bits_0) - size_1) << 16U);
        cell_0 = cell_0 + 1U;
    }
    return;
}

bool zs_CheckTree_0(uint device* data_3, uint thread* pos_3, uint end_1, uint lane_0, KernelContext_0 thread* kernelContext_2)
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
            uint _S14 = zs_Byte_0(data_3, *pos_3 + (i_1 >> 1U));
            if((i_1 & 1U) != 0U)
            {
                symbolMax_1 = 0U;
            }
            else
            {
                symbolMax_1 = 4U;
            }
            uint weight_0 = (_S14 >> symbolMax_1) & 15U;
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
            (*kernelContext_2->zs_Count_0)[base_2 + i_1] = 0U;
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
        uint _S15 = zs_FseHeader_0(data_3, pos_3, stop_0, 6U, symbolMax_1, base_2, true, kernelContext_2);
        if(_S15 == 0U)
        {
            return false;
        }
        zs_FseBuild_0(_S15, base_2, kernelContext_2);
        if((*pos_3) >= stop_0)
        {
            return false;
        }
        uint _S16 = stop_0 - 1U;
        uint last_0 = zs_Byte_0(data_3, _S16);
        if(last_0 == 0U)
        {
            return false;
        }
        uint left_0 = (_S16 - *pos_3) * 8U + zs_HighBit_0(last_0);
        if(left_0 < (2U * _S15))
        {
            return false;
        }
        uint left_1 = left_0 - _S15;
        uint _S17 = (1U << _S15) - 1U;
        uint _S18 = ((zs_Load_0(data_3, *pos_3 + (left_1 >> 3U))) >> (left_1 & 7U)) & _S17;
        uint left_2 = left_1 - _S15;
        uint _S19 = ((zs_Load_0(data_3, *pos_3 + (left_2 >> 3U))) >> (left_2 & 7U)) & _S17;
        more_0 = true;
        state_0 = _S18;
        uint other_0 = _S19;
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
            uint cell_2 = (*kernelContext_2->zs_Cell_0)[base_2 + state_0];
            uint weight_1 = ((*kernelContext_2->zs_Cell_0)[base_2 + state_0]) & 255U;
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
                uint weight_2 = ((*kernelContext_2->zs_Cell_0)[base_2 + other_0]) & 255U;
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
                uint _S20 = (cell_2 >> 16U) + (((zs_Load_0(data_3, *pos_3 + (left_4 >> 3U))) >> (left_4 & 7U)) & ((1U << bits_1) - 1U));
                state_0 = other_0;
                other_0 = _S20;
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

uint zs_CheckBlock_0(uint device* data_4, uint pos_4, uint end_2, uint blockMax_0, uint lane_1, uint thread* seen_0, uint thread* size_2, KernelContext_0 thread* kernelContext_3)
{
    thread uint _S21 = pos_4;
    uint head_0 = zs_Load_0(data_4, pos_4);
    uint type_0 = head_0 & 3U;
    uint format_0 = (head_0 >> 2U) & 3U;
    uint literals_0;
    uint count_3;
    uint field_0;
    bool _S22;
    if(type_0 < 2U)
    {
        uint _S23 = (head_0 >> 3U) & 31U;
        if(format_0 == 1U)
        {
            literals_0 = (head_0 >> 4U) & 4095U;
            count_3 = 2U;
        }
        else
        {
            literals_0 = _S23;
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
        if(bytes_1 > (end_2 - _S21))
        {
            return 2692349972U;
        }
        _S21 = _S21 + bytes_1;
    }
    else
    {
        uint _S24 = (head_0 >> 14U) & 1023U;
        uint _S25 = head_0 >> 4U;
        uint _S26 = _S25 & 1023U;
        if(format_0 == 2U)
        {
            uint _S27 = head_0 >> 18U;
            literals_0 = _S25 & 16383U;
            count_3 = 4U;
            field_0 = _S27;
        }
        else
        {
            literals_0 = _S26;
            count_3 = 3U;
            field_0 = _S24;
        }
        if(format_0 == 3U)
        {
            uint _S28 = (head_0 >> 22U) | ((zs_Byte_0(data_4, _S21 + 4U)) << 10U);
            literals_0 = _S25 & 262143U;
            count_3 = 5U;
            field_0 = _S28;
        }
        if(literals_0 > blockMax_0)
        {
            _S22 = true;
        }
        else
        {
            _S22 = (count_3 + field_0) > (end_2 - _S21);
        }
        if(_S22)
        {
            return 2692349972U;
        }
        uint _S29 = _S21 + count_3;
        _S21 = _S29;
        uint stop_1 = _S29 + field_0;
        if(type_0 == 2U)
        {
            bool _S30 = zs_CheckTree_0(data_4, &_S21, stop_1, lane_1, kernelContext_3);
            if(!_S30)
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
        if(_S21 >= stop_1)
        {
            _S22 = true;
        }
        else
        {
            _S22 = (zs_Byte_0(data_4, stop_1 - 1U)) == 0U;
        }
        if(_S22)
        {
            return 2692349972U;
        }
        if(format_0 != 0U)
        {
            if(literals_0 < 6U)
            {
                _S22 = true;
            }
            else
            {
                _S22 = (stop_1 - _S21) < 10U;
            }
            if(_S22)
            {
                return 2692349972U;
            }
            uint jump_0 = zs_Load_0(data_4, _S21);
            uint end0_0 = jump_0 & 65535U;
            uint end1_0 = end0_0 + (jump_0 >> 16U);
            uint end2_0 = end1_0 + ((zs_Load_0(data_4, _S21 + 4U)) & 65535U);
            _S21 = _S21 + 6U;
            if(end0_0 == 0U)
            {
                _S22 = true;
            }
            else
            {
                _S22 = end1_0 == end0_0;
            }
            if(_S22)
            {
                _S22 = true;
            }
            else
            {
                _S22 = end2_0 == end1_0;
            }
            if(_S22)
            {
                _S22 = true;
            }
            else
            {
                _S22 = end2_0 >= (stop_1 - _S21);
            }
            if(_S22)
            {
                return 2692349972U;
            }
            if((zs_Byte_0(data_4, _S21 + end0_0 - 1U)) == 0U)
            {
                _S22 = true;
            }
            else
            {
                _S22 = (zs_Byte_0(data_4, _S21 + end1_0 - 1U)) == 0U;
            }
            if(_S22)
            {
                _S22 = true;
            }
            else
            {
                _S22 = (zs_Byte_0(data_4, _S21 + end2_0 - 1U)) == 0U;
            }
            if(_S22)
            {
                return 2692349972U;
            }
        }
        _S21 = stop_1;
        *seen_0 = (*seen_0) | 1U;
    }
    if(_S21 >= end_2)
    {
        return 2692349974U;
    }
    uint count_4 = zs_Byte_0(data_4, _S21);
    _S21 = _S21 + 1U;
    if(count_4 == 255U)
    {
        if((end_2 - _S21) < 2U)
        {
            return 2692349974U;
        }
        uint _S31 = 32512U + ((zs_Load_0(data_4, _S21)) & 65535U);
        _S21 = _S21 + 2U;
        count_3 = _S31;
    }
    else
    {
        if(count_4 >= 128U)
        {
            if(_S21 >= end_2)
            {
                return 2692349974U;
            }
            uint _S32 = ((count_4 - 128U) << 8U) + zs_Byte_0(data_4, _S21);
            _S21 = _S21 + 1U;
            count_3 = _S32;
        }
        else
        {
            count_3 = count_4;
        }
    }
    uint _S33 = literals_0 + 3U * count_3;
    *size_2 = _S33;
    if(_S33 > blockMax_0)
    {
        return 2692349974U;
    }
    if(count_3 == 0U)
    {
        if(_S21 == end_2)
        {
            literals_0 = 0U;
        }
        else
        {
            literals_0 = 2692349974U;
        }
        return literals_0;
    }
    if(_S21 >= end_2)
    {
        return 2692349974U;
    }
    uint modes_0 = zs_Byte_0(data_4, _S21);
    _S21 = _S21 + 1U;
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
            if(_S21 >= end_2)
            {
                _S22 = true;
            }
            else
            {
                _S22 = (zs_Byte_0(data_4, _S21)) >= symbolMax_2;
            }
            if(_S22)
            {
                return 2692349975U;
            }
            _S21 = _S21 + 1U;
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
            uint _S34 = zs_FseHeader_0(data_4, &_S21, end_2, literals_0, symbolMax_2, 0U, false, kernelContext_3);
            _S22 = _S34 == 0U;
        }
        else
        {
            _S22 = false;
        }
        if(_S22)
        {
            return 2692349975U;
        }
        bool _S35;
        if(mode_0 == 3U)
        {
            _S35 = ((*seen_0) & 2U) == 0U;
        }
        else
        {
            _S35 = false;
        }
        if(_S35)
        {
            return 2692349975U;
        }
        field_0 = field_0 + 1U;
    }
    if(_S21 >= end_2)
    {
        _S22 = true;
    }
    else
    {
        _S22 = (zs_Byte_0(data_4, end_2 - 1U)) == 0U;
    }
    if(_S22)
    {
        return 2692349974U;
    }
    *seen_0 = (*seen_0) | 2U;
    return 0U;
}

uint zs_CheckFrame_0(uint device* data_5, uint pos_5, uint end_3, uint content_1, uint lane_2, uint thread* info_0, KernelContext_0 thread* kernelContext_4)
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
        uint _S36 = sizeBytes_0 + 8U;
        if(skip_0 > (end_3 - _S36))
        {
            return 2692349968U;
        }
        uint _S37 = _S36 + skip_0;
        if((end_3 - _S37) < 4U)
        {
            return 2692349953U;
        }
        magic_0 = zs_Load_0(data_5, _S37);
        sizeBytes_0 = _S37;
    }
    if(magic_0 != 4247762216U)
    {
        return 2692349953U;
    }
    uint _S38 = sizeBytes_0 + 4U;
    if(_S38 >= end_3)
    {
        return 2692349968U;
    }
    uint descriptor_0 = zs_Byte_0(data_5, _S38);
    uint _S39 = _S38 + 1U;
    if((descriptor_0 & 8U) != 0U)
    {
        return 2692349954U;
    }
    bool single_0 = (descriptor_0 & 32U) != 0U;
    uint idBytes_0 = (1U << (descriptor_0 & 3U)) >> 1U;
    uint _S40 = descriptor_0 >> 6U;
    if(_S40 != 0U)
    {
        sizeBytes_0 = 1U << _S40;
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
    uint _S41 = end_3 - _S39;
    if(single_0)
    {
        magic_0 = 0U;
    }
    else
    {
        magic_0 = 1U;
    }
    if(_S41 < (magic_0 + idBytes_0 + sizeBytes_0))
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
        uint window_0 = zs_Byte_0(data_5, _S39);
        uint exponent_0 = window_0 >> 3U;
        uint _S42 = _S39 + 1U;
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
        magic_0 = _S42;
    }
    else
    {
        blockMax_1 = magic_0;
        magic_0 = _S39;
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
        uint _S43 = magic_0 + 1U;
        i_2 = i_2 + 1U;
        magic_0 = _S43;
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
    uint _S44 = zs_BlockLimit_0(content_1);
    thread uint seen_1 = 0U;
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
        uint _S45 = magic_0 + 3U;
        bool _S46 = (head_1 & 1U) != 0U;
        bool _S47;
        if(type_1 == 3U)
        {
            _S47 = true;
        }
        else
        {
            _S47 = packed_0 > blockMax_1;
        }
        if(_S47)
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
        if(bytes_2 > (end_3 - _S45))
        {
            return 2692349968U;
        }
        uint blocks_1 = blocks_0 + 1U;
        if(blocks_1 > _S44)
        {
            return 2692349971U;
        }
        thread uint size_4 = packed_0;
        if(type_1 == 2U)
        {
            uint _S48 = zs_CheckBlock_0(data_5, _S45, _S45 + packed_0, blockMax_1, lane_2, &seen_1, &size_4, kernelContext_4);
            if(_S48 != 0U)
            {
                return _S48;
            }
        }
        uint _S49 = _S45 + bytes_2;
        if(size_4 > (content_1 - total_0))
        {
            return 2692349969U;
        }
        uint total_1 = total_0 + size_4;
        last_1 = _S46;
        magic_0 = _S49;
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
    uint _S50 = end_3 - magic_0;
    if(checksum_0)
    {
        magic_0 = 4U;
    }
    else
    {
        magic_0 = 0U;
    }
    if(_S50 == magic_0)
    {
        magic_0 = 0U;
    }
    else
    {
        magic_0 = 2692349968U;
    }
    return magic_0;
}

[[kernel]] void CheckFrames(uint3 sv_groupthreadid_0 [[thread_position_in_threadgroup]], uint3 id_0 [[thread_position_in_grid]], zs_CheckFrames_Consts_0 device* ZsConsts_1 [[buffer(5)]], zs_Range_0 device* ZsFramesRefs_1 [[buffer(1)]], zs_Range_0 device* ZsUnCompressedFramesRefs_1 [[buffer(2)]], uint device* ZsFrameStatus_1 [[buffer(3)]], uint device* ZsCompressedData_1 [[buffer(0)]], uint device* ZsFrameInfo_1 [[buffer(4)]])
{
    thread KernelContext_0 kernelContext_5;
    (&kernelContext_5)->ZsConsts_0 = ZsConsts_1;
    (&kernelContext_5)->ZsFramesRefs_0 = ZsFramesRefs_1;
    (&kernelContext_5)->ZsUnCompressedFramesRefs_0 = ZsUnCompressedFramesRefs_1;
    (&kernelContext_5)->ZsFrameStatus_0 = ZsFrameStatus_1;
    (&kernelContext_5)->ZsCompressedData_0 = ZsCompressedData_1;
    (&kernelContext_5)->ZsFrameInfo_0 = ZsFrameInfo_1;
    threadgroup array<uint, int(2048)> zs_Count_1;
    (&kernelContext_5)->zs_Count_0 = &zs_Count_1;
    threadgroup array<uint, int(2048)> zs_Cell_1;
    (&kernelContext_5)->zs_Cell_0 = &zs_Cell_1;
    uint sv_groupindex_0 = (sv_groupthreadid_0[int(2)] + sv_groupthreadid_0[int(1)]) * 32U + sv_groupthreadid_0[int(0)];
    uint frame_0 = id_0.x;
    if(frame_0 < (ZsConsts_1[int(0)].frameCount_0))
    {
        zs_Range_0 packed_1 = (&kernelContext_5)->ZsFramesRefs_0[frame_0];
        uint device* _S51 = (&kernelContext_5)->ZsFrameStatus_0+frame_0;
        thread uint info_1;
        uint _S52 = zs_CheckFrame_0((&kernelContext_5)->ZsCompressedData_0, packed_1.offs_0, packed_1.offs_0 + packed_1.size_0, (&kernelContext_5)->ZsUnCompressedFramesRefs_0[frame_0].size_0, sv_groupindex_0, &info_1, &kernelContext_5);
        *_S51 = _S52;
        *((&kernelContext_5)->ZsFrameInfo_0+frame_0) = info_1;
    }
    return;
}

