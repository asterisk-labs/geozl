// Decodes batches that mix device and host codecs through geozl/gpu.h and
// checks every copied sample against the CPU decoder.

#include "geozl/dtype.h"
#include "geozl/geozl.h"
#include "geozl/gpu.h"

#include "capture_frame_builder.h"
#include "chains.h"

#include "api/chain.h"
#include "codecs/lanes/graph_lanes.h"
#include "codecs/lanes/pivco_lanes.h"
#include "codecs/pfor/graph_pfor.h"
#include "codecs/planar_zigzag_lanes/graph_planar_zigzag_lanes.h"
#include "codecs/planar_zigzag_pfor/encode_planar_zigzag_pfor_kernel.h"
#include "codecs/planar_zigzag_pfor/graph_planar_zigzag_pfor.h"
#include "common/endian.h"
#include "runtime/platform.h"
#include "runtime/runtime.h"

#include "openzl/zl_compress.h"
#include "openzl/zl_input.h"
#include "openzl/zl_segmenter.h"

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int testDevice =
#ifdef __APPLE__
    GEOZL_GPU_DEVICE_METAL;
#else
    GEOZL_GPU_DEVICE_CUDA;
#endif

#define MAX_FRAMES 64
#define MAX_COPIES 256

typedef struct {
  uint32_t planes, rows, width;
} Shape;

typedef struct {
  uint8_t *data[MAX_FRAMES];
  GeozlGpuFrame frames[MAX_FRAMES];
  uint8_t *decoded[MAX_FRAMES];
  size_t count;
  GeozlGpuCopy copies[MAX_COPIES];
  size_t copyCount;
  size_t targetBytes;
} Batch;

static const Shape shapes[] = {{3, 20, 300}, {1, 64, 64}, {2, 7, 513}};

// The host decodes the frames of these.
static const Chain zstdChain = {"planar, zigzag, zstd",
                                3,
                                {{.kind = GEOZL_CODEC_PLANAR, .axis = -2},
                                 {.kind = GEOZL_OPENZL_ZIGZAG},
                                 {.kind = GEOZL_OPENZL_ZSTD}}};
static const Chain deltaChain = {
    "delta, pfor",
    2,
    {{.kind = GEOZL_CODEC_DELTA, .axis = -1}, {.kind = GEOZL_CODEC_PFOR}}};

// Shifted targets must stay aligned even on Vulkan devices needing 256 bytes.
static size_t round_up_test(size_t bytes) { return (bytes + 255) / 256 * 256; }

static uint64_t state = 0x9e3779b97f4a7c15u;

static uint32_t next_random(void) {
  state ^= state << 13;
  state ^= state >> 7;
  state ^= state << 17;
  return (uint32_t)state;
}

// Smooth rows with a little noise, the kind of data the predictors expect.
static void fill(uint8_t *out, size_t count, size_t width, size_t bytes) {
  uint32_t value = 1000;
  for (size_t i = 0; i < count; ++i) {
    if (i % width == 0)
      value = 1000 + next_random() % 64;
    value += next_random() % 7 - 3;
    if (bytes == 1)
      out[i] = (uint8_t)value;
    else if (bytes == 2)
      ((uint16_t *)out)[i] = (uint16_t)value;
    else
      ((uint32_t *)out)[i] = value;
  }
}

static int dtype_of(size_t bytes) {
  return bytes == 1 ? GEOZL_DT_U8 : bytes == 2 ? GEOZL_DT_U16 : GEOZL_DT_U32;
}

// Takes source, and keeps there what the CPU decodes.
static int add_tensor(Batch *batch, const Chain *chain, const Shape *shape,
                      size_t bytes, uint8_t *source) {
  const size_t axes[] = {shape->planes, shape->rows, shape->width};
  const size_t count = axes[0] * axes[1] * axes[2];
  const size_t bound = ZL_compressBound(count * bytes);
  uint8_t *frame = malloc(bound);
  char error[256];
  size_t size = 0, decoded = 0;
  if (source == NULL || frame == NULL) {
    free(source);
    free(frame);
    return 1;
  }
  if (geozl_2d_compress_c(chain->codecs, chain->length, dtype_of(bytes), axes,
                          3, source, NULL, 0, frame, bound, &size, error,
                          sizeof(error)) != 0 ||
      (geozl_chain_is_lossy(chain->codecs, chain->length) &&
       geozl_2d_decompress_c(frame, size, source, count * bytes, &decoded, 1,
                             error, sizeof(error)) != 0)) {
    fprintf(stderr, "%s: %s\n", chain->name, error);
    free(source);
    free(frame);
    return 1;
  }
  const size_t i = batch->count++;
  batch->data[i] = frame;
  batch->decoded[i] = source;
  batch->frames[i] = (GeozlGpuFrame){frame, size, count * bytes};
  return 0;
}

static int add_frame(Batch *batch, const Chain *chain, const Shape *shape,
                     size_t bytes) {
  const size_t count = (size_t)shape->planes * shape->rows * shape->width;
  uint8_t *source = malloc(count * bytes);
  if (source != NULL)
    fill(source, count, shape->width, bytes);
  return add_tensor(batch, chain, shape, bytes, source);
}

static uint32_t hill(size_t at, size_t half) {
  at %= 2 * half;
  return (uint32_t)(at < half ? at : 2 * half - at);
}

// A satellite image for the wavelet codec
typedef struct {
  geozl_codec product;
  Shape shape;
  uint8_t repeat[13]; // of each plane, samples of a pixel along an axis. 0 is 1
} Scene;

// The first sample of the pixel that has sample at. The tensor begins one sample
// inside of a pixel, as a crop can do.
static size_t pixel_start(size_t at, size_t repeat) {
  const size_t first = (at + 1) / repeat * repeat;
  return first == 0 ? 0 : first - 1;
}

// Gives every sample the value of the first one of its pixel. Returns whether
// they had it before.
static int repeat_pixels(uint16_t *samples, const Scene *scene) {
  const size_t rows = scene->shape.rows, cols = scene->shape.width;
  int same = 1;
  for (size_t k = 0; k < scene->shape.planes; ++k) {
    uint16_t *plane = samples + k * rows * cols;
    const size_t repeat = scene->repeat[k] == 0 ? 1 : scene->repeat[k];
    for (size_t i = 0; i < rows * cols; ++i) {
      const size_t first = pixel_start(i / cols, repeat) * cols +
                           pixel_start(i % cols, repeat);
      same &= plane[i] == plane[first];
      plane[i] = plane[first];
    }
  }
  return same;
}

// Planes that look alike, with a corner without data. The codec has to find the
// pixels that repeat, otherwise their samples come back different.
static int add_scene(Batch *batch, const Scene *scene) {
  const Shape *shape = &scene->shape;
  const size_t plane = (size_t)shape->rows * shape->width;
  uint16_t *source = malloc(shape->planes * plane * sizeof(*source));
  for (size_t i = 0; source != NULL && i < shape->planes * plane; ++i) {
    const size_t k = i / plane, y = i % plane / shape->width,
                 x = i % shape->width;
    source[i] = (uint16_t)(3 * y + 2 * x < 40
                               ? 0
                               : 900 + 60 * k + (9 + k) * hill(x + 2 * y, 70) +
                                     5 * hill(3 * x + y, 40) +
                                     next_random() % 32);
  }
  if (source != NULL)
    repeat_pixels(source, scene);
  const Chain chain = {
      geozl_codec_name(scene->product.kind), 1, {scene->product}};
  if (add_tensor(batch, &chain, shape, 2, (uint8_t *)source) != 0)
    return 1;
  if (repeat_pixels((uint16_t *)batch->decoded[batch->count - 1], scene))
    return 0;
  fprintf(stderr, "%s: the pixels do not repeat\n", chain.name);
  return 1;
}

