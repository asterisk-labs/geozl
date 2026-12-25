#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
uint zstdgpu_ConvertTo32BitGroupId_0(uint2 groupId_0, uint tgOffset_0)
{
    return tgOffset_0 + (((groupId_0.y) << 15U) + groupId_0.x);
}

uint4 WaveActiveBallot_0(bool condition_0)
{
    ulong _S1 = (uint64_t(simd_ballot((condition_0))));
    return uint4(uint(_S1 & 4294967295ULL), uint(_S1 >> 32U), 0U, 0U);
}

struct zstdgpu_PropagateFseIndex_Consts_0
{
    uint tgOffset_1;
    uint workItemCount_0;
};

struct KernelContext_0
{
    uint device* ZstdInOutFseIds_0;
    uint device* ZstdInOutFseIndexLookback_0;
    zstdgpu_PropagateFseIndex_Consts_0 device* ZstdConstants_PropagateFseIndex_Buffer_0;
    uint _S2;
    uint _S3;
};

uint _WaveCountBits_0(uint4 value_0, KernelContext_0 thread* kernelContext_0)
{
    switch((kernelContext_0->_S2 - 1U) / 32U)
    {
    case 0U:
    default:
        {
            return ((uint)popcount((value_0.x)));
        }
    case 1U:
        {
            return ((uint)popcount((value_0.x))) + ((uint)popcount((value_0.y)));
        }
    case 2U:
        {
            return ((uint)popcount((value_0.x))) + ((uint)popcount((value_0.y))) + ((uint)popcount((value_0.z)));
        }
    case 3U:
        {
            return ((uint)popcount((value_0.x))) + ((uint)popcount((value_0.y))) + ((uint)popcount((value_0.z))) + ((uint)popcount((value_0.w)));
        }
    }
}

uint WaveActiveCountBits_0(bool value_1, KernelContext_0 thread* kernelContext_1)
{
    uint4 _S4 = WaveActiveBallot_0(value_1);
    uint _S5 = _WaveCountBits_0(_S4, kernelContext_1);
    return _S5;
}

uint zstdgpu_Encode31BitLookbackFull_0(uint x_0)
{
    return (x_0 & 2147483647U) | 2147483648U;
}

uint zstdgpu_Decode31BitLookbackFlags_0(uint x_1)
{
    return x_1 & 2147483648U;
}

uint zstdgpu_Decode31BitLookbackValue_0(uint x_2)
{
    return x_2 & 2147483647U;
}

