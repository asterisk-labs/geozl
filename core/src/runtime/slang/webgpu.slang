// WGSL lacks narrow and 64-bit integers. These WebGPU types let shared codecs
// use 32-bit words without changing other targets.

// WGSL registers use 32 bits even for narrow samples.
typedef uint uint8_t;
typedef uint uint16_t;

uint narrow_mask<let BYTES : uint>() { return 0xFFFFFFFFu >> (32u - 8u * BYTES); }

// Pack narrow samples into 32-bit storage words.
struct Narrow<let BYTES : uint> {
  StructuredBuffer<uint> word;
  __subscript(uint i) -> uint {
    get {
      const uint a = i * BYTES;
      return (word[a >> 2] >> ((a & 3u) * 8u)) & narrow_mask<BYTES>();
    }
  }
}

// Narrow writes need atomics because threads may share a storage word.
struct RWNarrow<let BYTES : uint> {
  RWStructuredBuffer<Atomic<uint>> word;
  __subscript(uint i) -> uint {
    get {
      const uint a = i * BYTES;
      return (word[a >> 2].load() >> ((a & 3u) * 8u)) & narrow_mask<BYTES>();
    }
    [nonmutating] set {
      if (BYTES == 4) {
        word[i].store(newValue);
        return;
      }
      const uint a = i * BYTES, shift = (a & 3u) * 8u;
      const uint mask = narrow_mask<BYTES>();
      word[a >> 2].and(~(mask << shift));
      word[a >> 2].or((newValue & mask) << shift);
    }
  }
  uint Load(uint a) { return word[a >> 2].load(); }
  uint2 Load2(uint a) { return uint2(Load(a), Load(a + 4u)); }
  uint4 Load4(uint a) { return uint4(Load2(a), Load2(a + 8u)); }
  void Store(uint a, uint v) { word[a >> 2].store(v); }
  void Store2(uint a, uint2 v) {
    Store(a, v.x);
    Store(a + 4u, v.y);
  }
  void Store4(uint a, uint4 v) {
    Store2(a, v.xy);
    Store2(a + 8u, v.zw);
  }
  // pivco_tree.slang reads individual bytes through this overload.
  uint Load<T>(uint a) { return (Load(a) >> ((a & 3u) * 8u)) & 0xFFu; }
  // Only CUDA stores bytes this way. Here a call would lose them in silence, so
  // it does not compile.
  [require(cuda)]
  void Store<T>(uint a, T v) {}
  void InterlockedAnd(uint a, uint v) { word[a >> 2].and(v); }
  void InterlockedOr(uint a, uint v) { word[a >> 2].or(v); }
}

void InterlockedMin(__ref Atomic<uint> a, uint v) { a.min(v); }

// Emulate 64-bit arithmetic with two WGSL words.
struct wide_words {
  uint low, high;
  __init(uint low, uint high) {
    this.low = low;
    this.high = high;
  }
  wide_words plus(wide_words b) {
    const uint sum = low + b.low;
    return wide_words(sum, high + b.high + (sum < low ? 1u : 0u));
  }
  // Signed and unsigned products share these low bits.
  wide_words times(wide_words b) {
    const uint al = low & 0xFFFFu, ah = low >> 16;
    const uint bl = b.low & 0xFFFFu, bh = b.low >> 16;
    const uint first = al * bl, second = ah * bl + (first >> 16);
    const uint third = al * bh + (second & 0xFFFFu);
    return wide_words(third << 16 | (first & 0xFFFFu),
                      ah * bh + (second >> 16) + (third >> 16) +
                          low * b.high + high * b.low);
  }
  wide_words left(uint n) {
    return n >= 32u ? wide_words(0u, low << (n - 32u))
           : n == 0u ? this
                     : wide_words(low << n, high << n | low >> (32u - n));
  }
  // Preserve sign bits during right shifts.
  wide_words right(uint n, uint sign) {
    return n > 32u ? wide_words(high >> (n - 32u) | sign << (64u - n), sign)
           : n == 32u ? wide_words(high, sign)
           : n == 0u ? this
                     : wide_words(low >> n | high << (32u - n),
                                  high >> n | sign << (32u - n));
  }
}

struct uint64_t {
  wide_words v;
  __init(wide_words v) { this.v = v; }
  __implicit_conversion(200) __init(uint n) { v = wide_words(n, 0u); }
  __implicit_conversion(200) __init(int n) { v = wide_words(uint(n), uint(n >> 31)); }
}
uint64_t operator|(uint64_t a, uint64_t b) {
  return uint64_t(wide_words(a.v.low | b.v.low, a.v.high | b.v.high));
}
uint64_t operator+(uint64_t a, uint64_t b) { return uint64_t(a.v.plus(b.v)); }
uint64_t operator*(uint64_t a, uint64_t b) { return uint64_t(a.v.times(b.v)); }
uint64_t operator<<(uint64_t a, uint n) { return uint64_t(a.v.left(n)); }
uint64_t operator>>(uint64_t a, uint n) { return uint64_t(a.v.right(n, 0u)); }
bool operator<(uint64_t a, uint64_t b) {
  return a.v.high < b.v.high || (a.v.high == b.v.high && a.v.low < b.v.low);
}
extension uint {
  __init(uint64_t n) { this = n.v.low; }
}

struct int64_t {
  wide_words v;
  __init(wide_words v) { this.v = v; }
  __implicit_conversion(200) __init(uint n) { v = wide_words(n, 0u); }
  __implicit_conversion(200) __init(int n) { v = wide_words(uint(n), uint(n >> 31)); }
}
int64_t operator+(int64_t a, int64_t b) { return int64_t(a.v.plus(b.v)); }
int64_t operator*(int64_t a, int64_t b) { return int64_t(a.v.times(b.v)); }
int64_t operator<<(int64_t a, uint n) { return int64_t(a.v.left(n)); }
int64_t operator>>(int64_t a, uint n) {
  return int64_t(a.v.right(n, uint(int(a.v.high) >> 31)));
}
extension int {
  __init(int64_t n) { this = int(n.v.low); }
}