// Each frame lands whole, then cropped from its last plane into padded rows,
// then every other sample of its first plane.
static void add_copies(Batch *batch, size_t frame, const Shape *shape,
                       size_t bytes) {
  const size_t row = shape->width * bytes;
  const size_t plane = shape->rows * row;
  GeozlGpuCopy *copy = &batch->copies[batch->copyCount];
  copy[0] = (GeozlGpuCopy){frame,
                           0,
                           row,
                           bytes,
                           batch->targetBytes,
                           row,
                           bytes,
                           shape->width,
                           shape->planes * shape->rows};
  batch->targetBytes += plane * shape->planes;
  const uint32_t width = shape->width - 5, rows = shape->rows - 3;
  copy[1] = (GeozlGpuCopy){frame,
                           (shape->planes - 1) * plane + 2 * row + 3 * bytes,
                           row,
                           bytes,
                           batch->targetBytes,
                           (width + 5) * bytes,
                           bytes,
                           width,
                           rows};
  batch->targetBytes += (size_t)(width + 5) * rows * bytes;
  copy[2] = (GeozlGpuCopy){
      frame,   row,       row,          bytes,          batch->targetBytes,
      2 * row, 2 * bytes, shape->width, shape->rows - 1};
  batch->targetBytes += 2 * plane;
  batch->copyCount += 3;
}

static void add_whole_copy(Batch *batch, size_t frame, size_t bytes) {
  const size_t size = batch->frames[frame].decodedBytes;
  batch->copies[batch->copyCount++] = (GeozlGpuCopy){frame,
                                                     0,
                                                     size,
                                                     bytes,
                                                     batch->targetBytes,
                                                     size,
                                                     bytes,
                                                     (uint32_t)(size / bytes),
                                                     1};
  batch->targetBytes += size;
}

static void expect(const Batch *batch, size_t sampleBytes, uint8_t *want,
                   uint8_t *written) {
  for (size_t c = 0; c < batch->copyCount; ++c) {
    const GeozlGpuCopy *copy = &batch->copies[c];
    for (uint32_t r = 0; r < copy->rows; ++r) {
      for (uint32_t x = 0; x < copy->width; ++x) {
        const size_t from =
            copy->source + r * copy->sourceRow + x * copy->sourceStep;
        const size_t to = copy->destination + r * copy->destinationRow +
                          x * copy->destinationStep;
        memcpy(want + to, batch->decoded[copy->frame] + from, sampleBytes);
        memset(written + to, 1, sampleBytes);
      }
    }
  }
}

// The second pass writes behind an offset into the same memory.
static int run_shifted(GeozlGpu *gpu, const Batch *batch, size_t sampleBytes,
                       size_t elementBytes, const char *name,
                       const uint8_t forceHost[], size_t shift) {
  char error[512];
  GeozlGpuMemory *memory =
      geozl_gpu_alloc(gpu, batch->targetBytes + shift, error, sizeof(error));
  uint8_t *got = malloc(batch->targetBytes + shift);
  uint8_t *want = calloc(1, batch->targetBytes);
  uint8_t *written = calloc(1, batch->targetBytes);
  int failed = 1;
  if (memory == NULL || got == NULL || want == NULL || written == NULL) {
    fprintf(stderr, "%s: allocation failed: %s\n", name, error);
    goto done;
  }
  expect(batch, sampleBytes, want, written);
  for (int pass = 0; pass < 2; ++pass) {
    const size_t offset = pass == 0 ? 0 : shift;
    const GeozlGpuTarget target = {geozl_gpu_pointer(memory), offset,
                                   batch->targetBytes, NULL};
    if (geozl_gpu_decode(gpu, batch->frames, batch->count, batch->copies,
                         batch->copyCount, sampleBytes, elementBytes, &target,
                         forceHost, NULL, error, sizeof(error)) != 0 ||
        geozl_gpu_download(gpu, memory, 0, got, batch->targetBytes + shift,
                           error, sizeof(error)) != 0) {
      fprintf(stderr, "%s: %s\n", name, error);
      goto done;
    }
    for (size_t i = 0; i < batch->targetBytes; ++i) {
      if (written[i] && got[offset + i] != want[i]) {
        fprintf(stderr, "%s: byte %zu is %u, want %u\n", name, i,
                got[offset + i], want[i]);
        goto done;
      }
    }
  }
  failed = 0;

done:
  geozl_gpu_free(memory);
  free(written);
  free(want);
  free(got);
  return failed;
}

static int run_with_host_flags(GeozlGpu *gpu, const Batch *batch,
                               size_t sampleBytes, size_t elementBytes,
                               const char *name, const uint8_t forceHost[]) {
  return run_shifted(gpu, batch, sampleBytes, elementBytes, name, forceHost,
                     256);
}

static int run(GeozlGpu *gpu, const Batch *batch, size_t sampleBytes,
               size_t elementBytes, const char *name) {
  return run_with_host_flags(gpu, batch, sampleBytes, elementBytes, name, NULL);
}

static void clear(Batch *batch) {
  for (size_t i = 0; i < batch->count; ++i) {
    free(batch->data[i]);
    free(batch->decoded[i]);
  }
  memset(batch, 0, sizeof(*batch));
}

static int check_mixed(GeozlGpu *gpu, size_t bytes) {
  static const Chain *const chains[] = {&planarPforChain,  &pforChain,
                                        &planarLanesChain, &lanesChain,
                                        &zstdChain,        &deltaChain};
  Batch batch = {0};
  int failed = 0;
  for (size_t r = 0; r < sizeof(chains) / sizeof(chains[0]) && !failed; ++r) {
    for (size_t s = 0; s < sizeof(shapes) / sizeof(shapes[0]); ++s) {
      if (add_frame(&batch, chains[r], &shapes[s], bytes) != 0) {
        failed = 1;
        break;
      }
      add_copies(&batch, batch.count - 1, &shapes[s], bytes);
    }
  }
  // A frame this short is stored without a codec.
  const Shape stored = {1, 1, 7};
  if (!failed)
    failed = add_frame(&batch, &planarPforChain, &stored, bytes);
  if (!failed)
    add_whole_copy(&batch, batch.count - 1, bytes);
  char name[32];
  snprintf(name, sizeof(name), "mixed u%zu", bytes * 8);
  if (!failed)
    failed = run(gpu, &batch, bytes, bytes, name);
  clear(&batch);
  return failed;
}

// The planner spreads the rows of a tall plane among short ones over tasks.
static int check_plane_heights(GeozlGpu *gpu, size_t bytes) {
  static const Shape heights[] = {{1, 500, 257}, {6, 1, 300},  {1, 2, 4000},
                                  {3, 40, 64},   {2, 3, 1000}, {1, 1, 5000}};
  Batch batch = {0};
  int failed = 0;
  for (size_t s = 0; s < sizeof(heights) / sizeof(heights[0]) && !failed; ++s) {
    failed = add_frame(&batch, &planarLanesChain, &heights[s], bytes);
    if (!failed)
      add_whole_copy(&batch, batch.count - 1, bytes);
  }
  char name[32];
  snprintf(name, sizeof(name), "plane heights u%zu", bytes * 8);
  if (!failed)
    failed = run(gpu, &batch, bytes, bytes, name);
  clear(&batch);
  return failed;
}

