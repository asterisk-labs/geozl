// Reads the levels of the strips. A strip has 128 columns of a tile and an rANS
// payload of its own, and one wave of 32 threads reads it. A thread has two
// neighbouring columns of the finest subbands, an even one and an odd one. Half
// a row is read at a time, first its even columns and then the odd ones.
// ../decode/levels.c is the same on the CPU.
//
// Levels go out in pairs of columns, 15 bits and the sign in the highest one,
// and their contexts in pairs of bytes. A subband of one column takes a pair.
//
// The order of the subbands is the one of ../spec.md, 0 is the low band and
// then come HL, LH and HH of every depth, the coarsest one first.

static const uint LOW = 256;        // row of the first context of the low band
static const uint BUCKETS = 48;     // of a context, WV_BUCKETS in levels.h
static const int UNIT = 34;         // scale of a step of 1
static const uint THRESHOLD = 4915; // an octet that adds up to less has a flag,
                                    // 0.3 in 2^-14
static const uint CLIP = 1023;      // the largest level that a size sees
static const uint PAST = 3;    // components before that help with a sign
static const uint TAPS = 21;   // weights of the signs of a subband
static const int NEAR = 16;    // the largest level that a sign sees
static const uint WORTH = 256; // expected sum for weights of their own

// What a strip keeps between two dispatches. There are 32 states, the next
// word, the raw bits that were read and the words of known.
static const uint STATE_NEXT = 32, STATE_RAW = 33, STATE_KNOWN = 34;
static const uint STATE_WORDS = STATE_KNOWN + MAX_BANDS * SUBBANDS;

// The status of a strip is how many of its parts were read, at most 32, and at
// the end one of these. wavelet_plan.h has GOOD too, and says where it is.
static const uint GOOD = 64, BAD = 65;

groupshared uint state[32];
// The scale of a subband in 6 bits and above all the bits of its magnitudes.
groupshared uint known[MAX_BANDS * SUBBANDS];
groupshared uint first[SUBBANDS]; // pair where a subband begins
groupshared uint ends[3]; // of the payload in 32 bits, and the bits after it

#define STATES_OF(d) WEBGPU_OR(load_common(stripLanes), d.states)

struct bit_stream {
  uint next, last;  // word, and the last one of the payload
  uint raw;         // raw bits that were read
  uint lane, below; // of this thread, and a bit for each one before it
  uint states;      // rANS states of the payload, 1, 4, 16 or 32
};

// ---- words and raw bits. A damaged payload may ask for more than it has, it
// is refused after the subband.

uint swapped(uint v) {
  return v << 24 | (v & 0xff00u) << 8 | (v >> 8 & 0xff00u) | v >> 24;
}

// 32 raw bits from number p on, they run back from the end.
uint raw_window(uint p) {
  p += ends[2];
  const int j = int(ends[1] - 1 - (p >> 5)), least = int(ends[0]);
  const uint a = payload.Load(4 * uint(max(j, least)));
  const uint b = payload.Load(4 * uint(max(j - 1, least)));
  return swapped(a) >> (p & 31) | (swapped(b) << 1) << (31 - (p & 31));
}

// The threads with a small state take the next words in their order.
uint refill(inout bit_stream d, uint x, bool on) {
  const bool need = on && x < 65536;
  const uint who = ballot(need);
  if (need)
    x = x << 16 | words[min(d.next + countbits(who & d.below), d.last)];
  d.next += countbits(who);
  return x;
}

// ---- symbols

uint bucket_of(uint x) {
  return (asuint(float((~x & 4095) | 1)) >> 21) - 508;
}

// The context for an expected size, wv_context_of() in ../decode/levels.h. An
// octave has four, and a float has them in its highest bits.
uint context_of(uint v) {
  return uint(clamp(int(asuint(float(v)) >> 21) - 528, 0, 63));
}

struct found_symbol {
  uint symbol, size, from;
};

found_symbol walk(uint context, uint slot) {
  found_symbol f;
  const uint at = context * 16;
  f.symbol = f.from = 0;
  f.size = tables[0].symbols[at];
  while (slot - f.from >= f.size && f.symbol < 15) {
    f.from += f.size;
    f.size = tables[0].symbols[at + ++f.symbol];
  }
  return f;
}

