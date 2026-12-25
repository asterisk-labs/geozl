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

uint firstbithigh_0(uint value_1)
{
    if(value_1 == 0U)
    {
        return 4294967295U;
    }
    uint _S3 = clz(value_1);
    return 31U - _S3;
}

uint zstdgpu_ConvertTo32BitGroupId_0(uint2 groupId_0, uint tgOffset_0)
{
    return tgOffset_0 + (((groupId_0.y) << 15U) + groupId_0.x);
}

void zstdgpu_ConvertThreadgroupIdToDecompressLiteralsInputs_0(uint device* LitGroupEndPerHuffmanTable_0, uint device* HufWIdToHufLitId_0, uint device* HufLitIdToLitStreamId_0, uint hufLitCount_0, uint hufLitStreamCountTotal_0, uint htCount_0, uint groupId_1, uint thread* htIndex_0, uint thread* htGroupStart_0, uint thread* hufLitStreamStart_0, uint thread* hufLitStreamCount_0)
{
    uint rangeLoad_0;
    *htIndex_0 = 0U;
    uint rangeBase_0 = 0U;
    uint rangeSize_0 = htCount_0;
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
        if(rangeNext_0 > 0U)
        {
            rangeLoad_0 = rangeNext_0 - 1U;
        }
        else
        {
            rangeLoad_0 = 0U;
        }
        if(groupId_1 < LitGroupEndPerHuffmanTable_0[rangeLoad_0])
        {
        }
        else
        {
            rangeBase_0 = rangeNext_0;
        }
        rangeSize_0 = rangeSize_0 - rangeTest_0;
    }
    *htIndex_0 = rangeBase_0;
    *htGroupStart_0 = 0U;
    if((*htIndex_0) > 0U)
    {
        *htGroupStart_0 = LitGroupEndPerHuffmanTable_0[*htIndex_0 - 1U];
    }
    uint hufLitId_0 = HufWIdToHufLitId_0[*htIndex_0];
    uint _S4 = hufLitId_0 + 1U;
    if(_S4 < hufLitCount_0)
    {
        rangeLoad_0 = HufLitIdToLitStreamId_0[_S4];
    }
    else
    {
        rangeLoad_0 = hufLitStreamCountTotal_0;
    }
    uint _S5 = HufLitIdToLitStreamId_0[hufLitId_0];
    *hufLitStreamStart_0 = _S5;
    *hufLitStreamCount_0 = rangeLoad_0 - _S5;
    return;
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

struct zstdgpu_OffsetAndSize_0
{
    uint offs_0;
    uint size_0;
};

struct zstdgpu_LitStreamInfo_0
{
    zstdgpu_OffsetAndSize_0 src_0;
    zstdgpu_OffsetAndSize_0 dst_0;
    uint block_0;
};

struct zstdgpu_InitHuffmanTableAndDecompressLiterals_Consts_0
{
    uint tgOffset_1;
    uint workItemCount_0;
    uint streamsPerGroup_0;
};

struct KernelContext_0
{
    uint device* ZstdInLitGroupEndPerHuffmanTable_0;
    zstdgpu_Counters_0 device* ZstdInCounters_0;
    zstdgpu_LitStreamInfo_0 device* ZstdInLitRefs_0;
    uint32_t device* ZstdInCompressedData_0;
    uint device* ZstdInHufWIdToHufLitId_0;
    uint device* ZstdInHufLitIdToLitStreamId_0;
    uchar device* ZstdInOutDecompressedLiterals_0;
    uint device* ZstdInOutDecompressedLiterals_Dwords_0;
    uchar device* ZstdInDecompressedHuffmanWeights_0;
    uchar device* ZstdInDecompressedHuffmanWeightCount_0;
    uint device* ZstdInOutBlockSizePrefix_0;
    zstdgpu_InitHuffmanTableAndDecompressLiterals_Consts_0 device* ZstdConstants_InitHuffmanTableAndDecompressLiterals_Buffer_0;
    array<uint, int(1614)> threadgroup* GS_Lds_0;
    uint _S6;
};

void zstdgpu_LdsStoreU32_0(uint offsetInUInt32_0, uint x_0, KernelContext_0 thread* kernelContext_0)
{
    (*kernelContext_0->GS_Lds_0)[offsetInUInt32_0] = x_0;
    return;
}

void zstdgpu_LdsStoreU32_1(uint offsetInUInt32_1, uint x_1, KernelContext_0 thread* kernelContext_1)
{
    (*kernelContext_1->GS_Lds_0)[offsetInUInt32_1] = x_1;
    return;
}

void zstdgpu_LdsAtomicAddU32_0(uint offsetInUInt32_2, uint x_2, KernelContext_0 thread* kernelContext_2)
{
    uint _S7 = atomic_fetch_add_explicit(((atomic_uint threadgroup*)(&(*kernelContext_2->GS_Lds_0)[offsetInUInt32_2])), x_2, memory_order_relaxed);
    return;
}

uint zstdgpu_LdsLoadU32_0(uint offsetInUInt32_3, KernelContext_0 thread* kernelContext_3)
{
    return (*kernelContext_3->GS_Lds_0)[offsetInUInt32_3];
}

uint zstdgpu_LdsLoadU32_1(uint offsetInUInt32_4, KernelContext_0 thread* kernelContext_4)
{
    return (*kernelContext_4->GS_Lds_0)[offsetInUInt32_4];
}

uint zstdgpu_FindFirstBitHiU32_0(uint v_0)
{
    return firstbithigh_0(v_0);
}

uint zstdgpu_MinU32_0(uint a_0, uint b_0)
{
    return min(a_0, b_0);
}

uint4 WaveActiveBallot_0(bool condition_0)
{
    ulong _S8 = (uint64_t(simd_ballot((condition_0))));
    return uint4(uint(_S8 & 4294967295ULL), uint(_S8 >> 32U), 0U, 0U);
}

void zstdgpu_LdsAtomicOrU32_0(uint offsetInUInt32_5, uint x_3, KernelContext_0 thread* kernelContext_5)
{
    uint _S9 = atomic_fetch_or_explicit(((atomic_uint threadgroup*)(&(*kernelContext_5->GS_Lds_0)[offsetInUInt32_5])), x_3, memory_order_relaxed);
    return;
}

