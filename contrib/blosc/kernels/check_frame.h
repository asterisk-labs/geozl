// Validates a Zstd frame before the decoder reads it.
//
// zs_CheckFrame checks the frame header, blocks, Huffman trees and FSE tables. Reads may reach the 8 padding bytes
// after all compressed data. Accepted frames have bounded blocks, valid tables and output sizes. Literal and sequence
// streams, including offsets, are checked when decoded.
//
// The checks follow RFC 8878. Syntax shared by HLSL and C++ lets the GPU kernel and CPU test run the same code.

#ifndef ZS_CHECK_H
#define ZS_CHECK_H

#ifdef __cplusplus
#   include <stdint.h>
#   define ZS_DATA const uint32_t *
#   define ZS_INOUT(T) T &
#   define ZS_SHARED static thread_local
#else
#   define ZS_DATA StructuredBuffer<uint32_t>
#   define ZS_INOUT(T) inout T
#   define ZS_SHARED groupshared
#endif

#include "status.h"

static const uint32_t kZs_ContentMax = (1u << 28u) - 1u;    // an offset code of 28 cannot reach further back
static const uint32_t kZs_TreeLogMax = 11u;
static const uint32_t kZs_WeightSymbols = 63u;              // the decoder keeps 64 probabilities per table
static const uint32_t kZs_Lanes = 32u;

// Each compressed block needs about 6 KB of tables, regardless of payload size. Limit tiny blocks so table memory
// stays proportional to output size.
static uint32_t zs_BlockLimit(uint32_t content) { return 16u + (content >> 9u); }

static const uint32_t kZs_SeenTree = 1u;
static const uint32_t kZs_SeenSequences = 2u;

// The FSE table of the weights, one per lane. A cell holds the symbol, the bits to read and the state they add to.
ZS_SHARED uint32_t zs_Cell[kZs_Lanes * 64u];
ZS_SHARED uint32_t zs_Count[kZs_Lanes * 64u];

static uint32_t zs_HighBit(uint32_t x)
{
#ifdef __cplusplus
    return 31u - (uint32_t)__builtin_clz(x);
#else
    return firstbithigh(x);
#endif
}

static uint32_t zs_Byte(ZS_DATA data, uint32_t pos)
{
    return (data[pos >> 2u] >> ((pos & 3u) * 8u)) & 255u;
}

// Reads 32 bits from any byte offset.
static uint32_t zs_Load(ZS_DATA data, uint32_t pos)
{
    const uint32_t shift = (pos & 3u) * 8u;
    const uint32_t low = data[pos >> 2u];
    if (shift == 0u) return low;
    return (low >> shift) | (data[(pos >> 2u) + 1u] << (32u - shift));
}

// Reads the description of an FSE table and leaves `pos` after it. Returns the log of its size, or 0 if it is damaged.
// With `keep`, zs_Count gets the cells of every symbol, 0xFFFF for the symbols that are rarer than one cell.
static uint32_t zs_FseHeader(ZS_DATA data, ZS_INOUT(uint32_t) pos, uint32_t end, uint32_t logMax, uint32_t symbolMax, uint32_t base, bool keep)
{
    const uint32_t log = 5u + (zs_Byte(data, pos) & 15u);
    if (log > logMax) return 0u;

    uint32_t bit = 4u;
    uint32_t symbol = 0u;
    uint32_t remain = 1u << log;
    while (remain > 0u)
    {
        if (symbol >= symbolMax) return 0u;

        const uint32_t width = zs_HighBit(remain + 1u) + 1u;
        const uint32_t half = 1u << (width - 1u);
        const uint32_t spare = 2u * half - 2u - remain;     // so many values take one bit less
        uint32_t value = (zs_Load(data, pos) >> bit) & (2u * half - 1u);
        if ((value & (half - 1u)) < spare)
        {
            value &= half - 1u;
            bit += width - 1u;
        }
        else
        {
            if (value >= half) value -= spare;
            bit += width;
        }
        pos += bit >> 3u;
        bit &= 7u;
        if (pos + (bit > 0u ? 1u : 0u) > end) return 0u;

        const uint32_t cells = value == 0u ? 1u : value - 1u;     // never more than `remain`
        if (keep) zs_Count[base + symbol] = value == 0u ? 0xFFFFu : cells;
        remain -= cells;
        symbol += 1u;

        if (value == 1u)
        {
            uint32_t run = 3u;
            while (run == 3u)
            {
                run = (zs_Load(data, pos) >> bit) & 3u;
                symbol += run;
                bit += 2u;
                pos += bit >> 3u;
                bit &= 7u;
                if (pos + (bit > 0u ? 1u : 0u) > end) return 0u;
            }
        }
    }
    pos += bit > 0u ? 1u : 0u;
    return log;
}

