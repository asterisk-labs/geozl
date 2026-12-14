// From components to pixels. A tile is mixed into its bands, predicted from the
// bands that are already in the output, and what the encoder shifted to line up
// the clouds goes back to where it was. Integers of 32 bits, exact while the
// samples stay under 2^25.

static const uint PART = 4096; // pixels of a job, WAVELET_GPU_PART
static const uint CODED = 0, STORED = 1; // kinds of tiles, or without data

uint to_pixel(int v, int pixelShift, int minPixel, int maxPixel) {
  return uint(clamp(rounded(v, pixelShift), minPixel, maxPixel));
}

// Writes a pixel to all the values of the tensor that repeat it.
void store_pixel(uint tile, uint band, int y, int x, uint v) {
  const int repeat = tiles[tile].repeat, cols = tiles[tile].tensorCols;
  const int top = tiles[tile].top + y * repeat;
  const int left = tiles[tile].left + x * repeat;
  const int bottom = min(top + repeat, tiles[tile].tensorRows);
  const int right = min(left + repeat, cols);
  for (int row = max(top, 0); row < bottom; ++row)
    for (int col = max(left, 0); col < right; ++col)
      output[tiles[tile].plane[band] + uint(row) * cols + col] = uint16_t(v);
}

// ---- the references of a tile, on its grid

// A pixel of a reduced reference is the mean of the pixels of the reference
// around its center, with weights that fall in a line to 0 at reach. Centers
// and distances are in halves of a pixel.
[shader("compute")]
[numthreads(256, 1, 1)]
void reduce(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  const uint job = job_at(REDUCE, GROUP_X(group));
  const wavelet_ref ref = refs[tiles[tile_of(job)].firstRef + plane_of(job)];
  const uint first = part_of(job) * PART;
  const uint last = min(first + PART, uint(ref.reducedRows * ref.reducedCols));
  const int reach = 2 * ref.ratio;
  // The weights along an axis add up to 2 ratio^2.
  const uint half = 2 * uint(ref.ratio * ref.ratio * ref.ratio * ref.ratio);
  for (uint n = first + thread.x; n < last; n += 256) {
    const int centerRow = ref.centerRow + reach * int(n / ref.reducedCols);
    const int centerCol = ref.centerCol + reach * int(n % ref.reducedCols);
    uint sum = half;
    for (int y = ((centerRow - reach) >> 1) + 1; 2 * y < centerRow + reach;
         ++y) {
      const int sampleRow = mirror(y, ref.rows) * ref.repeat + ref.top;
      const uint row = ref.plane + max(sampleRow, 0) * ref.stride;
      uint rowSum = 0;
      for (int x = ((centerCol - reach) >> 1) + 1; 2 * x < centerCol + reach;
           ++x) {
        const int sampleCol = mirror(x, ref.cols) * ref.repeat + ref.left;
        rowSum += uint(reach - abs(2 * x - centerCol)) *
                  output[row + max(sampleCol, 0)];
      }
      sum += uint(reach - abs(2 * y - centerRow)) * rowSum;
    }
    reduced[ref.reduced + n] = uint16_t(sum / (2 * half));
  }
}

// ---- components to bands

