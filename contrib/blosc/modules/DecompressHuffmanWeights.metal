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

uint zstdgpu_ConvertTo32BitGroupId_0(uint2 groupId_0, uint tgOffset_0)
{
    return tgOffset_0 + (((groupId_0.y) << 15U) + groupId_0.x);
}

uint zstdgpu_ByteOffsetLoadU32_0(uint32_t device* buffer_0, uint offset_0)
{
    uint _S3 = as_type<uint>(buffer_0[(uint(int(offset_0)))>>2]);
    return _S3;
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

struct zstdgpu_OffsetAndSize_0
{
    uint offs_0;
    uint size_0;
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
    bool _S4 = baseByteOffset_1 == lastByteOffset_1;
    uint lobitcnt_0;
    if(_S4)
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
    outBuffer_0->hadlastrefill_0 = _S4;
    outBuffer_0->overrun_0 = false;
    return;
}

uint zstdgpu_ComputeFseIndexHufW_0(uint indexHufW_0, uint SLANG_anonymous_0_0)
{
    return 256U + indexHufW_0;
}

void zstdgpu_Backward_BitBuffer_V0_Refill_0(zstdgpu_Backward_BitBuffer_V0_0 thread* inoutBuffer_0, uint32_t device* thread* inoutBuffer_buffer_0, uint bitcnt_3)
{
    bool _S5;
    if((inoutBuffer_0->bitcnt_0) < bitcnt_3)
    {
        _S5 = !inoutBuffer_0->hadlastrefill_0;
    }
    else
    {
        _S5 = false;
    }
    if(_S5)
    {
        uint _S6 = inoutBuffer_0->lastByteOffset_0 - 4U;
        inoutBuffer_0->lastByteOffset_0 = _S6;
        uint lobitcnt_1;
        if(_S6 > (inoutBuffer_0->baseByteOffset_0))
        {
            lobitcnt_1 = 0U;
        }
        else
        {
            lobitcnt_1 = inoutBuffer_0->bitcntLast_0;
        }
        uint hibitcnt_0 = 32U - lobitcnt_1;
        inoutBuffer_0->bitbuf_0 = ((inoutBuffer_0->bitbuf_0) << hibitcnt_0) | ulong((zstdgpu_ByteOffsetLoadU32_0(*inoutBuffer_buffer_0, _S6)) >> lobitcnt_1);
        inoutBuffer_0->bitcnt_0 = inoutBuffer_0->bitcnt_0 + hibitcnt_0;
        inoutBuffer_0->hadlastrefill_0 = !(_S6 > (inoutBuffer_0->baseByteOffset_0));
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

uint zstdgpu_Backward_BitBuffer_V0_Get_0(zstdgpu_Backward_BitBuffer_V0_0 thread* inoutBitBuffer_0, uint32_t device* thread* inoutBitBuffer_buffer_0, uint bitcnt_6)
{
    zstdgpu_Backward_BitBuffer_V0_Refill_0(inoutBitBuffer_0, inoutBitBuffer_buffer_0, bitcnt_6);
    thread zstdgpu_Backward_BitBuffer_V0_0 _S7 = *inoutBitBuffer_0;
    uint _S8 = zstdgpu_Backward_BitBuffer_V0_Top_0(&_S7, *inoutBitBuffer_buffer_0, bitcnt_6);
    zstdgpu_Backward_BitBuffer_V0_Pop_0(inoutBitBuffer_0, inoutBitBuffer_buffer_0, bitcnt_6);
    return _S8;
}

uint zstdgpu_ComputeFseDataStartHufW_0(uint indexHufW_1, uint SLANG_anonymous_1_0)
{
    return 256U + indexHufW_1 * 128U;
}

uint zstdgpu_FseElem_Symbol_0(uint packed_0)
{
    return packed_0 & 255U;
}

void zstdgpu_TypedStoreU8_0(uchar device* inoutBuffer_2, uint index_0, uint value_1)
{
    *(inoutBuffer_2+index_0) = uchar(value_1);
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

bool zstdgpu_Backward_BitBuffer_V0_CanRefill_0(const zstdgpu_Backward_BitBuffer_V0_0 thread* inBuffer_1, uint32_t device* inBuffer_buffer_1, uint bitcnt_7)
{
    if((inBuffer_1->bitcnt_0) >= bitcnt_7)
    {
        return true;
    }
    else
    {
        return !inBuffer_1->hadlastrefill_0;
    }
}

struct zstdgpu_DecompressHuffmanWeights_SRT_0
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

void zstdgpu_ShaderEntry_DecompressHuffmanWeights_0(zstdgpu_DecompressHuffmanWeights_SRT_0 thread* srt_0, uchar device* thread* srt_inoutDecompressedHuffmanWeights_0, uchar device* thread* srt_inoutDecompressedHuffmanWeightCount_0, zstdgpu_Counters_0 device* thread* srt_inCounters_0, uint32_t device* thread* srt_inCompressedData_0, zstdgpu_OffsetAndSize_0 device* thread* srt_inHufRefs_0, zstdgpu_FseInfo_0 device* thread* srt_inFseInfos_0, uint device* thread* srt_inFseElems_0, uint threadId_0)
{
    zstdgpu_Counters_0 _S9 = (*srt_inCounters_0)[int(0)];
    if(threadId_0 >= ((*srt_inCounters_0)[int(0)].FseHufW_0))
    {
        return;
    }
    thread zstdgpu_OffsetAndSize_0 _S10 = (*srt_inHufRefs_0)[threadId_0];
    thread zstdgpu_Backward_BitBuffer_V0_0 buffer_2;
    thread uint32_t device* buffer_buffer_0;
    zstdgpu_Backward_BitBuffer_V0_InitWithSegment_0(&buffer_2, &buffer_buffer_0, *srt_inCompressedData_0, &_S10);
    uint initialBitcnt_0 = ((*srt_inFseInfos_0)[zstdgpu_ComputeFseIndexHufW_0(threadId_0, _S9.Blocks_CMP_0)].fseProbCountAndAccuracyLog2_0) >> 8U;
    uint _S11 = zstdgpu_Backward_BitBuffer_V0_Get_0(&buffer_2, &buffer_buffer_0, initialBitcnt_0);
    uint _S12 = zstdgpu_Backward_BitBuffer_V0_Get_0(&buffer_2, &buffer_buffer_0, initialBitcnt_0);
    uint _S13 = zstdgpu_ComputeFseDataStartHufW_0(threadId_0, _S9.Blocks_CMP_0);
    uint hufTableOffset_0 = threadId_0 * 256U;
    uint state0_0 = _S11;
    uint state1_0 = _S12;
    uint hufWeightIndex_0 = hufTableOffset_0;
    for(;;)
    {
        uint _S14 = 0U;
        uint offsetState1_0 = _S13 + state1_0;
        uint fseElem0_0 = (*srt_inFseElems_0)[_S13 + state0_0];
        uint hufWeightIndex_1 = hufWeightIndex_0 + 1U;
        zstdgpu_TypedStoreU8_0(*srt_inoutDecompressedHuffmanWeights_0, hufWeightIndex_0, zstdgpu_FseElem_Symbol_0(fseElem0_0));
        uint bits0_0 = zstdgpu_FseElem_Bitcnt_0(fseElem0_0);
        uint nextstate0_0 = zstdgpu_FseElem_NState_0(fseElem0_0);
        thread zstdgpu_Backward_BitBuffer_V0_0 _S15 = buffer_2;
        bool _S16 = zstdgpu_Backward_BitBuffer_V0_CanRefill_0(&_S15, buffer_buffer_0, bits0_0);
        if(_S16)
        {
            uint _S17 = zstdgpu_Backward_BitBuffer_V0_Get_0(&buffer_2, &buffer_buffer_0, bits0_0);
            _S14 = nextstate0_0 + _S17;
        }
        else
        {
            uint _S18 = hufWeightIndex_1 + 1U;
            zstdgpu_TypedStoreU8_0(*srt_inoutDecompressedHuffmanWeights_0, hufWeightIndex_1, zstdgpu_FseElem_Symbol_0((*srt_inFseElems_0)[offsetState1_0]));
            hufWeightIndex_0 = _S18;
            break;
        }
        uint _S19 = 0U;
        uint offsetState0_0 = _S13 + _S14;
        uint fseElem1_0 = (*srt_inFseElems_0)[offsetState1_0];
        uint hufWeightIndex_2 = hufWeightIndex_1 + 1U;
        zstdgpu_TypedStoreU8_0(*srt_inoutDecompressedHuffmanWeights_0, hufWeightIndex_1, zstdgpu_FseElem_Symbol_0(fseElem1_0));
        uint bits1_0 = zstdgpu_FseElem_Bitcnt_0(fseElem1_0);
        uint nextstate1_0 = zstdgpu_FseElem_NState_0(fseElem1_0);
        thread zstdgpu_Backward_BitBuffer_V0_0 _S20 = buffer_2;
        bool _S21 = zstdgpu_Backward_BitBuffer_V0_CanRefill_0(&_S20, buffer_buffer_0, bits1_0);
        if(_S21)
        {
            uint _S22 = zstdgpu_Backward_BitBuffer_V0_Get_0(&buffer_2, &buffer_buffer_0, bits1_0);
            _S19 = nextstate1_0 + _S22;
        }
        else
        {
            uint _S23 = hufWeightIndex_2 + 1U;
            zstdgpu_TypedStoreU8_0(*srt_inoutDecompressedHuffmanWeights_0, hufWeightIndex_2, zstdgpu_FseElem_Symbol_0((*srt_inFseElems_0)[offsetState0_0]));
            hufWeightIndex_0 = _S23;
            break;
        }
        state0_0 = _S14;
        state1_0 = _S19;
        hufWeightIndex_0 = hufWeightIndex_2;
    }
    zstdgpu_TypedStoreU8_0(*srt_inoutDecompressedHuffmanWeightCount_0, threadId_0, hufWeightIndex_0 - hufTableOffset_0);
    return;
}

struct zstdgpu_DecompressHuffmanWeights_Consts_0
{
    uint tgOffset_2;
    uint workItemCount_1;
};

struct KernelContext_0
{
    uchar device* ZstdInOutDecompressedHuffmanWeights_0;
    uchar device* ZstdInOutDecompressedHuffmanWeightCount_0;
    zstdgpu_Counters_0 device* ZstdInCounters_0;
    uint32_t device* ZstdInCompressedData_0;
    zstdgpu_OffsetAndSize_0 device* ZstdInHufRefs_0;
    zstdgpu_FseInfo_0 device* ZstdInFseInfos_0;
    uint device* ZstdInFseElems_0;
    zstdgpu_DecompressHuffmanWeights_Consts_0 device* ZstdConstants_DecompressHuffmanWeights_Buffer_0;
};

[[kernel]] void DecompressHuffmanWeights(uint3 groupId_1 [[threadgroup_position_in_grid]], uint3 i_0 [[thread_position_in_threadgroup]], uchar device* ZstdInOutDecompressedHuffmanWeights_1 [[buffer(0)]], uchar device* ZstdInOutDecompressedHuffmanWeightCount_1 [[buffer(1)]], zstdgpu_Counters_0 device* ZstdInCounters_1 [[buffer(2)]], uint32_t device* ZstdInCompressedData_1 [[buffer(3)]], zstdgpu_OffsetAndSize_0 device* ZstdInHufRefs_1 [[buffer(4)]], zstdgpu_FseInfo_0 device* ZstdInFseInfos_1 [[buffer(5)]], uint device* ZstdInFseElems_1 [[buffer(6)]], zstdgpu_DecompressHuffmanWeights_Consts_0 device* ZstdConstants_DecompressHuffmanWeights_Buffer_1 [[buffer(7)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->ZstdInOutDecompressedHuffmanWeights_0 = ZstdInOutDecompressedHuffmanWeights_1;
    (&kernelContext_0)->ZstdInOutDecompressedHuffmanWeightCount_0 = ZstdInOutDecompressedHuffmanWeightCount_1;
    (&kernelContext_0)->ZstdInCounters_0 = ZstdInCounters_1;
    (&kernelContext_0)->ZstdInCompressedData_0 = ZstdInCompressedData_1;
    (&kernelContext_0)->ZstdInHufRefs_0 = ZstdInHufRefs_1;
    (&kernelContext_0)->ZstdInFseInfos_0 = ZstdInFseInfos_1;
    (&kernelContext_0)->ZstdInFseElems_0 = ZstdInFseElems_1;
    (&kernelContext_0)->ZstdConstants_DecompressHuffmanWeights_Buffer_0 = ZstdConstants_DecompressHuffmanWeights_Buffer_1;
    uint i_1 = i_0.x;
    uint2 groupId_2 = groupId_1.xy;
    thread uchar device* srt_inoutDecompressedHuffmanWeights_1 = ZstdInOutDecompressedHuffmanWeights_1;
    thread uchar device* srt_inoutDecompressedHuffmanWeightCount_1 = ZstdInOutDecompressedHuffmanWeightCount_1;
    thread zstdgpu_Counters_0 device* srt_inCounters_1 = ZstdInCounters_1;
    thread uint32_t device* srt_inCompressedData_1 = ZstdInCompressedData_1;
    thread zstdgpu_OffsetAndSize_0 device* srt_inHufRefs_1 = ZstdInHufRefs_1;
    thread zstdgpu_FseInfo_0 device* srt_inFseInfos_1 = ZstdInFseInfos_1;
    thread uint device* srt_inFseElems_1 = ZstdInFseElems_1;
    thread zstdgpu_DecompressHuffmanWeights_SRT_0 srt_1;
    zstdgpu_DecompressHuffmanWeights_Consts_0 _S24 = ZstdConstants_DecompressHuffmanWeights_Buffer_1[int(0)];
    (&srt_1)->tgOffset_1 = _S24.tgOffset_2;
    (&srt_1)->workItemCount_0 = ZstdConstants_DecompressHuffmanWeights_Buffer_1[int(0)].workItemCount_1;
    zstdgpu_ShaderEntry_DecompressHuffmanWeights_0(&srt_1, &srt_inoutDecompressedHuffmanWeights_1, &srt_inoutDecompressedHuffmanWeightCount_1, &srt_inCounters_1, &srt_inCompressedData_1, &srt_inHufRefs_1, &srt_inFseInfos_1, &srt_inFseElems_1, i_1 + zstdgpu_ConvertTo32BitGroupId_0(groupId_2, _S24.tgOffset_2) * 32U);
    return;
}