void zstdgpu_GroupBallotLdsStore_0(uint laneCnt_0, uint VGPR_0, uint ballot_GroupDwStart_0, uint ballot_GroupDwCountPerBit_0, uint waveId_0, uint bitIdx_0, KernelContext_0 thread* kernelContext_6)
{
    uint4 b_1 = WaveActiveBallot_0((VGPR_0 & (1U << bitIdx_0)) != 0U);
    if(laneCnt_0 <= 16U)
    {
        uint offsetInDw_0 = ballot_GroupDwCountPerBit_0 * bitIdx_0;
        uint ballotMaskCntPerDw_0 = 32U / laneCnt_0;
        uint _S10 = waveId_0 / ballotMaskCntPerDw_0;
        uint offsetInDw_1 = offsetInDw_0 + _S10;
        uint ballotMaskIdInDw_0 = waveId_0 % ballotMaskCntPerDw_0;
        zstdgpu_LdsAtomicOrU32_0(ballot_GroupDwStart_0 + offsetInDw_1, (b_1.x) << (ballotMaskIdInDw_0 * laneCnt_0), kernelContext_6);
    }
    else
    {
        if(laneCnt_0 == 32U)
        {
            zstdgpu_LdsStoreU32_1(ballot_GroupDwStart_0 + (ballot_GroupDwCountPerBit_0 * bitIdx_0 + waveId_0), b_1.x, kernelContext_6);
        }
        else
        {
            if(laneCnt_0 == 64U)
            {
                uint _S11 = ballot_GroupDwStart_0 + (ballot_GroupDwCountPerBit_0 * bitIdx_0 + waveId_0 * 2U);
                zstdgpu_LdsStoreU32_1(_S11, b_1.x, kernelContext_6);
                zstdgpu_LdsStoreU32_1(_S11 + 1U, b_1.y, kernelContext_6);
            }
            else
            {
                uint _S12 = ballot_GroupDwStart_0 + (ballot_GroupDwCountPerBit_0 * bitIdx_0 + waveId_0 * 4U);
                zstdgpu_LdsStoreU32_1(_S12, b_1.x, kernelContext_6);
                zstdgpu_LdsStoreU32_1(_S12 + 1U, b_1.y, kernelContext_6);
                zstdgpu_LdsStoreU32_1(_S12 + 2U, b_1.z, kernelContext_6);
                zstdgpu_LdsStoreU32_1(_S12 + 3U, b_1.w, kernelContext_6);
            }
        }
    }
    return;
}

void zstdgpu_LdsAtomicMaxU32_0(uint offsetInUInt32_6, uint x_4, KernelContext_0 thread* kernelContext_7)
{
    uint _S13 = atomic_fetch_max_explicit(((atomic_uint threadgroup*)(&(*kernelContext_7->GS_Lds_0)[offsetInUInt32_6])), x_4, memory_order_relaxed);
    return;
}

uint _WaveCountBits_0(uint4 value_2, KernelContext_0 thread* kernelContext_8)
{
    switch((kernelContext_8->_S6 - 1U) / 32U)
    {
    case 0U:
    default:
        {
            return ((uint)popcount((value_2.x)));
        }
    case 1U:
        {
            return ((uint)popcount((value_2.x))) + ((uint)popcount((value_2.y)));
        }
    case 2U:
        {
            return ((uint)popcount((value_2.x))) + ((uint)popcount((value_2.y))) + ((uint)popcount((value_2.z)));
        }
    case 3U:
        {
            return ((uint)popcount((value_2.x))) + ((uint)popcount((value_2.y))) + ((uint)popcount((value_2.z))) + ((uint)popcount((value_2.w)));
        }
    }
}

uint WaveActiveCountBits_0(bool value_3, KernelContext_0 thread* kernelContext_9)
{
    uint4 _S14 = WaveActiveBallot_0(value_3);
    uint _S15 = _WaveCountBits_0(_S14, kernelContext_9);
    return _S15;
}

uint zstdgpu_CountBitsU32_0(uint v_1)
{
    return ((uint)popcount((v_1)));
}