// Mixes the components of a part of the pixels into at most MOST bands and adds
// the prediction. The bands of an aligned tile stay in samples, because their
// clouds have to go back first. The others are written to the output.
void mix_part<let MOST : int>(uint tile, uint first, uint i) {
  const int components = tiles[tile].components, bands = tiles[tile].bands;
  const int rows = tiles[tile].rows, cols = tiles[tile].cols;
  const int paddedCols = tiles[tile].paddedCols;
  const uint area = tiles[tile].paddedRows * paddedCols;
  const uint to = tiles[tile].depthStart[0];
  const int pixelShift = tiles[tile].pixelShift;
  const int minPixel = tiles[tile].minPixel, maxPixel = tiles[tile].maxPixel;
  const bool aligned = tiles[tile].aligned != 0;
  const uint last = min(first + PART, area);
  // A reduced reference has the pixels of the tile and half a window around.
  const int window = tiles[tile].window;
  const int reducedCols = cols + (window | 1) - 1;
  const uint reducedArea = (rows + (window | 1) - 1) * reducedCols;
  uint from[MOST]; // first sample of each component
  int mean[MOST];
  [ForceUnroll]
  for (uint k = 0; k < MOST; ++k) {
    const bool filtered = (tiles[tile].filtered[0] >> k & 1) != 0;
    from[k] = k * area + (filtered ? tiles[tile].coefs : to);
    mean[k] = tiles[tile].mean[k];
  }
  for (uint n = first + i; n < last; n += 256) {
    const int y = n / paddedCols, x = n % paddedCols;
    if (!aligned && (y >= rows || x >= cols))
      continue;
    int component[MOST], mixed[MOST];
    [ForceUnroll]
    for (uint c = 0; c < MOST; ++c)
      component[c] = c < components ? samples[from[c] + n] : 0;
    // The products take more than 32 bits, so a sample goes in two halves.
    [ForceUnroll]
    for (uint b = 0; b < MOST; ++b) {
      int high = 0, low = 8192;
      [ForceUnroll]
      for (uint c = 0; c < MOST; c += 4) {
        const int4 row = matrices[tiles[tile].mix + 2 * b + c / 4];
        [ForceUnroll]
        for (uint k = 0; k < 4 && c + k < MOST; ++k) {
          high += pick(row, k) * (component[c + k] >> 14);
          low += pick(row, k) * (component[c + k] & 16383);
        }
      }
      mixed[b] = high + (low >> 14) + mean[b];
    }
    if (window != 0) {
      int sum[MOST];
      [ForceUnroll]
      for (uint b = 0; b < MOST; ++b)
        sum[b] = 256;
      // The last row and column of the tile repeat up to its padding.
      const uint at = tiles[tile].reduced + min(y, rows - 1) * reducedCols +
                      min(x, cols - 1);
      uint w = tiles[tile].refWeights;
      for (uint r = 0; r < tiles[tile].refs; ++r)
        for (int dy = 0; dy < window; ++dy)
          for (int dx = 0; dx < window; ++dx, ++w) {
            const int pixel =
                reduced[at + r * reducedArea + dy * reducedCols + dx];
            const uint4 weights = refWeights[w]; // two bands in each
            [ForceUnroll]
            for (uint b = 0; b < MOST; ++b) {
              const int two = pick(int4(weights), b / 2);
              const int weight = (b & 1) != 0 ? two >> 16 : two << 16 >> 16;
              sum[b] += weight * pixel;
            }
          }
      // The prediction is in pixels, and the bands are still in samples.
      [ForceUnroll]
      for (uint b = 0; b < MOST; ++b)
        mixed[b] += rounded(sum[b] >> 9, -pixelShift);
    }
    [ForceUnroll]
    for (uint b = 0; b < MOST; ++b)
      if (b < bands) {
        if (aligned)
          samples[to + b * area + n] = mixed[b];
        else
          store_pixel(tile, b, y, x,
                      to_pixel(mixed[b], pixelShift, minPixel, maxPixel));
      }
  }
}

[shader("compute")]
[numthreads(256, 1, 1)]
void mix(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  const uint job = job_at(MIX, GROUP_X(group));
  const uint tile = tile_of(job), first = part_of(job) * PART;
  if (tiles[tile].bands == 1)
    mix_part<1>(tile, first, thread.x);
  else if (tiles[tile].bands == 2)
    mix_part<2>(tile, first, thread.x);
  else if (tiles[tile].bands <= 4)
    mix_part<4>(tile, first, thread.x);
  else if (tiles[tile].bands <= 6)
    mix_part<6>(tile, first, thread.x);
  else
    mix_part<8>(tile, first, thread.x);
}

// ---- the clouds of an aligned tile, back to where they were

// The encoder shifted the bands along the heights of the clouds. A shift is
// undone first down the columns and then along the rows, in passes of a filter
// that goes from the end of the line to its start. ../decode/mix.c does the
// same on the CPU and explains the filter.

// The shift fades out over the samples next to the border.
static const int FADE = 12;
static const int fading[FADE] = {0,     645,   2427,  5120,  8495,  12326,
                                 16384, 20442, 24273, 27648, 30341, 32123};

// (a b + 2^14) >> 15 for a of 16 bits
int times(int a, int b) {
#ifdef WIDE
  return int((int64_t(a) * b + 16384) >> 15);
#else
  return a * (b >> 15) + ((a * (b & 32767) + 16384) >> 15);
#endif
}