static const Scene scenes[] = {
    {{.kind = GEOZL_CODEC_EC_L1C, .error = 20}, {13, 70, 200}, {0}},
    {{.kind = GEOZL_CODEC_EC_L2A, .error = 3}, {12, 96, 64}, {0}},
    {{.kind = GEOZL_CODEC_EC_LANDSAT_L1, .error = 100}, {11, 65, 131}, {0}},
    {{.kind = GEOZL_CODEC_EC_LANDSAT_L2, .error = 72.7}, {8, 40, 90}, {0}},
    {{.kind = GEOZL_CODEC_EC_L2A, .error = 0.1}, {12, 5, 7}, {0}},
    // the bands of 60, 20 and 10 m as they come
    {{.kind = GEOZL_CODEC_EC_L1C, .error = 9},
     {13, 61, 140},
     {6, 1, 1, 1, 2, 2, 2, 1, 2, 6, 6, 2, 2}},
    // pixels 4 and 5 times as large, which those satellites do not have
    {{.kind = GEOZL_CODEC_EC_L2A, .error = 9},
     {12, 83, 121},
     {5, 1, 1, 1, 4, 4, 4, 1, 4, 5, 4, 4}},
};
#define SCENES (sizeof(scenes) / sizeof(scenes[0]))

// Alone straight to their place, then with other codecs and cropped.
static int check_wavelet(GeozlGpu *gpu) {
  static const Chain *const others[] = {&planarPforChain, &planarLanesChain,
                                        &zstdChain};
  int failed = 0;
  for (int mixed = 0; mixed < 2 && !failed; ++mixed) {
    Batch batch = {0};
    for (size_t i = 0; i < SCENES && !failed; ++i) {
      const Shape *shape = &scenes[i].shape;
      failed = add_scene(&batch, &scenes[i]);
      if (!failed && (!mixed || shape->rows < 40))
        add_whole_copy(&batch, batch.count - 1, 2);
      else if (!failed)
        add_copies(&batch, batch.count - 1, shape, 2);
      if (!failed && mixed && i < 3) {
        failed = add_frame(&batch, others[i], &shapes[i], 2);
        if (!failed)
          add_copies(&batch, batch.count - 1, &shapes[i], 2);
      }
    }
    if (!failed)
      failed = run(gpu, &batch, 2, 2, mixed ? "wavelet, mixed" : "wavelet");
    clear(&batch);
  }
  return failed;
}

// Without checksums a damaged frame is refused by the host, by the kernels or
// decodes to something else, and the next call works.
static int check_damaged_wavelet(void) {
  char error[512];
  GeozlGpu *gpu =
      geozl_gpu_create(testDevice, 0, 2, 1 << 20, 0, error, sizeof(error));
  Batch batch = {0};
  int failed = gpu == NULL || add_scene(&batch, &scenes[0]);
  GeozlGpuMemory *memory = NULL;
  size_t marked = 0, late = 0;
  if (!failed) {
    add_whole_copy(&batch, 0, 2);
    memory = geozl_gpu_alloc(gpu, batch.targetBytes, error, sizeof(error));
    failed = memory == NULL;
  }
  const GeozlGpuTarget target = {geozl_gpu_pointer(memory), 0,
                                 batch.targetBytes, NULL};
  for (size_t k = 0; k < batch.frames[0].size && !failed;
       k += batch.frames[0].size / 40) {
    uint8_t status = 0;
    batch.data[0][k] ^= 0x41;
    if (geozl_gpu_decode(gpu, batch.frames, 1, batch.copies, 1, 2, 2, &target,
                         NULL, &status, error, sizeof(error)) != 0 ||
        geozl_gpu_synchronize(gpu, error, sizeof(error)) != 0) {
      failed = strstr(error, "frame 0: invalid wavelet payload") == NULL;
      ++late;
    }
    marked += status;
    batch.data[0][k] ^= 0x41;
  }
  if (failed || marked == 0 || late == 0)
    fprintf(stderr, "damaged wavelet: %s, %zu by the host, %zu later\n", error,
            marked, late);
  failed = failed || marked == 0 || late == 0 ||
           run(gpu, &batch, 2, 2, "after damaged wavelet frames");
  geozl_gpu_free(memory);
  clear(&batch);
  geozl_gpu_destroy(gpu);
  return failed;
}

// Four-byte samples and frames read as pairs of two-byte samples stay on the
// host path but still go through the place kernel.
static int check_host_widths(GeozlGpu *gpu) {
  Batch batch = {0};
  const Shape shape = {2, 9, 40};
  int failed = add_frame(&batch, &zstdChain, &shape, 4) ||
               add_frame(&batch, &planarPforChain, &shape, 4);
  for (size_t i = 0; !failed && i < batch.count; ++i)
    add_copies(&batch, i, &shape, 4);
  if (!failed)
    failed = run(gpu, &batch, 4, 4, "u32");
  clear(&batch);

  if (!failed)
    failed = add_frame(&batch, &planarPforChain, &shape, 2);
  if (!failed) {
    const Shape pairs = {2, 9, 20};
    add_copies(&batch, 0, &pairs, 4);
    failed = run(gpu, &batch, 4, 2, "u16 pairs");
  }
  clear(&batch);
  return failed;
}

// place cuts a long row into shorter ones and a rest. Every frame lands one
// sample after the end of the last one, so nothing is aligned.
static int check_long_rows(GeozlGpu *gpu, size_t sampleBytes,
                           size_t elementBytes) {
  static const uint32_t widths[] = {9001, 1, 1023, 1024, 1025, 2048, 3000};
  enum { FRAMES = 2 * sizeof(widths) / sizeof(widths[0]) };
  Batch batch = {0};
  int failed = 0;
  for (size_t i = 0; i < FRAMES && !failed; ++i) {
    const Shape row = {1, 1,
                       (uint32_t)(widths[i / 2] * sampleBytes / elementBytes)};
    // The host decodes the first one of each width.
    failed = add_frame(&batch, i % 2 == 0 ? &zstdChain : &planarPforChain, &row,
                       elementBytes);
    batch.targetBytes += sampleBytes;
    if (!failed)
      add_whole_copy(&batch, i, sampleBytes);
  }
  char name[32];
  snprintf(name, sizeof(name), "long rows u%zu", sampleBytes * 8);
  if (!failed)
    failed = run(gpu, &batch, sampleBytes, elementBytes, name);
  clear(&batch);
  return failed;
}

// If set, want must appear in the error.
static int refuses_with(GeozlGpu *gpu, const Batch *batch,
                        const GeozlGpuCopy *copy, size_t decodedBytes,
                        size_t offset, const char *name, const char *want) {
  char error[512];
  GeozlGpuMemory *memory = geozl_gpu_alloc(gpu, 4096, error, sizeof(error));
  if (memory == NULL) {
    fprintf(stderr, "%s: %s\n", name, error);
    return 1;
  }
  GeozlGpuFrame frame = batch->frames[0];
  frame.decodedBytes = decodedBytes;
  const GeozlGpuTarget target = {geozl_gpu_pointer(memory), offset, 4096, NULL};
  const int decoded = geozl_gpu_decode(gpu, &frame, 1, copy, 1, 2, 2, &target,
                                       NULL, NULL, error, sizeof(error)) == 0;
  geozl_gpu_synchronize(gpu, NULL, 0);
  geozl_gpu_free(memory);
  if (decoded || error[0] == '\0') {
    fprintf(stderr, "%s was accepted\n", name);
    return 1;
  }
  if (want != NULL && strstr(error, want) == NULL) {
    fprintf(stderr, "%s: %s\n", name, error);
    return 1;
  }
  return 0;
}

static int refuses(GeozlGpu *gpu, const Batch *batch, const GeozlGpuCopy *copy,
                   size_t decodedBytes, const char *name) {
  return refuses_with(gpu, batch, copy, decodedBytes, 0, name, NULL);
}

