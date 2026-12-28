// From levels to components. A level becomes a coefficient, the wavelet joins
// the coefficients of one depth after the other, and filters smooth the result.
// Integers of 32 bits, exact while the samples stay under 2^25.
// ../decode/dequant.c, wave.c and filter.c are the same on the CPU.

// ---- levels to coefficients

// (r step + half) >> shift, for shift over 11
int scaled(int r, int step, int shift) {
  const int below = (r & 2047) * step + (1 << (shift - 1));
  return ((r >> 11) * step + (below >> 11)) >> (shift - 11);
}

// step has the multiplier in its low half and the shift in the high one.
int coefficient(uint level, uint context, uint step) {
  const uint v = level & 0x7fff;
  if (v == 0)
    return 0;
  const uint size = min((v + 1) >> 1, 3) - 1;
  const uint row = (context >> 6 & 1) * 16 + (context & 63) / 4;
  const int r = int(64 * v) + byte_of(tables[0].offsets[row], size);
  return scaled((level & 0x8000) != 0 ? -r : r, int(step & 65535),
                int(step >> 16));
}

// Turns the pairs of a pixel by the matrix that begins at row first. A sample
// goes in two halves, because the products take more than 32 bits.
void unmix_classes<let MOST : int>(inout int2 v[MOST], uint first) {
  int2 mixed[MOST];
  [ForceUnroll]
  for (uint c = 0; c < MOST; ++c) {
    int2 high = 0, low = 8192;
    [ForceUnroll]
    for (uint j = 0; j < MOST; ++j) {
      const int e = pick(matrices[first + 2 * c + j / 4], j % 4);
      high += e * (v[j] >> 14);
      low += e * (v[j] & 16383);
    }
    mixed[c] = high + (low >> 14);
  }
  v = mixed;
}

// The coefficients of a strip with at most MOST components
void coefficients<let MOST : int>(const wavelet_strip s, uint i) {
  const uint components = s.components, tile = s.tile;
  const uint paddedCols = tiles[tile].paddedCols;
  const uint classMix = tiles[tile].classMix, from = s.index * STRIP_COLS;
  uint at = s.pair + components * (s.rows >> s.depths) *
                         (((s.cols >> s.depths) + 1) / 2);
  for (int depth = int(s.depths) - 1; depth >= 0; --depth) {
    // Rows and columns of a subband, of the strip and of the whole tile
    const uint rows = s.rows >> (depth + 1), cols = s.cols >> (depth + 1);
    const uint tileCols = paddedCols >> (depth + 1), left = from >> (depth + 1);
    const uint pairs = (cols + 1) / 2, area = rows * pairs;
    const uint to = tiles[tile].coefs + components * rows * tileCols + left;
    const uint matrix =
        classMix + (depth == 0 ? 16 * uint(tiles[tile].classes) : 0);
    // HL, LH and HH
    for (uint o = 0; o < 3; ++o, at += components * area) {
      const uint step = tiles[tile].highStep[2 * depth + o / 2];
      for (uint n = i; n < area; n += 256) {
        const uint y = n / pairs, x = n % pairs;
        int2 v[MOST];
        uint any = 0;
        [ForceUnroll]
        for (uint c = 0; c < MOST; ++c) {
          v[c] = 0;
          const uint pair = c < components ? levels[at + c * area + n] : 0;
          any |= pair;
          if (pair != 0) {
            const uint both = contexts[at + c * area + n];
            v[c].x = coefficient(pair & 65535, both & 255, step);
            v[c].y = coefficient(pair >> 16, both >> 8, step);
          }
        }
        if (any != 0 && classMix != NONE && depth < 3) {
          // A class is for 16 x 16 pixels, so for 8 >> depth samples of a
          // subband along each side.
          const uint cell = maps[tiles[tile].classMap +
                                 (y >> (3 - depth)) * (paddedCols / 16) +
                                 ((left + 2 * x) >> (3 - depth))];
          unmix_classes<MOST>(v, matrix + 16 * cell);
        }
        [ForceUnroll]
        for (uint c = 0; c < MOST; ++c)
          if (c < components) {
            const uint first =
                to + ((o * components + c) * rows + y) * tileCols + 2 * x;
            samples[first] = v[c].x;
            if (cols > 1)
              samples[first + 1] = v[c].y;
          }
      }
    }
  }
  // the low band
  const uint rows = s.rows >> s.depths, cols = s.cols >> s.depths;
  const uint shift = tiles[tile].lowShift;
  const uint to = tiles[tile].depthStart[s.depths];
  const int64_t step = tiles[tile].lowStep, half = int64_t(1) << (shift - 1);
  for (uint n = i; n < components * rows * cols; n += 256)
    samples[to + n / cols * (paddedCols >> s.depths) + (from >> s.depths) +
            n % cols] = int((lows[s.low + n] * step + half) >> shift);
}

