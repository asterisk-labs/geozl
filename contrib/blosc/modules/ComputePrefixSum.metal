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

uint zstdgpu_ConvertTo32BitGroupId_0(uint2 groupId_0, uint tgOffset_0)
{
    return tgOffset_0 + (((groupId_0.y) << 15U) + groupId_0.x);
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

struct zstdgpu_ComputePrefixSum_Consts_0
{
    uint tgOffset_1;
    uint workItemCount_0;
    uint literalsPerGroup_0;
};

struct KernelContext_0
{
    uint device* ZstdInHufWIdToHufLitId_0;
    uint device* ZstdInHufLitIdToLitStreamId_0;
    uint device* ZstdInOutLitGroupEndPerHuffmanTable_0;
    uint device* ZstdInOutLitGroupEndPerHuffmanTableLookback_0;
    zstdgpu_Counters_0 device* ZstdInOutCounters_0;
    zstdgpu_ComputePrefixSum_Consts_0 device* ZstdConstants_ComputePrefixSum_Buffer_0;
    uint _S3;
};

uint _WaveCountBits_0(uint4 value_1, KernelContext_0 thread* kernelContext_0)
{
    switch((kernelContext_0->_S3 - 1U) / 32U)
    {
    case 0U:
    default:
        {
            return ((uint)popcount((value_1.x)));
        }
    case 1U:
        {
            return ((uint)popcount((value_1.x))) + ((uint)popcount((value_1.y)));
        }
    case 2U:
        {
            return ((uint)popcount((value_1.x))) + ((uint)popcount((value_1.y))) + ((uint)popcount((value_1.z)));
        }
    case 3U:
        {
            return ((uint)popcount((value_1.x))) + ((uint)popcount((value_1.y))) + ((uint)popcount((value_1.z))) + ((uint)popcount((value_1.w)));
        }
    }
}

uint WaveActiveCountBits_0(bool value_2, KernelContext_0 thread* kernelContext_1)
{
    uint4 _S4 = WaveActiveBallot_0(value_2);
    uint _S5 = _WaveCountBits_0(_S4, kernelContext_1);
    return _S5;
}

uint zstdgpu_MinU32_0(uint a_0, uint b_0)
{
    return min(a_0, b_0);
}

uint zstdgpu_FindFirstBitHiU32_0(uint v_0)
{
    return firstbithigh_0(v_0);
}

uint zstdgpu_Encode30BitLookbackSelf_0(uint x_0)
{
    return (x_0 & 1073741823U) | 1073741824U;
}

uint zstdgpu_Decode30BitLookbackFlags_0(uint x_1)
{
    return x_1 & 3221225472U;
}

uint zstdgpu_Decode30BitLookbackValue_0(uint x_2)
{
    return x_2 & 1073741823U;
}

uint zstdgpu_Check30BitLookbackFull_0(uint flags_0)
{
    uint _S6;
    if(flags_0 == 2147483648U)
    {
        _S6 = 1U;
    }
    else
    {
        _S6 = 0U;
    }
    return _S6;
}

uint zstdgpu_Encode30BitLookbackFull_0(uint x_3)
{
    return (x_3 & 1073741823U) | 2147483648U;
}

uint zstdgpu_GlobalExclusivePrefixSum_0(uint device* lookback_0, uint vgprExclusivePrefix_0, uint vgprCount_0, uint globalThreadIdx_0, uint tgroupThreadCnt_0, KernelContext_0 thread* kernelContext_2)
{
    uint _S7;
    uint thisBlockIndex_0 = simd_broadcast_first(globalThreadIdx_0 >> (zstdgpu_FindFirstBitHiU32_0(zstdgpu_MinU32_0(tgroupThreadCnt_0, kernelContext_2->_S3))));
    uint _S8 = WaveActiveCountBits_0(true, kernelContext_2);
    uint lastLaneId_0 = _S8 - 1U;
    uint currLaneId_0 = simd_prefix_exclusive_sum(1U);
    uint vgprInclusivePrefix_0 = vgprExclusivePrefix_0 + vgprCount_0;
    uint thisBlockExclusivePrefix_0;
    if(lastLaneId_0 == currLaneId_0)
    {
        uint vgprInclusivePrefixEncoded_0 = zstdgpu_Encode30BitLookbackSelf_0(vgprInclusivePrefix_0);
        uint _S9;
        {
        uint _metal_cas_comparand = 0U;
        atomic_compare_exchange_weak_explicit(((atomic_uint device*)(lookback_0+thisBlockIndex_0)), &_metal_cas_comparand, vgprInclusivePrefixEncoded_0, memory_order_relaxed, memory_order_relaxed);
        _S9 = _metal_cas_comparand;
        }
        if(thisBlockIndex_0 > 0U)
        {
            uint prevBlockIndex_0 = thisBlockIndex_0 - 1U;
            thisBlockExclusivePrefix_0 = 0U;
            for(;;)
            {
                uint prevBlockPrefixOrSumEncoded_0 = atomic_fetch_add_explicit(((atomic_uint device*)(lookback_0+prevBlockIndex_0)), 0U, memory_order_relaxed);
                uint flags_1 = zstdgpu_Decode30BitLookbackFlags_0(prevBlockPrefixOrSumEncoded_0);
                if(flags_1 > 0U)
                {
                    uint thisBlockExclusivePrefix_1 = thisBlockExclusivePrefix_0 + zstdgpu_Decode30BitLookbackValue_0(prevBlockPrefixOrSumEncoded_0);
                    _S7 = thisBlockExclusivePrefix_1;
                    bool _S10;
                    if((zstdgpu_Check30BitLookbackFull_0(flags_1)) > 0U)
                    {
                        _S10 = true;
                    }
                    else
                    {
                        _S10 = prevBlockIndex_0 == 0U;
                    }
                    uint _S11 = 0U;
                    if(_S10)
                    {
                        break;
                    }
                    else
                    {
                        _S11 = prevBlockIndex_0 - 1U;
                    }
                    prevBlockIndex_0 = _S11;
                    thisBlockExclusivePrefix_0 = thisBlockExclusivePrefix_1;
                }
            }
            uint _S12;
            {
            uint _metal_cas_comparand = vgprInclusivePrefixEncoded_0;
            atomic_compare_exchange_weak_explicit(((atomic_uint device*)(lookback_0+thisBlockIndex_0)), &_metal_cas_comparand, zstdgpu_Encode30BitLookbackFull_0(_S7 + vgprInclusivePrefix_0), memory_order_relaxed, memory_order_relaxed);
            _S12 = _metal_cas_comparand;
            }
            thisBlockExclusivePrefix_0 = _S7;
        }
        else
        {
            thisBlockExclusivePrefix_0 = 0U;
        }
    }
    else
    {
        thisBlockExclusivePrefix_0 = 0U;
    }
    uint _S13 = (simd_shuffle((thisBlockExclusivePrefix_0), ushort((int(lastLaneId_0)))));
    return _S13 + vgprExclusivePrefix_0;
}

struct zstdgpu_ComputePrefixSum_SRT_0
{
    uint tgOffset_2;
    uint workItemCount_1;
    uint literalsPerGroup_1;
};

[[kernel]] void ComputePrefixSum(uint3 groupId_1 [[threadgroup_position_in_grid]], uint3 threadId_0 [[thread_position_in_threadgroup]], uint _builtinWaveLaneCount_0 [[threads_per_simdgroup]], uint device* ZstdInHufWIdToHufLitId_1 [[buffer(0)]], uint device* ZstdInHufLitIdToLitStreamId_1 [[buffer(1)]], uint device* ZstdInOutLitGroupEndPerHuffmanTable_1 [[buffer(2)]], uint device* ZstdInOutLitGroupEndPerHuffmanTableLookback_1 [[buffer(3)]], zstdgpu_Counters_0 device* ZstdInOutCounters_1 [[buffer(4)]], zstdgpu_ComputePrefixSum_Consts_0 device* ZstdConstants_ComputePrefixSum_Buffer_1 [[buffer(5)]])
{
    thread KernelContext_0 kernelContext_3;
    (&kernelContext_3)->ZstdInHufWIdToHufLitId_0 = ZstdInHufWIdToHufLitId_1;
    (&kernelContext_3)->ZstdInHufLitIdToLitStreamId_0 = ZstdInHufLitIdToLitStreamId_1;
    (&kernelContext_3)->ZstdInOutLitGroupEndPerHuffmanTable_0 = ZstdInOutLitGroupEndPerHuffmanTable_1;
    (&kernelContext_3)->ZstdInOutLitGroupEndPerHuffmanTableLookback_0 = ZstdInOutLitGroupEndPerHuffmanTableLookback_1;
    (&kernelContext_3)->ZstdInOutCounters_0 = ZstdInOutCounters_1;
    (&kernelContext_3)->ZstdConstants_ComputePrefixSum_Buffer_0 = ZstdConstants_ComputePrefixSum_Buffer_1;
    uint threadId_1 = threadId_0.x;
    uint2 groupId_2 = groupId_1.xy;
    (&kernelContext_3)->_S3 = _builtinWaveLaneCount_0;
    thread zstdgpu_ComputePrefixSum_SRT_0 srt_0;
    zstdgpu_ComputePrefixSum_Consts_0 _S14 = ZstdConstants_ComputePrefixSum_Buffer_1[int(0)];
    (&srt_0)->tgOffset_2 = _S14.tgOffset_1;
    (&srt_0)->workItemCount_1 = ZstdConstants_ComputePrefixSum_Buffer_1[int(0)].workItemCount_0;
    (&srt_0)->literalsPerGroup_1 = ZstdConstants_ComputePrefixSum_Buffer_1[int(0)].literalsPerGroup_0;
    uint i_0 = zstdgpu_ConvertTo32BitGroupId_0(groupId_2, _S14.tgOffset_1) * 32U + threadId_1;
    uint _S15 = min(32U, _builtinWaveLaneCount_0);
    uint _S16 = i_0 / _S15;
    uint _S17 = simd_broadcast_first(_S16);
    uint _S18 = i_0 % _S15;
    if(i_0 >= ((&srt_0)->workItemCount_1))
    {
        return;
    }
    uint _S19 = WaveActiveCountBits_0(true, &kernelContext_3);
    uint hufLitId_0 = (&kernelContext_3)->ZstdInHufWIdToHufLitId_0[i_0];
    uint hufLitStreamCount_0;
    if(4294967295U != hufLitId_0)
    {
        uint hufLitStreamStart_0 = (&kernelContext_3)->ZstdInHufLitIdToLitStreamId_0[hufLitId_0];
        uint _S20 = hufLitId_0 + 1U;
        if(_S20 < (((&kernelContext_3)->ZstdInOutCounters_0+int(0))->HufLit_0))
        {
            hufLitStreamCount_0 = (&kernelContext_3)->ZstdInHufLitIdToLitStreamId_0[_S20] - hufLitStreamStart_0;
        }
        else
        {
            hufLitStreamCount_0 = ((&kernelContext_3)->ZstdInOutCounters_0+int(0))->HUF_Streams_0 - hufLitStreamStart_0;
        }
    }
    else
    {
        hufLitStreamCount_0 = 0U;
    }
    uint groupCount_0 = (hufLitStreamCount_0 + (&srt_0)->literalsPerGroup_1 - 1U) / (&srt_0)->literalsPerGroup_1;
    uint waveExclusiveGroupPrefix_0 = simd_prefix_exclusive_sum(groupCount_0);
    uint _S21 = zstdgpu_GlobalExclusivePrefixSum_0((&kernelContext_3)->ZstdInOutLitGroupEndPerHuffmanTableLookback_0, waveExclusiveGroupPrefix_0, groupCount_0, i_0, 32U, &kernelContext_3);
    *((&kernelContext_3)->ZstdInOutLitGroupEndPerHuffmanTable_0+i_0) = _S21 + groupCount_0;
    if(i_0 == ((&srt_0)->workItemCount_1 - 1U))
    {
        ((&kernelContext_3)->ZstdInOutCounters_0+int(0))->DecompressLiteralsGroups_0 = *((&kernelContext_3)->ZstdInOutLitGroupEndPerHuffmanTable_0+i_0);
    }
    return;
}