// The coefficients of a pass along the line of a thread, from its end to its
// start. The heights are straight between the centers of the blocks, so they
// change by the same amount over 32 samples in a row.
struct cloud_line {
  uint first;             // height of the first block in maps
  int side, fraction;     // the block before the line and how far it is from
                          // its center to the next one, in 128 parts
  int blocks, sides;      // blocks along the line and across
  int blockStep, sideStep; // from a block to the next one in maps
  int length, shift;      // samples of the line, shift of a pass
  int height, change;     // of the last sample, and to the next one

  __init(uint tile, bool down, int line, int shift) {
    const int rows = tiles[tile].paddedRows / 64;
    const int cols = tiles[tile].paddedCols / 64;
    first = tiles[tile].cloudHeight;
    blocks = down ? rows : cols;
    sides = down ? cols : rows;
    blockStep = down ? cols : 1;
    sideStep = down ? 1 : cols;
    length = 64 * blocks;
    const int at = clamp(2 * line - 63, 0, 128 * (sides - 1));
    side = min(at >> 7, max(sides - 2, 0));
    fraction = at - 128 * side;
    this.shift = shift;
    height = change = 0;
  }

  int height_of(int block) {
    const uint at = first + block * blockStep + side * sideStep;
    const int v = (128 - fraction) * int(maps[at]);
    return sides > 1 ? v + fraction * int(maps[at + sideStep]) : v;
  }

  // The coefficient of sample p, for p from length - 1 down
  [mutating] int at(int p) {
    const int last = height;
    if ((p & 31) == 31) {
      const int q = 2 * p - 63, most = 128 * (blocks - 1);
      const int block = clamp(q >> 7, 0, max(blocks - 2, 0));
      const int a = height_of(block);
      const int b = blocks > 1 ? height_of(block + 1) : 0;
      const int f = clamp(q, 0, most) - 128 * block;
      height = (128 - f) * a + f * b;
      change = q > 0 && q < most ? 2 * (b - a) : 0;
    } else {
      height -= change;
    }
    int v = (p == length - 1 ? 2 * height : height + last) >> 3;
    const int border = min(p, length - 1 - p);
    if (border < FADE)
      v = (fading[border] * v + 16384) >> 15;
    // There are as many passes as it takes for these products to fit.
    const int w = 2 * ((v * shift + 16384) >> 15);
    const int w2 = (w * w + 16384) >> 15;
    return w2 - w - ((w2 * w + 16384) >> 15) + ((w2 * w2 + 16384) >> 15);
  }
}

// At most MOST passes that follow each other, pass j is at sample t + j.
struct cloud_passes<let MOST : int> {
  int input[MOST], result[MOST]; // of the sample before, in each pass
  int coef[MOST];
  int count, length;

  __init(int count, int length) {
    [ForceUnroll]
    for (int j = 0; j < MOST; ++j)
      input[j] = result[j] = coef[j] = 0;
    this.count = count;
    this.length = length;
  }

  // Takes sample t - 1 and the coefficient of t, gives sample t + count - 1
  [mutating] int next(int t, int v, int c) {
    [ForceUnroll]
    for (int j = MOST - 1; j > 0; --j)
      coef[j] = coef[j - 1];
    coef[0] = c;
    [ForceUnroll]
    for (int j = 0; j < MOST; ++j)
      if (MOST == 1 || j < count) {
        const int r = input[j] + times(coef[j], v - result[j]);
        result[j] = t + j < length ? r : 0;
        input[j] = v;
        v = result[j];
      }
    return v;
  }
}

// Runs some passes over the column that begins at first.
void shift_column<let MOST : int>(uint tile, uint first, int stride, int column,
                                  int shift, int count) {
  const int length = tiles[tile].paddedRows;
  cloud_line line = cloud_line(tile, true, column, shift);
  cloud_passes<MOST> passes = cloud_passes<MOST>(count, length);
  for (int t = length; t > -count; t -= 8) {
    int v[8];
    [ForceUnroll]
    for (int k = 0; k < 8; ++k)
      v[k] = t - k > 0 ? samples[first + (t - k - 1) * stride] : 0;
    [ForceUnroll]
    for (int k = 0; k < 8; ++k) {
      const int p = t - k, to = p + count - 1;
      const int r = passes.next(p, v[k], p > 0 && p < length ? line.at(p) : 0);
      if (to >= 0 && to < length)
        samples[first + to * stride] = r;
    }
  }
}