[shader("compute")]
[numthreads(256, 1, 1)]
void dequantize(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  const wavelet_strip s = strips[jobs[DEQUANTIZE] + GROUP_X(group)];
  if (s.components == 1)
    coefficients<1>(s, thread.x);
  else if (s.components == 2)
    coefficients<2>(s, thread.x);
  else if (s.components <= 4)
    coefficients<4>(s, thread.x);
  else if (s.components <= 6)
    coefficients<6>(s, thread.x);
  else
    coefficients<8>(s, thread.x);
}

// ---- wavelet

static const int HALF = STRIP_COLS / 2;
static const int HALO = 4; // columns that a filter needs beyond its strip
static const int WIDTH = STRIP_COLS + 2 * HALO;

// Two rows between the two passes of the wavelet, from the low and from the
// high side
groupshared int row_low[2][HALF + 12];
groupshared int row_high[2][HALF + 8];

// A sum of products that takes more than 32 bits
struct long_sum {
#ifdef WIDE
  int64_t v;
  [mutating] void add(int tap, int x) { v += int64_t(tap) * x; }
#else
  int high, low; // the low one of the lowest 13 bits of the samples
  [mutating] void add(int tap, int x) {
    high += tap * (x >> 13);
    low += tap * (x & 8191);
  }
#endif
};

// (a + b + 2^15) >> 16 and (a - b + 2^15) >> 16
int2 both(long_sum a, long_sum b) {
#ifdef WIDE
  return int2(int((a.v + b.v + 32768) >> 16), int((a.v - b.v + 32768) >> 16));
#else
  return int2(a.high + b.high + ((a.low + b.low + 32768) >> 13),
              a.high - b.high + ((a.low - b.low + 32768) >> 13)) >> 3;
#endif
}

// The even and the odd sample at the middle of 9 low and 5 high ones. Their
// sum and their difference need one product for every pair of inputs.
int2 pair_of<let FINEST : bool>(const int l[9], const int h[5]) {
  long_sum sum = {}, apart = {};
  sum.add(FINEST ? 56766 : 60490, l[4]);
  sum.add(FINEST ? 5029 : 2101, l[5] + l[3]);
  sum.add(FINEST ? 310 : 988, l[6] + l[2]);
  sum.add(FINEST ? -1089 : -619, l[7] + l[1]);
  sum.add(FINEST ? 135 : 53, l[8] + l[0]);
  sum.add(FINEST ? -9540 : -8960, h[3] - h[1]);
  sum.add(FINEST ? 1931 : 1552, h[4] - h[0]);
  apart.add(FINEST ? -11985 : -10867, l[5] - l[3]);
  apart.add(FINEST ? 2470 : 1502, l[6] - l[2]);
  apart.add(FINEST ? -663 : -203, l[7] - l[1]);
  apart.add(FINEST ? 131 : 27, l[8] - l[0]);
  apart.add(FINEST ? 49020 : 49364, h[2]);
  apart.add(FINEST ? -3608 : -1210, h[3] + h[1]);
  apart.add(FINEST ? 1877 : 802, h[4] + h[0]);
  return both(sum, apart);
}

// The two samples of row r from its inputs at q on
int2 pair_at<let FINEST : bool>(int r, int q) {
  int l[9], h[5];
  [ForceUnroll]
  for (int n = 0; n < 9; ++n)
    l[n] = row_low[r][q + n];
  [ForceUnroll]
  for (int n = 0; n < 5; ++n)
    h[n] = row_high[r][q + n];
  return pair_of<FINEST>(l, h);
}

