#include "codecs/pfor/gpu/pfor_capture.h"

#include "capture_frame_builder.h"

#include "codecs/pfor/decode_pfor_binding.h"
#include "codecs/planar_zigzag_pfor/decode_planar_zigzag_pfor_binding.h"
#include "common/endian.h"
#include "geozl/ctids.h"
#include "geozl/dtype.h"
#include "geozl/geozl.h"

#include "openzl/zl_compress.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern const GeozlGpuCodec geozl_planar_zigzag_pfor_gpu_codec;

enum { width = 8, planes = 2, count = width * 8 * planes, slot = 4096 };

static int fail(const char *message) {
  fprintf(stderr, "test_pfor_capture: %s\n", message);
  return 1;
}

static PforCapture *open_pfor(void) {
  const ZL_TypedDecoderDesc decoder = DI_PFOR(GEOZL_CTID_PFOR);
  return pfor_capture_create(&decoder, PFOR_HEADER_SIZE, 1);
}

static PforCapture *open_planar(void) {
  const ZL_TypedDecoderDesc decoder =
      DI_PLANAR_ZIGZAG_PFOR(GEOZL_CTID_PLANAR_ZIGZAG_PFOR);
  return pfor_capture_create(&decoder, PLANAR_ZIGZAG_PFOR_HEADER_SIZE, 1);
}

static size_t compress(const char *recipe, const uint16_t input[count],
                       uint8_t frame[slot]) {
  char error[512];
  geozl_2d_graph *graph = NULL;
  size_t size = 0;
  if (geozl_2d_graph_open_c(&graph, recipe, width, planes, NULL, GEOZL_DT_U16,
                            GEOZL_NODATA_NONE, 0, input, count,
                            sizeof(input[0]), error, sizeof(error)) != 0 ||
      geozl_2d_compress_graph_c(graph, input, count, frame, slot, &size, error,
                                sizeof(error)) != 0) {
    fprintf(stderr, "test_pfor_capture: %s: %s\n", recipe, error);
    size = 0;
  }
  geozl_2d_graph_close_c(graph);
  return size;
}

static size_t build(uint8_t frame[slot], size_t outputSize, uint32_t ctid,
                    const uint8_t *header, size_t headerSize,
                    size_t payloadSize) {
  const CaptureFramePlan plan = {
      .ctid = ctid,
      .header = header,
      .headerSize = headerSize,
      .outputCount = 1,
      .outputBytes = {payloadSize, 0},
  };
  return capture_test_build_frame(frame, slot, outputSize, &plan);
}

static PforCaptureResult capture_64(PforCapture *capture,
                                    CapturedPforFrame *captured,
                                    const uint8_t *frame, size_t size) {
  uint8_t payload[slot], output[64];
  return pfor_capture_frame(capture, captured, payload, slot, output,
                            sizeof(output), frame, size);
}

static int check_inconsistent_count(PforCapture *pfor) {
  uint8_t frame[slot];
  uint8_t header[PFOR_HEADER_SIZE] = {0};
  geozl_st_le64(header, 1024);
  header[8] = 1;
  const size_t size =
      build(frame, 64, GEOZL_CTID_PFOR, header, sizeof(header), 1);
  CapturedPforFrame captured;
  if (size == 0)
    return fail("could not build an inconsistent frame");
  if (capture_64(pfor, &captured, frame, size) != PFOR_CAPTURE_ERROR ||
      captured.seen != -1 || captured.payloadSize != 0)
    return fail("an inconsistent output size reached capture");
  return 0;
}

