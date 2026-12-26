#include "codecs/pfor/gpu/pfor_capture.h"

#include "capture_frame_builder.h"

#include "codecs/pfor/graph_pfor.h"
#include "common/endian.h"
#include "geozl/dtype.h"
#include "geozl/geozl.h"

#include "openzl/zl_compress.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int fail(const char *message) {
  fprintf(stderr, "test_pfor_capture: %s\n", message);
  return 1;
}

static int check_inconsistent_count(PforCapture *capture,
                                    CapturedPforFrame *captured, void *output,
                                    size_t outputSize, uint8_t *frame,
                                    size_t frameCapacity) {
  uint8_t header[PFOR_HEADER_SIZE] = {0};
  geozl_st_le64(header, 1024);
  header[8] = 1;
  const CaptureFramePlan plan = {
      .ctid = GEOZL_CTID_PFOR,
      .header = header,
      .headerSize = sizeof(header),
      .outputCount = 1,
      .outputBytes = {1, 0},
  };
  const size_t frameSize =
      capture_test_build_frame(frame, frameCapacity, outputSize, &plan);
  if (frameSize == 0)
    return fail("could not build an inconsistent frame");
  if (pfor_capture_frame(capture, captured, output, outputSize, frame,
                         frameSize) != PFOR_CAPTURE_ERROR ||
      captured->seen != -1 || captured->headerSize != 0 ||
      capture->payloadSize != 0)
    return fail("an inconsistent output size reached capture");
  return 0;
}

// The CTid names the codec; a header of the other PFOR layout is corrupt.
static int check_swapped_header(PforCapture *capture,
                                CapturedPforFrame *captured, void *output,
                                uint8_t *frame, size_t frameCapacity) {
  uint8_t header[PLANAR_ZIGZAG_PFOR_HEADER_SIZE] = {0};
  geozl_st_le64(header, 64);
  header[8] = 1;
  geozl_st_le32(header + 9, 8);
  geozl_st_le32(header + 13, 1);
  const struct {
    uint32_t ctid;
    size_t headerSize;
  } cases[] = {
      {GEOZL_CTID_PFOR, PLANAR_ZIGZAG_PFOR_HEADER_SIZE},
      {GEOZL_CTID_PLANAR_ZIGZAG_PFOR, PFOR_HEADER_SIZE},
  };
  for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
    const CaptureFramePlan plan = {
        .ctid = cases[i].ctid,
        .header = header,
        .headerSize = cases[i].headerSize,
        .outputCount = 1,
        .outputBytes = {1, 0},
    };
    const size_t frameSize =
        capture_test_build_frame(frame, frameCapacity, 64, &plan);
    if (frameSize == 0)
      return fail("could not build a swapped-header frame");
    capture->payloadSize = 0;
    if (pfor_capture_frame(capture, captured, output, 64, frame, frameSize) !=
            PFOR_CAPTURE_ERROR ||
        captured->seen != -1 || capture->payloadSize != 0)
      return fail("a header of the other PFOR layout reached capture");
  }
  return 0;
}

static int check_planar_geometry(PforCapture *capture,
                                 CapturedPforFrame *captured, void *output,
                                 uint8_t *frame, size_t frameCapacity) {
  static const uint32_t cases[][2] = {{8, 0}, {0, 1}, {8, 3}, {6, 2}};
  for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
    uint8_t header[PLANAR_ZIGZAG_PFOR_HEADER_SIZE] = {0};
    geozl_st_le64(header, 64);
    header[8] = 1;
    geozl_st_le32(header + 9, cases[i][0]);
    geozl_st_le32(header + 13, cases[i][1]);
    const CaptureFramePlan plan = {
        .ctid = GEOZL_CTID_PLANAR_ZIGZAG_PFOR,
        .header = header,
        .headerSize = sizeof(header),
        .outputCount = 1,
        .outputBytes = {1, 0},
    };
    const size_t frameSize =
        capture_test_build_frame(frame, frameCapacity, 64, &plan);
    if (frameSize == 0)
      return fail("could not build a planar geometry frame");
    capture->payloadSize = 0;
    if (pfor_capture_frame(capture, captured, output, 64, frame, frameSize) !=
            PFOR_CAPTURE_ERROR ||
        captured->seen != -1 || capture->payloadSize != 0)
      return fail("an invalid planar geometry reached capture");
  }
  return 0;
}

