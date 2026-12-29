#include "wavelet_capture.h"

#include "geozl/ctids.h"

#include "codecs/wavelet/decode_wavelet_binding.h"

#include "openzl/zl_decompress.h"
#include "openzl/zl_errors.h"
#include "openzl/zl_input.h"
#include "openzl/zl_output.h"

#include <stdlib.h>

typedef struct {
  ZL_DCtx *dctx;
  // The frame being captured
  const GeozlGpuJob *job;
  size_t index;
  const void *destination;
  WaveletGpuFrame *frame;
  GeozlGpuCapture result;
} WaveletCapture;

static ZL_Report capture_decoder(ZL_Decoder *decoder,
                                 const ZL_Input *inputs[]) {
  WaveletCapture *c = (WaveletCapture *)ZL_Decoder_getOpaquePtr(decoder);
  const GeozlGpuJobFrame *source = &c->job->frames[c->index];
  const size_t decodedBytes = source->frame->decodedBytes;
  const ZL_RBuffer header = ZL_Decoder_getCodecHeader(decoder);
  const ZL_Input *in = inputs[0];
  wavelet_layout layout;

  // The outer frame already fixed the size of the output. The header has to
  // agree with it before OpenZL makes that output.
  if (header.start == NULL || ZL_Input_type(in) != ZL_Type_serial ||
      ZL_Input_eltWidth(in) != 1 ||
      wavelet_layout_read(&layout, header.start, header.size) != 0 ||
      2 * (size_t)layout.planes * (size_t)layout.rows * (size_t)layout.cols !=
          decodedBytes) {
    c->result = GEOZL_GPU_CAPTURE_INVALID;
    return ZL_returnError(ZL_ErrorCode_corruption);
  }
  // The kernels write what the tiles have. And only the last codec writes into
  // the caller's destination, while one before it can expand the payload past
  // its slot.
  const ZL_Output *output =
      ZL_Decoder_create1OutStream(decoder, decodedBytes / 2, 2);
  const size_t size = ZL_Input_contentSize(in);
  void *slot = c->job->payload + source->payloadOffset;
  if (wavelet_is_plain(&layout) && output != NULL &&
      ZL_Output_constPtr(output) == c->destination &&
      ZL_Input_ptr(in) != NULL && size <= source->payloadCapacity &&
      wavelet_gpu_frame_read(c->frame, &layout, ZL_Input_ptr(in), size, slot,
                             c->job->threads / c->job->frameCount) == 0)
    c->result = GEOZL_GPU_CAPTURE_DEVICE;
  // Any error stops OpenZL here, so nothing is decoded.
  return ZL_returnError(ZL_ErrorCode_temporaryLibraryLimitation);
}

void *wavelet_capture_create(int verifyChecksums) {
  WaveletCapture *capture = calloc(1, sizeof(*capture));
  if (capture == NULL)
    return NULL;
  ZL_TypedDecoderDesc desc = DI_WAVELET(GEOZL_CTID_WAVELET);
  desc.transform_f = capture_decoder;
  desc.opaque.ptr = capture;
  capture->dctx = ZL_DCtx_create();
  if (capture->dctx == NULL ||
      ZL_isError(ZL_DCtx_registerTypedDecoder(capture->dctx, &desc)) ||
      ZL_isError(
          ZL_DCtx_setParameter(capture->dctx, ZL_DParam_stickyParameters, 1)) ||
      ZL_isError(
          ZL_DCtx_setParameter(capture->dctx, ZL_DParam_checkCompressedChecksum,
                               verifyChecksums ? ZL_TernaryParam_enable
                                               : ZL_TernaryParam_disable))) {
    wavelet_capture_destroy(capture);
    return NULL;
  }
  return capture;
}

void wavelet_capture_destroy(void *opaque) {
  WaveletCapture *capture = opaque;
  if (capture == NULL)
    return;
  ZL_DCtx_free(capture->dctx);
  free(capture);
}

GeozlGpuCapture wavelet_capture_job_frame(void *opaque, const GeozlGpuJob *job,
                                          size_t i, void *scratch,
                                          WaveletGpuFrame *frame) {
  WaveletCapture *capture = opaque;
  const GeozlGpuFrame *source = job->frames[i].frame;
  ZL_OutputInfo info;
  capture->job = job;
  capture->index = i;
  capture->destination = scratch;
  capture->frame = frame;
  capture->result = GEOZL_GPU_CAPTURE_HOST;
  (void)ZL_DCtx_decompressTyped(capture->dctx, &info, scratch,
                                source->decodedBytes, source->data,
                                source->size);
  return capture->result;
}
