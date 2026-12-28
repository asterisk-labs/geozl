#include "codec_runner.h"

#include "geozl/dtype.h"
#include "geozl/geozl.h"

#include "openzl/zl_compress.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern const GeozlGpuCodec geozl_pfor_gpu_codec;
extern const GeozlGpuCodec geozl_planar_zigzag_pfor_gpu_codec;

static void put_value(uint8_t *dst, uint16_t value, size_t elementBytes) {
  if (elementBytes == 1)
    *dst = (uint8_t)value;
  else
    memcpy(dst, &value, 2);
}

// Frames too small to shrink still go through the codec. planes is 0 for pfor.
static void *compress_frame(const void *input, size_t elements,
                            size_t elementBytes, uint32_t width,
                            uint32_t planes, size_t *frameSize) {
  ZL_Compressor *compressor = ZL_Compressor_create();
  ZL_CCtx *cctx = ZL_CCtx_create();
  ZL_TypedRef *ref = ZL_TypedRef_createNumeric(input, elementBytes, elements);
  const size_t capacity = ZL_compressBound(elements * elementBytes) + 1024;
  void *frame = malloc(capacity);
  size_t size = 0;
  if (compressor != NULL && cctx != NULL && ref != NULL && frame != NULL) {
    const ZL_NodeID node =
        planes == 0 ? geozl_node_pfor(compressor)
                    : geozl_node_planar_zigzag_pfor(compressor, width, planes);
    const ZL_GraphID graph = ZL_Compressor_registerStaticGraph_fromNode(
        compressor, node, ZL_GRAPHLIST(ZL_GRAPH_STORE));
    if (!ZL_isError(ZL_Compressor_selectStartingGraphID(compressor, graph)) &&
        !ZL_isError(ZL_CCtx_refCompressor(cctx, compressor)) &&
        !ZL_isError(ZL_CCtx_setParameter(cctx, ZL_CParam_formatVersion,
                                         ZL_MAX_FORMAT_VERSION)) &&
        !ZL_isError(ZL_CCtx_setParameter(cctx, ZL_CParam_minStreamSize, -1)) &&
        !ZL_isError(ZL_CCtx_setParameter(cctx, ZL_CParam_storeOnExpansion,
                                         ZL_TernaryParam_disable))) {
      const ZL_Report report =
          ZL_CCtx_compressTypedRef(cctx, frame, capacity, ref);
      if (!ZL_isError(report))
        size = ZL_validResult(report);
    }
  }
  ZL_TypedRef_free(ref);
  ZL_CCtx_free(cctx);
  ZL_Compressor_free(compressor);
  *frameSize = size;
  if (size != 0)
    return frame;
  fprintf(stderr, "test_pfor_decode: could not compress %zu elements\n",
          elements);
  free(frame);
  return NULL;
}

static int refuses(CodecRunner *runner, const void *const frames[],
                   const size_t frameSizes[], size_t frameCount,
                   const char *expected) {
  char error[512] = {0};
  size_t outputBytes;
  GeozlGpuMemory *memory =
      codec_runner_decode(runner, frames, frameSizes, frameCount, &outputBytes,
                          error, sizeof(error));
  const int refused = memory == NULL && strcmp(error, expected) == 0;
  geozl_gpu_memory_destroy(memory);
  if (!refused)
    fprintf(stderr, "test_pfor_decode: expected \"%s\", got \"%s\"\n", expected,
            error);
  return refused;
}

// A quantizer before the codec keeps the frame on the host.
static int check_wrapped_frame(CodecRunner *runner, const void *input,
                               size_t elements, uint32_t width,
                               uint32_t planes) {
  static const geozl_codec chain[] = {
      {.kind = GEOZL_CODEC_QUANT_LINEAR, .error = 2},
      {.kind = GEOZL_CODEC_PLANAR, .axis = -2},
      {.kind = GEOZL_OPENZL_ZIGZAG},
      {.kind = GEOZL_CODEC_PFOR}};
  const size_t shape[] = {planes, elements / width / planes, width};
  char error[512];
  const size_t capacity = ZL_compressBound(elements * 2);
  void *frame = malloc(capacity);
  size_t frameSize = 0;
  int failed = frame == NULL ||
               geozl_2d_compress_c(chain, 4, GEOZL_DT_U16, shape, 3, input,
                                   NULL, 0, frame, capacity, &frameSize, error,
                                   sizeof(error)) != 0;
  if (!failed) {
    const void *frames[] = {frame};
    failed =
        !refuses(runner, frames, &frameSize, 1, "frame 0 goes to the host");
  }
  free(frame);
  return failed;
}

static int check_corrupt_frame(CodecRunner *runner, const void *const frames[],
                               const size_t frameSizes[]) {
  uint8_t *corrupt = malloc(frameSizes[1]);
  if (corrupt == NULL)
    return 1;
  memcpy(corrupt, frames[1], frameSizes[1]);
  corrupt[frameSizes[1] - 2] ^= 1;
  const void *batch[] = {frames[0], corrupt};
  const int refused =
      refuses(runner, batch, frameSizes, 2, "frame 1 goes to the host");
  free(corrupt);
  return !refused;
}

