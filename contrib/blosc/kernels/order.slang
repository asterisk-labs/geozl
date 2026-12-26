// Copies bytes to their destinations. order_blocks also reverses Blosc's byte
// and bit shuffles.

#include "../../../core/src/runtime/slang/group.slang"

static const uint THREADS = 32;
static const uint COPY_BYTES = 16384;

// A block of elements * elementBytes bytes. The job covers count elements from
// first, which is a multiple of eight.
struct Job {
  uint source;
  uint destination;
  uint elements;
  uint elementBytes;
  uint first;
  uint count;
  uint bits;
  uint reserved;
};

StructuredBuffer<uint8_t> from;
StructuredBuffer<Job> jobs;
RWStructuredBuffer<uint8_t> to;

// The first steps of turning an 8 by 8 bit matrix, on four of its rows.
uint turn(uint rows) {
  uint t = (rows ^ (rows >> 7)) & 0x00AA00AA;
  rows ^= t ^ (t << 7);
  t = (rows ^ (rows >> 14)) & 0x0000CCCC;
  return rows ^ t ^ (t << 14);
}

void place(Job job, uint lane) {
  uint end = job.first + job.count;
  uint bitRow = job.elements / 8;
  for (uint at = job.first + lane * 8; at < end; at += THREADS * 8) {
    for (uint b = 0; b < job.elementBytes; ++b) {
      uint row = job.source + b * job.elements;
      uint low = 0, high = 0;
      for (uint i = 0; i < 8; ++i) {
        uint index = job.bits != 0 ? at / 8 + i * bitRow : min(at + i, end - 1);
        uint value = uint(from[row + index]) << (i % 4 * 8);
        if (i < 4)
          low |= value;
        else
          high |= value;
      }
      if (job.bits != 0) {
        // Row i becomes bit i of every byte.
        low = turn(low);
        high = turn(high);
        uint t = (low ^ (high << 4)) & 0xF0F0F0F0;
        low ^= t;
        high ^= t >> 4;
      }
      uint target = job.destination + at * job.elementBytes + b;
      for (uint i = 0; i < 8 && at + i < end; ++i)
        to[target + i * job.elementBytes] =
            uint8_t((i < 4 ? low : high) >> (i % 4 * 8));
    }
  }
}

[shader("compute")]
[numthreads(THREADS, 1, 1)]
void order_blocks(uint3 group : SV_GroupID, uint lane : SV_GroupIndex) {
  place(jobs[GROUP_X(group)], lane);
}

// All the groups share one job, a run of single bytes.
[shader("compute")]
[numthreads(THREADS, 1, 1)]
void copy_bytes(uint3 group : SV_GroupID, uint lane : SV_GroupIndex) {
  Job job = jobs[0];
  job.first = GROUP_X(group) * COPY_BYTES;
  if (job.first >= job.elements)
    return;
  job.count = min(COPY_BYTES, job.elements - job.first);
  place(job, lane);
}
