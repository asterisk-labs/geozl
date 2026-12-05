// Which tiles are decoded together and in which order. The tiles of all the
// frames go in rounds, as many in each one as fit on the device, and a round
// runs in steps, so that every tile comes after those that predict it.

#ifndef GEOZL_GPU_WAVELET_PLAN_H
#define GEOZL_GPU_WAVELET_PLAN_H

#include "wavelet_frame.h"

#include "runtime/host_alloc.h"

#include <stddef.h>
#include <stdint.h>

// The kernels in the order in which they run, as in wavelet.slang
enum {
  WAVELET_GPU_UNPACK,
  WAVELET_GPU_DEQUANTIZE,
  WAVELET_GPU_SYNTH_COARSE, // up to depth 3
  WAVELET_GPU_SYNTH_2,
  WAVELET_GPU_SYNTH_1,
  WAVELET_GPU_SYNTH_0,
  WAVELET_GPU_FILTER_OWN,
  WAVELET_GPU_REDUCE,
  WAVELET_GPU_MIX,
  WAVELET_GPU_ALIGN_COLS,
  WAVELET_GPU_ALIGN_ROWS,
  WAVELET_GPU_STORE,
  WAVELET_GPU_KERNELS
};

// A job is what a group of threads does, in one word.
//
//   bits  0 to 15  the tile in its round
//   bits 16 to 19  the component, the reference or the band
//   bits 20 to 30  the part, 128 columns, 64 rows or 4096 pixels
//   bit  31        only the pixels without data
//
// wavelet_tile.slang takes it apart.
#define WAVELET_GPU_PART 4096 // pixels

// The status of a round begins with the number of its strips. Then it has a
// word for each strip, GOOD once it was read to its end, and after them the id
// of the frame of each strip, which only the CPU reads.
#define WAVELET_GPU_GOOD 64

// How much is on the device at the same time, in bytes. A tile that needs more
// is decoded alone.
typedef struct {
  size_t levels;  // of the levels, which do best all together
  size_t samples; // of everything after them
  unsigned parts; // of a strip in one dispatch. It has 4 for each component,
                  // its three finest subbands and all that is coarser.
} WaveletGpuLimits;

// Tiles whose levels are on the device at once. They follow each other in the
// frames, so one piece of the payload has them all. The round then puts first
// those that predict others.
typedef struct {
  size_t firstTile;             // among those of all the frames
  size_t payload, payloadBytes; // of the job, from a multiple of 256
  // Its arrays share a piece of the memory of the plan, with room for one more
  // tile at the end. The kernels see all of the piece as an array of each type.
  // That is why arrays says at which element of its type an array begins, and
  // the offsets in a tile count from the beginning of the piece too.
  size_t memory, bytes;
  size_t arrays[WAVELET_GPU_ARRAYS], count[WAVELET_GPU_ARRAYS];
  size_t status;                        // in the memory of the plan
  size_t pairs, lows, samples, reduced; // of the arrays that the kernels fill
  size_t turns; // times that unpack runs until the strips are read
} WaveletGpuRound;

// One batch of kernels over the tiles of a round. It reads their strips, or it
// takes some tiles from levels to components and some from there to the output,
// or it writes the zeros of the pixels without data.
typedef struct {
  size_t round;
  size_t firstTile, tileCount; // it takes only some of these
  int synth;                   // whether it makes their components
  int generation;              // of the ones that go to the output
  int payload, holes;          // whether it reads the payload or the holes
  size_t turns;                // times that unpack runs in it
  size_t groups[WAVELET_GPU_KERNELS]; // strips for unpack and dequantize, jobs
                                      // for the others
  // Its words in the memory of the plan. The one at the number of a kernel says
  // where its jobs begin, or for unpack and dequantize their first strip.
  size_t jobs, jobCount;
} WaveletGpuStep;

typedef struct {
  WaveletGpuRound *rounds;
  WaveletGpuStep *steps; // in the order in which they run
  size_t roundCount, stepCount;
  uint8_t *memory;
  size_t bytes;
  int borrowed; // memory belongs to the allocator the plan was built with
} WaveletGpuPlan;

// Returns nonzero when there is no memory.
int wavelet_gpu_plan_build(WaveletGpuPlan *plan, const WaveletGpuFrame frames[],
                           size_t frameCount, const WaveletGpuLimits *limits,
                           const GeozlGpuHostAlloc *alloc);
void wavelet_gpu_plan_free(WaveletGpuPlan *plan);

#endif // GEOZL_GPU_WAVELET_PLAN_H
