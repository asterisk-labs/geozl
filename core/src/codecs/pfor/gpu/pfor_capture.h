#ifndef GEOZL_GPU_PFOR_CAPTURE_H
#define GEOZL_GPU_PFOR_CAPTURE_H

#include "pfor_plan.h"
#include "runtime/codec.h"

#include "openzl/zl_decompress.h"
#include "openzl/zl_dtransform.h"

#include <stddef.h>
#include <stdint.h>

// Runs OpenZL up to the last codec of a frame and copies what that codec would
// read, for a codec with one serial input of PFOR blocks whose header starts
// like that of pfor.

#define PFOR_CAPTURE_MAX_HEADER 32

typedef struct {
  uint8_t header[PFOR_CAPTURE_MAX_HEADER];
  size_t payloadSize;
  // 0 before the codec, 1 at the root, 2 when another host transform follows,
  // and -1 for invalid codec metadata.
  int seen;
} CapturedPforFrame;

typedef enum {
  PFOR_CAPTURE_ERROR = -1,
  PFOR_CAPTURE_CODEC = 0,
  PFOR_CAPTURE_FALLBACK = 1,
} PforCaptureResult;

typedef struct {
  ZL_DCtx *dctx;
  size_t headerSize;
  // The frame being captured.
  CapturedPforFrame *current;
  uint8_t *payload;
  size_t payloadCapacity;
  void *destination;
  size_t destinationCapacity;
} PforCapture;

// decoder describes the codec to stop at. Without verification the compressed
// checksum is skipped as on the host. Returns NULL on failure.
PforCapture *pfor_capture_create(const ZL_TypedDecoderDesc *decoder,
                                 size_t headerSize, int verifyChecksums);
void pfor_capture_destroy(void *capture);
// Copies the blocks to payload and clears it up to the next multiple of 16.
PforCaptureResult pfor_capture_frame(PforCapture *capture,
                                     CapturedPforFrame *frame, uint8_t *payload,
                                     size_t payloadCapacity, void *dst,
                                     size_t dstCapacity, const void *src,
                                     size_t srcSize);

// Captures frame i of a job. On success, frame describes it as one row.
GeozlGpuCapture pfor_capture_job_frame(PforCapture *capture,
                                       const GeozlGpuJob *job, size_t i,
                                       void *scratch,
                                       CapturedPforFrame *captured,
                                       PforGpuFrame *frame);

#endif // GEOZL_GPU_PFOR_CAPTURE_H
