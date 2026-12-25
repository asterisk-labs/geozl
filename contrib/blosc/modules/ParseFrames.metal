#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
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
        uint _S1 = bytecnt_0 - skipcnt_0;
        inoutBuffer_1->offset_0 = inoutBuffer_1->offset_0 + (_S1 >> 2U);
        inoutBuffer_1->bitcnt_0 = 0U;
        uint reqbits_0 = (_S1 & 3U) << 3U;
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
    uint _S2 = segment_0->offs_0;
    zstdgpu_Forward_BitBuffer_Init_0(outBuffer_1, outBuffer_buffer_1, buffer_1, segment_0->offs_0 + segment_0->size_0, bytesz_2);
    zstdgpu_Forward_BitBuffer_Skip_0(outBuffer_1, outBuffer_buffer_1, _S2);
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

uint zstdgpu_Forward_BitBuffer_Get_0(zstdgpu_Forward_BitBuffer_0 thread* inoutBitBuffer_0, uint device* thread* inoutBitBuffer_buffer_0, uint bitcnt_4)
{
    zstdgpu_Forward_BitBuffer_Refill_0(inoutBitBuffer_0, inoutBitBuffer_buffer_0, bitcnt_4);
    thread zstdgpu_Forward_BitBuffer_0 _S3 = *inoutBitBuffer_0;
    uint _S4 = zstdgpu_Forward_BitBuffer_Top_0(&_S3, *inoutBitBuffer_buffer_0, bitcnt_4);
    zstdgpu_Forward_BitBuffer_Pop_0(inoutBitBuffer_0, inoutBitBuffer_buffer_0, bitcnt_4);
    return _S4;
}

uint zstdgpu_Forward_BitBuffer_Get_1(zstdgpu_Forward_BitBuffer_0 thread* inoutBitBuffer_1, uint device* thread* inoutBitBuffer_buffer_1, uint bitcnt_5)
{
    zstdgpu_Forward_BitBuffer_Refill_0(inoutBitBuffer_1, inoutBitBuffer_buffer_1, bitcnt_5);
    thread zstdgpu_Forward_BitBuffer_0 _S5 = *inoutBitBuffer_1;
    uint _S6 = zstdgpu_Forward_BitBuffer_Top_0(&_S5, *inoutBitBuffer_buffer_1, bitcnt_5);
    zstdgpu_Forward_BitBuffer_Pop_0(inoutBitBuffer_1, inoutBitBuffer_buffer_1, bitcnt_5);
    return _S6;
}

uint zstdgpu_BitFieldExtractU32_0(uint x_0, uint start_0, uint count_0)
{
    return (x_0 >> start_0) & (~(4294967295U << count_0));
}

