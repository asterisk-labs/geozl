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

struct zstdgpu_Forward_BitBuffer_0
{
    ulong bitbuf_0;
    uint offset_0;
    uint bitcnt_0;
    uint datasz_0;
    uint bytesz_0;
};

void zstdgpu_Forward_BitBuffer_Init_0(zstdgpu_Forward_BitBuffer_0 thread* outBuffer_0, uint device* thread* outBuffer_buffer_0, uint device* buffer_0, uint datasz_1, uint bytesz_1)
{
    *outBuffer_buffer_0 = buffer_0;
    outBuffer_0->bitbuf_0 = 0ULL;
    outBuffer_0->offset_0 = 0U;
    outBuffer_0->bitcnt_0 = 0U;
    outBuffer_0->datasz_0 = datasz_1;
    outBuffer_0->bytesz_0 = bytesz_1;
    return;
}

uint zstdgpu_MinU32_0(uint a_0, uint b_0)
{
    return min(a_0, b_0);
}

void zstdgpu_Forward_BitBuffer_Pop_0(zstdgpu_Forward_BitBuffer_0 thread* inoutBuffer_0, uint device* thread* inoutBuffer_buffer_0, uint bitcnt_1)
{
    inoutBuffer_0->bitbuf_0 = (inoutBuffer_0->bitbuf_0) >> bitcnt_1;
    inoutBuffer_0->bitcnt_0 = inoutBuffer_0->bitcnt_0 - bitcnt_1;
    return;
}

void zstdgpu_Forward_BitBuffer_Skip_0(zstdgpu_Forward_BitBuffer_0 thread* inoutBuffer_1, uint device* thread* inoutBuffer_buffer_1, uint bytecnt_0)
{
    uint skipcnt_0 = zstdgpu_MinU32_0((inoutBuffer_1->bitcnt_0) >> 3U, bytecnt_0);
    zstdgpu_Forward_BitBuffer_Pop_0(inoutBuffer_1, inoutBuffer_buffer_1, skipcnt_0 << 3U);
    if(bytecnt_0 > skipcnt_0)
    {
        uint _S2 = bytecnt_0 - skipcnt_0;
        inoutBuffer_1->offset_0 = inoutBuffer_1->offset_0 + (_S2 >> 2U);
        inoutBuffer_1->bitcnt_0 = 0U;
        uint reqbits_0 = (_S2 & 3U) << 3U;
        if(reqbits_0 > 0U)
        {
            inoutBuffer_1->bitbuf_0 = ulong((*inoutBuffer_buffer_1)[inoutBuffer_1->offset_0]) >> reqbits_0;
            inoutBuffer_1->offset_0 = inoutBuffer_1->offset_0 + 1U;
            inoutBuffer_1->bitcnt_0 = 32U - reqbits_0;
        }
    }
    return;
}

struct zstdgpu_OffsetAndSize_0
{
    uint offs_0;
    uint size_0;
};

void zstdgpu_Forward_BitBuffer_InitWithSegment_0(zstdgpu_Forward_BitBuffer_0 thread* outBuffer_1, uint device* thread* outBuffer_buffer_1, uint device* buffer_1, const zstdgpu_OffsetAndSize_0 thread* segment_0, uint bytesz_2)
{
    uint _S3 = segment_0->offs_0;
    zstdgpu_Forward_BitBuffer_Init_0(outBuffer_1, outBuffer_buffer_1, buffer_1, segment_0->offs_0 + segment_0->size_0, bytesz_2);
    zstdgpu_Forward_BitBuffer_Skip_0(outBuffer_1, outBuffer_buffer_1, _S3);
    return;
}

void zstdgpu_Init_OffsetAndSize_0(zstdgpu_OffsetAndSize_0 thread* outOffsetAndSize_0)
{
    outOffsetAndSize_0->offs_0 = 0U;
    outOffsetAndSize_0->size_0 = 0U;
    return;
}

struct zstdgpu_CompressedBlockData_0
{
    zstdgpu_OffsetAndSize_0 literal_0;
    uint litStreamIndex_0;
    uint seqStreamIndex_0;
};

void zstdgpu_Init_CompressedBlockData_0(zstdgpu_CompressedBlockData_0 thread* outBlockData_0)
{
    zstdgpu_Init_OffsetAndSize_0(&outBlockData_0->literal_0);
    outBlockData_0->litStreamIndex_0 = 4294967295U;
    outBlockData_0->seqStreamIndex_0 = 4294967295U;
    return;
}

void zstdgpu_Forward_BitBuffer_Refill_0(zstdgpu_Forward_BitBuffer_0 thread* inoutBuffer_2, uint device* thread* inoutBuffer_buffer_2, uint bitcnt_2)
{
    if((inoutBuffer_2->bitcnt_0) < bitcnt_2)
    {
        inoutBuffer_2->bitbuf_0 = (inoutBuffer_2->bitbuf_0) | (ulong((*inoutBuffer_buffer_2)[inoutBuffer_2->offset_0]) << (inoutBuffer_2->bitcnt_0));
        inoutBuffer_2->bitcnt_0 = inoutBuffer_2->bitcnt_0 + 32U;
        inoutBuffer_2->offset_0 = inoutBuffer_2->offset_0 + 1U;
    }
    return;
}

uint zstdgpu_Forward_BitBuffer_Top_0(const zstdgpu_Forward_BitBuffer_0 thread* inBuffer_0, uint device* inBuffer_buffer_0, uint bitcnt_3)
{
    return uint((inBuffer_0->bitbuf_0) & (~(18446744073709551615ULL << bitcnt_3)));
}

uint zstdgpu_Forward_BitBuffer_GetNoRefill_0(zstdgpu_Forward_BitBuffer_0 thread* inoutBitBuffer_0, uint device* thread* inoutBitBuffer_buffer_0, uint bitcnt_4)
{
    thread zstdgpu_Forward_BitBuffer_0 _S4 = *inoutBitBuffer_0;
    uint _S5 = zstdgpu_Forward_BitBuffer_Top_0(&_S4, *inoutBitBuffer_buffer_0, bitcnt_4);
    zstdgpu_Forward_BitBuffer_Pop_0(inoutBitBuffer_0, inoutBitBuffer_buffer_0, bitcnt_4);
    return _S5;
}

uint zstdgpu_FindFirstBitHiU32_0(uint v_0)
{
    return firstbithigh_0(v_0);
}