void zstdgpu_PreInitHuffmanTableToLds_0(uchar device* HuffmanWeights_0, uchar device* HuffmanWeightCount_0, uint tableId_0, uint threadId_0, uint threadCnt_0, uint thread* outBitsMax_0, uint thread* outCodeTableSize_0, uint GS_Region_0, uint GS_RankIndex_0, uint GS_CodeAndSymbol_0, KernelContext_0 thread* kernelContext_10)
{
    uint weightId_0;
    uint bits_0;
    uint workItemNxt_0;
    uint weightCntMinusOne_0 = uint(HuffmanWeightCount_0[tableId_0]);
    uint GS_Base_0 = GS_Region_0 + 256U;
    uint GS_Base_1 = GS_Base_0 + 40U;
    uint GS_Base_2 = GS_Base_1 + 12U;
    uint GS_Base_3 = GS_Base_2 + 12U;
    uint GS_Base_4 = GS_Base_3 + 1U;
    uint i_0 = threadId_0;
    for(;;)
    {
        if((i_0 - threadId_0) < 1U)
        {
        }
        else
        {
            break;
        }
        if(i_0 < 1U)
        {
            zstdgpu_LdsStoreU32_0(GS_Base_3, 0U, kernelContext_10);
            zstdgpu_LdsStoreU32_0(GS_Base_4, 0U, kernelContext_10);
        }
        i_0 = i_0 + threadCnt_0;
    }
    i_0 = threadId_0;
    for(;;)
    {
        if((i_0 - threadId_0) < 12U)
        {
        }
        else
        {
            break;
        }
        if(i_0 < 12U)
        {
            zstdgpu_LdsStoreU32_0(GS_Base_1 + i_0, 0U, kernelContext_10);
            zstdgpu_LdsStoreU32_0(GS_RankIndex_0 + i_0, 0U, kernelContext_10);
            zstdgpu_LdsStoreU32_0(GS_Base_2 + i_0, 0U, kernelContext_10);
        }
        i_0 = i_0 + threadCnt_0;
    }
    if((kernelContext_10->_S6) <= 16U)
    {
        i_0 = threadId_0;
        for(;;)
        {
            if((i_0 - threadId_0) < 40U)
            {
            }
            else
            {
                break;
            }
            if(i_0 < 40U)
            {
                zstdgpu_LdsStoreU32_0(GS_Base_0 + i_0, 0U, kernelContext_10);
            }
            i_0 = i_0 + threadCnt_0;
        }
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    i_0 = threadId_0;
    for(;;)
    {
        if((i_0 - threadId_0) < weightCntMinusOne_0)
        {
        }
        else
        {
            break;
        }
        if(i_0 < weightCntMinusOne_0)
        {
            uint weight_0 = uint(HuffmanWeights_0[tableId_0 * 256U + i_0]);
            if(weight_0 > 0U)
            {
                weightId_0 = 1U << (weight_0 - 1U);
            }
            else
            {
                weightId_0 = 0U;
            }
            uint weightSumPerWave_0 = simd_sum(weightId_0);
            bool _S16 = simd_is_first();
            if(_S16)
            {
                zstdgpu_LdsAtomicAddU32_0(GS_Base_3, weightSumPerWave_0, kernelContext_10);
            }
        }
        i_0 = i_0 + threadCnt_0;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint _S17 = zstdgpu_LdsLoadU32_0(GS_Base_3, kernelContext_10);
    uint maxBitsUniform_0 = zstdgpu_FindFirstBitHiU32_0(_S17) + 1U;
    uint _S18 = zstdgpu_FindFirstBitHiU32_0((1U << maxBitsUniform_0) - _S17) + 1U;
    uint laneCnt_1 = zstdgpu_MinU32_0(threadCnt_0, kernelContext_10->_S6);
    uint _S19 = threadCnt_0 / laneCnt_1;
    uint _S20 = threadId_0 / laneCnt_1;
    uint waveIdx_0 = simd_broadcast_first(_S20);
    uint _S21 = weightCntMinusOne_0 + 1U;
    weightId_0 = threadId_0;
    uint waveOfs_0 = waveIdx_0;
    for(;;)
    {
        if((weightId_0 - threadId_0) < _S21)
        {
        }
        else
        {
            break;
        }
        if(weightId_0 < _S21)
        {
            uint weight_1 = uint(HuffmanWeights_0[tableId_0 * 256U + weightId_0]);
            if(weightId_0 < weightCntMinusOne_0)
            {
                if(weight_1 > 0U)
                {
                    i_0 = maxBitsUniform_0 + 1U - weight_1;
                }
                else
                {
                    i_0 = 0U;
                }
                bits_0 = i_0;
            }
            else
            {
                bits_0 = maxBitsUniform_0 + 1U - _S18;
            }
            zstdgpu_LdsStoreU32_0(GS_Region_0 + weightId_0, bits_0, kernelContext_10);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, bits_0, GS_Base_0, 8U, waveOfs_0, 0U, kernelContext_10);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, bits_0, GS_Base_0, 8U, waveOfs_0, 1U, kernelContext_10);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, bits_0, GS_Base_0, 8U, waveOfs_0, 2U, kernelContext_10);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, bits_0, GS_Base_0, 8U, waveOfs_0, 3U, kernelContext_10);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, bits_0, GS_Base_0, 8U, waveOfs_0, 4U, kernelContext_10);
            uint bitsMaxPerWave_0 = simd_max(bits_0);
            bool _S22 = simd_is_first();
            if(_S22)
            {
                zstdgpu_LdsAtomicMaxU32_0(GS_Base_4, bitsMaxPerWave_0, kernelContext_10);
            }
            zstdgpu_LdsAtomicAddU32_0(GS_Base_1 + bits_0, 1U, kernelContext_10);
            waveOfs_0 = waveOfs_0 + _S19;
        }
        weightId_0 = weightId_0 + threadCnt_0;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint _S23 = zstdgpu_LdsLoadU32_0(GS_Base_4, kernelContext_10);
    *outBitsMax_0 = _S23;
    bits_0 = threadId_0;
    for(;;)
    {
        if((bits_0 - threadId_0) < (*outBitsMax_0 + 1U))
        {
        }
        else
        {
            break;
        }
        if(bits_0 < (*outBitsMax_0 + 1U))
        {
            uint _S24 = zstdgpu_LdsLoadU32_0(GS_Base_1 + (*outBitsMax_0 - bits_0), kernelContext_10);
            uint _S25 = _S24 << bits_0;
            uint rankIndexInWave_0 = simd_prefix_exclusive_sum(_S25);
            uint rankCountPrefixInWave_0 = simd_prefix_exclusive_sum(_S24);
            zstdgpu_LdsAtomicAddU32_0(GS_RankIndex_0 + bits_0, rankIndexInWave_0, kernelContext_10);
            zstdgpu_LdsAtomicAddU32_0(GS_Base_2 + bits_0, rankCountPrefixInWave_0, kernelContext_10);
            if(laneCnt_1 < (*outBitsMax_0 + 1U))
            {
                uint _S26 = WaveActiveCountBits_0(true, kernelContext_10);
                int _S27 = int(_S26 - 1U);
                uint _S28 = (simd_shuffle((rankIndexInWave_0 + _S25), ushort((_S27))));
                uint _S29 = (simd_shuffle((rankCountPrefixInWave_0 + _S24), ushort((_S27))));
                workItemNxt_0 = bits_0 + laneCnt_1;
                for(;;)
                {
                    if(workItemNxt_0 < (*outBitsMax_0 + 1U))
                    {
                    }
                    else
                    {
                        break;
                    }
                    zstdgpu_LdsAtomicAddU32_0(GS_RankIndex_0 + workItemNxt_0, _S28, kernelContext_10);
                    zstdgpu_LdsAtomicAddU32_0(GS_Base_2 + workItemNxt_0, _S29, kernelContext_10);
                    workItemNxt_0 = workItemNxt_0 + laneCnt_1;
                }
            }
        }
        bits_0 = bits_0 + threadCnt_0;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    weightId_0 = threadId_0;
    for(;;)
    {
        if((weightId_0 - threadId_0) < _S21)
        {
        }
        else
        {
            break;
        }
        if(weightId_0 < _S21)
        {
            uint uintIdx_0 = weightId_0 >> 5U;
            uint uintOfs_0 = weightId_0 & 31U;
            uint _S30 = zstdgpu_LdsLoadU32_0(GS_Region_0 + weightId_0, kernelContext_10);
            workItemNxt_0 = 0U;
            uint prefix_0 = 0U;
            for(;;)
            {
                if(workItemNxt_0 < uintIdx_0)
                {
                }
                else
                {
                    break;
                }
                uint _S31 = zstdgpu_LdsLoadU32_0(GS_Base_0 + workItemNxt_0, kernelContext_10);
                uint mask_0 = 4294967295U & ((((_S30 >> 0U) & 1U) + 4294967295U) ^ _S31);
                uint _S32 = zstdgpu_LdsLoadU32_0(GS_Base_0 + 8U + workItemNxt_0, kernelContext_10);
                uint mask_1 = mask_0 & ((((_S30 >> 1U) & 1U) + 4294967295U) ^ _S32);
                uint _S33 = zstdgpu_LdsLoadU32_0(GS_Base_0 + 16U + workItemNxt_0, kernelContext_10);
                uint mask_2 = mask_1 & ((((_S30 >> 2U) & 1U) + 4294967295U) ^ _S33);
                uint _S34 = zstdgpu_LdsLoadU32_0(GS_Base_0 + 24U + workItemNxt_0, kernelContext_10);
                uint mask_3 = mask_2 & ((((_S30 >> 3U) & 1U) + 4294967295U) ^ _S34);
                uint _S35 = zstdgpu_LdsLoadU32_0(GS_Base_0 + 32U + workItemNxt_0, kernelContext_10);
                uint prefix_1 = prefix_0 + zstdgpu_CountBitsU32_0(mask_3 & ((((_S30 >> 4U) & 1U) + 4294967295U) ^ _S35));
                workItemNxt_0 = workItemNxt_0 + 1U;
                prefix_0 = prefix_1;
            }
            uint mask_4 = (1U << uintOfs_0) - 1U;
            uint _S36 = zstdgpu_LdsLoadU32_0(GS_Base_0 + uintIdx_0, kernelContext_10);
            uint mask_5 = mask_4 & ((((_S30 >> 0U) & 1U) + 4294967295U) ^ _S36);
            uint _S37 = zstdgpu_LdsLoadU32_0(GS_Base_0 + 8U + uintIdx_0, kernelContext_10);
            uint mask_6 = mask_5 & ((((_S30 >> 1U) & 1U) + 4294967295U) ^ _S37);
            uint _S38 = zstdgpu_LdsLoadU32_0(GS_Base_0 + 16U + uintIdx_0, kernelContext_10);
            uint mask_7 = mask_6 & ((((_S30 >> 2U) & 1U) + 4294967295U) ^ _S38);
            uint _S39 = zstdgpu_LdsLoadU32_0(GS_Base_0 + 24U + uintIdx_0, kernelContext_10);
            uint mask_8 = mask_7 & ((((_S30 >> 3U) & 1U) + 4294967295U) ^ _S39);
            uint _S40 = zstdgpu_LdsLoadU32_0(GS_Base_0 + 32U + uintIdx_0, kernelContext_10);
            uint prefix_2 = prefix_0 + zstdgpu_CountBitsU32_0(mask_8 & ((((_S30 >> 4U) & 1U) + 4294967295U) ^ _S40));
            uint bitsInv_0 = *outBitsMax_0 - _S30;
            uint _S41 = zstdgpu_LdsLoadU32_0(GS_RankIndex_0 + bitsInv_0, kernelContext_10);
            uint code_0 = _S41 + (prefix_2 << bitsInv_0);
            uint _S42 = zstdgpu_LdsLoadU32_0(GS_Base_2 + bitsInv_0, kernelContext_10);
            zstdgpu_LdsStoreU32_0(GS_CodeAndSymbol_0 + (_S42 + prefix_2), (weightId_0 << 24U) | (code_0 & 16777215U), kernelContext_10);
        }
        weightId_0 = weightId_0 + threadCnt_0;
    }
    uint _S43 = zstdgpu_LdsLoadU32_0(GS_Base_2 + *outBitsMax_0, kernelContext_10);
    *outCodeTableSize_0 = _S43;
    return;
}