static int check_zstd_expansion(void) {
  enum { count = 16384 };
  uint8_t source[count], output[count];
  for (size_t i = 0; i < count; ++i)
    source[i] = (uint8_t)(i % 4);
  const size_t capacity = ZL_compressBound(count);
  uint8_t *frame = malloc(capacity);
  uint8_t *payload = malloc(capacity);
  if (frame == NULL || payload == NULL) {
    free(frame);
    free(payload);
    return fail("could not allocate wrapped-frame buffers");
  }
  const size_t frameSize = capture_test_build_wrapped_frame(
      frame, capacity, source, count, CAPTURE_WRAPPED_PFOR);
  const size_t slot = (frameSize + 15) & ~(size_t)15;
  int failed = frameSize == 0 || slot > capacity;
  if (!failed) {
    PforCapture capture;
    CapturedPforFrame captured;
    failed = pfor_capture_init(&capture, payload, capacity) != 0;
    if (!failed) {
      failed = pfor_capture_frame(&capture, &captured, output, count, frame,
                                  frameSize) != PFOR_CAPTURE_CODEC ||
               captured.payloadSize <= slot;
      pfor_capture_destroy(&capture);
    }
  }
  if (!failed) {
    PforCapture capture;
    CapturedPforFrame captured;
    failed = pfor_capture_init(&capture, payload, slot) != 0;
    if (!failed) {
      failed = pfor_capture_frame(&capture, &captured, output, count, frame,
                                  frameSize) != PFOR_CAPTURE_FALLBACK ||
               captured.seen != 2 || captured.corrupt;
      pfor_capture_destroy(&capture);
    }
  }
  size_t decoded = 0;
  char error[256];
  if (!failed)
    failed = geozl_2d_decompress_c(frame, frameSize, output, count, &decoded,
                                    1, error, sizeof(error)) != 0 ||
             decoded != count || memcmp(output, source, count) != 0;
  free(payload);
  free(frame);
  return failed ? fail("pfor>zstd did not fall back and decode") : 0;
}