static int run_planar(CodecRunner *runner, size_t elementBytes, size_t width,
                      size_t rows, uint32_t planes, int refusals) {
  enum { frameCount = 3 };
  const size_t elements = width * rows * planes;
  const size_t frameBytes = elements * elementBytes;
  void *frames[frameCount] = {NULL};
  size_t frameSizes[frameCount] = {0};
  uint8_t *input = malloc(frameCount * frameBytes);
  int failed = input == NULL;
  for (size_t frame = 0; frame < frameCount && !failed; ++frame) {
    uint8_t *samples = input + frame * frameBytes;
    for (size_t i = 0; i < elements; ++i) {
      const unsigned hash = (unsigned)(i * 2654435761u);
      const unsigned outlier = hash >> 27 == 0 ? 9000u : 0u;
      put_value(samples + i * elementBytes,
                (uint16_t)(frame * 113 + i * 7 + i / width + outlier +
                           ((hash >> 9) & 63)),
                elementBytes);
    }
    frames[frame] = compress_frame(samples, elements, elementBytes,
                                   (uint32_t)width, planes, &frameSizes[frame]);
    failed = frames[frame] == NULL;
  }

  const void *const *batch = (const void *const *)frames;
  char error[512] = {0};
  if (!failed)
    failed = codec_runner_check(runner, batch, frameSizes, frameCount, input,
                                frameCount * frameBytes, error, sizeof(error));
  if (failed)
    fprintf(stderr, "test_pfor_decode: %zux%zux%u of %zu bytes: %s\n", width,
            rows, planes, elementBytes, error);
  if (!failed && refusals)
    failed =
        (elementBytes == 2 && check_wrapped_frame(runner, input, elements,
                                                  (uint32_t)width, planes)) ||
        check_corrupt_frame(runner, batch, frameSizes);
  for (size_t frame = 0; frame < frameCount; ++frame)
    free(frames[frame]);
  free(input);
  return failed;
}

static int run_pfor(CodecRunner *runner, size_t elementBytes) {
  static const size_t counts[] = {4096, 700, 1};
  enum { frameCount = sizeof(counts) / sizeof(counts[0]), total = 4797 };
  uint8_t input[total * 2];
  for (size_t i = 0; i < total; ++i)
    put_value(input + i * elementBytes,
              (uint16_t)(((i * 5u + i / 31u) & 31u) + (i % 97 == 0 ? 200u : 0)),
              elementBytes);

  void *frames[frameCount] = {NULL};
  size_t frameSizes[frameCount] = {0};
  size_t first = 0;
  int failed = 0;
  for (size_t frame = 0; frame < frameCount && !failed; ++frame) {
    frames[frame] = compress_frame(input + first * elementBytes, counts[frame],
                                   elementBytes, 0, 0, &frameSizes[frame]);
    failed = frames[frame] == NULL;
    first += counts[frame];
  }
  char error[512] = {0};
  if (!failed) {
    failed = codec_runner_check(runner, (const void *const *)frames, frameSizes,
                                frameCount, input, total * elementBytes, error,
                                sizeof(error));
    if (failed)
      fprintf(stderr, "test_pfor_decode: pfor of %zu bytes: %s\n", elementBytes,
              error);
  }
  for (size_t frame = 0; frame < frameCount; ++frame)
    free(frames[frame]);
  return failed;
}

static int run_width(const char *modules, size_t elementBytes) {
  static const struct {
    size_t width, rows;
    uint32_t planes;
  } shapes[] = {
      {300, 3, 2},   {300, 37, 2}, {17, 16, 3},   {256, 31, 1},  {5, 40, 1},
      {1, 50, 1},    {1000, 1, 1}, {64, 64, 1},   {2100, 19, 1}, {4500, 2, 2},
      {1024, 17, 1}, {3073, 1, 1}, {640, 160, 1}, {300, 200, 2},
  };
  char error[512] = {0};
  CodecRunner *pfor =
      codec_runner_open(&geozl_pfor_gpu_codec, GPU_BACKEND, modules,
                        elementBytes, error, sizeof(error));
  CodecRunner *planar =
      pfor == NULL
          ? NULL
          : codec_runner_open(&geozl_planar_zigzag_pfor_gpu_codec, GPU_BACKEND,
                              modules, elementBytes, error, sizeof(error));
  int failed = planar == NULL;
  if (failed)
    fprintf(stderr, "test_pfor_decode: %s\n", error);
  else
    failed = run_pfor(pfor, elementBytes);
  for (size_t i = 0; i < sizeof(shapes) / sizeof(shapes[0]) && !failed; ++i)
    failed = run_planar(planar, elementBytes, shapes[i].width, shapes[i].rows,
                        shapes[i].planes, i == 0);
  codec_runner_close(planar);
  codec_runner_close(pfor);
  return failed;
}

int main(int argc, char **argv) {
  if (argc != 2) {
    fprintf(stderr, "usage: test_pfor_decode MODULE_FOLDER\n");
    return 2;
  }
  if (run_width(argv[1], 1) || run_width(argv[1], 2))
    return 1;
  puts("test_pfor_decode: ok");
  return 0;
}