void zstdgpu_ParseFrameHeader_0(ulong thread* windowSize_0, ulong thread* uncompSize_0, uint thread* dictionary_0, uint thread* statusFlag_0, zstdgpu_Forward_BitBuffer_0 thread* bits_0, uint device* thread* bits_buffer_0)
{
    *windowSize_0 = 0ULL;
    *uncompSize_0 = 0ULL;
    *dictionary_0 = 0U;
    *statusFlag_0 = 0U;
    uint _S7 = zstdgpu_Forward_BitBuffer_Get_1(bits_0, bits_buffer_0, 8U);
    if(0U != (zstdgpu_BitFieldExtractU32_0(_S7, 3U, 1U)))
    {
        *statusFlag_0 = (*statusFlag_0) | 1U;
    }
    if(0U != (zstdgpu_BitFieldExtractU32_0(_S7, 2U, 1U)))
    {
        *statusFlag_0 = (*statusFlag_0) | 2U;
    }
    uint singleSegmentFlag_0 = zstdgpu_BitFieldExtractU32_0(_S7, 5U, 1U);
    if(0U == singleSegmentFlag_0)
    {
        uint _S8 = zstdgpu_Forward_BitBuffer_Get_1(bits_0, bits_buffer_0, 8U);
        ulong windowBase_0 = 1ULL << (10U + (_S8 >> 3U));
        *windowSize_0 = windowBase_0 + windowBase_0 / 8ULL * ulong(_S8 & 7U);
    }
    uint dictionaryIdFlag_0 = zstdgpu_BitFieldExtractU32_0(_S7, 0U, 2U);
    if(0U != dictionaryIdFlag_0)
    {
        array<uint, int(4)> byteCount_0 = { { 0U, 1U, 2U, 4U } };
        uint _S9 = zstdgpu_Forward_BitBuffer_Get_1(bits_0, bits_buffer_0, byteCount_0[dictionaryIdFlag_0] * 8U);
        *dictionary_0 = _S9;
        *statusFlag_0 = (*statusFlag_0) | 4U;
    }
    uint frameContentSizeFlag_0 = zstdgpu_BitFieldExtractU32_0(_S7, 6U, 2U);
    bool _S10 = 0U != singleSegmentFlag_0;
    bool _S11;
    if(_S10)
    {
        _S11 = true;
    }
    else
    {
        _S11 = 0U != frameContentSizeFlag_0;
    }
    if(_S11)
    {
        array<uint, int(4)> byteCount_1 = { { 1U, 2U, 4U, 8U } };
        uint bitCount_0 = byteCount_1[frameContentSizeFlag_0] * 8U;
        if(bitCount_0 == 64U)
        {
            uint _S12 = zstdgpu_Forward_BitBuffer_Get_1(bits_0, bits_buffer_0, 32U);
            *uncompSize_0 = ulong(_S12);
            uint _S13 = zstdgpu_Forward_BitBuffer_Get_1(bits_0, bits_buffer_0, 32U);
            *uncompSize_0 = (*uncompSize_0) | (ulong(_S13) << 32U);
        }
        else
        {
            uint _S14 = zstdgpu_Forward_BitBuffer_Get_1(bits_0, bits_buffer_0, bitCount_0);
            *uncompSize_0 = ulong(_S14);
        }
        if(16U == bitCount_0)
        {
            *uncompSize_0 = *uncompSize_0 + 256ULL;
        }
    }
    else
    {
        *statusFlag_0 = (*statusFlag_0) | 8U;
    }
    if(_S10)
    {
        *windowSize_0 = *uncompSize_0;
    }
    return;
}

uint zstdgpu_Forward_BitBuffer_GetNoRefill_0(zstdgpu_Forward_BitBuffer_0 thread* inoutBitBuffer_2, uint device* thread* inoutBitBuffer_buffer_2, uint bitcnt_6)
{
    thread zstdgpu_Forward_BitBuffer_0 _S15 = *inoutBitBuffer_2;
    uint _S16 = zstdgpu_Forward_BitBuffer_Top_0(&_S15, *inoutBitBuffer_buffer_2, bitcnt_6);
    zstdgpu_Forward_BitBuffer_Pop_0(inoutBitBuffer_2, inoutBitBuffer_buffer_2, bitcnt_6);
    return _S16;
}

uint zstdgpu_Forward_BitBuffer_GetByteOffset_0(const zstdgpu_Forward_BitBuffer_0 thread* inBuffer_1, uint device* inBuffer_buffer_1)
{
    return ((inBuffer_1->offset_0) << 2U) - ((inBuffer_1->bitcnt_0) >> 3U);
}

struct zstdgpu_FrameInfo_0
{
    ulong windowSize_1;
    ulong uncompSize_1;
    uint dictionary_1;
    uint rawBlockStart_0;
    uint rleBlockStart_0;
    uint cmpBlockStart_0;
    uint rawBlockBytesStart_0;
    uint rleBlockBytesStart_0;
};