// One symbol for every thread that is on. With 32 states it takes one turn.
uint read_symbols(inout bit_stream d, uint context, bool on, bool rare) {
  const uint who = ballot(on);
  const uint rank = countbits(who & d.below), count = countbits(who);
  const uint which = rank & (d.states - 1);
  uint symbol = 0;
  for (uint from = 0; from < count; from += STATES_OF(d)) {
    const bool now = on && rank - from < d.states;
    uint x = now ? state[which] : 0;
    const uint slot = x & 4095;
    found_symbol f;
    if (rare) {
      f = walk(context, slot);
    } else {
      // two symbols, the second one from the slot at on
      const uint2 b = tables[0].buckets[context * BUCKETS + bucket_of(x)];
      const uint at = b.x & 65535;
      const bool second = slot >= at;
      f.size = second ? b.y & 65535 : b.x >> 16;
      f.symbol = (b.y >> 16) - (second ? 0 : 1);
      f.from = at - (second ? 0 : b.x >> 16);
      if (now && f.size == 0)
        f = walk(context, slot);
    }
    x = refill(d, f.size * (x >> 12) + slot - f.from, now);
    if (now) {
      state[which] = x;
      symbol = f.symbol;
    }
    GroupMemoryBarrierWithGroupSync();
  }
  return symbol;
}

// The same for symbols of two values, zero is the frequency of the first one.
bool read_choices(inout bit_stream d, uint zero, bool on) {
  const uint who = ballot(on);
  const uint rank = countbits(who & d.below), count = countbits(who);
  const uint which = rank & (d.states - 1);
  bool result = false;
  for (uint from = 0; from < count; from += STATES_OF(d)) {
    const bool now = on && rank - from < d.states;
    uint x = now ? state[which] : 0;
    const uint slot = x & 4095;
    const bool one = slot >= zero;
    x = (one ? 4096 - zero : zero) * (x >> 12) + slot - (one ? zero : 0);
    x = refill(d, x, now);
    if (now) {
      state[which] = x;
      result = one;
    }
    GroupMemoryBarrierWithGroupSync();
  }
  return result;
}

// Symbol 15 goes on with an Exp-Golomb code, then come the low bits.
uint finish(inout bit_stream d, uint w, uint shift, bool on) {
  if (!some(on && (w == 15 || shift != 0)))
    return w;
  uint open = ballot(on && w == 15);
  const uint need = on ? shift : 0;
  uint p = d.raw, all = 0;
  [ForceUnroll]
  for (uint i = 0; i < 3; ++i) {
    const uint has = ballot((need >> i & 1) != 0);
    p += countbits(has & d.below) << i;
    all += countbits(has) << i;
  }
  while (open != 0) {
    const uint who = firstbitlow(open);
    uint used = 0;
    if (d.lane == who) {
      const uint n = firstbitlow(raw_window(p) | 1u << 24);
      used = n < 24 ? n + 1 : n;
      w += (1u << n | (raw_window(p + used) & ((1u << n) - 1))) - 1;
      used += n;
      p += used;
    }
    const uint length = shuffle(used, who);
    if (d.lane > who)
      p += length;
    all += length;
    open &= open - 1;
  }
  d.raw += all;
  if (need != 0)
    w = w << shift | (raw_window(p) & ((1u << shift) - 1));
  return w;
}

// ---- weights

// w 2^(h / 2), from 20 fractional bits to 14.
uint scaled_weight(uint w, int h) {
  const uint64_t v = uint64_t(w) * ((h & 1) != 0 ? 46341 : 32768);
  const int s = 21 - (h >> 1);
  const uint64_t r = s > 0 ? (v + (uint64_t(1) << (s - 1))) >> s : v << -s;
  return r < 4000000 ? uint(r) : 4000000;
}

uint scale_at(uint of) { return known[of] & 63; }
uint peak_at(uint of) { return known[of] >> 6; }
uint scale_of(uint component, uint subband, bool there) {
  return there ? scale_at(component * SUBBANDS + subband) : 0;
}

// Every thread has one weight in a register, in this order.
static const uint W_PARENT = 0, W_COMPONENT_1 = 3, W_COMPONENT_2 = 7;
static const uint W_SUBBAND_1 = 9, W_SUBBAND_2 = 12;
static const uint W_BIAS = 15, W_OFFSET = 16, W_GAIN = 17;
static const uint W_EVEN = 18, W_ODD = 22, W_END = 27;

