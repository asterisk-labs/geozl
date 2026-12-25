#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
struct zs_CheckChecksums_Consts_0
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
    zs_CheckChecksums_Consts_0 device* ZsConsts_0;
    uint device* ZsFrameInfo_0;
    uint device* ZsFrameStatus_0;
    zs_Range_0 device* ZsUnCompressedFramesRefs_0;
    uint device* ZsUnCompressedFramesData_0;
    zs_Range_0 device* ZsFramesRefs_0;
    uint device* ZsCompressedData_0;
    array<ulong, int(32)> threadgroup* zs_Sum_0;
};

uint zs_Content32_0(uint pos_0, KernelContext_0 thread* kernelContext_0)
{
    uint shift_0 = (pos_0 & 3U) * 8U;
    uint _S1 = pos_0 >> 2U;
    uint low_0 = kernelContext_0->ZsUnCompressedFramesData_0[_S1];
    if(shift_0 == 0U)
    {
        return low_0;
    }
    return (low_0 >> shift_0) | (kernelContext_0->ZsUnCompressedFramesData_0[_S1 + 1U] << (32U - shift_0));
}

uint zs_Content32_1(uint pos_1, KernelContext_0 thread* kernelContext_1)
{
    uint shift_1 = (pos_1 & 3U) * 8U;
    uint _S2 = pos_1 >> 2U;
    uint low_1 = kernelContext_1->ZsUnCompressedFramesData_0[_S2];
    if(shift_1 == 0U)
    {
        return low_1;
    }
    return (low_1 >> shift_1) | (kernelContext_1->ZsUnCompressedFramesData_0[_S2 + 1U] << (32U - shift_1));
}

ulong zs_Content64_0(uint pos_2, KernelContext_0 thread* kernelContext_2)
{
    uint _S3 = zs_Content32_1(pos_2, kernelContext_2);
    ulong _S4 = ulong(_S3);
    uint _S5 = zs_Content32_1(pos_2 + 4U, kernelContext_2);
    return _S4 | (ulong(_S5) << 32U);
}

ulong zs_Turn_0(ulong x_0, uint bits_0)
{
    return (x_0 << bits_0) | (x_0 >> (64U - bits_0));
}

ulong zs_Round_0(ulong sum_0, ulong word_0)
{
    return zs_Turn_0(sum_0 + word_0 * 14029467366897019727ULL, 31U) * 11400714785074694791ULL;
}