static int check_refusals(GeozlGpu *gpu) {
  Batch batch = {0};
  const Shape shape = {1, 16, 32};
  if (add_frame(&batch, &planarPforChain, &shape, 2) != 0)
    return 1;
  const size_t bytes = batch.frames[0].decodedBytes;
  GeozlGpuCopy copy = {0, 0, 64, 2, 0, 64, 2, 32, 16};
  int failed = refuses(gpu, &batch, &copy, bytes - 2, "a short frame size");
  copy.rows = 17;
  failed |= refuses(gpu, &batch, &copy, bytes, "a copy past its frame");
  copy.rows = 16;
  copy.destination = 4096 - 64;
  failed |= refuses(gpu, &batch, &copy, bytes, "a copy past the target");
  copy.destination = 1;
  failed |= refuses(gpu, &batch, &copy, bytes, "an unaligned copy");
  copy.destination = 0;
  failed |= refuses_with(gpu, &batch, &copy, bytes, 1, "an unaligned target",
                         "unaligned GPU target");
  failed |= refuses_with(gpu, &batch, &copy, bytes, SIZE_MAX - 1,
                         "a target past the address space",
                         "invalid GPU decode input");
  GeozlGpuCopy tall = {0, 0, 0, 2, 0, 0, 2, 1, UINT32_MAX};
  failed |= refuses(gpu, &batch, &tall, bytes, "a copy repeating one row");
  GeozlGpuCopy wide = {0, 0, 0, 0, 0, 0, 0, 2, 1};
  failed |=
      refuses_with(gpu, &batch, &wide, bytes, 0, "a copy repeating one sample",
                   "a copy reaches outside its frame or the target");
  batch.data[0][batch.frames[0].size / 2] ^= 0x5a;
  failed |= refuses(gpu, &batch, &copy, bytes, "a corrupted frame");
  clear(&batch);
  return failed;
}

static int check_download_refusals(GeozlGpu *gpu) {
  char error[256] = "";
  uint8_t byte = 0;
  GeozlGpuMemory *memory = geozl_gpu_alloc(gpu, 16, error, sizeof(error));
  if (memory == NULL) {
    fprintf(stderr, "download refusals: %s\n", error);
    return 1;
  }
  int failed = 0;
  if (geozl_gpu_download(gpu, memory, 0, &byte, 17, error, sizeof(error)) ==
          0 ||
      strcmp(error, "invalid GPU download") != 0) {
    fprintf(stderr, "a download past the allocation: %s\n", error);
    failed = 1;
  }
  if (geozl_gpu_download(gpu, memory, 16, &byte, 1, error, sizeof(error)) ==
          0 ||
      geozl_gpu_download(NULL, memory, 17, &byte, 0, error, sizeof(error)) ==
          0) {
    fprintf(stderr, "a download from outside the allocation was accepted\n");
    failed = 1;
  }
  if (geozl_gpu_download(gpu, memory, 0, NULL, 1, error, sizeof(error)) == 0) {
    fprintf(stderr, "a download into NULL was accepted\n");
    failed = 1;
  }
  if (geozl_gpu_download(gpu, memory, 0, NULL, 0, error, sizeof(error)) != 0) {
    fprintf(stderr, "an empty download: %s\n", error);
    failed = 1;
  }
  geozl_gpu_free(memory);
  return failed;
}

// Any range of the target comes back, with the decoder or after it is gone.
static int check_download_ranges(void) {
  static const size_t ranges[][2] = {{0, 1},   {1, 7},      {2, 4096},
                                     {3, 255}, {255, 1025}, {4091, 5}};
  enum { RANGES = sizeof(ranges) / sizeof(ranges[0]) };
  const Shape shape = {1, 64, 64};
  char error[512];
  GeozlGpu *gpu =
      geozl_gpu_create(testDevice, 0, 1, 1 << 20, 1, error, sizeof(error));
  GeozlGpuMemory *memory =
      gpu == NULL ? NULL : geozl_gpu_alloc(gpu, 8192, error, sizeof(error));
  Batch batch = {0};
  int failed = memory == NULL || add_frame(&batch, &planarPforChain, &shape, 1);
  if (!failed) {
    add_whole_copy(&batch, 0, 1);
    const GeozlGpuTarget target = {geozl_gpu_pointer(memory), 0,
                                   batch.targetBytes, NULL};
    failed = geozl_gpu_decode(gpu, batch.frames, 1, batch.copies, 1, 1, 1,
                              &target, NULL, NULL, error, sizeof(error)) != 0;
  }
  for (size_t i = 0; i < 2 * RANGES && !failed; ++i) {
    const size_t *range = ranges[i % RANGES];
    uint8_t got[4096];
    if (i == RANGES) {
      geozl_gpu_destroy(gpu);
      gpu = NULL;
    }
    const size_t bytes = range[0] + range[1] > batch.targetBytes
                             ? batch.targetBytes - range[0]
                             : range[1];
    failed = geozl_gpu_download(gpu, memory, range[0], got, bytes, error,
                                sizeof(error)) != 0;
    if (!failed && memcmp(got, batch.decoded[0] + range[0], bytes) != 0) {
      snprintf(error, sizeof(error), "%zu bytes from %zu differ", bytes,
               range[0]);
      failed = 1;
    }
  }
  if (failed)
    fprintf(stderr, "download ranges: %s\n", error);
  geozl_gpu_free(memory);
  geozl_gpu_destroy(gpu);
  clear(&batch);
  return failed;
}

// Kernel errors name the frame and do not poison the next batch.
static int check_kernel_refusals(void) {
  char error[512];
  GeozlGpu *gpu =
      geozl_gpu_create(testDevice, 0, 2, 1 << 20, 0, error, sizeof(error));
  if (gpu == NULL) {
    fprintf(stderr, "kernel refusals: %s\n", error);
    return 1;
  }
  Batch batch = {0};
  const Shape shape = {1, 40, 300};
  const size_t count = (size_t)shape.rows * shape.width;
  int failed = add_frame(&batch, &pforChain, &shape, 2) ||
               add_frame(&batch, &planarPforChain, &shape, 2);
  size_t at = SIZE_MAX;
  if (!failed) {
    add_whole_copy(&batch, 0, 2);
    add_whole_copy(&batch, 1, 2);
    const size_t bound =
        planar_zigzag_pfor_bound(count, 2, shape.width, shape.planes);
    uint8_t *payload = malloc(bound);
    size_t size = 0;
    if (payload != NULL &&
        planar_zigzag_pfor_encode(payload, bound, &size, batch.decoded[1],
                                  shape.width, count, 2, shape.planes) == 0) {
      const uint8_t *frame = batch.data[1];
      for (size_t i = 0; i + size <= batch.frames[1].size && at == SIZE_MAX;
           ++i)
        if (memcmp(frame + i, payload, size) == 0)
          at = i;
    }
    free(payload);
    failed = at == SIZE_MAX;
    if (failed)
      fprintf(stderr, "kernel refusals: payload not found in the frame\n");
  }
  GeozlGpuMemory *memory =
      failed ? NULL
             : geozl_gpu_alloc(gpu, batch.targetBytes, error, sizeof(error));
  if (!failed && memory == NULL) {
    fprintf(stderr, "kernel refusals: %s\n", error);
    failed = 1;
  }
  // Each rejected CUDA batch reports exactly once, and an invalid call after
  // them reports only itself.
  if (!failed) {
    const uint8_t b = batch.data[1][at];
    batch.data[1][at] = 0x7F;
    const GeozlGpuTarget target = {geozl_gpu_pointer(memory), 0,
                                   batch.targetBytes, NULL};
    int refusals = 0;
    for (int step = 0; step < 6; ++step) {
      error[0] = '\0';
      const int invalid = step == 2;
      const int status =
          step < 3
              ? geozl_gpu_decode(gpu, batch.frames, batch.count, batch.copies,
                                 batch.copyCount, invalid ? 3 : 2, 2, &target,
                                 NULL, NULL, error, sizeof(error))
              : geozl_gpu_synchronize(gpu, error, sizeof(error));
      const char *want = invalid ? "invalid GPU decode input"
                                 : "frame 1: invalid PFOR block header";
      if ((invalid && status == 0) ||
          (status != 0 && strstr(error, want) == NULL)) {
        fprintf(stderr, "kernel refusals: %s\n", error);
        failed = 1;
      }
      refusals += !invalid && status != 0;
    }
    if (!failed && refusals != 2) {
      fprintf(stderr, "%d of two refused calls were reported\n", refusals);
      failed = 1;
    }
    batch.data[1][at] = b;
  }
  geozl_gpu_free(memory);
  if (!failed)
    failed = run(gpu, &batch, 2, 2, "after a refused frame");
  clear(&batch);
  geozl_gpu_destroy(gpu);
  return failed;
}

