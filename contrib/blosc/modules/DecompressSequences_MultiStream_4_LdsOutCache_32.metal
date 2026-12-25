#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
constant array<uint, int(53)> SEQ_MATCH_LENGTH_EXTRA_BITS_AND_BASELINES_0 = { { 96U, 128U, 160U, 192U, 224U, 256U, 288U, 320U, 352U, 384U, 416U, 448U, 480U, 512U, 544U, 576U, 608U, 640U, 672U, 704U, 736U, 768U, 800U, 832U, 864U, 896U, 928U, 960U, 992U, 1024U, 1056U, 1088U, 1121U, 1185U, 1249U, 1313U, 1378U, 1506U, 1635U, 1891U, 2148U, 2660U, 3173U, 4199U, 8296U, 16489U, 32874U, 65643U, 131180U, 262253U, 524398U, 1048687U, 2097264U } };
constant array<uint, int(36)> SEQ_LITERAL_LENGTH_EXTRA_BITS_AND_BASELINES_0 = { { 0U, 32U, 64U, 96U, 128U, 160U, 192U, 224U, 256U, 288U, 320U, 352U, 384U, 416U, 448U, 480U, 513U, 577U, 641U, 705U, 770U, 898U, 1027U, 1283U, 1540U, 2054U, 4103U, 8200U, 16393U, 32778U, 65547U, 131084U, 262157U, 524302U, 1048591U, 2097168U } };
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

uint zstdgpu_ConvertTo32BitGroupId_0(uint2 groupId_0, uint tgOffset_0)
{
    return tgOffset_0 + (((groupId_0.y) << 15U) + groupId_0.x);
}

uint zstdgpu_MinU32_0(uint a_0, uint b_0)
{
    return min(a_0, b_0);
}

struct zstdgpu_OffsetAndSize_0
{
    uint offs_0;
    uint size_0;
};

