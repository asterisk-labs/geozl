// What the files of the watched encoder share, see watch.c.

#ifndef GEOZL_WAVELET_WATCH_H
#define GEOZL_WAVELET_WATCH_H

#include "codecs/wavelet/encode/encoder.h"

#define WATCH_KINDS 3      // the first component, the second and the others
#define WATCH_ACTIVITIES 8 // of a sample
#define WATCH_TAPS 25      // the last one is the error

// Adds the products of what the taps of a constant filter multiply, and of the
// error that is left, to those of the activity of every sample. z is a
// component, target what it should be, and weight has 0 where nothing counts or
// is NULL. The error is in units of the samples that the filter sees.
void watch_filters(double (*sum)[WATCH_TAPS][WATCH_TAPS], const int32_t *z,
                   const float *target, const uint8_t *weight,
                   const wv_tile *tile, int depth);

#endif // GEOZL_WAVELET_WATCH_H
