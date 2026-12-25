#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
uint zstdgpu_ConvertTo32BitGroupId_0(uint2 groupId_0, uint tgOffset_0)
{
    return tgOffset_0 + (((groupId_0.y) << 15U) + groupId_0.x);
}

struct zstdgpu_Memset_Consts_0
{
    uint tgOffset_1;
    uint workItemCount_0;
    uint value_0;
};

struct KernelContext_0
{
    uint device* ZstdInOutDest_0;
    zstdgpu_Memset_Consts_0 device* ZstdConstants_Memset_Buffer_0;
};

struct zstdgpu_Memset_SRT_0
{
    uint tgOffset_2;
    uint workItemCount_1;
    uint value_1;
};

[[kernel]] void Memset(uint3 groupId_1 [[threadgroup_position_in_grid]], uint3 threadId_0 [[thread_position_in_threadgroup]], uint device* ZstdInOutDest_1 [[buffer(0)]], zstdgpu_Memset_Consts_0 device* ZstdConstants_Memset_Buffer_1 [[buffer(1)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->ZstdInOutDest_0 = ZstdInOutDest_1;
    (&kernelContext_0)->ZstdConstants_Memset_Buffer_0 = ZstdConstants_Memset_Buffer_1;
    uint threadId_1 = threadId_0.x;
    uint2 groupId_2 = groupId_1.xy;
    thread zstdgpu_Memset_SRT_0 srt_0;
    zstdgpu_Memset_Consts_0 _S1 = ZstdConstants_Memset_Buffer_1[int(0)];
    (&srt_0)->tgOffset_2 = _S1.tgOffset_1;
    zstdgpu_Memset_Consts_0 _S2 = ZstdConstants_Memset_Buffer_1[int(0)];
    (&srt_0)->workItemCount_1 = _S2.workItemCount_0;
    (&srt_0)->value_1 = ZstdConstants_Memset_Buffer_1[int(0)].value_0;
    uint i_0 = zstdgpu_ConvertTo32BitGroupId_0(groupId_2, _S1.tgOffset_1) * 64U + threadId_1;
    if(i_0 < (_S2.workItemCount_0))
    {
        *((&kernelContext_0)->ZstdInOutDest_0+i_0) = (&srt_0)->value_1;
    }
    return;
}