uint zstdgpu_PropagateFseTableIndex_0(uint device* inoutLookback_0, uint fseIndex_0, uint threadId_0, KernelContext_0 thread* kernelContext_2)
{
    uint _S6 = min(kernelContext_2->_S2, 32U);
    uint _S7 = threadId_0 / _S6;
    uint thisBlockIndex_0 = simd_broadcast_first(_S7);
    uint _S8 = WaveActiveCountBits_0(true, kernelContext_2);
    uint lastLocalIndex_0 = _S8 - 1U;
    bool indexValid_0 = fseIndex_0 < 1073741822U;
    bool _S9 = simd_all(!indexValid_0);
    if(_S9)
    {
        bool _S10 = simd_is_first();
        if(_S10)
        {
            uint _S11;
            {
            uint _metal_cas_comparand = 0U;
            atomic_compare_exchange_weak_explicit(((atomic_uint device*)(inoutLookback_0+thisBlockIndex_0)), &_metal_cas_comparand, zstdgpu_Encode31BitLookbackFull_0(1073741823U), memory_order_relaxed, memory_order_relaxed);
            _S11 = _metal_cas_comparand;
            }
        }
    }
    bool _S12 = simd_any(indexValid_0);
    bool needsLookback_0;
    uint x_3;
    if(_S12)
    {
        if(_S6 >= 2U)
        {
            uint b_0 = (simd_shuffle((fseIndex_0), ushort((int((((kernelContext_2->_S3) & 4294967294U) | 0U) ^ 0U)))));
            if(bool((kernelContext_2->_S3) & 1U))
            {
                if(fseIndex_0 >= 1073741822U)
                {
                    needsLookback_0 = b_0 < 1073741822U;
                }
                else
                {
                    needsLookback_0 = false;
                }
                if(needsLookback_0)
                {
                    x_3 = b_0;
                }
                else
                {
                    x_3 = fseIndex_0;
                }
            }
            else
            {
                x_3 = fseIndex_0;
            }
        }
        else
        {
            x_3 = fseIndex_0;
        }
        if(_S6 >= 4U)
        {
            uint b_1 = (simd_shuffle((x_3), ushort((int((((kernelContext_2->_S3) & 4294967292U) | 1U) ^ 0U)))));
            if(bool((kernelContext_2->_S3) & 2U))
            {
                if(x_3 >= 1073741822U)
                {
                    needsLookback_0 = b_1 < 1073741822U;
                }
                else
                {
                    needsLookback_0 = false;
                }
                if(needsLookback_0)
                {
                    x_3 = b_1;
                }
            }
        }
        if(_S6 >= 8U)
        {
            uint b_2 = (simd_shuffle((x_3), ushort((int((((kernelContext_2->_S3) & 4294967288U) | 3U) ^ 0U)))));
            if(bool((kernelContext_2->_S3) & 4U))
            {
                if(x_3 >= 1073741822U)
                {
                    needsLookback_0 = b_2 < 1073741822U;
                }
                else
                {
                    needsLookback_0 = false;
                }
                if(needsLookback_0)
                {
                    x_3 = b_2;
                }
            }
        }
        if(_S6 >= 16U)
        {
            uint b_3 = (simd_shuffle((x_3), ushort((int((((kernelContext_2->_S3) & 4294967280U) | 7U) ^ 0U)))));
            if(bool((kernelContext_2->_S3) & 8U))
            {
                if(x_3 >= 1073741822U)
                {
                    needsLookback_0 = b_3 < 1073741822U;
                }
                else
                {
                    needsLookback_0 = false;
                }
                if(needsLookback_0)
                {
                    x_3 = b_3;
                }
            }
        }
        if(_S6 >= 32U)
        {
            uint b_4 = (simd_shuffle((x_3), ushort((int((((kernelContext_2->_S3) & 4294967264U) | 15U) ^ 0U)))));
            if(bool((kernelContext_2->_S3) & 16U))
            {
                if(x_3 >= 1073741822U)
                {
                    needsLookback_0 = b_4 < 1073741822U;
                }
                else
                {
                    needsLookback_0 = false;
                }
                if(needsLookback_0)
                {
                    x_3 = b_4;
                }
            }
        }
        uint xLast_0 = (simd_shuffle((x_3), ushort((int(lastLocalIndex_0)))));
        bool _S13 = simd_is_first();
        if(_S13)
        {
            uint _S14;
            {
            uint _metal_cas_comparand = 0U;
            atomic_compare_exchange_weak_explicit(((atomic_uint device*)(inoutLookback_0+thisBlockIndex_0)), &_metal_cas_comparand, zstdgpu_Encode31BitLookbackFull_0(xLast_0), memory_order_relaxed, memory_order_relaxed);
            _S14 = _metal_cas_comparand;
            }
        }
    }
    if(fseIndex_0 != 1073741823U)
    {
        uint _S15 = simd_broadcast_first(fseIndex_0);
        needsLookback_0 = _S15 == 1073741822U;
    }
    else
    {
        needsLookback_0 = false;
    }
    bool needsLookbackUniform_0 = simd_any(needsLookback_0);
    bool needsLookbackLoop_0;
    if(0U != thisBlockIndex_0)
    {
        needsLookbackLoop_0 = needsLookbackUniform_0;
    }
    else
    {
        needsLookbackLoop_0 = false;
    }
    uint fseIndexPropagated_0;
    if(needsLookbackLoop_0)
    {
        bool _S16 = simd_is_first();
        if(_S16)
        {
            uint _S17 = thisBlockIndex_0 - 1U;
            needsLookbackLoop_0 = needsLookbackUniform_0;
            x_3 = fseIndex_0;
            fseIndexPropagated_0 = _S17;
            for(;;)
            {
                if(needsLookbackLoop_0)
                {
                }
                else
                {
                    break;
                }
                uint lookbackIndex_0 = atomic_fetch_add_explicit(((atomic_uint device*)(inoutLookback_0+fseIndexPropagated_0)), 0U, memory_order_relaxed);
                bool needsLookbackLoop_1;
                if((zstdgpu_Decode31BitLookbackFlags_0(lookbackIndex_0)) > 0U)
                {
                    uint maskedLookbackIndex_0 = zstdgpu_Decode31BitLookbackValue_0(lookbackIndex_0);
                    uint fseTableIndexLookback_0;
                    uint prevBlockIndex_0;
                    if(maskedLookbackIndex_0 == 1073741823U)
                    {
                        if(fseIndexPropagated_0 == 0U)
                        {
                            needsLookbackLoop_1 = false;
                            fseTableIndexLookback_0 = fseIndexPropagated_0;
                        }
                        else
                        {
                            uint prevBlockIndex_1 = fseIndexPropagated_0 - 1U;
                            needsLookbackLoop_1 = needsLookbackLoop_0;
                            fseTableIndexLookback_0 = prevBlockIndex_1;
                        }
                        uint _S18 = fseTableIndexLookback_0;
                        fseTableIndexLookback_0 = x_3;
                        prevBlockIndex_0 = _S18;
                    }
                    else
                    {
                        needsLookbackLoop_1 = false;
                        fseTableIndexLookback_0 = maskedLookbackIndex_0;
                        prevBlockIndex_0 = fseIndexPropagated_0;
                    }
                    x_3 = fseTableIndexLookback_0;
                    fseIndexPropagated_0 = prevBlockIndex_0;
                }
                else
                {
                    needsLookbackLoop_1 = needsLookbackLoop_0;
                }
                needsLookbackLoop_0 = needsLookbackLoop_1;
            }
        }
        else
        {
            x_3 = fseIndex_0;
        }
        uint fseTableIndexLookbackUniform_0 = simd_broadcast_first(x_3);
        if(needsLookback_0)
        {
            bool _S19 = simd_is_first();
            if(_S19)
            {
                fseIndexPropagated_0 = fseTableIndexLookbackUniform_0;
            }
            else
            {
                fseIndexPropagated_0 = fseIndex_0;
            }
        }
        else
        {
            fseIndexPropagated_0 = fseIndex_0;
        }
    }
    else
    {
        fseIndexPropagated_0 = fseIndex_0;
    }
    bool needPropagateAcrossWave_0 = fseIndexPropagated_0 == 1073741822U;
    bool _S20 = simd_any(needPropagateAcrossWave_0);
    if(_S20)
    {
        if(_S6 >= 2U)
        {
            uint b_5 = (simd_shuffle((fseIndexPropagated_0), ushort((int((((kernelContext_2->_S3) & 4294967294U) | 0U) ^ 0U)))));
            if(bool((kernelContext_2->_S3) & 1U))
            {
                if(fseIndexPropagated_0 >= 1073741822U)
                {
                    needsLookback_0 = b_5 < 1073741822U;
                }
                else
                {
                    needsLookback_0 = false;
                }
                if(needsLookback_0)
                {
                    x_3 = b_5;
                }
                else
                {
                    x_3 = fseIndexPropagated_0;
                }
            }
            else
            {
                x_3 = fseIndexPropagated_0;
            }
        }
        else
        {
            x_3 = fseIndexPropagated_0;
        }
        if(_S6 >= 4U)
        {
            uint b_6 = (simd_shuffle((x_3), ushort((int((((kernelContext_2->_S3) & 4294967292U) | 1U) ^ 0U)))));
            if(bool((kernelContext_2->_S3) & 2U))
            {
                if(x_3 >= 1073741822U)
                {
                    needsLookback_0 = b_6 < 1073741822U;
                }
                else
                {
                    needsLookback_0 = false;
                }
                if(needsLookback_0)
                {
                    x_3 = b_6;
                }
            }
        }
        if(_S6 >= 8U)
        {
            uint b_7 = (simd_shuffle((x_3), ushort((int((((kernelContext_2->_S3) & 4294967288U) | 3U) ^ 0U)))));
            if(bool((kernelContext_2->_S3) & 4U))
            {
                if(x_3 >= 1073741822U)
                {
                    needsLookback_0 = b_7 < 1073741822U;
                }
                else
                {
                    needsLookback_0 = false;
                }
                if(needsLookback_0)
                {
                    x_3 = b_7;
                }
            }
        }
        if(_S6 >= 16U)
        {
            uint b_8 = (simd_shuffle((x_3), ushort((int((((kernelContext_2->_S3) & 4294967280U) | 7U) ^ 0U)))));
            if(bool((kernelContext_2->_S3) & 8U))
            {
                if(x_3 >= 1073741822U)
                {
                    needsLookback_0 = b_8 < 1073741822U;
                }
                else
                {
                    needsLookback_0 = false;
                }
                if(needsLookback_0)
                {
                    x_3 = b_8;
                }
            }
        }
        if(_S6 >= 32U)
        {
            uint b_9 = (simd_shuffle((x_3), ushort((int((((kernelContext_2->_S3) & 4294967264U) | 15U) ^ 0U)))));
            if(bool((kernelContext_2->_S3) & 16U))
            {
                if(x_3 >= 1073741822U)
                {
                    needsLookback_0 = b_9 < 1073741822U;
                }
                else
                {
                    needsLookback_0 = false;
                }
                if(needsLookback_0)
                {
                    x_3 = b_9;
                }
            }
        }
        if(needPropagateAcrossWave_0)
        {
            fseIndexPropagated_0 = x_3;
        }
    }
    return fseIndexPropagated_0;
}

