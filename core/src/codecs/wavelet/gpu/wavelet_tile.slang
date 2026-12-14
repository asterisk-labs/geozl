// What the kernels know of a tile, with some arithmetic that many of them use.

static const uint MAX_BANDS = 8;    // of a tile, it has no more components
static const uint SUBBANDS = 22;    // of a component with seven depths
static const uint STRIP_COLS = 128; // columns that one group of threads makes
static const uint NONE = 0xffffffff;

// GpuWaveletTile of wavelet_frame.h, which explains the fields.
struct wavelet_tile {
  int bands, components, classes, depths;
  int paddedRows, paddedCols, rows, cols;
  // From levels to components.
  uint coefs, depthStart[8];
  uint scale[44]; // four bytes in each
  uint highStep[14], lowStep, lowShift;
  uint classMix, classMap, cloudHeight;
  int limits[24];
  uint filtered[3], ownFilter[8], ownTaps;
  // From components to pixels.
  uint mix;
  int mean[8], pixelShift, minPixel, maxPixel;
  int aligned, passes[16], shift[16];
  uint refs, window, firstRef, refWeights, reduced;
  // To the output.
  uint kind, stored, holes;
  int repeat, top, left, tensorRows, tensorCols;
  uint plane[8];
};

// The bits of a job, which wavelet_plan.h explains.
uint tile_of(uint job) { return job & 65535; }
uint plane_of(uint job) { return job >> 16 & 15; }
uint part_of(uint job) { return job >> 20 & 2047; }
bool only_holes(uint job) { return job >> 31 != 0; }

int byte_of(uint v, uint i) { return int(v << (24 - 8 * i)) >> 24; }
int saturated(int v) { return clamp(v, -32768, 32767); }
int pick(int4 v, uint i) {
  return i == 0 ? v.x : i == 1 ? v.y : i == 2 ? v.z : v.w;
}

// (v + half) >> n, also for n <= 0.
int rounded(int v, int n) {
  return n > 0 ? (v + (1 << (n - 1))) >> n : v << -n;
}

// Sample i of n, mirrored with the border repeated, as often as it takes. odd
// says whether that was an odd number of times.
int mirror(int i, int n, out bool odd) {
  const int j = i < 0 ? 2 * n - 1 - (-1 - i) % (2 * n) : i % (2 * n);
  odd = j >= n;
  return odd ? 2 * n - 1 - j : j;
}
int mirror(int i, int n) {
  bool odd;
  return mirror(i, n, odd);
}