uint zstdgpu_BinarySearchLds_0(uint GS_Base_5, uint start_0, uint count_0, uint key_0, uint tstMask_0, KernelContext_0 thread* kernelContext_11)
{
    uint rangeBase_1 = start_0;
    uint rangeSize_1 = count_0;
    for(;;)
    {
        if(rangeSize_1 > 1U)
        {
        }
        else
        {
            break;
        }
        uint rangeTest_1 = rangeSize_1 >> 1U;
        uint rangeNext_1 = rangeBase_1 + rangeTest_1;
        uint _S44 = zstdgpu_LdsLoadU32_1(GS_Base_5 + rangeNext_1, kernelContext_11);
        if(key_0 < (_S44 & tstMask_0))
        {
        }
        else
        {
            rangeBase_1 = rangeNext_1;
        }
        rangeSize_1 = rangeSize_1 - rangeTest_1;
    }
    return rangeBase_1;
}

uint zstdgpu_MaxU32_0(uint a_1, uint b_2)
{
    return max(a_1, b_2);
}

ulong zstdgpu_ByteOffsetLoadU64_0(uint32_t device* buffer_0, uint offset_0)
{
    uint _S45 = as_type<uint>(buffer_0[(offset_0)>>2]);
    uint _S46 = as_type<uint>(buffer_0[(offset_0 + 4U)>>2]);
    return ulong(_S45) | (ulong(_S46) << 32U);
}

uint zstdgpu_FindFirstBitHiU32_Nonzero_0(uint v_2)
{
    return 31U - firstbitlow_0(reverse_bits(v_2));
}

struct zstdgpu_HuffmanStream_0
{
    uint finalByteOffset_0;
    uint lastByteOffset_0;
    uint dataSpare_0;
    uint numBitsSpare_0;
    ulong data0_0;
    uint numBits0_0;
    uint bitsBeforeSegment_0;
    uint maxBitsPerCode_0;
    uint _32MinusMaxBitsPerCode_0;
    ulong data1_0;
    bool needsFetchSoon_0;
};

