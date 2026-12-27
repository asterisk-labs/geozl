#include "pfor_capture.h"

#include "codecs/pfor/graph_pfor.h"
#include "codecs/pfor/pfor_check.h"
#include "common/endian.h"

#include "openzl/zl_errors.h"
#include "openzl/zl_input.h"
#include "openzl/zl_output.h"

#include <stdlib.h>
#include <string.h>

static ZL_Report capture_decoder(ZL_Decoder *decoder,
                                 const ZL_Input *inputs[]) {
  PforCapture *capture = (PforCapture *)ZL_Decoder_getOpaquePtr(decoder);
  CapturedPforFrame *frame = capture == NULL ? NULL : capture->current;
  const ZL_RBuffer header = ZL_Decoder_getCodecHeader(decoder);

  if (frame == NULL || frame->seen != 0 || inputs == NULL ||
      inputs[0] == NULL || header.start == NULL ||
      header.size != capture->headerSize ||
      ZL_Input_type(inputs[0]) != ZL_Type_serial ||
      ZL_Input_eltWidth(inputs[0]) != 1) {
    if (frame != NULL)
      frame->seen = -1;
    return ZL_returnError(ZL_ErrorCode_corruption);
  }

  // The outer frame already fixed the caller-owned output size. Check the
  // codec header before asking OpenZL to create its output stream.
  const uint8_t *bytes = header.start;
  const uint64_t count = geozl_ld_le64(bytes);
  const size_t elementBytes = bytes[8];
  if (count == 0 || !geozl_pfor_width_ok(elementBytes) ||
      count > SIZE_MAX / elementBytes ||
      (size_t)count * elementBytes != capture->destinationCapacity) {
    frame->seen = -1;
    return ZL_returnError(ZL_ErrorCode_corruption);
  }

  const size_t payloadSize = ZL_Input_contentSize(inputs[0]);
  const size_t paddedSize = payloadSize <= SIZE_MAX - 15
                                ? (payloadSize + 15) & ~(size_t)15
                                : SIZE_MAX;
  const uint8_t *payload = ZL_Input_ptr(inputs[0]);
  if (payloadSize != 0 && payload == NULL) {
    frame->seen = -1;
    return ZL_returnError(ZL_ErrorCode_allocation);
  }
  // An earlier codec, such as zstd, can expand the payload past its slot.
  if (paddedSize > capture->payloadCapacity) {
    frame->seen = 2;
    return ZL_returnError(ZL_ErrorCode_graph_invalid);
  }

  memcpy(frame->header, header.start, header.size);
  if (payloadSize != 0)
    memcpy(capture->payload, payload, payloadSize);
  if (paddedSize != payloadSize)
    memset(capture->payload + payloadSize, 0, paddedSize - payloadSize);
  frame->payloadSize = payloadSize;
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

PforCapture *pfor_capture_create(const ZL_TypedDecoderDesc *decoder,
                                 size_t headerSize, int verifyChecksums) {
  if (headerSize < PFOR_HEADER_SIZE || headerSize > PFOR_CAPTURE_MAX_HEADER)
    return NULL;
  PforCapture *capture = calloc(1, sizeof(*capture));
  if (capture == NULL)
    return NULL;
  capture->headerSize = headerSize;
  capture->dctx = ZL_DCtx_create();
  if (capture->dctx == NULL) {
    pfor_capture_destroy(capture);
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
    pfor_capture_destroy(capture);
    return NULL;
  }
  return capture;
}

void pfor_capture_destroy(void *opaque) {
  PforCapture *capture = opaque;
  if (capture == NULL)
    return;
  ZL_DCtx_free(capture->dctx);
  free(capture);
}

PforCaptureResult pfor_capture_frame(PforCapture *capture,
                                     CapturedPforFrame *frame, uint8_t *payload,
                                     size_t payloadCapacity, void *dst,
                                     size_t dstCapacity, const void *src,
                                     size_t srcSize) {
  if (capture == NULL || frame == NULL || payload == NULL || dst == NULL ||
      src == NULL)
    return PFOR_CAPTURE_ERROR;

  *frame = (CapturedPforFrame){0};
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
    return PFOR_CAPTURE_CODEC;
  return frame->seen == 0 || frame->seen == 2 ? PFOR_CAPTURE_FALLBACK
                                              : PFOR_CAPTURE_ERROR;
}

GeozlGpuCapture pfor_capture_job_frame(PforCapture *capture,
                                       const GeozlGpuJob *job, size_t i,
                                       void *scratch,
                                       CapturedPforFrame *captured,
                                       PforGpuFrame *frame) {
  const GeozlGpuJobFrame *source = &job->frames[i];
  const PforCaptureResult result = pfor_capture_frame(
      capture, captured, job->payload + source->payloadOffset,
      source->payloadCapacity, scratch, source->frame->decodedBytes,
      source->frame->data, source->frame->size);
  if (result != PFOR_CAPTURE_CODEC)
    return result == PFOR_CAPTURE_FALLBACK ? GEOZL_GPU_CAPTURE_HOST
                                           : GEOZL_GPU_CAPTURE_INVALID;
  // Capture checked the count against the decoded size.
  if (captured->header[8] != job->elementBytes)
    return GEOZL_GPU_CAPTURE_HOST;
  const size_t count = source->frame->decodedBytes / job->elementBytes;
  *frame = (PforGpuFrame){
      .shape = {source->outputBase, count, count, 1},
      .payloadOffset = source->payloadOffset,
      .payloadSize = captured->payloadSize,
  };
  return GEOZL_GPU_CAPTURE_DEVICE;
}
