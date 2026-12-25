// Runs once every block size is known, one lane per frame. Rejects a frame when a block holds a reason instead of a
// size or exceeds the size permitted, or when the sizes do not add up to the content size. The blocks of a rejected
// frame count as empty, so later frames keep their output offsets.
#include "status.h"

struct zs_Range { uint32_t offs; uint32_t size; };
struct zs_SettleFrames_Consts { uint32_t frameCount; uint32_t blockCount; };

StructuredBuffer<zs_Range> ZsUnCompressedFramesRefs;
StructuredBuffer<uint32_t> ZsPerFrameBlockCountAll;
StructuredBuffer<uint32_t> ZsFrameInfo;
RWStructuredBuffer<uint32_t> ZsBlockSizePrefix;
RWStructuredBuffer<uint32_t> ZsFrameStatus;
StructuredBuffer<zs_SettleFrames_Consts> ZsConsts;

[shader("compute")]
[numthreads(32, 1, 1)]
void SettleFrames(uint3 id : SV_DispatchThreadID)
{
    const uint32_t frame = id.x;
    const uint32_t frameCount = ZsConsts[0].frameCount;
    if (frame >= frameCount)
        return;

    const uint32_t begin = ZsPerFrameBlockCountAll[frame];
    uint32_t end = ZsConsts[0].blockCount;
    if (frame + 1u < frameCount)
        end = ZsPerFrameBlockCountAll[frame + 1u];
    if (begin >= end)
        return;     // refused by CheckFrames

    const uint32_t content = ZsUnCompressedFramesRefs[frame].size;
    const uint32_t blockMax = ZsFrameInfo[frame] & ~kZs_HasChecksum;
    uint32_t status = kZs_Ok;
    uint32_t total = 0u;
    uint32_t block;
    for (block = begin; block < end; ++block)
    {
        const uint32_t size = ZsBlockSizePrefix[block];
        if (size <= blockMax)
            total = min(total + size, 1u << 29u);
        else if (status == kZs_Ok)
            status = zs_Refused(size) ? size : kZs_Block;
    }
    if (status == kZs_Ok && total != content)
        status = kZs_ContentSize;

    if (status != kZs_Ok)
    {
        ZsFrameStatus[frame] = status;
        for (block = begin; block < end; ++block)
            ZsBlockSizePrefix[block] = 0u;
    }
}