void zstdgpu_HuffmanStream_ConditionalFetch_0(zstdgpu_HuffmanStream_0 thread* stream_0, uint32_t device* thread* stream_buffer_0)
{
    if((stream_0->needsFetchSoon_0) & ((stream_0->finalByteOffset_0) < (stream_0->lastByteOffset_0)))
    {
        uint loadByteOffset_0 = stream_0->lastByteOffset_0 - 8U;
        stream_0->lastByteOffset_0 = loadByteOffset_0;
        stream_0->data1_0 = zstdgpu_ByteOffsetLoadU64_0(*stream_buffer_0, loadByteOffset_0);
    }
    stream_0->needsFetchSoon_0 = false;
    return;
}

void zstdgpu_HuffmanStream_InitWithSegment_0(zstdgpu_HuffmanStream_0 thread* stream_1, uint32_t device* thread* stream_buffer_1, uint32_t device* buffer_1, const zstdgpu_OffsetAndSize_0 thread* segment_0, uint maxBitsPerCode_1)
{
    uint _S47 = segment_0->offs_0;
    uint lastByteIdx_0 = segment_0->offs_0 + segment_0->size_0 - 1U;
    uint finalByteOffsetForU64_0 = (segment_0->offs_0) & 4294967288U;
    uint lastByteOffsetForU64_0 = lastByteIdx_0 & 4294967288U;
    uint oobBitCount_0 = (7U - (lastByteIdx_0 & 7U)) * 8U;
    ulong data64_0 = (zstdgpu_ByteOffsetLoadU64_0(buffer_1, lastByteOffsetForU64_0)) << oobBitCount_0;
    uint nonDataBitCount_0 = 32U - zstdgpu_FindFirstBitHiU32_Nonzero_0(uint(data64_0 >> 32U));
    ulong data64_1 = data64_0 << nonDataBitCount_0;
    uint keptBitCount_0 = 64U - (oobBitCount_0 + nonDataBitCount_0);
    *stream_buffer_1 = buffer_1;
    stream_1->finalByteOffset_0 = finalByteOffsetForU64_0;
    stream_1->lastByteOffset_0 = lastByteOffsetForU64_0;
    stream_1->dataSpare_0 = 0U;
    stream_1->numBitsSpare_0 = 0U;
    stream_1->bitsBeforeSegment_0 = (_S47 & 7U) * 8U;
    stream_1->data0_0 = data64_1;
    uint _S48;
    if(finalByteOffsetForU64_0 == lastByteOffsetForU64_0)
    {
        _S48 = 1073741824U + keptBitCount_0 - stream_1->bitsBeforeSegment_0;
    }
    else
    {
        _S48 = keptBitCount_0;
    }
    stream_1->numBits0_0 = _S48;
    stream_1->maxBitsPerCode_0 = maxBitsPerCode_1;
    stream_1->_32MinusMaxBitsPerCode_0 = 32U - maxBitsPerCode_1;
    stream_1->data1_0 = 0ULL;
    stream_1->needsFetchSoon_0 = true;
    zstdgpu_HuffmanStream_ConditionalFetch_0(stream_1, stream_buffer_1);
    return;
}

uint zstdgpu_HuffmanStream_GetFromFetched_0(zstdgpu_HuffmanStream_0 thread* stream_2, uint32_t device* thread* stream_buffer_2)
{
    if((stream_2->numBits0_0) < (stream_2->maxBitsPerCode_0))
    {
        stream_2->dataSpare_0 = uint((stream_2->data0_0) >> 32U);
        stream_2->numBitsSpare_0 = stream_2->numBits0_0;
        stream_2->data0_0 = stream_2->data1_0;
        uint _S49;
        if((stream_2->finalByteOffset_0) == (stream_2->lastByteOffset_0))
        {
            _S49 = 1073741888U - stream_2->bitsBeforeSegment_0;
        }
        else
        {
            _S49 = 64U;
        }
        stream_2->numBits0_0 = _S49;
        stream_2->needsFetchSoon_0 = true;
    }
    return ((stream_2->dataSpare_0) >> (stream_2->_32MinusMaxBitsPerCode_0)) | (uint((stream_2->data0_0) >> 32U) >> (stream_2->_32MinusMaxBitsPerCode_0 + stream_2->numBitsSpare_0));
}

void zstdgpu_SampleHuffmanSymbolAndBitcnt_0(uint thread* symbol_0, uint thread* bitcnt_0, uint state_0, uint GS_HuffmanTable_0, KernelContext_0 thread* kernelContext_12)
{
    uint stateIdInPair_0 = state_0 & 1U;
    uint _S50 = zstdgpu_LdsLoadU32_1(GS_HuffmanTable_0 + (state_0 >> 1U), kernelContext_12);
    uint symbolAndBitcnt_0 = _S50 >> (stateIdInPair_0 << 4U);
    *symbol_0 = (symbolAndBitcnt_0 >> 8U) & 255U;
    *bitcnt_0 = symbolAndBitcnt_0 & 255U;
    return;
}

void zstdgpu_TypedStoreU8_0(uchar device* inoutBuffer_0, uint index_0, uint value_4)
{
    *(inoutBuffer_0+index_0) = uchar(value_4);
    return;
}

uint zstdgpu_MaxI32_0(int a_2, int b_3)
{
    return uint(max(a_2, b_3));
}

void zstdgpu_HuffmanStream_Consume_0(zstdgpu_HuffmanStream_0 thread* stream_3, uint32_t device* thread* stream_buffer_3, int actualBitCount_0)
{
    int ns_0 = int(stream_3->numBitsSpare_0);
    uint data0Consumed_0 = zstdgpu_MaxI32_0(int(0), actualBitCount_0 - ns_0);
    stream_3->numBitsSpare_0 = zstdgpu_MaxI32_0(int(0), ns_0 - actualBitCount_0);
    stream_3->dataSpare_0 = (stream_3->dataSpare_0) << uint(actualBitCount_0);
    stream_3->numBits0_0 = stream_3->numBits0_0 - data0Consumed_0;
    stream_3->data0_0 = (stream_3->data0_0) << data0Consumed_0;
    return;
}

