// Comes before every file of the watched codec, in place of decode/tables.h.
// The tables are variables here, so train.py can try new ones without building
// the codec again.

#ifndef GEOZL_WAVELET_DECODE_TABLES_H
#define GEOZL_WAVELET_DECODE_TABLES_H

#include <stdint.h>

#define WVT_LOW 256
#define WVT_SIGN_TAPS 21

extern uint16_t wvt_freq[320][16], wvt_flag[64], wvt_scale[8][16];
extern uint16_t wvt_inverse[64], wvt_right[32];
extern uint32_t wvt_weight[10][29];
extern int8_t wvt_sign[4][3][21], wvt_offset[2][16][3];
extern int8_t wvt_filter[2][3][8][24];

#endif // GEOZL_WAVELET_DECODE_TABLES_H
