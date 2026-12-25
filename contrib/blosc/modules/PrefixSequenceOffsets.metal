#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
uint zstdgpu_ConvertTo32BitGroupId_0(uint2 groupId_0, uint tgOffset_0)
{
    return tgOffset_0 + (((groupId_0.y) << 15U) + groupId_0.x);
}

uint zstdgpu_BinarySearch_0(uint device* sortedSequence_0, uint start_0, uint count_0, uint threadId_0)
{
    uint rangeBase_0 = start_0;
    uint rangeSize_0 = count_0;
    for(;;)
    {
        if(rangeSize_0 > 1U)
        {
        }
        else
        {
            break;
        }
        uint rangeTest_0 = rangeSize_0 >> 1U;
        uint rangeNext_0 = rangeBase_0 + rangeTest_0;
        if(threadId_0 < sortedSequence_0[rangeNext_0])
        {
        }
        else
        {
            rangeBase_0 = rangeNext_0;
        }
        rangeSize_0 = rangeSize_0 - rangeTest_0;
    }
    return rangeBase_0;
}

uint zstdgpu_DecodeSeqRepeatOffsetEncoded_0(uint x_0)
{
    return x_0 & 536870912U;
}

uint zstdgpu_DecodeSeqRepeatOffset_0(uint x_1)
{
    return (x_1 & 402653184U) >> 27U;
}

uint zstdgpu_DecodeSeqRepeatOffsetSubtractedBytes_0(uint x_2)
{
    return ~(x_2 | 4160749568U);
}

uint zstdgpu_DecodeSeqRepeatOffsetAndApplyPreviousOffsets_0(uint offset_0, uint prevOffs1_0, uint prevOffs2_0, uint prevOffs3_0)
{
    uint idx_0 = zstdgpu_DecodeSeqRepeatOffset_0(offset_0);
    uint cnt_0 = zstdgpu_DecodeSeqRepeatOffsetSubtractedBytes_0(offset_0);
    uint _S1;
    if(idx_0 == 3U)
    {
        _S1 = prevOffs3_0;
    }
    else
    {
        if(idx_0 == 2U)
        {
            _S1 = prevOffs2_0;
        }
        else
        {
            _S1 = prevOffs1_0;
        }
    }
    return _S1 - cnt_0;
}

void zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(uint thread* offset1_0, uint thread* offset2_0, uint thread* offset3_0, uint nonZeroPrevOffset1_0, uint nonZeroPrevOffset2_0, uint nonZeroPrevOffset3_0)
{
    if((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(*offset1_0)) > 0U)
    {
        *offset1_0 = zstdgpu_DecodeSeqRepeatOffsetAndApplyPreviousOffsets_0(*offset1_0, nonZeroPrevOffset1_0, nonZeroPrevOffset2_0, nonZeroPrevOffset3_0);
    }
    else
    {
        if((*offset1_0) == 0U)
        {
            *offset1_0 = nonZeroPrevOffset1_0;
        }
    }
    if((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(*offset2_0)) > 0U)
    {
        *offset2_0 = zstdgpu_DecodeSeqRepeatOffsetAndApplyPreviousOffsets_0(*offset2_0, nonZeroPrevOffset1_0, nonZeroPrevOffset2_0, nonZeroPrevOffset3_0);
    }
    else
    {
        if((*offset2_0) == 0U)
        {
            *offset2_0 = nonZeroPrevOffset2_0;
        }
    }
    if((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(*offset3_0)) > 0U)
    {
        *offset3_0 = zstdgpu_DecodeSeqRepeatOffsetAndApplyPreviousOffsets_0(*offset3_0, nonZeroPrevOffset1_0, nonZeroPrevOffset2_0, nonZeroPrevOffset3_0);
    }
    else
    {
        if((*offset3_0) == 0U)
        {
            *offset3_0 = nonZeroPrevOffset3_0;
        }
    }
    return;
}

uint4 WaveActiveBallot_0(bool condition_0)
{
    ulong _S2 = (uint64_t(simd_ballot((condition_0))));
    return uint4(uint(_S2 & 4294967295ULL), uint(_S2 >> 32U), 0U, 0U);
}