uint weight_of(uint i, uint depths, uint component, uint subband) {
  const uint kind = subband != 0 ? (subband - 1) % 3 : 0; // HL, LH or HH
  const uint row =
      subband != 0 ? 1 + kind * 3 + min(depths - (subband + 2) / 3, 2) : 0;
  const uint first = row * 29;
  const int own = int(scale_at(component * SUBBANDS + subband));
  if (i < W_BIAS) {
    const uint other =
        i < W_COMPONENT_1   ? scale_of(component, subband - 3, subband > 3)
        : i < W_COMPONENT_2 ? scale_of(component - 1, subband, component > 0)
        : i < W_SUBBAND_1   ? scale_of(component - 2, subband, component > 1)
        : i < W_SUBBAND_2   ? scale_of(component, subband - 1, kind > 0)
                            : scale_of(component, subband - 2, kind > 1);
    const uint w = tables[0].weights[first + 2 + i];
    return other != 0 ? min(scaled_weight(w, own - int(other)), 65535) : 0;
  }
  if (i <= W_OFFSET) {
    const uint at = i == W_BIAS ? first : first + 22;
    return (i == W_BIAS ? 1 : 0) + scaled_weight(tables[0].weights[at], 0) +
           scaled_weight(tables[0].weights[at + 1], own - UNIT);
  }
  if (i == W_GAIN)
    return min((tables[0].weights[first + 21] + 512) >> 10, 1023);
  if (i < W_END) {
    const uint at = i < W_ODD ? 17 + i - W_EVEN : 24 + i - W_ODD;
    return min((tables[0].weights[first + at] + 32) >> 6, 65535);
  }
  return 0;
}

// v times the weight that thread i has.
uint weigh(uint w, uint i, uint v) { return from_lane(w, i) * v; }

// ---- pairs of columns

uint low(uint pair) { return pair & 65535; }
uint high(uint pair) { return pair >> 16; }
uint clipped(uint pair) {
  return min(low(pair), CLIP) | min(high(pair), CLIP) << 16;
}
// The pair of the thread n further, zero outside.
uint side(uint v, uint lane, int n) {
  const int from = int(lane) + n;
  const uint got = shuffle(v, uint(from) & 31);
  return from < 0 || from > 31 ? 0 : got;
}
// For both columns the sum of the ones at their sides.
uint beside(uint left, uint v, uint right) {
  return high(left) + high(v) + ((v + right) << 16);
}
uint beside(uint v, uint lane) {
  return beside(side(v, lane, -1), v, side(v, lane, 1));
}

// The sum over an octet, the eight threads side by side that share a flag.
uint octet_sum(uint v, uint lane) {
  v += shuffle(v, lane ^ 1);
  v += shuffle(v, lane ^ 2);
  return v + shuffle(v, lane ^ 4);
}

// Which threads have a symbol. Octets that should be empty have a flag, and
// after is for the threads of one that is not.
bool read_flags(inout bit_stream d, uint v, bool on, out bool after) {
  const uint sum = octet_sum(v, d.lane);
  const bool ask = sum < THRESHOLD;
  after = false;
  if (ballot(on && ask) == 0)
    return on;
  const bool leads = on && ask && (d.lane & 7) == 0;
  const uint said =
      ballot(read_choices(d, tables[0].flags[context_of(sum)], leads));
  after = on && ask && (said >> (d.lane & 24) & 1) != 0;
  return on && (!ask || after);
}

// ---- magnitudes

// How many times a subband halves the rows and the columns of a strip
uint halvings_of(const wavelet_strip s, uint subband) {
  return s.depths - (subband != 0 ? min((subband - 1) / 3, s.depths) : 0);
}

// The part of a subband inside a strip, for one component.
struct strip_band {
  uint rows, half; // pairs in a row
  uint keep;       // the columns of a thread that are there
  uint area;       // pairs of a component
  uint at;         // first pair of this one
};

strip_band band_of(uint lane, const wavelet_strip s, uint component,
                   uint subband) {
  const uint halvings = halvings_of(s, subband), cols = s.cols >> halvings;
  strip_band h;
  h.rows = s.rows >> halvings;
  h.half = (cols + 1) / 2;
  h.keep = (2 * lane < cols ? 0x7fff : 0) |
           (2 * lane + 1 < cols ? 0x7fff0000 : 0);
  h.area = h.rows * h.half;
  h.at = s.pair + first[subband] + component * h.area;
  return h;
}