uint4 WaveActiveBallot_0(bool condition_0)
{
    ulong _S6 = (uint64_t(simd_ballot((condition_0))));
    return uint4(uint(_S6 & 4294967295ULL), uint(_S6 >> 32U), 0U, 0U);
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

struct zstdgpu_FseInfo_0
{
    uint fseProbCountAndAccuracyLog2_0;
};

struct zstdgpu_LitStreamInfo_0
{
    zstdgpu_OffsetAndSize_0 src_0;
    zstdgpu_OffsetAndSize_0 dst_0;
    uint block_0;
};

struct zstdgpu_ParseCompressedBlocks_Consts_0
{
    uint tgOffset_1;
    uint workItemCount_0;
    uint compressedBufferSizeInBytes_0;
    uint frameCount_0;
};

struct KernelContext_0
{
    zstdgpu_Counters_0 device* ZstdInOutCounters_0;
    zstdgpu_FseInfo_0 device* ZstdInOutFseInfos_0;
    zstdgpu_CompressedBlockData_0 device* ZstdInOutCompressedBlocks_0;
    zstdgpu_OffsetAndSize_0 device* ZstdInOutHufRefs_0;
    zstdgpu_LitStreamInfo_0 device* ZstdInOutLitRefs_0;
    zstdgpu_OffsetAndSize_0 device* ZstdInOutSeqStreamToRef_0;
    uint device* ZstdInOutSeqStreamToLLenFseId_0;
    uint device* ZstdInOutSeqStreamToOffsFseId_0;
    uint device* ZstdInOutSeqStreamToMLenFseId_0;
    uint device* ZstdInOutSeqStreamToBlockId_0;
    uint device* ZstdInOutBlockSizePrefix_0;
    uint device* ZstdInOutPerFrameSeqStreamMinIdx_0;
    uint device* ZstdInOutPerSeqStreamSeqStart_0;
    uint device* ZstdInOutSeqCountPrefixLookback_0;
    uint device* ZstdInOutBlockSeqCountPrefixLookback_0;
    short device* ZstdInOutFseProbs_0;
    uchar device* ZstdInOutDecompressedHuffmanWeightCount_0;
    uint device* ZstdInOutLitStreamCountPrefixLookback_0;
    uint device* ZstdInOutHufWIdToHufLitId_0;
    uint device* ZstdInOutHufLitIdToLitStreamId_0;
    uint device* ZstdInOutHufLitCompactionLookback_0;
    uint device* ZstdInCompressedData_0;
    zstdgpu_OffsetAndSize_0 device* ZstdInBlocksCMPRefs_0;
    uint device* ZstdInPerFrameBlockCountCMP_0;
    uint device* ZstdInGlobalBlockIndexPerCmpBlock_0;
    zstdgpu_ParseCompressedBlocks_Consts_0 device* ZstdConstants_ParseCompressedBlocks_Buffer_0;
    uint _S7;
};

uint _WaveCountBits_0(uint4 value_1, KernelContext_0 thread* kernelContext_0)
{
    switch((kernelContext_0->_S7 - 1U) / 32U)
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
    uint4 _S8 = WaveActiveBallot_0(value_2);
    uint _S9 = _WaveCountBits_0(_S8, kernelContext_1);
    return _S9;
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
    uint _S10;
    if(flags_0 == 2147483648U)
    {
        _S10 = 1U;
    }
    else
    {
        _S10 = 0U;
    }
    return _S10;
}

uint zstdgpu_Encode30BitLookbackFull_0(uint x_3)
{
    return (x_3 & 1073741823U) | 2147483648U;
}

uint zstdgpu_GlobalExclusivePrefixSum_0(uint device* lookback_0, uint vgprExclusivePrefix_0, uint vgprCount_0, uint globalThreadIdx_0, uint tgroupThreadCnt_0, KernelContext_0 thread* kernelContext_2)
{
    uint _S11;
    uint thisBlockIndex_0 = simd_broadcast_first(globalThreadIdx_0 >> (zstdgpu_FindFirstBitHiU32_0(zstdgpu_MinU32_0(tgroupThreadCnt_0, kernelContext_2->_S7))));
    uint _S12 = WaveActiveCountBits_0(true, kernelContext_2);
    uint lastLaneId_0 = _S12 - 1U;
    uint currLaneId_0 = simd_prefix_exclusive_sum(1U);
    uint vgprInclusivePrefix_0 = vgprExclusivePrefix_0 + vgprCount_0;
    uint thisBlockExclusivePrefix_0;
    if(lastLaneId_0 == currLaneId_0)
    {
        uint vgprInclusivePrefixEncoded_0 = zstdgpu_Encode30BitLookbackSelf_0(vgprInclusivePrefix_0);
        uint _S13;
        {
        uint _metal_cas_comparand = 0U;
        atomic_compare_exchange_weak_explicit(((atomic_uint device*)(lookback_0+thisBlockIndex_0)), &_metal_cas_comparand, vgprInclusivePrefixEncoded_0, memory_order_relaxed, memory_order_relaxed);
        _S13 = _metal_cas_comparand;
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
                    _S11 = thisBlockExclusivePrefix_1;
                    bool _S14;
                    if((zstdgpu_Check30BitLookbackFull_0(flags_1)) > 0U)
                    {
                        _S14 = true;
                    }
                    else
                    {
                        _S14 = prevBlockIndex_0 == 0U;
                    }
                    uint _S15 = 0U;
                    if(_S14)
                    {
                        break;
                    }
                    else
                    {
                        _S15 = prevBlockIndex_0 - 1U;
                    }
                    prevBlockIndex_0 = _S15;
                    thisBlockExclusivePrefix_0 = thisBlockExclusivePrefix_1;
                }
            }
            uint _S16;
            {
            uint _metal_cas_comparand = vgprInclusivePrefixEncoded_0;
            atomic_compare_exchange_weak_explicit(((atomic_uint device*)(lookback_0+thisBlockIndex_0)), &_metal_cas_comparand, zstdgpu_Encode30BitLookbackFull_0(_S11 + vgprInclusivePrefix_0), memory_order_relaxed, memory_order_relaxed);
            _S16 = _metal_cas_comparand;
            }
            thisBlockExclusivePrefix_0 = _S11;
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
    uint _S17 = (simd_shuffle((thisBlockExclusivePrefix_0), ushort((int(lastLaneId_0)))));
    return _S17 + vgprExclusivePrefix_0;
}

uint zstdgpu_OrderedAppendIndex_0(uint device* lookback_1, uint threadAppendCnt_0, uint globalThreadIdx_1, uint tgroupThreadCnt_1, KernelContext_0 thread* kernelContext_3)
{
    uint _S18 = simd_prefix_exclusive_sum(threadAppendCnt_0);
    uint _S19 = zstdgpu_GlobalExclusivePrefixSum_0(lookback_1, _S18, threadAppendCnt_0, globalThreadIdx_1, tgroupThreadCnt_1, kernelContext_3);
    return _S19;
}

uint zstdgpu_BitFieldExtractU32_0(uint x_4, uint start_0, uint count_0)
{
    return (x_4 >> start_0) & (~(4294967295U << count_0));
}

uint zstdgpu_Forward_BitBuffer_Get_0(zstdgpu_Forward_BitBuffer_0 thread* inoutBitBuffer_1, uint device* thread* inoutBitBuffer_buffer_1, uint bitcnt_5)
{
    zstdgpu_Forward_BitBuffer_Refill_0(inoutBitBuffer_1, inoutBitBuffer_buffer_1, bitcnt_5);
    thread zstdgpu_Forward_BitBuffer_0 _S20 = *inoutBitBuffer_1;
    uint _S21 = zstdgpu_Forward_BitBuffer_Top_0(&_S20, *inoutBitBuffer_buffer_1, bitcnt_5);
    zstdgpu_Forward_BitBuffer_Pop_0(inoutBitBuffer_1, inoutBitBuffer_buffer_1, bitcnt_5);
    return _S21;
}

uint zstdgpu_Forward_BitBuffer_GetByteOffset_0(const zstdgpu_Forward_BitBuffer_0 thread* inBuffer_1, uint device* inBuffer_buffer_1)
{
    return ((inBuffer_1->offset_0) << 2U) - ((inBuffer_1->bitcnt_0) >> 3U);
}

uint zstdgpu_EncodeRawLitTypeIntoLitSize_0(uint x_5)
{
    return (x_5 & 1073741823U) | 1073741824U;
}

uint zstdgpu_EncodeRleLitTypeIntoLitSize_0(uint x_6)
{
    return (x_6 & 1073741823U) | 2147483648U;
}

uint zstdgpu_EncodeCmpLitTypeIntoLitSize_0(uint x_7)
{
    return (x_7 & 1073741823U) | 3221225472U;
}

uint zstdgpu_ComputeFseIndexHufW_0(uint indexHufW_0, uint SLANG_anonymous_0_0)
{
    return 256U + indexHufW_0;
}

void zstdgpu_Forward_BitBuffer_ByteAlign_0(zstdgpu_Forward_BitBuffer_0 thread* inoutBuffer_3, uint device* thread* inoutBuffer_buffer_3)
{
    zstdgpu_Forward_BitBuffer_Pop_0(inoutBuffer_3, inoutBuffer_buffer_3, (inoutBuffer_3->bitcnt_0) & 7U);
    return;
}

zstdgpu_FseInfo_0 zstdgpu_CreateFseInfo_0(uint symbolCount_0, uint accuracyLog2_0)
{
    thread zstdgpu_FseInfo_0 info_0;
    (&info_0)->fseProbCountAndAccuracyLog2_0 = symbolCount_0 | (accuracyLog2_0 << 8U);
    return info_0;
}

void zstdgpu_ParseFseHeader_0(zstdgpu_Forward_BitBuffer_0 thread* buffer_2, uint device* thread* buffer_buffer_0, zstdgpu_FseInfo_0 device* outFseInfo_0, short device* outFseProb_0, uint outFseTableIndex_0, uint accuracyLog2Max_0)
{
    uint symbol_0;
    uint _S22 = outFseTableIndex_0 * 64U - 16384U;
    uint _S23 = zstdgpu_Forward_BitBuffer_Get_0(buffer_2, buffer_buffer_0, 4U);
    uint accuracyLog2_1 = 5U + _S23;
    int remain_0 = int(1U << accuracyLog2_1);
    uint symbol_1 = 0U;
    for(;;)
    {
        bool _S24;
        if(remain_0 > int(0))
        {
            _S24 = symbol_1 < 64U;
        }
        else
        {
            _S24 = false;
        }
        if(_S24)
        {
        }
        else
        {
            break;
        }
        uint _S25 = uint(remain_0) + 1U;
        uint bits_0 = zstdgpu_FindFirstBitHiU32_0(_S25) + 1U;
        zstdgpu_Forward_BitBuffer_Refill_0(buffer_2, buffer_buffer_0, bits_0);
        thread zstdgpu_Forward_BitBuffer_0 _S26 = *buffer_2;
        uint _S27 = zstdgpu_Forward_BitBuffer_Top_0(&_S26, *buffer_buffer_0, bits_0);
        uint _S28 = bits_0 - 1U;
        uint lowerMask_0 = (1U << _S28) - 1U;
        uint threshold_0 = (1U << bits_0) - 1U - _S25;
        uint _S29 = _S27 & lowerMask_0;
        uint val_0;
        if(_S29 < threshold_0)
        {
            zstdgpu_Forward_BitBuffer_Pop_0(buffer_2, buffer_buffer_0, _S28);
            val_0 = _S29;
        }
        else
        {
            if(_S27 > lowerMask_0)
            {
                zstdgpu_Forward_BitBuffer_Pop_0(buffer_2, buffer_buffer_0, bits_0);
                val_0 = _S27 - threshold_0;
            }
            else
            {
                zstdgpu_Forward_BitBuffer_Pop_0(buffer_2, buffer_buffer_0, bits_0);
                val_0 = _S27;
            }
        }
        int prob_0 = int(val_0) - int(1);
        int _S30;
        if(prob_0 < int(0))
        {
            _S30 = - prob_0;
        }
        else
        {
            _S30 = prob_0;
        }
        int remain_1 = remain_0 - _S30;
        *(outFseProb_0+(_S22 + symbol_1)) = short(prob_0);
        uint symbol_2 = symbol_1 + 1U;
        if(prob_0 == int(0))
        {
            uint _S31 = zstdgpu_Forward_BitBuffer_Get_0(buffer_2, buffer_buffer_0, 2U);
            uint repeat_0 = _S31;
            uint symbol_3 = symbol_2;
            for(;;)
            {
                uint i_0 = 0U;
                symbol_0 = symbol_3;
                for(;;)
                {
                    bool _S32;
                    if(i_0 < repeat_0)
                    {
                        _S32 = symbol_0 < 64U;
                    }
                    else
                    {
                        _S32 = false;
                    }
                    if(_S32)
                    {
                    }
                    else
                    {
                        break;
                    }
                    *(outFseProb_0+(_S22 + symbol_0)) = int16_t(0);
                    uint symbol_4 = symbol_0 + 1U;
                    i_0 = i_0 + 1U;
                    symbol_0 = symbol_4;
                }
                uint _S33 = 0U;
                if(repeat_0 == 3U)
                {
                    uint _S34 = zstdgpu_Forward_BitBuffer_Get_0(buffer_2, buffer_buffer_0, 2U);
                    _S33 = _S34;
                }
                else
                {
                    break;
                }
                repeat_0 = _S33;
                symbol_3 = symbol_0;
            }
            symbol_1 = symbol_0;
        }
        else
        {
            symbol_1 = symbol_2;
        }
        remain_0 = remain_1;
    }
    zstdgpu_Forward_BitBuffer_ByteAlign_0(buffer_2, buffer_buffer_0);
    *(outFseInfo_0+outFseTableIndex_0) = zstdgpu_CreateFseInfo_0(symbol_1, accuracyLog2_1);
    return;
}

void zstdgpu_TypedStoreU8_0(uchar device* inoutBuffer_4, uint index_0, uint value_3)
{
    *(inoutBuffer_4+index_0) = uchar(value_3);
    return;
}

uint zstdgpu_DecodeLitSize_0(uint x_8)
{
    return x_8 & 1073741823U;
}

uint zstdgpu_OrderedAppendIndex_1(uint device* lookback_2, bool threadAppendCnd_0, uint globalThreadIdx_2, uint tgroupThreadCnt_2, KernelContext_0 thread* kernelContext_4)
{
    uint _S35;
    if(threadAppendCnd_0)
    {
        _S35 = 1U;
    }
    else
    {
        _S35 = 0U;
    }
    uint _S36 = simd_prefix_exclusive_sum(_S35);
    if(threadAppendCnd_0)
    {
        _S35 = 1U;
    }
    else
    {
        _S35 = 0U;
    }
    uint _S37 = zstdgpu_GlobalExclusivePrefixSum_0(lookback_2, _S36, _S35, globalThreadIdx_2, tgroupThreadCnt_2, kernelContext_4);
    return _S37;
}

uint zstdgpu_ComputeFseIndexLLen_0(uint indexLLen_0, uint cmpBlockCount_0)
{
    return 256U + cmpBlockCount_0 + indexLLen_0;
}

uint zstdgpu_ComputeFseIndexOffs_0(uint indexOffs_0, uint cmpBlockCount_1)
{
    return 256U + (2U * cmpBlockCount_1 + 1U) + indexOffs_0;
}

uint zstdgpu_ComputeFseIndexMLen_0(uint indexMLen_0, uint cmpBlockCount_2)
{
    return 256U + (3U * cmpBlockCount_2 + 2U) + indexMLen_0;
}

uint zstdgpu_BinarySearch_0(uint device* sortedSequence_0, uint start_1, uint count_1, uint threadId_0)
{
    uint rangeBase_0 = start_1;
    uint rangeSize_0 = count_1;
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

struct zstdgpu_ParseCompressedBlocks_SRT_0
{
    uint tgOffset_2;
    uint workItemCount_1;
    uint compressedBufferSizeInBytes_1;
    uint frameCount_1;
    uint compressedBlockCount_0;
};

void zstdgpu_ShaderEntry_ParseCompressedBlocks_0(zstdgpu_ParseCompressedBlocks_SRT_0 thread* srt_0, zstdgpu_Counters_0 device* thread* srt_inoutCounters_0, zstdgpu_FseInfo_0 device* thread* srt_inoutFseInfos_0, zstdgpu_CompressedBlockData_0 device* thread* srt_inoutCompressedBlocks_0, zstdgpu_OffsetAndSize_0 device* thread* srt_inoutHufRefs_0, zstdgpu_LitStreamInfo_0 device* thread* srt_inoutLitRefs_0, zstdgpu_OffsetAndSize_0 device* thread* srt_inoutSeqStreamToRef_0, uint device* thread* srt_inoutSeqStreamToLLenFseId_0, uint device* thread* srt_inoutSeqStreamToOffsFseId_0, uint device* thread* srt_inoutSeqStreamToMLenFseId_0, uint device* thread* srt_inoutSeqStreamToBlockId_0, uint device* thread* srt_inoutBlockSizePrefix_0, uint device* thread* srt_inoutPerFrameSeqStreamMinIdx_0, uint device* thread* srt_inoutPerSeqStreamSeqStart_0, uint device* thread* srt_inoutSeqCountPrefixLookback_0, uint device* thread* srt_inoutBlockSeqCountPrefixLookback_0, short device* thread* srt_inoutFseProbs_0, uchar device* thread* srt_inoutDecompressedHuffmanWeightCount_0, uint device* thread* srt_inoutLitStreamCountPrefixLookback_0, uint device* thread* srt_inoutHufWIdToHufLitId_0, uint device* thread* srt_inoutHufLitIdToLitStreamId_0, uint device* thread* srt_inoutHufLitCompactionLookback_0, uint device* thread* srt_inCompressedData_0, zstdgpu_OffsetAndSize_0 device* thread* srt_inBlocksCMPRefs_0, uint device* thread* srt_inPerFrameBlockCountCMP_0, uint device* thread* srt_inGlobalBlockIndexPerCmpBlock_0, uint threadId_1, KernelContext_0 thread* kernelContext_5)
{
    if(threadId_1 >= (srt_0->compressedBlockCount_0))
    {
        return;
    }
    thread zstdgpu_OffsetAndSize_0 _S38 = (*srt_inBlocksCMPRefs_0)[threadId_1];
    thread zstdgpu_Forward_BitBuffer_0 buffer_3;
    thread uint device* buffer_buffer_1;
    zstdgpu_Forward_BitBuffer_InitWithSegment_0(&buffer_3, &buffer_buffer_1, *srt_inCompressedData_0, &_S38, srt_0->compressedBufferSizeInBytes_1);
    thread zstdgpu_CompressedBlockData_0 outBlockData_1;
    zstdgpu_Init_CompressedBlockData_0(&outBlockData_1);
    zstdgpu_Forward_BitBuffer_Refill_0(&buffer_3, &buffer_buffer_1, 4U);
    uint _S39 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(&buffer_3, &buffer_buffer_1, 2U);
    uint _S40 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(&buffer_3, &buffer_buffer_1, 2U);
    uint hufLitStreamCount_0;
    if(_S39 >= 2U)
    {
        if(0U == _S40)
        {
            hufLitStreamCount_0 = 1U;
        }
        else
        {
            hufLitStreamCount_0 = 4U;
        }
    }
    else
    {
        hufLitStreamCount_0 = 0U;
    }
    uint _S41 = zstdgpu_OrderedAppendIndex_0(*srt_inoutLitStreamCountPrefixLookback_0, hufLitStreamCount_0, threadId_1, 32U, kernelContext_5);
    uint seqCount_0;
    uint fseTableIndexLLen_0;
    uint fseTableIndexOffs_0;
    uint fseTableIndexHufW_0;
    uint fseTableIndexMLen_0;
    if(1U >= _S39)
    {
        if(0U == (zstdgpu_BitFieldExtractU32_0(_S40, 0U, 1U)))
        {
            uint _S42 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_3, &buffer_buffer_1, 4U);
            seqCount_0 = (_S42 << 1U) | (zstdgpu_BitFieldExtractU32_0(_S40, 1U, 1U));
        }
        else
        {
            if(1U == _S40)
            {
                uint _S43 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_3, &buffer_buffer_1, 12U);
                seqCount_0 = _S43;
            }
            else
            {
                uint _S44 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_3, &buffer_buffer_1, 20U);
                seqCount_0 = _S44;
            }
        }
        bool _S45 = _S39 == 0U;
        if(_S45)
        {
            thread zstdgpu_Forward_BitBuffer_0 _S46 = buffer_3;
            uint _S47 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S46, buffer_buffer_1);
            (&(&outBlockData_1)->literal_0)->offs_0 = _S47;
            (&(&outBlockData_1)->literal_0)->size_0 = zstdgpu_EncodeRawLitTypeIntoLitSize_0(seqCount_0);
            zstdgpu_Forward_BitBuffer_Skip_0(&buffer_3, &buffer_buffer_1, seqCount_0);
        }
        else
        {
            uint _S48 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_3, &buffer_buffer_1, 8U);
            (&(&outBlockData_1)->literal_0)->offs_0 = _S48;
            (&(&outBlockData_1)->literal_0)->size_0 = zstdgpu_EncodeRleLitTypeIntoLitSize_0(seqCount_0);
        }
        uint _S49 = WaveActiveCountBits_0(_S45, kernelContext_5);
        uint _S50 = WaveActiveCountBits_0(_S39 == 1U, kernelContext_5);
        bool _S51 = simd_is_first();
        if(_S51)
        {
            uint _S52 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->RAW_Streams_0)), _S49, memory_order_relaxed);
            uint _S53 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->RLE_Streams_0)), _S50, memory_order_relaxed);
        }
        fseTableIndexHufW_0 = 1073741823U;
    }
    else
    {
        int _S54;
        if(0U == _S40)
        {
            _S54 = int(1);
        }
        else
        {
            _S54 = int(4);
        }
        uint streamCount_0 = uint(_S54);
        if(1U >= _S40)
        {
            zstdgpu_Forward_BitBuffer_Refill_0(&buffer_3, &buffer_buffer_1, 20U);
            uint _S55 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(&buffer_3, &buffer_buffer_1, 10U);
            uint _S56 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(&buffer_3, &buffer_buffer_1, 10U);
            seqCount_0 = _S55;
            fseTableIndexLLen_0 = _S56;
        }
        else
        {
            if(2U == _S40)
            {
                zstdgpu_Forward_BitBuffer_Refill_0(&buffer_3, &buffer_buffer_1, 28U);
                uint _S57 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(&buffer_3, &buffer_buffer_1, 14U);
                uint _S58 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(&buffer_3, &buffer_buffer_1, 14U);
                seqCount_0 = _S57;
                fseTableIndexLLen_0 = _S58;
            }
            else
            {
                uint _S59 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_3, &buffer_buffer_1, 18U);
                uint _S60 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_3, &buffer_buffer_1, 18U);
                seqCount_0 = _S59;
                fseTableIndexLLen_0 = _S60;
            }
        }
        uint streamCountPerWave_0 = simd_sum(streamCount_0);
        uint regeneratedSizePerWave_0 = simd_sum(seqCount_0);
        bool _S61 = simd_is_first();
        if(_S61)
        {
            uint _S62 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->HUF_Streams_0)), streamCountPerWave_0, memory_order_relaxed);
            uint _S63 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->HUF_Streams_DecodedBytes_0)), regeneratedSizePerWave_0, memory_order_relaxed);
            fseTableIndexOffs_0 = _S63;
        }
        else
        {
            fseTableIndexOffs_0 = 0U;
        }
        uint _S64 = simd_broadcast_first(fseTableIndexOffs_0);
        uint _S65 = simd_prefix_exclusive_sum(seqCount_0);
        uint regeneratedOffset_0 = _S64 + _S65;
        (&(&outBlockData_1)->literal_0)->offs_0 = regeneratedOffset_0;
        (&(&outBlockData_1)->literal_0)->size_0 = zstdgpu_EncodeCmpLitTypeIntoLitSize_0(seqCount_0);
        (&outBlockData_1)->litStreamIndex_0 = _S41;
        if(2U == _S39)
        {
            uint _S66 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_3, &buffer_buffer_1, 8U);
            if(128U > _S66)
            {
                thread zstdgpu_Forward_BitBuffer_0 _S67 = buffer_3;
                uint _S68 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S67, buffer_buffer_1);
                uint _S69 = WaveActiveCountBits_0(true, kernelContext_5);
                bool _S70 = simd_is_first();
                if(_S70)
                {
                    uint _S71 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->FseHufW_0)), _S69, memory_order_relaxed);
                    fseTableIndexHufW_0 = _S71;
                }
                else
                {
                    fseTableIndexHufW_0 = 0U;
                }
                uint _S72 = simd_broadcast_first(fseTableIndexHufW_0);
                uint _S73 = simd_prefix_exclusive_sum(1U);
                uint fseTableIndexHufW_1 = zstdgpu_ComputeFseIndexHufW_0(_S72 + _S73, srt_0->compressedBlockCount_0);
                zstdgpu_ParseFseHeader_0(&buffer_3, &buffer_buffer_1, *srt_inoutFseInfos_0, *srt_inoutFseProbs_0, fseTableIndexHufW_1, 7U);
                uint fseTableIndexHufW_2 = fseTableIndexHufW_1 - zstdgpu_ComputeFseIndexHufW_0(0U, srt_0->compressedBlockCount_0);
                thread zstdgpu_OffsetAndSize_0 fseCompressedHuffmanWeights_0;
                thread zstdgpu_Forward_BitBuffer_0 _S74 = buffer_3;
                uint _S75 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S74, buffer_buffer_1);
                (&fseCompressedHuffmanWeights_0)->offs_0 = _S75;
                uint _S76 = _S66 - (_S75 - _S68);
                (&fseCompressedHuffmanWeights_0)->size_0 = _S76;
                zstdgpu_Forward_BitBuffer_Skip_0(&buffer_3, &buffer_buffer_1, _S76);
                *(*srt_inoutHufRefs_0+fseTableIndexHufW_2) = fseCompressedHuffmanWeights_0;
                *(*srt_inoutDecompressedHuffmanWeightCount_0+fseTableIndexHufW_2) = uint8_t(0U);
                fseTableIndexLLen_0 = fseTableIndexLLen_0 - (_S66 + 1U);
                fseTableIndexHufW_0 = fseTableIndexHufW_2;
            }
            else
            {
                uint _S77 = WaveActiveCountBits_0(true, kernelContext_5);
                bool _S78 = simd_is_first();
                if(_S78)
                {
                    uint _S79 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->HUF_WgtStreams_0)), _S77, memory_order_relaxed);
                    fseTableIndexHufW_0 = _S79;
                }
                else
                {
                    fseTableIndexHufW_0 = 0U;
                }
                uint _S80 = simd_broadcast_first(fseTableIndexHufW_0);
                uint _S81 = simd_prefix_exclusive_sum(1U);
                uint fseTableIndexHufW_3 = _S80 + _S81;
                uint huffWeightCnt_0 = _S66 - 127U;
                thread zstdgpu_OffsetAndSize_0 uncompressedHuffmanWeights_0;
                thread zstdgpu_Forward_BitBuffer_0 _S82 = buffer_3;
                uint _S83 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S82, buffer_buffer_1);
                (&uncompressedHuffmanWeights_0)->offs_0 = _S83;
                uint _S84 = (huffWeightCnt_0 + 1U) >> 1U;
                (&uncompressedHuffmanWeights_0)->size_0 = _S84;
                zstdgpu_Forward_BitBuffer_Skip_0(&buffer_3, &buffer_buffer_1, _S84);
                uint fseTableIndexHufW_4 = srt_0->compressedBlockCount_0 - 1U - fseTableIndexHufW_3;
                *(*srt_inoutHufRefs_0+fseTableIndexHufW_4) = uncompressedHuffmanWeights_0;
                zstdgpu_TypedStoreU8_0(*srt_inoutDecompressedHuffmanWeightCount_0, fseTableIndexHufW_4, huffWeightCnt_0);
                fseTableIndexLLen_0 = fseTableIndexLLen_0 - ((&uncompressedHuffmanWeights_0)->size_0 + 1U);
                fseTableIndexHufW_0 = fseTableIndexHufW_4;
            }
        }
        else
        {
            fseTableIndexHufW_0 = 1073741822U;
        }
        fseTableIndexMLen_0 = 0U;
        for(;;)
        {
            if(fseTableIndexMLen_0 < streamCount_0)
            {
            }
            else
            {
                break;
            }
            (*srt_inoutLitRefs_0+(_S41 + fseTableIndexMLen_0))->block_0 = (*srt_inGlobalBlockIndexPerCmpBlock_0)[threadId_1];
            fseTableIndexMLen_0 = fseTableIndexMLen_0 + 1U;
        }
        if(1U == streamCount_0)
        {
            thread zstdgpu_Forward_BitBuffer_0 _S85 = buffer_3;
            uint _S86 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S85, buffer_buffer_1);
            (&(*srt_inoutLitRefs_0+_S41)->src_0)->offs_0 = _S86;
            (&(*srt_inoutLitRefs_0+_S41)->src_0)->size_0 = fseTableIndexLLen_0;
            (&(*srt_inoutLitRefs_0+_S41)->dst_0)->offs_0 = regeneratedOffset_0;
            (&(*srt_inoutLitRefs_0+_S41)->dst_0)->size_0 = seqCount_0;
            zstdgpu_Forward_BitBuffer_Skip_0(&buffer_3, &buffer_buffer_1, fseTableIndexLLen_0);
        }
        else
        {
            zstdgpu_Forward_BitBuffer_Refill_0(&buffer_3, &buffer_buffer_1, 32U);
            uint _S87 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(&buffer_3, &buffer_buffer_1, 16U);
            uint _S88 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(&buffer_3, &buffer_buffer_1, 16U);
            uint _S89 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_3, &buffer_buffer_1, 16U);
            (&(*srt_inoutLitRefs_0+_S41)->src_0)->size_0 = _S87;
            uint _S90 = _S41 + 1U;
            (&(*srt_inoutLitRefs_0+_S90)->src_0)->size_0 = _S88;
            uint _S91 = _S41 + 2U;
            (&(*srt_inoutLitRefs_0+_S91)->src_0)->size_0 = _S89;
            uint litStream3Size_0 = fseTableIndexLLen_0 - 6U - (_S87 + _S88 + _S89);
            uint _S92 = _S41 + 3U;
            (&(*srt_inoutLitRefs_0+_S92)->src_0)->size_0 = litStream3Size_0;
            uint dstSize_0 = (seqCount_0 + 3U) / 4U;
            thread zstdgpu_Forward_BitBuffer_0 _S93 = buffer_3;
            uint _S94 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S93, buffer_buffer_1);
            (&(*srt_inoutLitRefs_0+_S41)->src_0)->offs_0 = _S94;
            (&(*srt_inoutLitRefs_0+_S41)->dst_0)->offs_0 = regeneratedOffset_0;
            (&(*srt_inoutLitRefs_0+_S41)->dst_0)->size_0 = dstSize_0;
            uint dstOffs_0 = regeneratedOffset_0 + dstSize_0;
            zstdgpu_Forward_BitBuffer_Skip_0(&buffer_3, &buffer_buffer_1, _S87);
            thread zstdgpu_Forward_BitBuffer_0 _S95 = buffer_3;
            uint _S96 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S95, buffer_buffer_1);
            (&(*srt_inoutLitRefs_0+_S90)->src_0)->offs_0 = _S96;
            (&(*srt_inoutLitRefs_0+_S90)->dst_0)->offs_0 = dstOffs_0;
            (&(*srt_inoutLitRefs_0+_S90)->dst_0)->size_0 = dstSize_0;
            uint dstOffs_1 = dstOffs_0 + dstSize_0;
            zstdgpu_Forward_BitBuffer_Skip_0(&buffer_3, &buffer_buffer_1, _S88);
            thread zstdgpu_Forward_BitBuffer_0 _S97 = buffer_3;
            uint _S98 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S97, buffer_buffer_1);
            (&(*srt_inoutLitRefs_0+_S91)->src_0)->offs_0 = _S98;
            (&(*srt_inoutLitRefs_0+_S91)->dst_0)->offs_0 = dstOffs_1;
            (&(*srt_inoutLitRefs_0+_S91)->dst_0)->size_0 = dstSize_0;
            uint dstOffs_2 = dstOffs_1 + dstSize_0;
            zstdgpu_Forward_BitBuffer_Skip_0(&buffer_3, &buffer_buffer_1, _S89);
            thread zstdgpu_Forward_BitBuffer_0 _S99 = buffer_3;
            uint _S100 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S99, buffer_buffer_1);
            (&(*srt_inoutLitRefs_0+_S92)->src_0)->offs_0 = _S100;
            (&(*srt_inoutLitRefs_0+_S92)->dst_0)->offs_0 = dstOffs_2;
            (&(*srt_inoutLitRefs_0+_S92)->dst_0)->size_0 = seqCount_0 - dstSize_0 * 3U;
            zstdgpu_Forward_BitBuffer_Skip_0(&buffer_3, &buffer_buffer_1, litStream3Size_0);
        }
    }
    uint blockIndexInFrame_0 = (*srt_inGlobalBlockIndexPerCmpBlock_0)[threadId_1];
    *(*srt_inoutBlockSizePrefix_0+blockIndexInFrame_0) = zstdgpu_DecodeLitSize_0((&(&outBlockData_1)->literal_0)->size_0);
    bool isHufLit_0 = _S39 == 2U;
    uint _S101 = WaveActiveCountBits_0(isHufLit_0, kernelContext_5);
    bool _S102 = simd_is_first();
    if(_S102)
    {
        uint _S103 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->HufLit_0)), _S101, memory_order_relaxed);
    }
    uint _S104 = zstdgpu_OrderedAppendIndex_1(*srt_inoutHufLitCompactionLookback_0, isHufLit_0, threadId_1, 32U, kernelContext_5);
    if(isHufLit_0)
    {
        *(*srt_inoutHufWIdToHufLitId_0+fseTableIndexHufW_0) = _S104;
        *(*srt_inoutHufLitIdToLitStreamId_0+_S104) = (&outBlockData_1)->litStreamIndex_0;
    }
    uint _S105 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_3, &buffer_buffer_1, 8U);
    if(_S105 < 128U)
    {
        seqCount_0 = _S105;
    }
    else
    {
        if(_S105 < 255U)
        {
            uint _S106 = (_S105 - 128U) << 8U;
            uint _S107 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_3, &buffer_buffer_1, 8U);
            seqCount_0 = _S106 + _S107;
        }
        else
        {
            uint _S108 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_3, &buffer_buffer_1, 16U);
            seqCount_0 = _S108 + 32512U;
        }
    }
    bool seqStreamPresent_0 = 0U != seqCount_0;
    uint _S109 = WaveActiveCountBits_0(seqStreamPresent_0, kernelContext_5);
    uint waveSeqCount_0 = simd_sum(seqCount_0);
    bool _S110 = simd_is_first();
    if(_S110)
    {
        uint _S111 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->Seq_Streams_0)), _S109, memory_order_relaxed);
        uint _S112 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->Seq_Streams_DecodedItems_0)), waveSeqCount_0, memory_order_relaxed);
    }
    uint _S113 = zstdgpu_OrderedAppendIndex_1(*srt_inoutBlockSeqCountPrefixLookback_0, seqStreamPresent_0, threadId_1, 32U, kernelContext_5);
    uint _S114 = zstdgpu_OrderedAppendIndex_0(*srt_inoutSeqCountPrefixLookback_0, seqCount_0, threadId_1, 32U, kernelContext_5);
    if(seqStreamPresent_0)
    {
        uint _S115 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_3, &buffer_buffer_1, 8U);
        (&outBlockData_1)->seqStreamIndex_0 = _S113;
        *(*srt_inoutPerSeqStreamSeqStart_0+_S113) = _S114;
        uint modeLLen_0 = zstdgpu_BitFieldExtractU32_0(_S115, 6U, 2U);
        if(2U == modeLLen_0)
        {
            uint _S116 = WaveActiveCountBits_0(true, kernelContext_5);
            bool _S117 = simd_is_first();
            if(_S117)
            {
                uint _S118 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->FseLLen_0)), _S116, memory_order_relaxed);
                fseTableIndexLLen_0 = _S118;
            }
            else
            {
                fseTableIndexLLen_0 = 0U;
            }
            uint _S119 = simd_broadcast_first(fseTableIndexLLen_0);
            uint _S120 = simd_prefix_exclusive_sum(1U);
            uint fseTableIndexLLen_1 = zstdgpu_ComputeFseIndexLLen_0(_S119 + _S120, srt_0->compressedBlockCount_0);
            zstdgpu_ParseFseHeader_0(&buffer_3, &buffer_buffer_1, *srt_inoutFseInfos_0, *srt_inoutFseProbs_0, fseTableIndexLLen_1, 9U);
            fseTableIndexLLen_0 = fseTableIndexLLen_1;
        }
        else
        {
            if(0U == modeLLen_0)
            {
                fseTableIndexLLen_0 = zstdgpu_ComputeFseIndexLLen_0(0U, srt_0->compressedBlockCount_0);
            }
            else
            {
                if(1U == modeLLen_0)
                {
                    uint _S121 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_3, &buffer_buffer_1, 8U);
                    fseTableIndexLLen_0 = _S121;
                }
                else
                {
                    fseTableIndexLLen_0 = 1073741822U;
                }
            }
        }
        uint modeOffs_0 = zstdgpu_BitFieldExtractU32_0(_S115, 4U, 2U);
        if(2U == modeOffs_0)
        {
            uint _S122 = WaveActiveCountBits_0(true, kernelContext_5);
            bool _S123 = simd_is_first();
            if(_S123)
            {
                uint _S124 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->FseOffs_0)), _S122, memory_order_relaxed);
                fseTableIndexOffs_0 = _S124;
            }
            else
            {
                fseTableIndexOffs_0 = 0U;
            }
            uint _S125 = simd_broadcast_first(fseTableIndexOffs_0);
            uint _S126 = simd_prefix_exclusive_sum(1U);
            uint fseTableIndexOffs_1 = zstdgpu_ComputeFseIndexOffs_0(_S125 + _S126, srt_0->compressedBlockCount_0);
            zstdgpu_ParseFseHeader_0(&buffer_3, &buffer_buffer_1, *srt_inoutFseInfos_0, *srt_inoutFseProbs_0, fseTableIndexOffs_1, 8U);
            fseTableIndexOffs_0 = fseTableIndexOffs_1;
        }
        else
        {
            if(0U == modeOffs_0)
            {
                fseTableIndexOffs_0 = zstdgpu_ComputeFseIndexOffs_0(0U, srt_0->compressedBlockCount_0);
            }
            else
            {
                if(1U == modeOffs_0)
                {
                    uint _S127 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_3, &buffer_buffer_1, 8U);
                    fseTableIndexOffs_0 = _S127;
                }
                else
                {
                    fseTableIndexOffs_0 = 1073741822U;
                }
            }
        }
        uint modeMLen_0 = zstdgpu_BitFieldExtractU32_0(_S115, 2U, 2U);
        if(2U == modeMLen_0)
        {
            uint _S128 = WaveActiveCountBits_0(true, kernelContext_5);
            bool _S129 = simd_is_first();
            if(_S129)
            {
                uint _S130 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->FseMLen_0)), _S128, memory_order_relaxed);
                fseTableIndexMLen_0 = _S130;
            }
            else
            {
                fseTableIndexMLen_0 = 0U;
            }
            uint _S131 = simd_broadcast_first(fseTableIndexMLen_0);
            uint _S132 = simd_prefix_exclusive_sum(1U);
            uint fseTableIndexMLen_1 = zstdgpu_ComputeFseIndexMLen_0(_S131 + _S132, srt_0->compressedBlockCount_0);
            zstdgpu_ParseFseHeader_0(&buffer_3, &buffer_buffer_1, *srt_inoutFseInfos_0, *srt_inoutFseProbs_0, fseTableIndexMLen_1, 9U);
            fseTableIndexMLen_0 = fseTableIndexMLen_1;
        }
        else
        {
            if(0U == modeMLen_0)
            {
                fseTableIndexMLen_0 = zstdgpu_ComputeFseIndexMLen_0(0U, srt_0->compressedBlockCount_0);
            }
            else
            {
                if(1U == modeMLen_0)
                {
                    uint _S133 = zstdgpu_Forward_BitBuffer_Get_0(&buffer_3, &buffer_buffer_1, 8U);
                    fseTableIndexMLen_0 = _S133;
                }
                else
                {
                    fseTableIndexMLen_0 = 1073741822U;
                }
            }
        }
        thread zstdgpu_Forward_BitBuffer_0 _S134 = buffer_3;
        uint _S135 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S134, buffer_buffer_1);
        (*srt_inoutSeqStreamToRef_0+(&outBlockData_1)->seqStreamIndex_0)->offs_0 = _S135;
        (*srt_inoutSeqStreamToRef_0+(&outBlockData_1)->seqStreamIndex_0)->size_0 = (&buffer_3)->datasz_0 - _S135;
        uint _S136 = atomic_fetch_min_explicit(((atomic_uint device*)(*srt_inoutPerFrameSeqStreamMinIdx_0+zstdgpu_BinarySearch_0(*srt_inPerFrameBlockCountCMP_0, 0U, srt_0->frameCount_1, threadId_1))), (&outBlockData_1)->seqStreamIndex_0, memory_order_relaxed);
    }
    else
    {
        fseTableIndexLLen_0 = 1073741823U;
        fseTableIndexOffs_0 = 1073741823U;
        fseTableIndexMLen_0 = 1073741823U;
    }
    if(seqStreamPresent_0)
    {
        *(*srt_inoutSeqStreamToLLenFseId_0+(&outBlockData_1)->seqStreamIndex_0) = fseTableIndexLLen_0;
        *(*srt_inoutSeqStreamToOffsFseId_0+(&outBlockData_1)->seqStreamIndex_0) = fseTableIndexOffs_0;
        *(*srt_inoutSeqStreamToMLenFseId_0+(&outBlockData_1)->seqStreamIndex_0) = fseTableIndexMLen_0;
        *(*srt_inoutSeqStreamToBlockId_0+(&outBlockData_1)->seqStreamIndex_0) = blockIndexInFrame_0;
    }
    *(*srt_inoutCompressedBlocks_0+threadId_1) = outBlockData_1;
    return;
}