static int check_capture_errors(GeozlGpu *gpu) {
  uint8_t frame[1024];
  uint8_t header[LANES_HEADER_FIXED + GEOZL_PIVCO_LANE_HEADER_SIZE] =
      {0};
  geozl_st_le64(header, 1024);
  header[8] = 1;
  geozl_st_le32(header + 9, 32768);
  header[13] = GEOZL_PIVCO_LANE_PIVCO;
  geozl_st_le16(header + 14, 1);
  // Two planes in 64 samples whose rows would be 6 wide.
  uint8_t planar[PLANAR_ZIGZAG_LANES_HEADER_FIXED +
                 GEOZL_PIVCO_LANE_HEADER_SIZE] = {0};
  geozl_st_le64(planar, 64);
  planar[8] = 1;
  geozl_st_le32(planar + 9, 6);
  geozl_st_le32(planar + 13, 2);
  geozl_st_le32(planar + 17, 32768);
  planar[PLANAR_ZIGZAG_LANES_HEADER_FIXED] = GEOZL_PIVCO_LANE_PIVCO;
  geozl_st_le16(planar + PLANAR_ZIGZAG_LANES_HEADER_FIXED + 1, 1);

  const CaptureFramePlan plans[] = {
      {.ctid = GEOZL_CTID_LANES,
       .header = header,
       .headerSize = sizeof(header),
       .outputCount = 2,
       .numericOutputs = 1,
       .outputBytes = {1, 0}},
      {.ctid = GEOZL_CTID_PFOR,
       .header = header,
       .headerSize = PFOR_HEADER_SIZE,
       .outputCount = 1,
       .outputBytes = {1, 0}},
      {.ctid = GEOZL_CTID_PLANAR_ZIGZAG_LANES,
       .header = planar,
       .headerSize = sizeof(planar),
       .outputCount = 2,
       .numericOutputs = 1,
       .outputBytes = {1, 0}},
      {.ctid = GEOZL_CTID_PLANAR_ZIGZAG_PFOR,
       .header = planar,
       .headerSize = PLANAR_ZIGZAG_PFOR_HEADER_SIZE,
       .outputCount = 1,
       .outputBytes = {1, 0}},
  };
  char error[512];
  GeozlGpuMemory *memory = geozl_gpu_alloc(gpu, 64, error, sizeof(error));
  if (memory == NULL)
    return 1;
  const GeozlGpuTarget target = {geozl_gpu_pointer(memory), 0, 64, NULL};
  const GeozlGpuCopy copy = {0, 0, 0, 1, 0, 0, 1, 64, 1};
  int failed = 0;
  for (size_t i = 0; i < sizeof(plans) / sizeof(plans[0]); ++i) {
    const size_t frameSize =
        capture_test_build_frame(frame, sizeof(frame), 64, &plans[i]);
    const GeozlGpuFrame input = {frame, frameSize, 64};
    error[0] = '\0';
    if (frameSize == 0 ||
        geozl_gpu_decode(gpu, &input, 1, &copy, 1, 1, 1, &target, NULL, NULL,
                         error, sizeof(error)) == 0 ||
        strstr(error, "invalid compressed frame") == NULL) {
      fprintf(stderr, "an inconsistent GPU codec header was accepted: %s\n",
              error);
      failed = 1;
      break;
    }
  }
  geozl_gpu_free(memory);
  return failed;
}

enum { SEGMENT_SAMPLES = 32768 };
static ZL_GraphID segmentGraphs[2];

static ZL_Report split_frame(ZL_Segmenter *ctx) {
  for (size_t i = 0; i < 2; ++i) {
    const ZL_Input *input = ZL_Segmenter_getInput(ctx, 0);
    if (ZL_Input_numElts(input) < SEGMENT_SAMPLES)
      return ZL_returnError(ZL_ErrorCode_GENERIC);
    size_t count = SEGMENT_SAMPLES;
    ZL_Report report =
        ZL_Segmenter_processChunk(ctx, &count, 1, segmentGraphs[i], NULL);
    if (ZL_isError(report))
      return report;
  }
  return ZL_returnSuccess();
}

static int add_segmented_frame(Batch *batch, size_t bytes, int firstStore,
                               int secondStore) {
  enum { COUNT = 2 * SEGMENT_SAMPLES };
  const size_t outputBytes = COUNT * bytes;
  const size_t bound = ZL_compressBound(outputBytes);
  uint8_t *source = malloc(outputBytes);
  uint8_t *frame = malloc(bound);
  ZL_Compressor *compressor = ZL_Compressor_create();
  ZL_CCtx *cctx = ZL_CCtx_create();
  ZL_TypedRef *ref = NULL;
  int failed = 1;
  if (source == NULL || frame == NULL || compressor == NULL || cctx == NULL)
    goto done;
  fill(source, COUNT, 256, bytes);
  ref = ZL_TypedRef_createNumeric(source, bytes, COUNT);
  if (ref == NULL)
    goto done;
  const ZL_NodeID node = bytes == 1 ? geozl_node_pfor(compressor)
                                    : geozl_node_lanes(compressor);
  const ZL_GraphID codec =
      bytes == 1 ? ZL_Compressor_registerStaticGraph_fromNode(
                       compressor, node, ZL_GRAPHLIST(ZL_GRAPH_STORE))
                 : ZL_Compressor_registerStaticGraph_fromNode(
                       compressor, node,
                       ZL_GRAPHLIST(ZL_GRAPH_STORE, ZL_GRAPH_STORE));
  segmentGraphs[0] = firstStore ? ZL_GRAPH_STORE : codec;
  segmentGraphs[1] = secondStore ? ZL_GRAPH_STORE : codec;
  const ZL_SegmenterDesc desc = {
      .name = "two chunks",
      .segmenterFn = split_frame,
      .inputTypeMasks = (const ZL_Type[]){ZL_Type_numeric},
      .numInputs = 1,
      .customGraphs = segmentGraphs,
      .numCustomGraphs = 2};
  const ZL_GraphID graph = ZL_Compressor_registerSegmenter(compressor, &desc);
  if (ZL_isError(ZL_Compressor_selectStartingGraphID(compressor, graph)) ||
      ZL_isError(ZL_CCtx_refCompressor(cctx, compressor)) ||
      ZL_isError(ZL_CCtx_setParameter(cctx, ZL_CParam_formatVersion,
                                     ZL_MAX_FORMAT_VERSION)))
    goto done;
  const ZL_Report report = ZL_CCtx_compressTypedRef(cctx, frame, bound, ref);
  if (ZL_isError(report)) {
    fprintf(stderr, "segmented compression: %s\n",
            ZL_CCtx_getErrorContextString(cctx, report));
    goto done;
  }
  const size_t i = batch->count++;
  batch->data[i] = frame;
  batch->decoded[i] = source;
  batch->frames[i] = (GeozlGpuFrame){frame, ZL_validResult(report), outputBytes};
  frame = NULL;
  source = NULL;
  failed = 0;
done:
  ZL_TypedRef_free(ref);
  ZL_CCtx_free(cctx);
  ZL_Compressor_free(compressor);
  free(frame);
  free(source);
  return failed;
}