[[kernel]] void CheckChecksums(uint3 sv_groupthreadid_0 [[thread_position_in_threadgroup]], uint3 group_0 [[threadgroup_position_in_grid]], zs_CheckChecksums_Consts_0 device* ZsConsts_1 [[buffer(6)]], uint device* ZsFrameInfo_1 [[buffer(4)]], uint device* ZsFrameStatus_1 [[buffer(5)]], zs_Range_0 device* ZsUnCompressedFramesRefs_1 [[buffer(3)]], uint device* ZsUnCompressedFramesData_1 [[buffer(2)]], zs_Range_0 device* ZsFramesRefs_1 [[buffer(1)]], uint device* ZsCompressedData_1 [[buffer(0)]])
{
    thread KernelContext_0 kernelContext_3;
    (&kernelContext_3)->ZsConsts_0 = ZsConsts_1;
    (&kernelContext_3)->ZsFrameInfo_0 = ZsFrameInfo_1;
    (&kernelContext_3)->ZsFrameStatus_0 = ZsFrameStatus_1;
    (&kernelContext_3)->ZsUnCompressedFramesRefs_0 = ZsUnCompressedFramesRefs_1;
    (&kernelContext_3)->ZsUnCompressedFramesData_0 = ZsUnCompressedFramesData_1;
    (&kernelContext_3)->ZsFramesRefs_0 = ZsFramesRefs_1;
    (&kernelContext_3)->ZsCompressedData_0 = ZsCompressedData_1;
    threadgroup array<ulong, int(32)> zs_Sum_1;
    (&kernelContext_3)->zs_Sum_0 = &zs_Sum_1;
    uint sv_groupindex_0 = (sv_groupthreadid_0[int(2)] + sv_groupthreadid_0[int(1)]) * 32U + sv_groupthreadid_0[int(0)];
    uint frame_0 = group_0.x * 8U + (sv_groupindex_0 >> 2U);
    uint part_0 = sv_groupindex_0 & 3U;
    bool busy_0;
    if(frame_0 < (ZsConsts_1[int(0)].frameCount_0))
    {
        if(((&kernelContext_3)->ZsFrameInfo_0[frame_0] & 2147483648U) != 0U)
        {
            busy_0 = (*((&kernelContext_3)->ZsFrameStatus_0+frame_0)) == 0U;
        }
        else
        {
            busy_0 = false;
        }
    }
    else
    {
        busy_0 = false;
    }
    uint end_0;
    uint pos_3;
    if(busy_0)
    {
        zs_Range_0 _S6 = (&kernelContext_3)->ZsUnCompressedFramesRefs_0[frame_0];
        end_0 = _S6.offs_0 + (&kernelContext_3)->ZsUnCompressedFramesRefs_0[frame_0].size_0;
        pos_3 = _S6.offs_0;
    }
    else
    {
        end_0 = 0U;
        pos_3 = 0U;
    }
    uint size_1 = end_0 - pos_3;
    uint stripes_0 = pos_3 + (size_1 & 4294967264U);
    bool _S7 = part_0 == 0U;
    ulong sum_1;
    if(_S7)
    {
        sum_1 = 6983438078262162902ULL;
    }
    else
    {
        sum_1 = 0ULL;
    }
    if(part_0 == 1U)
    {
        sum_1 = 14029467366897019727ULL;
    }
    if(part_0 == 3U)
    {
        sum_1 = 7046029288634856825ULL;
    }
    uint at_0 = pos_3 + part_0 * 8U;
    for(;;)
    {
        if(at_0 < stripes_0)
        {
        }
        else
        {
            break;
        }
        ulong _S8 = zs_Content64_0(at_0, &kernelContext_3);
        ulong _S9 = zs_Round_0(sum_1, _S8);
        uint at_1 = at_0 + 32U;
        sum_1 = _S9;
        at_0 = at_1;
    }
    (*(&kernelContext_3)->zs_Sum_0)[sv_groupindex_0] = sum_1;
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(busy_0)
    {
        busy_0 = _S7;
    }
    else
    {
        busy_0 = false;
    }
    if(busy_0)
    {
        uint stored_0;
        ulong hash_0;
        if(size_1 >= 32U)
        {
            ulong _S10 = zs_Turn_0((*(&kernelContext_3)->zs_Sum_0)[sv_groupindex_0], 1U) + zs_Turn_0((*(&kernelContext_3)->zs_Sum_0)[sv_groupindex_0 + 1U], 7U) + zs_Turn_0((*(&kernelContext_3)->zs_Sum_0)[sv_groupindex_0 + 2U], 12U) + zs_Turn_0((*(&kernelContext_3)->zs_Sum_0)[sv_groupindex_0 + 3U], 18U);
            stored_0 = 0U;
            hash_0 = _S10;
            for(;;)
            {
                if(stored_0 < 4U)
                {
                }
                else
                {
                    break;
                }
                ulong _S11 = (hash_0 ^ (zs_Round_0(0ULL, (*(&kernelContext_3)->zs_Sum_0)[sv_groupindex_0 + stored_0]))) * 11400714785074694791ULL + 9650029242287828579ULL;
                stored_0 = stored_0 + 1U;
                hash_0 = _S11;
            }
        }
        else
        {
            hash_0 = 2870177450012600261ULL;
        }
        ulong hash_1 = hash_0 + ulong(size_1);
        pos_3 = stripes_0;
        hash_0 = hash_1;
        for(;;)
        {
            uint _S12 = pos_3 + 8U;
            if(_S12 <= end_0)
            {
            }
            else
            {
                break;
            }
            ulong _S13 = zs_Content64_0(pos_3, &kernelContext_3);
            ulong _S14 = zs_Turn_0(hash_0 ^ (zs_Round_0(0ULL, _S13)), 27U) * 11400714785074694791ULL + 9650029242287828579ULL;
            pos_3 = _S12;
            hash_0 = _S14;
        }
        uint _S15 = pos_3 + 4U;
        if(_S15 <= end_0)
        {
            uint _S16 = zs_Content32_0(pos_3, &kernelContext_3);
            ulong _S17 = zs_Turn_0(hash_0 ^ (ulong(_S16) * 11400714785074694791ULL), 23U) * 14029467366897019727ULL + 1609587929392839161ULL;
            pos_3 = _S15;
            hash_0 = _S17;
        }
        for(;;)
        {
            if(pos_3 < end_0)
            {
            }
            else
            {
                break;
            }
            ulong _S18 = zs_Turn_0(hash_0 ^ (ulong(((&kernelContext_3)->ZsUnCompressedFramesData_0[pos_3 >> 2U] >> ((pos_3 & 3U) * 8U)) & 255U) * 2870177450012600261ULL), 11U) * 11400714785074694791ULL;
            pos_3 = pos_3 + 1U;
            hash_0 = _S18;
        }
        ulong hash_2 = (hash_0 ^ (hash_0 >> 33U)) * 14029467366897019727ULL;
        ulong hash_3 = (hash_2 ^ (hash_2 >> 29U)) * 1609587929392839161ULL;
        ulong hash_4 = hash_3 ^ (hash_3 >> 32U);
        uint last_0 = (&kernelContext_3)->ZsFramesRefs_0[frame_0].offs_0 + (&kernelContext_3)->ZsFramesRefs_0[frame_0].size_0 - 4U;
        uint shift_2 = (last_0 & 3U) * 8U;
        uint _S19 = last_0 >> 2U;
        uint stored_1 = (&kernelContext_3)->ZsCompressedData_0[_S19] >> shift_2;
        if(shift_2 != 0U)
        {
            stored_0 = stored_1 | ((&kernelContext_3)->ZsCompressedData_0[_S19 + 1U] << (32U - shift_2));
        }
        else
        {
            stored_0 = stored_1;
        }
        if(uint(hash_4) != stored_0)
        {
            *((&kernelContext_3)->ZsFrameStatus_0+frame_0) = 2692349979U;
        }
    }
    return;
}

