#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
bool zs_Refused_0(uint sizeOrStatus_0)
{
    return (sizeOrStatus_0 >> 31U) != 0U;
}

struct zs_SettleFrames_Consts_0
{
    uint frameCount_0;
    uint blockCount_0;
};

struct zs_Range_0
{
    uint offs_0;
    uint size_0;
};

struct KernelContext_0
{
    zs_SettleFrames_Consts_0 device* ZsConsts_0;
    uint device* ZsPerFrameBlockCountAll_0;
    zs_Range_0 device* ZsUnCompressedFramesRefs_0;
    uint device* ZsFrameInfo_0;
    uint device* ZsBlockSizePrefix_0;
    uint device* ZsFrameStatus_0;
};

[[kernel]] void SettleFrames(uint3 id_0 [[thread_position_in_grid]], zs_SettleFrames_Consts_0 device* ZsConsts_1 [[buffer(5)]], uint device* ZsPerFrameBlockCountAll_1 [[buffer(1)]], zs_Range_0 device* ZsUnCompressedFramesRefs_1 [[buffer(0)]], uint device* ZsFrameInfo_1 [[buffer(2)]], uint device* ZsBlockSizePrefix_1 [[buffer(3)]], uint device* ZsFrameStatus_1 [[buffer(4)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->ZsConsts_0 = ZsConsts_1;
    (&kernelContext_0)->ZsPerFrameBlockCountAll_0 = ZsPerFrameBlockCountAll_1;
    (&kernelContext_0)->ZsUnCompressedFramesRefs_0 = ZsUnCompressedFramesRefs_1;
    (&kernelContext_0)->ZsFrameInfo_0 = ZsFrameInfo_1;
    (&kernelContext_0)->ZsBlockSizePrefix_0 = ZsBlockSizePrefix_1;
    (&kernelContext_0)->ZsFrameStatus_0 = ZsFrameStatus_1;
    uint frame_0 = id_0.x;
    zs_SettleFrames_Consts_0 _S1 = ZsConsts_1[int(0)];
    if(frame_0 >= (_S1.frameCount_0))
    {
        return;
    }
    uint begin_0 = (&kernelContext_0)->ZsPerFrameBlockCountAll_0[frame_0];
    zs_SettleFrames_Consts_0 _S2 = (&kernelContext_0)->ZsConsts_0[int(0)];
    uint _S3 = frame_0 + 1U;
    uint end_0;
    if(_S3 < (_S1.frameCount_0))
    {
        end_0 = (&kernelContext_0)->ZsPerFrameBlockCountAll_0[_S3];
    }
    else
    {
        end_0 = _S2.blockCount_0;
    }
    if(begin_0 >= end_0)
    {
        return;
    }
    zs_Range_0 _S4 = (&kernelContext_0)->ZsUnCompressedFramesRefs_0[frame_0];
    uint _S5 = (&kernelContext_0)->ZsFrameInfo_0[frame_0] & 2147483647U;
    uint total_0 = 0U;
    uint status_0 = 0U;
    uint block_0 = begin_0;
    for(;;)
    {
        if(block_0 < end_0)
        {
        }
        else
        {
            break;
        }
        uint device* _S6 = (&kernelContext_0)->ZsBlockSizePrefix_0+block_0;
        uint size_1 = *_S6;
        if((*_S6) <= _S5)
        {
            total_0 = min(total_0 + size_1, 536870912U);
        }
        else
        {
            uint status_1;
            if(status_0 == 0U)
            {
                if(zs_Refused_0(size_1))
                {
                    status_1 = size_1;
                }
                else
                {
                    status_1 = 2692349970U;
                }
            }
            else
            {
                status_1 = status_0;
            }
            status_0 = status_1;
        }
        block_0 = block_0 + 1U;
    }
    bool _S7;
    if(status_0 == 0U)
    {
        _S7 = total_0 != (_S4.size_0);
    }
    else
    {
        _S7 = false;
    }
    if(_S7)
    {
        status_0 = 2692349969U;
    }
    if(status_0 != 0U)
    {
        *((&kernelContext_0)->ZsFrameStatus_0+frame_0) = status_0;
        block_0 = begin_0;
        for(;;)
        {
            if(block_0 < end_0)
            {
            }
            else
            {
                break;
            }
            *((&kernelContext_0)->ZsBlockSizePrefix_0+block_0) = 0U;
            block_0 = block_0 + 1U;
        }
    }
    return;
}