int main(void) {
  enum { width = 8, planes = 2, count = width * 8 * planes };
  uint16_t input[count];
  for (size_t i = 0; i < count; ++i)
    input[i] = (uint16_t)(i * 17 + i / width);

  char error[512];
  geozl_2d_graph *graph = NULL;
  if (geozl_2d_graph_open_c(&graph, "planar_zigzag_pfor", width, planes, NULL,
                            GEOZL_DT_U16, GEOZL_NODATA_NONE, 0, input, count,
                            sizeof(input[0]), error, sizeof(error)) != 0) {
    fprintf(stderr, "test_pfor_capture: %s\n", error);
    return 1;
  }

  const size_t frameCapacity = ZL_compressBound(sizeof(input));
  uint8_t *frame = malloc(frameCapacity);
  uint8_t *inconsistentFrame = malloc(frameCapacity);
  uint8_t *payload = malloc(frameCapacity + 64);
  if (frame == NULL || inconsistentFrame == NULL || payload == NULL)
    return fail("allocation failed");
  size_t frameSize = 0;
  if (geozl_2d_compress_graph_c(graph, input, count, frame, frameCapacity,
                                &frameSize, error, sizeof(error)) != 0) {
    fprintf(stderr, "test_pfor_capture: %s\n", error);
    return 1;
  }
  geozl_2d_graph_close_c(graph);

  uint16_t output[count];
  memset(output, 0xA5, sizeof(output));
  PforCapture capture;
  CapturedPforFrame captured;
  if (pfor_capture_init(&capture, payload, frameCapacity + 64) != 0)
    return fail("could not create capture context");
  if (check_inconsistent_count(&capture, &captured, output, 64,
                               inconsistentFrame, frameCapacity) != 0 ||
      check_swapped_header(&capture, &captured, output, inconsistentFrame,
                           frameCapacity) != 0 ||
      check_planar_geometry(&capture, &captured, output, inconsistentFrame,
                            frameCapacity) != 0)
    return 1;
  if (pfor_capture_frame(&capture, &captured, output, sizeof(output), frame,
                         frameSize) != 0)
    return fail("valid frame was not captured");
  for (size_t i = 0; i < sizeof(output); ++i) {
    if (((const uint8_t *)output)[i] != 0xA5)
      return fail("capture wrote the output buffer");
  }
  if (captured.headerSize != PLANAR_ZIGZAG_PFOR_HEADER_SIZE ||
      captured.kind != PFOR_CAPTURE_KIND_PLANAR_ZIGZAG ||
      captured.payloadSize == 0 || capture.payloadSize < captured.payloadSize)
    return fail("captured inputs are incomplete");

  geozl_2d_graph *idGraph = NULL;
  if (geozl_2d_graph_open_c(&idGraph, "pfor", width, planes, NULL,
                            GEOZL_DT_U16, GEOZL_NODATA_NONE, 0, input, count,
                            sizeof(input[0]), error, sizeof(error)) != 0)
    return fail("could not build pfor");
  if (geozl_2d_compress_graph_c(idGraph, input, count, frame, frameCapacity,
                                &frameSize, error, sizeof(error)) != 0) {
    geozl_2d_graph_close_c(idGraph);
    return fail("could not compress pfor");
  }
  geozl_2d_graph_close_c(idGraph);
  if (pfor_capture_frame(&capture, &captured, output, sizeof(output), frame,
                         frameSize) != PFOR_CAPTURE_CODEC ||
      captured.kind != PFOR_CAPTURE_KIND_ID ||
      captured.headerSize != PFOR_HEADER_SIZE)
    return fail("pfor was not captured");

  PforCapture small;
  if (pfor_capture_init(&small, payload, 16) != 0)
    return fail("could not create capture context");
  if (pfor_capture_frame(&small, &captured, output, sizeof(output), frame,
                         frameSize) != PFOR_CAPTURE_FALLBACK)
    return fail("a payload past its slot did not fall back");
  pfor_capture_destroy(&small);
  if (check_zstd_expansion() != 0)
    return 1;

  geozl_2d_graph *lanesGraph = NULL;
  size_t lanesSize = 0;
  if (geozl_2d_graph_open_c(&lanesGraph, "planar_zigzag_lanes", width, planes,
                            NULL, GEOZL_DT_U16, GEOZL_NODATA_NONE, 0, input,
                            count, sizeof(input[0]), error, sizeof(error)) != 0)
    return fail("could not build planar_zigzag_lanes");
  if (geozl_2d_compress_graph_c(lanesGraph, input, count, inconsistentFrame,
                                frameCapacity, &lanesSize, error,
                                sizeof(error)) != 0) {
    geozl_2d_graph_close_c(lanesGraph);
    return fail("could not compress planar_zigzag_lanes");
  }
  geozl_2d_graph_close_c(lanesGraph);
  if (pfor_capture_frame(&capture, &captured, output, sizeof(output),
                         inconsistentFrame,
                         lanesSize) != PFOR_CAPTURE_FALLBACK ||
      captured.seen != 0 || captured.corrupt)
    return fail("an unregistered codec was marked corrupt");

  if (pfor_capture_frame(&capture, &captured, output, sizeof(output), frame,
                         frameSize - 3) != PFOR_CAPTURE_FALLBACK ||
      captured.seen != 0 || !captured.corrupt)
    return fail("a truncated frame was not marked corrupt");
  frame[frameSize - 2] ^= 1;
  if (pfor_capture_frame(&capture, &captured, output, sizeof(output), frame,
                         frameSize) != PFOR_CAPTURE_FALLBACK ||
      captured.seen != 0 || !captured.corrupt)
    return fail("bad compressed checksum reached the codec");

  pfor_capture_destroy(&capture);
  free(payload);
  free(inconsistentFrame);
  free(frame);
  puts("test_pfor_capture: ok");
  return 0;
}