struct zstdgpu_Counters_0
{
    uint FseHufW_0;
    uint FseLLen_0;
    uint FseOffs_0;
    uint FseMLen_0;
    uint DecompressLiteralsGroups_0;
    uint HUF_WgtStreams_0;
    uint Seq_Streams_DecodedItems_0;
    uint HUF_Streams_DecodedBytes_0;
    uint Seq_Streams_0;
    uint HUF_Streams_0;
    uint HufLit_0;
    uint RAW_Streams_0;
    uint RLE_Streams_0;
    uint Blocks_RAW_0;
    uint Blocks_RLE_0;
    uint Blocks_CMP_0;
    uint BlocksBytes_RAW_0;
    uint BlocksBytes_RLE_0;
    uint Frames_0;
    uint Frames_UncompressedByteSize_0;
    uint Frames_AcceptedUncompressedByteSize_0;
    uint Frames_RequestTooLarge_0;
};

struct zstdgpu_PrefixSequenceOffsets_Consts_0
{
    uint tgOffset_1;
    uint workItemCount_0;
    uint frameCount_0;
};

struct KernelContext_0
{
    uint device* ZstdInOutPerSeqStreamFinalOffset1_0;
    uint device* ZstdInOutPerSeqStreamFinalOffset2_0;
    uint device* ZstdInOutPerSeqStreamFinalOffset3_0;
    uint device* ZstdInOutPerSeqStreamFinalOffset1Lookback_0;
    uint device* ZstdInOutPerSeqStreamFinalOffset2Lookback_0;
    uint device* ZstdInOutPerSeqStreamFinalOffset3Lookback_0;
    uint device* ZstdInPerFrameSeqStreamMinIdx_0;
    uint device* ZstdInPerFrameBlockCountAll_0;
    uint device* ZstdInSeqStreamToBlockId_0;
    zstdgpu_Counters_0 device* ZstdInCounters_0;
    zstdgpu_PrefixSequenceOffsets_Consts_0 device* ZstdConstants_PrefixSequenceOffsets_Buffer_0;
    uint _S3;
    uint _S4;
};

uint _WaveCountBits_0(uint4 value_0, KernelContext_0 thread* kernelContext_0)
{
    switch((kernelContext_0->_S3 - 1U) / 32U)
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
    uint4 _S5 = WaveActiveBallot_0(value_1);
    uint _S6 = _WaveCountBits_0(_S5, kernelContext_1);
    return _S6;
}

uint zstdgpu_Encode30BitLookbackFull_0(uint x_3)
{
    return (x_3 & 1073741823U) | 2147483648U;
}

uint zstdgpu_Encode30BitLookbackSelf_0(uint x_4)
{
    return (x_4 & 1073741823U) | 1073741824U;
}

uint zstdgpu_Decode30BitLookbackFlags_0(uint x_5)
{
    return x_5 & 3221225472U;
}

uint zstdgpu_Decode30BitLookbackValue_0(uint x_6)
{
    return x_6 & 1073741823U;
}

uint zstdgpu_Check30BitLookbackFull_0(uint flags_0)
{
    uint _S7;
    if(flags_0 == 2147483648U)
    {
        _S7 = 1U;
    }
    else
    {
        _S7 = 0U;
    }
    return _S7;
}

struct zstdgpu_PrefixSequenceOffsets_SRT_0
{
    uint tgOffset_2;
    uint workItemCount_1;
    uint frameCount_1;
};