uint zstdgpu_ShaderEntry_ParseFrame_0(zstdgpu_FrameInfo_0 thread* outFrameInfo_0, zstdgpu_OffsetAndSize_0 device* outBlocksRAWRefs_0, zstdgpu_OffsetAndSize_0 device* outBlocksRLERefs_0, zstdgpu_OffsetAndSize_0 device* outBlocksCMPRefs_0, uint device* outPerBlockUncompressedSize_0, uint device* outGlobalBlockIndexPerRawBlock_0, uint device* outGlobalBlockIndexPerRleBlock_0, uint device* outGlobalBlockIndexPerCmpBlock_0, uint device* outRawBlockSizes_0, uint device* outRleBlockSizes_0, zstdgpu_Forward_BitBuffer_0 thread* bits_1, uint device* thread* bits_buffer_1, uint outputBlockInfo_0)
{
    thread uint statusFlag_1;
    zstdgpu_ParseFrameHeader_0(&outFrameInfo_0->windowSize_1, &outFrameInfo_0->uncompSize_1, &outFrameInfo_0->dictionary_1, &statusFlag_1, bits_1, bits_buffer_1);
    for(;;)
    {
        zstdgpu_Forward_BitBuffer_Refill_0(bits_1, bits_buffer_1, 24U);
        uint _S17 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(bits_1, bits_buffer_1, 1U);
        uint _S18 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(bits_1, bits_buffer_1, 2U);
        uint _S19 = zstdgpu_Forward_BitBuffer_GetNoRefill_0(bits_1, bits_buffer_1, 21U);
        bool isRaw_0 = 0U == _S18;
        bool isRle_0 = 1U == _S18;
        bool isCmp_0 = 2U == _S18;
        uint blockOffs_0;
        if(isRle_0)
        {
            uint _S20 = zstdgpu_Forward_BitBuffer_Get_0(bits_1, bits_buffer_1, 8U);
            blockOffs_0 = _S20;
        }
        else
        {
            thread zstdgpu_Forward_BitBuffer_0 _S21 = *bits_1;
            uint _S22 = zstdgpu_Forward_BitBuffer_GetByteOffset_0(&_S21, *bits_buffer_1);
            zstdgpu_Forward_BitBuffer_Skip_0(bits_1, bits_buffer_1, _S19);
            blockOffs_0 = _S22;
        }
        uint _S23;
        if(0U != outputBlockInfo_0)
        {
            uint blockIndex_0 = outFrameInfo_0->rawBlockStart_0 + outFrameInfo_0->rleBlockStart_0 + outFrameInfo_0->cmpBlockStart_0;
            if(isRaw_0)
            {
                (outBlocksRAWRefs_0+outFrameInfo_0->rawBlockStart_0)->offs_0 = blockOffs_0;
                (outBlocksRAWRefs_0+outFrameInfo_0->rawBlockStart_0)->size_0 = _S19;
                *(outRawBlockSizes_0+outFrameInfo_0->rawBlockStart_0) = _S19;
                *(outGlobalBlockIndexPerRawBlock_0+outFrameInfo_0->rawBlockStart_0) = blockIndex_0;
            }
            if(isRle_0)
            {
                (outBlocksRLERefs_0+outFrameInfo_0->rleBlockStart_0)->offs_0 = blockOffs_0;
                (outBlocksRLERefs_0+outFrameInfo_0->rleBlockStart_0)->size_0 = _S19;
                *(outRleBlockSizes_0+outFrameInfo_0->rleBlockStart_0) = _S19;
                *(outGlobalBlockIndexPerRleBlock_0+outFrameInfo_0->rleBlockStart_0) = blockIndex_0;
            }
            if(isCmp_0)
            {
                (outBlocksCMPRefs_0+outFrameInfo_0->cmpBlockStart_0)->offs_0 = blockOffs_0;
                (outBlocksCMPRefs_0+outFrameInfo_0->cmpBlockStart_0)->size_0 = _S19;
                *(outGlobalBlockIndexPerCmpBlock_0+outFrameInfo_0->cmpBlockStart_0) = blockIndex_0;
            }
            uint device* _S24 = outPerBlockUncompressedSize_0+blockIndex_0;
            if(isCmp_0)
            {
                _S23 = 0U;
            }
            else
            {
                _S23 = _S19;
            }
            *_S24 = _S23;
        }
        int _S25;
        if(isRaw_0)
        {
            _S25 = int(1);
        }
        else
        {
            _S25 = int(0);
        }
        outFrameInfo_0->rawBlockStart_0 = outFrameInfo_0->rawBlockStart_0 + uint(_S25);
        int _S26;
        if(isRle_0)
        {
            _S26 = int(1);
        }
        else
        {
            _S26 = int(0);
        }
        outFrameInfo_0->rleBlockStart_0 = outFrameInfo_0->rleBlockStart_0 + uint(_S26);
        int _S27;
        if(isCmp_0)
        {
            _S27 = int(1);
        }
        else
        {
            _S27 = int(0);
        }
        outFrameInfo_0->cmpBlockStart_0 = outFrameInfo_0->cmpBlockStart_0 + uint(_S27);
        if(isRaw_0)
        {
            _S23 = _S19;
        }
        else
        {
            _S23 = 0U;
        }
        outFrameInfo_0->rawBlockBytesStart_0 = outFrameInfo_0->rawBlockBytesStart_0 + _S23;
        uint _S28;
        if(isRle_0)
        {
            _S28 = _S19;
        }
        else
        {
            _S28 = 0U;
        }
        outFrameInfo_0->rleBlockBytesStart_0 = outFrameInfo_0->rleBlockBytesStart_0 + _S28;
        if(!(0U == _S17))
        {
            break;
        }
    }
    if(bool(statusFlag_1 & 2U))
    {
        zstdgpu_Forward_BitBuffer_Refill_0(bits_1, bits_buffer_1, 32U);
        zstdgpu_Forward_BitBuffer_Pop_0(bits_1, bits_buffer_1, 32U);
    }
    return 0U;
}

