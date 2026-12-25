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

uint zstdgpu_ComputeFseDataStartLLen_0(uint indexLLen_0, uint cmpBlockCount_0)
{
    return 256U + cmpBlockCount_0 * 128U + indexLLen_0 * 512U;
}

uint zstdgpu_ComputeFseDataStartOffs_0(uint indexOffs_0, uint cmpBlockCount_1)
{
    return 768U + cmpBlockCount_1 * 640U + indexOffs_0 * 256U;
}

uint zstdgpu_ComputeFseDataStartMLen_0(uint indexMLen_0, uint cmpBlockCount_2)
{
    return 1024U + cmpBlockCount_2 * 896U + indexMLen_0 * 512U;
}

uint zstdgpu_ComputeFseDataStartHufW_0(uint indexHufW_0, uint SLANG_anonymous_1_0)
{
    return 256U + indexHufW_0 * 128U;
}

uint zstdgpu_MinU32_0(uint a_0, uint b_0)
{
    return min(a_0, b_0);
}

uint zstdgpu_AlignUp_0(uint offset_0, uint alignment_0)
{
    uint alignmentBits_0 = alignment_0 - 1U;
    return (offset_0 + alignmentBits_0) & (~alignmentBits_0);
}

struct zstdgpu_FseInfo_0
{
    uint fseProbCountAndAccuracyLog2_0;
};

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

struct zstdgpu_InitFseTable_Consts_0
{
    uint tgOffset_1;
    uint workItemCount_0;
    uint tableType_0;
};

struct KernelContext_0
{
    short device* ZstdInFseProbs_0;
    uint device* ZstdInOutFseElems_0;
    zstdgpu_FseInfo_0 device* ZstdInFseInfos_0;
    zstdgpu_Counters_0 device* ZstdInCounters_0;
    zstdgpu_InitFseTable_Consts_0 device* ZstdConstants_InitFseTable_Buffer_0;
    uint _S2;
    array<uint, int(803)> threadgroup* Lds_0;
};

void zstdgpu_LdsStoreU32_0(uint offsetInUInt32_0, uint x_0, KernelContext_0 thread* kernelContext_0)
{
    (*kernelContext_0->Lds_0)[offsetInUInt32_0] = x_0;
    return;
}

void zstdgpu_LdsStoreU32_1(uint offsetInUInt32_1, uint x_1, KernelContext_0 thread* kernelContext_1)
{
    (*kernelContext_1->Lds_0)[offsetInUInt32_1] = x_1;
    return;
}

uint4 WaveActiveBallot_0(bool condition_0)
{
    ulong _S3 = (uint64_t(simd_ballot((condition_0))));
    return uint4(uint(_S3 & 4294967295ULL), uint(_S3 >> 32U), 0U, 0U);
}

