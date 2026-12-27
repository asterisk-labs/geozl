#ifndef GEOZL_GPU_PIVCO_CAPTURE_H
#define GEOZL_GPU_PIVCO_CAPTURE_H

#include "openzl/codecs/pivco_huffman/common_pivco_kernel.h"
#include "openzl/zl_decompress.h"
#include "openzl/zl_dtransform.h"

#include <stddef.h>
#include <stdint.h>

// Runs OpenZL up to the last codec of a frame and copies what that codec would
// read, for a codec whose inputs are the Huffman weights and the bits of its
// byte lanes. Its header starts with the element count and width and is
// fixedHeader bytes long before the lane headers.

#define PIVCO_CAPTURE_MAX_HEADER 96

typedef struct {
  uint8_t header[PIVCO_CAPTURE_MAX_HEADER];
  size_t headerSize;
  size_t fixedHeader;
  uint8_t weights[8 * ZL_PIVCO_MAX_SYMBOLS];
  size_t weightsSize;
  size_t bitsOffset; // in the payload of the whole batch
  size_t bitsSize;
  // 0 before the codec, 1 at the root, 2 when another host transform follows,
  // and -1 for invalid codec metadata.
  int seen;
} CapturedFrame;

typedef enum {
  PIVCO_CAPTURE_ERROR = -1,
  PIVCO_CAPTURE_CODEC = 0,
  PIVCO_CAPTURE_FALLBACK = 1,
} PivcoCaptureResult;

typedef struct {
  ZL_DCtx *dctx;
  size_t fixedHeader;
  // The frame being captured.
  CapturedFrame *current;
  uint8_t *payload;
  size_t payloadCapacity;
  void *destination;
  size_t destinationCapacity;
} PivcoCapture;

// decoder describes the codec to stop at. Without verification the compressed
// checksum is skipped as on the host. Returns NULL on failure.
PivcoCapture *pivco_capture_create(const ZL_TypedDecoderDesc *decoder,
                                   size_t fixedHeader, int verifyChecksums);
void pivco_capture_destroy(void *capture);
// Copies the bits to payload and clears it up to the next multiple of 16.
PivcoCaptureResult pivco_capture_frame(PivcoCapture *capture,
                                       CapturedFrame *frame, uint8_t *payload,
                                       size_t payloadCapacity, void *dst,
                                       size_t dstCapacity, const void *src,
                                       size_t srcSize);

#endif // GEOZL_GPU_PIVCO_CAPTURE_H