struct zstdgpu_DecompressSequences_SRT_0
{
    uint tgOffset_1;
    uint workItemCount_0;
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

struct zstdgpu_FseInfo_0
{
    uint fseProbCountAndAccuracyLog2_0;
};

zstdgpu_OffsetAndSize_0 zstdgpu_GetSequenceStartAndCount_0(zstdgpu_DecompressSequences_SRT_0 thread* srt_0, uint device* thread* srt_inoutDecompressedSequenceLLen_0, uint device* thread* srt_inoutDecompressedSequenceMLen_0, uint device* thread* srt_inoutDecompressedSequenceOffs_0, uint device* thread* srt_inoutBlockSizePrefix_0, uint device* thread* srt_inoutPerSeqStreamFinalOffset1_0, uint device* thread* srt_inoutPerSeqStreamFinalOffset2_0, uint device* thread* srt_inoutPerSeqStreamFinalOffset3_0, zstdgpu_Counters_0 device* thread* srt_inCounters_0, uint32_t device* thread* srt_inCompressedData_0, zstdgpu_OffsetAndSize_0 device* thread* srt_inSeqStreamToRef_0, uint device* thread* srt_inSeqStreamToLLenFseId_0, uint device* thread* srt_inSeqStreamToOffsFseId_0, uint device* thread* srt_inSeqStreamToMLenFseId_0, uint device* thread* srt_inSeqStreamToBlockId_0, zstdgpu_FseInfo_0 device* thread* srt_inFseInfos_0, uint device* thread* srt_inPerSeqStreamSeqStart_0, uint device* thread* srt_inFseElems_0, uint seqStreamIdx_0, uint seqStreamCnt_0)
{
    thread zstdgpu_OffsetAndSize_0 ref_0;
    (&ref_0)->offs_0 = (*srt_inPerSeqStreamSeqStart_0)[seqStreamIdx_0];
    uint _S3 = seqStreamIdx_0 + 1U;
    if(_S3 == seqStreamCnt_0)
    {
        (&ref_0)->size_0 = (*srt_inCounters_0)[int(0)].Seq_Streams_DecodedItems_0;
    }
    else
    {
        (&ref_0)->size_0 = (*srt_inPerSeqStreamSeqStart_0)[_S3];
    }
    (&ref_0)->size_0 = (&ref_0)->size_0 - (&ref_0)->offs_0;
    return ref_0;
}

struct zstdgpu_SeqStreamInfo_0
{
    zstdgpu_OffsetAndSize_0 src_0;
    uint fseLLen_0;
    uint fseOffs_0;
    uint fseMLen_0;
    uint blockId_0;
};

zstdgpu_SeqStreamInfo_0 zstdgpu_LoadSeqStreamInfo_0(zstdgpu_DecompressSequences_SRT_0 thread* srt_1, uint device* thread* srt_inoutDecompressedSequenceLLen_1, uint device* thread* srt_inoutDecompressedSequenceMLen_1, uint device* thread* srt_inoutDecompressedSequenceOffs_1, uint device* thread* srt_inoutBlockSizePrefix_1, uint device* thread* srt_inoutPerSeqStreamFinalOffset1_1, uint device* thread* srt_inoutPerSeqStreamFinalOffset2_1, uint device* thread* srt_inoutPerSeqStreamFinalOffset3_1, zstdgpu_Counters_0 device* thread* srt_inCounters_1, uint32_t device* thread* srt_inCompressedData_1, zstdgpu_OffsetAndSize_0 device* thread* srt_inSeqStreamToRef_1, uint device* thread* srt_inSeqStreamToLLenFseId_1, uint device* thread* srt_inSeqStreamToOffsFseId_1, uint device* thread* srt_inSeqStreamToMLenFseId_1, uint device* thread* srt_inSeqStreamToBlockId_1, zstdgpu_FseInfo_0 device* thread* srt_inFseInfos_1, uint device* thread* srt_inPerSeqStreamSeqStart_1, uint device* thread* srt_inFseElems_1, uint seqStreamIdx_1)
{
    thread zstdgpu_SeqStreamInfo_0 info_0;
    (&info_0)->src_0 = (*srt_inSeqStreamToRef_1)[seqStreamIdx_1];
    (&info_0)->fseLLen_0 = (*srt_inSeqStreamToLLenFseId_1)[seqStreamIdx_1];
    (&info_0)->fseOffs_0 = (*srt_inSeqStreamToOffsFseId_1)[seqStreamIdx_1];
    (&info_0)->fseMLen_0 = (*srt_inSeqStreamToMLenFseId_1)[seqStreamIdx_1];
    (&info_0)->blockId_0 = (*srt_inSeqStreamToBlockId_1)[seqStreamIdx_1];
    return info_0;
}

uint zstdgpu_EncodeSeqRepeatOffset_0(uint x_0)
{
    return (x_0 << 27U) | 671088639U;
}

void zstdgpu_SequenceOffsets_Init_0(uint thread* offset1_0, uint thread* offset2_0, uint thread* offset3_0)
{
    *offset1_0 = zstdgpu_EncodeSeqRepeatOffset_0(1U);
    *offset2_0 = zstdgpu_EncodeSeqRepeatOffset_0(2U);
    *offset3_0 = zstdgpu_EncodeSeqRepeatOffset_0(3U);
    return;
}

uint zstdgpu_ByteOffsetLoadU32_0(uint32_t device* buffer_0, uint offset_0)
{
    uint _S4 = as_type<uint>(buffer_0[(uint(int(offset_0)))>>2]);
    return _S4;
}

uint zstdgpu_FindFirstBitHiU32_Nonzero_0(uint v_0)
{
    return 31U - firstbitlow_0(reverse_bits(v_0));
}

struct zstdgpu_Backward_BitBuffer_V0_0
{
    ulong bitbuf_0;
    uint bitcnt_0;
    uint bitcntLast_0;
    uint lastByteOffset_0;
    uint baseByteOffset_0;
    bool hadlastrefill_0;
    bool overrun_0;
};

void zstdgpu_Backward_BitBuffer_V0_InitWithSegment_0(zstdgpu_Backward_BitBuffer_V0_0 thread* outBuffer_0, uint32_t device* thread* outBuffer_buffer_0, uint32_t device* buffer_1, const zstdgpu_OffsetAndSize_0 thread* segment_0)
{
    uint datasz_0 = segment_0->offs_0 + segment_0->size_0;
    uint baseByteOffset_1 = (segment_0->offs_0) & 4294967292U;
    uint lastByteOffset_1 = (datasz_0 - 1U) & 4294967292U;
    uint bitbuf_1 = (zstdgpu_ByteOffsetLoadU32_0(buffer_1, lastByteOffset_1)) & (4294967295U >> ((32U - ((datasz_0 & 3U) << 3U)) & 31U));
    uint bitcnt_1 = zstdgpu_FindFirstBitHiU32_Nonzero_0(bitbuf_1);
    uint bitbuf_2 = bitbuf_1 & ((1U << bitcnt_1) - 1U);
    uint bitcntLast_1 = ((segment_0->offs_0) & 3U) << 3U;
    bool _S5 = baseByteOffset_1 == lastByteOffset_1;
    uint lobitcnt_0;
    if(_S5)
    {
        lobitcnt_0 = bitcntLast_1;
    }
    else
    {
        lobitcnt_0 = 0U;
    }
    uint bitcnt_2 = bitcnt_1 - lobitcnt_0;
    uint bitbuf_3 = bitbuf_2 >> lobitcnt_0;
    *outBuffer_buffer_0 = buffer_1;
    outBuffer_0->bitbuf_0 = ulong(bitbuf_3);
    outBuffer_0->bitcnt_0 = bitcnt_2;
    outBuffer_0->bitcntLast_0 = bitcntLast_1;
    outBuffer_0->lastByteOffset_0 = lastByteOffset_1;
    outBuffer_0->baseByteOffset_0 = baseByteOffset_1;
    outBuffer_0->hadlastrefill_0 = _S5;
    outBuffer_0->overrun_0 = false;
    return;
}

uint zstdgpu_ComputeFseIndexLLen_0(uint indexLLen_0, uint cmpBlockCount_0)
{
    return 256U + cmpBlockCount_0 + indexLLen_0;
}

uint zstdgpu_ComputeFseDataStartLLen_0(uint indexLLen_1, uint cmpBlockCount_1)
{
    return 256U + cmpBlockCount_1 * 128U + indexLLen_1 * 512U;
}

uint zstdgpu_ComputeFseDataStartFromFseIndexLLen_0(uint fseIndex_0, uint cmpBlockCount_2)
{
    uint _S6;
    if(fseIndex_0 < 256U)
    {
        _S6 = fseIndex_0;
    }
    else
    {
        _S6 = zstdgpu_ComputeFseDataStartLLen_0(fseIndex_0 - zstdgpu_ComputeFseIndexLLen_0(0U, cmpBlockCount_2), cmpBlockCount_2);
    }
    return _S6;
}

uint zstdgpu_ComputeFseIndexOffs_0(uint indexOffs_0, uint cmpBlockCount_3)
{
    return 256U + (2U * cmpBlockCount_3 + 1U) + indexOffs_0;
}

uint zstdgpu_ComputeFseDataStartOffs_0(uint indexOffs_1, uint cmpBlockCount_4)
{
    return 768U + cmpBlockCount_4 * 640U + indexOffs_1 * 256U;
}

uint zstdgpu_ComputeFseDataStartFromFseIndexOffs_0(uint fseIndex_1, uint cmpBlockCount_5)
{
    uint _S7;
    if(fseIndex_1 < 256U)
    {
        _S7 = fseIndex_1;
    }
    else
    {
        _S7 = zstdgpu_ComputeFseDataStartOffs_0(fseIndex_1 - zstdgpu_ComputeFseIndexOffs_0(0U, cmpBlockCount_5), cmpBlockCount_5);
    }
    return _S7;
}

uint zstdgpu_ComputeFseIndexMLen_0(uint indexMLen_0, uint cmpBlockCount_6)
{
    return 256U + (3U * cmpBlockCount_6 + 2U) + indexMLen_0;
}

uint zstdgpu_ComputeFseDataStartMLen_0(uint indexMLen_1, uint cmpBlockCount_7)
{
    return 1024U + cmpBlockCount_7 * 896U + indexMLen_1 * 512U;
}

uint zstdgpu_ComputeFseDataStartFromFseIndexMLen_0(uint fseIndex_2, uint cmpBlockCount_8)
{
    uint _S8;
    if(fseIndex_2 < 256U)
    {
        _S8 = fseIndex_2;
    }
    else
    {
        _S8 = zstdgpu_ComputeFseDataStartMLen_0(fseIndex_2 - zstdgpu_ComputeFseIndexMLen_0(0U, cmpBlockCount_8), cmpBlockCount_8);
    }
    return _S8;
}

void zstdgpu_Backward_BitBuffer_V0_Refill_0(zstdgpu_Backward_BitBuffer_V0_0 thread* inoutBuffer_0, uint32_t device* thread* inoutBuffer_buffer_0, uint bitcnt_3)
{
    bool _S9;
    if((inoutBuffer_0->bitcnt_0) < bitcnt_3)
    {
        _S9 = !inoutBuffer_0->hadlastrefill_0;
    }
    else
    {
        _S9 = false;
    }
    if(_S9)
    {
        uint _S10 = inoutBuffer_0->lastByteOffset_0 - 4U;
        inoutBuffer_0->lastByteOffset_0 = _S10;
        uint lobitcnt_1;
        if(_S10 > (inoutBuffer_0->baseByteOffset_0))
        {
            lobitcnt_1 = 0U;
        }
        else
        {
            lobitcnt_1 = inoutBuffer_0->bitcntLast_0;
        }
        uint hibitcnt_0 = 32U - lobitcnt_1;
        inoutBuffer_0->bitbuf_0 = ((inoutBuffer_0->bitbuf_0) << hibitcnt_0) | ulong((zstdgpu_ByteOffsetLoadU32_0(*inoutBuffer_buffer_0, _S10)) >> lobitcnt_1);
        inoutBuffer_0->bitcnt_0 = inoutBuffer_0->bitcnt_0 + hibitcnt_0;
        inoutBuffer_0->hadlastrefill_0 = !(_S10 > (inoutBuffer_0->baseByteOffset_0));
    }
    if((inoutBuffer_0->bitcnt_0) < bitcnt_3)
    {
        inoutBuffer_0->bitbuf_0 = (inoutBuffer_0->bitbuf_0) << 32U;
        inoutBuffer_0->bitcnt_0 = inoutBuffer_0->bitcnt_0 + 32U;
        inoutBuffer_0->overrun_0 = true;
    }
    return;
}

uint zstdgpu_Backward_BitBuffer_V0_Top_0(const zstdgpu_Backward_BitBuffer_V0_0 thread* inBuffer_0, uint32_t device* inBuffer_buffer_0, uint bitcnt_4)
{
    return uint((inBuffer_0->bitbuf_0) >> (inBuffer_0->bitcnt_0 - bitcnt_4));
}

void zstdgpu_Backward_BitBuffer_V0_Pop_0(zstdgpu_Backward_BitBuffer_V0_0 thread* inoutBuffer_1, uint32_t device* thread* inoutBuffer_buffer_1, uint bitcnt_5)
{
    inoutBuffer_1->bitbuf_0 = (inoutBuffer_1->bitbuf_0) & (~(18446744073709551615ULL << (inoutBuffer_1->bitcnt_0 - bitcnt_5)));
    inoutBuffer_1->bitcnt_0 = inoutBuffer_1->bitcnt_0 - bitcnt_5;
    return;
}

uint zstdgpu_Backward_BitBuffer_V0_GetNoRefill_0(zstdgpu_Backward_BitBuffer_V0_0 thread* inoutBitBuffer_0, uint32_t device* thread* inoutBitBuffer_buffer_0, uint bitcnt_6)
{
    thread zstdgpu_Backward_BitBuffer_V0_0 _S11 = *inoutBitBuffer_0;
    uint _S12 = zstdgpu_Backward_BitBuffer_V0_Top_0(&_S11, *inoutBitBuffer_buffer_0, bitcnt_6);
    zstdgpu_Backward_BitBuffer_V0_Pop_0(inoutBitBuffer_0, inoutBitBuffer_buffer_0, bitcnt_6);
    return _S12;
}

uint zstdgpu_Backward_BitBuffer_V0_GetNoRefill_1(zstdgpu_Backward_BitBuffer_V0_0 thread* inoutBitBuffer_1, uint32_t device* thread* inoutBitBuffer_buffer_1, uint bitcnt_7)
{
    thread zstdgpu_Backward_BitBuffer_V0_0 _S13 = *inoutBitBuffer_1;
    uint _S14 = zstdgpu_Backward_BitBuffer_V0_Top_0(&_S13, *inoutBitBuffer_buffer_1, bitcnt_7);
    zstdgpu_Backward_BitBuffer_V0_Pop_0(inoutBitBuffer_1, inoutBitBuffer_buffer_1, bitcnt_7);
    return _S14;
}

uint zstdgpu_FseElem_Symbol_0(uint packed_0)
{
    return packed_0 & 255U;
}

uint zstdgpu_Backward_BitBuffer_V0_Get_0(zstdgpu_Backward_BitBuffer_V0_0 thread* inoutBitBuffer_2, uint32_t device* thread* inoutBitBuffer_buffer_2, uint bitcnt_8)
{
    zstdgpu_Backward_BitBuffer_V0_Refill_0(inoutBitBuffer_2, inoutBitBuffer_buffer_2, bitcnt_8);
    thread zstdgpu_Backward_BitBuffer_V0_0 _S15 = *inoutBitBuffer_2;
    uint _S16 = zstdgpu_Backward_BitBuffer_V0_Top_0(&_S15, *inoutBitBuffer_buffer_2, bitcnt_8);
    zstdgpu_Backward_BitBuffer_V0_Pop_0(inoutBitBuffer_2, inoutBitBuffer_buffer_2, bitcnt_8);
    return _S16;
}

void zstdgpu_ReadSeqBitsAndDecompress_0(zstdgpu_Backward_BitBuffer_V0_0 thread* bitBuffer_0, uint32_t device* thread* bitBuffer_buffer_0, uint symbolLLen_0, uint symbolOffs_0, uint symbolMLen_0, uint thread* outLLen_0, uint thread* outOffs_0, uint thread* outMLen_0, bool skipOffsRefill_0)
{
    uint symbolOffs_Clamped_0 = zstdgpu_MinU32_0(symbolOffs_0, 28U);
    uint bitcntLLen_0 = (SEQ_LITERAL_LENGTH_EXTRA_BITS_AND_BASELINES_0[symbolLLen_0]) & 31U;
    uint bitcntMLen_0 = (SEQ_MATCH_LENGTH_EXTRA_BITS_AND_BASELINES_0[symbolMLen_0]) & 31U;
    uint bitsOffs_0;
    if(skipOffsRefill_0)
    {
        uint _S17 = zstdgpu_Backward_BitBuffer_V0_GetNoRefill_1(bitBuffer_0, bitBuffer_buffer_0, symbolOffs_Clamped_0);
        bitsOffs_0 = _S17;
    }
    else
    {
        uint _S18 = zstdgpu_Backward_BitBuffer_V0_Get_0(bitBuffer_0, bitBuffer_buffer_0, symbolOffs_Clamped_0);
        bitsOffs_0 = _S18;
    }
    uint _S19 = zstdgpu_Backward_BitBuffer_V0_Get_0(bitBuffer_0, bitBuffer_buffer_0, bitcntMLen_0 + bitcntLLen_0);
    uint bitsLLen_0 = _S19 & ((1U << bitcntLLen_0) - 1U);
    uint bitsMLen_0 = _S19 >> bitcntLLen_0;
    *outOffs_0 = (1U << symbolOffs_Clamped_0) + bitsOffs_0;
    *outMLen_0 = ((SEQ_MATCH_LENGTH_EXTRA_BITS_AND_BASELINES_0[symbolMLen_0]) >> 5U) + bitsMLen_0;
    *outLLen_0 = ((SEQ_LITERAL_LENGTH_EXTRA_BITS_AND_BASELINES_0[symbolLLen_0]) >> 5U) + bitsLLen_0;
    return;
}

uint zstdgpu_SubtractByteFromSeqOffset_0(uint x_1)
{
    return x_1 - 1U;
}

uint zstdgpu_UpdatePreviousAndRecomputeIncoming_0(uint thread* offset1_1, uint thread* offset2_1, uint thread* offset3_1, uint offset_1, uint llen_0)
{
    bool isRep_0 = offset_1 <= 3U;
    bool _S20;
    if(isRep_0)
    {
        _S20 = llen_0 == 0U;
    }
    else
    {
        _S20 = false;
    }
    uint repOffset_0;
    if(_S20)
    {
        repOffset_0 = 1U;
    }
    else
    {
        repOffset_0 = 0U;
    }
    uint offsetAdj_0 = offset_1 + repOffset_0;
    if(offsetAdj_0 < 3U)
    {
        if(offsetAdj_0 < 2U)
        {
            repOffset_0 = *offset1_1;
        }
        else
        {
            repOffset_0 = *offset2_1;
        }
    }
    else
    {
        if(offsetAdj_0 < 4U)
        {
            repOffset_0 = *offset3_1;
        }
        else
        {
            repOffset_0 = zstdgpu_SubtractByteFromSeqOffset_0(*offset1_1);
        }
    }
    uint encodedOffset_0;
    if(isRep_0)
    {
        encodedOffset_0 = repOffset_0;
    }
    else
    {
        encodedOffset_0 = offset_1;
    }
    if(offsetAdj_0 >= 3U)
    {
        repOffset_0 = *offset2_1;
    }
    else
    {
        repOffset_0 = *offset3_1;
    }
    *offset3_1 = repOffset_0;
    if(offsetAdj_0 >= 2U)
    {
        repOffset_0 = *offset1_1;
    }
    else
    {
        repOffset_0 = *offset2_1;
    }
    *offset2_1 = repOffset_0;
    *offset1_1 = encodedOffset_0;
    return encodedOffset_0;
}

uint zs_AddLength_0(uint total_0, uint length_0)
{
    return zstdgpu_MinU32_0(total_0 + length_0, 1048576U);
}

struct zstdgpu_DecompressSequences_Consts_0
{
    uint tgOffset_2;
    uint workItemCount_1;
};

struct KernelContext_0
{
    uint device* ZstdInOutDecompressedSequenceLLen_0;
    uint device* ZstdInOutDecompressedSequenceMLen_0;
    uint device* ZstdInOutDecompressedSequenceOffs_0;
    uint device* ZstdInOutBlockSizePrefix_0;
    uint device* ZstdInOutPerSeqStreamFinalOffset1_0;
    uint device* ZstdInOutPerSeqStreamFinalOffset2_0;
    uint device* ZstdInOutPerSeqStreamFinalOffset3_0;
    zstdgpu_Counters_0 device* ZstdInCounters_0;
    uint32_t device* ZstdInCompressedData_0;
    zstdgpu_OffsetAndSize_0 device* ZstdInSeqStreamToRef_0;
    uint device* ZstdInSeqStreamToLLenFseId_0;
    uint device* ZstdInSeqStreamToOffsFseId_0;
    uint device* ZstdInSeqStreamToMLenFseId_0;
    uint device* ZstdInSeqStreamToBlockId_0;
    zstdgpu_FseInfo_0 device* ZstdInFseInfos_0;
    uint device* ZstdInPerSeqStreamSeqStart_0;
    uint device* ZstdInFseElems_0;
    zstdgpu_DecompressSequences_Consts_0 device* ZstdConstants_DecompressSequences_Buffer_0;
    uint _S21;
    uint _S22;
    array<uint, int(3072)> threadgroup* Lds_0;
};

void zstdgpu_LdsStoreU32_0(uint offsetInUInt32_0, uint x_2, KernelContext_0 thread* kernelContext_0)
{
    (*kernelContext_0->Lds_0)[offsetInUInt32_0] = x_2;
    return;
}

uint zstdgpu_FseElem_Bitcnt_0(uint packed_1)
{
    return (packed_1 >> 8U) & 255U;
}

uint zstdgpu_FseElem_NState_0(uint packed_2)
{
    return packed_2 >> 16U;
}

void zstdgpu_ReadExtraBitsAndUpdateState_0(zstdgpu_Backward_BitBuffer_V0_0 thread* bitBuffer_1, uint32_t device* thread* bitBuffer_buffer_1, uint fseElemLLen_0, uint fseElemOffs_0, uint fseElemMLen_0, uint thread* stateLLen_0, uint thread* stateOffs_0, uint thread* stateMLen_0)
{
    uint restbitcntMLen_0 = zstdgpu_FseElem_Bitcnt_0(fseElemMLen_0);
    uint restbitcntOffs_0 = zstdgpu_FseElem_Bitcnt_0(fseElemOffs_0);
    uint _S23 = zstdgpu_Backward_BitBuffer_V0_Get_0(bitBuffer_1, bitBuffer_buffer_1, zstdgpu_FseElem_Bitcnt_0(fseElemLLen_0) + restbitcntMLen_0 + restbitcntOffs_0);
    uint restOffs_0 = _S23 & ((1U << restbitcntOffs_0) - 1U);
    uint packedBits_0 = _S23 >> restbitcntOffs_0;
    uint restMLen_0 = packedBits_0 & ((1U << restbitcntMLen_0) - 1U);
    *stateLLen_0 = zstdgpu_FseElem_NState_0(fseElemLLen_0) + (packedBits_0 >> restbitcntMLen_0);
    *stateMLen_0 = zstdgpu_FseElem_NState_0(fseElemMLen_0) + restMLen_0;
    *stateOffs_0 = zstdgpu_FseElem_NState_0(fseElemOffs_0) + restOffs_0;
    return;
}

uint zstdgpu_LdsLoadU32_0(uint offsetInUInt32_1, KernelContext_0 thread* kernelContext_1)
{
    return (*kernelContext_1->Lds_0)[offsetInUInt32_1];
}

bool zs_Refused_0(uint sizeOrStatus_0)
{
    return (sizeOrStatus_0 >> 31U) != 0U;
}

uint zs_SizeOfBlock_0(uint literalSize_0, uint totalLLen_0, uint totalMLen_0, bool ended_0)
{
    if(zs_Refused_0(literalSize_0))
    {
        return literalSize_0;
    }
    bool _S24;
    if(!ended_0)
    {
        _S24 = true;
    }
    else
    {
        _S24 = totalLLen_0 > literalSize_0;
    }
    if(_S24)
    {
        _S24 = true;
    }
    else
    {
        _S24 = (literalSize_0 + totalMLen_0) > 131072U;
    }
    if(_S24)
    {
        return 2692349977U;
    }
    return literalSize_0 + totalMLen_0;
}

void zstdgpu_ShaderEntry_DecompressSequences_MultiStream_LdsOutCache_0(zstdgpu_DecompressSequences_SRT_0 thread* srt_2, uint device* thread* srt_inoutDecompressedSequenceLLen_2, uint device* thread* srt_inoutDecompressedSequenceMLen_2, uint device* thread* srt_inoutDecompressedSequenceOffs_2, uint device* thread* srt_inoutBlockSizePrefix_2, uint device* thread* srt_inoutPerSeqStreamFinalOffset1_2, uint device* thread* srt_inoutPerSeqStreamFinalOffset2_2, uint device* thread* srt_inoutPerSeqStreamFinalOffset3_2, zstdgpu_Counters_0 device* thread* srt_inCounters_2, uint32_t device* thread* srt_inCompressedData_2, zstdgpu_OffsetAndSize_0 device* thread* srt_inSeqStreamToRef_2, uint device* thread* srt_inSeqStreamToLLenFseId_2, uint device* thread* srt_inSeqStreamToOffsFseId_2, uint device* thread* srt_inSeqStreamToMLenFseId_2, uint device* thread* srt_inSeqStreamToBlockId_2, zstdgpu_FseInfo_0 device* thread* srt_inFseInfos_2, uint device* thread* srt_inPerSeqStreamSeqStart_2, uint device* thread* srt_inFseElems_2, uint groupId_1, uint threadId_0, uint tgSize_0, uint streamsPerGroup_0, uint cacheDwordsPerStream_0, KernelContext_0 thread* kernelContext_2)
{
    zstdgpu_Counters_0 _S25 = (*srt_inCounters_2)[int(0)];
    uint seqStreamBeg_0 = groupId_1 * streamsPerGroup_0;
    if(seqStreamBeg_0 >= (_S25.Seq_Streams_0))
    {
        return;
    }
    uint seqStreamCntInGroup_0 = zstdgpu_MinU32_0(_S25.Seq_Streams_0 - seqStreamBeg_0, streamsPerGroup_0);
    uint laneCnt_0 = zstdgpu_MinU32_0(kernelContext_2->_S21, tgSize_0);
    uint waveCnt_0 = tgSize_0 / laneCnt_0;
    uint _S26 = threadId_0 / laneCnt_0;
    uint waveIdx_0 = simd_broadcast_first(_S26);
    uint _S27 = kernelContext_2->_S22;
    uint streamsPerWave_0 = streamsPerGroup_0 / waveCnt_0;
    uint waveStreamBase_0 = waveIdx_0 * streamsPerWave_0;
    uint waveStreamEnd_0 = zstdgpu_MinU32_0(waveStreamBase_0 + streamsPerWave_0, seqStreamCntInGroup_0);
    uint laneStreamIdxInGroup_0 = waveStreamBase_0 + _S27;
    bool seqStreamActive_0 = laneStreamIdxInGroup_0 < waveStreamEnd_0;
    uint seqStreamIdxInGroup_0 = zstdgpu_MinU32_0(laneStreamIdxInGroup_0, seqStreamCntInGroup_0 - 1U);
    uint seqStreamIdx_2 = seqStreamBeg_0 + seqStreamIdxInGroup_0;
    zstdgpu_Counters_0 _S28 = (*srt_inCounters_2)[int(0)];
    zstdgpu_OffsetAndSize_0 _S29 = zstdgpu_GetSequenceStartAndCount_0(srt_2, srt_inoutDecompressedSequenceLLen_2, srt_inoutDecompressedSequenceMLen_2, srt_inoutDecompressedSequenceOffs_2, srt_inoutBlockSizePrefix_2, srt_inoutPerSeqStreamFinalOffset1_2, srt_inoutPerSeqStreamFinalOffset2_2, srt_inoutPerSeqStreamFinalOffset3_2, srt_inCounters_2, srt_inCompressedData_2, srt_inSeqStreamToRef_2, srt_inSeqStreamToLLenFseId_2, srt_inSeqStreamToOffsFseId_2, srt_inSeqStreamToMLenFseId_2, srt_inSeqStreamToBlockId_2, srt_inFseInfos_2, srt_inPerSeqStreamSeqStart_2, srt_inFseElems_2, seqStreamIdx_2, _S25.Seq_Streams_0);
    zstdgpu_SeqStreamInfo_0 _S30 = zstdgpu_LoadSeqStreamInfo_0(srt_2, srt_inoutDecompressedSequenceLLen_2, srt_inoutDecompressedSequenceMLen_2, srt_inoutDecompressedSequenceOffs_2, srt_inoutBlockSizePrefix_2, srt_inoutPerSeqStreamFinalOffset1_2, srt_inoutPerSeqStreamFinalOffset2_2, srt_inoutPerSeqStreamFinalOffset3_2, srt_inCounters_2, srt_inCompressedData_2, srt_inSeqStreamToRef_2, srt_inSeqStreamToLLenFseId_2, srt_inSeqStreamToOffsFseId_2, srt_inSeqStreamToMLenFseId_2, srt_inSeqStreamToBlockId_2, srt_inFseInfos_2, srt_inPerSeqStreamSeqStart_2, srt_inFseElems_2, seqStreamIdx_2);
    thread uint offset1_2;
    thread uint offset2_2;
    thread uint offset3_2;
    zstdgpu_SequenceOffsets_Init_0(&offset1_2, &offset2_2, &offset3_2);
    thread zstdgpu_OffsetAndSize_0 _S31 = _S30.src_0;
    thread zstdgpu_Backward_BitBuffer_V0_0 bitBuffer_2;
    thread uint32_t device* bitBuffer_buffer_2;
    zstdgpu_Backward_BitBuffer_V0_InitWithSegment_0(&bitBuffer_2, &bitBuffer_buffer_2, *srt_inCompressedData_2, &_S31);
    uint literalSize_1 = *(*srt_inoutBlockSizePrefix_2+_S30.blockId_0);
    uint _S32 = zstdgpu_ComputeFseDataStartFromFseIndexLLen_0(_S30.fseLLen_0, _S28.Blocks_CMP_0);
    uint _S33 = zstdgpu_ComputeFseDataStartFromFseIndexOffs_0(_S30.fseOffs_0, _S28.Blocks_CMP_0);
    uint _S34 = zstdgpu_ComputeFseDataStartFromFseIndexMLen_0(_S30.fseMLen_0, _S28.Blocks_CMP_0);
    uint initBitcntLLen_0 = ((*srt_inFseInfos_2)[_S30.fseLLen_0].fseProbCountAndAccuracyLog2_0) >> 8U;
    uint initBitcntOffs_0 = ((*srt_inFseInfos_2)[_S30.fseOffs_0].fseProbCountAndAccuracyLog2_0) >> 8U;
    uint initBitcntMLen_0 = ((*srt_inFseInfos_2)[_S30.fseMLen_0].fseProbCountAndAccuracyLog2_0) >> 8U;
    zstdgpu_Backward_BitBuffer_V0_Refill_0(&bitBuffer_2, &bitBuffer_buffer_2, initBitcntLLen_0 + initBitcntOffs_0 + initBitcntMLen_0);
    uint _S35 = zstdgpu_Backward_BitBuffer_V0_GetNoRefill_0(&bitBuffer_2, &bitBuffer_buffer_2, initBitcntLLen_0);
    thread uint stateLLen_1 = _S35;
    uint _S36 = zstdgpu_Backward_BitBuffer_V0_GetNoRefill_0(&bitBuffer_2, &bitBuffer_buffer_2, initBitcntOffs_0);
    thread uint stateOffs_1 = _S36;
    uint _S37 = zstdgpu_Backward_BitBuffer_V0_GetNoRefill_0(&bitBuffer_2, &bitBuffer_buffer_2, initBitcntMLen_0);
    thread uint stateMLen_1 = _S37;
    uint _S38 = seqStreamIdxInGroup_0 * cacheDwordsPerStream_0;
    uint totalMLen_1;
    if(seqStreamActive_0)
    {
        totalMLen_1 = _S29.size_0;
    }
    else
    {
        totalMLen_1 = 0U;
    }
    uint _S39 = _S29.offs_0 + totalMLen_1;
    totalMLen_1 = 0U;
    uint totalLLen_1 = 0U;
    uint seqIdx_0 = _S29.offs_0;
    for(;;)
    {
        uint _S40 = zstdgpu_MinU32_0(seqIdx_0 + cacheDwordsPerStream_0, _S39);
        uint seqIdx_1 = seqIdx_0;
        for(;;)
        {
            if(seqIdx_1 < _S40)
            {
            }
            else
            {
                break;
            }
            uint _S41 = stateLLen_1 + _S32;
            stateLLen_1 = _S41;
            uint _S42 = stateOffs_1 + _S33;
            stateOffs_1 = _S42;
            uint _S43 = stateMLen_1 + _S34;
            stateMLen_1 = _S43;
            uint fseElemLLen_1 = (*srt_inFseElems_2)[_S41];
            uint fseElemOffs_1 = (*srt_inFseElems_2)[_S42];
            uint fseElemMLen_1 = (*srt_inFseElems_2)[_S43];
            thread uint llen_1 = 0U;
            thread uint offs_1 = 0U;
            thread uint mlen_0 = 0U;
            zstdgpu_ReadSeqBitsAndDecompress_0(&bitBuffer_2, &bitBuffer_buffer_2, zstdgpu_FseElem_Symbol_0(fseElemLLen_1), zstdgpu_FseElem_Symbol_0(fseElemOffs_1), zstdgpu_FseElem_Symbol_0(fseElemMLen_1), &llen_1, &offs_1, &mlen_0, false);
            uint _S44 = zstdgpu_UpdatePreviousAndRecomputeIncoming_0(&offset1_2, &offset2_2, &offset3_2, offs_1, llen_1);
            offs_1 = _S44;
            uint _S45 = zs_AddLength_0(totalMLen_1, mlen_0);
            uint _S46 = zs_AddLength_0(totalLLen_1, llen_1);
            uint seqIdxInBatch_0 = seqIdx_1 - seqIdx_0;
            uint seqIdxInCache_0 = (seqIdxInBatch_0 & 4294967264U) + ((seqIdxInBatch_0 + seqStreamIdxInGroup_0) & 31U);
            zstdgpu_LdsStoreU32_0(_S38 + seqIdxInCache_0, llen_1, kernelContext_2);
            zstdgpu_LdsStoreU32_0(1024U + _S38 + seqIdxInCache_0, mlen_0, kernelContext_2);
            zstdgpu_LdsStoreU32_0(2048U + _S38 + seqIdxInCache_0, _S44, kernelContext_2);
            uint seqIdx_2 = seqIdx_1 + 1U;
            if(seqIdx_2 < _S39)
            {
                zstdgpu_ReadExtraBitsAndUpdateState_0(&bitBuffer_2, &bitBuffer_buffer_2, fseElemLLen_1, fseElemOffs_1, fseElemMLen_1, &stateLLen_1, &stateOffs_1, &stateMLen_1);
            }
            totalMLen_1 = _S45;
            totalLLen_1 = _S46;
            seqIdx_1 = seqIdx_2;
        }
        uint i_0 = waveStreamBase_0;
        for(;;)
        {
            if(i_0 < waveStreamEnd_0)
            {
            }
            else
            {
                break;
            }
            int _S47 = int(i_0 - waveStreamBase_0);
            uint _S48 = (simd_shuffle((_S40 - seqIdx_0), ushort((_S47))));
            uint _S49 = (simd_shuffle((seqIdx_0), ushort((_S47))));
            uint seqIdxToStore_0 = kernelContext_2->_S22;
            for(;;)
            {
                if((seqIdxToStore_0 - kernelContext_2->_S22) < _S48)
                {
                }
                else
                {
                    break;
                }
                if(seqIdxToStore_0 < _S48)
                {
                    uint srcOffset_0 = i_0 * cacheDwordsPerStream_0 + ((seqIdxToStore_0 & 4294967264U) + ((seqIdxToStore_0 + i_0) & 31U));
                    uint _S50 = zstdgpu_LdsLoadU32_0(srcOffset_0, kernelContext_2);
                    uint _S51 = zstdgpu_LdsLoadU32_0(1024U + srcOffset_0, kernelContext_2);
                    uint _S52 = zstdgpu_LdsLoadU32_0(2048U + srcOffset_0, kernelContext_2);
                    uint _S53 = _S49 + seqIdxToStore_0;
                    *(*srt_inoutDecompressedSequenceLLen_2+_S53) = _S50;
                    *(*srt_inoutDecompressedSequenceMLen_2+_S53) = _S51;
                    *(*srt_inoutDecompressedSequenceOffs_2+_S53) = _S52;
                }
                seqIdxToStore_0 = seqIdxToStore_0 + laneCnt_0;
            }
            i_0 = i_0 + 1U;
        }
        bool _S54 = simd_any(seqIdx_1 < _S39);
        if(!_S54)
        {
            break;
        }
        seqIdx_0 = seqIdx_1;
    }
    if(seqStreamActive_0)
    {
        bool ended_1;
        if((&bitBuffer_2)->hadlastrefill_0)
        {
            ended_1 = ((&bitBuffer_2)->bitcnt_0) == 0U;
        }
        else
        {
            ended_1 = false;
        }
        if(ended_1)
        {
            ended_1 = !(&bitBuffer_2)->overrun_0;
        }
        else
        {
            ended_1 = false;
        }
        *(*srt_inoutBlockSizePrefix_2+_S30.blockId_0) = zs_SizeOfBlock_0(literalSize_1, totalLLen_1, totalMLen_1, ended_1);
        *(*srt_inoutPerSeqStreamFinalOffset1_2+seqStreamIdx_2) = offset1_2;
        *(*srt_inoutPerSeqStreamFinalOffset2_2+seqStreamIdx_2) = offset2_2;
        *(*srt_inoutPerSeqStreamFinalOffset3_2+seqStreamIdx_2) = offset3_2;
    }
    return;
}

[[kernel]] void DecompressSequences_MultiStream_4_LdsOutCache_32(uint3 groupId2_0 [[threadgroup_position_in_grid]], uint3 i_1 [[thread_position_in_threadgroup]], uint _builtinWaveLaneCount_0 [[threads_per_simdgroup]], uint _builtinWaveLaneIndex_0 [[thread_index_in_simdgroup]], uint device* ZstdInOutDecompressedSequenceLLen_1 [[buffer(0)]], uint device* ZstdInOutDecompressedSequenceMLen_1 [[buffer(1)]], uint device* ZstdInOutDecompressedSequenceOffs_1 [[buffer(2)]], uint device* ZstdInOutBlockSizePrefix_1 [[buffer(3)]], uint device* ZstdInOutPerSeqStreamFinalOffset1_1 [[buffer(4)]], uint device* ZstdInOutPerSeqStreamFinalOffset2_1 [[buffer(5)]], uint device* ZstdInOutPerSeqStreamFinalOffset3_1 [[buffer(6)]], zstdgpu_Counters_0 device* ZstdInCounters_1 [[buffer(7)]], uint32_t device* ZstdInCompressedData_1 [[buffer(8)]], zstdgpu_OffsetAndSize_0 device* ZstdInSeqStreamToRef_1 [[buffer(9)]], uint device* ZstdInSeqStreamToLLenFseId_1 [[buffer(10)]], uint device* ZstdInSeqStreamToOffsFseId_1 [[buffer(11)]], uint device* ZstdInSeqStreamToMLenFseId_1 [[buffer(12)]], uint device* ZstdInSeqStreamToBlockId_1 [[buffer(13)]], zstdgpu_FseInfo_0 device* ZstdInFseInfos_1 [[buffer(14)]], uint device* ZstdInPerSeqStreamSeqStart_1 [[buffer(15)]], uint device* ZstdInFseElems_1 [[buffer(16)]], zstdgpu_DecompressSequences_Consts_0 device* ZstdConstants_DecompressSequences_Buffer_1 [[buffer(17)]])
{
    thread KernelContext_0 kernelContext_3;
    (&kernelContext_3)->ZstdInOutDecompressedSequenceLLen_0 = ZstdInOutDecompressedSequenceLLen_1;
    (&kernelContext_3)->ZstdInOutDecompressedSequenceMLen_0 = ZstdInOutDecompressedSequenceMLen_1;
    (&kernelContext_3)->ZstdInOutDecompressedSequenceOffs_0 = ZstdInOutDecompressedSequenceOffs_1;
    (&kernelContext_3)->ZstdInOutBlockSizePrefix_0 = ZstdInOutBlockSizePrefix_1;
    (&kernelContext_3)->ZstdInOutPerSeqStreamFinalOffset1_0 = ZstdInOutPerSeqStreamFinalOffset1_1;
    (&kernelContext_3)->ZstdInOutPerSeqStreamFinalOffset2_0 = ZstdInOutPerSeqStreamFinalOffset2_1;
    (&kernelContext_3)->ZstdInOutPerSeqStreamFinalOffset3_0 = ZstdInOutPerSeqStreamFinalOffset3_1;
    (&kernelContext_3)->ZstdInCounters_0 = ZstdInCounters_1;
    (&kernelContext_3)->ZstdInCompressedData_0 = ZstdInCompressedData_1;
    (&kernelContext_3)->ZstdInSeqStreamToRef_0 = ZstdInSeqStreamToRef_1;
    (&kernelContext_3)->ZstdInSeqStreamToLLenFseId_0 = ZstdInSeqStreamToLLenFseId_1;
    (&kernelContext_3)->ZstdInSeqStreamToOffsFseId_0 = ZstdInSeqStreamToOffsFseId_1;
    (&kernelContext_3)->ZstdInSeqStreamToMLenFseId_0 = ZstdInSeqStreamToMLenFseId_1;
    (&kernelContext_3)->ZstdInSeqStreamToBlockId_0 = ZstdInSeqStreamToBlockId_1;
    (&kernelContext_3)->ZstdInFseInfos_0 = ZstdInFseInfos_1;
    (&kernelContext_3)->ZstdInPerSeqStreamSeqStart_0 = ZstdInPerSeqStreamSeqStart_1;
    (&kernelContext_3)->ZstdInFseElems_0 = ZstdInFseElems_1;
    (&kernelContext_3)->ZstdConstants_DecompressSequences_Buffer_0 = ZstdConstants_DecompressSequences_Buffer_1;
    threadgroup array<uint, int(3072)> Lds_1;
    (&kernelContext_3)->Lds_0 = &Lds_1;
    uint i_2 = i_1.x;
    uint2 groupId2_1 = groupId2_0.xy;
    (&kernelContext_3)->_S21 = _builtinWaveLaneCount_0;
    (&kernelContext_3)->_S22 = _builtinWaveLaneIndex_0;
    thread uint device* srt_inoutDecompressedSequenceLLen_3 = ZstdInOutDecompressedSequenceLLen_1;
    thread uint device* srt_inoutDecompressedSequenceMLen_3 = ZstdInOutDecompressedSequenceMLen_1;
    thread uint device* srt_inoutDecompressedSequenceOffs_3 = ZstdInOutDecompressedSequenceOffs_1;
    thread uint device* srt_inoutBlockSizePrefix_3 = ZstdInOutBlockSizePrefix_1;
    thread uint device* srt_inoutPerSeqStreamFinalOffset1_3 = ZstdInOutPerSeqStreamFinalOffset1_1;
    thread uint device* srt_inoutPerSeqStreamFinalOffset2_3 = ZstdInOutPerSeqStreamFinalOffset2_1;
    thread uint device* srt_inoutPerSeqStreamFinalOffset3_3 = ZstdInOutPerSeqStreamFinalOffset3_1;
    thread zstdgpu_Counters_0 device* srt_inCounters_3 = ZstdInCounters_1;
    thread uint32_t device* srt_inCompressedData_3 = ZstdInCompressedData_1;
    thread zstdgpu_OffsetAndSize_0 device* srt_inSeqStreamToRef_3 = ZstdInSeqStreamToRef_1;
    thread uint device* srt_inSeqStreamToLLenFseId_3 = ZstdInSeqStreamToLLenFseId_1;
    thread uint device* srt_inSeqStreamToOffsFseId_3 = ZstdInSeqStreamToOffsFseId_1;
    thread uint device* srt_inSeqStreamToMLenFseId_3 = ZstdInSeqStreamToMLenFseId_1;
    thread uint device* srt_inSeqStreamToBlockId_3 = ZstdInSeqStreamToBlockId_1;
    thread zstdgpu_FseInfo_0 device* srt_inFseInfos_3 = ZstdInFseInfos_1;
    thread uint device* srt_inPerSeqStreamSeqStart_3 = ZstdInPerSeqStreamSeqStart_1;
    thread uint device* srt_inFseElems_3 = ZstdInFseElems_1;
    thread zstdgpu_DecompressSequences_SRT_0 srt_3;
    zstdgpu_DecompressSequences_Consts_0 _S55 = ZstdConstants_DecompressSequences_Buffer_1[int(0)];
    (&srt_3)->tgOffset_1 = _S55.tgOffset_2;
    (&srt_3)->workItemCount_0 = ZstdConstants_DecompressSequences_Buffer_1[int(0)].workItemCount_1;
    zstdgpu_ShaderEntry_DecompressSequences_MultiStream_LdsOutCache_0(&srt_3, &srt_inoutDecompressedSequenceLLen_3, &srt_inoutDecompressedSequenceMLen_3, &srt_inoutDecompressedSequenceOffs_3, &srt_inoutBlockSizePrefix_3, &srt_inoutPerSeqStreamFinalOffset1_3, &srt_inoutPerSeqStreamFinalOffset2_3, &srt_inoutPerSeqStreamFinalOffset3_3, &srt_inCounters_3, &srt_inCompressedData_3, &srt_inSeqStreamToRef_3, &srt_inSeqStreamToLLenFseId_3, &srt_inSeqStreamToOffsFseId_3, &srt_inSeqStreamToMLenFseId_3, &srt_inSeqStreamToBlockId_3, &srt_inFseInfos_3, &srt_inPerSeqStreamSeqStart_3, &srt_inFseElems_3, zstdgpu_ConvertTo32BitGroupId_0(groupId2_1, _S55.tgOffset_2), i_2, 128U, 32U, 32U, &kernelContext_3);
    return;
}