uint _WaveCountBits_0(uint4 value_1, KernelContext_0 thread* kernelContext_2)
{
    switch((kernelContext_2->_S2 - 1U) / 32U)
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

uint WaveActiveCountBits_0(bool value_2, KernelContext_0 thread* kernelContext_3)
{
    uint4 _S4 = WaveActiveBallot_0(value_2);
    uint _S5 = _WaveCountBits_0(_S4, kernelContext_3);
    return _S5;
}

uint zstdgpu_LdsLoadU32_0(uint offsetInUInt32_2, KernelContext_0 thread* kernelContext_4)
{
    return (*kernelContext_4->Lds_0)[offsetInUInt32_2];
}

void zstdgpu_LdsAtomicMinU32_0(uint offsetInUInt32_3, uint x_2, KernelContext_0 thread* kernelContext_5)
{
    uint _S6 = atomic_fetch_min_explicit(((atomic_uint threadgroup*)(&(*kernelContext_5->Lds_0)[offsetInUInt32_3])), x_2, memory_order_relaxed);
    return;
}

void zstdgpu_LdsAtomicMaxU32_0(uint offsetInUInt32_4, uint x_3, KernelContext_0 thread* kernelContext_6)
{
    uint _S7 = atomic_fetch_max_explicit(((atomic_uint threadgroup*)(&(*kernelContext_6->Lds_0)[offsetInUInt32_4])), x_3, memory_order_relaxed);
    return;
}

void zstdgpu_LdsAtomicOrU32_0(uint offsetInUInt32_5, uint x_4, KernelContext_0 thread* kernelContext_7)
{
    uint _S8 = atomic_fetch_or_explicit(((atomic_uint threadgroup*)(&(*kernelContext_7->Lds_0)[offsetInUInt32_5])), x_4, memory_order_relaxed);
    return;
}

void zstdgpu_GroupBallotLdsStore_0(uint laneCnt_0, uint VGPR_0, uint ballot_GroupDwStart_0, uint ballot_GroupDwCountPerBit_0, uint waveId_0, uint bitIdx_0, KernelContext_0 thread* kernelContext_8)
{
    uint4 b_1 = WaveActiveBallot_0((VGPR_0 & (1U << bitIdx_0)) != 0U);
    if(laneCnt_0 <= 16U)
    {
        uint offsetInDw_0 = ballot_GroupDwCountPerBit_0 * bitIdx_0;
        uint ballotMaskCntPerDw_0 = 32U / laneCnt_0;
        uint _S9 = waveId_0 / ballotMaskCntPerDw_0;
        uint offsetInDw_1 = offsetInDw_0 + _S9;
        uint ballotMaskIdInDw_0 = waveId_0 % ballotMaskCntPerDw_0;
        zstdgpu_LdsAtomicOrU32_0(ballot_GroupDwStart_0 + offsetInDw_1, (b_1.x) << (ballotMaskIdInDw_0 * laneCnt_0), kernelContext_8);
    }
    else
    {
        if(laneCnt_0 == 32U)
        {
            zstdgpu_LdsStoreU32_1(ballot_GroupDwStart_0 + (ballot_GroupDwCountPerBit_0 * bitIdx_0 + waveId_0), b_1.x, kernelContext_8);
        }
        else
        {
            if(laneCnt_0 == 64U)
            {
                uint _S10 = ballot_GroupDwStart_0 + (ballot_GroupDwCountPerBit_0 * bitIdx_0 + waveId_0 * 2U);
                zstdgpu_LdsStoreU32_1(_S10, b_1.x, kernelContext_8);
                zstdgpu_LdsStoreU32_1(_S10 + 1U, b_1.y, kernelContext_8);
            }
            else
            {
                uint _S11 = ballot_GroupDwStart_0 + (ballot_GroupDwCountPerBit_0 * bitIdx_0 + waveId_0 * 4U);
                zstdgpu_LdsStoreU32_1(_S11, b_1.x, kernelContext_8);
                zstdgpu_LdsStoreU32_1(_S11 + 1U, b_1.y, kernelContext_8);
                zstdgpu_LdsStoreU32_1(_S11 + 2U, b_1.z, kernelContext_8);
                zstdgpu_LdsStoreU32_1(_S11 + 3U, b_1.w, kernelContext_8);
            }
        }
    }
    return;
}

uint zstdgpu_CountBitsU32_0(uint v_0)
{
    return ((uint)popcount((v_0)));
}

uint zstdgpu_FindFirstBitHiU32_0(uint v_1)
{
    return firstbithigh_0(v_1);
}

uint zstdgpu_PackFseElem_0(uint symbol_0, uint bitcnt_0, uint nstate_0)
{
    return ((nstate_0 << 16U) | (bitcnt_0 << 8U)) | symbol_0;
}

struct zstdgpu_InitFseTable_SRT_0
{
    uint tgOffset_2;
    uint workItemCount_1;
    uint tableType_1;
    uint tableStartIndex_0;
    uint tableDataStart_0;
    uint tableDataCount_0;
};

void zstdgpu_ShaderEntry_InitFseTable_0(zstdgpu_InitFseTable_SRT_0 thread* srt_0, short device* thread* srt_inFseProbs_0, uint device* thread* srt_inoutFseElems_0, zstdgpu_FseInfo_0 device* thread* srt_inFseInfos_0, zstdgpu_Counters_0 device* thread* srt_inCounters_0, uint groupId_1, uint i_0, KernelContext_0 thread* kernelContext_9)
{
    uint positiveFrq_0;
    uint wave_0;
    uint This_Wave_NegativeFrqSymStart_0;
    uint This_Wave_PositiveFrqSymCount_0;
    uint This_Wave_PositiveFrqSumStart_0;
    int frq_0;
    uint laneCnt_1 = zstdgpu_MinU32_0(128U, kernelContext_9->_S2);
    uint _S12 = 128U / laneCnt_1;
    uint _S13 = i_0 / laneCnt_1;
    uint waveIdx_0 = simd_broadcast_first(_S13);
    uint tableIndex_0 = srt_0->tableStartIndex_0 + groupId_1;
    uint _S14 = tableIndex_0 * 64U;
    uint _S15 = srt_0->tableDataStart_0 + groupId_1 * srt_0->tableDataCount_0;
    zstdgpu_FseInfo_0 fseInfo_0 = (*srt_inFseInfos_0)[256U + tableIndex_0];
    uint accuracyLog2_0 = (fseInfo_0.fseProbCountAndAccuracyLog2_0) >> 8U;
    uint frqDataCount_0 = zstdgpu_MinU32_0((fseInfo_0.fseProbCountAndAccuracyLog2_0) & 255U, 64U);
    uint tblAllDataCount_0 = zstdgpu_MinU32_0(1U << accuracyLog2_0, 512U);
    uint _S16 = zstdgpu_AlignUp_0(frqDataCount_0, 128U);
    uint _S17 = zstdgpu_AlignUp_0(tblAllDataCount_0, 128U);
    if(i_0 == 0U)
    {
        zstdgpu_LdsStoreU32_0(288U, tblAllDataCount_0, kernelContext_9);
        zstdgpu_LdsStoreU32_0(289U, 0U, kernelContext_9);
        zstdgpu_LdsStoreU32_0(290U, 0U, kernelContext_9);
    }
    uint symbol_1 = i_0;
    for(;;)
    {
        if((symbol_1 - i_0) < _S16)
        {
        }
        else
        {
            break;
        }
        if(symbol_1 < _S16)
        {
            if(symbol_1 < frqDataCount_0)
            {
                frq_0 = int((*srt_inFseProbs_0)[_S14 + symbol_1]);
            }
            else
            {
                frq_0 = int(0);
            }
            bool isNegativeFrq_0 = frq_0 == int(-1);
            bool isPositiveFrq_0 = frq_0 > int(0);
            if(isPositiveFrq_0)
            {
                positiveFrq_0 = uint(frq_0);
            }
            else
            {
                positiveFrq_0 = 0U;
            }
            uint _S18 = WaveActiveCountBits_0(isNegativeFrq_0, kernelContext_9);
            uint _S19 = WaveActiveCountBits_0(isPositiveFrq_0, kernelContext_9);
            uint WaveWide_PositiveFrqSum_0 = simd_sum(positiveFrq_0);
            threadgroup_barrier(mem_flags::mem_threadgroup);
            bool _S20 = simd_is_first();
            if(_S20)
            {
                zstdgpu_LdsStoreU32_0(192U + waveIdx_0, _S18, kernelContext_9);
                zstdgpu_LdsStoreU32_0(224U + waveIdx_0, _S19, kernelContext_9);
                zstdgpu_LdsStoreU32_0(256U + waveIdx_0, WaveWide_PositiveFrqSum_0, kernelContext_9);
            }
            uint _S21 = zstdgpu_LdsLoadU32_0(288U, kernelContext_9);
            uint _S22 = zstdgpu_LdsLoadU32_0(289U, kernelContext_9);
            uint _S23 = zstdgpu_LdsLoadU32_0(290U, kernelContext_9);
            threadgroup_barrier(mem_flags::mem_threadgroup);
            wave_0 = 0U;
            This_Wave_NegativeFrqSymStart_0 = _S21;
            This_Wave_PositiveFrqSymCount_0 = _S22;
            This_Wave_PositiveFrqSumStart_0 = _S23;
            for(;;)
            {
                if(wave_0 < waveIdx_0)
                {
                }
                else
                {
                    break;
                }
                uint _S24 = zstdgpu_LdsLoadU32_0(192U + wave_0, kernelContext_9);
                uint This_Wave_NegativeFrqSymStart_1 = This_Wave_NegativeFrqSymStart_0 - _S24;
                uint _S25 = zstdgpu_LdsLoadU32_0(224U + wave_0, kernelContext_9);
                uint This_Wave_PositiveFrqSymCount_1 = This_Wave_PositiveFrqSymCount_0 + _S25;
                uint _S26 = zstdgpu_LdsLoadU32_0(256U + wave_0, kernelContext_9);
                uint This_Wave_PositiveFrqSumStart_1 = This_Wave_PositiveFrqSumStart_0 + _S26;
                wave_0 = wave_0 + 1U;
                This_Wave_NegativeFrqSymStart_0 = This_Wave_NegativeFrqSymStart_1;
                This_Wave_PositiveFrqSymCount_0 = This_Wave_PositiveFrqSymCount_1;
                This_Wave_PositiveFrqSumStart_0 = This_Wave_PositiveFrqSumStart_1;
            }
            uint Candidate_BlockWide_NegativeFrqSymStart_0 = This_Wave_NegativeFrqSymStart_0 - _S18;
            uint Candidate_BlockWide_PositiveFrqSymCount_0 = This_Wave_PositiveFrqSymCount_0 + _S19;
            uint Candidate_BlockWide_PositiveFrqSumStart_0 = This_Wave_PositiveFrqSumStart_0 + WaveWide_PositiveFrqSum_0;
            bool _S27 = simd_is_first();
            if(_S27)
            {
                zstdgpu_LdsAtomicMinU32_0(288U, Candidate_BlockWide_NegativeFrqSymStart_0, kernelContext_9);
                zstdgpu_LdsAtomicMaxU32_0(289U, Candidate_BlockWide_PositiveFrqSymCount_0, kernelContext_9);
                zstdgpu_LdsAtomicMaxU32_0(290U, Candidate_BlockWide_PositiveFrqSumStart_0, kernelContext_9);
            }
            if(isNegativeFrq_0)
            {
                uint _S28 = simd_prefix_exclusive_sum(1U);
                zstdgpu_LdsStoreU32_0(291U + (This_Wave_NegativeFrqSymStart_0 - _S28 - 1U), symbol_1, kernelContext_9);
            }
            if(isPositiveFrq_0)
            {
                uint _S29 = simd_prefix_exclusive_sum(1U);
                uint positiveFrqSymIndex_0 = This_Wave_PositiveFrqSymCount_0 + _S29;
                uint _S30 = simd_prefix_exclusive_sum(positiveFrq_0);
                zstdgpu_LdsStoreU32_0(positiveFrqSymIndex_0, (symbol_1 << 24U) | (This_Wave_PositiveFrqSumStart_0 + _S30), kernelContext_9);
            }
        }
        symbol_1 = symbol_1 + 128U;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint _S31 = zstdgpu_LdsLoadU32_0(288U, kernelContext_9);
    uint _S32 = zstdgpu_LdsLoadU32_0(289U, kernelContext_9);
    uint _S33 = zstdgpu_LdsLoadU32_0(290U, kernelContext_9);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    zstdgpu_LdsStoreU32_0(289U, 0U, kernelContext_9);
    uint _S34 = (tblAllDataCount_0 >> 1U) + (tblAllDataCount_0 >> 3U) + 3U;
    uint _S35 = tblAllDataCount_0 - 1U;
    positiveFrq_0 = i_0;
    for(;;)
    {
        if((positiveFrq_0 - i_0) < _S17)
        {
        }
        else
        {
            break;
        }
        if(positiveFrq_0 < _S17)
        {
            uint positiveFrqSymIndex_1 = (positiveFrq_0 * _S34) & _S35;
            bool isPositiveFrqSymIndex_0 = positiveFrqSymIndex_1 < _S31;
            uint _S36 = WaveActiveCountBits_0(isPositiveFrqSymIndex_0, kernelContext_9);
            threadgroup_barrier(mem_flags::mem_threadgroup);
            bool _S37 = simd_is_first();
            if(_S37)
            {
                zstdgpu_LdsStoreU32_0(224U + waveIdx_0, _S36, kernelContext_9);
            }
            uint _S38 = zstdgpu_LdsLoadU32_0(289U, kernelContext_9);
            threadgroup_barrier(mem_flags::mem_threadgroup);
            wave_0 = 0U;
            This_Wave_NegativeFrqSymStart_0 = _S38;
            for(;;)
            {
                if(wave_0 < waveIdx_0)
                {
                }
                else
                {
                    break;
                }
                uint _S39 = zstdgpu_LdsLoadU32_0(224U + wave_0, kernelContext_9);
                uint This_Wave_PositiveFrqSymIndexStart_0 = This_Wave_NegativeFrqSymStart_0 + _S39;
                wave_0 = wave_0 + 1U;
                This_Wave_NegativeFrqSymStart_0 = This_Wave_PositiveFrqSymIndexStart_0;
            }
            if(isPositiveFrqSymIndex_0)
            {
                symbol_1 = 1U;
            }
            else
            {
                symbol_1 = 0U;
            }
            uint _S40 = simd_prefix_exclusive_sum(symbol_1);
            uint positiveFrqSymIndexStart_0 = This_Wave_NegativeFrqSymStart_0 + _S40;
            bool _S41;
            if(isPositiveFrqSymIndex_0)
            {
                _S41 = positiveFrqSymIndexStart_0 < _S33;
            }
            else
            {
                _S41 = false;
            }
            uint _S42 = WaveActiveCountBits_0(_S41, kernelContext_9);
            uint positiveFrqSymIndexCount_0 = This_Wave_NegativeFrqSymStart_0 + _S42;
            bool _S43 = simd_is_first();
            if(_S43)
            {
                zstdgpu_LdsAtomicMaxU32_0(289U, positiveFrqSymIndexCount_0, kernelContext_9);
            }
            bool _S44;
            if(isPositiveFrqSymIndex_0)
            {
                _S44 = positiveFrqSymIndexStart_0 < _S33;
            }
            else
            {
                _S44 = false;
            }
            if(_S44)
            {
                This_Wave_PositiveFrqSymCount_0 = 0U;
                This_Wave_PositiveFrqSumStart_0 = _S32;
                for(;;)
                {
                    if(This_Wave_PositiveFrqSumStart_0 > 1U)
                    {
                    }
                    else
                    {
                        break;
                    }
                    uint compactedSymIndexOfs_0 = This_Wave_PositiveFrqSumStart_0 >> 1U;
                    uint compactedSymIndexNxt_0 = This_Wave_PositiveFrqSymCount_0 + compactedSymIndexOfs_0;
                    uint _S45 = zstdgpu_LdsLoadU32_0(compactedSymIndexNxt_0, kernelContext_9);
                    if(positiveFrqSymIndexStart_0 < (_S45 & 16777215U))
                    {
                    }
                    else
                    {
                        This_Wave_PositiveFrqSymCount_0 = compactedSymIndexNxt_0;
                    }
                    This_Wave_PositiveFrqSumStart_0 = This_Wave_PositiveFrqSumStart_0 - compactedSymIndexOfs_0;
                }
                uint _S46 = zstdgpu_LdsLoadU32_0(This_Wave_PositiveFrqSymCount_0, kernelContext_9);
                zstdgpu_LdsStoreU32_0(291U + positiveFrqSymIndex_1, _S46 >> 24U, kernelContext_9);
            }
        }
        positiveFrq_0 = positiveFrq_0 + 128U;
    }
    if((kernelContext_9->_S2) <= 16U)
    {
        positiveFrq_0 = i_0;
        for(;;)
        {
            if((positiveFrq_0 - i_0) < 128U)
            {
            }
            else
            {
                break;
            }
            if(positiveFrq_0 < 128U)
            {
                zstdgpu_LdsStoreU32_0(64U + positiveFrq_0, 0U, kernelContext_9);
            }
            positiveFrq_0 = positiveFrq_0 + 128U;
        }
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    positiveFrq_0 = i_0;
    wave_0 = waveIdx_0;
    for(;;)
    {
        if((positiveFrq_0 - i_0) < tblAllDataCount_0)
        {
        }
        else
        {
            break;
        }
        if(positiveFrq_0 < tblAllDataCount_0)
        {
            uint _S47 = zstdgpu_LdsLoadU32_0(291U + positiveFrq_0, kernelContext_9);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, _S47, 64U, 16U, wave_0, 0U, kernelContext_9);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, _S47, 64U, 16U, wave_0, 1U, kernelContext_9);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, _S47, 64U, 16U, wave_0, 2U, kernelContext_9);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, _S47, 64U, 16U, wave_0, 3U, kernelContext_9);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, _S47, 64U, 16U, wave_0, 4U, kernelContext_9);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, _S47, 64U, 16U, wave_0, 5U, kernelContext_9);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, _S47, 64U, 16U, wave_0, 6U, kernelContext_9);
            zstdgpu_GroupBallotLdsStore_0(laneCnt_1, _S47, 64U, 16U, wave_0, 7U, kernelContext_9);
            wave_0 = wave_0 + _S12;
        }
        positiveFrq_0 = positiveFrq_0 + 128U;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    positiveFrq_0 = i_0;
    for(;;)
    {
        if((positiveFrq_0 - i_0) < tblAllDataCount_0)
        {
        }
        else
        {
            break;
        }
        if(positiveFrq_0 < tblAllDataCount_0)
        {
            uint uintIdx_0 = positiveFrq_0 >> 5U;
            uint uintOfs_0 = positiveFrq_0 & 31U;
            uint _S48 = zstdgpu_LdsLoadU32_0(291U + positiveFrq_0, kernelContext_9);
            This_Wave_NegativeFrqSymStart_0 = 0U;
            This_Wave_PositiveFrqSymCount_0 = 0U;
            for(;;)
            {
                if(This_Wave_NegativeFrqSymStart_0 < uintIdx_0)
                {
                }
                else
                {
                    break;
                }
                uint _S49 = zstdgpu_LdsLoadU32_0(64U + This_Wave_NegativeFrqSymStart_0, kernelContext_9);
                uint mask_0 = 4294967295U & ((((_S48 >> 0U) & 1U) + 4294967295U) ^ _S49);
                uint _S50 = zstdgpu_LdsLoadU32_0(80U + This_Wave_NegativeFrqSymStart_0, kernelContext_9);
                uint mask_1 = mask_0 & ((((_S48 >> 1U) & 1U) + 4294967295U) ^ _S50);
                uint _S51 = zstdgpu_LdsLoadU32_0(96U + This_Wave_NegativeFrqSymStart_0, kernelContext_9);
                uint mask_2 = mask_1 & ((((_S48 >> 2U) & 1U) + 4294967295U) ^ _S51);
                uint _S52 = zstdgpu_LdsLoadU32_0(112U + This_Wave_NegativeFrqSymStart_0, kernelContext_9);
                uint mask_3 = mask_2 & ((((_S48 >> 3U) & 1U) + 4294967295U) ^ _S52);
                uint _S53 = zstdgpu_LdsLoadU32_0(128U + This_Wave_NegativeFrqSymStart_0, kernelContext_9);
                uint mask_4 = mask_3 & ((((_S48 >> 4U) & 1U) + 4294967295U) ^ _S53);
                uint _S54 = zstdgpu_LdsLoadU32_0(144U + This_Wave_NegativeFrqSymStart_0, kernelContext_9);
                uint mask_5 = mask_4 & ((((_S48 >> 5U) & 1U) + 4294967295U) ^ _S54);
                uint _S55 = zstdgpu_LdsLoadU32_0(160U + This_Wave_NegativeFrqSymStart_0, kernelContext_9);
                uint mask_6 = mask_5 & ((((_S48 >> 6U) & 1U) + 4294967295U) ^ _S55);
                uint _S56 = zstdgpu_LdsLoadU32_0(176U + This_Wave_NegativeFrqSymStart_0, kernelContext_9);
                uint prefix_0 = This_Wave_PositiveFrqSymCount_0 + zstdgpu_CountBitsU32_0(mask_6 & ((((_S48 >> 7U) & 1U) + 4294967295U) ^ _S56));
                This_Wave_NegativeFrqSymStart_0 = This_Wave_NegativeFrqSymStart_0 + 1U;
                This_Wave_PositiveFrqSymCount_0 = prefix_0;
            }
            uint mask_7 = (1U << uintOfs_0) - 1U;
            uint _S57 = zstdgpu_LdsLoadU32_0(64U + uintIdx_0, kernelContext_9);
            uint mask_8 = mask_7 & ((((_S48 >> 0U) & 1U) + 4294967295U) ^ _S57);
            uint _S58 = zstdgpu_LdsLoadU32_0(80U + uintIdx_0, kernelContext_9);
            uint mask_9 = mask_8 & ((((_S48 >> 1U) & 1U) + 4294967295U) ^ _S58);
            uint _S59 = zstdgpu_LdsLoadU32_0(96U + uintIdx_0, kernelContext_9);
            uint mask_10 = mask_9 & ((((_S48 >> 2U) & 1U) + 4294967295U) ^ _S59);
            uint _S60 = zstdgpu_LdsLoadU32_0(112U + uintIdx_0, kernelContext_9);
            uint mask_11 = mask_10 & ((((_S48 >> 3U) & 1U) + 4294967295U) ^ _S60);
            uint _S61 = zstdgpu_LdsLoadU32_0(128U + uintIdx_0, kernelContext_9);
            uint mask_12 = mask_11 & ((((_S48 >> 4U) & 1U) + 4294967295U) ^ _S61);
            uint _S62 = zstdgpu_LdsLoadU32_0(144U + uintIdx_0, kernelContext_9);
            uint mask_13 = mask_12 & ((((_S48 >> 5U) & 1U) + 4294967295U) ^ _S62);
            uint _S63 = zstdgpu_LdsLoadU32_0(160U + uintIdx_0, kernelContext_9);
            uint mask_14 = mask_13 & ((((_S48 >> 6U) & 1U) + 4294967295U) ^ _S63);
            uint _S64 = zstdgpu_LdsLoadU32_0(176U + uintIdx_0, kernelContext_9);
            uint prefix_1 = This_Wave_PositiveFrqSymCount_0 + zstdgpu_CountBitsU32_0(mask_14 & ((((_S48 >> 7U) & 1U) + 4294967295U) ^ _S64));
            int prob_0 = int((*srt_inFseProbs_0)[_S14 + _S48]);
            if(prob_0 < int(0))
            {
                frq_0 = int(1);
            }
            else
            {
                frq_0 = prob_0;
            }
            uint nstate_1 = prefix_1 + uint(frq_0);
            uint bitcnt_1 = accuracyLog2_0 - zstdgpu_FindFirstBitHiU32_0(nstate_1);
            *(*srt_inoutFseElems_0+(_S15 + positiveFrq_0)) = zstdgpu_PackFseElem_0(_S48, bitcnt_1, (nstate_1 << bitcnt_1) - tblAllDataCount_0);
        }
        positiveFrq_0 = positiveFrq_0 + 128U;
    }
    return;
}

