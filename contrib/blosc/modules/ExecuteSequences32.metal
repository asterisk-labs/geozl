#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
uint zstdgpu_DecodeLitType_0(uint x_0)
{
    return x_0 & 3221225472U;
}

uint zstdgpu_DecodeLitSize_0(uint x_1)
{
    return x_1 & 1073741823U;
}

uint zstdgpu_IsLitTypeCmp_0(uint x_2)
{
    uint _S1;
    if(x_2 == 3221225472U)
    {
        _S1 = 1U;
    }
    else
    {
        _S1 = 0U;
    }
    return _S1;
}

struct zstdgpu_Sequence_0
{
    uint mlen_0;
    uint llen_0;
    uint offs_0;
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

struct zstdgpu_OffsetAndSize_0
{
    uint offs_1;
    uint size_0;
};

struct zstdgpu_CompressedBlockData_0
{
    zstdgpu_OffsetAndSize_0 literal_0;
    uint litStreamIndex_0;
    uint seqStreamIndex_0;
};

zstdgpu_Sequence_0 zstdgpu_LoadSequence_0(uchar device* thread* srt_inCompressedData_0, uchar device* thread* srt_inDecompressedLiterals_0, uchar device* thread* srt_inoutUnCompressedFramesData_0, zstdgpu_Counters_0 device* thread* srt_inCounters_0, uint device* thread* srt_inPerFrameBlockCountCMP_0, uint device* thread* srt_inBlockSizePrefix_0, uint device* thread* srt_inBlockDestOffs_0, uint device* thread* srt_inDecompressedSequenceLLen_0, uint device* thread* srt_inDecompressedSequenceMLen_0, uint device* thread* srt_inDecompressedSequenceOffs_0, uint device* thread* srt_inGlobalBlockIndexPerCmpBlock_0, uint device* thread* srt_inPerSeqStreamSeqStart_0, zstdgpu_CompressedBlockData_0 device* thread* srt_inCompressedBlocks_0, zstdgpu_OffsetAndSize_0 device* thread* srt_inUnCompressedFramesRefs_0, uint device* thread* srt_inoutFrameStatus_0, uint seqIdx_0)
{
    thread zstdgpu_Sequence_0 seq_0;
    (&seq_0)->mlen_0 = (*srt_inDecompressedSequenceMLen_0)[seqIdx_0];
    (&seq_0)->llen_0 = (*srt_inDecompressedSequenceLLen_0)[seqIdx_0];
    (&seq_0)->offs_0 = (*srt_inDecompressedSequenceOffs_0)[seqIdx_0];
    return seq_0;
}

bool zs_OffsetReaches_0(uint offset_0, uint before_0)
{
    return (offset_0 - 1U) < before_0;
}

void zstdgpu_TypedStoreU8_0(uchar device* inoutBuffer_0, uint index_0, uint value_0)
{
    *(inoutBuffer_0+index_0) = uchar(value_0);
    return;
}

uint zstdgpu_MinU32_0(uint a_0, uint b_0)
{
    return min(a_0, b_0);
}

struct KernelContext_0
{
    uchar device* ZstdInCompressedData_0;
    uchar device* ZstdInDecompressedLiterals_0;
    uchar device* ZstdInOutUnCompressedFramesData_0;
    zstdgpu_Counters_0 device* ZstdInCounters_0;
    uint device* ZstdInPerFrameBlockCountCMP_0;
    uint device* ZstdInBlockSizePrefix_0;
    uint device* ZstdInBlockDestOffs_0;
    uint device* ZstdInDecompressedSequenceLLen_0;
    uint device* ZstdInDecompressedSequenceMLen_0;
    uint device* ZstdInDecompressedSequenceOffs_0;
    uint device* ZstdInGlobalBlockIndexPerCmpBlock_0;
    uint device* ZstdInPerSeqStreamSeqStart_0;
    zstdgpu_CompressedBlockData_0 device* ZstdInCompressedBlocks_0;
    zstdgpu_OffsetAndSize_0 device* ZstdInUnCompressedFramesRefs_0;
    uint device* ZstdInOutFrameStatus_0;
    uint _S2;
    uint _S3;
};

void zstdgpu_MemCpy_DstSrc_0(uchar device* dstData_0, uint thread* dstOfs_0, uchar device* srcData_0, uint thread* srcOfs_0, uint srcCnt_0, uint dstEnd_0, KernelContext_0 thread* kernelContext_0)
{
    uint _S4 = *dstOfs_0 + kernelContext_0->_S3;
    uint _S5 = *srcOfs_0 + kernelContext_0->_S3;
    *dstOfs_0 = *dstOfs_0 + srcCnt_0;
    *srcOfs_0 = *srcOfs_0 + srcCnt_0;
    uint _S6 = zstdgpu_MinU32_0(dstEnd_0, *dstOfs_0);
    uint dstI_0 = _S4;
    uint srcI_0 = _S5;
    for(;;)
    {
        if(dstI_0 < _S6)
        {
        }
        else
        {
            break;
        }
        zstdgpu_TypedStoreU8_0(dstData_0, dstI_0, uint(srcData_0[srcI_0]));
        uint srcI_1 = srcI_0 + kernelContext_0->_S2;
        dstI_0 = dstI_0 + kernelContext_0->_S2;
        srcI_0 = srcI_1;
    }
    return;
}

void zstdgpu_MatchCopy_0(uchar device* dstData_1, uint thread* dstOfs_1, const zstdgpu_Sequence_0 thread* seq_1, uint dstEnd_1, KernelContext_0 thread* kernelContext_1)
{
    uint _S7 = kernelContext_1->_S2;
    uint _S8 = kernelContext_1->_S3;
    uint _S9 = seq_1->offs_0;
    uint _S10 = seq_1->mlen_0;
    uint dstI_1;
    if((seq_1->offs_0) >= (zstdgpu_MinU32_0(kernelContext_1->_S2, seq_1->mlen_0)))
    {
        uint _S11 = *dstOfs_1 + _S8;
        uint _S12 = *dstOfs_1 + _S10;
        *dstOfs_1 = _S12;
        uint _S13 = zstdgpu_MinU32_0(dstEnd_1, _S12);
        dstI_1 = _S11;
        for(;;)
        {
            if(dstI_1 < _S13)
            {
            }
            else
            {
                break;
            }
            zstdgpu_TypedStoreU8_0(dstData_1, dstI_1, uint(*(dstData_1+(dstI_1 - _S9))));
            dstI_1 = dstI_1 + _S7;
        }
    }
    else
    {
        if(_S8 < _S9)
        {
            dstI_1 = uint(*(dstData_1+(*dstOfs_1 + _S8 - _S9)));
        }
        else
        {
            dstI_1 = 0U;
        }
        uint copyLen_0 = zstdgpu_MinU32_0(dstEnd_1 - *dstOfs_1, _S10);
        uint copyId_0 = _S8;
        for(;;)
        {
            if((copyId_0 - _S8) < copyLen_0)
            {
            }
            else
            {
                break;
            }
            uint _S14 = copyId_0 % _S9;
            uint swizzled_0 = (simd_shuffle((dstI_1), ushort((int(_S14)))));
            if(copyId_0 < copyLen_0)
            {
                zstdgpu_TypedStoreU8_0(dstData_1, *dstOfs_1 + copyId_0, swizzled_0);
            }
            copyId_0 = copyId_0 + _S7;
        }
        *dstOfs_1 = *dstOfs_1 + copyLen_0;
    }
    return;
}

void zstdgpu_ExecuteSequence_FusedCopy_0(uchar device* dstData_2, uint thread* dstOfs_2, uchar device* litBuf_0, uint thread* litOfs_0, const zstdgpu_Sequence_0 thread* seq_2, uint dstEnd_2, KernelContext_0 thread* kernelContext_2)
{
    uint _S15 = kernelContext_2->_S3;
    uint _S16 = kernelContext_2->_S2;
    uint _S17 = seq_2->llen_0;
    uint total_0 = seq_2->llen_0 + seq_2->mlen_0;
    uint _S18 = seq_2->offs_0;
    bool _S19;
    if((seq_2->offs_0) >= total_0)
    {
        _S19 = total_0 <= _S16;
    }
    else
    {
        _S19 = false;
    }
    if(_S19)
    {
        _S19 = (*dstOfs_2 + total_0) <= dstEnd_2;
    }
    else
    {
        _S19 = false;
    }
    if(_S19)
    {
        if(_S15 < total_0)
        {
            bool isLit_0 = _S15 < _S17;
            uint value_1;
            if(isLit_0)
            {
                value_1 = *litOfs_0 + _S15;
            }
            else
            {
                value_1 = *litOfs_0;
            }
            uint litVal_0 = uint(litBuf_0[value_1]);
            if(isLit_0)
            {
                value_1 = *dstOfs_2;
            }
            else
            {
                value_1 = *dstOfs_2 + _S15 - _S18;
            }
            uint matchVal_0 = uint(*(dstData_2+value_1));
            if(isLit_0)
            {
                value_1 = litVal_0;
            }
            else
            {
                value_1 = matchVal_0;
            }
            zstdgpu_TypedStoreU8_0(dstData_2, *dstOfs_2 + _S15, value_1);
        }
        *dstOfs_2 = *dstOfs_2 + total_0;
        *litOfs_0 = *litOfs_0 + _S17;
    }
    else
    {
        zstdgpu_MemCpy_DstSrc_0(dstData_2, dstOfs_2, litBuf_0, litOfs_0, _S17, dstEnd_2, kernelContext_2);
        zstdgpu_MatchCopy_0(dstData_2, dstOfs_2, seq_2, dstEnd_2, kernelContext_2);
    }
    return;
}

void zstdgpu_ExecuteSequencePair_FusedCopy_0(uchar device* dstData_3, uint thread* dstOfs_3, uchar device* litBuf_1, uint thread* litOfs_1, const zstdgpu_Sequence_0 thread* seq0_0, const zstdgpu_Sequence_0 thread* seq1_0, uint dstEnd_3, KernelContext_0 thread* kernelContext_3)
{
    uint _S20 = kernelContext_3->_S3;
    uint _S21 = kernelContext_3->_S2;
    uint _S22 = seq0_0->llen_0;
    uint total0_0 = seq0_0->llen_0 + seq0_0->mlen_0;
    uint _S23 = seq1_0->llen_0;
    uint combined_0 = total0_0 + (seq1_0->llen_0 + seq1_0->mlen_0);
    bool _S24;
    if(combined_0 <= (kernelContext_3->_S2))
    {
        _S24 = (seq0_0->offs_0) >= total0_0;
    }
    else
    {
        _S24 = false;
    }
    if(_S24)
    {
        _S24 = (seq1_0->offs_0) >= combined_0;
    }
    else
    {
        _S24 = false;
    }
    if(_S24)
    {
        _S24 = (*dstOfs_3 + combined_0) <= dstEnd_3;
    }
    else
    {
        _S24 = false;
    }
    uint b_1;
    uint local_0;
    uint llenL_0;
    uint litIdx_0;
    uint off_0;
    uint value_2;
    if(_S24)
    {
        if(_S20 < combined_0)
        {
            bool inSeq0_0 = _S20 < total0_0;
            if(inSeq0_0)
            {
                local_0 = _S20;
            }
            else
            {
                local_0 = _S20 - total0_0;
            }
            if(inSeq0_0)
            {
                llenL_0 = _S22;
            }
            else
            {
                llenL_0 = _S23;
            }
            if(inSeq0_0)
            {
                litIdx_0 = *litOfs_1 + _S20;
            }
            else
            {
                litIdx_0 = *litOfs_1 + _S22 + local_0;
            }
            if(inSeq0_0)
            {
                off_0 = seq0_0->offs_0;
            }
            else
            {
                off_0 = seq1_0->offs_0;
            }
            bool isLit_1 = local_0 < llenL_0;
            if(isLit_1)
            {
                b_1 = litIdx_0;
            }
            else
            {
                b_1 = *litOfs_1;
            }
            uint litVal_1 = uint(litBuf_1[b_1]);
            if(isLit_1)
            {
                b_1 = *dstOfs_3;
            }
            else
            {
                b_1 = *dstOfs_3 + _S20 - off_0;
            }
            uint matchVal_1 = uint(*(dstData_3+b_1));
            if(isLit_1)
            {
                value_2 = litVal_1;
            }
            else
            {
                value_2 = matchVal_1;
            }
            zstdgpu_TypedStoreU8_0(dstData_3, *dstOfs_3 + _S20, value_2);
        }
        *dstOfs_3 = *dstOfs_3 + combined_0;
        *litOfs_1 = *litOfs_1 + (_S22 + _S23);
    }
    else
    {
        if(combined_0 <= (_S21 << 1U))
        {
            _S24 = (seq0_0->offs_0) >= total0_0;
        }
        else
        {
            _S24 = false;
        }
        if(_S24)
        {
            _S24 = (seq1_0->offs_0) >= combined_0;
        }
        else
        {
            _S24 = false;
        }
        if(_S24)
        {
            _S24 = (*dstOfs_3 + combined_0) <= dstEnd_3;
        }
        else
        {
            _S24 = false;
        }
        if(_S24)
        {
            b_1 = _S20;
            for(;;)
            {
                if(b_1 < combined_0)
                {
                }
                else
                {
                    break;
                }
                bool inSeq0_1 = b_1 < total0_0;
                if(inSeq0_1)
                {
                    local_0 = b_1;
                }
                else
                {
                    local_0 = b_1 - total0_0;
                }
                if(inSeq0_1)
                {
                    llenL_0 = _S22;
                }
                else
                {
                    llenL_0 = _S23;
                }
                if(inSeq0_1)
                {
                    litIdx_0 = *litOfs_1 + b_1;
                }
                else
                {
                    litIdx_0 = *litOfs_1 + _S22 + local_0;
                }
                if(inSeq0_1)
                {
                    off_0 = seq0_0->offs_0;
                }
                else
                {
                    off_0 = seq1_0->offs_0;
                }
                bool isLit_2 = local_0 < llenL_0;
                uint _S25;
                if(isLit_2)
                {
                    _S25 = litIdx_0;
                }
                else
                {
                    _S25 = *litOfs_1;
                }
                uint litVal_2 = uint(litBuf_1[_S25]);
                uint _S26;
                if(isLit_2)
                {
                    _S26 = *dstOfs_3;
                }
                else
                {
                    _S26 = *dstOfs_3 + b_1 - off_0;
                }
                uint matchVal_2 = uint(*(dstData_3+_S26));
                if(isLit_2)
                {
                    value_2 = litVal_2;
                }
                else
                {
                    value_2 = matchVal_2;
                }
                zstdgpu_TypedStoreU8_0(dstData_3, *dstOfs_3 + b_1, value_2);
                b_1 = b_1 + _S21;
            }
            *dstOfs_3 = *dstOfs_3 + combined_0;
            *litOfs_1 = *litOfs_1 + (_S22 + _S23);
        }
        else
        {
            zstdgpu_ExecuteSequence_FusedCopy_0(dstData_3, dstOfs_3, litBuf_1, litOfs_1, seq0_0, dstEnd_3, kernelContext_3);
            zstdgpu_ExecuteSequence_FusedCopy_0(dstData_3, dstOfs_3, litBuf_1, litOfs_1, seq1_0, dstEnd_3, kernelContext_3);
        }
    }
    return;
}

bool zstdgpu_ExecuteSequences_Lit_0(uchar device* thread* srt_inCompressedData_1, uchar device* thread* srt_inDecompressedLiterals_1, uchar device* thread* srt_inoutUnCompressedFramesData_1, zstdgpu_Counters_0 device* thread* srt_inCounters_1, uint device* thread* srt_inPerFrameBlockCountCMP_1, uint device* thread* srt_inBlockSizePrefix_1, uint device* thread* srt_inBlockDestOffs_1, uint device* thread* srt_inDecompressedSequenceLLen_1, uint device* thread* srt_inDecompressedSequenceMLen_1, uint device* thread* srt_inDecompressedSequenceOffs_1, uint device* thread* srt_inGlobalBlockIndexPerCmpBlock_1, uint device* thread* srt_inPerSeqStreamSeqStart_1, zstdgpu_CompressedBlockData_0 device* thread* srt_inCompressedBlocks_1, zstdgpu_OffsetAndSize_0 device* thread* srt_inUnCompressedFramesRefs_1, uint device* thread* srt_inoutFrameStatus_1, uchar device* litBuf_2, uint litOfs_2, uint litEnd_0, uint dstOfs_4, uint dstEnd_4, uint seqIdx_1, uint seqEnd_0, uint frameBeg_0, KernelContext_0 thread* kernelContext_4)
{
    bool _S27;
    thread uint _S28 = litOfs_2;
    thread uint _S29 = dstOfs_4;
    bool good_0;
    if(seqIdx_1 < seqEnd_0)
    {
        zstdgpu_Sequence_0 _S30 = zstdgpu_LoadSequence_0(srt_inCompressedData_1, srt_inDecompressedLiterals_1, srt_inoutUnCompressedFramesData_1, srt_inCounters_1, srt_inPerFrameBlockCountCMP_1, srt_inBlockSizePrefix_1, srt_inBlockDestOffs_1, srt_inDecompressedSequenceLLen_1, srt_inDecompressedSequenceMLen_1, srt_inDecompressedSequenceOffs_1, srt_inGlobalBlockIndexPerCmpBlock_1, srt_inPerSeqStreamSeqStart_1, srt_inCompressedBlocks_1, srt_inUnCompressedFramesRefs_1, srt_inoutFrameStatus_1, seqIdx_1);
        good_0 = true;
        zstdgpu_Sequence_0 seq_3 = _S30;
        uint _S31 = seqIdx_1;
        for(;;)
        {
            if(good_0)
            {
                _S27 = (_S31 + 1U) < seqEnd_0;
            }
            else
            {
                _S27 = false;
            }
            if(_S27)
            {
            }
            else
            {
                break;
            }
            zstdgpu_Sequence_0 _S32 = zstdgpu_LoadSequence_0(srt_inCompressedData_1, srt_inDecompressedLiterals_1, srt_inoutUnCompressedFramesData_1, srt_inCounters_1, srt_inPerFrameBlockCountCMP_1, srt_inBlockSizePrefix_1, srt_inBlockDestOffs_1, srt_inDecompressedSequenceLLen_1, srt_inDecompressedSequenceMLen_1, srt_inDecompressedSequenceOffs_1, srt_inGlobalBlockIndexPerCmpBlock_1, srt_inPerSeqStreamSeqStart_1, srt_inCompressedBlocks_1, srt_inUnCompressedFramesRefs_1, srt_inoutFrameStatus_1, _S31 + 1U);
            uint prefetchSeqIdx_0 = _S31 + 2U;
            zstdgpu_Sequence_0 seqNext_0;
            if(prefetchSeqIdx_0 < seqEnd_0)
            {
                zstdgpu_Sequence_0 _S33 = zstdgpu_LoadSequence_0(srt_inCompressedData_1, srt_inDecompressedLiterals_1, srt_inoutUnCompressedFramesData_1, srt_inCounters_1, srt_inPerFrameBlockCountCMP_1, srt_inBlockSizePrefix_1, srt_inBlockDestOffs_1, srt_inDecompressedSequenceLLen_1, srt_inDecompressedSequenceMLen_1, srt_inDecompressedSequenceOffs_1, srt_inGlobalBlockIndexPerCmpBlock_1, srt_inPerSeqStreamSeqStart_1, srt_inCompressedBlocks_1, srt_inUnCompressedFramesRefs_1, srt_inoutFrameStatus_1, prefetchSeqIdx_0);
                seqNext_0 = _S33;
            }
            else
            {
                seqNext_0 = _S32;
            }
            uint before_1 = _S29 - frameBeg_0 + seq_3.llen_0;
            if(zs_OffsetReaches_0(seq_3.offs_0, before_1))
            {
                good_0 = zs_OffsetReaches_0(_S32.offs_0, before_1 + seq_3.mlen_0 + _S32.llen_0);
            }
            else
            {
                good_0 = false;
            }
            if(good_0)
            {
                thread zstdgpu_Sequence_0 _S34 = seq_3;
                thread zstdgpu_Sequence_0 _S35 = _S32;
                zstdgpu_ExecuteSequencePair_FusedCopy_0(*srt_inoutUnCompressedFramesData_1, &_S29, litBuf_2, &_S28, &_S34, &_S35, dstEnd_4, kernelContext_4);
            }
            seq_3 = seqNext_0;
            _S31 = prefetchSeqIdx_0;
        }
        if(good_0)
        {
            _S27 = _S31 < seqEnd_0;
        }
        else
        {
            _S27 = false;
        }
        if(_S27)
        {
            bool good_1 = zs_OffsetReaches_0(seq_3.offs_0, _S29 - frameBeg_0 + seq_3.llen_0);
            if(good_1)
            {
                thread zstdgpu_Sequence_0 _S36 = seq_3;
                zstdgpu_ExecuteSequence_FusedCopy_0(*srt_inoutUnCompressedFramesData_1, &_S29, litBuf_2, &_S28, &_S36, dstEnd_4, kernelContext_4);
            }
            good_0 = good_1;
        }
    }
    else
    {
        good_0 = true;
    }
    if(good_0)
    {
        zstdgpu_MemCpy_DstSrc_0(*srt_inoutUnCompressedFramesData_1, &_S29, litBuf_2, &_S28, litEnd_0 - _S28, dstEnd_4, kernelContext_4);
    }
    return good_0;
}

uint zstdgpu_IsLitTypeRaw_0(uint x_3)
{
    uint _S37;
    if(x_3 == 1073741824U)
    {
        _S37 = 1U;
    }
    else
    {
        _S37 = 0U;
    }
    return _S37;
}

uint zstdgpu_IsLitTypeRle_0(uint x_4)
{
    uint _S38;
    if(x_4 == 2147483648U)
    {
        _S38 = 1U;
    }
    else
    {
        _S38 = 0U;
    }
    return _S38;
}

void zstdgpu_MemSet_0(uchar device* dstData_4, uint thread* dstOfs_5, uint srcSym_0, uint srcCnt_1, uint dstEnd_5, KernelContext_0 thread* kernelContext_5)
{
    uint _S39 = *dstOfs_5 + kernelContext_5->_S3;
    uint _S40 = *dstOfs_5 + srcCnt_1;
    *dstOfs_5 = _S40;
    uint _S41 = zstdgpu_MinU32_0(dstEnd_5, _S40);
    uint dstI_2 = _S39;
    for(;;)
    {
        if(dstI_2 < _S41)
        {
        }
        else
        {
            break;
        }
        zstdgpu_TypedStoreU8_0(dstData_4, dstI_2, srcSym_0);
        dstI_2 = dstI_2 + kernelContext_5->_S2;
    }
    return;
}

void zstdgpu_ShaderEntry_ExecuteSequences_0(uchar device* thread* srt_inCompressedData_2, uchar device* thread* srt_inDecompressedLiterals_2, uchar device* thread* srt_inoutUnCompressedFramesData_2, zstdgpu_Counters_0 device* thread* srt_inCounters_2, uint device* thread* srt_inPerFrameBlockCountCMP_2, uint device* thread* srt_inBlockSizePrefix_2, uint device* thread* srt_inBlockDestOffs_2, uint device* thread* srt_inDecompressedSequenceLLen_2, uint device* thread* srt_inDecompressedSequenceMLen_2, uint device* thread* srt_inDecompressedSequenceOffs_2, uint device* thread* srt_inGlobalBlockIndexPerCmpBlock_2, uint device* thread* srt_inPerSeqStreamSeqStart_2, zstdgpu_CompressedBlockData_0 device* thread* srt_inCompressedBlocks_2, zstdgpu_OffsetAndSize_0 device* thread* srt_inUnCompressedFramesRefs_2, uint device* thread* srt_inoutFrameStatus_2, uint groupId_0, KernelContext_0 thread* kernelContext_6)
{
    zstdgpu_Counters_0 _S42 = (*srt_inCounters_2)[int(0)];
    zstdgpu_Counters_0 _S43 = (*srt_inCounters_2)[int(0)];
    bool good_2;
    if(groupId_0 >= (_S43.Frames_0))
    {
        good_2 = true;
    }
    else
    {
        good_2 = (*(*srt_inoutFrameStatus_2+groupId_0)) != 0U;
    }
    if(good_2)
    {
        return;
    }
    zstdgpu_OffsetAndSize_0 _S44 = (*srt_inUnCompressedFramesRefs_2)[groupId_0];
    uint cmpBlockBeg_0 = (*srt_inPerFrameBlockCountCMP_2)[groupId_0];
    uint _S45 = groupId_0 + 1U;
    uint _S46;
    if(_S45 < (_S43.Frames_0))
    {
        _S46 = (*srt_inPerFrameBlockCountCMP_2)[_S45];
    }
    else
    {
        _S46 = (*srt_inCounters_2)[int(0)].Blocks_CMP_0;
    }
    good_2 = true;
    uint cmpBlockIdx_0 = cmpBlockBeg_0;
    for(;;)
    {
        bool _S47;
        if(good_2)
        {
            _S47 = cmpBlockIdx_0 < _S46;
        }
        else
        {
            _S47 = false;
        }
        if(_S47)
        {
        }
        else
        {
            break;
        }
        uint blockIdx_0 = (*srt_inGlobalBlockIndexPerCmpBlock_2)[cmpBlockIdx_0];
        uint blockOfs_0;
        if(blockIdx_0 > 0U)
        {
            blockOfs_0 = (*srt_inBlockSizePrefix_2)[blockIdx_0 - 1U];
        }
        else
        {
            blockOfs_0 = 0U;
        }
        uint blockByteBeg_0 = (*srt_inBlockDestOffs_2)[blockIdx_0];
        uint blockByteEnd_0 = blockByteBeg_0 + ((*srt_inBlockSizePrefix_2)[blockIdx_0] - blockOfs_0);
        zstdgpu_CompressedBlockData_0 _S48 = (*srt_inCompressedBlocks_2)[cmpBlockIdx_0];
        zstdgpu_CompressedBlockData_0 _S49 = (*srt_inCompressedBlocks_2)[cmpBlockIdx_0];
        uint seqOfs_0;
        uint seqEnd_1;
        if((_S49.seqStreamIndex_0) != 4294967295U)
        {
            uint _S50 = (*srt_inPerSeqStreamSeqStart_2)[_S49.seqStreamIndex_0];
            uint _S51 = _S49.seqStreamIndex_0 + 1U;
            if(_S51 == (_S42.Seq_Streams_0))
            {
                seqOfs_0 = (*srt_inCounters_2)[int(0)].Seq_Streams_DecodedItems_0;
            }
            else
            {
                seqOfs_0 = (*srt_inPerSeqStreamSeqStart_2)[_S51];
            }
            uint _S52 = seqOfs_0;
            seqOfs_0 = _S50;
            seqEnd_1 = _S52;
        }
        else
        {
            seqOfs_0 = 0U;
            seqEnd_1 = 0U;
        }
        uint litType_0 = simd_broadcast_first(zstdgpu_DecodeLitType_0(_S48.literal_0.size_0));
        uint litSize_0 = zstdgpu_DecodeLitSize_0(_S48.literal_0.size_0);
        bool good_3;
        if(bool(zstdgpu_IsLitTypeCmp_0(litType_0)))
        {
            bool _S53 = zstdgpu_ExecuteSequences_Lit_0(srt_inCompressedData_2, srt_inDecompressedLiterals_2, srt_inoutUnCompressedFramesData_2, srt_inCounters_2, srt_inPerFrameBlockCountCMP_2, srt_inBlockSizePrefix_2, srt_inBlockDestOffs_2, srt_inDecompressedSequenceLLen_2, srt_inDecompressedSequenceMLen_2, srt_inDecompressedSequenceOffs_2, srt_inGlobalBlockIndexPerCmpBlock_2, srt_inPerSeqStreamSeqStart_2, srt_inCompressedBlocks_2, srt_inUnCompressedFramesRefs_2, srt_inoutFrameStatus_2, *srt_inDecompressedLiterals_2, _S48.literal_0.offs_1, _S48.literal_0.offs_1 + litSize_0, blockByteBeg_0, blockByteEnd_0, seqOfs_0, seqEnd_1, _S44.offs_1, kernelContext_6);
            good_3 = _S53;
        }
        else
        {
            if(bool(zstdgpu_IsLitTypeRaw_0(litType_0)))
            {
                bool _S54 = zstdgpu_ExecuteSequences_Lit_0(srt_inCompressedData_2, srt_inDecompressedLiterals_2, srt_inoutUnCompressedFramesData_2, srt_inCounters_2, srt_inPerFrameBlockCountCMP_2, srt_inBlockSizePrefix_2, srt_inBlockDestOffs_2, srt_inDecompressedSequenceLLen_2, srt_inDecompressedSequenceMLen_2, srt_inDecompressedSequenceOffs_2, srt_inGlobalBlockIndexPerCmpBlock_2, srt_inPerSeqStreamSeqStart_2, srt_inCompressedBlocks_2, srt_inUnCompressedFramesRefs_2, srt_inoutFrameStatus_2, *srt_inCompressedData_2, _S48.literal_0.offs_1, _S48.literal_0.offs_1 + litSize_0, blockByteBeg_0, blockByteEnd_0, seqOfs_0, seqEnd_1, _S44.offs_1, kernelContext_6);
                good_3 = _S54;
            }
            else
            {
                if(bool(zstdgpu_IsLitTypeRle_0(litType_0)))
                {
                    thread uint blockByteCur_0 = blockByteBeg_0;
                    good_3 = good_2;
                    uint seqIdx_2 = seqOfs_0;
                    uint litCur_0 = 0U;
                    for(;;)
                    {
                        bool _S55;
                        if(good_3)
                        {
                            _S55 = seqIdx_2 < seqEnd_1;
                        }
                        else
                        {
                            _S55 = false;
                        }
                        if(_S55)
                        {
                        }
                        else
                        {
                            break;
                        }
                        zstdgpu_Sequence_0 _S56 = zstdgpu_LoadSequence_0(srt_inCompressedData_2, srt_inDecompressedLiterals_2, srt_inoutUnCompressedFramesData_2, srt_inCounters_2, srt_inPerFrameBlockCountCMP_2, srt_inBlockSizePrefix_2, srt_inBlockDestOffs_2, srt_inDecompressedSequenceLLen_2, srt_inDecompressedSequenceMLen_2, srt_inDecompressedSequenceOffs_2, srt_inGlobalBlockIndexPerCmpBlock_2, srt_inPerSeqStreamSeqStart_2, srt_inCompressedBlocks_2, srt_inUnCompressedFramesRefs_2, srt_inoutFrameStatus_2, seqIdx_2);
                        zstdgpu_MemSet_0(*srt_inoutUnCompressedFramesData_2, &blockByteCur_0, _S48.literal_0.offs_1, _S56.llen_0, blockByteEnd_0, kernelContext_6);
                        uint litCur_1 = litCur_0 + _S56.llen_0;
                        bool good_4 = zs_OffsetReaches_0(_S56.offs_0, blockByteCur_0 - _S44.offs_1);
                        if(good_4)
                        {
                            thread zstdgpu_Sequence_0 _S57 = _S56;
                            zstdgpu_MatchCopy_0(*srt_inoutUnCompressedFramesData_2, &blockByteCur_0, &_S57, blockByteEnd_0, kernelContext_6);
                        }
                        uint seqIdx_3 = seqIdx_2 + 1U;
                        good_3 = good_4;
                        seqIdx_2 = seqIdx_3;
                        litCur_0 = litCur_1;
                    }
                    if(good_3)
                    {
                        zstdgpu_MemSet_0(*srt_inoutUnCompressedFramesData_2, &blockByteCur_0, _S48.literal_0.offs_1, litSize_0 - litCur_0, blockByteEnd_0, kernelContext_6);
                    }
                }
                else
                {
                    good_3 = good_2;
                }
            }
        }
        uint cmpBlockIdx_1 = cmpBlockIdx_0 + 1U;
        good_2 = good_3;
        cmpBlockIdx_0 = cmpBlockIdx_1;
    }
    if(!good_2)
    {
        *(*srt_inoutFrameStatus_2+groupId_0) = 2692349978U;
    }
    return;
}

[[kernel]] void ExecuteSequences32(uint3 groupId_1 [[threadgroup_position_in_grid]], uint3 i_0 [[thread_position_in_threadgroup]], uint _builtinWaveLaneCount_0 [[threads_per_simdgroup]], uint _builtinWaveLaneIndex_0 [[thread_index_in_simdgroup]], uchar device* ZstdInCompressedData_1 [[buffer(0)]], uchar device* ZstdInDecompressedLiterals_1 [[buffer(1)]], uchar device* ZstdInOutUnCompressedFramesData_1 [[buffer(2)]], zstdgpu_Counters_0 device* ZstdInCounters_1 [[buffer(3)]], uint device* ZstdInPerFrameBlockCountCMP_1 [[buffer(4)]], uint device* ZstdInBlockSizePrefix_1 [[buffer(5)]], uint device* ZstdInBlockDestOffs_1 [[buffer(6)]], uint device* ZstdInDecompressedSequenceLLen_1 [[buffer(7)]], uint device* ZstdInDecompressedSequenceMLen_1 [[buffer(8)]], uint device* ZstdInDecompressedSequenceOffs_1 [[buffer(9)]], uint device* ZstdInGlobalBlockIndexPerCmpBlock_1 [[buffer(10)]], uint device* ZstdInPerSeqStreamSeqStart_1 [[buffer(11)]], zstdgpu_CompressedBlockData_0 device* ZstdInCompressedBlocks_1 [[buffer(12)]], zstdgpu_OffsetAndSize_0 device* ZstdInUnCompressedFramesRefs_1 [[buffer(13)]], uint device* ZstdInOutFrameStatus_1 [[buffer(14)]])
{
    thread KernelContext_0 kernelContext_7;
    (&kernelContext_7)->ZstdInCompressedData_0 = ZstdInCompressedData_1;
    (&kernelContext_7)->ZstdInDecompressedLiterals_0 = ZstdInDecompressedLiterals_1;
    (&kernelContext_7)->ZstdInOutUnCompressedFramesData_0 = ZstdInOutUnCompressedFramesData_1;
    (&kernelContext_7)->ZstdInCounters_0 = ZstdInCounters_1;
    (&kernelContext_7)->ZstdInPerFrameBlockCountCMP_0 = ZstdInPerFrameBlockCountCMP_1;
    (&kernelContext_7)->ZstdInBlockSizePrefix_0 = ZstdInBlockSizePrefix_1;
    (&kernelContext_7)->ZstdInBlockDestOffs_0 = ZstdInBlockDestOffs_1;
    (&kernelContext_7)->ZstdInDecompressedSequenceLLen_0 = ZstdInDecompressedSequenceLLen_1;
    (&kernelContext_7)->ZstdInDecompressedSequenceMLen_0 = ZstdInDecompressedSequenceMLen_1;
    (&kernelContext_7)->ZstdInDecompressedSequenceOffs_0 = ZstdInDecompressedSequenceOffs_1;
    (&kernelContext_7)->ZstdInGlobalBlockIndexPerCmpBlock_0 = ZstdInGlobalBlockIndexPerCmpBlock_1;
    (&kernelContext_7)->ZstdInPerSeqStreamSeqStart_0 = ZstdInPerSeqStreamSeqStart_1;
    (&kernelContext_7)->ZstdInCompressedBlocks_0 = ZstdInCompressedBlocks_1;
    (&kernelContext_7)->ZstdInUnCompressedFramesRefs_0 = ZstdInUnCompressedFramesRefs_1;
    (&kernelContext_7)->ZstdInOutFrameStatus_0 = ZstdInOutFrameStatus_1;
    uint i_1 = i_0.x;
    uint groupId_2 = groupId_1.x;
    (&kernelContext_7)->_S2 = _builtinWaveLaneCount_0;
    (&kernelContext_7)->_S3 = _builtinWaveLaneIndex_0;
    if(i_1 >= _builtinWaveLaneCount_0)
    {
        return;
    }
    thread uchar device* srt_inCompressedData_3 = (&kernelContext_7)->ZstdInCompressedData_0;
    thread uchar device* srt_inDecompressedLiterals_3 = (&kernelContext_7)->ZstdInDecompressedLiterals_0;
    thread uchar device* srt_inoutUnCompressedFramesData_3 = (&kernelContext_7)->ZstdInOutUnCompressedFramesData_0;
    thread zstdgpu_Counters_0 device* srt_inCounters_3 = (&kernelContext_7)->ZstdInCounters_0;
    thread uint device* srt_inPerFrameBlockCountCMP_3 = (&kernelContext_7)->ZstdInPerFrameBlockCountCMP_0;
    thread uint device* srt_inBlockSizePrefix_3 = (&kernelContext_7)->ZstdInBlockSizePrefix_0;
    thread uint device* srt_inBlockDestOffs_3 = (&kernelContext_7)->ZstdInBlockDestOffs_0;
    thread uint device* srt_inDecompressedSequenceLLen_3 = (&kernelContext_7)->ZstdInDecompressedSequenceLLen_0;
    thread uint device* srt_inDecompressedSequenceMLen_3 = (&kernelContext_7)->ZstdInDecompressedSequenceMLen_0;
    thread uint device* srt_inDecompressedSequenceOffs_3 = (&kernelContext_7)->ZstdInDecompressedSequenceOffs_0;
    thread uint device* srt_inGlobalBlockIndexPerCmpBlock_3 = (&kernelContext_7)->ZstdInGlobalBlockIndexPerCmpBlock_0;
    thread uint device* srt_inPerSeqStreamSeqStart_3 = (&kernelContext_7)->ZstdInPerSeqStreamSeqStart_0;
    thread zstdgpu_CompressedBlockData_0 device* srt_inCompressedBlocks_3 = (&kernelContext_7)->ZstdInCompressedBlocks_0;
    thread zstdgpu_OffsetAndSize_0 device* srt_inUnCompressedFramesRefs_3 = (&kernelContext_7)->ZstdInUnCompressedFramesRefs_0;
    thread uint device* srt_inoutFrameStatus_3 = (&kernelContext_7)->ZstdInOutFrameStatus_0;
    zstdgpu_ShaderEntry_ExecuteSequences_0(&srt_inCompressedData_3, &srt_inDecompressedLiterals_3, &srt_inoutUnCompressedFramesData_3, &srt_inCounters_3, &srt_inPerFrameBlockCountCMP_3, &srt_inBlockSizePrefix_3, &srt_inBlockDestOffs_3, &srt_inDecompressedSequenceLLen_3, &srt_inDecompressedSequenceMLen_3, &srt_inDecompressedSequenceOffs_3, &srt_inGlobalBlockIndexPerCmpBlock_3, &srt_inPerSeqStreamSeqStart_3, &srt_inCompressedBlocks_3, &srt_inUnCompressedFramesRefs_3, &srt_inoutFrameStatus_3, groupId_2, &kernelContext_7);
    return;
}