bool zstdgpu_HuffmanStream_Ended_0(const zstdgpu_HuffmanStream_0 thread* stream_4, uint32_t device* stream_buffer_4)
{
    bool _S51;
    if((stream_4->numBitsSpare_0) == 0U)
    {
        _S51 = (stream_4->numBits0_0) == 1073741824U;
    }
    else
    {
        _S51 = false;
    }
    return _S51;
}

void zstdgpu_DecompressHuffmanCompressedLiterals_0(uint32_t device* CompressedData_0, zstdgpu_LitStreamInfo_0 device* LitRefs_0, uchar device* DecompressedLiterals_0, uint device* DecompressedLiteralsAsDwords_0, uint device* BlockSizePrefix_0, uint GS_HuffmanTable_1, uint groupId_2, uint threadId_1, uint htGroupStart_1, uint htLiteralStart_0, uint htLiteralCount_0, uint streamsPerGroup_1, uint bitsMax_0, uint tgSize_0, KernelContext_0 thread* kernelContext_13)
{
    uint thisGroupLiteralStart_0 = (groupId_2 - htGroupStart_1) * streamsPerGroup_1;
    uint _S52 = zstdgpu_MinU32_0(htLiteralCount_0 - thisGroupLiteralStart_0, streamsPerGroup_1);
    uint literalIndex_0 = threadId_1;
    for(;;)
    {
        if((literalIndex_0 - threadId_1) < _S52)
        {
        }
        else
        {
            break;
        }
        if(literalIndex_0 < _S52)
        {
            zstdgpu_LitStreamInfo_0 compressedLiteral_0 = LitRefs_0[htLiteralStart_0 + thisGroupLiteralStart_0 + literalIndex_0];
            uint byteAlignedEnd_0 = compressedLiteral_0.dst_0.offs_0 + compressedLiteral_0.dst_0.size_0;
            uint dwordAlignedEnd_0 = zstdgpu_MaxU32_0(compressedLiteral_0.dst_0.offs_0, byteAlignedEnd_0 & 4294967292U);
            uint dwordAlignedBeg_0 = zstdgpu_MinU32_0((compressedLiteral_0.dst_0.offs_0 + 3U) & 4294967292U, dwordAlignedEnd_0);
            thread zstdgpu_OffsetAndSize_0 _S53 = compressedLiteral_0.src_0;
            thread zstdgpu_HuffmanStream_0 stream_5;
            thread uint32_t device* stream_buffer_5;
            zstdgpu_HuffmanStream_InitWithSegment_0(&stream_5, &stream_buffer_5, CompressedData_0, &_S53, bitsMax_0);
            thread uint symbol_1 = 0U;
            thread uint bitcnt_1 = 0U;
            uint byteCursor_0 = compressedLiteral_0.dst_0.offs_0;
            for(;;)
            {
                if(byteCursor_0 < dwordAlignedBeg_0)
                {
                }
                else
                {
                    break;
                }
                uint _S54 = zstdgpu_HuffmanStream_GetFromFetched_0(&stream_5, &stream_buffer_5);
                zstdgpu_SampleHuffmanSymbolAndBitcnt_0(&symbol_1, &bitcnt_1, _S54, GS_HuffmanTable_1, kernelContext_13);
                uint _S55 = byteCursor_0 + 1U;
                zstdgpu_TypedStoreU8_0(DecompressedLiterals_0, byteCursor_0, symbol_1);
                zstdgpu_HuffmanStream_Consume_0(&stream_5, &stream_buffer_5, int(bitcnt_1));
                zstdgpu_HuffmanStream_ConditionalFetch_0(&stream_5, &stream_buffer_5);
                byteCursor_0 = _S55;
            }
            uint _S56 = dwordAlignedEnd_0 >> 2U;
            uint dwordIdx_0 = dwordAlignedBeg_0 >> 2U;
            for(;;)
            {
                if(dwordIdx_0 < _S56)
                {
                }
                else
                {
                    break;
                }
                uint _S57 = zstdgpu_HuffmanStream_GetFromFetched_0(&stream_5, &stream_buffer_5);
                zstdgpu_SampleHuffmanSymbolAndBitcnt_0(&symbol_1, &bitcnt_1, _S57, GS_HuffmanTable_1, kernelContext_13);
                uint dword_0 = 0U | symbol_1;
                zstdgpu_HuffmanStream_Consume_0(&stream_5, &stream_buffer_5, int(bitcnt_1));
                uint _S58 = zstdgpu_HuffmanStream_GetFromFetched_0(&stream_5, &stream_buffer_5);
                zstdgpu_SampleHuffmanSymbolAndBitcnt_0(&symbol_1, &bitcnt_1, _S58, GS_HuffmanTable_1, kernelContext_13);
                uint dword_1 = dword_0 | (symbol_1 << 8U);
                zstdgpu_HuffmanStream_Consume_0(&stream_5, &stream_buffer_5, int(bitcnt_1));
                uint _S59 = zstdgpu_HuffmanStream_GetFromFetched_0(&stream_5, &stream_buffer_5);
                zstdgpu_SampleHuffmanSymbolAndBitcnt_0(&symbol_1, &bitcnt_1, _S59, GS_HuffmanTable_1, kernelContext_13);
                uint dword_2 = dword_1 | (symbol_1 << 16U);
                zstdgpu_HuffmanStream_Consume_0(&stream_5, &stream_buffer_5, int(bitcnt_1));
                uint _S60 = zstdgpu_HuffmanStream_GetFromFetched_0(&stream_5, &stream_buffer_5);
                zstdgpu_HuffmanStream_ConditionalFetch_0(&stream_5, &stream_buffer_5);
                zstdgpu_SampleHuffmanSymbolAndBitcnt_0(&symbol_1, &bitcnt_1, _S60, GS_HuffmanTable_1, kernelContext_13);
                uint dword_3 = dword_2 | (symbol_1 << 24U);
                zstdgpu_HuffmanStream_Consume_0(&stream_5, &stream_buffer_5, int(bitcnt_1));
                *(DecompressedLiteralsAsDwords_0+dwordIdx_0) = dword_3;
                dwordIdx_0 = dwordIdx_0 + 1U;
            }
            uint byteCursor_1 = dwordAlignedEnd_0;
            for(;;)
            {
                if(byteCursor_1 < byteAlignedEnd_0)
                {
                }
                else
                {
                    break;
                }
                uint _S61 = zstdgpu_HuffmanStream_GetFromFetched_0(&stream_5, &stream_buffer_5);
                zstdgpu_SampleHuffmanSymbolAndBitcnt_0(&symbol_1, &bitcnt_1, _S61, GS_HuffmanTable_1, kernelContext_13);
                uint _S62 = byteCursor_1 + 1U;
                zstdgpu_TypedStoreU8_0(DecompressedLiterals_0, byteCursor_1, symbol_1);
                zstdgpu_HuffmanStream_Consume_0(&stream_5, &stream_buffer_5, int(bitcnt_1));
                zstdgpu_HuffmanStream_ConditionalFetch_0(&stream_5, &stream_buffer_5);
                byteCursor_1 = _S62;
            }
            thread zstdgpu_HuffmanStream_0 _S63 = stream_5;
            bool _S64 = zstdgpu_HuffmanStream_Ended_0(&_S63, stream_buffer_5);
            if(!_S64)
            {
                *(BlockSizePrefix_0+compressedLiteral_0.block_0) = 2692349976U;
            }
        }
        literalIndex_0 = literalIndex_0 + tgSize_0;
    }
    return;
}

