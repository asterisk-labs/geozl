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

struct zstdgpu_OffsetAndSize_0
{
    uint offs_0;
    uint size_0;
};

struct zstdgpu_ComputeDestBlockOffsets_Consts_0
{
    uint tgOffset_1;
    uint workItemCount_0;
    uint frameCount_0;
};

struct KernelContext_0
{
    uint device* ZstdInOutBlockDestOffs_0;
    uint device* ZstdInBlockSizePrefix_0;
    uint device* ZstdInPerFrameBlockCountAll_0;
    zstdgpu_OffsetAndSize_0 device* ZstdInUnCompressedFramesRefs_0;
    zstdgpu_ComputeDestBlockOffsets_Consts_0 device* ZstdConstants_ComputeDestBlockOffsets_Buffer_0;
};

struct zstdgpu_ComputeDestBlockOffsets_SRT_0
{
    uint tgOffset_2;
    uint workItemCount_1;
    uint frameCount_1;
};

[[kernel]] void ComputeDestBlockOffsets(uint3 groupId_1 [[threadgroup_position_in_grid]], uint3 threadId_1 [[thread_position_in_threadgroup]], uint device* ZstdInOutBlockDestOffs_1 [[buffer(0)]], uint device* ZstdInBlockSizePrefix_1 [[buffer(1)]], uint device* ZstdInPerFrameBlockCountAll_1 [[buffer(2)]], zstdgpu_OffsetAndSize_0 device* ZstdInUnCompressedFramesRefs_1 [[buffer(3)]], zstdgpu_ComputeDestBlockOffsets_Consts_0 device* ZstdConstants_ComputeDestBlockOffsets_Buffer_1 [[buffer(4)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->ZstdInOutBlockDestOffs_0 = ZstdInOutBlockDestOffs_1;
    (&kernelContext_0)->ZstdInBlockSizePrefix_0 = ZstdInBlockSizePrefix_1;
    (&kernelContext_0)->ZstdInPerFrameBlockCountAll_0 = ZstdInPerFrameBlockCountAll_1;
    (&kernelContext_0)->ZstdInUnCompressedFramesRefs_0 = ZstdInUnCompressedFramesRefs_1;
    (&kernelContext_0)->ZstdConstants_ComputeDestBlockOffsets_Buffer_0 = ZstdConstants_ComputeDestBlockOffsets_Buffer_1;
    uint threadId_2 = threadId_1.x;
    uint2 groupId_2 = groupId_1.xy;
    thread zstdgpu_ComputeDestBlockOffsets_SRT_0 srt_0;
    zstdgpu_ComputeDestBlockOffsets_Consts_0 _S1 = ZstdConstants_ComputeDestBlockOffsets_Buffer_1[int(0)];
    (&srt_0)->tgOffset_2 = _S1.tgOffset_1;
    zstdgpu_ComputeDestBlockOffsets_Consts_0 _S2 = ZstdConstants_ComputeDestBlockOffsets_Buffer_1[int(0)];
    (&srt_0)->workItemCount_1 = _S2.workItemCount_0;
    (&srt_0)->frameCount_1 = ZstdConstants_ComputeDestBlockOffsets_Buffer_1[int(0)].frameCount_0;
    uint blockIdx_0 = zstdgpu_ConvertTo32BitGroupId_0(groupId_2, _S1.tgOffset_1) * 128U + threadId_2;
    if(blockIdx_0 >= (_S2.workItemCount_0))
    {
        return;
    }
    uint frameIdx_0 = zstdgpu_BinarySearch_0((&kernelContext_0)->ZstdInPerFrameBlockCountAll_0, 0U, (&srt_0)->frameCount_1, blockIdx_0);
    uint firstFrameBlockIdx_0 = (&kernelContext_0)->ZstdInPerFrameBlockCountAll_0[frameIdx_0];
    uint firstFrameBlockOffset_0;
    if(firstFrameBlockIdx_0 > 0U)
    {
        firstFrameBlockOffset_0 = (&kernelContext_0)->ZstdInBlockSizePrefix_0[firstFrameBlockIdx_0 - 1U];
    }
    else
    {
        firstFrameBlockOffset_0 = 0U;
    }
    uint blockOffset_0;
    if(blockIdx_0 > 0U)
    {
        blockOffset_0 = (&kernelContext_0)->ZstdInBlockSizePrefix_0[blockIdx_0 - 1U];
    }
    else
    {
        blockOffset_0 = 0U;
    }
    *((&kernelContext_0)->ZstdInOutBlockDestOffs_0+blockIdx_0) = (&kernelContext_0)->ZstdInUnCompressedFramesRefs_0[frameIdx_0].offs_0 + blockOffset_0 - firstFrameBlockOffset_0;
    return;
}