[[kernel]] void InitFseTable(uint3 groupId2_0 [[threadgroup_position_in_grid]], uint3 i_1 [[thread_position_in_threadgroup]], uint _builtinWaveLaneCount_0 [[threads_per_simdgroup]], short device* ZstdInFseProbs_1 [[buffer(0)]], uint device* ZstdInOutFseElems_1 [[buffer(1)]], zstdgpu_FseInfo_0 device* ZstdInFseInfos_1 [[buffer(2)]], zstdgpu_Counters_0 device* ZstdInCounters_1 [[buffer(3)]], zstdgpu_InitFseTable_Consts_0 device* ZstdConstants_InitFseTable_Buffer_1 [[buffer(4)]])
{
    thread KernelContext_0 kernelContext_10;
    (&kernelContext_10)->ZstdInFseProbs_0 = ZstdInFseProbs_1;
    (&kernelContext_10)->ZstdInOutFseElems_0 = ZstdInOutFseElems_1;
    (&kernelContext_10)->ZstdInFseInfos_0 = ZstdInFseInfos_1;
    (&kernelContext_10)->ZstdInCounters_0 = ZstdInCounters_1;
    (&kernelContext_10)->ZstdConstants_InitFseTable_Buffer_0 = ZstdConstants_InitFseTable_Buffer_1;
    threadgroup array<uint, int(803)> Lds_1;
    (&kernelContext_10)->Lds_0 = &Lds_1;
    uint i_2 = i_1.x;
    uint2 groupId2_1 = groupId2_0.xy;
    (&kernelContext_10)->_S2 = _builtinWaveLaneCount_0;
    thread short device* srt_inFseProbs_1 = ZstdInFseProbs_1;
    thread uint device* srt_inoutFseElems_1 = ZstdInOutFseElems_1;
    thread zstdgpu_FseInfo_0 device* srt_inFseInfos_1 = ZstdInFseInfos_1;
    thread zstdgpu_Counters_0 device* srt_inCounters_1 = ZstdInCounters_1;
    thread zstdgpu_InitFseTable_SRT_0 srt_1;
    zstdgpu_InitFseTable_Consts_0 _S65 = ZstdConstants_InitFseTable_Buffer_1[int(0)];
    (&srt_1)->tgOffset_2 = _S65.tgOffset_1;
    zstdgpu_InitFseTable_Consts_0 _S66 = ZstdConstants_InitFseTable_Buffer_1[int(0)];
    (&srt_1)->workItemCount_1 = _S66.workItemCount_0;
    (&srt_1)->tableType_1 = ZstdConstants_InitFseTable_Buffer_1[int(0)].tableType_0;
    uint groupId_2 = zstdgpu_ConvertTo32BitGroupId_0(groupId2_1, _S65.tgOffset_1);
    if(groupId_2 >= (_S66.workItemCount_0))
    {
        return;
    }
    zstdgpu_Counters_0 _S67 = srt_inCounters_1[int(0)];
    if(((&srt_1)->tableType_1) == 1U)
    {
        (&srt_1)->tableStartIndex_0 = _S67.Blocks_CMP_0;
        (&srt_1)->tableDataStart_0 = zstdgpu_ComputeFseDataStartLLen_0(0U, _S67.Blocks_CMP_0);
        (&srt_1)->tableDataCount_0 = 512U;
    }
    else
    {
        if(((&srt_1)->tableType_1) == 2U)
        {
            (&srt_1)->tableStartIndex_0 = 2U * _S67.Blocks_CMP_0 + 1U;
            (&srt_1)->tableDataStart_0 = zstdgpu_ComputeFseDataStartOffs_0(0U, _S67.Blocks_CMP_0);
            (&srt_1)->tableDataCount_0 = 256U;
        }
        else
        {
            if(((&srt_1)->tableType_1) == 3U)
            {
                (&srt_1)->tableStartIndex_0 = 3U * _S67.Blocks_CMP_0 + 2U;
                (&srt_1)->tableDataStart_0 = zstdgpu_ComputeFseDataStartMLen_0(0U, _S67.Blocks_CMP_0);
                (&srt_1)->tableDataCount_0 = 512U;
            }
            else
            {
                (&srt_1)->tableStartIndex_0 = 0U;
                (&srt_1)->tableDataStart_0 = zstdgpu_ComputeFseDataStartHufW_0(0U, _S67.Blocks_CMP_0);
                (&srt_1)->tableDataCount_0 = 128U;
            }
        }
    }
    zstdgpu_ShaderEntry_InitFseTable_0(&srt_1, &srt_inFseProbs_1, &srt_inoutFseElems_1, &srt_inFseInfos_1, &srt_inCounters_1, groupId_2, i_2, &kernelContext_10);
    return;
}