// Turns the counts of zs_FseHeader into the table.
static void zs_FseBuild(uint32_t log, uint32_t base)
{
    const uint32_t size = 1u << log;
    uint32_t free = size;       // cells below this one are not taken by a rare symbol
    uint32_t s;
    for (s = 0u; s < kZs_WeightSymbols; ++s)
    {
        if (zs_Count[base + s] == 0xFFFFu)
        {
            free -= 1u;
            zs_Cell[base + free] = s;
        }
    }

    const uint32_t step = (size >> 1u) + (size >> 3u) + 3u;
    uint32_t cell = 0u;
    for (s = 0u; s < kZs_WeightSymbols; ++s)
    {
        if (zs_Count[base + s] == 0xFFFFu)
        {
            zs_Count[base + s] = 1u;
            continue;
        }
        for (uint32_t i = zs_Count[base + s]; i > 0u; --i)
        {
            zs_Cell[base + cell] = s;
            cell = (cell + step) & (size - 1u);
            while (cell >= free) cell = (cell + step) & (size - 1u);
        }
    }

    for (cell = 0u; cell < size; ++cell)
    {
        s = zs_Cell[base + cell];
        const uint32_t next = zs_Count[base + s];
        zs_Count[base + s] = next + 1u;
        const uint32_t bits = log - zs_HighBit(next);
        zs_Cell[base + cell] = s | (bits << 8u) | (((next << bits) - size) << 16u);
    }
}

// Reads the description of a Huffman tree and leaves `pos` after it.
static bool zs_CheckTree(ZS_DATA data, ZS_INOUT(uint32_t) pos, uint32_t end, uint32_t lane)
{
    if (pos >= end) return false;
    const uint32_t first = zs_Byte(data, pos);
    pos += 1u;

    uint32_t sum = 0u;
    uint32_t ones = 0u;
    if (first >= 128u)
    {
        const uint32_t count = first - 127u;
        const uint32_t bytes = (count + 1u) >> 1u;
        if (bytes > end - pos) return false;
        for (uint32_t i = 0u; i < count; ++i)
        {
            const uint32_t weight = (zs_Byte(data, pos + (i >> 1u)) >> ((i & 1u) != 0u ? 0u : 4u)) & 15u;
            sum += (1u << weight) >> 1u;
            ones += weight == 1u ? 1u : 0u;
        }
        pos += bytes;
    }
    else
    {
        if (first > end - pos) return false;
        const uint32_t stop = pos + first;
        const uint32_t base = lane * 64u;
        uint32_t i;
        for (i = 0u; i < 64u; ++i) zs_Count[base + i] = 0u;

        // libzstd has room for 12 symbols in a table of log 6. No weight goes past 11 anyway.
        const uint32_t symbolMax = (zs_Byte(data, pos) & 15u) == 1u ? kZs_TreeLogMax + 1u : kZs_WeightSymbols;
        const uint32_t log = zs_FseHeader(data, pos, stop, 6u, symbolMax, base, true);
        if (log == 0u) return false;
        zs_FseBuild(log, base);

        // Two states take turns to give one weight each, until the bits of the stream run out.
        if (pos >= stop) return false;
        const uint32_t last = zs_Byte(data, stop - 1u);
        if (last == 0u) return false;
        uint32_t left = (stop - 1u - pos) * 8u + zs_HighBit(last);
        if (left < 2u * log) return false;
        left -= log;
        uint32_t state = (zs_Load(data, pos + (left >> 3u)) >> (left & 7u)) & ((1u << log) - 1u);
        left -= log;
        uint32_t other = (zs_Load(data, pos + (left >> 3u)) >> (left & 7u)) & ((1u << log) - 1u);

        uint32_t count = 0u;
        bool more = true;
        while (more)
        {
            if (count > 253u) return false;
            const uint32_t cell = zs_Cell[base + state];
            uint32_t weight = cell & 255u;
            if (weight > kZs_TreeLogMax) return false;
            sum += (1u << weight) >> 1u;
            ones += weight == 1u ? 1u : 0u;
            count += 1u;

            const uint32_t bits = (cell >> 8u) & 255u;
            const uint32_t turn = other;
            if (bits > left)
            {
                weight = zs_Cell[base + other] & 255u;
                if (weight > kZs_TreeLogMax) return false;
                sum += (1u << weight) >> 1u;
                ones += weight == 1u ? 1u : 0u;
                more = false;
            }
            else
            {
                left -= bits;
                other = (cell >> 16u) + ((zs_Load(data, pos + (left >> 3u)) >> (left & 7u)) & ((1u << bits) - 1u));
                state = turn;
            }
        }
        pos = stop;
    }

    // The last weight is not written. It is the one that completes a power of two.
    if (sum == 0u) return false;
    const uint32_t treeLog = zs_HighBit(sum) + 1u;
    if (treeLog > kZs_TreeLogMax) return false;
    const uint32_t rest = (1u << treeLog) - sum;
    if ((rest & (rest - 1u)) != 0u) return false;
    ones += rest == 1u ? 1u : 0u;
    return ones >= 2u && (ones & 1u) == 0u;
}

