// What train.py needs to fit the constant filters. A filter adds a weighted sum
// of differences between a sample and its neighbours, with other weights for
// every activity. The products of these differences with each other and with
// the error that is left are all that least squares needs.

#include "watch.h"

#include "codecs/wavelet/decode/filter.h"

#include <stdlib.h>

static int mirror(int i, int n) {
  return i < 0 ? -i : i < n ? i : 2 * n - 2 - i;
}

// The samples as the filter sees them, without their lowest bits, and with
// mirrors at the borders. The first one is at p.
static void round_samples(int32_t *p, const int32_t *z, int rows, int cols,
                          int shift) {
  const int32_t half = shift > 0 ? 1 << (shift - 1) : 0;
  for (int y = -WV_FILTER_REACH; y < rows + WV_FILTER_REACH; ++y)
    for (int x = -WV_FILTER_REACH; x < cols + WV_FILTER_REACH; ++x)
      p[y * wv_filter_stride(cols) + x] =
          wv_wrap_add(z[mirror(y, rows) * cols + mirror(x, cols)], half) >>
          shift;
}

// What the 24 taps multiply at sample p, as own_taps() of decode/filter.c has
// it. Every pair of neighbours gives the sum of its two differences, and the
// same with both of them clipped.
static void find_features(float v[WATCH_TAPS], const int32_t *p,
                          const wv_filter_params *filter) {
  for (int i = 0; i < WV_FILTER_PAIRS; ++i) {
    const ptrdiff_t pair = filter->pairOffset[i];
    const int32_t a = wv_saturate16(wv_wrap_sub(p[pair], p[0]));
    const int32_t b = wv_saturate16(wv_wrap_sub(p[-pair], p[0]));
    v[i] = (float)wv_clip(a + b, INT16_MAX);
    v[WV_FILTER_PAIRS + i] =
        (float)(wv_clip(a, filter->tau) + wv_clip(b, filter->tau));
  }
}

static void add_products(double (*sum)[WATCH_TAPS], const float *v) {
  for (int i = 0; i < WATCH_TAPS; ++i)
    for (int j = 0; j < WATCH_TAPS; ++j)
      sum[i][j] += (double)(v[i] * v[j]);
}

void watch_filters(double (*sum)[WATCH_TAPS][WATCH_TAPS], const int32_t *z,
                   const float *target, const uint8_t *weight,
                   const wv_tile *tile, int depth) {
  const int rows = tile->paddedRows >> depth, cols = tile->paddedCols >> depth;
  const ptrdiff_t stride = wv_filter_stride(cols);
  int32_t *plane = malloc(wv_filter_plane_bytes(rows, cols));
  wv_filter_patch *patch = malloc(sizeof(*patch));
  wv_filter_params filter;
  if (plane == NULL || patch == NULL)
    abort();
  int32_t *first = plane + WV_FILTER_REACH * stride + WV_FILTER_EDGE;
  wv_filter_params_of(&filter, tile, depth, 0);
  round_samples(first, z, rows, cols, filter.shift);
  for (int top = 0; top < rows; top += WV_FILTER_PATCH)
    for (int left = 0; left < cols; left += WV_FILTER_PATCH) {
      const int32_t *p = first + top * stride + left;
      const int high = wv_min(rows - top, WV_FILTER_PATCH);
      const int wide = wv_min(cols - left, WV_FILTER_PATCH);
      wv_filter_patch_activities(patch, p, stride, high, wide, &filter);
      for (int y = 0; y < high; ++y)
        for (int x = 0; x < wide; ++x) {
          const size_t at =
              (size_t)(top + y) * (size_t)cols + (size_t)(left + x);
          const int activity = patch->activity[y * WV_FILTER_PATCH + x];
          float v[WATCH_TAPS];
          if (weight != NULL && weight[at] == 0)
            continue;
          find_features(v, p + y * stride + x, &filter);
          v[WATCH_TAPS - 1] =
              (target[at] - (float)z[at]) / (float)(1 << filter.shift);
          add_products(sum[activity], v);
        }
    }
  free(patch);
  free(plane);
}
