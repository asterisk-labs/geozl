#ifndef GEOZL_GPU_CODEC_H
#define GEOZL_GPU_CODEC_H

#include "runtime.h"
#include "staging_arena.h"

#include "geozl/gpu.h"

#include <stddef.h>
#include <stdint.h>

// What the GPU decoder needs from a codec. Each gpu folder defines one
// GeozlGpuCodec, api/codec_list.h lists it and api/gpu_decode.c calls it.
//
// The decoder may ask needs_host before routing a frame. For each codec with
// device frames it calls begin, capture for each frame, build and end. It calls
// check once the kernels finish, which on CUDA and HIP is after the call.

// Kernels may read this far past the payload.
#define GEOZL_GPU_PAYLOAD_PADDING 64

// One frame in a job. The payload offset and capacity are in bytes, and
// outputBase is the first element of the frame in the output buffer.
typedef struct {
  const GeozlGpuFrame *frame;
  size_t slot; // index before host fallbacks remove frames
  size_t payloadOffset;
  size_t payloadCapacity;
  size_t outputBase;
} GeozlGpuJobFrame;

// One batch of a codec's program. The kernels can still be running after end,
// so what they read and status must be in staging. A codec with more batches
// links them with next in the order in which they run, up to a NULL, and frees
// them in end. They all get the same memory for the samples, as much as the
// largest resultBytes.
//
// output is the index of the buffer for the samples. A codec that also uses
// that memory as scratch sets temporary to an alias of it, and the others to
// -1. The decoder binds output to resultBytes of its own memory. When it binds
// the caller's target instead, temporary gets those resultBytes, and what a
// kernel writes in one of the two is not in the other.
typedef struct GeozlGpuWork {
  GeozlGpuBuffer *buffers;
  size_t bufferCount;
  const GeozlGpuDispatch *dispatches;
  size_t dispatchCount;
  int output;
  int temporary;
  size_t resultBytes;
  const uint32_t *status;
  const struct GeozlGpuWork *next;
} GeozlGpuWork;

// The device frames for one codec in a call. Frames sent to the host leave
// before build, and the remaining frames are packed in call order.
//
// build sets scratchBytes to the device memory that its batches share besides
// the output. A GEOZL_GPU_EXTERNAL buffer whose memory is NULL lies there, at
// its memoryOffset.
typedef struct {
  GeozlGpuBackendId backend;
  size_t elementBytes;
  size_t threads;
  GeozlGpuArena *staging;
  GeozlGpuJobFrame *frames;
  size_t *frameIds; // frame indices in the caller's array, for errors
  size_t frameCount;
  uint8_t *payload; // in staging, with GEOZL_GPU_PAYLOAD_PADDING bytes after it
  size_t payloadBytes;
  size_t outputBytes;
  size_t scratchBytes;
  void *state; // owned by the codec until end
  GeozlGpuWork work;
} GeozlGpuJob;

typedef enum {
  GEOZL_GPU_CAPTURE_DEVICE,
  GEOZL_GPU_CAPTURE_HOST,
  GEOZL_GPU_CAPTURE_INVALID,
} GeozlGpuCapture;

typedef struct {
  const char *program; // module name without its element width
  uint32_t ctid;
  const char *const *kernels;
  size_t kernelCount;
  unsigned widths; // bitwise OR of supported element widths

  // Optional. Return nonzero only for valid frames the kernels cannot handle.
  // Let capture reject a header that disagrees with its frame.
  int (*needs_host)(const uint8_t *header, size_t headerSize,
                    size_t elementBytes, size_t decodedBytes,
                    GeozlGpuBackendId backend);
  // Each host thread keeps one reader per codec across its frames.
  void *(*reader_create)(int verifyChecksums);
  void (*reader_destroy)(void *reader);
  // begin sets state. end frees it even if begin failed after setting it.
  int (*begin)(GeozlGpuJob *job);
  void (*end)(GeozlGpuJob *job);
  // Copies the compressed bytes of frame i into its payload slot. Threads may
  // call it for different frames at once. scratch has room for one decoded
  // frame.
  GeozlGpuCapture (*capture)(GeozlGpuJob *job, size_t i, void *reader,
                             void *scratch);
  // Plans the frames still on the device and sets work.
  int (*build)(GeozlGpuJob *job, char *error, size_t errorCapacity);
  // Optional. Checks the status of each batch that has one, after the kernels
  // of all of them finish.
  int (*check)(const uint32_t *status, char *error, size_t errorCapacity);
} GeozlGpuCodec;

// The first buffers of a codec program that starts with payload.slang and
// samples.slang. The codec's own buffers follow from GEOZL_GPU_OWN_BUFFERS.
enum {
  GEOZL_GPU_PAYLOAD,
  GEOZL_GPU_OUTPUT,
  GEOZL_GPU_OUTPUT_BYTES, // the output as bytes
  GEOZL_GPU_OWN_BUFFERS,
};

// Fills those buffers from a job and clears the payload padding. resultBytes is
// the size of the output, at least job->outputBytes.
int geozl_gpu_job_buffers(const GeozlGpuJob *job, size_t resultBytes,
                          GeozlGpuBuffer buffers[], char *error,
                          size_t errorCapacity);

// Appends a dispatch of 128 threads per group. dispatches holds
// GEOZL_GPU_MAX_KERNELS.
int geozl_gpu_dispatch_add(GeozlGpuDispatch dispatches[], size_t *count,
                           unsigned kernel, size_t groupsX, size_t groupsY,
                           char *error, size_t errorCapacity);

#endif // GEOZL_GPU_CODEC_H
