#include "codecs/lanes/gpu/pivco_capture.h"

#include "capture_frame_builder.h"
#include "chains.h"

#include "codecs/lanes/decode_lanes_binding.h"
#include "codecs/lanes/pivco_lanes.h"
#include "codecs/planar_zigzag_lanes/decode_planar_zigzag_lanes_binding.h"
#include "common/endian.h"
#include "geozl/ctids.h"
#include "geozl/dtype.h"
#include "geozl/geozl.h"

#include "openzl/zl_compress.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int fail(const char *message) {
  fprintf(stderr, "test_pivco_capture: %s\n", message);
  return 1;
}

static PivcoCapture *open_lanes(void) {
  const ZL_TypedDecoderDesc decoder = DI_LANES(GEOZL_CTID_LANES);
  return pivco_capture_create(&decoder, LANES_HEADER_FIXED, 1);
}

static PivcoCapture *open_planar(void) {
  const ZL_TypedDecoderDesc decoder =
      DI_PLANAR_ZIGZAG_LANES(GEOZL_CTID_PLANAR_ZIGZAG_LANES);
  return pivco_capture_create(&decoder, PLANAR_ZIGZAG_LANES_HEADER_FIXED, 1);
}

// A lanes frame whose header declares count bytes and one PivCo lane.
static size_t build_lanes(uint8_t *frame, size_t capacity, size_t count) {
  uint8_t header[LANES_HEADER_FIXED + GEOZL_PIVCO_LANE_HEADER_SIZE] = {0};
  geozl_st_le64(header, count);
  header[8] = 1;
  geozl_st_le32(header + 9, 32768);
  header[LANES_HEADER_FIXED] = GEOZL_PIVCO_LANE_PIVCO;
  geozl_st_le16(header + LANES_HEADER_FIXED + 1, 1);
  const CaptureFramePlan plan = {
      .ctid = GEOZL_CTID_LANES,
      .header = header,
      .headerSize = sizeof(header),
      .outputCount = 2,
      .numericOutputs = 1,
      .outputBytes = {1, 0},
  };
  return capture_test_build_frame(frame, capacity, 64, &plan);
}

static int check_inconsistent_count(PivcoCapture *lanes) {
  uint8_t frame[1024], payload[1024], output[64];
  const size_t size = build_lanes(frame, sizeof(frame), 1024);
  CapturedFrame captured;
  if (size == 0)
    return fail("could not build an inconsistent frame");
  if (pivco_capture_frame(lanes, &captured, payload, sizeof(payload), output,
                          sizeof(output), frame, size) != PIVCO_CAPTURE_ERROR ||
      captured.seen != -1 || captured.headerSize != 0)
    return fail("an inconsistent output size reached capture");
  return 0;
}

// The CPU caps lanes output at GEOZL_PIVCO_LANES_MAX_BYTES. Capture must apply
// the same cap even when the caller supplies a larger output buffer.
static int check_size_limit(PivcoCapture *lanes) {
  const size_t count = GEOZL_PIVCO_LANES_MAX_BYTES + 1;
  uint8_t frame[1024], payload[1024];
  const size_t size = build_lanes(frame, sizeof(frame), count);
  // Capture rejects the header before writing to output.
  uint8_t *output = malloc(count);
  CapturedFrame captured;
  const int failed =
      size == 0 || output == NULL ||
      pivco_capture_frame(lanes, &captured, payload, sizeof(payload), output,
                          count, frame, size) != PIVCO_CAPTURE_ERROR ||
      captured.seen != -1;
  free(output);
  return failed ? fail("lanes above the decode limit reached capture") : 0;
}

static int check_count_limit(void) {
  const uint8_t laneHeader[GEOZL_PIVCO_LANE_HEADER_SIZE] = {
      GEOZL_PIVCO_LANE_PIVCO, 1};
  const uint8_t weight = 1;
  GeozlPivcoLanes parsed;
  if (geozl_pivco_lanes_parse(&parsed, laneHeader, sizeof(laneHeader),
                              GEOZL_PIVCO_LANES_MAX_BYTES, 1, 32768, &weight, 1,
                              0) != 0)
    return fail("PivCo count at the decode limit was rejected");
  if (geozl_pivco_lanes_parse(&parsed, laneHeader, sizeof(laneHeader),
                              GEOZL_PIVCO_LANES_MAX_BYTES + 1, 1, 32768,
                              &weight, 1, 0) == 0)
    return fail("PivCo count above the decode limit was accepted");
  return 0;
}