struct zstdgpu_PropagateFseIndex_SRT_0
{
    uint tgOffset_2;
    uint workItemCount_1;
};

[[kernel]] void PropagateFseIndex(uint3 groupId_1 [[threadgroup_position_in_grid]], uint3 threadId_1 [[thread_position_in_threadgroup]], uint _builtinWaveLaneCount_0 [[threads_per_simdgroup]], uint _builtinWaveLaneIndex_0 [[thread_index_in_simdgroup]], uint device* ZstdInOutFseIds_1 [[buffer(0)]], uint device* ZstdInOutFseIndexLookback_1 [[buffer(1)]], zstdgpu_PropagateFseIndex_Consts_0 device* ZstdConstants_PropagateFseIndex_Buffer_1 [[buffer(2)]])
{
    thread KernelContext_0 kernelContext_3;
    (&kernelContext_3)->ZstdInOutFseIds_0 = ZstdInOutFseIds_1;
    (&kernelContext_3)->ZstdInOutFseIndexLookback_0 = ZstdInOutFseIndexLookback_1;
    (&kernelContext_3)->ZstdConstants_PropagateFseIndex_Buffer_0 = ZstdConstants_PropagateFseIndex_Buffer_1;
    uint threadId_2 = threadId_1.x;
    uint2 groupId_2 = groupId_1.xy;
    (&kernelContext_3)->_S2 = _builtinWaveLaneCount_0;
    (&kernelContext_3)->_S3 = _builtinWaveLaneIndex_0;
    thread zstdgpu_PropagateFseIndex_SRT_0 srt_0;
    zstdgpu_PropagateFseIndex_Consts_0 _S21 = ZstdConstants_PropagateFseIndex_Buffer_1[int(0)];
    (&srt_0)->tgOffset_2 = _S21.tgOffset_1;
    zstdgpu_PropagateFseIndex_Consts_0 _S22 = ZstdConstants_PropagateFseIndex_Buffer_1[int(0)];
    (&srt_0)->workItemCount_1 = _S22.workItemCount_0;
    uint i_0 = zstdgpu_ConvertTo32BitGroupId_0(groupId_2, _S21.tgOffset_1) * 32U + threadId_2;
    if(i_0 >= (_S22.workItemCount_0))
    {
        return;
    }
    uint device* _S23 = (&kernelContext_3)->ZstdInOutFseIds_0+i_0;
    uint _S24 = zstdgpu_PropagateFseTableIndex_0((&kernelContext_3)->ZstdInOutFseIndexLookback_0, *((&kernelContext_3)->ZstdInOutFseIds_0+i_0), i_0, &kernelContext_3);
    *_S23 = _S24;
    return;
}