// wv_low_band_raw_bits() and wv_raw_bits() of decode/levels.h
uint low_band_raw_bits(uint context) { return max(context, 40) - 37 >> 2; }
uint raw_bits(uint context) { return max(context, 41) - 41 >> 2; }

// Half a row, v is the expected size of its levels. The trellis chooses between
// even and odd ones, the low band has none. context gets the one of the size in
// bits 0 to 5 and the quantizer in bit 6.
uint read_half<let LOW_BAND : bool>(inout bit_stream d, uint v, bool on,
                                  inout uint trellis, out uint context) {
  v = on ? min(v, (1u << 24) - 1) : 0;
  const uint row = context_of(v), quantizer = LOW_BAND ? 0 : trellis & 1;
  bool after;
  const bool here = read_flags(d, v, on, after);
  context = row | quantizer << 6;
  if (LOW_BAND) {
    const uint got = read_symbols(d, LOW + row, here, true);
    return min(finish(d, got, low_band_raw_bits(row), here), 1u << 28);
  }
  const uint got = read_symbols(d, context | (after ? 128 : 0), here, false);
  const uint q = min(finish(d, got, raw_bits(row), here), 16384);
  trellis = trellis >> 1 ^ (quantizer != 0 ? 18 : 0) ^ ((q & 1) != 0 ? 4 : 0);
  return q != 0 ? 2 * q - quantizer : 0;
}

// The subbands that say something about the size of a level, one depth coarser,
// one and two components before, and one and two subbands before in its depth.
static const uint PARENT = 1, COMPONENT_1 = 2, COMPONENT_2 = 4;
static const uint SUBBAND_1 = 8, SUBBAND_2 = 16;
static const uint BIG = 32; // some of them have to be clipped

uint helpers(uint component, uint subband) {
  const uint kind = subband != 0 ? (subband - 1) % 3 : 0;
  const uint own = component * SUBBANDS + subband;
  uint bits = 0, has = 0;
#define HELPER(on, bit, before)                                                \
  if ((on) && scale_at(own - (before)) != 0) {                                 \
    has |= bit;                                                                \
    bits |= peak_at(own - (before));                                           \
  }
  HELPER(subband > 3, PARENT, 3)
  HELPER(component > 0, COMPONENT_1, SUBBANDS)
  HELPER(component > 1, COMPONENT_2, 2 * SUBBANDS)
  HELPER(kind > 0, SUBBAND_1, 1)
  HELPER(kind > 1, SUBBAND_2, 2)
#undef HELPER
  return bits > CLIP ? has | BIG : has;
}

// ---- signs

// Both columns of a pair up to NEAR with their sign, in the byte at of each
// word.
uint2 near_of(uint pair, uint at) {
  const int2 m =
      min(int2(int(pair & 0x7fff), int(pair >> 16 & 0x7fff)), NEAR);
  const int2 n = int2((pair & 0x8000) != 0 ? -m.x : m.x,
                      (pair & 0x80000000) != 0 ? -m.y : m.y);
  return (uint2(n) & 255) << (8 * at);
}

// Weights in bytes, those of three components and in the highest byte the own
// one, at the same place, left, right, above and below. The own ones are a row
// further up and have the two at the sides of an odd column apart.
struct sign_weights {
  uint w[5];
  int left, right;
};