struct zstdgpu_InitHuffmanTableAndDecompressLiterals_SRT_0
{
    uint tgOffset_2;
    uint workItemCount_1;
    uint streamsPerGroup_2;
};

void zstdgpu_ShaderEntry_InitHuffmanTable_And_DecompressLiterals_0(zstdgpu_InitHuffmanTableAndDecompressLiterals_SRT_0 thread* srt_0, uint device* thread* srt_inLitGroupEndPerHuffmanTable_0, zstdgpu_Counters_0 device* thread* srt_inCounters_0, zstdgpu_LitStreamInfo_0 device* thread* srt_inLitRefs_0, uint32_t device* thread* srt_inCompressedData_0, uint device* thread* srt_inHufWIdToHufLitId_0, uint device* thread* srt_inHufLitIdToLitStreamId_0, uchar device* thread* srt_inoutDecompressedLiterals_0, uint device* thread* srt_inoutDecompressedLiterals_Dwords_0, uchar device* thread* srt_inDecompressedHuffmanWeights_0, uchar device* thread* srt_inDecompressedHuffmanWeightCount_0, uint device* thread* srt_inoutBlockSizePrefix_0, uint groupId_3, uint threadId_2, uint tgSize_1, KernelContext_0 thread* kernelContext_14)
{
    thread uint htIndex_1 = 0U;
    thread uint htGroupStart_2 = 0U;
    thread uint htLiteralStart_1 = 0U;
    thread uint htLiteralCount_1 = 0U;
    zstdgpu_ConvertThreadgroupIdToDecompressLiteralsInputs_0(*srt_inLitGroupEndPerHuffmanTable_0, *srt_inHufWIdToHufLitId_0, *srt_inHufLitIdToLitStreamId_0, (*srt_inCounters_0)[int(0)].HufLit_0, (*srt_inCounters_0)[int(0)].HUF_Streams_0, (*srt_inCounters_0)[int(0)].Blocks_CMP_0, groupId_3, &htIndex_1, &htGroupStart_2, &htLiteralStart_1, &htLiteralCount_1);
    thread uint bitsMax_1 = 0U;
    thread uint codeTableSize_0 = 0U;
    zstdgpu_PreInitHuffmanTableToLds_0(*srt_inDecompressedHuffmanWeights_0, *srt_inDecompressedHuffmanWeightCount_0, htIndex_1, threadId_2, tgSize_1, &bitsMax_1, &codeTableSize_0, 256U, 578U, 0U, kernelContext_14);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint _S65 = zstdgpu_LdsLoadU32_0(578U + bitsMax_1, kernelContext_14);
    uint _S66 = _S65 >> 1U;
    uint statePairId_0 = threadId_2;
    for(;;)
    {
        if((statePairId_0 - threadId_2) < _S66)
        {
        }
        else
        {
            break;
        }
        if(statePairId_0 < _S66)
        {
            uint stateId0_0 = statePairId_0 << 1U;
            uint stateId1_0 = stateId0_0 + 1U;
            uint _S67 = zstdgpu_BinarySearchLds_0(0U, 0U, codeTableSize_0, stateId0_0, 16777215U, kernelContext_14);
            uint _S68 = zstdgpu_BinarySearchLds_0(0U, 0U, codeTableSize_0, stateId1_0, 16777215U, kernelContext_14);
            uint _S69 = zstdgpu_BinarySearchLds_0(578U, 0U, bitsMax_1 + 1U, stateId0_0, 4294967295U, kernelContext_14);
            uint _S70 = zstdgpu_BinarySearchLds_0(578U, 0U, bitsMax_1 + 1U, stateId1_0, 4294967295U, kernelContext_14);
            uint _S71 = zstdgpu_LdsLoadU32_0(_S67, kernelContext_14);
            uint symbol0_0 = _S71 >> 24U;
            uint _S72 = zstdgpu_LdsLoadU32_0(_S68, kernelContext_14);
            zstdgpu_LdsStoreU32_0(590U + statePairId_0, ((((_S72 >> 24U) << 8U) | (bitsMax_1 - _S70)) << 16U) | ((symbol0_0 << 8U) | (bitsMax_1 - _S69)), kernelContext_14);
        }
        statePairId_0 = statePairId_0 + tgSize_1;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    zstdgpu_DecompressHuffmanCompressedLiterals_0(*srt_inCompressedData_0, *srt_inLitRefs_0, *srt_inoutDecompressedLiterals_0, *srt_inoutDecompressedLiterals_Dwords_0, *srt_inoutBlockSizePrefix_0, 590U, groupId_3, threadId_2, htGroupStart_2, htLiteralStart_1, htLiteralCount_1, srt_0->streamsPerGroup_2, bitsMax_1, tgSize_1, kernelContext_14);
    return;
}

[[kernel]] void InitHuffmanTableAndDecompressLiterals(uint3 groupId2_0 [[threadgroup_position_in_grid]], uint3 i_1 [[thread_position_in_threadgroup]], uint _builtinWaveLaneCount_0 [[threads_per_simdgroup]], uint device* ZstdInLitGroupEndPerHuffmanTable_1 [[buffer(0)]], zstdgpu_Counters_0 device* ZstdInCounters_1 [[buffer(1)]], zstdgpu_LitStreamInfo_0 device* ZstdInLitRefs_1 [[buffer(2)]], uint32_t device* ZstdInCompressedData_1 [[buffer(3)]], uint device* ZstdInHufWIdToHufLitId_1 [[buffer(4)]], uint device* ZstdInHufLitIdToLitStreamId_1 [[buffer(5)]], uchar device* ZstdInOutDecompressedLiterals_1 [[buffer(6)]], uint device* ZstdInOutDecompressedLiterals_Dwords_1 [[buffer(7)]], uchar device* ZstdInDecompressedHuffmanWeights_1 [[buffer(8)]], uchar device* ZstdInDecompressedHuffmanWeightCount_1 [[buffer(9)]], uint device* ZstdInOutBlockSizePrefix_1 [[buffer(10)]], zstdgpu_InitHuffmanTableAndDecompressLiterals_Consts_0 device* ZstdConstants_InitHuffmanTableAndDecompressLiterals_Buffer_1 [[buffer(11)]])
{
    thread KernelContext_0 kernelContext_15;
    (&kernelContext_15)->ZstdInLitGroupEndPerHuffmanTable_0 = ZstdInLitGroupEndPerHuffmanTable_1;
    (&kernelContext_15)->ZstdInCounters_0 = ZstdInCounters_1;
    (&kernelContext_15)->ZstdInLitRefs_0 = ZstdInLitRefs_1;
    (&kernelContext_15)->ZstdInCompressedData_0 = ZstdInCompressedData_1;
    (&kernelContext_15)->ZstdInHufWIdToHufLitId_0 = ZstdInHufWIdToHufLitId_1;
    (&kernelContext_15)->ZstdInHufLitIdToLitStreamId_0 = ZstdInHufLitIdToLitStreamId_1;
    (&kernelContext_15)->ZstdInOutDecompressedLiterals_0 = ZstdInOutDecompressedLiterals_1;
    (&kernelContext_15)->ZstdInOutDecompressedLiterals_Dwords_0 = ZstdInOutDecompressedLiterals_Dwords_1;
    (&kernelContext_15)->ZstdInDecompressedHuffmanWeights_0 = ZstdInDecompressedHuffmanWeights_1;
    (&kernelContext_15)->ZstdInDecompressedHuffmanWeightCount_0 = ZstdInDecompressedHuffmanWeightCount_1;
    (&kernelContext_15)->ZstdInOutBlockSizePrefix_0 = ZstdInOutBlockSizePrefix_1;
    (&kernelContext_15)->ZstdConstants_InitHuffmanTableAndDecompressLiterals_Buffer_0 = ZstdConstants_InitHuffmanTableAndDecompressLiterals_Buffer_1;
    threadgroup array<uint, int(1614)> GS_Lds_1;
    (&kernelContext_15)->GS_Lds_0 = &GS_Lds_1;
    uint i_2 = i_1.x;
    uint2 groupId2_1 = groupId2_0.xy;
    (&kernelContext_15)->_S6 = _builtinWaveLaneCount_0;
    thread uint device* srt_inLitGroupEndPerHuffmanTable_1 = ZstdInLitGroupEndPerHuffmanTable_1;
    thread zstdgpu_Counters_0 device* srt_inCounters_1 = ZstdInCounters_1;
    thread zstdgpu_LitStreamInfo_0 device* srt_inLitRefs_1 = ZstdInLitRefs_1;
    thread uint32_t device* srt_inCompressedData_1 = ZstdInCompressedData_1;
    thread uint device* srt_inHufWIdToHufLitId_1 = ZstdInHufWIdToHufLitId_1;
    thread uint device* srt_inHufLitIdToLitStreamId_1 = ZstdInHufLitIdToLitStreamId_1;
    thread uchar device* srt_inoutDecompressedLiterals_1 = ZstdInOutDecompressedLiterals_1;
    thread uint device* srt_inoutDecompressedLiterals_Dwords_1 = ZstdInOutDecompressedLiterals_Dwords_1;
    thread uchar device* srt_inDecompressedHuffmanWeights_1 = ZstdInDecompressedHuffmanWeights_1;
    thread uchar device* srt_inDecompressedHuffmanWeightCount_1 = ZstdInDecompressedHuffmanWeightCount_1;
    thread uint device* srt_inoutBlockSizePrefix_1 = ZstdInOutBlockSizePrefix_1;
    thread zstdgpu_InitHuffmanTableAndDecompressLiterals_SRT_0 srt_1;
    zstdgpu_InitHuffmanTableAndDecompressLiterals_Consts_0 _S73 = ZstdConstants_InitHuffmanTableAndDecompressLiterals_Buffer_1[int(0)];
    (&srt_1)->tgOffset_2 = _S73.tgOffset_1;
    (&srt_1)->workItemCount_1 = ZstdConstants_InitHuffmanTableAndDecompressLiterals_Buffer_1[int(0)].workItemCount_0;
    (&srt_1)->streamsPerGroup_2 = ZstdConstants_InitHuffmanTableAndDecompressLiterals_Buffer_1[int(0)].streamsPerGroup_0;
    uint groupId_4 = zstdgpu_ConvertTo32BitGroupId_0(groupId2_1, _S73.tgOffset_1);
    if(groupId_4 >= (ZstdInCounters_1[int(0)].DecompressLiteralsGroups_0))
    {
        return;
    }
    zstdgpu_ShaderEntry_InitHuffmanTable_And_DecompressLiterals_0(&srt_1, &srt_inLitGroupEndPerHuffmanTable_1, &srt_inCounters_1, &srt_inLitRefs_1, &srt_inCompressedData_1, &srt_inHufWIdToHufLitId_1, &srt_inHufLitIdToLitStreamId_1, &srt_inoutDecompressedLiterals_1, &srt_inoutDecompressedLiterals_Dwords_1, &srt_inDecompressedHuffmanWeights_1, &srt_inDecompressedHuffmanWeightCount_1, &srt_inoutBlockSizePrefix_1, groupId_4, i_2, 32U, &kernelContext_15);
    return;
}