ulong ZS_WaveSum64_0(ulong value_0)
{
    uint low_0 = uint(value_0);
    uint high_0 = uint(value_0 >> 32U);
    uint _S29 = simd_sum(low_0 & 65535U);
    ulong _S30 = ulong(_S29);
    uint _S31 = simd_sum(low_0 >> 16U);
    ulong _S32 = _S30 + (ulong(_S31) << 16U);
    uint _S33 = simd_sum(high_0);
    return _S32 + (ulong(_S33) << 32U);
}

uint4 WaveActiveBallot_0(bool condition_0)
{
    ulong _S34 = (uint64_t(simd_ballot((condition_0))));
    return uint4(uint(_S34 & 4294967295ULL), uint(_S34 >> 32U), 0U, 0U);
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

struct zstdgpu_ParseFrames_Consts_0
{
    uint frameCount_0;
    uint compressedBufferSizeInBytes_0;
    uint countBlocksOnly_0;
};

struct KernelContext_0
{
    uint device* ZstdInCompressedData_0;
    zstdgpu_OffsetAndSize_0 device* ZstdInFramesRefs_0;
    zstdgpu_Counters_0 device* ZstdInOutCounters_0;
    uint device* ZstdInOutPerFrameBlockCountRAW_0;
    uint device* ZstdInOutPerFrameBlockCountRLE_0;
    uint device* ZstdInOutPerFrameBlockCountCMP_0;
    uint device* ZstdInOutPerFrameBlockCountAll_0;
    uint device* ZstdInOutRawBlockSizePrefix_0;
    uint device* ZstdInOutRleBlockSizePrefix_0;
    zstdgpu_OffsetAndSize_0 device* ZstdInOutBlocksRAWRefs_0;
    zstdgpu_OffsetAndSize_0 device* ZstdInOutBlocksRLERefs_0;
    zstdgpu_OffsetAndSize_0 device* ZstdInOutBlocksCMPRefs_0;
    uint device* ZstdInOutBlockSizePrefix_0;
    uint device* ZstdInOutGlobalBlockIndexPerRawBlock_0;
    uint device* ZstdInOutGlobalBlockIndexPerRleBlock_0;
    uint device* ZstdInOutGlobalBlockIndexPerCmpBlock_0;
    uint device* ZstdInOutFrameStatus_0;
    zstdgpu_ParseFrames_Consts_0 device* ZstdConstants_ParseFrames_Buffer_0;
    uint _S35;
};

uint _WaveCountBits_0(uint4 value_1, KernelContext_0 thread* kernelContext_0)
{
    switch((kernelContext_0->_S35 - 1U) / 32U)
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
    uint4 _S36 = WaveActiveBallot_0(value_2);
    uint _S37 = _WaveCountBits_0(_S36, kernelContext_1);
    return _S37;
}

struct zstdgpu_ParseFrames_SRT_0
{
    uint frameCount_1;
    uint compressedBufferSizeInBytes_1;
    uint countBlocksOnly_1;
};

void zstdgpu_ShaderEntry_ParseFrames_0(zstdgpu_ParseFrames_SRT_0 thread* srt_0, uint device* thread* srt_inCompressedData_0, zstdgpu_OffsetAndSize_0 device* thread* srt_inFramesRefs_0, zstdgpu_Counters_0 device* thread* srt_inoutCounters_0, uint device* thread* srt_inoutPerFrameBlockCountRAW_0, uint device* thread* srt_inoutPerFrameBlockCountRLE_0, uint device* thread* srt_inoutPerFrameBlockCountCMP_0, uint device* thread* srt_inoutPerFrameBlockCountAll_0, uint device* thread* srt_inoutRawBlockSizePrefix_0, uint device* thread* srt_inoutRleBlockSizePrefix_0, zstdgpu_OffsetAndSize_0 device* thread* srt_inoutBlocksRAWRefs_0, zstdgpu_OffsetAndSize_0 device* thread* srt_inoutBlocksRLERefs_0, zstdgpu_OffsetAndSize_0 device* thread* srt_inoutBlocksCMPRefs_0, uint device* thread* srt_inoutBlockSizePrefix_0, uint device* thread* srt_inoutGlobalBlockIndexPerRawBlock_0, uint device* thread* srt_inoutGlobalBlockIndexPerRleBlock_0, uint device* thread* srt_inoutGlobalBlockIndexPerCmpBlock_0, uint device* thread* srt_inoutFrameStatus_0, uint threadId_0, KernelContext_0 thread* kernelContext_2)
{
    bool _S38;
    if(threadId_0 < (srt_0->frameCount_1))
    {
        thread zstdgpu_OffsetAndSize_0 _S39 = (*srt_inFramesRefs_0)[threadId_0];
        thread zstdgpu_Forward_BitBuffer_0 bits_2;
        thread uint device* bits_buffer_2;
        zstdgpu_Forward_BitBuffer_InitWithSegment_0(&bits_2, &bits_buffer_2, *srt_inCompressedData_0, &_S39, srt_0->compressedBufferSizeInBytes_1);
        uint _S40 = zstdgpu_Forward_BitBuffer_Get_0(&bits_2, &bits_buffer_2, 32U);
        uint magic_0;
        if((*(*srt_inoutFrameStatus_0+threadId_0)) != 0U)
        {
            magic_0 = 0U;
        }
        else
        {
            magic_0 = _S40;
        }
        for(;;)
        {
            if(magic_0 >= 407710288U)
            {
                _S38 = magic_0 <= 407710303U;
            }
            else
            {
                _S38 = false;
            }
            if(_S38)
            {
            }
            else
            {
                break;
            }
            uint _S41 = zstdgpu_Forward_BitBuffer_Get_0(&bits_2, &bits_buffer_2, 32U);
            zstdgpu_Forward_BitBuffer_Skip_0(&bits_2, &bits_buffer_2, _S41);
            uint _S42 = zstdgpu_Forward_BitBuffer_Get_0(&bits_2, &bits_buffer_2, 32U);
            magic_0 = _S42;
        }
        if(magic_0 == 4247762216U)
        {
            thread zstdgpu_FrameInfo_0 frameInfo_0;
            if((srt_0->countBlocksOnly_1) > 0U)
            {
                (&frameInfo_0)->rawBlockStart_0 = 0U;
                (&frameInfo_0)->rleBlockStart_0 = 0U;
                (&frameInfo_0)->cmpBlockStart_0 = 0U;
                (&frameInfo_0)->rawBlockBytesStart_0 = 0U;
                (&frameInfo_0)->rleBlockBytesStart_0 = 0U;
            }
            else
            {
                (&frameInfo_0)->rawBlockStart_0 = *(*srt_inoutPerFrameBlockCountRAW_0+threadId_0);
                (&frameInfo_0)->rleBlockStart_0 = *(*srt_inoutPerFrameBlockCountRLE_0+threadId_0);
                (&frameInfo_0)->cmpBlockStart_0 = *(*srt_inoutPerFrameBlockCountCMP_0+threadId_0);
            }
            zstdgpu_OffsetAndSize_0 device* _S43 = *srt_inoutBlocksRAWRefs_0;
            zstdgpu_OffsetAndSize_0 device* _S44 = *srt_inoutBlocksRLERefs_0;
            zstdgpu_OffsetAndSize_0 device* _S45 = *srt_inoutBlocksCMPRefs_0;
            uint device* _S46 = *srt_inoutBlockSizePrefix_0;
            uint device* _S47 = *srt_inoutGlobalBlockIndexPerRawBlock_0;
            uint device* _S48 = *srt_inoutGlobalBlockIndexPerRleBlock_0;
            uint device* _S49 = *srt_inoutGlobalBlockIndexPerCmpBlock_0;
            uint device* _S50 = *srt_inoutRawBlockSizePrefix_0;
            uint device* _S51 = *srt_inoutRleBlockSizePrefix_0;
            if((srt_0->countBlocksOnly_1) > 0U)
            {
                magic_0 = 0U;
            }
            else
            {
                magic_0 = 1U;
            }
            uint _S52 = zstdgpu_ShaderEntry_ParseFrame_0(&frameInfo_0, _S43, _S44, _S45, _S46, _S47, _S48, _S49, _S50, _S51, &bits_2, &bits_buffer_2, magic_0);
            if((srt_0->countBlocksOnly_1) > 0U)
            {
                *(*srt_inoutPerFrameBlockCountRAW_0+threadId_0) = (&frameInfo_0)->rawBlockStart_0;
                *(*srt_inoutPerFrameBlockCountRLE_0+threadId_0) = (&frameInfo_0)->rleBlockStart_0;
                *(*srt_inoutPerFrameBlockCountCMP_0+threadId_0) = (&frameInfo_0)->cmpBlockStart_0;
                *(*srt_inoutPerFrameBlockCountAll_0+threadId_0) = (&frameInfo_0)->rawBlockStart_0 + (&frameInfo_0)->rleBlockStart_0 + (&frameInfo_0)->cmpBlockStart_0;
                uint rawBlockCount_0 = simd_sum((&frameInfo_0)->rawBlockStart_0);
                uint rleBlockCount_0 = simd_sum((&frameInfo_0)->rleBlockStart_0);
                uint cmpBlockCount_0 = simd_sum((&frameInfo_0)->cmpBlockStart_0);
                uint rawBlockByteCount_0 = simd_sum((&frameInfo_0)->rawBlockBytesStart_0);
                uint rleBlockByteCount_0 = simd_sum((&frameInfo_0)->rleBlockBytesStart_0);
                ulong _S53 = ZS_WaveSum64_0((&frameInfo_0)->uncompSize_1);
                uint uncompSize_2 = uint(_S53);
                uint _S54 = WaveActiveCountBits_0(true, kernelContext_2);
                ulong acceptedSize_0;
                if(0U == _S52)
                {
                    acceptedSize_0 = (&frameInfo_0)->uncompSize_1;
                }
                else
                {
                    acceptedSize_0 = 0ULL;
                }
                ulong laneClampedSize_0;
                if(acceptedSize_0 < 1073741824ULL)
                {
                    laneClampedSize_0 = acceptedSize_0;
                }
                else
                {
                    laneClampedSize_0 = 1073741824ULL;
                }
                ulong waveClampedSize_0 = ZS_WaveSum64_0(laneClampedSize_0);
                if(waveClampedSize_0 < 1073741824ULL)
                {
                    acceptedSize_0 = waveClampedSize_0;
                }
                else
                {
                    acceptedSize_0 = 1073741824ULL;
                }
                uint acceptedByteCount_0 = uint(acceptedSize_0);
                bool _S55 = simd_is_first();
                if(_S55)
                {
                    uint _S56 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->Blocks_RAW_0)), rawBlockCount_0, memory_order_relaxed);
                    uint _S57 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->Blocks_RLE_0)), rleBlockCount_0, memory_order_relaxed);
                    uint _S58 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->Blocks_CMP_0)), cmpBlockCount_0, memory_order_relaxed);
                    uint _S59 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->BlocksBytes_RAW_0)), rawBlockByteCount_0, memory_order_relaxed);
                    uint _S60 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->BlocksBytes_RLE_0)), rleBlockByteCount_0, memory_order_relaxed);
                    uint _S61 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->Frames_0)), _S54, memory_order_relaxed);
                    uint _S62 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->Frames_UncompressedByteSize_0)), uncompSize_2, memory_order_relaxed);
                    uint prevAcceptedByteCount_0 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->Frames_AcceptedUncompressedByteSize_0)), acceptedByteCount_0, memory_order_relaxed);
                    if((ulong(prevAcceptedByteCount_0) + ulong(acceptedByteCount_0)) > 1073741823ULL)
                    {
                        uint _S63 = atomic_fetch_or_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->Frames_RequestTooLarge_0)), 1U, memory_order_relaxed);
                    }
                }
            }
            else
            {
                if(0U == _S52)
                {
                    _S38 = 0U != ((*srt_inoutCounters_0+int(0))->Frames_RequestTooLarge_0);
                }
                else
                {
                    _S38 = false;
                }
                uint status_0;
                if(_S38)
                {
                    status_0 = 2692349958U;
                }
                else
                {
                    status_0 = _S52;
                }
                *(*srt_inoutFrameStatus_0+threadId_0) = status_0;
            }
        }
        else
        {
            if((srt_0->countBlocksOnly_1) > 0U)
            {
                *(*srt_inoutPerFrameBlockCountRAW_0+threadId_0) = 0U;
                *(*srt_inoutPerFrameBlockCountRLE_0+threadId_0) = 0U;
                *(*srt_inoutPerFrameBlockCountCMP_0+threadId_0) = 0U;
                *(*srt_inoutPerFrameBlockCountAll_0+threadId_0) = 0U;
                uint _S64 = atomic_fetch_add_explicit(((atomic_uint device*)(&(*srt_inoutCounters_0+int(0))->Frames_0)), 1U, memory_order_relaxed);
            }
        }
    }
    return;
}

