// Takes a wavelet frame out of OpenZL for the GPU. OpenZL decodes what comes
// before the codec, and a decoder that only reads the headers of the tiles
// stands here for the real one.

#ifndef GEOZL_GPU_WAVELET_CAPTURE_H
#define GEOZL_GPU_WAVELET_CAPTURE_H

#include "wavelet_frame.h"

#include "runtime/codec.h"

// Without verification the compressed checksum is skipped as on the host.
// Returns NULL on failure.
void *wavelet_capture_create(int verifyChecksums);
void wavelet_capture_destroy(void *capture);

// Reads the tiles of frame i of a job and copies their strips to its payload
// slot. scratch has room for the decoded frame and nothing is written there.
GeozlGpuCapture wavelet_capture_job_frame(void *capture, const GeozlGpuJob *job,
                                          size_t i, void *scratch,
                                          WaveletGpuFrame *frame);

#endif // GEOZL_GPU_WAVELET_CAPTURE_H
