#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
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

void zstdgpu_TypedStoreU8_0(uchar device* inoutBuffer_3, uint index_0, uint value_0)
{
    *(inoutBuffer_3+index_0) = uchar(value_0);
    return;
}

struct zstdgpu_DecodeHuffmanWeights_SRT_0
{
    uint tgOffset_1;
    uint workItemCount_0;
    uint compressedBufferSizeInBytes_0;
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

void zstdgpu_ShaderEntry_DecodeHuffmanWeights_0(zstdgpu_DecodeHuffmanWeights_SRT_0 thread* srt_0, uchar device* thread* srt_inoutDecompressedHuffmanWeights_0, uchar device* thread* srt_inoutDecompressedHuffmanWeightCount_0, zstdgpu_Counters_0 device* thread* srt_inCounters_0, uint device* thread* srt_inCompressedData_0, zstdgpu_OffsetAndSize_0 device* thread* srt_inHufRefs_0, uint threadId_0)
{
    if(threadId_0 >= ((*srt_inCounters_0)[int(0)].HUF_WgtStreams_0))
    {
        return;
    }
    uint hufTableIndex_0 = (*srt_inCounters_0)[int(0)].Blocks_CMP_0 - 1U - threadId_0;
    thread zstdgpu_OffsetAndSize_0 _S5 = (*srt_inHufRefs_0)[hufTableIndex_0];
    thread zstdgpu_Forward_BitBuffer_0 bitBuffer_0;
    thread uint device* bitBuffer_buffer_0;
    zstdgpu_Forward_BitBuffer_InitWithSegment_0(&bitBuffer_0, &bitBuffer_buffer_0, *srt_inCompressedData_0, &_S5, srt_0->compressedBufferSizeInBytes_0);
    uint hufTableOffset_0 = hufTableIndex_0 * 256U;
    uint hufTableWeightCount_0 = uint(*(*srt_inoutDecompressedHuffmanWeightCount_0+hufTableIndex_0));
    uint j_0 = 0U;
    for(;;)
    {
        if(j_0 < (hufTableWeightCount_0 >> 1U))
        {
        }
        else
        {
            break;
        }
        uint _S6 = zstdgpu_Forward_BitBuffer_Get_0(&bitBuffer_0, &bitBuffer_buffer_0, 8U);
        uint huffmanWeight1_0 = _S6 & 15U;
        uint _S7 = hufTableOffset_0 + 2U * j_0;
        zstdgpu_TypedStoreU8_0(*srt_inoutDecompressedHuffmanWeights_0, _S7, _S6 >> 4U);
        zstdgpu_TypedStoreU8_0(*srt_inoutDecompressedHuffmanWeights_0, _S7 + 1U, huffmanWeight1_0);
        j_0 = j_0 + 1U;
    }
    if(bool(hufTableWeightCount_0 & 1U))
    {
        uint _S8 = zstdgpu_Forward_BitBuffer_Get_0(&bitBuffer_0, &bitBuffer_buffer_0, 8U);
        zstdgpu_TypedStoreU8_0(*srt_inoutDecompressedHuffmanWeights_0, hufTableOffset_0 + hufTableWeightCount_0 - 1U, _S8 >> 4U);
    }
    return;
}

struct zstdgpu_DecodeHuffmanWeights_Consts_0
{
    uint tgOffset_2;
    uint workItemCount_1;
    uint compressedBufferSizeInBytes_1;
};

struct KernelContext_0
{
    uchar device* ZstdInOutDecompressedHuffmanWeights_0;
    uchar device* ZstdInOutDecompressedHuffmanWeightCount_0;
    zstdgpu_Counters_0 device* ZstdInCounters_0;
    uint device* ZstdInCompressedData_0;
    zstdgpu_OffsetAndSize_0 device* ZstdInHufRefs_0;
    zstdgpu_DecodeHuffmanWeights_Consts_0 device* ZstdConstants_DecodeHuffmanWeights_Buffer_0;
};

[[kernel]] void DecodeHuffmanWeights(uint3 groupId2_0 [[threadgroup_position_in_grid]], uint3 i_0 [[thread_position_in_threadgroup]], uchar device* ZstdInOutDecompressedHuffmanWeights_1 [[buffer(0)]], uchar device* ZstdInOutDecompressedHuffmanWeightCount_1 [[buffer(1)]], zstdgpu_Counters_0 device* ZstdInCounters_1 [[buffer(2)]], uint device* ZstdInCompressedData_1 [[buffer(3)]], zstdgpu_OffsetAndSize_0 device* ZstdInHufRefs_1 [[buffer(4)]], zstdgpu_DecodeHuffmanWeights_Consts_0 device* ZstdConstants_DecodeHuffmanWeights_Buffer_1 [[buffer(5)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->ZstdInOutDecompressedHuffmanWeights_0 = ZstdInOutDecompressedHuffmanWeights_1;
    (&kernelContext_0)->ZstdInOutDecompressedHuffmanWeightCount_0 = ZstdInOutDecompressedHuffmanWeightCount_1;
    (&kernelContext_0)->ZstdInCounters_0 = ZstdInCounters_1;
    (&kernelContext_0)->ZstdInCompressedData_0 = ZstdInCompressedData_1;
    (&kernelContext_0)->ZstdInHufRefs_0 = ZstdInHufRefs_1;
    (&kernelContext_0)->ZstdConstants_DecodeHuffmanWeights_Buffer_0 = ZstdConstants_DecodeHuffmanWeights_Buffer_1;
    uint i_1 = i_0.x;
    uint2 groupId2_1 = groupId2_0.xy;
    thread uchar device* srt_inoutDecompressedHuffmanWeights_1 = ZstdInOutDecompressedHuffmanWeights_1;
    thread uchar device* srt_inoutDecompressedHuffmanWeightCount_1 = ZstdInOutDecompressedHuffmanWeightCount_1;
    thread zstdgpu_Counters_0 device* srt_inCounters_1 = ZstdInCounters_1;
    thread uint device* srt_inCompressedData_1 = ZstdInCompressedData_1;
    thread zstdgpu_OffsetAndSize_0 device* srt_inHufRefs_1 = ZstdInHufRefs_1;
    thread zstdgpu_DecodeHuffmanWeights_SRT_0 srt_1;
    zstdgpu_DecodeHuffmanWeights_Consts_0 _S9 = ZstdConstants_DecodeHuffmanWeights_Buffer_1[int(0)];
    (&srt_1)->tgOffset_1 = _S9.tgOffset_2;
    (&srt_1)->workItemCount_0 = ZstdConstants_DecodeHuffmanWeights_Buffer_1[int(0)].workItemCount_1;
    (&srt_1)->compressedBufferSizeInBytes_0 = ZstdConstants_DecodeHuffmanWeights_Buffer_1[int(0)].compressedBufferSizeInBytes_1;
    zstdgpu_ShaderEntry_DecodeHuffmanWeights_0(&srt_1, &srt_inoutDecompressedHuffmanWeights_1, &srt_inoutDecompressedHuffmanWeightCount_1, &srt_inCounters_1, &srt_inCompressedData_1, &srt_inHufRefs_1, i_1 + zstdgpu_ConvertTo32BitGroupId_0(groupId2_1, _S9.tgOffset_2) * 32U);
    return;
}