// How a kernel sees its samples. The coarse depths follow each other in one
// group, so its threads have to see what the others wrote.
interface sample_memory {
  static int load(uint at);
  static void store(uint at, int v);
}
struct own_memory : sample_memory {
  static int load(uint at) { return samples[at]; }
  static void store(uint at, int v) { samples[at] = v; }
}
struct shared_memory : sample_memory {
  static int load(uint at) { return sharedSamples[at]; }
  static void store(uint at, int v) { sharedSamples[at] = v; }
}

// A column that a thread goes down, of the low band with LH or of HL with HH.
// PAIRS is the most columns that each side has in a strip and EXTRA how many
// more it needs around them.
struct column_of<S : sample_memory, let PAIRS : int, let EXTRA : int> {
  int l[9], a[5];
  uint low, high; // first sample of the column in the two subbands
  int stride, rows, j;
  bool on, second, turned;

  __init(uint i, uint tile, uint c, uint depth, int left) {
    const int components = tiles[tile].components;
    rows = tiles[tile].paddedRows >> (depth + 1);
    stride = tiles[tile].paddedCols >> (depth + 1);
    second = i >= PAIRS + 8 + 2 * EXTRA;
    j = second ? int(i) - (PAIRS + 8 + 2 * EXTRA) : int(i);
    const int reach = (second ? 2 : 4) + EXTRA;
    on = j < min(PAIRS, stride - left) + 2 * reach;
    const int column = mirror(left + j - reach, stride, turned);
    turned = turned && second;
    const uint area = rows * stride;
    const uint subbands = tiles[tile].coefs + components * area;
    low = (second ? subbands : tiles[tile].depthStart[depth + 1]) + c * area +
          column;
    high = subbands + ((second ? 2 : 1) * components + c) * area + column;
  }

  int low_at(int y) {
    const int row = y < rows && y >= 0 ? y : mirror(y, rows);
    return on ? S::load(low + row * stride) : 0;
  }
  int high_at(int y) {
    bool odd = false;
    if (y < 0 || y >= rows)
      y = mirror(y, rows, odd);
    const int v = on ? S::load(high + y * stride) : 0;
    return odd ? -v : v;
  }

  // To stand at row p, from the one before or from anywhere
  [mutating] void move(int p, bool anywhere) {
    [ForceUnroll]
    for (int n = 0; n < 8; ++n)
      l[n] = anywhere ? low_at(p + n - 4) : l[n + 1];
    [ForceUnroll]
    for (int n = 0; n < 4; ++n)
      a[n] = anywhere ? high_at(p + n - 2) : a[n + 1];
    l[8] = low_at(p + 4);
    a[4] = high_at(p + 2);
  }

  void give<let FINEST : bool>() {
    if (!on)
      return;
    const int2 o = pair_of<FINEST>(l, a);
    if (second) {
      row_high[0][j] = turned ? -o.x : o.x;
      row_high[1][j] = turned ? -o.y : o.y;
    } else {
      row_low[0][j] = o.x;
      row_low[1][j] = o.y;
    }
  }
}

// One depth of a component in a strip, first the columns. Every thread goes
// down one of them, then they share the two new rows.
void wave_up<S : sample_memory, let PAIRS : int, let FINEST : bool>(
    uint i, uint tile, uint c, uint depth, int left) {
  column_of<S, PAIRS, 0> col = column_of<S, PAIRS, 0>(i, tile, c, depth, left);
  const int pairs = min(PAIRS, col.stride - left), r = int(i) >= pairs ? 1 : 0;
  const int q = int(i) - r * pairs;
  const uint to = tiles[tile].depthStart[depth] +
                  (c * 4 * col.rows) * col.stride + 2 * left;
  for (int p = 0;
       p < WEBGPU_OR(tiles[tile].paddedRows >> (depth + 1), col.rows); ++p) {
    col.move(p, p == 0);
    col.give<FINEST>();
    GroupMemoryBarrierWithGroupSync();
    if (q < pairs) {
      const int2 o = pair_at<FINEST>(r, q);
      const uint at = to + (2 * p + r) * 2 * col.stride + 2 * q;
      S::store(at, o.x);
      S::store(at + 1, o.y);
    }
    GroupMemoryBarrierWithGroupSync();
  }
}

struct component_job {
  uint tile, component;
  int left; // first column of the strip, of the samples that it makes
};
component_job component_job_at(uint kernel, uint number) {
  const uint job = job_at(kernel, number);
  component_job j;
  j.tile = tile_of(job);
  j.component = plane_of(job);
  j.left = int(part_of(job)) * STRIP_COLS;
  return j;
}

