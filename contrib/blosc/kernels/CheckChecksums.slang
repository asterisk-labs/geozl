// After decoding, compares each frame's content with its stored checksum. The checksum is the low half of XXH64.
// Four lanes compute one frame's hash, so each group handles eight frames.
#include "status.h"

struct zs_Range { uint32_t offs; uint32_t size; };
struct zs_CheckChecksums_Consts { uint32_t frameCount; };

StructuredBuffer<uint32_t> ZsCompressedData;
StructuredBuffer<zs_Range> ZsFramesRefs;
StructuredBuffer<uint32_t> ZsUnCompressedFramesData;
StructuredBuffer<zs_Range> ZsUnCompressedFramesRefs;
StructuredBuffer<uint32_t> ZsFrameInfo;
RWStructuredBuffer<uint32_t> ZsFrameStatus;
StructuredBuffer<zs_CheckChecksums_Consts> ZsConsts;

static const uint64_t kP1 = 0x9E3779B185EBCA87ull;
static const uint64_t kP2 = 0xC2B2AE3D27D4EB4Full;
static const uint64_t kP3 = 0x165667B19E3779F9ull;
static const uint64_t kP4 = 0x85EBCA77C2B2AE63ull;
static const uint64_t kP5 = 0x27D4EB2F165667C5ull;

groupshared uint64_t zs_Sum[32];

static uint64_t zs_Turn(uint64_t x, uint32_t bits) { return (x << bits) | (x >> (64u - bits)); }
static uint64_t zs_Round(uint64_t sum, uint64_t word) { return zs_Turn(sum + word * kP2, 31u) * kP1; }

static uint32_t zs_Content32(uint32_t pos)
{
    const uint32_t shift = (pos & 3u) * 8u;
    const uint32_t low = ZsUnCompressedFramesData[pos >> 2u];
    if (shift == 0u)
        return low;
    return (low >> shift) | (ZsUnCompressedFramesData[(pos >> 2u) + 1u] << (32u - shift));
}

static uint64_t zs_Content64(uint32_t pos)
{
    return uint64_t(zs_Content32(pos)) | (uint64_t(zs_Content32(pos + 4u)) << 32u);
}

[shader("compute")]
[numthreads(32, 1, 1)]
void CheckChecksums(uint3 group : SV_GroupID, uint lane : SV_GroupIndex)
{
    const uint32_t frame = group.x * 8u + (lane >> 2u);
    const uint32_t part = lane & 3u;
    bool busy = false;
    if (frame < ZsConsts[0].frameCount)
        busy = (ZsFrameInfo[frame] & kZs_HasChecksum) != 0u && ZsFrameStatus[frame] == kZs_Ok;

    uint32_t pos = 0u;
    uint32_t end = 0u;
    if (busy)
    {
        pos = ZsUnCompressedFramesRefs[frame].offs;
        end = pos + ZsUnCompressedFramesRefs[frame].size;
    }
    const uint32_t size = end - pos;
    const uint32_t stripes = pos + (size & ~31u);

    uint64_t sum = 0;
    if (part == 0u) sum = kP1 + kP2;
    if (part == 1u) sum = kP2;
    if (part == 3u) sum = uint64_t(0) - kP1;
    for (uint32_t at = pos + part * 8u; at < stripes; at += 32u)
        sum = zs_Round(sum, zs_Content64(at));
    zs_Sum[lane] = sum;
    GroupMemoryBarrierWithGroupSync();

    if (busy && part == 0u)
    {
        uint64_t hash = kP5;
        if (size >= 32u)
        {
            hash = zs_Turn(zs_Sum[lane], 1u) + zs_Turn(zs_Sum[lane + 1u], 7u) + zs_Turn(zs_Sum[lane + 2u], 12u) + zs_Turn(zs_Sum[lane + 3u], 18u);
            for (uint32_t i = 0u; i < 4u; ++i)
                hash = (hash ^ zs_Round(0, zs_Sum[lane + i])) * kP1 + kP4;
        }
        hash += size;

        pos = stripes;
        for (; pos + 8u <= end; pos += 8u)
            hash = zs_Turn(hash ^ zs_Round(0, zs_Content64(pos)), 27u) * kP1 + kP4;
        if (pos + 4u <= end)
        {
            hash = zs_Turn(hash ^ (uint64_t(zs_Content32(pos)) * kP1), 23u) * kP2 + kP3;
            pos += 4u;
        }
        for (; pos < end; ++pos)
        {
            const uint32_t byte = (ZsUnCompressedFramesData[pos >> 2u] >> ((pos & 3u) * 8u)) & 255u;
            hash = zs_Turn(hash ^ (uint64_t(byte) * kP5), 11u) * kP1;
        }
        hash = (hash ^ (hash >> 33u)) * kP2;
        hash = (hash ^ (hash >> 29u)) * kP3;
        hash = hash ^ (hash >> 32u);

        // The checksum is the last four bytes of the frame.
        const uint32_t last = ZsFramesRefs[frame].offs + ZsFramesRefs[frame].size - 4u;
        const uint32_t shift = (last & 3u) * 8u;
        uint32_t stored = ZsCompressedData[last >> 2u] >> shift;
        if (shift != 0u)
            stored |= ZsCompressedData[(last >> 2u) + 1u] << (32u - shift);
        if (uint32_t(hash) != stored)
            ZsFrameStatus[frame] = kZs_Checksum;
    }
}