static int check_segmented_frames(GeozlGpu *gpu, size_t bytes) {
  static const uint8_t stores[][2] = {{0, 0}, {0, 1}, {1, 0}, {1, 1}};
  Batch batch = {0};
  int failed = 0;
  // First and second chunks independently use the GPU codec or STORE.
  for (size_t i = 0; i < sizeof(stores) / sizeof(stores[0]) && !failed; ++i) {
    failed = add_segmented_frame(&batch, bytes, stores[i][0], stores[i][1]);
    if (!failed)
      add_whole_copy(&batch, batch.count - 1, bytes);
  }
  if (!failed)
    failed = run(gpu, &batch, bytes, bytes, "segmented");
  clear(&batch);
  return failed;
}

static int check_forced_host(GeozlGpu *gpu) {
  Batch batch = {0};
  const Shape shape = {1, 64, 64};
  int failed = add_frame(&batch, &pforChain, &shape, 1) ||
               add_frame(&batch, &planarPforChain, &shape, 1);
  for (size_t i = 0; i < batch.count; ++i)
    add_whole_copy(&batch, i, 1);
  const uint8_t forceHost[] = {1, 0};
  if (!failed)
    failed = run_with_host_flags(gpu, &batch, 1, 1, "forced host", forceHost);
  clear(&batch);
  return failed;
}

// Frames past a backend limit of the scan kernels still decode. The second one
// needs more grid groups than CUDA allows. PivCo takes such frames to the host
// from the codec header, before capture.
static int check_plane_limits(void) {
  char error[512];
  GeozlGpu *gpu =
      geozl_gpu_create(testDevice, 0, 2, 32u << 20, 1, error, sizeof(error));
  if (gpu == NULL) {
    fprintf(stderr, "plane limits: %s\n", error);
    return 1;
  }
  static const Chain *const chains[] = {&planarPforChain, &planarLanesChain};
  const Shape limits[] = {{65536, 1, 1}, {1, 1, 8388481}};
  Batch batch = {0};
  int failed = 0;
  for (size_t r = 0; r < 2 && !failed; ++r) {
    for (size_t i = 0; i < 2 && !failed; ++i) {
      failed = add_frame(&batch, chains[r], &limits[i], 1);
      if (!failed)
        add_whole_copy(&batch, batch.count - 1, 1);
    }
  }
  if (!failed)
    failed = run(gpu, &batch, 1, 1, "plane limits");
  clear(&batch);
  geozl_gpu_destroy(gpu);
  return failed;
}

static int check_batch_limit(GeozlGpu *gpu) {
  Batch batch = {0};
  const Shape shape = {1, 16, 32};
  if (add_frame(&batch, &planarPforChain, &shape, 2) != 0)
    return 1;
  GeozlGpuFrame frames[2] = {batch.frames[0], batch.frames[0]};
  frames[0].decodedBytes = 1200 * 1024;
  frames[1].decodedBytes = 1200 * 1024;
  const GeozlGpuCopy copy = {0, 0, 0, 2, 0, 0, 2, 1, 1};
  char error[512];
  GeozlGpuMemory *memory = geozl_gpu_alloc(gpu, 2, error, sizeof(error));
  if (memory == NULL) {
    clear(&batch);
    return 1;
  }
  const GeozlGpuTarget target = {geozl_gpu_pointer(memory), 0, 2, NULL};
  const int failed = geozl_gpu_decode(gpu, frames, 2, &copy, 1, 2, 2, &target,
                                      NULL, NULL, error, sizeof(error)) == 0 ||
                     strstr(error, "batch limit") == NULL;
  if (failed)
    fprintf(stderr, "an oversized GPU batch was accepted: %s\n", error);
  geozl_gpu_free(memory);
  clear(&batch);
  return failed;
}

// Every other frame is damaged, on each route: device, host and the host
// fallback of small planes. With a status array the damaged frames are marked,
// their samples keep what an earlier call wrote and the others decode.
static int check_frame_status(GeozlGpu *gpu, size_t bytes) {
  static const Chain *const chains[] = {&planarPforChain,  &pforChain,
                                        &planarLanesChain, &lanesChain,
                                        &zstdChain,        &planarLanesChain};
  static const Shape kinds[] = {{3, 20, 300}, {1, 64, 64}, {2, 7, 513},
                                {1, 64, 64},  {1, 64, 64}, {4, 8, 8}};
  enum { KINDS = sizeof(kinds) / sizeof(kinds[0]), FRAMES = 4 * KINDS };
  Batch batch = {0}, before = {0};
  int failed = 0;
  for (size_t i = 0; i < FRAMES && !failed; ++i) {
    failed = add_frame(&batch, chains[i / 4], &kinds[i / 4], bytes) ||
             add_frame(&before, chains[i / 4], &kinds[i / 4], bytes);
    if (!failed) {
      add_whole_copy(&batch, i, bytes);
      add_whole_copy(&before, i, bytes);
    }
  }
  uint8_t damaged[FRAMES] = {0};
  for (size_t i = 1; i < FRAMES && !failed; i += 2) {
    GeozlGpuFrame *frame = &batch.frames[i];
    if (i % 4 == 1) {
      frame->size /= 2;
    } else {
      for (size_t k = frame->size / 2; k < frame->size / 2 + 8; ++k)
        batch.data[i][k] ^= 0x5a;
    }
    damaged[i] = 1;
  }
  char error[512];
  GeozlGpuMemory *memory =
      failed ? NULL
             : geozl_gpu_alloc(gpu, batch.targetBytes, error, sizeof(error));
  uint8_t *got = malloc(batch.targetBytes);
  uint8_t status[FRAMES];
  if (memory == NULL || got == NULL) {
    failed = 1;
    goto done;
  }
  const GeozlGpuTarget target = {geozl_gpu_pointer(memory), 0,
                                 batch.targetBytes, NULL};
  // Without a status array the first damaged frame fails the call.
  error[0] = '\0';
  if (geozl_gpu_decode(gpu, batch.frames, FRAMES, batch.copies, FRAMES, bytes,
                       bytes, &target, NULL, NULL, error, sizeof(error)) == 0 ||
      strstr(error, "frame 1:") == NULL) {
    fprintf(stderr, "a damaged frame was accepted without status: %s\n",
            error);
    failed = 1;
    goto done;
  }
  geozl_gpu_synchronize(gpu, NULL, 0);
  if (geozl_gpu_decode(gpu, before.frames, FRAMES, before.copies, FRAMES,
                       bytes, bytes, &target, NULL, NULL, error,
                       sizeof(error)) != 0 ||
      geozl_gpu_decode(gpu, batch.frames, FRAMES, batch.copies, FRAMES, bytes,
                       bytes, &target, NULL, status, error,
                       sizeof(error)) != 0 ||
      geozl_gpu_synchronize(gpu, error, sizeof(error)) != 0 ||
      geozl_gpu_memory_download(memory, 0, got, batch.targetBytes, error,
                                sizeof(error)) != 0) {
    fprintf(stderr, "frame status u%zu: %s\n", bytes * 8, error);
    failed = 1;
    goto done;
  }
  for (size_t i = 0; i < FRAMES && !failed; ++i) {
    const GeozlGpuCopy *copy = &batch.copies[i];
    const uint8_t *want = damaged[i] ? before.decoded[i] : batch.decoded[i];
    if ((status[i] != 0) != damaged[i] ||
        memcmp(got + copy->destination, want, batch.frames[i].decodedBytes)) {
      fprintf(stderr, "frame status u%zu: frame %zu (%s) has status %u\n",
              bytes * 8, i, chains[i / 4]->name, status[i]);
      failed = 1;
    }
  }

done:
  geozl_gpu_free(memory);
  free(got);
  clear(&before);
  clear(&batch);
  return failed;
}