// The last step, to the full size of the tile
[shader("compute")]
[numthreads(160, 1, 1)]
void synth_0(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  const component_job j = component_job_at(SYNTH_0, GROUP_X(group));
  wave_up<own_memory, HALF, true>(thread.x, j.tile, j.component, 0,
                                  j.left / 2);
}

// The steps to depth 3 and coarser ones, which have at most 64 columns
[shader("compute")]
[numthreads(96, 1, 1)]
void synth_coarse(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  const component_job j = component_job_at(SYNTH_COARSE, GROUP_X(group));
  for (int depth = tiles[j.tile].depths - 1; depth > 2; --depth) {
    wave_up<shared_memory, HALF / 2, false>(thread.x, j.tile, j.component,
                                             depth, 0);
    AllMemoryBarrierWithGroupSync();
  }
}

// ---- the constant filter, together with the wavelet

groupshared int fresh[2][WIDTH];    // the two new rows
groupshared float smooth[8][WIDTH]; // rounded samples of eight rows
groupshared uint steep[2][WIDTH];   // gradients of two rows

// A float holds every whole number up to 2^24, so a sum is exact while this
// times the taps of a row stays under it. They add up to 480 at most, and up to
// 1553 would do.
static const float FLOAT_LIMIT = 10800;

// Sample i of n, mirrored without the border itself. The filters reach only a
// few samples past it, so once is enough.
int mirrored(int i, int n) {
  const int j = abs(i);
  return j < n ? j : 2 * (n - 1) - j;
}

uint gradient(float a, float b, float c) {
  return min((uint(abs((a - c) + (b - c))) + 1) >> 1, 1310);
}

// How many of the limits of the tile a sum reaches
uint activity_of(uint sum, const int limits[7]) {
  uint reached = 0;
  [ForceUnroll]
  for (uint n = 0; n < 7; ++n)
    reached += int(sum) >= limits[n] ? 1 : 0;
  return reached;
}

// The gradients of the last five rows at a column and their sum
struct five_rows {
  uint row[5], sum;

  __init() {
    [ForceUnroll]
    for (uint n = 0; n < 5; ++n)
      row[n] = 0;
    sum = 0;
  }

  [mutating] void add(uint newest) {
    sum += newest - row[0];
    [ForceUnroll]
    for (uint n = 0; n < 4; ++n)
      row[n] = row[n + 1];
    row[4] = newest;
  }
}

// The pairs of a sample. AT(dy, dx) reads around it, PAIR gets the number of
// the pair and its two samples.
#define ALL_PAIRS(PAIR)                                                        \
  PAIR(0, AT(0, 1), AT(0, -1))                                                 \
  PAIR(1, AT(0, 2), AT(0, -2))                                                 \
  PAIR(2, AT(0, 3), AT(0, -3))                                                 \
  PAIR(3, AT(1, 0), AT(-1, 0))                                                 \
  PAIR(4, AT(2, 0), AT(-2, 0))                                                 \
  PAIR(5, AT(3, 0), AT(-3, 0))                                                 \
  PAIR(6, AT(1, 1), AT(-1, -1))                                                \
  PAIR(7, AT(1, -1), AT(-1, 1))                                                \
  PAIR(8, AT(1, 2), AT(-1, -2))                                                \
  PAIR(9, AT(1, -2), AT(-1, 2))                                                \
  PAIR(10, AT(2, 1), AT(-2, -1))                                               \
  PAIR(11, AT(2, -1), AT(-2, 1))

float at4(float4 v, int i) {
  return i == 0 ? v.x : i == 1 ? v.y : i == 2 ? v.z : v.w;
}

// The sum of the taps with integers, for samples with very different values
int far_sum(uint row, int y, int x, int tau) {
  const int c = int(smooth[y & 7][x]);
  int sum = 0;
#define AT(dy, dx) int(smooth[y + (dy) & 7][x + (dx)])
#define FAR(n, first, last)                                                    \
  {                                                                            \
    const int a = saturated((first) - c), b = saturated((last) - c);           \
    const float4 taps = tables[0].filterTaps[row + n / 4];                     \
    const float4 clipped = tables[0].filterTaps[row + 3 + n / 4];              \
    sum += int(at4(taps, n % 4)) * saturated(a + b) +                          \
           int(at4(clipped, n % 4)) *                                          \
               (clamp(a, -tau, tau) + clamp(b, -tau, tau));                    \
  }
  ALL_PAIRS(FAR)
#undef FAR
#undef AT
  return sum;
}

