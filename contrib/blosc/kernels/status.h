// Reasons for refusing a frame. The first codes come from Microsoft and the rest extend them.
//
// Block sizes never use the top bit, so a reason can occupy the same field.

#ifndef ZS_STATUS_H
#define ZS_STATUS_H

static const uint32_t kZs_Ok = 0u;
static const uint32_t kZs_NotZstd = 0xA07A0001u;
static const uint32_t kZs_ReservedBit = 0xA07A0002u;
static const uint32_t kZs_Dictionary = 0xA07A0003u;
static const uint32_t kZs_Window = 0xA07A0004u;
static const uint32_t kZs_TooLarge = 0xA07A0006u;
static const uint32_t kZs_Truncated = 0xA07A0010u;      // the frame ends before or after its parts do
static const uint32_t kZs_ContentSize = 0xA07A0011u;    // not the size the caller expects
static const uint32_t kZs_Block = 0xA07A0012u;          // unknown type or larger than a block may be
static const uint32_t kZs_TooManyBlocks = 0xA07A0013u;
static const uint32_t kZs_Literals = 0xA07A0014u;
static const uint32_t kZs_Tree = 0xA07A0015u;
static const uint32_t kZs_Sequences = 0xA07A0016u;
static const uint32_t kZs_Table = 0xA07A0017u;
static const uint32_t kZs_LiteralStream = 0xA07A0018u;
static const uint32_t kZs_SequenceStream = 0xA07A0019u;
static const uint32_t kZs_Offset = 0xA07A001Au;
static const uint32_t kZs_Checksum = 0xA07A001Bu;

static const uint32_t kZs_BlockMax = 1u << 17u;

// CheckFrames stores this flag alongside each frame's maximum block size.
static const uint32_t kZs_HasChecksum = 0x80000000u;

static inline bool zs_Refused(uint32_t sizeOrStatus) { return (sizeOrStatus >> 31u) != 0u; }

#endif
