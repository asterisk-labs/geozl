#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
uint zstdgpu_ComputeFseIndexLLen_0(uint indexLLen_0, uint cmpBlockCount_0)
{
    return 256U + cmpBlockCount_0 + indexLLen_0;
}

struct zstdgpu_FseInfo_0
{
    uint fseProbCountAndAccuracyLog2_0;
};

zstdgpu_FseInfo_0 zstdgpu_CreateFseInfo_0(uint symbolCount_0, uint accuracyLog2_0)
{
    thread zstdgpu_FseInfo_0 info_0;
    (&info_0)->fseProbCountAndAccuracyLog2_0 = symbolCount_0 | (accuracyLog2_0 << 8U);
    return info_0;
}

uint zstdgpu_ComputeFseIndexOffs_0(uint indexOffs_0, uint cmpBlockCount_1)
{
    return 256U + (2U * cmpBlockCount_1 + 1U) + indexOffs_0;
}

uint zstdgpu_ComputeFseIndexMLen_0(uint indexMLen_0, uint cmpBlockCount_2)
{
    return 256U + (3U * cmpBlockCount_2 + 2U) + indexMLen_0;
}

uint zstdgpu_PackFseElem_0(uint symbol_0, uint bitcnt_0, uint nstate_0)
{
    return ((nstate_0 << 16U) | (bitcnt_0 << 8U)) | symbol_0;
}