// Checks one compressed block. `size` receives its minimum output size, which includes literals and 3 bytes per
// sequence.
static uint32_t zs_CheckBlock(ZS_DATA data, uint32_t pos, uint32_t end, uint32_t blockMax, uint32_t lane, ZS_INOUT(uint32_t) seen, ZS_INOUT(uint32_t) size)
{
    const uint32_t head = zs_Load(data, pos);
    const uint32_t type = head & 3u;
    const uint32_t format = (head >> 2u) & 3u;
    uint32_t literals = 0u;
    if (type < 2u)
    {
        uint32_t bytes = 1u;
        literals = (head >> 3u) & 31u;
        if (format == 1u) { bytes = 2u; literals = (head >> 4u) & 0xFFFu; }
        if (format == 3u) { bytes = 3u; literals = (head >> 4u) & 0xFFFFFu; }
        if (literals > blockMax) return kZs_Literals;
        bytes += type == 0u ? literals : 1u;
        if (bytes > end - pos) return kZs_Literals;
        pos += bytes;
    }
    else
    {
        uint32_t bytes = 3u;
        uint32_t packed = (head >> 14u) & 0x3FFu;
        literals = (head >> 4u) & 0x3FFu;
        if (format == 2u) { bytes = 4u; literals = (head >> 4u) & 0x3FFFu; packed = head >> 18u; }
        if (format == 3u) { bytes = 5u; literals = (head >> 4u) & 0x3FFFFu; packed = (head >> 22u) | (zs_Byte(data, pos + 4u) << 10u); }
        if (literals > blockMax || bytes + packed > end - pos) return kZs_Literals;
        pos += bytes;

        const uint32_t stop = pos + packed;
        if (type == 2u)
        {
            if (!zs_CheckTree(data, pos, stop, lane)) return kZs_Tree;
        }
        else if ((seen & kZs_SeenTree) == 0u) return kZs_Tree;

        // Every stream ends in a byte that holds its end mark, so that byte cannot be 0.
        if (pos >= stop || zs_Byte(data, stop - 1u) == 0u) return kZs_Literals;
        if (format != 0u)
        {
            if (literals < 6u || stop - pos < 10u) return kZs_Literals;
            const uint32_t jump = zs_Load(data, pos);
            const uint32_t end0 = jump & 0xFFFFu;
            const uint32_t end1 = end0 + (jump >> 16u);
            const uint32_t end2 = end1 + (zs_Load(data, pos + 4u) & 0xFFFFu);
            pos += 6u;
            if (end0 == 0u || end1 == end0 || end2 == end1 || end2 >= stop - pos) return kZs_Literals;
            if (zs_Byte(data, pos + end0 - 1u) == 0u || zs_Byte(data, pos + end1 - 1u) == 0u || zs_Byte(data, pos + end2 - 1u) == 0u) return kZs_Literals;
        }
        pos = stop;
        seen |= kZs_SeenTree;
    }

    if (pos >= end) return kZs_Sequences;
    uint32_t count = zs_Byte(data, pos);
    pos += 1u;
    if (count == 255u)
    {
        if (end - pos < 2u) return kZs_Sequences;
        count = 0x7F00u + (zs_Load(data, pos) & 0xFFFFu);
        pos += 2u;
    }
    else if (count >= 128u)
    {
        if (pos >= end) return kZs_Sequences;
        count = ((count - 128u) << 8u) + zs_Byte(data, pos);
        pos += 1u;
    }
    size = literals + 3u * count;
    if (size > blockMax) return kZs_Sequences;
    if (count == 0u) return pos == end ? kZs_Ok : kZs_Sequences;

    if (pos >= end) return kZs_Sequences;
    const uint32_t modes = zs_Byte(data, pos);
    pos += 1u;
    if ((modes & 3u) != 0u) return kZs_Sequences;
    for (uint32_t field = 0u; field < 3u; ++field)      // literal lengths, offsets and match lengths
    {
        const uint32_t mode = (modes >> (6u - 2u * field)) & 3u;
        const uint32_t symbolMax = field == 0u ? 36u : (field == 1u ? 29u : 53u);
        if (mode == 1u)
        {
            if (pos >= end || zs_Byte(data, pos) >= symbolMax) return kZs_Table;
            pos += 1u;
        }
        if (mode == 2u && zs_FseHeader(data, pos, end, field == 1u ? 8u : 9u, symbolMax, 0u, false) == 0u) return kZs_Table;
        if (mode == 3u && (seen & kZs_SeenSequences) == 0u) return kZs_Table;
    }
    if (pos >= end || zs_Byte(data, end - 1u) == 0u) return kZs_Sequences;
    seen |= kZs_SeenSequences;
    return kZs_Ok;
}