// What the filter adds to column x of row y, whose taps begin at row table of
// filterTaps. The samples lost SHIFT bits.
int smooth_change<let SHIFT : int>(uint table, int y, int x, int tau,
                                   float limit) {
  const float4 t0 = tables[0].filterTaps[table];
  const float4 t1 = tables[0].filterTaps[table + 1];
  const float4 t2 = tables[0].filterTaps[table + 2];
  const float4 t3 = tables[0].filterTaps[table + 3];
  const float4 t4 = tables[0].filterTaps[table + 4];
  const float4 t5 = tables[0].filterTaps[table + 5];
  int at[7];
  [ForceUnroll]
  for (int n = 0; n < 7; ++n)
    at[n] = y + n - 3 & 7;
  const float middle = smooth[at[3]][x];
  float sum = float(128 >> SHIFT), most = 0;
#define AT(dy, dx) smooth[at[3 + (dy)]][x + (dx)]
#define NEAR(n, first, last)                                                   \
  {                                                                            \
    const float a = (first) - middle, b = (last) - middle;                     \
    most = max(most, abs(a) + abs(b));                                         \
    sum += at4(n < 4 ? t0 : n < 8 ? t1 : t2, n % 4) * (a + b);                 \
    sum += at4(n < 4 ? t3 : n < 8 ? t4 : t5, n % 4) *                          \
           (clamp(a, -limit, limit) + clamp(b, -limit, limit));                \
  }
  ALL_PAIRS(NEAR)
#undef NEAR
#undef AT
  if (most > FLOAT_LIMIT)
    return (far_sum(table, y, x, tau) + (128 >> SHIFT)) >> (8 - SHIFT);
  return int(floor(sum * (1.0f / float(1 << (8 - SHIFT)))));
}