// The weights of a subband. A strip may bring a difference to the usual ones.
sign_weights read_sign_weights(inout bit_stream d, uint depth, uint area,
                               uint component, uint subband, uint past) {
  int w[TAPS];
  const uint row = min(depth - (subband + 2) / 3, 3) * 3 + (subband - 1) % 3;
  const uint from = row * TAPS;
  const int e = (int(scale_at(component * SUBBANDS + subband)) - UNIT) >> 1;
  [ForceUnroll]
  for (uint i = 0; i < TAPS; ++i)
    w[i] = int(tables[0].signs[from + i]);
  if ((e < 0 ? area >> -e : area << e) >= WORTH &&
      (raw_window(d.raw++) & 1) != 0)
    [ForceUnroll]
    for (uint i = 0; i < TAPS; ++i) {
      if (i < 5 * PAST && (past >> (i / 5) & 1) == 0)
        continue;
      const uint p = raw_window(d.raw), n = firstbitlow(p | 1u << 6);
      uint x = (1u << n | (p >> (n + 1) & ((1u << n) - 1))) - 1;
      x = x << 3 | (p >> (2 * n + 1) & 7);
      d.raw += 2 * n + 4;
      w[i] = clamp(w[i] + ((x & 1) != 0 ? -int(x / 2) - 1 : int(x / 2)), -127,
                   127);
    }
  sign_weights t;
  [ForceUnroll]
  for (uint i = 0; i < 5; ++i)
    t.w[i] = uint(w[i] & 255) | uint(w[5 + i] & 255) << 8 |
             uint(w[10 + i] & 255) << 16 |
             (i < 4 ? uint(w[15 + i]) << 24 : 0);
  t.left = w[19];
  t.right = w[20];
  return t;
}

// The sign of a level from the sum of what is around it, true for minus. sure
// has the chances of a right guess and scale one over the size of the contexts,
// one in every thread.
bool read_sign(inout bit_stream d, int sum, uint level, uint context, uint sure,
               uint scale) {
  sum = sum << 16 >> 16;
  const uint v = min(4 * uint(abs(sum)), 65535);
  const uint one =
      shuffle(scale, context & 31) >> ((context & 32) != 0 ? 16 : 0);
  const uint x = (min(level, 64) << 9) * (one & 65535) >> 16;
  const bool wrong =
      read_choices(d, shuffle(sure, min(v * x >> 16, 31)), level != 0);
  return level != 0 && wrong != (sum < 0);
}

// ---- a subband

