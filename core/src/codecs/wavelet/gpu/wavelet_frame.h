// The tiles of a frame as the kernels of wavelet.slang need them. The CPU reads
// the header of a coded tile and copies its strips, where the GPU starts. Of a
// stored tile it copies the pixels.

#ifndef GEOZL_GPU_WAVELET_FRAME_H
#define GEOZL_GPU_WAVELET_FRAME_H

#include "codecs/wavelet/layout.h"

#include <stddef.h>
#include <stdint.h>

// ---- what the kernels read

// GpuWaveletTile, GpuWaveletStrip and GpuWaveletRef have the same bytes as the
// structs of wavelet_tile.slang and wavelet.slang, where an array of arrays is
// a single long one.
//
// A field that says where something begins is an index into the array that its
// comment names. The names in capitals are those of the enum of arrays below.
// The kernels fill the others. levels has pairs of levels, and contexts, an
// array beside it, has theirs at the same index. lows has the values of the low
// band, samples what they become and reduced the references on the grid of a
// tile. output has the pixels of all the frames.

// wv_tile of ../decode/tile.h has the fields of the same name as the header of
// a tile brings them.
typedef struct {
  int32_t bands, components, classes, depths;
  int32_t paddedRows, paddedCols; // pixels, up to a multiple of 64
  int32_t rows, cols;             // the pixels that are in the tensor

  // From levels to components. samples begins with the full size, first for the
  // components and in an aligned tile later for its bands.
  uint32_t coefs;         // samples, coefficients of all the depths, and once
                          // they are used what the filters of the tile make
  uint32_t depthStart[8]; // samples, by depth, the components at that size
  uint8_t scale[8][22];   // by component and subband, 0 when it has no levels.
                          // The kernels read them four at a time.
  uint32_t highStep[14];  // by 2 * depth, and 1 more for HH, what a level is
                          // multiplied by in 16 bits and above them the shift
  uint32_t lowStep, lowShift; // the same for the low band, with more bits
  uint32_t classMix; // MATRICES, 2 rows for each component, first the classes
                     // for depths 1 and 2 and then those for depth 0. NONE
                     // without them
  uint32_t classMap; // MAPS, the class of each 16 x 16 pixels
  uint32_t cloudHeight;  // MAPS, the height of each 64 x 64 pixels
  int32_t limits[3][8];  // by depth, 7 limits of the activity, and then what
                         // half of the taps are clipped to
  uint32_t filtered[3];  // by depth, a bit for each component with a filter
  uint32_t ownFilter[8]; // by component, the filter that the tile brings. Bits
                         // 0 to 3 have for how many activities, 0 without a
                         // filter, 4 to 7 how many other components it looks
                         // at, the next 12 which ones, 4 bits each, and from
                         // 20 on its first row of taps among those of the tile
  uint32_t ownTaps;      // TAPS, 9 for each row, which are the taps of an
                         // activity

  // From components to bands
  uint32_t mix;       // MATRICES, 2 rows for each band
  int32_t mean[8];    // by band, in samples
  int32_t pixelShift; // a pixel is 2^pixelShift samples
  int32_t minPixel, maxPixel;
  int32_t aligned;       // the encoder lined up the clouds of its bands
  int32_t passes[8][2];  // by band, how many undo that down the columns and
                         // along the rows
  int32_t shift[8][2];   // of one pass, at height 8 in 2^-13 pixels
  uint32_t refs, window; // references, and side of the square of pixels that
                         // each one has around a pixel
  uint32_t firstRef;     // REFS
  uint32_t refWeights;   // WEIGHTS, window x window for each reference
  uint32_t reduced;      // reduced, its references one after the other

  // To the output
  uint32_t kind;     // WAVELET_GPU_CODED, STORED or EMPTY
  uint32_t stored;   // the payload in 16 bits, the pixels of a stored tile, one
                     // band after the other
  uint32_t holes;    // HOLES, a bit for each pixel of each band, from the
                     // lowest one on. NONE without holes
  int32_t repeat;    // samples of the tensor for a pixel along an axis
  int32_t top, left; // row and column of the tensor where the first pixel
                     // begins, which can be before the border
  int32_t tensorRows, tensorCols;
  uint32_t plane[8]; // output, by band
} GpuWaveletTile;