// Without checksums a damaged PivCo payload reaches the planner. Every damaged
// byte either decodes or marks its frame, and never fails a call with status.
// status may also be the forceHost array.
static int check_planner_status(void) {
  static const Chain *const chains[] = {&lanesChain, &planarLanesChain};
  const Shape shape = {2, 16, 64};
  char error[512];
  GeozlGpu *gpu =
      geozl_gpu_create(testDevice, 0, 2, 1 << 20, 0, error, sizeof(error));
  if (gpu == NULL) {
    fprintf(stderr, "planner status: %s\n", error);
    return 1;
  }
  int failed = 0;
  for (size_t r = 0; r < 2 && !failed; ++r) {
    Batch batch = {0};
    failed = add_frame(&batch, chains[r], &shape, 2);
    GeozlGpuMemory *memory =
        failed ? NULL
               : geozl_gpu_alloc(gpu, batch.frames[0].decodedBytes, error,
                                 sizeof(error));
    if (memory == NULL)
      failed = 1;
    if (!failed)
      add_whole_copy(&batch, 0, 2);
    const GeozlGpuTarget target = {geozl_gpu_pointer(memory), 0,
                                   batch.targetBytes, NULL};
    size_t marked = 0;
    for (size_t k = 0; !failed && k < batch.frames[0].size; ++k) {
      uint8_t status = 1;
      batch.data[0][k] ^= 0xff;
      if (geozl_gpu_decode(gpu, batch.frames, 1, batch.copies, 1, 2, 2,
                           &target, &status, &status, error,
                           sizeof(error)) != 0 ||
          geozl_gpu_synchronize(gpu, error, sizeof(error)) != 0) {
        fprintf(stderr, "planner status: %s byte %zu: %s\n", chains[r]->name, k,
                error);
        failed = 1;
      }
      marked += status;
      status = 0;
      if (!failed &&
          (geozl_gpu_decode(gpu, batch.frames, 1, batch.copies, 1, 2, 2,
                            &target, NULL, &status, error,
                            sizeof(error)) != 0 ||
           geozl_gpu_synchronize(gpu, error, sizeof(error)) != 0)) {
        fprintf(stderr, "planner status: %s byte %zu: %s\n", chains[r]->name, k,
                error);
        failed = 1;
      }
      marked += status;
      batch.data[0][k] ^= 0xff;
    }
    if (!failed && marked == 0) {
      fprintf(stderr, "planner status: no damaged %s frame was marked\n",
              chains[r]->name);
      failed = 1;
    }
    geozl_gpu_free(memory);
    clear(&batch);
  }
  geozl_gpu_destroy(gpu);
  return failed;
}

// Check direct output, the scratch of lanes, misaligned targets and
// overlapping copies.
static int check_direct(GeozlGpu *gpu, size_t bytes) {
  static const Chain *const chains[] = {&planarPforChain, &pforChain,
                                        &planarLanesChain, &lanesChain};
  // The two PFOR codecs, the two with lanes and all four.
  static const size_t mixes[][2] = {{0, 2}, {2, 4}, {0, 4}};
  const Shape shape = {2, 64, 64};
  for (size_t mix = 0; mix < 3; ++mix) {
    Batch batch = {0};
    int failed = 0;
    for (size_t r = mixes[mix][0]; r < mixes[mix][1] && !failed; ++r) {
      for (size_t n = 0; n < 2 && !failed; ++n) {
        failed = add_frame(&batch, chains[r], &shape, bytes);
        if (!failed)
          add_whole_copy(&batch, batch.count - 1, bytes);
      }
    }
    if (!failed)
      failed = run(gpu, &batch, bytes, bytes, "direct");
    if (!failed)
      failed = run_shifted(gpu, &batch, bytes, bytes, "off alignment", NULL,
                           testDevice == GEOZL_GPU_DEVICE_VULKAN ? 256
                                                             : 2 * bytes);
    if (!failed && mix == 2) {
      // Keep the copy contiguous while splitting it into rows.
      for (size_t c = 0; c < batch.copyCount; ++c) {
        GeozlGpuCopy *copy = &batch.copies[c];
        const size_t row = shape.width * bytes;
        copy->sourceRow = row;
        copy->destinationRow = row;
        copy->width = shape.width;
        copy->rows = shape.planes * shape.rows;
      }
      failed = run(gpu, &batch, bytes, bytes, "direct rows");
    }
    clear(&batch);
    if (failed)
      return 1;
  }

  // Mix a host fallback frame with direct frames.
  Batch back = {0};
  int failed = add_frame(&back, chains[0], &shape, bytes) ||
               add_frame(&back, &deltaChain, &shape, bytes) ||
               add_frame(&back, chains[2], &shape, bytes);
  for (size_t i = 0; i < back.count && !failed; ++i)
    add_whole_copy(&back, i, bytes);
  if (!failed)
    failed = run(gpu, &back, bytes, bytes, "direct with a host frame");
  clear(&back);
  if (failed)
    return 1;

  Batch same = {0};
  failed = add_frame(&same, chains[0], &shape, bytes);
  if (!failed) {
    add_whole_copy(&same, 0, bytes);
    same.frames[1] = same.frames[0];
    same.decoded[1] = same.decoded[0];
    same.count = 2;
    same.copies[1] = same.copies[0];
    same.copies[1].frame = 1;
    same.copyCount = 2;
    failed = run(gpu, &same, bytes, bytes, "overlapping frames");
    same.count = 1;
    same.decoded[1] = NULL;
  }
  clear(&same);
  return failed;
}

#ifdef __APPLE__
typedef struct {
  void *stream[2];
} Streams;
static void streams_open(Streams *streams) {
  *streams = (Streams){{NULL, NULL}};
}
static void streams_close(Streams *streams) { (void)streams; }
#else
typedef struct {
  void *stream[2];
  void *library;
  int (*destroy)(void *);
} Streams;

// Two streams of device 0, for calls that move between them. Without them the
// checks below run on the default stream alone.
static void streams_open(Streams *streams) {
  *streams = (Streams){0};
  if (testDevice == GEOZL_GPU_DEVICE_HIP) {
    streams->library = dlopen("libamdhip64.so.7", RTLD_NOW | RTLD_LOCAL);
    if (streams->library == NULL)
      return;
    int (*create)(void **, unsigned) = (int (*)(void **, unsigned))dlsym(
        streams->library, "hipStreamCreateWithFlags");
    streams->destroy =
        (int (*)(void *))dlsym(streams->library, "hipStreamDestroy");
    for (size_t i = 0; i < 2 && create != NULL && streams->destroy != NULL;
         ++i) {
      if (create(&streams->stream[i], 0) != 0)
        streams->stream[i] = NULL;
    }
    return;
  }
  if (testDevice != GEOZL_GPU_DEVICE_CUDA)
    return;
  streams->library = dlopen(CUDA_LIBRARY, RTLD_NOW | RTLD_LOCAL);
  if (streams->library == NULL)
    return;
  int (*init)(unsigned) = (int (*)(unsigned))dlsym(streams->library, "cuInit");
  int (*device)(int *, int) =
      (int (*)(int *, int))dlsym(streams->library, "cuDeviceGet");
  int (*retain)(void **, int) = (int (*)(void **, int))dlsym(
      streams->library, "cuDevicePrimaryCtxRetain");
  int (*current)(void *) =
      (int (*)(void *))dlsym(streams->library, "cuCtxSetCurrent");
  int (*create)(void **, unsigned) =
      (int (*)(void **, unsigned))dlsym(streams->library, "cuStreamCreate");
  streams->destroy =
      (int (*)(void *))dlsym(streams->library, "cuStreamDestroy_v2");
  int id = 0;
  void *context = NULL;
  if (init == NULL || device == NULL || retain == NULL || current == NULL ||
      create == NULL || streams->destroy == NULL || init(0) != 0 ||
      device(&id, 0) != 0 || retain(&context, id) != 0 ||
      current(context) != 0)
    return;
  for (size_t i = 0; i < 2; ++i) {
    if (create(&streams->stream[i], 0) != 0)
      streams->stream[i] = NULL;
  }
}