bool read_band<let LOW_BAND : bool>(inout bit_stream d, const wavelet_strip s,
                                  uint component, uint subband) {
  const uint lane = d.lane, has = helpers(component, subband);
  const strip_band h = band_of(lane, s, component, subband);
  const uint all = s.components * h.area;
  // Pairs of the rows y - 1, y and y + 1 of subbands with the same shape.
  uint component1 = 0, component1Up = 0, component1Down = 0;
  uint component2 = 0, component2Up = 0, component2Down = 0;
  uint subband1 = 0, subband1Up = 0, subband1Down = 0;
  uint subband2 = 0, subband2Up = 0, subband2Down = 0;
  // The parent has the columns of a pair in one, sides are the ones around it.
  uint parent = 0, parentUp = 0, parentDown = 0, sides = 0, parentAt = 0;
  uint up = 0, up2 = 0, evenState = 0, oddState = 0, seen = 0;
  uint at = h.at + lane;
  // The components before that have levels here.
  uint past = 0;
  for (uint i = 0; i < min(component, LOW_BAND ? 2 : PAST); ++i)
    if (scale_at((component - 1 - i) * SUBBANDS + subband) != 0)
      past |= 1u << i;
  const uint sure = tables[0].right[lane];
  const uint scale =
      tables[0].inverse[lane] | uint(tables[0].inverse[32 + lane]) << 16;
  const uint bits = h.keep | h.keep << 1 & 0x80008000;
  const uint cols = s.cols >> halvings_of(s, subband);
  sign_weights taps = {};
  if (!LOW_BAND)
    taps = read_sign_weights(d, s.depths, h.rows * cols, component, subband,
                             past);
  // Levels up to NEAR with their sign in bytes, the even column and the odd
  // one. Three components in the rows y - 1, y and y + 1, and in the highest
  // byte the own ones of the rows y - 2 and y - 1.
  uint2 nearUp = 0, near = 0, nearDown = 0, mine = 0;
  int2 above = 0; // the values of the low band in the row before
  bool good = true;

  const uint w = weight_of(lane, s.depths, component, subband);
  const uint bias = from_lane(w, W_BIAS);
  uint joint = bias;
  if ((has & PARENT) != 0)
    parentAt = band_of(lane, s, component, subband - 3).at + (lane >> 1);
  // The loop takes row y of what is already known and then decodes row y - 1.
  // So it only takes the first time, and it only decodes the last one.
  for (uint y = 0;
       y <= WEBGPU_OR(s.rows >> halvings_of(s, subband), h.rows); ++y) {
    const uint keep = y < h.rows ? h.keep : 0;
    nearUp = near;
    near = nearDown & 0xffffff | mine;
    nearDown = 0;
    uint behind[PAST] = {0, 0, 0};
    if (y < h.rows)
      [ForceUnroll]
      for (uint i = 0; i < PAST; ++i)
        if ((past >> i & 1) != 0) {
          behind[i] = levels[at - (i + 1) * h.area] & bits;
          if (!LOW_BAND)
            nearDown |= near_of(behind[i], i);
        }
    component1Up = component1;
    component1 = component1Down;
    component1Down = behind[0] & keep;
    component2Up = component2;
    component2 = component2Down;
    component2Down = behind[1] & keep;
    if ((has & SUBBAND_1) != 0) {
      subband1Up = subband1;
      subband1 = subband1Down;
      subband1Down = levels[at - all] & keep;
    }
    if ((has & SUBBAND_2) != 0) {
      subband2Up = subband2;
      subband2 = subband2Down;
      subband2Down = levels[at - 2 * all] & keep;
    }
    if ((has & BIG) != 0) {
      component1Down = clipped(component1Down);
      component2Down = clipped(component2Down);
      subband1Down = clipped(subband1Down);
      subband2Down = clipped(subband2Down);
    }
    if ((has & PARENT) != 0 && (y & 1) != (y == 0 ? 1 : 0)) {
      // its row (y + 1) / 2
      parentUp = parent;
      parent = parentDown;
      parentDown = 0;
      if (lane < h.half && y + 1 < h.rows)
        parentDown =
            min(levels[parentAt] >> (16 * (lane & 1)) & 0x7fff, CLIP);
      parentAt += (h.half + 1) / 2;
      const uint left = side(parent, lane, -1), right = side(parent, lane, 1);
      sides = left | right << 16;
      joint = bias + weigh(w, W_PARENT, parent) +
              weigh(w, W_PARENT + 1, left + right + parentUp + parentDown);
    }
    if (y == 0) {
      at += h.half;
      continue;
    }

    uint even = joint, odd = joint;
#define ADD(i, pairs)                                                          \
  {                                                                            \
    const uint p = pairs, f = from_lane(w, i);                                 \
    even += f * low(p);                                                        \
    odd += f * high(p);                                                        \
  }
    if ((has & PARENT) != 0) {
      const uint closest = (y & 1) != 0 ? parentUp : parentDown;
      ADD(W_PARENT + 2, sides + closest * 0x10001)
    }
    if ((has & COMPONENT_1) != 0) {
      const uint rows = component1Up + component1Down;
      ADD(W_COMPONENT_1, component1)
      ADD(W_COMPONENT_1 + 1, beside(component1, lane))
      ADD(W_COMPONENT_1 + 2, rows)
      ADD(W_COMPONENT_1 + 3, beside(rows, lane))
    }
    if ((has & COMPONENT_2) != 0) {
      ADD(W_COMPONENT_2, component2)
      ADD(W_COMPONENT_2 + 1,
          component2Up + component2Down + beside(component2, lane))
    }
    if ((has & SUBBAND_1) != 0) {
      ADD(W_SUBBAND_1, subband1)
      ADD(W_SUBBAND_1 + 1, beside(subband1, lane))
      ADD(W_SUBBAND_1 + 2, subband1Up + subband1Down)
    }
    if ((has & SUBBAND_2) != 0) {
      ADD(W_SUBBAND_2, subband2)
      ADD(W_SUBBAND_2 + 1, beside(subband2, lane))
      ADD(W_SUBBAND_2 + 2, subband2Up + subband2Down)
    }
#undef ADD
    even = min(even, (1u << 22) - 1);
    odd = from_lane(w, W_OFFSET) +
          (weigh(w, W_GAIN, min(odd, (1u << 22) - 1)) >> 10);
    {
      const uint l = side(up, lane, -1), r = side(up, lane, 1);
      const uint close = beside(l, up, r), far = l + r;
      even += weigh(w, W_EVEN, low(up)) + weigh(w, W_EVEN + 1, low(close)) +
              weigh(w, W_EVEN + 2, low(up2)) + weigh(w, W_EVEN + 3, low(far));
      odd += weigh(w, W_ODD, high(up)) + weigh(w, W_ODD + 1, high(close)) +
             weigh(w, W_ODD + 2, high(up2)) + weigh(w, W_ODD + 3, high(far));
    }
    uint evenContext, oddContext;
    const uint evenLevel =
        read_half<LOW_BAND>(d, even, low(h.keep) != 0, evenState, evenContext);
    const uint size = min(evenLevel, CLIP);
    odd += weigh(w, W_ODD + 4, size + side(size, lane, 1));
    const uint oddLevel =
        read_half<LOW_BAND>(d, odd, high(h.keep) != 0, oddState, oddContext);
    uint row = evenLevel | oddLevel << 16;
    if (LOW_BAND) {
      // A raw bit for each sign, in the order of the columns.
      const uint who = ballot(evenLevel != 0), oddWho = ballot(oddLevel != 0);
      const uint minus = raw_window(d.raw + countbits(who & d.below) +
                                    countbits(oddWho & d.below));
      int2 v = int2(int(evenLevel), int(oddLevel));
      if ((minus & 1) != 0)
        v.x = -v.x;
      if ((minus >> (evenLevel != 0 ? 1 : 0) & 1) != 0)
        v.y = -v.y;
      d.raw += countbits(who) + countbits(oddWho);
      // Every value is a difference to what its neighbours say. The first one
      // that goes too far has no sum over 32 bits.
      const int right = int(running_sum(uint(v.x + v.y), lane));
      above += int2(right - v.y, right);
      good = good && abs(above.x) <= 1 << 28 && abs(above.y) <= 1 << 28;
      const uint to = s.low + (component * h.rows + y - 1) * cols + 2 * lane;
      if (2 * lane < cols)
        lows[to] = above.x;
      if (2 * lane + 1 < cols)
        lows[to + 1] = above.y;
      row = size | min(oddLevel, CLIP) << 16;
    } else {
      seen |= evenLevel | oddLevel;
      mine = 0;
      if (some(row != 0)) {
        // Left of the even column and right of the odd one are in others.
        const uint left = side(near.y, lane, -1), right = side(near.x, lane, 1);
        int e = dot4(near.x, taps.w[0], dot4(left, taps.w[1],
                dot4(near.y, taps.w[2], dot4(nearUp.x, taps.w[3],
                dot4(nearDown.x, taps.w[4], 0)))));
        int o = dot4(near.y, taps.w[0], dot4(near.x, taps.w[1],
                dot4(right, taps.w[2], dot4(nearUp.y, taps.w[3],
                dot4(nearDown.y, taps.w[4], 0)))));
        const bool minus =
            read_sign(d, e, evenLevel, evenContext & 63, sure, scale);
        e = min(int(evenLevel), NEAR);
        e = minus ? -e : e;
        o += taps.left * e + taps.right * int(side(uint(e), lane, 1));
        const bool oddMinus =
            read_sign(d, o, oddLevel, oddContext & 63, sure, scale);
        o = min(int(oddLevel), NEAR);
        o = oddMinus ? -o : o;
        mine = uint2(uint(e), uint(o)) << 24;
        row |= (minus ? 0x8000 : 0) | (oddMinus ? 0x80000000 : 0);
      }
    }
    if (lane < h.half) {
      levels[at - h.half] = row;
      contexts[at - h.half] = uint16_t(evenContext | oddContext << 8);
    }
    at += h.half;
    up2 = up;
    up = size | min(oddLevel, CLIP) << 16;
  }
  const uint peak = LOW_BAND ? 0 : any_bits(seen, lane);
  GroupMemoryBarrierWithGroupSync();
  if (lane == 0)
    known[component * SUBBANDS + subband] |= min(peak, 65535) << 6;
  AllMemoryBarrierWithGroupSync();
  return ballot(!good || peak > 32767) == 0;
}