// Checks the frame in [pos, end), which must decode to `content` bytes. Returns kZs_Ok or a refusal reason.
// `info` receives the maximum decoded bytes per block and kZs_HasChecksum when a checksum follows the blocks.
static uint32_t zs_CheckFrame(ZS_DATA data, uint32_t pos, uint32_t end, uint32_t content, uint32_t lane, ZS_INOUT(uint32_t) info)
{
    info = 0u;
    if (content > kZs_ContentMax) return kZs_TooLarge;

    if (end - pos < 4u) return kZs_NotZstd;
    uint32_t magic = zs_Load(data, pos);
    while ((magic & 0xFFFFFFF0u) == 0x184D2A50u)
    {
        if (end - pos < 8u) return kZs_Truncated;
        const uint32_t skip = zs_Load(data, pos + 4u);
        pos += 8u;
        if (skip > end - pos) return kZs_Truncated;
        pos += skip;
        if (end - pos < 4u) return kZs_NotZstd;
        magic = zs_Load(data, pos);
    }
    if (magic != 0xFD2FB528u) return kZs_NotZstd;
    pos += 4u;

    if (pos >= end) return kZs_Truncated;
    const uint32_t descriptor = zs_Byte(data, pos);
    pos += 1u;
    if ((descriptor & 8u) != 0u) return kZs_ReservedBit;
    const bool single = (descriptor & 32u) != 0u;
    const uint32_t idBytes = (1u << (descriptor & 3u)) >> 1u;
    const uint32_t sizeBytes = (descriptor >> 6u) != 0u ? 1u << (descriptor >> 6u) : (single ? 1u : 0u);
    if (end - pos < (single ? 0u : 1u) + idBytes + sizeBytes) return kZs_Truncated;

    uint32_t blockMax = content < kZs_BlockMax ? content : kZs_BlockMax;
    if (!single)
    {
        const uint32_t window = zs_Byte(data, pos);
        const uint32_t exponent = window >> 3u;
        pos += 1u;
        if (exponent > 21u) return kZs_Window;
        blockMax = exponent >= 7u ? kZs_BlockMax : (1024u << exponent) + (128u << exponent) * (window & 7u);
    }
    for (uint32_t i = 0u; i < idBytes; ++i)
    {
        if (zs_Byte(data, pos) != 0u) return kZs_Dictionary;
        pos += 1u;
    }
    if (sizeBytes != 0u)
    {
        uint32_t size = zs_Load(data, pos);
        if (sizeBytes == 1u) size &= 0xFFu;
        if (sizeBytes == 2u) size = (size & 0xFFFFu) + 256u;
        if (sizeBytes == 8u && zs_Load(data, pos + 4u) != 0u) return kZs_ContentSize;
        if (size != content) return kZs_ContentSize;
        pos += sizeBytes;
    }

    const uint32_t blockLimit = zs_BlockLimit(content);
    uint32_t blocks = 0u;
    uint32_t total = 0u;
    uint32_t seen = 0u;
    bool last = false;
    while (!last)
    {
        if (end - pos < 3u) return kZs_Truncated;
        const uint32_t head = zs_Load(data, pos) & 0xFFFFFFu;
        const uint32_t type = (head >> 1u) & 3u;
        const uint32_t packed = head >> 3u;
        pos += 3u;
        last = (head & 1u) != 0u;
        if (type == 3u || packed > blockMax) return kZs_Block;
        const uint32_t bytes = type == 1u ? 1u : packed;
        if (bytes > end - pos) return kZs_Truncated;

        blocks += 1u;
        if (blocks > blockLimit) return kZs_TooManyBlocks;

        uint32_t size = packed;
        if (type == 2u)
        {
            const uint32_t status = zs_CheckBlock(data, pos, pos + packed, blockMax, lane, seen, size);
            if (status != kZs_Ok) return status;
        }
        pos += bytes;
        if (size > content - total) return kZs_ContentSize;
        total += size;
    }
    const bool checksum = (descriptor & 4u) != 0u;
    info = blockMax | (checksum ? kZs_HasChecksum : 0u);
    return end - pos == (checksum ? 4u : 0u) ? kZs_Ok : kZs_Truncated;
}

#endif
