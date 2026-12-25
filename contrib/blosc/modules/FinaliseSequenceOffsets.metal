#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
uint zstdgpu_ConvertTo32BitGroupId_0(uint2 groupId_0, uint tgOffset_0)
{
    return tgOffset_0 + (((groupId_0.y) << 15U) + groupId_0.x);
}

uint zstdgpu_DecodeSeqRepeatOffsetEncoded_0(uint x_0)
{
    return x_0 & 536870912U;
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

struct zstdgpu_FinaliseSequenceOffsets_SRT_0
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

void zstdgpu_ShaderEntry_FinaliseSequenceOffsets_0(zstdgpu_FinaliseSequenceOffsets_SRT_0 thread* srt_0, uint device* thread* srt_inoutDecompressedSequenceOffs_0, zstdgpu_Counters_0 device* thread* srt_inCounters_0, uint device* thread* srt_inPerSeqStreamFinalOffset1_0, uint device* thread* srt_inPerSeqStreamFinalOffset2_0, uint device* thread* srt_inPerSeqStreamFinalOffset3_0, uint device* thread* srt_inPerSeqStreamSeqStart_0, uint device* thread* srt_inPerFrameBlockCountAll_0, uint device* thread* srt_inPerFrameSeqStreamMinIdx_0, uint device* thread* srt_inSeqStreamToBlockId_0, uint threadId_1)
{
    zstdgpu_Counters_0 _S2 = (*srt_inCounters_0)[int(0)];
    if(threadId_1 >= ((*srt_inCounters_0)[int(0)].Seq_Streams_DecodedItems_0))
    {
        return;
    }
    uint device* _S3 = *srt_inoutDecompressedSequenceOffs_0+threadId_1;
    uint offset_1 = *_S3;
    uint offset_2;
    if((zstdgpu_DecodeSeqRepeatOffsetEncoded_0(*_S3)) > 0U)
    {
        uint seqStreamIdx_0 = zstdgpu_BinarySearch_0(*srt_inPerSeqStreamSeqStart_0, 0U, (*srt_inCounters_0)[int(0)].Seq_Streams_0, threadId_1);
        uint offset2_0;
        uint offset3_0;
        if((*srt_inPerFrameSeqStreamMinIdx_0)[zstdgpu_BinarySearch_0(*srt_inPerFrameBlockCountAll_0, 0U, _S2.Frames_0, (*srt_inSeqStreamToBlockId_0)[seqStreamIdx_0])] != seqStreamIdx_0)
        {
            uint prevSeqStreamIdx_0 = seqStreamIdx_0 - 1U;
            uint _S4 = (*srt_inPerSeqStreamFinalOffset2_0)[prevSeqStreamIdx_0];
            uint _S5 = (*srt_inPerSeqStreamFinalOffset3_0)[prevSeqStreamIdx_0];
            offset_2 = (*srt_inPerSeqStreamFinalOffset1_0)[prevSeqStreamIdx_0];
            offset2_0 = _S4;
            offset3_0 = _S5;
        }
        else
        {
            offset_2 = 4U;
            offset2_0 = 7U;
            offset3_0 = 11U;
        }
        offset_2 = zstdgpu_DecodeSeqRepeatOffsetAndApplyPreviousOffsets_0(offset_1, offset_2, offset2_0, offset3_0);
    }
    else
    {
        offset_2 = offset_1;
    }
    *(*srt_inoutDecompressedSequenceOffs_0+threadId_1) = offset_2 - 3U;
    return;
}

struct zstdgpu_FinaliseSequenceOffsets_Consts_0
{
    uint tgOffset_2;
    uint workItemCount_1;
};

struct KernelContext_0
{
    uint device* ZstdInOutDecompressedSequenceOffs_0;
    zstdgpu_Counters_0 device* ZstdInCounters_0;
    uint device* ZstdInPerSeqStreamFinalOffset1_0;
    uint device* ZstdInPerSeqStreamFinalOffset2_0;
    uint device* ZstdInPerSeqStreamFinalOffset3_0;
    uint device* ZstdInPerSeqStreamSeqStart_0;
    uint device* ZstdInPerFrameBlockCountAll_0;
    uint device* ZstdInPerFrameSeqStreamMinIdx_0;
    uint device* ZstdInSeqStreamToBlockId_0;
    zstdgpu_FinaliseSequenceOffsets_Consts_0 device* ZstdConstants_FinaliseSequenceOffsets_Buffer_0;
};

[[kernel]] void FinaliseSequenceOffsets(uint3 groupId_1 [[threadgroup_position_in_grid]], uint3 i_0 [[thread_position_in_threadgroup]], uint device* ZstdInOutDecompressedSequenceOffs_1 [[buffer(0)]], zstdgpu_Counters_0 device* ZstdInCounters_1 [[buffer(1)]], uint device* ZstdInPerSeqStreamFinalOffset1_1 [[buffer(2)]], uint device* ZstdInPerSeqStreamFinalOffset2_1 [[buffer(3)]], uint device* ZstdInPerSeqStreamFinalOffset3_1 [[buffer(4)]], uint device* ZstdInPerSeqStreamSeqStart_1 [[buffer(5)]], uint device* ZstdInPerFrameBlockCountAll_1 [[buffer(6)]], uint device* ZstdInPerFrameSeqStreamMinIdx_1 [[buffer(7)]], uint device* ZstdInSeqStreamToBlockId_1 [[buffer(8)]], zstdgpu_FinaliseSequenceOffsets_Consts_0 device* ZstdConstants_FinaliseSequenceOffsets_Buffer_1 [[buffer(9)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->ZstdInOutDecompressedSequenceOffs_0 = ZstdInOutDecompressedSequenceOffs_1;
    (&kernelContext_0)->ZstdInCounters_0 = ZstdInCounters_1;
    (&kernelContext_0)->ZstdInPerSeqStreamFinalOffset1_0 = ZstdInPerSeqStreamFinalOffset1_1;
    (&kernelContext_0)->ZstdInPerSeqStreamFinalOffset2_0 = ZstdInPerSeqStreamFinalOffset2_1;
    (&kernelContext_0)->ZstdInPerSeqStreamFinalOffset3_0 = ZstdInPerSeqStreamFinalOffset3_1;
    (&kernelContext_0)->ZstdInPerSeqStreamSeqStart_0 = ZstdInPerSeqStreamSeqStart_1;
    (&kernelContext_0)->ZstdInPerFrameBlockCountAll_0 = ZstdInPerFrameBlockCountAll_1;
    (&kernelContext_0)->ZstdInPerFrameSeqStreamMinIdx_0 = ZstdInPerFrameSeqStreamMinIdx_1;
    (&kernelContext_0)->ZstdInSeqStreamToBlockId_0 = ZstdInSeqStreamToBlockId_1;
    (&kernelContext_0)->ZstdConstants_FinaliseSequenceOffsets_Buffer_0 = ZstdConstants_FinaliseSequenceOffsets_Buffer_1;
    uint i_1 = i_0.x;
    uint2 groupId_2 = groupId_1.xy;
    thread uint device* srt_inoutDecompressedSequenceOffs_1 = ZstdInOutDecompressedSequenceOffs_1;
    thread zstdgpu_Counters_0 device* srt_inCounters_1 = ZstdInCounters_1;
    thread uint device* srt_inPerSeqStreamFinalOffset1_1 = ZstdInPerSeqStreamFinalOffset1_1;
    thread uint device* srt_inPerSeqStreamFinalOffset2_1 = ZstdInPerSeqStreamFinalOffset2_1;
    thread uint device* srt_inPerSeqStreamFinalOffset3_1 = ZstdInPerSeqStreamFinalOffset3_1;
    thread uint device* srt_inPerSeqStreamSeqStart_1 = ZstdInPerSeqStreamSeqStart_1;
    thread uint device* srt_inPerFrameBlockCountAll_1 = ZstdInPerFrameBlockCountAll_1;
    thread uint device* srt_inPerFrameSeqStreamMinIdx_1 = ZstdInPerFrameSeqStreamMinIdx_1;
    thread uint device* srt_inSeqStreamToBlockId_1 = ZstdInSeqStreamToBlockId_1;
    thread zstdgpu_FinaliseSequenceOffsets_SRT_0 srt_1;
    zstdgpu_FinaliseSequenceOffsets_Consts_0 _S6 = ZstdConstants_FinaliseSequenceOffsets_Buffer_1[int(0)];
    (&srt_1)->tgOffset_1 = _S6.tgOffset_2;
    (&srt_1)->workItemCount_0 = ZstdConstants_FinaliseSequenceOffsets_Buffer_1[int(0)].workItemCount_1;
    zstdgpu_ShaderEntry_FinaliseSequenceOffsets_0(&srt_1, &srt_inoutDecompressedSequenceOffs_1, &srt_inCounters_1, &srt_inPerSeqStreamFinalOffset1_1, &srt_inPerSeqStreamFinalOffset2_1, &srt_inPerSeqStreamFinalOffset3_1, &srt_inPerSeqStreamSeqStart_1, &srt_inPerFrameBlockCountAll_1, &srt_inPerFrameSeqStreamMinIdx_1, &srt_inSeqStreamToBlockId_1, i_1 + zstdgpu_ConvertTo32BitGroupId_0(groupId_2, _S6.tgOffset_2) * 256U);
    return;
}