// ---- a strip

uint bytes_read(const bit_stream d, const wavelet_strip s) {
  return 2 * (d.next - 2 * s.word) + (d.raw + 7) / 8;
}

// A component has four parts of about the same size. The first one is all but
// its three finest subbands, and each of those is one more. Reads the parts
// from start to stop and returns the status.
uint read_parts(inout bit_stream d, const wavelet_strip s, uint start,
                uint stop) {
  const uint subbands = 1 + 3 * s.depths;
  const uint end = min(s.components, (stop + 3) / 4);
  for (uint component = start / 4; component < end; ++component)
    for (uint subband = 0; subband < subbands; ++subband) {
      // The three finest subbands are the parts 1 to 3 of their component.
      const uint part = 4 * component + max(subband + 4, subbands) - subbands;
      if (part < start || part >= stop)
        continue;
      if (AGREED(scale_at(component * SUBBANDS + subband)) == 0) {
        const strip_band h = band_of(d.lane, s, component, subband);
        for (uint i = d.lane; i < h.area; i += 32)
          levels[h.at + i] = 0;
        const uint n = subband == 0 ? h.rows * (s.cols >> s.depths) : 0;
        for (uint i = d.lane; i < n; i += 32)
          lows[s.low + component * n + i] = 0;
        AllMemoryBarrierWithGroupSync();
      } else if (!(subband == 0 ? read_band<true>(d, s, component, subband)
                          : read_band<false>(d, s, component, subband))) {
        return BAD;
      }
      if (AGREED(bytes_read(d, s)) > s.bytes)
        return BAD;
    }
  if (stop < 4 * s.components)
    return stop;
  const bool ends_well = ballot(state[d.lane] != 65536) == 0;
  return ends_well && bytes_read(d, s) == s.bytes ? GOOD : BAD;
}