[[kernel]] void ParseFrames(uint3 i_0 [[thread_position_in_grid]], uint _builtinWaveLaneCount_0 [[threads_per_simdgroup]], uint device* ZstdInCompressedData_1 [[buffer(0)]], zstdgpu_OffsetAndSize_0 device* ZstdInFramesRefs_1 [[buffer(1)]], zstdgpu_Counters_0 device* ZstdInOutCounters_1 [[buffer(2)]], uint device* ZstdInOutPerFrameBlockCountRAW_1 [[buffer(3)]], uint device* ZstdInOutPerFrameBlockCountRLE_1 [[buffer(4)]], uint device* ZstdInOutPerFrameBlockCountCMP_1 [[buffer(5)]], uint device* ZstdInOutPerFrameBlockCountAll_1 [[buffer(6)]], uint device* ZstdInOutRawBlockSizePrefix_1 [[buffer(7)]], uint device* ZstdInOutRleBlockSizePrefix_1 [[buffer(8)]], zstdgpu_OffsetAndSize_0 device* ZstdInOutBlocksRAWRefs_1 [[buffer(9)]], zstdgpu_OffsetAndSize_0 device* ZstdInOutBlocksRLERefs_1 [[buffer(10)]], zstdgpu_OffsetAndSize_0 device* ZstdInOutBlocksCMPRefs_1 [[buffer(11)]], uint device* ZstdInOutBlockSizePrefix_1 [[buffer(12)]], uint device* ZstdInOutGlobalBlockIndexPerRawBlock_1 [[buffer(13)]], uint device* ZstdInOutGlobalBlockIndexPerRleBlock_1 [[buffer(14)]], uint device* ZstdInOutGlobalBlockIndexPerCmpBlock_1 [[buffer(15)]], uint device* ZstdInOutFrameStatus_1 [[buffer(16)]], zstdgpu_ParseFrames_Consts_0 device* ZstdConstants_ParseFrames_Buffer_1 [[buffer(17)]])
{
    thread KernelContext_0 kernelContext_3;
    (&kernelContext_3)->ZstdInCompressedData_0 = ZstdInCompressedData_1;
    (&kernelContext_3)->ZstdInFramesRefs_0 = ZstdInFramesRefs_1;
    (&kernelContext_3)->ZstdInOutCounters_0 = ZstdInOutCounters_1;
    (&kernelContext_3)->ZstdInOutPerFrameBlockCountRAW_0 = ZstdInOutPerFrameBlockCountRAW_1;
    (&kernelContext_3)->ZstdInOutPerFrameBlockCountRLE_0 = ZstdInOutPerFrameBlockCountRLE_1;
    (&kernelContext_3)->ZstdInOutPerFrameBlockCountCMP_0 = ZstdInOutPerFrameBlockCountCMP_1;
    (&kernelContext_3)->ZstdInOutPerFrameBlockCountAll_0 = ZstdInOutPerFrameBlockCountAll_1;
    (&kernelContext_3)->ZstdInOutRawBlockSizePrefix_0 = ZstdInOutRawBlockSizePrefix_1;
    (&kernelContext_3)->ZstdInOutRleBlockSizePrefix_0 = ZstdInOutRleBlockSizePrefix_1;
    (&kernelContext_3)->ZstdInOutBlocksRAWRefs_0 = ZstdInOutBlocksRAWRefs_1;
    (&kernelContext_3)->ZstdInOutBlocksRLERefs_0 = ZstdInOutBlocksRLERefs_1;
    (&kernelContext_3)->ZstdInOutBlocksCMPRefs_0 = ZstdInOutBlocksCMPRefs_1;
    (&kernelContext_3)->ZstdInOutBlockSizePrefix_0 = ZstdInOutBlockSizePrefix_1;
    (&kernelContext_3)->ZstdInOutGlobalBlockIndexPerRawBlock_0 = ZstdInOutGlobalBlockIndexPerRawBlock_1;
    (&kernelContext_3)->ZstdInOutGlobalBlockIndexPerRleBlock_0 = ZstdInOutGlobalBlockIndexPerRleBlock_1;
    (&kernelContext_3)->ZstdInOutGlobalBlockIndexPerCmpBlock_0 = ZstdInOutGlobalBlockIndexPerCmpBlock_1;
    (&kernelContext_3)->ZstdInOutFrameStatus_0 = ZstdInOutFrameStatus_1;
    (&kernelContext_3)->ZstdConstants_ParseFrames_Buffer_0 = ZstdConstants_ParseFrames_Buffer_1;
    uint i_1 = i_0.x;
    (&kernelContext_3)->_S35 = _builtinWaveLaneCount_0;
    thread uint device* srt_inCompressedData_1 = ZstdInCompressedData_1;
    thread zstdgpu_OffsetAndSize_0 device* srt_inFramesRefs_1 = ZstdInFramesRefs_1;
    thread zstdgpu_Counters_0 device* srt_inoutCounters_1 = ZstdInOutCounters_1;
    thread uint device* srt_inoutPerFrameBlockCountRAW_1 = ZstdInOutPerFrameBlockCountRAW_1;
    thread uint device* srt_inoutPerFrameBlockCountRLE_1 = ZstdInOutPerFrameBlockCountRLE_1;
    thread uint device* srt_inoutPerFrameBlockCountCMP_1 = ZstdInOutPerFrameBlockCountCMP_1;
    thread uint device* srt_inoutPerFrameBlockCountAll_1 = ZstdInOutPerFrameBlockCountAll_1;
    thread uint device* srt_inoutRawBlockSizePrefix_1 = ZstdInOutRawBlockSizePrefix_1;
    thread uint device* srt_inoutRleBlockSizePrefix_1 = ZstdInOutRleBlockSizePrefix_1;
    thread zstdgpu_OffsetAndSize_0 device* srt_inoutBlocksRAWRefs_1 = ZstdInOutBlocksRAWRefs_1;
    thread zstdgpu_OffsetAndSize_0 device* srt_inoutBlocksRLERefs_1 = ZstdInOutBlocksRLERefs_1;
    thread zstdgpu_OffsetAndSize_0 device* srt_inoutBlocksCMPRefs_1 = ZstdInOutBlocksCMPRefs_1;
    thread uint device* srt_inoutBlockSizePrefix_1 = ZstdInOutBlockSizePrefix_1;
    thread uint device* srt_inoutGlobalBlockIndexPerRawBlock_1 = ZstdInOutGlobalBlockIndexPerRawBlock_1;
    thread uint device* srt_inoutGlobalBlockIndexPerRleBlock_1 = ZstdInOutGlobalBlockIndexPerRleBlock_1;
    thread uint device* srt_inoutGlobalBlockIndexPerCmpBlock_1 = ZstdInOutGlobalBlockIndexPerCmpBlock_1;
    thread uint device* srt_inoutFrameStatus_1 = ZstdInOutFrameStatus_1;
    thread zstdgpu_ParseFrames_SRT_0 srt_1;
    (&srt_1)->frameCount_1 = ZstdConstants_ParseFrames_Buffer_1[int(0)].frameCount_0;
    (&srt_1)->compressedBufferSizeInBytes_1 = ZstdConstants_ParseFrames_Buffer_1[int(0)].compressedBufferSizeInBytes_0;
    (&srt_1)->countBlocksOnly_1 = ZstdConstants_ParseFrames_Buffer_1[int(0)].countBlocksOnly_0;
    zstdgpu_ShaderEntry_ParseFrames_0(&srt_1, &srt_inCompressedData_1, &srt_inFramesRefs_1, &srt_inoutCounters_1, &srt_inoutPerFrameBlockCountRAW_1, &srt_inoutPerFrameBlockCountRLE_1, &srt_inoutPerFrameBlockCountCMP_1, &srt_inoutPerFrameBlockCountAll_1, &srt_inoutRawBlockSizePrefix_1, &srt_inoutRleBlockSizePrefix_1, &srt_inoutBlocksRAWRefs_1, &srt_inoutBlocksRLERefs_1, &srt_inoutBlocksCMPRefs_1, &srt_inoutBlockSizePrefix_1, &srt_inoutGlobalBlockIndexPerRawBlock_1, &srt_inoutGlobalBlockIndexPerRleBlock_1, &srt_inoutGlobalBlockIndexPerCmpBlock_1, &srt_inoutFrameStatus_1, i_1, &kernelContext_3);
    return;
}