struct zstdgpu_InitResources_SRT_0
{
    uint initResourcesStage_0;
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

void zstdgpu_ShaderEntry_InitResources_0(zstdgpu_InitResources_SRT_0 thread* srt_0, short device* thread* srt_inFseProbsDefault_0, short device* thread* srt_inoutFseProbs_0, zstdgpu_FseInfo_0 device* thread* srt_inoutFseInfos_0, uint device* thread* srt_inoutFseElems_0, zstdgpu_Counters_0 device* thread* srt_inoutCounters_0, uint threadId_0)
{
    if((srt_0->initResourcesStage_0) == 0U)
    {
        if(threadId_0 == 0U)
        {
            (*srt_inoutCounters_0+int(0))->FseHufW_0 = 0U;
            (*srt_inoutCounters_0+int(0))->FseLLen_0 = 1U;
            (*srt_inoutCounters_0+int(0))->FseOffs_0 = 1U;
            (*srt_inoutCounters_0+int(0))->FseMLen_0 = 1U;
            (*srt_inoutCounters_0+int(0))->DecompressLiteralsGroups_0 = 0U;
            (*srt_inoutCounters_0+int(0))->HUF_WgtStreams_0 = 0U;
            (*srt_inoutCounters_0+int(0))->Seq_Streams_DecodedItems_0 = 0U;
            (*srt_inoutCounters_0+int(0))->HUF_Streams_DecodedBytes_0 = 0U;
            (*srt_inoutCounters_0+int(0))->Seq_Streams_0 = 0U;
            (*srt_inoutCounters_0+int(0))->HUF_Streams_0 = 0U;
            (*srt_inoutCounters_0+int(0))->HufLit_0 = 0U;
            (*srt_inoutCounters_0+int(0))->RAW_Streams_0 = 0U;
            (*srt_inoutCounters_0+int(0))->RLE_Streams_0 = 0U;
            (*srt_inoutCounters_0+int(0))->Blocks_RAW_0 = 0U;
            (*srt_inoutCounters_0+int(0))->Blocks_RLE_0 = 0U;
            (*srt_inoutCounters_0+int(0))->Blocks_CMP_0 = 0U;
            (*srt_inoutCounters_0+int(0))->BlocksBytes_RAW_0 = 0U;
            (*srt_inoutCounters_0+int(0))->BlocksBytes_RLE_0 = 0U;
            (*srt_inoutCounters_0+int(0))->Frames_0 = 0U;
            (*srt_inoutCounters_0+int(0))->Frames_UncompressedByteSize_0 = 0U;
            (*srt_inoutCounters_0+int(0))->Frames_AcceptedUncompressedByteSize_0 = 0U;
            (*srt_inoutCounters_0+int(0))->Frames_RequestTooLarge_0 = 0U;
        }
        return;
    }
    uint cmpBlockCnt_0 = (*srt_inoutCounters_0+int(0))->Blocks_CMP_0;
    uint i_0 = threadId_0;
    for(;;)
    {
        if((i_0 - threadId_0) < 1U)
        {
        }
        else
        {
            break;
        }
        if(i_0 < 1U)
        {
            *(*srt_inoutFseInfos_0+zstdgpu_ComputeFseIndexLLen_0(0U, cmpBlockCnt_0)) = zstdgpu_CreateFseInfo_0(36U, 6U);
            *(*srt_inoutFseInfos_0+zstdgpu_ComputeFseIndexOffs_0(0U, cmpBlockCnt_0)) = zstdgpu_CreateFseInfo_0(29U, 5U);
            *(*srt_inoutFseInfos_0+zstdgpu_ComputeFseIndexMLen_0(0U, cmpBlockCnt_0)) = zstdgpu_CreateFseInfo_0(53U, 6U);
        }
        i_0 = i_0 + 32U;
    }
    i_0 = threadId_0;
    for(;;)
    {
        if((i_0 - threadId_0) < 256U)
        {
        }
        else
        {
            break;
        }
        if(i_0 < 256U)
        {
            *(*srt_inoutFseElems_0+i_0) = zstdgpu_PackFseElem_0(i_0, 0U, 0U);
            thread zstdgpu_FseInfo_0 rleInfo_0;
            (&rleInfo_0)->fseProbCountAndAccuracyLog2_0 = 0U;
            *(*srt_inoutFseInfos_0+i_0) = rleInfo_0;
        }
        i_0 = i_0 + 32U;
    }
    uint dstStart_0 = cmpBlockCnt_0 * 64U;
    uint dstTableStride_0 = dstStart_0 + 64U;
    i_0 = threadId_0;
    for(;;)
    {
        if((i_0 - threadId_0) < 36U)
        {
        }
        else
        {
            break;
        }
        if(i_0 < 36U)
        {
            *(*srt_inoutFseProbs_0+(dstStart_0 + i_0)) = (*srt_inFseProbsDefault_0)[i_0];
        }
        i_0 = i_0 + 32U;
    }
    uint dstStart_1 = dstStart_0 + dstTableStride_0;
    i_0 = threadId_0;
    for(;;)
    {
        if((i_0 - threadId_0) < 29U)
        {
        }
        else
        {
            break;
        }
        if(i_0 < 29U)
        {
            *(*srt_inoutFseProbs_0+(dstStart_1 + i_0)) = (*srt_inFseProbsDefault_0)[36U + i_0];
        }
        i_0 = i_0 + 32U;
    }
    uint dstStart_2 = dstStart_1 + dstTableStride_0;
    i_0 = threadId_0;
    for(;;)
    {
        if((i_0 - threadId_0) < 53U)
        {
        }
        else
        {
            break;
        }
        if(i_0 < 53U)
        {
            *(*srt_inoutFseProbs_0+(dstStart_2 + i_0)) = (*srt_inFseProbsDefault_0)[65U + i_0];
        }
        i_0 = i_0 + 32U;
    }
    return;
}

struct zstdgpu_InitResources_Consts_0
{
    uint initResourcesStage_1;
};

struct KernelContext_0
{
    short device* ZstdInFseProbsDefault_0;
    short device* ZstdInOutFseProbs_0;
    zstdgpu_FseInfo_0 device* ZstdInOutFseInfos_0;
    uint device* ZstdInOutFseElems_0;
    zstdgpu_Counters_0 device* ZstdInOutCounters_0;
    zstdgpu_InitResources_Consts_0 device* ZstdConstants_InitResources_Buffer_0;
};

[[kernel]] void InitResources(uint3 i_1 [[thread_position_in_grid]], short device* ZstdInFseProbsDefault_1 [[buffer(0)]], short device* ZstdInOutFseProbs_1 [[buffer(1)]], zstdgpu_FseInfo_0 device* ZstdInOutFseInfos_1 [[buffer(2)]], uint device* ZstdInOutFseElems_1 [[buffer(3)]], zstdgpu_Counters_0 device* ZstdInOutCounters_1 [[buffer(4)]], zstdgpu_InitResources_Consts_0 device* ZstdConstants_InitResources_Buffer_1 [[buffer(5)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->ZstdInFseProbsDefault_0 = ZstdInFseProbsDefault_1;
    (&kernelContext_0)->ZstdInOutFseProbs_0 = ZstdInOutFseProbs_1;
    (&kernelContext_0)->ZstdInOutFseInfos_0 = ZstdInOutFseInfos_1;
    (&kernelContext_0)->ZstdInOutFseElems_0 = ZstdInOutFseElems_1;
    (&kernelContext_0)->ZstdInOutCounters_0 = ZstdInOutCounters_1;
    (&kernelContext_0)->ZstdConstants_InitResources_Buffer_0 = ZstdConstants_InitResources_Buffer_1;
    uint i_2 = i_1.x;
    thread short device* srt_inFseProbsDefault_1 = ZstdInFseProbsDefault_1;
    thread short device* srt_inoutFseProbs_1 = ZstdInOutFseProbs_1;
    thread zstdgpu_FseInfo_0 device* srt_inoutFseInfos_1 = ZstdInOutFseInfos_1;
    thread uint device* srt_inoutFseElems_1 = ZstdInOutFseElems_1;
    thread zstdgpu_Counters_0 device* srt_inoutCounters_1 = ZstdInOutCounters_1;
    thread zstdgpu_InitResources_SRT_0 srt_1;
    (&srt_1)->initResourcesStage_0 = ZstdConstants_InitResources_Buffer_1[int(0)].initResourcesStage_1;
    zstdgpu_ShaderEntry_InitResources_0(&srt_1, &srt_inFseProbsDefault_1, &srt_inoutFseProbs_1, &srt_inoutFseInfos_1, &srt_inoutFseElems_1, &srt_inoutCounters_1, i_2);
    return;
}