// The CTid names the codec, so a header of the other layout is corrupt.
static int check_swapped_header(PforCapture *pfor, PforCapture *planar) {
  uint8_t frame[slot];
  uint8_t header[PLANAR_ZIGZAG_PFOR_HEADER_SIZE] = {0};
  geozl_st_le64(header, 64);
  header[8] = 1;
  geozl_st_le32(header + 9, 8);
  geozl_st_le32(header + 13, 1);
  const struct {
    PforCapture *capture;
    uint32_t ctid;
    size_t headerSize;
  } cases[] = {
      {pfor, GEOZL_CTID_PFOR, PLANAR_ZIGZAG_PFOR_HEADER_SIZE},
      {planar, GEOZL_CTID_PLANAR_ZIGZAG_PFOR, PFOR_HEADER_SIZE},
  };
  for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
    const size_t size =
        build(frame, 64, cases[i].ctid, header, cases[i].headerSize, 1);
    CapturedPforFrame captured;
    if (size == 0)
      return fail("could not build a swapped-header frame");
    if (capture_64(cases[i].capture, &captured, frame, size) !=
            PFOR_CAPTURE_ERROR ||
        captured.seen != -1)
      return fail("a header of the other PFOR layout reached capture");
  }
  return 0;
}

static GeozlGpuCapture capture_planar(PforCapture *planar, const uint8_t *frame,
                                      size_t size) {
  const GeozlGpuCodec *codec = &geozl_planar_zigzag_pfor_gpu_codec;
  uint8_t payload[slot + GEOZL_GPU_PAYLOAD_PADDING], scratch[64];
  const GeozlGpuFrame source = {frame, size, sizeof(scratch)};
  GeozlGpuJobFrame jobFrame = {.frame = &source, .payloadCapacity = slot};
  size_t frameId = 0;
  GeozlGpuJob job = {
      .backend = GEOZL_GPU_BACKEND_METAL,
      .elementBytes = 1,
      .threads = 1,
      .frames = &jobFrame,
      .frameIds = &frameId,
      .frameCount = 1,
      .payload = payload,
      .payloadBytes = slot,
      .outputBytes = sizeof(scratch),
  };
  const GeozlGpuCapture result = codec->begin(&job) != 0
                                     ? GEOZL_GPU_CAPTURE_HOST
                                     : codec->capture(&job, 0, planar, scratch);
  if (job.state != NULL)
    codec->end(&job);
  return result;
}

static int check_planar_geometry(PforCapture *planar) {
  // One block of three header bytes holds the 8 by 8 plane.
  static const struct {
    uint32_t width, planes;
    size_t payloadSize;
    GeozlGpuCapture want;
  } cases[] = {
      {8, 1, 3, GEOZL_GPU_CAPTURE_DEVICE},
      {8, 1, 1, GEOZL_GPU_CAPTURE_HOST},
      {8, 0, 3, GEOZL_GPU_CAPTURE_INVALID},
      {0, 1, 3, GEOZL_GPU_CAPTURE_INVALID},
      {8, 3, 3, GEOZL_GPU_CAPTURE_INVALID},
      {6, 2, 3, GEOZL_GPU_CAPTURE_INVALID},
  };
  for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
    uint8_t frame[slot];
    uint8_t header[PLANAR_ZIGZAG_PFOR_HEADER_SIZE] = {0};
    geozl_st_le64(header, 64);
    header[8] = 1;
    geozl_st_le32(header + 9, cases[i].width);
    geozl_st_le32(header + 13, cases[i].planes);
    const size_t size = build(frame, 64, GEOZL_CTID_PLANAR_ZIGZAG_PFOR, header,
                              sizeof(header), cases[i].payloadSize);
    if (size == 0)
      return fail("could not build a planar geometry frame");
    if (capture_planar(planar, frame, size) != cases[i].want) {
      fprintf(stderr, "test_pfor_capture: %u columns, %u planes, %zu bytes\n",
              cases[i].width, cases[i].planes, cases[i].payloadSize);
      return fail("a planar geometry took the wrong path");
    }
  }
  return 0;
}