// The same over the row that begins at first, four samples at a time.
void shift_row<let MOST : int>(uint tile, uint first, int row, int shift,
                               int count) {
  const int length = tiles[tile].paddedCols;
  cloud_line line = cloud_line(tile, false, row, shift);
  cloud_passes<MOST> passes = cloud_passes<MOST>(count, length);
  int4 done = 0;
  for (int t = length; t > -count; t -= 16) {
    // Reads 64 bytes of the row in one go. Every thread is at another one.
    int4 v[4];
    [ForceUnroll]
    for (int e = 0; e < 4; ++e)
      v[e] = t > 0 ? samples4[first / 4 + (t - 16) / 4 + e] : 0;
    for (int e = 3; e >= 0; --e) {
      const int4 four = e == 3 ? v[3] : e == 2 ? v[2] : e == 1 ? v[1] : v[0];
      [ForceUnroll]
      for (int k = 0; k < 4; ++k) {
        const int p = t - 4 * (3 - e) - k, to = p + count - 1;
        const int r =
            passes.next(p, four[3 - k], p > 0 && p < length ? line.at(p) : 0);
        if (to < 0 || to >= length)
          continue;
        done = int4(r, done.xyz);
        if ((to & 3) == 0)
          samples4[first / 4 + to / 4] = done;
      }
    }
  }
}

// Every thread takes a column of a band.
[shader("compute")]
[numthreads(128, 1, 1)]
void align_cols(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  const uint job = job_at(ALIGN_COLS, GROUP_X(group));
  const uint tile = tile_of(job), band = plane_of(job);
  const int column = int(part_of(job)) * 128 + int(thread.x);
  const int paddedCols = tiles[tile].paddedCols;
  if (column >= paddedCols)
    return;
  const uint first = tiles[tile].depthStart[0] +
                     band * tiles[tile].paddedRows * paddedCols + column;
  const int shift = tiles[tile].shift[2 * band];
  int left = tiles[tile].passes[2 * band];
  if (left == 1)
    shift_column<1>(tile, first, paddedCols, column, shift, 1);
  else
    for (; left > 0; left -= 4)
      shift_column<4>(tile, first, paddedCols, column, shift, min(left, 4));
}

// Every thread takes a row of a band.
[shader("compute")]
[numthreads(64, 1, 1)]
void align_rows(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  const uint job = job_at(ALIGN_ROWS, GROUP_X(group));
  const uint tile = tile_of(job), band = plane_of(job);
  const int row = int(part_of(job)) * 64 + int(thread.x);
  const uint first =
      tiles[tile].depthStart[0] +
      (band * tiles[tile].paddedRows + row) * tiles[tile].paddedCols;
  const int shift = tiles[tile].shift[2 * band + 1];
  int left = tiles[tile].passes[2 * band + 1];
  if (left == 1)
    shift_row<1>(tile, first, row, shift, 1);
  else
    for (; left > 0; left -= 4)
      shift_row<4>(tile, first, row, shift, min(left, 4));
}

// ---- to the output

// Writes the pixels of a band that mix did not write, those of an aligned tile,
// of a stored one and of one without data. A job for the holes writes only the
// pixels without data, which are 0. It runs after everything that they predict.
[shader("compute")]
[numthreads(256, 1, 1)]
void store(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
  const uint job = job_at(STORE, GROUP_X(group));
  const uint tile = tile_of(job), band = plane_of(job);
  const uint first = part_of(job) * PART;
  const uint cols = tiles[tile].cols, area = tiles[tile].rows * cols;
  const uint kind = tiles[tile].kind, paddedCols = tiles[tile].paddedCols;
  const uint aligned = tiles[tile].depthStart[0] +
                       band * tiles[tile].paddedRows * paddedCols;
  for (uint n = first + thread.x; n < min(first + PART, area); n += 256) {
    const uint y = n / cols, x = n % cols;
    uint v = 0;
    if (only_holes(job)) {
      const uint at = band * area + n;
      if ((holes[tiles[tile].holes + at / 32] >> (at & 31) & 1) == 0)
        continue;
    } else if (kind == CODED) {
      v = to_pixel(samples[aligned + y * paddedCols + x],
                   tiles[tile].pixelShift, tiles[tile].minPixel,
                   tiles[tile].maxPixel);
    } else if (kind == STORED) {
      v = words[tiles[tile].stored + band * area + n];
    }
    store_pixel(tile, band, y, x, v);
  }
}