static void streams_close(Streams *streams) {
  for (size_t i = 0; i < 2; ++i) {
    if (streams->stream[i] != NULL)
      streams->destroy(streams->stream[i]);
  }
  if (streams->library != NULL)
    dlclose(streams->library);
}
#endif

// Check overlapping calls, scratch growth, stream changes and failure cleanup.
static int check_waves(GeozlGpu *gpu, size_t bytes) {
  enum { WAVES = 6 };
  static const Shape growing[WAVES] = {{1, 16, 32},  {2, 7, 513},
                                       {1, 64, 64},  {3, 20, 300},
                                       {1, 256, 512}, {2, 64, 513}};
  static const Chain *const chains[] = {&planarPforChain, &planarLanesChain};
  Batch batches[WAVES];
  memset(batches, 0, sizeof(batches));
  size_t offsets[WAVES + 1] = {0};
  char error[512];
  GeozlGpuMemory *memories[4] = {NULL};
  Streams streams;
  streams_open(&streams);
  uint8_t *got = NULL, *want = NULL, *written = NULL;
  int failed = 0;
#ifndef __APPLE__
  if ((testDevice == GEOZL_GPU_DEVICE_CUDA ||
       testDevice == GEOZL_GPU_DEVICE_HIP) &&
      (streams.stream[0] == NULL || streams.stream[1] == NULL)) {
    fprintf(stderr, "cannot create the streams\n");
    failed = 1;
  }
#endif
  for (size_t i = 0; i < WAVES && !failed; ++i) {
    for (size_t r = 0; r < 2 && !failed; ++r) {
      failed = add_frame(&batches[i], chains[(i + r) % 2], &growing[i], bytes);
      if (!failed && i % 2 == 0)
        add_whole_copy(&batches[i], r, bytes);
      else if (!failed)
        add_copies(&batches[i], r, &growing[i], bytes);
    }
    offsets[i + 1] = offsets[i] + round_up_test(batches[i].targetBytes);
  }
  const size_t total = offsets[WAVES];
  if (!failed) {
    for (size_t i = 0; i < 4 && !failed; ++i) {
      memories[i] = geozl_gpu_alloc(gpu, total, error, sizeof(error));
      failed = memories[i] == NULL;
    }
    got = malloc(total);
    want = calloc(1, total);
    written = calloc(1, total);
    failed = failed || got == NULL || want == NULL || written == NULL;
  }
  for (int round = 0; round < 3 && !failed; ++round) {
    GeozlGpuMemory *memory = memories[round];
    for (size_t i = 0; i < WAVES && !failed; ++i) {
      // Switch streams halfway through the third round.
      void *stream = round == 2 ? streams.stream[i / 3] : NULL;
      const GeozlGpuTarget target = {geozl_gpu_pointer(memory), offsets[i],
                                     batches[i].targetBytes, stream};
      failed = geozl_gpu_decode(gpu, batches[i].frames, batches[i].count,
                                batches[i].copies, batches[i].copyCount, bytes,
                                bytes, &target, NULL, NULL, error,
                                sizeof(error)) != 0;
      if (!failed && round == 0) {
        expect(&batches[i], bytes, want + offsets[i], written + offsets[i]);
      }
    }
    // Download waits for the queued calls on every stream.
    if (!failed)
      failed = geozl_gpu_download(gpu, memory, 0, got, total, error,
                                  sizeof(error)) != 0;
    for (size_t i = 0; i < total && !failed; ++i) {
      if (written[i] && got[i] != want[i]) {
        fprintf(stderr, "overlapping calls: byte %zu is %u, want %u\n", i,
                got[i], want[i]);
        failed = 1;
      }
    }
  }
  if (!failed) {
    Batch *bad = &batches[1];
    GeozlGpuMemory *memory = memories[3];
    const GeozlGpuTarget first = {geozl_gpu_pointer(memory), offsets[0],
                                  batches[0].targetBytes, NULL};
    const GeozlGpuTarget second = {geozl_gpu_pointer(memory), offsets[1],
                                   bad->targetBytes, NULL};
    memset(bad->data[0] + bad->frames[0].size / 2, 0xff, 32);
    failed =
        geozl_gpu_decode(gpu, batches[0].frames, batches[0].count,
                         batches[0].copies, batches[0].copyCount, bytes, bytes,
                         &first, NULL, NULL, error, sizeof(error)) != 0;
    if (!failed && geozl_gpu_decode(gpu, bad->frames, bad->count, bad->copies,
                                    bad->copyCount, bytes, bytes, &second, NULL,
                                    NULL, error, sizeof(error)) == 0) {
      fprintf(stderr, "a corrupted frame was accepted between waves\n");
      failed = 1;
    }
    if (!failed)
      failed = geozl_gpu_synchronize(gpu, error, sizeof(error)) != 0 ||
               geozl_gpu_memory_download(memory, 0, got, total, error,
                                         sizeof(error)) != 0;
    for (size_t i = 0; i < batches[0].targetBytes && !failed; ++i) {
      if (written[i] && got[i] != want[i]) {
        fprintf(stderr, "the wave before a failure: byte %zu differs\n", i);
        failed = 1;
      }
    }
  }
  geozl_gpu_synchronize(gpu, NULL, 0);
  streams_close(&streams);
  for (size_t i = 0; i < 4; ++i)
    geozl_gpu_free(memories[i]);
  free(written);
  free(want);
  free(got);
  for (size_t i = 0; i < WAVES; ++i)
    clear(&batches[i]);
  return failed;
}

int main(void) {
  const char *chosen = getenv("GEOZL_TEST_GPU");
  if (chosen != NULL && strcmp(chosen, "vulkan") == 0)
    testDevice = GEOZL_GPU_DEVICE_VULKAN;
  if (chosen != NULL && strcmp(chosen, "hip") == 0)
    testDevice = GEOZL_GPU_DEVICE_HIP;
  if (!geozl_gpu_available(testDevice)) {
    if (chosen != NULL) {
      fprintf(stderr, "test_gpu_decode: %s is not built in\n", chosen);
      return 1;
    }
    puts("test_gpu_decode: skipped, no GPU backend");
    return 0;
  }
  char error[512];
  GeozlGpu *gpu =
      geozl_gpu_create(testDevice, 0, 4, 2 << 20, 1, error, sizeof(error));
  if (gpu == NULL) {
    fprintf(stderr, "test_gpu_decode: %s\n", error);
    return 1;
  }
  const int failed =
      check_mixed(gpu, 2) || check_mixed(gpu, 1) ||
      check_plane_heights(gpu, 1) || check_plane_heights(gpu, 2) ||
      check_plane_heights(gpu, 4) || check_host_widths(gpu) ||
      check_long_rows(gpu, 1, 1) || check_long_rows(gpu, 2, 2) ||
      check_long_rows(gpu, 4, 4) || check_long_rows(gpu, 8, 4) ||
      check_long_rows(gpu, 16, 4) || check_refusals(gpu) ||
      check_download_refusals(gpu) || check_download_ranges() ||
      check_capture_errors(gpu) || check_segmented_frames(gpu, 1) ||
      check_segmented_frames(gpu, 2) || check_forced_host(gpu) ||
      check_direct(gpu, 1) || check_direct(gpu, 2) || check_direct(gpu, 4) ||
      check_waves(gpu, 1) || check_waves(gpu, 2) || check_waves(gpu, 4) ||
      check_mixed(gpu, 4) || check_plane_limits() || check_kernel_refusals() ||
      check_batch_limit(gpu) || check_frame_status(gpu, 1) ||
      check_frame_status(gpu, 2) || check_planner_status() ||
      check_wavelet(gpu) || check_damaged_wavelet();
  geozl_gpu_destroy(gpu);
  if (failed) {
    fprintf(stderr, "test_gpu_decode: failed\n");
    return 1;
  }
  puts("test_gpu_decode: ok");
  return 0;
}
