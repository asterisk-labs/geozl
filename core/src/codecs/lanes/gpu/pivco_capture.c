#include "pivco_capture.h"

#include "codecs/lanes/graph_lanes.h"
#include "codecs/lanes/pivco_lanes.h"
#include "common/endian.h"

#include "openzl/zl_errors.h"
#include "openzl/zl_input.h"
#include "openzl/zl_output.h"

#include <stdlib.h>
#include <string.h>

static ZL_Report capture_decoder(ZL_Decoder *decoder,
                                 const ZL_Input *inputs[]) {
  PivcoCapture *capture = (PivcoCapture *)ZL_Decoder_getOpaquePtr(decoder);
  CapturedFrame *frame = capture == NULL ? NULL : capture->current;
  const ZL_RBuffer header = ZL_Decoder_getCodecHeader(decoder);

  if (frame == NULL || frame->seen != 0 || inputs == NULL ||
      inputs[0] == NULL || inputs[1] == NULL || header.start == NULL ||
      header.size < capture->fixedHeader ||
      ZL_Input_type(inputs[0]) != ZL_Type_numeric ||
      ZL_Input_eltWidth(inputs[0]) != 1 ||
      ZL_Input_type(inputs[1]) != ZL_Type_serial ||
      ZL_Input_eltWidth(inputs[1]) != 1) {
    if (frame != NULL)
      frame->seen = -1;
    return ZL_returnError(ZL_ErrorCode_corruption);
  }

  // The outer frame already fixed the caller-owned output size. Check the
  // codec header before asking OpenZL to create its output stream.
  const uint8_t *bytes = header.start;
  const uint64_t count = geozl_ld_le64(bytes);
  const size_t elementBytes = bytes[8];
  if (!geozl_pivco_lanes_width_ok(elementBytes) ||
      header.size !=
          capture->fixedHeader + elementBytes * GEOZL_PIVCO_LANE_HEADER_SIZE ||
      count == 0 || count > SIZE_MAX / elementBytes ||
      !geozl_pivco_lanes_size_ok((size_t)count, elementBytes) ||
      (size_t)count * elementBytes != capture->destinationCapacity) {
    frame->seen = -1;
    return ZL_returnError(ZL_ErrorCode_corruption);
  }

  const size_t weightsSize = ZL_Input_contentSize(inputs[0]);
  const size_t bitsSize = ZL_Input_contentSize(inputs[1]);
  const size_t paddedBitsSize =
      bitsSize <= SIZE_MAX - 15 ? (bitsSize + 15) & ~(size_t)15 : SIZE_MAX;
  const uint8_t *weights = ZL_Input_ptr(inputs[0]);
  const uint8_t *bits = ZL_Input_ptr(inputs[1]);
  if (header.size > sizeof(frame->header) ||
      weightsSize > sizeof(frame->weights) ||
      (weightsSize != 0 && weights == NULL) ||
      (bitsSize != 0 && bits == NULL)) {
    frame->seen = -1;
    return ZL_returnError(ZL_ErrorCode_allocation);
  }
  // An earlier codec, such as zstd, can expand the bits past their slot.
  if (paddedBitsSize > capture->payloadCapacity) {
    frame->seen = 2;
    return ZL_returnError(ZL_ErrorCode_graph_invalid);
  }

  memcpy(frame->header, bytes, header.size);
  if (weightsSize != 0)
    memcpy(frame->weights, weights, weightsSize);
  if (bitsSize != 0)
    memcpy(capture->payload, bits, bitsSize);
  if (paddedBitsSize != bitsSize)
    memset(capture->payload + bitsSize, 0, paddedBitsSize - bitsSize);
  frame->headerSize = header.size;
  frame->fixedHeader = capture->fixedHeader;
  frame->weightsSize = weightsSize;
  frame->bitsSize = bitsSize;
  frame->seen = 1;

  ZL_Output *output =
      ZL_Decoder_create1OutStream(decoder, (size_t)count, elementBytes);
  if (output == NULL) {
    frame->seen = -1;
    return ZL_returnError(ZL_ErrorCode_allocation);
  }
  // A root codec writes into the caller's destination. A different pointer
  // means another codec still has to consume this output on the CPU.
  if (ZL_Output_ptr(output) != capture->destination) {
    frame->seen = 2;
    return ZL_returnError(ZL_ErrorCode_graph_invalid);
  }
  return ZL_returnError(ZL_ErrorCode_temporaryLibraryLimitation);
}

PivcoCapture *pivco_capture_create(const ZL_TypedDecoderDesc *decoder,
                                   size_t fixedHeader, int verifyChecksums) {
  if (fixedHeader < LANES_HEADER_FIXED ||
      fixedHeader > PIVCO_CAPTURE_MAX_HEADER)
    return NULL;
  PivcoCapture *capture = calloc(1, sizeof(*capture));
  if (capture == NULL)
    return NULL;
  capture->fixedHeader = fixedHeader;
  capture->dctx = ZL_DCtx_create();
  if (capture->dctx == NULL) {
    pivco_capture_destroy(capture);
    return NULL;
  }

  ZL_TypedDecoderDesc desc = *decoder;
  desc.transform_f = capture_decoder;
  desc.opaque.ptr = capture;
  ZL_Report report = ZL_DCtx_registerTypedDecoder(capture->dctx, &desc);
  if (!ZL_isError(report))
    report = ZL_DCtx_setParameter(capture->dctx, ZL_DParam_stickyParameters, 1);
  if (!ZL_isError(report))
    report = ZL_DCtx_setParameter(
        capture->dctx, ZL_DParam_checkCompressedChecksum,
        verifyChecksums ? ZL_TernaryParam_enable : ZL_TernaryParam_disable);
  if (ZL_isError(report)) {
    pivco_capture_destroy(capture);
    return NULL;
  }
  return capture;
}

void pivco_capture_destroy(void *opaque) {
  PivcoCapture *capture = opaque;
  if (capture == NULL)
    return;
  ZL_DCtx_free(capture->dctx);
  free(capture);
}

PivcoCaptureResult pivco_capture_frame(PivcoCapture *capture,
                                       CapturedFrame *frame, uint8_t *payload,
                                       size_t payloadCapacity, void *dst,
                                       size_t dstCapacity, const void *src,
                                       size_t srcSize) {
  if (capture == NULL || frame == NULL || payload == NULL || dst == NULL ||
      src == NULL)
    return PIVCO_CAPTURE_ERROR;

  *frame = (CapturedFrame){0};
  capture->current = frame;
  capture->payload = payload;
  capture->payloadCapacity = payloadCapacity;
  capture->destination = dst;
  capture->destinationCapacity = dstCapacity;
  ZL_OutputInfo outputInfo;
  const ZL_Report report = ZL_DCtx_decompressTyped(
      capture->dctx, &outputInfo, dst, dstCapacity, src, srcSize);
  capture->current = NULL;
  if (frame->seen == 1 && ZL_isError(report) &&
      ZL_errorCode(report) == ZL_ErrorCode_temporaryLibraryLimitation)
    return PIVCO_CAPTURE_CODEC;
  return frame->seen == 0 || frame->seen == 2 ? PIVCO_CAPTURE_FALLBACK
                                              : PIVCO_CAPTURE_ERROR;
}
