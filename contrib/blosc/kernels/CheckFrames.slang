// Checks every frame before decoding, one lane per frame. A rejected frame supplies no blocks, so later decoder
// kernels do not read its compressed data or allocate block storage for it.
#include "check_frame.h"

struct zs_Range { uint32_t offs; uint32_t size; };
struct zs_CheckFrames_Consts { uint32_t frameCount; };

StructuredBuffer<uint32_t> ZsCompressedData;
StructuredBuffer<zs_Range> ZsFramesRefs;
StructuredBuffer<zs_Range> ZsUnCompressedFramesRefs;
RWStructuredBuffer<uint32_t> ZsFrameStatus;
RWStructuredBuffer<uint32_t> ZsFrameInfo;
StructuredBuffer<zs_CheckFrames_Consts> ZsConsts;

[shader("compute")]
[numthreads(kZs_Lanes, 1, 1)]
void CheckFrames(uint3 id : SV_DispatchThreadID, uint lane : SV_GroupIndex)
{
    const uint32_t frame = id.x;
    if (frame < ZsConsts[0].frameCount)
    {
        const zs_Range packed = ZsFramesRefs[frame];
        const uint32_t content = ZsUnCompressedFramesRefs[frame].size;
        uint32_t info;
        ZsFrameStatus[frame] = zs_CheckFrame(ZsCompressedData, packed.offs, packed.offs + packed.size, content, lane, info);
        ZsFrameInfo[frame] = info;
    }
}