static int check_zstd_expansion(PivcoCapture *lanes) {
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
  const size_t size = capture_test_build_wrapped_frame(
      frame, capacity, source, count, CAPTURE_WRAPPED_PIVCO);
  const size_t slot = (size + 15) & ~(size_t)15;
  CapturedFrame captured;
  size_t decoded = 0;
  char error[256];
  const int failed =
      size == 0 || slot > capacity ||
      pivco_capture_frame(lanes, &captured, payload, capacity, output, count,
                          frame, size) != PIVCO_CAPTURE_CODEC ||
      captured.bitsSize <= slot ||
      pivco_capture_frame(lanes, &captured, payload, slot, output, count, frame,
                          size) != PIVCO_CAPTURE_FALLBACK ||
      captured.seen != 2 ||
      geozl_2d_decompress_c(frame, size, output, count, &decoded, 1, error,
                            sizeof(error)) != 0 ||
      decoded != count || memcmp(output, source, count) != 0;
  free(payload);
  free(frame);
  return failed ? fail("pivco>zstd did not fall back and decode") : 0;
}

static int check_frames(PivcoCapture *lanes, PivcoCapture *planar) {
  enum { width = 64, planes = 2, count = width * 32 * planes, slot = 16384 };
  static uint16_t input[count], output[count];
  static uint8_t frame[slot], payload[slot];
  for (size_t i = 0; i < count; ++i)
    input[i] = (uint16_t)((i % 8) | (i / 7 % 8) << 8);
  static const size_t shape[] = {planes, 32, width};
  static const geozl_codec quantized[] = {
      {.kind = GEOZL_CODEC_QUANT_LINEAR, .error = 2},
      {.kind = GEOZL_CODEC_PLANAR, .axis = -2},
      {.kind = GEOZL_OPENZL_ZIGZAG},
      {.kind = GEOZL_CODEC_LANES}};
  static const geozl_codec delta[] = {{.kind = GEOZL_CODEC_DELTA, .axis = -1},
                                      {.kind = GEOZL_OPENZL_ZIGZAG},
                                      {.kind = GEOZL_CODEC_LANES}};
  const geozl_codec *planarLanes = planarLanesChain.codecs;
  const struct {
    const geozl_codec *chain;
    size_t length;
    PivcoCapture *capture;
    PivcoCaptureResult want;
    int seen;
    size_t headerSize;
  } cases[] = {
      {lanesChain.codecs, 1, lanes, PIVCO_CAPTURE_CODEC, 1,
       LANES_HEADER_FIXED + 2 * GEOZL_PIVCO_LANE_HEADER_SIZE},
      {planarLanes, 3, planar, PIVCO_CAPTURE_CODEC, 1,
       PLANAR_ZIGZAG_LANES_HEADER_FIXED + 2 * GEOZL_PIVCO_LANE_HEADER_SIZE},
      {planarLanes, 3, lanes, PIVCO_CAPTURE_FALLBACK, 0, 0},
      {quantized, 4, planar, PIVCO_CAPTURE_FALLBACK, 0, 0},
      {delta, 3, lanes, PIVCO_CAPTURE_FALLBACK, 0, 0},
  };
  for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
    char error[512] = {0};
    size_t size = 0;
    if (geozl_2d_compress_c(cases[i].chain, cases[i].length, GEOZL_DT_U16,
                            shape, 3, input, NULL, 0, frame, slot, &size, error,
                            sizeof(error)) != 0)
      return fail(error);

    memset(output, 0xA5, sizeof(output));
    CapturedFrame captured;
    const PivcoCaptureResult got =
        pivco_capture_frame(cases[i].capture, &captured, payload, slot, output,
                            sizeof(output), frame, size);
    if (got != cases[i].want || captured.seen != cases[i].seen) {
      fprintf(stderr, "test_pivco_capture: case %zu gave %d with seen %d\n", i,
              got, captured.seen);
      return 1;
    }
    if (got != PIVCO_CAPTURE_CODEC)
      continue;
    for (size_t b = 0; b < sizeof(output); ++b)
      if (((const uint8_t *)output)[b] != 0xA5)
        return fail("capture wrote the output buffer");
    if (captured.headerSize != cases[i].headerSize || captured.bitsSize == 0)
      return fail("captured inputs are incomplete");
    if (pivco_capture_frame(cases[i].capture, &captured, payload, 16, output,
                            sizeof(output), frame,
                            size) != PIVCO_CAPTURE_FALLBACK ||
        captured.seen != 2)
      return fail("bits past their slot did not fall back");
    frame[size - 2] ^= 1;
    if (pivco_capture_frame(cases[i].capture, &captured, payload, slot, output,
                            sizeof(output), frame,
                            size) != PIVCO_CAPTURE_FALLBACK ||
        captured.seen != 0)
      return fail("a bad compressed checksum reached the codec");
  }
  return 0;
}

int main(void) {
  PivcoCapture *lanes = open_lanes();
  PivcoCapture *planar = open_planar();
  const int failed = lanes == NULL || planar == NULL
                         ? fail("could not create the captures")
                         : check_count_limit() || check_size_limit(lanes) ||
                               check_inconsistent_count(lanes) ||
                               check_frames(lanes, planar) ||
                               check_zstd_expansion(lanes);
  pivco_capture_destroy(planar);
  pivco_capture_destroy(lanes);
  if (failed)
    return 1;
  puts("test_pivco_capture: ok");
  return 0;
}