// wave_up with the filter of depths 1 and 2. Step s makes the rows 2 s and
// 2 s + 1 and filters 2 s - 3 and 2 s - 2, whose rows below it then has. Two
// steps before the first row and two after the last one make mirrored rows.
// smooth is a ring of eight rows, so the threads of a group meet before one
// writes a row and before another reads it.
void wave_up_smooth<let DEPTH : int>(uint i, uint tile, uint c, int left) {
  typedef column_of<own_memory, HALF, HALO / 2> column;
  column col = column(i, tile, c, DEPTH, left);
  const int half = WEBGPU_OR(tiles[tile].paddedRows >> (DEPTH + 1), col.rows);
  const int rows = 2 * half, cols = 2 * col.stride;
  const int w = min(HALF, col.stride - left);
  const uint to = tiles[tile].depthStart[DEPTH] + (c * rows) * cols + 2 * left;
  // the pair of columns that a thread makes, some are mirrored ones
  const int pairs = w + HALO, r = int(i) >= pairs ? 1 : 0;
  const int q = int(i) - r * pairs - HALO / 2;
  const int even = mirrored(2 * (left + q), cols) / 2 - left + HALO / 2;
  const int odd = mirrored(2 * (left + q) + 1, cols) / 2 - left + HALO / 2;

  static const int SHIFT = 3 - DEPTH, ROUND = 1 << (SHIFT - 1);
  const int tau = tiles[tile].limits[8 * DEPTH + 7];
  const float limit = float(tau);
  const uint table = ((DEPTH - 1) * 3 + min(c, 2)) * 8;
  int limits[7];
  [ForceUnroll]
  for (uint n = 0; n < 7; ++n)
    limits[n] = tiles[tile].limits[8 * DEPTH + n];
  const int x = int(i) + HALO; // the column that a thread filters
  int before = 0, now = 0, next = 0; // samples of the rows 2 s - 3 to 2 s - 1
  five_rows gradients = five_rows();
  for (int s = -2; s < half + 2; ++s) {
    if (s < half) {
      const int p = s < 0 ? -1 - s : s;
      col.move(p, s <= 0);
      col.give<false>();
      GroupMemoryBarrierWithGroupSync();
      if (i < 2 * pairs) {
        int2 o = pair_at<false>(r, even);
        if (odd != even)
          o.y = pair_at<false>(r, odd).y;
        // before the first row stand the mirrored ones
        const int y = (s < 0 ? -(2 * p + r) : 2 * p + r) & 7;
        const int first = 2 * q + HALO;
        smooth[y][first] = float((o.x + ROUND) >> SHIFT);
        smooth[y][first + 1] = float((o.y + ROUND) >> SHIFT);
        fresh[r][first] = o.x;
        fresh[r][first + 1] = o.y;
      }
    } else {
      GroupMemoryBarrierWithGroupSync();
      if (i < WIDTH) {
        const int y = 2 * s; // and after the last one
        smooth[y & 7][i] = smooth[2 * (rows - 1) - y & 7][i];
        smooth[y + 1 & 7][i] = smooth[2 * (rows - 1) - y - 1 & 7][i];
      }
    }
    GroupMemoryBarrierWithGroupSync();
    if (s < -1)
      continue;
    // the gradients of the rows 2 s - 1 and 2 s
    if (i < 2 * w + 4) {
      const int g = int(i) + 2;
      const int4 at = 2 * s + int4(-2, -1, 0, 1) & 7;
      const float a = smooth[at.y][g], b = smooth[at.z][g];
      steep[0][g] = gradient(smooth[at.y][g - 1], smooth[at.y][g + 1], a) +
                    gradient(smooth[at.x][g], b, a);
      steep[1][g] = gradient(smooth[at.z][g - 1], smooth[at.z][g + 1], b) +
                    gradient(a, smooth[at.w][g], b);
    }
    GroupMemoryBarrierWithGroupSync();
    SKIP_IF(i >= 2 * w)
    [ForceUnroll]
    for (int e = 0; e < 2; ++e) {
      const int y = 2 * s - 3 + e;
      if (y < -4)
        continue;
      gradients.add(steep[e][x - 2] + steep[e][x - 1] + steep[e][x] +
                    steep[e][x + 1] + steep[e][x + 2]);
      if (y < 0 || y >= rows)
        continue;
      const uint taps = (table + activity_of(gradients.sum, limits)) * 6;
      const int change = smooth_change<SHIFT>(taps, y, x, tau, limit);
      samples[to + y * cols + i] = (e == 0 ? before : now) + change;
    }
    before = next;
    now = fresh[0][x];
    next = fresh[1][x];
    SKIP_END
  }
}

void wave_up_any<let DEPTH : int>(uint i, uint number) {
  const uint kernel = DEPTH == 2 ? SYNTH_2 : SYNTH_1;
  const component_job j = component_job_at(kernel, number);
  if ((tiles[j.tile].filtered[DEPTH] >> j.component & 1) != 0)
    wave_up_smooth<DEPTH>(i, j.tile, j.component, j.left / 2);
  else
    wave_up<own_memory, HALF, false>(i, j.tile, j.component, DEPTH,
                                     j.left / 2);
}
[shader("compute")]
[numthreads(160, 1, 1)]
void synth_1(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  wave_up_any<1>(thread.x, GROUP_X(group));
}
[shader("compute")]
[numthreads(160, 1, 1)]
void synth_2(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  wave_up_any<2>(thread.x, GROUP_X(group));
}

// ---- the filters that a tile brings

static const int COLUMNS = STRIP_COLS + 6;
groupshared int ring[8][COLUMNS]; // rounded samples of seven rows
groupshared uint slopes[COLUMNS];
// Of other components, two rows together and the one between. Threads may still
// read those of the last row when others write new ones.
groupshared int2 others[2][3][COLUMNS];

uint slope(int a, int b, int twice) {
  return min((uint(abs(a + b - twice)) + 1) >> 1, 1310);
}