static int check_zstd_expansion(PforCapture *pfor) {
  enum { samples = 16384 };
  uint8_t source[samples], output[samples];
  for (size_t i = 0; i < samples; ++i)
    source[i] = (uint8_t)(i % 4);
  const size_t capacity = ZL_compressBound(samples);
  uint8_t *frame = malloc(capacity);
  uint8_t *payload = malloc(capacity);
  if (frame == NULL || payload == NULL) {
    free(frame);
    free(payload);
    return fail("could not allocate wrapped-frame buffers");
  }
  const size_t size = capture_test_build_wrapped_frame(
      frame, capacity, source, samples, CAPTURE_WRAPPED_PFOR);
  const size_t frameSlot = (size + 15) & ~(size_t)15;
  CapturedPforFrame captured;
  size_t decoded = 0;
  char error[256];
  const int failed =
      size == 0 || frameSlot > capacity ||
      pfor_capture_frame(pfor, &captured, payload, capacity, output, samples,
                         frame, size) != PFOR_CAPTURE_CODEC ||
      captured.payloadSize <= frameSlot ||
      pfor_capture_frame(pfor, &captured, payload, frameSlot, output, samples,
                         frame, size) != PFOR_CAPTURE_FALLBACK ||
      captured.seen != 2 ||
      geozl_2d_decompress_c(frame, size, output, samples, &decoded, 1, error,
                            sizeof(error)) != 0 ||
      decoded != samples || memcmp(output, source, samples) != 0;
  free(payload);
  free(frame);
  return failed ? fail("pfor>zstd did not fall back and decode") : 0;
}

static int check_frames(PforCapture *pfor, PforCapture *planar) {
  uint16_t input[count];
  for (size_t i = 0; i < count; ++i)
    input[i] = (uint16_t)(i * 17 + i / width);
  const struct {
    const char *recipe;
    PforCapture *capture;
    PforCapture *other;
  } cases[] = {{"pfor", pfor, planar}, {"planar_zigzag_pfor", planar, pfor}};
  for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
    uint8_t frame[slot], payload[slot];
    uint16_t output[count];
    memset(output, 0xA5, sizeof(output));
    const size_t size = compress(cases[i].recipe, input, frame);
    CapturedPforFrame captured;
    if (size == 0)
      return 1;
    if (pfor_capture_frame(cases[i].capture, &captured, payload, slot, output,
                           sizeof(output), frame, size) != PFOR_CAPTURE_CODEC ||
        captured.seen != 1 || captured.payloadSize == 0 ||
        geozl_ld_le64(captured.header) != count || captured.header[8] != 2)
      return fail("a valid frame was not captured");
    for (size_t b = 0; b < sizeof(output); ++b)
      if (((const uint8_t *)output)[b] != 0xA5)
        return fail("capture wrote the output buffer");
    if (pfor_capture_frame(cases[i].capture, &captured, payload, 16, output,
                           sizeof(output), frame,
                           size) != PFOR_CAPTURE_FALLBACK ||
        captured.seen != 2)
      return fail("a payload past its slot did not fall back");
    if (pfor_capture_frame(cases[i].other, &captured, payload, slot, output,
                           sizeof(output), frame,
                           size) != PFOR_CAPTURE_FALLBACK ||
        captured.seen != 0)
      return fail("a frame of another codec did not fall back");
    if (pfor_capture_frame(cases[i].capture, &captured, payload, slot, output,
                           sizeof(output), frame,
                           size - 3) != PFOR_CAPTURE_FALLBACK ||
        captured.seen != 0)
      return fail("a truncated frame reached the codec");
    frame[size - 2] ^= 1;
    if (pfor_capture_frame(cases[i].capture, &captured, payload, slot, output,
                           sizeof(output), frame,
                           size) != PFOR_CAPTURE_FALLBACK ||
        captured.seen != 0)
      return fail("a bad compressed checksum reached the codec");
  }
  return 0;
}

int main(void) {
  PforCapture *pfor = open_pfor();
  PforCapture *planar = open_planar();
  const int failed = pfor == NULL || planar == NULL
                         ? fail("could not create the captures")
                         : check_inconsistent_count(pfor) ||
                               check_swapped_header(pfor, planar) ||
                               check_planar_geometry(planar) ||
                               check_frames(pfor, planar) ||
                               check_zstd_expansion(pfor);
  pfor_capture_destroy(planar);
  pfor_capture_destroy(pfor);
  if (failed)
    return 1;
  puts("test_pfor_capture: ok");
  return 0;
}
