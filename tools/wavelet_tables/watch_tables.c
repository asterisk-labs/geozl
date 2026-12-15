// The numbers that the tables of watch_tables.h begin with, the ones of the
// codec. Its file is read again without static and const.

#include "watch_tables.h"

#undef GEOZL_WAVELET_DECODE_TABLES_H
#undef WVT_LOW
#undef WVT_SIGN_TAPS
#define static
#define const
#include "codecs/wavelet/decode/tables.h"