[shader("compute")]
[numthreads(160, 1, 1)]
void filter_own(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  const uint i = thread.x;
  const component_job j = component_job_at(FILTER_OWN, GROUP_X(group));
  const uint tile = j.tile, c = j.component;
  const int paddedRows = tiles[tile].paddedRows;
  const int paddedCols = tiles[tile].paddedCols, left = j.left;
  const int w = min(int(STRIP_COLS), paddedCols - left);
  const uint area = paddedRows * paddedCols, planes = tiles[tile].depthStart[0];
  const uint from = planes + c * area;
  const uint to = tiles[tile].coefs + c * area + left;
  const uint filter = tiles[tile].ownFilter[c];
  const uint activities = filter & 15, cross = filter >> 4 & 15;
  const uint table = tiles[tile].ownTaps + (filter >> 20) * 9;
  const int tau = tiles[tile].limits[7];
  int limits[7];
  [ForceUnroll]
  for (uint n = 0; n < 7; ++n)
    limits[n] = tiles[tile].limits[n];
  uint other[3];
  [ForceUnroll]
  for (uint n = 0; n < 3; ++n)
    other[n] = planes + (filter >> (8 + 4 * n) & 15) * area;
  const bool on = i < w + 6, inside = i >= 3 && i < w + 3;
  const uint column = mirrored(left + int(i) - 3, paddedCols);
  int mine[7] = {0, 0, 0, 0, 0, 0, 0}, sample[4] = {0, 0, 0, 0};
  int around[3][3] = {{0, 0, 0}, {0, 0, 0}, {0, 0, 0}};
  five_rows gradients = five_rows();
  for (int y = -6; y < paddedRows; ++y) {
    [ForceUnroll]
    for (uint n = 0; n < 6; ++n)
      mine[n] = mine[n + 1];
    [ForceUnroll]
    for (uint n = 0; n < 3; ++n)
      sample[n] = sample[n + 1];
    if (on) {
      const uint row = mirrored(y + 3, paddedRows) * paddedCols;
      sample[3] = samples[from + row + column];
      mine[6] = (sample[3] + 4) >> 3;
      ring[y + 3 & 7][i] = mine[6];
    }
    if (y >= -2 && on) {
      const uint row = mirrored(y + 1, paddedRows) * paddedCols;
      [ForceUnroll]
      for (uint n = 0; n < 3; ++n)
        if (n < cross) {
          around[n][0] = around[n][1];
          around[n][1] = around[n][2];
          around[n][2] = (samples[other[n] + row + column] + 4) >> 3;
          others[y & 1][n][i] = int2(around[n][0] + around[n][2], around[n][1]);
        }
    }
    GroupMemoryBarrierWithGroupSync();
    if (activities > 1) {
      if (y >= -4 && i > 0 && i < w + 5) {
        const uint row = y + 2 & 7;
        const int twice = 2 * mine[5];
        slopes[i] = slope(ring[row][i - 1], ring[row][i + 1], twice) +
                    slope(mine[4], mine[6], twice);
      }
      GroupMemoryBarrierWithGroupSync();
    }
    SKIP_IF(!inside || y < -4)
    uint activity = 0;
    if (activities > 1) {
      gradients.add(slopes[i - 2] + slopes[i - 1] + slopes[i] + slopes[i + 1] +
                    slopes[i + 2]);
      activity = activity_of(gradients.sum, limits);
    }
    SKIP_IF(y < 0)
    uint taps[9];
    [ForceUnroll]
    for (uint n = 0; n < 9; ++n)
      taps[n] = ownTaps[table + 9 * activity + n];
#define TAP(n) byte_of(taps[(n) / 4], (n) % 4)
#define AT(dy, dx) ((dx) == 0 ? mine[3 + (dy)] : ring[y + (dy) & 7][i + (dx)])
#define BOTH(n, first, last)                                                   \
  {                                                                            \
    const int a = saturated((first) - middle), b = saturated((last) - middle); \
    sum += TAP(n) * saturated(a + b) +                                         \
           TAP(12 + n) * (clamp(a, -tau, tau) + clamp(b, -tau, tau));          \
  }
    const int middle = mine[3];
    int sum = 16;
    ALL_PAIRS(BOTH)
#undef BOTH
#undef AT
    [ForceUnroll]
    for (uint n = 0; n < 3; ++n)
      if (n < cross) {
        const int2 a = others[y & 1][n][i - 1], b = others[y & 1][n][i + 1];
        const int2 m = others[y & 1][n][i];
        sum += TAP(24 + 3 * n) * saturated(a.y + b.y - 2 * m.y) +
               TAP(25 + 3 * n) * saturated(m.x - 2 * m.y) +
               TAP(26 + 3 * n) * saturated(a.x + b.x - 4 * m.y);
      }
#undef TAP
    samples[to + y * paddedCols + int(i) - 3] = sample[0] + (sum >> 5);
    SKIP_END
    SKIP_END
  }
}
