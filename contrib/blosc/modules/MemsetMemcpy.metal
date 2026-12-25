#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
uint zstdgpu_ConvertTo32BitGroupId_0(uint2 groupId_0, uint tgOffset_0)
{
    return tgOffset_0 + (((groupId_0.y) << 15U) + groupId_0.x);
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

struct zstdgpu_MemsetMemcpy_Consts_0
{
    uint tgOffset_1;
    uint workItemCount_0;
    uint flags_0;
};

struct KernelContext_0
{
    uchar device* ZstdInOutUnCompressedFramesData_0;
    zstdgpu_Counters_0 device* ZstdInCounters_0;
    uint device* ZstdInCompressedData_0;
    uint device* ZstdInBlockDestOffs_0;
    uint device* ZstdInBlockSizePrefixTyped_0;
    zstdgpu_OffsetAndSize_0 device* ZstdInBlocksRefsTyped_0;
    uint device* ZstdInGlobalBlockIndexTyped_0;
    zstdgpu_MemsetMemcpy_Consts_0 device* ZstdConstants_MemsetMemcpy_Buffer_0;
};

struct zstdgpu_MemsetMemcpy_SRT_0
{
    uint tgOffset_2;
    uint workItemCount_1;
    uint flags_1;
};

[[kernel]] void MemsetMemcpy(uint3 groupId_1 [[threadgroup_position_in_grid]], uint3 i_0 [[thread_position_in_threadgroup]], uchar device* ZstdInOutUnCompressedFramesData_1 [[buffer(0)]], zstdgpu_Counters_0 device* ZstdInCounters_1 [[buffer(1)]], uint device* ZstdInCompressedData_1 [[buffer(2)]], uint device* ZstdInBlockDestOffs_1 [[buffer(3)]], uint device* ZstdInBlockSizePrefixTyped_1 [[buffer(4)]], zstdgpu_OffsetAndSize_0 device* ZstdInBlocksRefsTyped_1 [[buffer(5)]], uint device* ZstdInGlobalBlockIndexTyped_1 [[buffer(6)]], zstdgpu_MemsetMemcpy_Consts_0 device* ZstdConstants_MemsetMemcpy_Buffer_1 [[buffer(7)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->ZstdInOutUnCompressedFramesData_0 = ZstdInOutUnCompressedFramesData_1;
    (&kernelContext_0)->ZstdInCounters_0 = ZstdInCounters_1;
    (&kernelContext_0)->ZstdInCompressedData_0 = ZstdInCompressedData_1;
    (&kernelContext_0)->ZstdInBlockDestOffs_0 = ZstdInBlockDestOffs_1;
    (&kernelContext_0)->ZstdInBlockSizePrefixTyped_0 = ZstdInBlockSizePrefixTyped_1;
    (&kernelContext_0)->ZstdInBlocksRefsTyped_0 = ZstdInBlocksRefsTyped_1;
    (&kernelContext_0)->ZstdInGlobalBlockIndexTyped_0 = ZstdInGlobalBlockIndexTyped_1;
    (&kernelContext_0)->ZstdConstants_MemsetMemcpy_Buffer_0 = ZstdConstants_MemsetMemcpy_Buffer_1;
    uint i_1 = i_0.x;
    uint2 groupId_2 = groupId_1.xy;
    thread zstdgpu_MemsetMemcpy_SRT_0 srt_0;
    zstdgpu_MemsetMemcpy_Consts_0 _S1 = ZstdConstants_MemsetMemcpy_Buffer_1[int(0)];
    (&srt_0)->tgOffset_2 = _S1.tgOffset_1;
    zstdgpu_MemsetMemcpy_Consts_0 _S2 = ZstdConstants_MemsetMemcpy_Buffer_1[int(0)];
    (&srt_0)->workItemCount_1 = _S2.workItemCount_0;
    (&srt_0)->flags_1 = ZstdConstants_MemsetMemcpy_Buffer_1[int(0)].flags_0;
    uint _S3 = i_1 + zstdgpu_ConvertTo32BitGroupId_0(groupId_2, _S1.tgOffset_1) * 32U;
    if(_S3 >= (_S2.workItemCount_0))
    {
        return;
    }
    uint blockCnt_0;
    if(bool(((&kernelContext_0)->ZstdConstants_MemsetMemcpy_Buffer_0[int(0)].flags_0) & 1U))
    {
        blockCnt_0 = (&kernelContext_0)->ZstdInCounters_0[int(0)].Blocks_RAW_0;
    }
    else
    {
        blockCnt_0 = (&kernelContext_0)->ZstdInCounters_0[int(0)].Blocks_RLE_0;
    }
    uint blockIdx_0 = zstdgpu_BinarySearch_0((&kernelContext_0)->ZstdInBlockSizePrefixTyped_0, 0U, blockCnt_0, _S3);
    zstdgpu_OffsetAndSize_0 blockRef_0 = (&kernelContext_0)->ZstdInBlocksRefsTyped_0[blockIdx_0];
    uint byteIdx_0 = _S3 - (&kernelContext_0)->ZstdInBlockSizePrefixTyped_0[blockIdx_0];
    uint dstBlockOffset_0 = (&kernelContext_0)->ZstdInBlockDestOffs_0[(&kernelContext_0)->ZstdInGlobalBlockIndexTyped_0[blockIdx_0]];
    if(byteIdx_0 >= (blockRef_0.size_0))
    {
        return;
    }
    if(bool(((&kernelContext_0)->ZstdConstants_MemsetMemcpy_Buffer_0[int(0)].flags_0) & 1U))
    {
        uint byteOfs_0 = blockRef_0.offs_0 + byteIdx_0;
        *((&kernelContext_0)->ZstdInOutUnCompressedFramesData_0+(dstBlockOffset_0 + byteIdx_0)) = uchar(((&kernelContext_0)->ZstdInCompressedData_0[byteOfs_0 >> 2U] >> ((byteOfs_0 & 3U) << 3U)) & 255U);
    }
    else
    {
        *((&kernelContext_0)->ZstdInOutUnCompressedFramesData_0+(dstBlockOffset_0 + byteIdx_0)) = uchar(blockRef_0.offs_0);
    }
    return;
}

