// One wave of 32 threads that are all on. Slang adds a vote at every branch for
// its own wave operations on CUDA, and a loop that threads leave at different
// times then never ends, so these are written out for it. All the threads have
// to reach each one together.

uint ballot(bool on) {
  __target_switch {
  case cuda:
    __intrinsic_asm "__ballot_sync(0xffffffffu, $0)";
  default:
    return AGREED(WaveActiveBallot(on).x);
  }
}

uint shuffle(uint v, uint from) {
  __target_switch {
  case cuda:
    __intrinsic_asm "__shfl_sync(0xffffffffu, $0, $1)";
  default:
    return WaveShuffle(v, from);
  }
}

// What one thread has, the same one for all of them.
uint from_lane(uint v, uint lane) {
  __target_switch {
  case cuda:
    __intrinsic_asm "__shfl_sync(0xffffffffu, $0, $1)";
  default:
    return WaveReadLaneAt(v, lane);
  }
}

bool some(bool on) { return ballot(on) != 0; }

uint any_bits(uint v, uint lane) {
  [ForceUnroll]
  for (uint i = 1; i < 32; i *= 2)
    v |= shuffle(v, lane ^ i);
  return v;
}

// The sum up to this thread.
uint running_sum(uint v, uint lane) {
  [ForceUnroll]
  for (uint i = 1; i < 32; i *= 2) {
    const uint got = shuffle(v, (lane - i) & 31);
    v += lane >= i ? got : 0;
  }
  return v;
}

// c and the products of four signed bytes. The instruction that cards have for
// it saves a hundredth of the time, and Vulkan asks for a feature to use it.
int dot4(uint a, uint b, int c) {
  [ForceUnroll]
  for (int i = 24; i >= 0; i -= 8)
    c += (int(a << i) >> 24) * (int(b << i) >> 24);
  return c;
}