[[kernel]] void ParseCompressedBlocks(uint3 groupId_1 [[threadgroup_position_in_grid]], uint3 threadId_2 [[thread_position_in_threadgroup]], uint _builtinWaveLaneCount_0 [[threads_per_simdgroup]], zstdgpu_Counters_0 device* ZstdInOutCounters_1 [[buffer(0)]], zstdgpu_FseInfo_0 device* ZstdInOutFseInfos_1 [[buffer(1)]], zstdgpu_CompressedBlockData_0 device* ZstdInOutCompressedBlocks_1 [[buffer(2)]], zstdgpu_OffsetAndSize_0 device* ZstdInOutHufRefs_1 [[buffer(3)]], zstdgpu_LitStreamInfo_0 device* ZstdInOutLitRefs_1 [[buffer(4)]], zstdgpu_OffsetAndSize_0 device* ZstdInOutSeqStreamToRef_1 [[buffer(5)]], uint device* ZstdInOutSeqStreamToLLenFseId_1 [[buffer(6)]], uint device* ZstdInOutSeqStreamToOffsFseId_1 [[buffer(7)]], uint device* ZstdInOutSeqStreamToMLenFseId_1 [[buffer(8)]], uint device* ZstdInOutSeqStreamToBlockId_1 [[buffer(9)]], uint device* ZstdInOutBlockSizePrefix_1 [[buffer(10)]], uint device* ZstdInOutPerFrameSeqStreamMinIdx_1 [[buffer(11)]], uint device* ZstdInOutPerSeqStreamSeqStart_1 [[buffer(12)]], uint device* ZstdInOutSeqCountPrefixLookback_1 [[buffer(13)]], uint device* ZstdInOutBlockSeqCountPrefixLookback_1 [[buffer(14)]], short device* ZstdInOutFseProbs_1 [[buffer(15)]], uchar device* ZstdInOutDecompressedHuffmanWeightCount_1 [[buffer(16)]], uint device* ZstdInOutLitStreamCountPrefixLookback_1 [[buffer(17)]], uint device* ZstdInOutHufWIdToHufLitId_1 [[buffer(18)]], uint device* ZstdInOutHufLitIdToLitStreamId_1 [[buffer(19)]], uint device* ZstdInOutHufLitCompactionLookback_1 [[buffer(20)]], uint device* ZstdInCompressedData_1 [[buffer(21)]], zstdgpu_OffsetAndSize_0 device* ZstdInBlocksCMPRefs_1 [[buffer(22)]], uint device* ZstdInPerFrameBlockCountCMP_1 [[buffer(23)]], uint device* ZstdInGlobalBlockIndexPerCmpBlock_1 [[buffer(24)]], zstdgpu_ParseCompressedBlocks_Consts_0 device* ZstdConstants_ParseCompressedBlocks_Buffer_1 [[buffer(25)]])
{
    thread KernelContext_0 kernelContext_6;
    (&kernelContext_6)->ZstdInOutCounters_0 = ZstdInOutCounters_1;
    (&kernelContext_6)->ZstdInOutFseInfos_0 = ZstdInOutFseInfos_1;
    (&kernelContext_6)->ZstdInOutCompressedBlocks_0 = ZstdInOutCompressedBlocks_1;
    (&kernelContext_6)->ZstdInOutHufRefs_0 = ZstdInOutHufRefs_1;
    (&kernelContext_6)->ZstdInOutLitRefs_0 = ZstdInOutLitRefs_1;
    (&kernelContext_6)->ZstdInOutSeqStreamToRef_0 = ZstdInOutSeqStreamToRef_1;
    (&kernelContext_6)->ZstdInOutSeqStreamToLLenFseId_0 = ZstdInOutSeqStreamToLLenFseId_1;
    (&kernelContext_6)->ZstdInOutSeqStreamToOffsFseId_0 = ZstdInOutSeqStreamToOffsFseId_1;
    (&kernelContext_6)->ZstdInOutSeqStreamToMLenFseId_0 = ZstdInOutSeqStreamToMLenFseId_1;
    (&kernelContext_6)->ZstdInOutSeqStreamToBlockId_0 = ZstdInOutSeqStreamToBlockId_1;
    (&kernelContext_6)->ZstdInOutBlockSizePrefix_0 = ZstdInOutBlockSizePrefix_1;
    (&kernelContext_6)->ZstdInOutPerFrameSeqStreamMinIdx_0 = ZstdInOutPerFrameSeqStreamMinIdx_1;
    (&kernelContext_6)->ZstdInOutPerSeqStreamSeqStart_0 = ZstdInOutPerSeqStreamSeqStart_1;
    (&kernelContext_6)->ZstdInOutSeqCountPrefixLookback_0 = ZstdInOutSeqCountPrefixLookback_1;
    (&kernelContext_6)->ZstdInOutBlockSeqCountPrefixLookback_0 = ZstdInOutBlockSeqCountPrefixLookback_1;
    (&kernelContext_6)->ZstdInOutFseProbs_0 = ZstdInOutFseProbs_1;
    (&kernelContext_6)->ZstdInOutDecompressedHuffmanWeightCount_0 = ZstdInOutDecompressedHuffmanWeightCount_1;
    (&kernelContext_6)->ZstdInOutLitStreamCountPrefixLookback_0 = ZstdInOutLitStreamCountPrefixLookback_1;
    (&kernelContext_6)->ZstdInOutHufWIdToHufLitId_0 = ZstdInOutHufWIdToHufLitId_1;
    (&kernelContext_6)->ZstdInOutHufLitIdToLitStreamId_0 = ZstdInOutHufLitIdToLitStreamId_1;
    (&kernelContext_6)->ZstdInOutHufLitCompactionLookback_0 = ZstdInOutHufLitCompactionLookback_1;
    (&kernelContext_6)->ZstdInCompressedData_0 = ZstdInCompressedData_1;
    (&kernelContext_6)->ZstdInBlocksCMPRefs_0 = ZstdInBlocksCMPRefs_1;
    (&kernelContext_6)->ZstdInPerFrameBlockCountCMP_0 = ZstdInPerFrameBlockCountCMP_1;
    (&kernelContext_6)->ZstdInGlobalBlockIndexPerCmpBlock_0 = ZstdInGlobalBlockIndexPerCmpBlock_1;
    (&kernelContext_6)->ZstdConstants_ParseCompressedBlocks_Buffer_0 = ZstdConstants_ParseCompressedBlocks_Buffer_1;
    uint threadId_3 = threadId_2.x;
    uint2 groupId_2 = groupId_1.xy;
    (&kernelContext_6)->_S7 = _builtinWaveLaneCount_0;
    thread zstdgpu_Counters_0 device* srt_inoutCounters_1 = ZstdInOutCounters_1;
    thread zstdgpu_FseInfo_0 device* srt_inoutFseInfos_1 = ZstdInOutFseInfos_1;
    thread zstdgpu_CompressedBlockData_0 device* srt_inoutCompressedBlocks_1 = ZstdInOutCompressedBlocks_1;
    thread zstdgpu_OffsetAndSize_0 device* srt_inoutHufRefs_1 = ZstdInOutHufRefs_1;
    thread zstdgpu_LitStreamInfo_0 device* srt_inoutLitRefs_1 = ZstdInOutLitRefs_1;
    thread zstdgpu_OffsetAndSize_0 device* srt_inoutSeqStreamToRef_1 = ZstdInOutSeqStreamToRef_1;
    thread uint device* srt_inoutSeqStreamToLLenFseId_1 = ZstdInOutSeqStreamToLLenFseId_1;
    thread uint device* srt_inoutSeqStreamToOffsFseId_1 = ZstdInOutSeqStreamToOffsFseId_1;
    thread uint device* srt_inoutSeqStreamToMLenFseId_1 = ZstdInOutSeqStreamToMLenFseId_1;
    thread uint device* srt_inoutSeqStreamToBlockId_1 = ZstdInOutSeqStreamToBlockId_1;
    thread uint device* srt_inoutBlockSizePrefix_1 = ZstdInOutBlockSizePrefix_1;
    thread uint device* srt_inoutPerFrameSeqStreamMinIdx_1 = ZstdInOutPerFrameSeqStreamMinIdx_1;
    thread uint device* srt_inoutPerSeqStreamSeqStart_1 = ZstdInOutPerSeqStreamSeqStart_1;
    thread uint device* srt_inoutSeqCountPrefixLookback_1 = ZstdInOutSeqCountPrefixLookback_1;
    thread uint device* srt_inoutBlockSeqCountPrefixLookback_1 = ZstdInOutBlockSeqCountPrefixLookback_1;
    thread short device* srt_inoutFseProbs_1 = ZstdInOutFseProbs_1;
    thread uchar device* srt_inoutDecompressedHuffmanWeightCount_1 = ZstdInOutDecompressedHuffmanWeightCount_1;
    thread uint device* srt_inoutLitStreamCountPrefixLookback_1 = ZstdInOutLitStreamCountPrefixLookback_1;
    thread uint device* srt_inoutHufWIdToHufLitId_1 = ZstdInOutHufWIdToHufLitId_1;
    thread uint device* srt_inoutHufLitIdToLitStreamId_1 = ZstdInOutHufLitIdToLitStreamId_1;
    thread uint device* srt_inoutHufLitCompactionLookback_1 = ZstdInOutHufLitCompactionLookback_1;
    thread uint device* srt_inCompressedData_1 = ZstdInCompressedData_1;
    thread zstdgpu_OffsetAndSize_0 device* srt_inBlocksCMPRefs_1 = ZstdInBlocksCMPRefs_1;
    thread uint device* srt_inPerFrameBlockCountCMP_1 = ZstdInPerFrameBlockCountCMP_1;
    thread uint device* srt_inGlobalBlockIndexPerCmpBlock_1 = ZstdInGlobalBlockIndexPerCmpBlock_1;
    thread zstdgpu_ParseCompressedBlocks_SRT_0 srt_1;
    zstdgpu_ParseCompressedBlocks_Consts_0 _S137 = ZstdConstants_ParseCompressedBlocks_Buffer_1[int(0)];
    (&srt_1)->tgOffset_2 = _S137.tgOffset_1;
    zstdgpu_ParseCompressedBlocks_Consts_0 _S138 = ZstdConstants_ParseCompressedBlocks_Buffer_1[int(0)];
    (&srt_1)->workItemCount_1 = _S138.workItemCount_0;
    (&srt_1)->compressedBufferSizeInBytes_1 = ZstdConstants_ParseCompressedBlocks_Buffer_1[int(0)].compressedBufferSizeInBytes_0;
    (&srt_1)->frameCount_1 = ZstdConstants_ParseCompressedBlocks_Buffer_1[int(0)].frameCount_0;
    uint i_1 = zstdgpu_ConvertTo32BitGroupId_0(groupId_2, _S137.tgOffset_1) * 32U + threadId_3;
    (&srt_1)->compressedBlockCount_0 = _S138.workItemCount_0;
    zstdgpu_ShaderEntry_ParseCompressedBlocks_0(&srt_1, &srt_inoutCounters_1, &srt_inoutFseInfos_1, &srt_inoutCompressedBlocks_1, &srt_inoutHufRefs_1, &srt_inoutLitRefs_1, &srt_inoutSeqStreamToRef_1, &srt_inoutSeqStreamToLLenFseId_1, &srt_inoutSeqStreamToOffsFseId_1, &srt_inoutSeqStreamToMLenFseId_1, &srt_inoutSeqStreamToBlockId_1, &srt_inoutBlockSizePrefix_1, &srt_inoutPerFrameSeqStreamMinIdx_1, &srt_inoutPerSeqStreamSeqStart_1, &srt_inoutSeqCountPrefixLookback_1, &srt_inoutBlockSeqCountPrefixLookback_1, &srt_inoutFseProbs_1, &srt_inoutDecompressedHuffmanWeightCount_1, &srt_inoutLitStreamCountPrefixLookback_1, &srt_inoutHufWIdToHufLitId_1, &srt_inoutHufLitIdToLitStreamId_1, &srt_inoutHufLitCompactionLookback_1, &srt_inCompressedData_1, &srt_inBlocksCMPRefs_1, &srt_inPerFrameBlockCountCMP_1, &srt_inGlobalBlockIndexPerCmpBlock_1, i_1, &kernelContext_6);
    return;
}

