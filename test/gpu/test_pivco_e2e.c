#include "codec_runner.h"

#include "codecs/lanes/decode_lanes_binding.h"
#include "codecs/lanes/gpu/pivco_capture.h"
#include "codecs/lanes/gpu/pivco_plan.h"
#include "codecs/planar_zigzag_lanes/decode_planar_zigzag_lanes_binding.h"

#include "geozl/ctids.h"
#include "geozl/dtype.h"
#include "geozl/geozl.h"

#include "openzl/zl_compress.h"

#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern const GeozlGpuCodec geozl_lanes_gpu_codec;
extern const GeozlGpuCodec geozl_planar_zigzag_lanes_gpu_codec;

typedef struct {
  uint8_t *data;
  size_t size;
} Frame;

// 4-byte cases store float32 bit patterns, as a float raster would.
static int dtype_of(size_t elementBytes) {
  return elementBytes == 1   ? GEOZL_DT_U8
         : elementBytes == 2 ? GEOZL_DT_U16
                             : GEOZL_DT_F32;
}

static void put_value(uint8_t *dst, uint32_t value, size_t elementBytes) {
  if (elementBytes == 1)
    *dst = (uint8_t)value;
  else if (elementBytes == 2) {
    const uint16_t narrow = (uint16_t)value;
    memcpy(dst, &narrow, 2);
  } else
    memcpy(dst, &value, 4);
}

static uint32_t float_bits(float value) {
  uint32_t bits;
  memcpy(&bits, &value, 4);
  return bits;
}

static int compress_frame(Frame *frame, const char *recipe, const void *input,
                          size_t elements, size_t elementBytes, uint32_t width,
                          uint32_t planes) {
  char error[512] = {0};
  geozl_2d_graph *graph = NULL;
  int failed =
      geozl_2d_graph_open_c(&graph, recipe, width, planes, NULL,
                            dtype_of(elementBytes), GEOZL_NODATA_NONE, 0, input,
                            elements, elementBytes, error, sizeof(error)) != 0;
  if (!failed) {
    const size_t capacity = ZL_compressBound(elements * elementBytes);
    frame->data = malloc(capacity);
    failed =
        frame->data == NULL ||
        geozl_2d_compress_graph_c(graph, input, elements, frame->data, capacity,
                                  &frame->size, error, sizeof(error)) != 0;
    geozl_2d_graph_close_c(graph);
  }
  if (failed)
    fprintf(stderr, "test_pivco_e2e: %s: %s\n", recipe,
            error[0] ? error : "allocation failed");
  return failed;
}

static uint8_t skewed_symbol(size_t value) {
  const unsigned bucket = (unsigned)(value % 10);
  return bucket < 4 ? 17 : bucket < 7 ? 63 : bucket < 9 ? 129 : 241;
}

static int check_lanes(CodecRunner *runner, size_t elementBytes, int dominant) {
  enum { count = 65536 };
  const size_t bytes = count * elementBytes;
  uint8_t *input = malloc(bytes);
  if (input == NULL)
    return 1;
  for (size_t i = 0; i < count; ++i) {
    uint32_t value = dominant && i % 20 != 0
                         ? UINT32_C(0x813F)
                         : (uint32_t)skewed_symbol(i) |
                               ((uint32_t)skewed_symbol(i / 10 + i / 97) << 8);
    if (elementBytes == 4)
      value = dominant && i % 20 != 0
                  ? float_bits(273.15f)
                  : float_bits(250.0f + (float)skewed_symbol(i) / 8.0f +
                               (float)(i % 97) / 32.0f);
    put_value(input + i * elementBytes, value, elementBytes);
  }

  Frame frame = {0};
  int failed =
      compress_frame(&frame, "lanes", input, count, elementBytes, count, 1);
  if (!failed) {
    char error[512] = {0};
    const void *frames[] = {frame.data};
    failed = codec_runner_check(runner, frames, &frame.size, 1, input, bytes,
                                error, sizeof(error));
    if (failed)
      fprintf(stderr, "test_pivco_e2e: lanes%s: %s\n",
              dominant ? " with a dominant value" : "", error);
  }
  free(frame.data);
  free(input);
  return failed;
}

// One-element planes need more scan task bytes than decoded frame bytes.
static int check_short_planes(CodecRunner *runner, size_t elementBytes) {
  enum { count = 4096 };
  static uint8_t input[count * 4];
  for (size_t i = 0; i < count; ++i)
    put_value(input + i * elementBytes, skewed_symbol(i), elementBytes);
  Frame frame = {0};
  if (compress_frame(&frame, "planar_zigzag_lanes", input, count, elementBytes,
                     1, count) != 0) {
    free(frame.data);
    return 1;
  }
  char error[512] = {0};
  const void *frames[] = {frame.data};
  size_t outputBytes = 0;
  GeozlGpuMemory *memory = codec_runner_decode(
      runner, frames, &frame.size, 1, &outputBytes, error, sizeof(error));
  const int failed =
      memory != NULL || strcmp(error, "frame 0 goes to the host") != 0;
  if (failed)
    fprintf(stderr, "test_pivco_e2e: one-element planes gave \"%s\"\n", error);
  geozl_gpu_memory_destroy(memory);
  free(frame.data);
  return failed;
}