_Static_assert(offsetof(GpuWaveletTile, scale) == 4 * (8 + 1 + 8),
               "scales_of in wavelet_webgpu.slang reads the scales there");

typedef struct {
  uint32_t word, bytes, lanes; // the payload in 32 bits, its rANS stream there
                               // and the lanes of it
  // As in its tile, but with at most 128 columns
  uint32_t components, rows, cols, depths;
  uint32_t pair;        // levels, in pairs of columns, and contexts too
  uint32_t low;         // lows, its first value
  uint32_t tile, index; // its tile in the round and which strip of it
  uint32_t parts;       // that a dispatch reads, a component has 4
} GpuWaveletStrip;

typedef struct {
  uint32_t plane;     // output
  int32_t stride;     // samples of a row of the tensor
  int32_t rows, cols; // pixels of the reference
  int32_t repeat;     // samples of the tensor for one along an axis
  int32_t top, left; // row and column of the tensor of the first one, 0 or less
  int32_t ratio;     // pixels of the reference for one of the tile
  int32_t centerRow, centerCol; // of the first reduced pixel, in halves of a
                                // pixel of the reference
  uint32_t reduced;             // reduced, its first pixel
  int32_t reducedRows, reducedCols; // of the tile and half a window around it
} GpuWaveletRef;

#define WAVELET_GPU_NONE UINT32_MAX // an array that a tile does not have
#define WAVELET_GPU_MAX_TILES 65536 // a job has 16 bits for the tile

enum { WAVELET_GPU_CODED, WAVELET_GPU_STORED, WAVELET_GPU_EMPTY };

// Arrays that the CPU fills for the kernels, in the order of wavelet.slang
enum {
  WAVELET_GPU_TILES,    // GpuWaveletTile
  WAVELET_GPU_STRIPS,   // GpuWaveletStrip
  WAVELET_GPU_MATRICES, // int32_t[4]
  WAVELET_GPU_TAPS,     // uint32_t, four taps in each
  WAVELET_GPU_MAPS,     // uint8_t
  WAVELET_GPU_REFS,     // GpuWaveletRef
  WAVELET_GPU_WEIGHTS,  // int16_t[8], one for each band. The kernels see two
                        // in a word, the first one in its low half.
  WAVELET_GPU_HOLES,    // uint32_t
  WAVELET_GPU_ARRAYS
};
extern const size_t wavelet_gpu_widths[WAVELET_GPU_ARRAYS]; // bytes of one

// ---- frames

// A tile with its part of those arrays. Everything in them begins at 0, until
// the plan joins them with the ones of other tiles.
typedef struct {
  void *arrays[WAVELET_GPU_ARRAYS];
  size_t count[WAVELET_GPU_ARRAYS];
  size_t word, words; // of the payload, where the frame begins at word 0
  size_t pairs, lows; // elements of levels and of lows
  size_t samples, reduced;
  int generation; // 0, or one more than the last tiles that predict it
} WaveletGpuTile;

typedef struct {
  WaveletGpuTile *tiles; // in the order of the frame
  size_t count;
  // The plan needs these too.
  size_t payloadOffset; // byte of the payload of the job where it begins
  size_t outputBase;    // its first sample in the output
  uint32_t id;          // for errors
} WaveletGpuFrame;

// Reads all the tiles of a frame and copies what the kernels read of its
// payload to out, which has room for size bytes. Returns nonzero when the CPU
// has to decode the frame, because it is damaged, needs wider sums or has too
// many tiles, or when there is no memory.
int wavelet_gpu_frame_read(WaveletGpuFrame *frame, const wavelet_layout *layout,
                           const uint8_t *payload, size_t size, uint32_t *out,
                           size_t threads);
void wavelet_gpu_frame_free(WaveletGpuFrame *frame);

#endif // GEOZL_GPU_WAVELET_FRAME_H