// Pairs of the subbands before number subband
uint pairs_before(const wavelet_strip s, uint subband) {
  uint pairs = 0;
  for (uint b = 0; b < subband; ++b) {
    const uint halvings = halvings_of(s, b);
    pairs += s.components * (s.rows >> halvings) *
             (((s.cols >> halvings) + 1) / 2);
  }
  return pairs;
}

// Every thread sets its share of what the group knows of a strip.
bit_stream begin_strip(const wavelet_strip s, uint lane) {
  bit_stream d;
  d.last = 2 * (s.word + (s.bytes + 3) / 4) - 1;
  d.next = 2 * (s.word + s.lanes);
  d.raw = 0;
  d.lane = lane;
  d.below = (1u << lane) - 1;
  d.states = s.lanes;
  state[lane] = lane < s.lanes ? payload.Load(4 * (s.word + lane)) : 65536;
  for (uint i = lane; i < MAX_BANDS * SUBBANDS; i += 32)
    known[i] = WEBGPU_OR(scales_of(s.tile, i / 4), tiles[s.tile].scale[i / 4]) >>
               (8 * (i & 3)) & 63;
  return d;
}

// Goes on where the dispatch before left the strip, keep is its first word.
void restore_strip(inout bit_stream d, uint keep) {
  d.next = stripStates[keep + STATE_NEXT];
  d.raw = stripStates[keep + STATE_RAW];
  state[d.lane] = stripStates[keep + d.lane];
  for (uint i = d.lane; i < MAX_BANDS * SUBBANDS; i += 32)
    known[i] = stripStates[keep + STATE_KNOWN + i];
}

void save_strip(const bit_stream d, uint keep) {
  stripStates[keep + d.lane] = state[d.lane];
  if (d.lane == 0)
    stripStates[keep + STATE_NEXT] = d.next;
  if (d.lane == 1)
    stripStates[keep + STATE_RAW] = d.raw;
  for (uint i = d.lane; i < MAX_BANDS * SUBBANDS; i += 32)
    stripStates[keep + STATE_KNOWN + i] = known[i];
}

// Reads the next parts of a strip and says in status how far it came.
[shader("compute")]
[numthreads(32, 1, 1)]
void unpack(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  const uint number = GROUP_X(group), lane = thread.x;
  const uint start = AGREED(status[1 + number]), keep = number * STATE_WORDS;
  if (start >= GOOD)
    return;
  const wavelet_strip s =
      strips[WEBGPU_OR(firstJobs.x, jobs[UNPACK]) + number];
  if (lane == 0) {
    ends[0] = s.word;
    ends[1] = s.word + (s.bytes + 3) / 4;
    ends[2] = 8 * (0 - s.bytes & 3);
  }
#ifdef GEOZL_WGSL
  if (lane == 0)
    stripLanes = s.lanes;
#endif
  if (lane < SUBBANDS)
    first[lane] = pairs_before(s, lane);
  bit_stream d = begin_strip(s, lane);
  if (start != 0)
    restore_strip(d, keep);
  GroupMemoryBarrierWithGroupSync();
  const uint now = read_parts(d, s, start, start + s.parts);
  if (now < GOOD)
    save_strip(d, keep);
  if (lane == 0)
    status[1 + number] = now;
}