// A constant raster has only PFOR lanes, so the plan has no PivCo symbols.
static int check_constant_plan(const Frame *frame, size_t count,
                               size_t elementBytes) {
  const ZL_TypedDecoderDesc decoder =
      DI_PLANAR_ZIGZAG_LANES(GEOZL_CTID_PLANAR_ZIGZAG_LANES);
  PivcoCapture *capture =
      pivco_capture_create(&decoder, PLANAR_ZIGZAG_LANES_HEADER_FIXED, 1);
  const size_t capacity = (frame->size + 15) & ~(size_t)15;
  uint8_t *payload = malloc(capacity);
  uint8_t *output = malloc(count * elementBytes);
  CapturedFrame captured;
  const GeozlGpuFrameShape shape = {0, count, count, 1};
  PivcoGpuPlan plan = {0};
  const int failed =
      capture == NULL || payload == NULL || output == NULL ||
      pivco_capture_frame(capture, &captured, payload, capacity, output,
                          count * elementBytes, frame->data,
                          frame->size) != PIVCO_CAPTURE_CODEC ||
      pivco_gpu_plan_build(&plan, &captured, &shape, 1, payload, capacity,
                           elementBytes) != 0 ||
      plan.pivcoLaneCount != 0 || plan.symbolCount != 0;
  if (failed)
    fprintf(stderr, "test_pivco_e2e: a constant raster kept a PivCo lane\n");
  pivco_gpu_plan_free(&plan);
  pivco_capture_destroy(capture);
  free(output);
  free(payload);
  return failed;
}

static int check_planar(CodecRunner *runner, size_t elementBytes) {
  enum {
    regularWidth = 300,
    regularRows = 3,
    regularPlanes = 2,
    regularElements = regularWidth * regularRows * regularPlanes,
    constantElements = 256 * 256,
  };
  const size_t regularBytes = regularElements * elementBytes;
  const size_t totalBytes = regularBytes + constantElements * elementBytes;
  uint8_t *expected = malloc(totalBytes);
  if (expected == NULL)
    return 1;
  for (size_t i = 0; i < regularElements; ++i) {
    // A smooth float field: neighbours share sign, exponent and high mantissa.
    const uint32_t value =
        elementBytes == 4
            ? float_bits(1500.0f +
                         100.0f * sinf((float)(i % regularWidth) / 40.0f) +
                         3.0f * (float)(i / regularWidth))
            : (uint32_t)(i * 7u + i / regularWidth);
    put_value(expected + i * elementBytes, value, elementBytes);
  }
  const uint32_t constantValue = elementBytes == 1   ? 123
                                 : elementBytes == 2 ? 1234
                                                     : float_bits(-9999.0f);
  for (size_t i = 0; i < constantElements; ++i)
    put_value(expected + regularBytes + i * elementBytes, constantValue,
              elementBytes);

  Frame regular = {0}, constant = {0};
  int failed =
      compress_frame(&regular, "planar_zigzag_lanes", expected, regularElements,
                     elementBytes, regularWidth, regularPlanes) ||
      compress_frame(&constant, "planar_zigzag_lanes", expected + regularBytes,
                     constantElements, elementBytes, 256, 1) ||
      check_constant_plan(&constant, constantElements, elementBytes);
  if (!failed) {
    char error[512] = {0};
    const void *frames[] = {regular.data, constant.data};
    const size_t frameSizes[] = {regular.size, constant.size};
    failed = codec_runner_check(runner, frames, frameSizes, 2, expected,
                                totalBytes, error, sizeof(error));
    if (failed)
      fprintf(stderr, "test_pivco_e2e: planar_zigzag_lanes: %s\n", error);
  }
  free(constant.data);
  free(regular.data);
  free(expected);
  return failed;
}

static int run_width(const char *modules, size_t elementBytes) {
  char error[512] = {0};
  CodecRunner *lanes =
      codec_runner_open(&geozl_lanes_gpu_codec, GPU_BACKEND, modules,
                        elementBytes, error, sizeof(error));
  CodecRunner *planar =
      lanes == NULL
          ? NULL
          : codec_runner_open(&geozl_planar_zigzag_lanes_gpu_codec, GPU_BACKEND,
                              modules, elementBytes, error, sizeof(error));
  if (planar == NULL)
    fprintf(stderr, "test_pivco_e2e: %s\n", error);
  const int failed = planar == NULL || check_planar(planar, elementBytes) ||
                     check_short_planes(planar, elementBytes) ||
                     check_lanes(lanes, elementBytes, 0) ||
                     check_lanes(lanes, elementBytes, 1);
  codec_runner_close(planar);
  codec_runner_close(lanes);
  return failed;
}

int main(int argc, char **argv) {
  if (argc != 2) {
    fprintf(stderr, "usage: test_pivco_e2e MODULE_FOLDER\n");
    return 2;
  }
  if (run_width(argv[1], 1) || run_width(argv[1], 2) || run_width(argv[1], 4))
    return 1;
  puts("test_pivco_e2e: ok");
  return 0;
}