[[kernel]] void PrefixSequenceOffsets(uint3 groupId_1 [[threadgroup_position_in_grid]], uint3 threadId_1 [[thread_position_in_threadgroup]], uint _builtinWaveLaneCount_0 [[threads_per_simdgroup]], uint _builtinWaveLaneIndex_0 [[thread_index_in_simdgroup]], uint device* ZstdInOutPerSeqStreamFinalOffset1_1 [[buffer(0)]], uint device* ZstdInOutPerSeqStreamFinalOffset2_1 [[buffer(1)]], uint device* ZstdInOutPerSeqStreamFinalOffset3_1 [[buffer(2)]], uint device* ZstdInOutPerSeqStreamFinalOffset1Lookback_1 [[buffer(3)]], uint device* ZstdInOutPerSeqStreamFinalOffset2Lookback_1 [[buffer(4)]], uint device* ZstdInOutPerSeqStreamFinalOffset3Lookback_1 [[buffer(5)]], uint device* ZstdInPerFrameSeqStreamMinIdx_1 [[buffer(6)]], uint device* ZstdInPerFrameBlockCountAll_1 [[buffer(7)]], uint device* ZstdInSeqStreamToBlockId_1 [[buffer(8)]], zstdgpu_Counters_0 device* ZstdInCounters_1 [[buffer(9)]], zstdgpu_PrefixSequenceOffsets_Consts_0 device* ZstdConstants_PrefixSequenceOffsets_Buffer_1 [[buffer(10)]])
{
    thread KernelContext_0 kernelContext_2;
    (&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset1_0 = ZstdInOutPerSeqStreamFinalOffset1_1;
    (&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset2_0 = ZstdInOutPerSeqStreamFinalOffset2_1;
    (&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset3_0 = ZstdInOutPerSeqStreamFinalOffset3_1;
    (&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset1Lookback_0 = ZstdInOutPerSeqStreamFinalOffset1Lookback_1;
    (&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset2Lookback_0 = ZstdInOutPerSeqStreamFinalOffset2Lookback_1;
    (&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset3Lookback_0 = ZstdInOutPerSeqStreamFinalOffset3Lookback_1;
    (&kernelContext_2)->ZstdInPerFrameSeqStreamMinIdx_0 = ZstdInPerFrameSeqStreamMinIdx_1;
    (&kernelContext_2)->ZstdInPerFrameBlockCountAll_0 = ZstdInPerFrameBlockCountAll_1;
    (&kernelContext_2)->ZstdInSeqStreamToBlockId_0 = ZstdInSeqStreamToBlockId_1;
    (&kernelContext_2)->ZstdInCounters_0 = ZstdInCounters_1;
    (&kernelContext_2)->ZstdConstants_PrefixSequenceOffsets_Buffer_0 = ZstdConstants_PrefixSequenceOffsets_Buffer_1;
    uint threadId_2 = threadId_1.x;
    uint2 groupId_2 = groupId_1.xy;
    (&kernelContext_2)->_S3 = _builtinWaveLaneCount_0;
    (&kernelContext_2)->_S4 = _builtinWaveLaneIndex_0;
    thread zstdgpu_PrefixSequenceOffsets_SRT_0 srt_0;
    zstdgpu_PrefixSequenceOffsets_Consts_0 _S8 = ZstdConstants_PrefixSequenceOffsets_Buffer_1[int(0)];
    (&srt_0)->tgOffset_2 = _S8.tgOffset_1;
    (&srt_0)->workItemCount_1 = ZstdConstants_PrefixSequenceOffsets_Buffer_1[int(0)].workItemCount_0;
    (&srt_0)->frameCount_1 = ZstdConstants_PrefixSequenceOffsets_Buffer_1[int(0)].frameCount_0;
    uint i_0 = zstdgpu_ConvertTo32BitGroupId_0(groupId_2, _S8.tgOffset_1) * 32U + threadId_2;
    uint _S9 = min(32U, _builtinWaveLaneCount_0);
    uint _S10 = i_0 / _S9;
    uint thisBlockIndex_0 = simd_broadcast_first(_S10);
    uint _S11 = i_0 % _S9;
    if(i_0 >= ((&kernelContext_2)->ZstdInCounters_0[int(0)].Seq_Streams_0))
    {
        return;
    }
    uint seqStreamIdxFirstInFrame_0 = (&kernelContext_2)->ZstdInPerFrameSeqStreamMinIdx_0[zstdgpu_BinarySearch_0((&kernelContext_2)->ZstdInPerFrameBlockCountAll_0, 0U, (&srt_0)->frameCount_1, (&kernelContext_2)->ZstdInSeqStreamToBlockId_0[i_0])];
    thread uint3 o_0 = uint3(*((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset1_0+i_0), *((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset2_0+i_0), *((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset3_0+i_0));
    bool isFirstSequenceStreamInFrame_0;
    if(seqStreamIdxFirstInFrame_0 != 4294967295U)
    {
        isFirstSequenceStreamInFrame_0 = seqStreamIdxFirstInFrame_0 == i_0;
    }
    else
    {
        isFirstSequenceStreamInFrame_0 = false;
    }
    if(isFirstSequenceStreamInFrame_0)
    {
        uint3 b_0 = uint3(1U, 4U, 8U) + uint3(3U) ;
        uint _S12 = b_0.x;
        uint _S13 = b_0.y;
        uint _S14 = b_0.z;
        thread uint _S15 = o_0.x;
        thread uint _S16 = o_0.y;
        thread uint _S17 = o_0.z;
        zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&_S15, &_S16, &_S17, _S12, _S13, _S14);
        o_0.z = _S17;
        o_0.y = _S16;
        o_0.x = _S15;
    }
    uint _S18 = WaveActiveCountBits_0(true, &kernelContext_2);
    uint lastLocalIndex_0 = _S18 - 1U;
    uint offsetOR_0 = ((o_0.x) | (o_0.y)) | (o_0.z);
    thread uint3 lastLaneSelfResult_0 = o_0;
    uint _S19 = (simd_shuffle((offsetOR_0), ushort((int(lastLocalIndex_0)))));
    bool needsPropagationAfterLookback_0;
    if(0U == (zstdgpu_DecodeSeqRepeatOffsetEncoded_0(_S19)))
    {
        bool _S20 = (zstdgpu_DecodeSeqRepeatOffsetEncoded_0(offsetOR_0)) > 0U;
        if(((&kernelContext_2)->_S4) == lastLocalIndex_0)
        {
            uint _S21;
            {
            uint _metal_cas_comparand = 0U;
            atomic_compare_exchange_weak_explicit(((atomic_uint device*)((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset1Lookback_0+thisBlockIndex_0)), &_metal_cas_comparand, zstdgpu_Encode30BitLookbackFull_0(o_0.x), memory_order_relaxed, memory_order_relaxed);
            _S21 = _metal_cas_comparand;
            }
            uint _S22;
            {
            uint _metal_cas_comparand = 0U;
            atomic_compare_exchange_weak_explicit(((atomic_uint device*)((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset2Lookback_0+thisBlockIndex_0)), &_metal_cas_comparand, zstdgpu_Encode30BitLookbackFull_0(o_0.y), memory_order_relaxed, memory_order_relaxed);
            _S22 = _metal_cas_comparand;
            }
            uint _S23;
            {
            uint _metal_cas_comparand = 0U;
            atomic_compare_exchange_weak_explicit(((atomic_uint device*)((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset3Lookback_0+thisBlockIndex_0)), &_metal_cas_comparand, zstdgpu_Encode30BitLookbackFull_0(o_0.z), memory_order_relaxed, memory_order_relaxed);
            _S23 = _metal_cas_comparand;
            }
        }
        needsPropagationAfterLookback_0 = _S20;
    }
    else
    {
        thread uint3 p_0 = o_0;
        if(_S9 >= 2U)
        {
            bool _S24 = simd_any((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_0.x) | (p_0.y)) | (p_0.z))) > 0U);
            if(_S24)
            {
                uint3 b_1 = (simd_shuffle((p_0), ushort((int(((((&kernelContext_2)->_S4) & 4294967294U) | 0U) ^ 0U)))));
                if(bool(((&kernelContext_2)->_S4) & 1U))
                {
                    uint _S25 = b_1.x;
                    uint _S26 = b_1.y;
                    uint _S27 = b_1.z;
                    thread uint _S28 = p_0.x;
                    thread uint _S29 = p_0.y;
                    thread uint _S30 = p_0.z;
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&_S28, &_S29, &_S30, _S25, _S26, _S27);
                    p_0.z = _S30;
                    p_0.y = _S29;
                    p_0.x = _S28;
                }
            }
        }
        if(_S9 >= 4U)
        {
            bool _S31 = simd_any((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_0.x) | (p_0.y)) | (p_0.z))) > 0U);
            if(_S31)
            {
                uint3 b_2 = (simd_shuffle((p_0), ushort((int(((((&kernelContext_2)->_S4) & 4294967292U) | 1U) ^ 0U)))));
                if(bool(((&kernelContext_2)->_S4) & 2U))
                {
                    uint _S32 = b_2.x;
                    uint _S33 = b_2.y;
                    uint _S34 = b_2.z;
                    thread uint _S35 = p_0.x;
                    thread uint _S36 = p_0.y;
                    thread uint _S37 = p_0.z;
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&_S35, &_S36, &_S37, _S32, _S33, _S34);
                    p_0.z = _S37;
                    p_0.y = _S36;
                    p_0.x = _S35;
                }
            }
        }
        if(_S9 >= 8U)
        {
            bool _S38 = simd_any((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_0.x) | (p_0.y)) | (p_0.z))) > 0U);
            if(_S38)
            {
                uint3 b_3 = (simd_shuffle((p_0), ushort((int(((((&kernelContext_2)->_S4) & 4294967288U) | 3U) ^ 0U)))));
                if(bool(((&kernelContext_2)->_S4) & 4U))
                {
                    uint _S39 = b_3.x;
                    uint _S40 = b_3.y;
                    uint _S41 = b_3.z;
                    thread uint _S42 = p_0.x;
                    thread uint _S43 = p_0.y;
                    thread uint _S44 = p_0.z;
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&_S42, &_S43, &_S44, _S39, _S40, _S41);
                    p_0.z = _S44;
                    p_0.y = _S43;
                    p_0.x = _S42;
                }
            }
        }
        if(_S9 >= 16U)
        {
            bool _S45 = simd_any((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_0.x) | (p_0.y)) | (p_0.z))) > 0U);
            if(_S45)
            {
                uint3 b_4 = (simd_shuffle((p_0), ushort((int(((((&kernelContext_2)->_S4) & 4294967280U) | 7U) ^ 0U)))));
                if(bool(((&kernelContext_2)->_S4) & 8U))
                {
                    uint _S46 = b_4.x;
                    uint _S47 = b_4.y;
                    uint _S48 = b_4.z;
                    thread uint _S49 = p_0.x;
                    thread uint _S50 = p_0.y;
                    thread uint _S51 = p_0.z;
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&_S49, &_S50, &_S51, _S46, _S47, _S48);
                    p_0.z = _S51;
                    p_0.y = _S50;
                    p_0.x = _S49;
                }
            }
        }
        if(_S9 >= 32U)
        {
            bool _S52 = simd_any((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_0.x) | (p_0.y)) | (p_0.z))) > 0U);
            if(_S52)
            {
                uint3 b_5 = (simd_shuffle((p_0), ushort((int(((((&kernelContext_2)->_S4) & 4294967264U) | 15U) ^ 0U)))));
                if(bool(((&kernelContext_2)->_S4) & 16U))
                {
                    uint _S53 = b_5.x;
                    uint _S54 = b_5.y;
                    uint _S55 = b_5.z;
                    thread uint _S56 = p_0.x;
                    thread uint _S57 = p_0.y;
                    thread uint _S58 = p_0.z;
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&_S56, &_S57, &_S58, _S53, _S54, _S55);
                    p_0.z = _S58;
                    p_0.y = _S57;
                    p_0.x = _S56;
                }
            }
        }
        bool needsPropagationAfterLookback_1 = (zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_0.x) | (p_0.y)) | (p_0.z))) > 0U;
        bool _S59 = simd_any(needsPropagationAfterLookback_1);
        if(_S59 == false)
        {
            *((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset1_0+i_0) = p_0.x;
            *((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset2_0+i_0) = p_0.y;
            *((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset3_0+i_0) = p_0.z;
        }
        if(((&kernelContext_2)->_S4) == lastLocalIndex_0)
        {
            if(needsPropagationAfterLookback_1)
            {
                lastLaneSelfResult_0.x = zstdgpu_Encode30BitLookbackSelf_0(p_0.x);
                lastLaneSelfResult_0.y = zstdgpu_Encode30BitLookbackSelf_0(p_0.y);
                lastLaneSelfResult_0.z = zstdgpu_Encode30BitLookbackSelf_0(p_0.z);
                uint _S60;
                {
                uint _metal_cas_comparand = 0U;
                atomic_compare_exchange_weak_explicit(((atomic_uint device*)((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset1Lookback_0+thisBlockIndex_0)), &_metal_cas_comparand, lastLaneSelfResult_0.x, memory_order_relaxed, memory_order_relaxed);
                _S60 = _metal_cas_comparand;
                }
                uint _S61;
                {
                uint _metal_cas_comparand = 0U;
                atomic_compare_exchange_weak_explicit(((atomic_uint device*)((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset2Lookback_0+thisBlockIndex_0)), &_metal_cas_comparand, lastLaneSelfResult_0.y, memory_order_relaxed, memory_order_relaxed);
                _S61 = _metal_cas_comparand;
                }
                uint _S62;
                {
                uint _metal_cas_comparand = 0U;
                atomic_compare_exchange_weak_explicit(((atomic_uint device*)((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset3Lookback_0+thisBlockIndex_0)), &_metal_cas_comparand, lastLaneSelfResult_0.z, memory_order_relaxed, memory_order_relaxed);
                _S62 = _metal_cas_comparand;
                }
            }
            else
            {
                uint _S63;
                {
                uint _metal_cas_comparand = 0U;
                atomic_compare_exchange_weak_explicit(((atomic_uint device*)((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset1Lookback_0+thisBlockIndex_0)), &_metal_cas_comparand, zstdgpu_Encode30BitLookbackFull_0(p_0.x), memory_order_relaxed, memory_order_relaxed);
                _S63 = _metal_cas_comparand;
                }
                uint _S64;
                {
                uint _metal_cas_comparand = 0U;
                atomic_compare_exchange_weak_explicit(((atomic_uint device*)((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset2Lookback_0+thisBlockIndex_0)), &_metal_cas_comparand, zstdgpu_Encode30BitLookbackFull_0(p_0.y), memory_order_relaxed, memory_order_relaxed);
                _S64 = _metal_cas_comparand;
                }
                uint _S65;
                {
                uint _metal_cas_comparand = 0U;
                atomic_compare_exchange_weak_explicit(((atomic_uint device*)((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset3Lookback_0+thisBlockIndex_0)), &_metal_cas_comparand, zstdgpu_Encode30BitLookbackFull_0(p_0.z), memory_order_relaxed, memory_order_relaxed);
                _S65 = _metal_cas_comparand;
                }
            }
        }
        needsPropagationAfterLookback_0 = needsPropagationAfterLookback_1;
    }
    bool _S66;
    if(0U != thisBlockIndex_0)
    {
        bool _S67 = simd_any(needsPropagationAfterLookback_0);
        _S66 = _S67;
    }
    else
    {
        _S66 = false;
    }
    if(_S66)
    {
        uint _S68 = thisBlockIndex_0 - 1U;
        bool _S69 = simd_is_first();
        if(_S69)
        {
            uint prevBlockIndex_0 = _S68;
            for(;;)
            {
                uint prev_PerSeqStreamFinalOffset1_0 = atomic_fetch_add_explicit(((atomic_uint device*)((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset1Lookback_0+prevBlockIndex_0)), 0U, memory_order_relaxed);
                uint prev_PerSeqStreamFinalOffset2_0 = atomic_fetch_add_explicit(((atomic_uint device*)((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset2Lookback_0+prevBlockIndex_0)), 0U, memory_order_relaxed);
                uint prev_PerSeqStreamFinalOffset3_0 = atomic_fetch_add_explicit(((atomic_uint device*)((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset3Lookback_0+prevBlockIndex_0)), 0U, memory_order_relaxed);
                uint prevBlock_Flags_0 = zstdgpu_Decode30BitLookbackFlags_0((prev_PerSeqStreamFinalOffset1_0 & prev_PerSeqStreamFinalOffset2_0) & prev_PerSeqStreamFinalOffset3_0);
                if(prevBlock_Flags_0 > 0U)
                {
                    uint prev_PerSeqStreamFinalOffset1_1 = zstdgpu_Decode30BitLookbackValue_0(prev_PerSeqStreamFinalOffset1_0);
                    uint prev_PerSeqStreamFinalOffset2_1 = zstdgpu_Decode30BitLookbackValue_0(prev_PerSeqStreamFinalOffset2_0);
                    uint prev_PerSeqStreamFinalOffset3_1 = zstdgpu_Decode30BitLookbackValue_0(prev_PerSeqStreamFinalOffset3_0);
                    thread uint _S70 = o_0.x;
                    thread uint _S71 = o_0.y;
                    thread uint _S72 = o_0.z;
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&_S70, &_S71, &_S72, prev_PerSeqStreamFinalOffset1_1, prev_PerSeqStreamFinalOffset2_1, prev_PerSeqStreamFinalOffset3_1);
                    o_0.z = _S72;
                    o_0.y = _S71;
                    o_0.x = _S70;
                    if((zstdgpu_Check30BitLookbackFull_0(prevBlock_Flags_0)) > 0U)
                    {
                        _S66 = true;
                    }
                    else
                    {
                        _S66 = prevBlockIndex_0 == 0U;
                    }
                    uint _S73 = 0U;
                    if(_S66)
                    {
                        break;
                    }
                    else
                    {
                        _S73 = prevBlockIndex_0 - 1U;
                    }
                    prevBlockIndex_0 = _S73;
                }
            }
        }
    }
    bool _S74 = simd_any(needsPropagationAfterLookback_0);
    if(_S74)
    {
        thread uint3 p_1 = o_0;
        if(_S9 >= 2U)
        {
            bool _S75 = simd_any((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_1.x) | (p_1.y)) | (p_1.z))) > 0U);
            if(_S75)
            {
                uint3 b_6 = (simd_shuffle((p_1), ushort((int(((((&kernelContext_2)->_S4) & 4294967294U) | 0U) ^ 0U)))));
                if(bool(((&kernelContext_2)->_S4) & 1U))
                {
                    uint _S76 = b_6.x;
                    uint _S77 = b_6.y;
                    uint _S78 = b_6.z;
                    thread uint _S79 = p_1.x;
                    thread uint _S80 = p_1.y;
                    thread uint _S81 = p_1.z;
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&_S79, &_S80, &_S81, _S76, _S77, _S78);
                    p_1.z = _S81;
                    p_1.y = _S80;
                    p_1.x = _S79;
                }
            }
        }
        if(_S9 >= 4U)
        {
            bool _S82 = simd_any((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_1.x) | (p_1.y)) | (p_1.z))) > 0U);
            if(_S82)
            {
                uint3 b_7 = (simd_shuffle((p_1), ushort((int(((((&kernelContext_2)->_S4) & 4294967292U) | 1U) ^ 0U)))));
                if(bool(((&kernelContext_2)->_S4) & 2U))
                {
                    uint _S83 = b_7.x;
                    uint _S84 = b_7.y;
                    uint _S85 = b_7.z;
                    thread uint _S86 = p_1.x;
                    thread uint _S87 = p_1.y;
                    thread uint _S88 = p_1.z;
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&_S86, &_S87, &_S88, _S83, _S84, _S85);
                    p_1.z = _S88;
                    p_1.y = _S87;
                    p_1.x = _S86;
                }
            }
        }
        if(_S9 >= 8U)
        {
            bool _S89 = simd_any((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_1.x) | (p_1.y)) | (p_1.z))) > 0U);
            if(_S89)
            {
                uint3 b_8 = (simd_shuffle((p_1), ushort((int(((((&kernelContext_2)->_S4) & 4294967288U) | 3U) ^ 0U)))));
                if(bool(((&kernelContext_2)->_S4) & 4U))
                {
                    uint _S90 = b_8.x;
                    uint _S91 = b_8.y;
                    uint _S92 = b_8.z;
                    thread uint _S93 = p_1.x;
                    thread uint _S94 = p_1.y;
                    thread uint _S95 = p_1.z;
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&_S93, &_S94, &_S95, _S90, _S91, _S92);
                    p_1.z = _S95;
                    p_1.y = _S94;
                    p_1.x = _S93;
                }
            }
        }
        if(_S9 >= 16U)
        {
            bool _S96 = simd_any((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_1.x) | (p_1.y)) | (p_1.z))) > 0U);
            if(_S96)
            {
                uint3 b_9 = (simd_shuffle((p_1), ushort((int(((((&kernelContext_2)->_S4) & 4294967280U) | 7U) ^ 0U)))));
                if(bool(((&kernelContext_2)->_S4) & 8U))
                {
                    uint _S97 = b_9.x;
                    uint _S98 = b_9.y;
                    uint _S99 = b_9.z;
                    thread uint _S100 = p_1.x;
                    thread uint _S101 = p_1.y;
                    thread uint _S102 = p_1.z;
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&_S100, &_S101, &_S102, _S97, _S98, _S99);
                    p_1.z = _S102;
                    p_1.y = _S101;
                    p_1.x = _S100;
                }
            }
        }
        if(_S9 >= 32U)
        {
            bool _S103 = simd_any((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(((p_1.x) | (p_1.y)) | (p_1.z))) > 0U);
            if(_S103)
            {
                uint3 b_10 = (simd_shuffle((p_1), ushort((int(((((&kernelContext_2)->_S4) & 4294967264U) | 15U) ^ 0U)))));
                if(bool(((&kernelContext_2)->_S4) & 16U))
                {
                    uint _S104 = b_10.x;
                    uint _S105 = b_10.y;
                    uint _S106 = b_10.z;
                    thread uint _S107 = p_1.x;
                    thread uint _S108 = p_1.y;
                    thread uint _S109 = p_1.z;
                    zstdgpu_DecodeSeqRepeatOffsetsAndApplyPreviousOffsets_0(&_S107, &_S108, &_S109, _S104, _S105, _S106);
                    p_1.z = _S109;
                    p_1.y = _S108;
                    p_1.x = _S107;
                }
            }
        }
        if(needsPropagationAfterLookback_0)
        {
            if(((&kernelContext_2)->_S4) == lastLocalIndex_0)
            {
                uint _S110;
                {
                uint _metal_cas_comparand = lastLaneSelfResult_0.x;
                atomic_compare_exchange_weak_explicit(((atomic_uint device*)((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset1Lookback_0+thisBlockIndex_0)), &_metal_cas_comparand, zstdgpu_Encode30BitLookbackFull_0(p_1.x), memory_order_relaxed, memory_order_relaxed);
                _S110 = _metal_cas_comparand;
                }
                uint _S111;
                {
                uint _metal_cas_comparand = lastLaneSelfResult_0.y;
                atomic_compare_exchange_weak_explicit(((atomic_uint device*)((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset2Lookback_0+thisBlockIndex_0)), &_metal_cas_comparand, zstdgpu_Encode30BitLookbackFull_0(p_1.y), memory_order_relaxed, memory_order_relaxed);
                _S111 = _metal_cas_comparand;
                }
                uint _S112;
                {
                uint _metal_cas_comparand = lastLaneSelfResult_0.z;
                atomic_compare_exchange_weak_explicit(((atomic_uint device*)((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset3Lookback_0+thisBlockIndex_0)), &_metal_cas_comparand, zstdgpu_Encode30BitLookbackFull_0(p_1.z), memory_order_relaxed, memory_order_relaxed);
                _S112 = _metal_cas_comparand;
                }
            }
        }
        *((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset1_0+i_0) = p_1.x;
        *((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset2_0+i_0) = p_1.y;
        *((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset3_0+i_0) = p_1.z;
    }
    else
    {
        if(isFirstSequenceStreamInFrame_0)
        {
            *((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset1_0+i_0) = o_0.x;
            *((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset2_0+i_0) = o_0.y;
            *((&kernelContext_2)->ZstdInOutPerSeqStreamFinalOffset3_0+i_0) = o_0.z;
        }
    }
    return;
}

