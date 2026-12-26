// Times geozl_gpu_decode, the public decoder, from frames to samples in device
// memory. Frames are square tiles of P planes, copied whole and back to back
// into the target, and a call takes the frames of the first N cells.
//
// steady  decode and synchronize per call, median and p95, per size
// pipe    reps calls back to back and one synchronize, per size
// grow    a fresh decoder per rep, one call per size without synchronizing

#include "bench.h"

#include "geozl/dtype.h"
#include "geozl/geozl.h"
#include "geozl/gpu.h"

#include "runtime/runtime.h"

#include "openzl/zl_compress.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#ifndef __APPLE__
#include <dlfcn.h>

// A non-blocking stream in the primary context of device 0, the one
// geozl_gpu_create uses.
static void *cuda_stream(void) {
  void *lib = dlopen("libcuda.so.1", RTLD_NOW | RTLD_LOCAL);
  if (lib == NULL)
    return NULL;
  int (*init)(unsigned) = (int (*)(unsigned))dlsym(lib, "cuInit");
  int (*get)(int *, int) = (int (*)(int *, int))dlsym(lib, "cuDeviceGet");
  int (*retain)(void **, int) =
      (int (*)(void **, int))dlsym(lib, "cuDevicePrimaryCtxRetain");
  int (*push)(void *) = (int (*)(void *))dlsym(lib, "cuCtxPushCurrent_v2");
  int (*pop)(void **) = (int (*)(void **))dlsym(lib, "cuCtxPopCurrent_v2");
  int (*create)(void **, unsigned) =
      (int (*)(void **, unsigned))dlsym(lib, "cuStreamCreate");
  void *ctx = NULL, *stream = NULL;
  int dev = 0;
  if (init == NULL || get == NULL || retain == NULL || push == NULL ||
      pop == NULL || create == NULL || init(0) != 0 || get(&dev, 0) != 0 ||
      retain(&ctx, dev) != 0 || push(ctx) != 0)
    return NULL;
  if (create(&stream, 1) != 0)
    stream = NULL;
  pop(&ctx);
  return stream;
}
#endif

// bench.c reports with it; this benchmark goes through geozl/gpu.h instead.
const char *gpu_backend_name = "";

typedef struct {
  const void *const *frames;
  const size_t *frameSizes;
  const size_t *decoded;
  const size_t *offsets;
  uint8_t *out;
} Frames;

static int decode_range(void *ctx, size_t begin, size_t end) {
  const Frames *fr = ctx;
  char err[256];
  for (size_t f = begin; f < end; ++f) {
    size_t got = 0;
    if (geozl_2d_decompress_c(fr->frames[f], fr->frameSizes[f],
                              fr->out + fr->offsets[f], fr->decoded[f], &got, 0,
                              err, sizeof err) != 0 ||
        got != fr->decoded[f])
      return 1;
  }
  return 0;
}

static int compare_doubles(const void *a, const void *b) {
  const double x = *(const double *)a, y = *(const double *)b;
  return (x > y) - (x < y);
}

// Sorts n times and returns quantile q.
static double quantile(double *times, size_t n, double q) {
  qsort(times, n, sizeof(*times), compare_doubles);
  return times[(size_t)(q * (double)(n - 1) + 0.5)];
}

typedef struct {
  GeozlGpu *gpu;
  GeozlGpuMemory *memory;
  GeozlGpuTarget target;
  const GeozlGpuFrame *frames;
  const GeozlGpuCopy *copies;
  const uint8_t *forceHost;
  uint8_t *status;
  size_t perCell, cellBytes;
} Call;

static int decode(const Call *c, size_t n) {
  char err[512];
  if (geozl_gpu_decode(c->gpu, c->frames, n, c->copies, n, 2, 2, &c->target,
                       c->forceHost, c->status, err, sizeof err) == 0)
    return 0;
  fprintf(stderr, "decode: %s\n", err);
  return 1;
}

static int sync_gpu(const Call *c) {
  char err[512];
  if (geozl_gpu_synchronize(c->gpu, err, sizeof err) == 0)
    return 0;
  fprintf(stderr, "synchronize: %s\n", err);
  return 1;
}

// Nonzero when the first cells in the target or the status differ.
static int differs(const Call *c, size_t cells, const uint16_t *orig,
                   uint8_t *got) {
  const size_t bytes = cells * c->cellBytes;
  int bad = 0;
  for (size_t f = 0; c->status != NULL && f < cells * c->perCell; ++f)
    bad |= c->status[f] != 0;
  memset(got, 0, bytes);
  return bad || geozl_gpu_memory_download(c->memory, got, bytes, NULL, 0) ||
         memcmp(got, orig, bytes) != 0;
}

static size_t parse_sizes(const char *text, size_t *sizes, size_t cap) {
  size_t n = 0;
  while (*text != '\0' && n < cap) {
    char *end;
    sizes[n++] = (size_t)strtoul(text, &end, 10);
    if (end == text || (*end != ',' && *end != '\0'))
      return 0;
    text = *end == ',' ? end + 1 : end;
  }
  return *text == '\0' ? n : 0;
}

int main(int argc, char **argv) {
  const char *input = arg(argc, argv, "--input", "synthetic");
  const char *recipe = arg(argc, argv, "--recipe", "planar_zigzag_pfor");
  const size_t cells = (size_t)atol(arg(argc, argv, "--cells", "24"));
  const size_t bands = (size_t)atol(arg(argc, argv, "--bands", "4"));
  const size_t side = (size_t)atol(arg(argc, argv, "--side", "1056"));
  const size_t tile = (size_t)atol(arg(argc, argv, "--tile", "176"));
  const size_t planes = (size_t)atol(arg(argc, argv, "--planes", "1"));
  const size_t threads = (size_t)atol(arg(argc, argv, "--threads", "8"));
  const int reps = atoi(arg(argc, argv, "--reps", "20"));
  const int noise = flag(argc, argv, "--noise");
  const int useStatus = flag(argc, argv, "--status");
  const int skipCpu = flag(argc, argv, "--no-cpu");
  const int allHost = flag(argc, argv, "--force-host");
  const int useStream = flag(argc, argv, "--stream");
  const char *mode = arg(argc, argv, "--bench", "steady");
  const int device = flag(argc, argv, "--vulkan") ? GEOZL_GPU_DEVICE_VULKAN
#ifdef __APPLE__
                                                  : GEOZL_GPU_DEVICE_METAL;
#else
                                                  : GEOZL_GPU_DEVICE_CUDA;
#endif
  const char *sizeList = arg(argc, argv, "--sizes", NULL);
  size_t sizes[32] = {cells};
  const size_t nSizes = sizeList != NULL ? parse_sizes(sizeList, sizes, 32) : 1;
  int badSize = nSizes == 0;
  for (size_t s = 0; s < nSizes; ++s)
    badSize |= sizes[s] == 0 || sizes[s] > cells;
  if (cells == 0 || tile == 0 || tile > side || planes == 0 || bands == 0 ||
      bands % planes != 0 || reps < 2 || badSize ||
      (useStream && device != GEOZL_GPU_DEVICE_CUDA) ||
      (strstr(mode, "steady") == NULL && strstr(mode, "pipe") == NULL &&
       strstr(mode, "grow") == NULL)) {
    fprintf(stderr,
            "usage: --input synthetic|raw.u16 --recipe R --cells N --tile T "
            "--planes P --threads N --reps R --bench steady,pipe,grow "
            "--sizes N,N,... [--noise] [--status] [--force-host] [--no-cpu] "
            "[--stream] [--vulkan]\n");
    return 2;
  }
  uint16_t *raw = load_cells(input, cells, bands, side);
  if (raw == NULL)
    return 1;
  if (noise) {
    uint64_t s = 7;
    for (size_t i = 0; i < cells * bands * side * side; ++i) {
      s = s * 6364136223846793005ull + 1442695040888963407ull;
      raw[i] = (uint16_t)(s >> 48);
    }
  }
  const size_t per = side / tile, groups = bands / planes;
  const size_t nFrames = cells * groups * per * per;
  const size_t frameSamples = planes * tile * tile, W = 2;
  const size_t outBytes = nFrames * frameSamples * W;
  uint16_t *orig = malloc(outBytes);
  if (orig == NULL)
    return 1;
  size_t o = 0;
  for (size_t c = 0; c < cells; ++c)
    for (size_t g = 0; g < groups; ++g)
      for (size_t ty = 0; ty < per; ++ty)
        for (size_t tx = 0; tx < per; ++tx)
          for (size_t p = 0; p < planes; ++p)
            for (size_t y = 0; y < tile; ++y)
              for (size_t x = 0; x < tile; ++x)
                orig[o++] =
                    raw[((c * bands + g * planes + p) * side + ty * tile + y) *
                            side +
                        tx * tile + x];
  free(raw);

  char err[512];
  geozl_2d_graph *g = NULL;
  if (geozl_2d_graph_open_c(&g, recipe, (uint32_t)tile, (uint32_t)planes, NULL,
                            GEOZL_DT_U16, GEOZL_NODATA_NONE, 0, orig,
                            frameSamples, W, err, sizeof err) != 0) {
    fprintf(stderr, "graph: %s\n", err);
    return 1;
  }
  const size_t bound = ZL_compressBound(frameSamples * W);
  uint8_t *store = malloc(bound * nFrames);
  const void **framePointers = malloc(nFrames * sizeof(*framePointers));
  size_t *frameSizes = malloc(nFrames * sizeof(*frameSizes));
  size_t *decoded = malloc(nFrames * sizeof(*decoded));
  size_t *offsets = malloc(nFrames * sizeof(*offsets));
  GeozlGpuFrame *frames = malloc(nFrames * sizeof(*frames));
  GeozlGpuCopy *copies = malloc(nFrames * sizeof(*copies));
  uint8_t *status = calloc(nFrames, 1);
  uint8_t *forceHost = malloc(nFrames);
  if (forceHost != NULL)
    memset(forceHost, 1, nFrames);
  if (store == NULL || framePointers == NULL || frameSizes == NULL ||
      decoded == NULL || offsets == NULL || frames == NULL || copies == NULL ||
      status == NULL || forceHost == NULL)
    return 1;
  size_t pos = 0;
  for (size_t f = 0; f < nFrames; ++f) {
    if (geozl_2d_compress_graph_c(g, orig + f * frameSamples, frameSamples,
                                  store + pos, bound, &frameSizes[f], err,
                                  sizeof err) != 0) {
      fprintf(stderr, "frame %zu: %s\n", f, err);
      return 1;
    }
    framePointers[f] = store + pos;
    decoded[f] = frameSamples * W;
    offsets[f] = f * frameSamples * W;
    frames[f] = (GeozlGpuFrame){store + pos, frameSizes[f], decoded[f]};
    copies[f] = (GeozlGpuCopy){f,
                               0,
                               tile * W,
                               W,
                               offsets[f],
                               tile * W,
                               W,
                               (uint32_t)tile,
                               (uint32_t)(planes * tile)};
    pos += frameSizes[f];
  }
  geozl_2d_graph_close_c(g);
  const double rawMB = (double)outBytes / 1e6;
  printf("data      %s, %zu frames (tile %zu, %zu planes), %.1f MB raw, %.1f "
         "MB in frames%s\n",
         recipe, nFrames, tile, planes, rawMB, (double)pos / 1e6,
         noise ? ", noise" : "");

  if (!skipCpu) {
    uint8_t *ref = malloc(outBytes);
    if (ref == NULL)
      return 1;
    Frames fr = {framePointers, frameSizes, decoded, offsets, ref};
    const int cores = (int)sysconf(_SC_NPROCESSORS_ONLN);
    const double cpu1 = cpu_best(decode_range, &fr, nFrames, 1, 3);
    if (cpu1 < 0 || memcmp(ref, orig, outBytes) != 0) {
      fprintf(stderr, "CPU reference does not round trip\n");
      return 1;
    }
    const double cpuT =
        cpu_best(decode_range, &fr, nFrames, (int)threads, reps);
    const double cpuN = cpu_best(decode_range, &fr, nFrames, cores, reps);
    printf("cpu       geozl frames, 1 thread   %8.2f ms  %7.1f GB/s\n",
           cpu1 * 1e3, rawMB / 1e3 / cpu1);
    printf("cpu       geozl frames, %2zu threads  %8.2f ms  %7.1f GB/s\n",
           threads, cpuT * 1e3, rawMB / 1e3 / cpuT);
    printf("cpu       geozl frames, %2d threads  %8.2f ms  %7.1f GB/s\n", cores,
           cpuN * 1e3, rawMB / 1e3 / cpuN);
    free(ref);
  }

  GeozlGpu *gpu =
      geozl_gpu_create(device, 0, threads, outBytes, 1, err, sizeof err);
  if (gpu == NULL) {
    fprintf(stderr, "%s\n", err);
    return 1;
  }
  void *stream = NULL;
#ifndef __APPLE__
  if (useStream && (stream = cuda_stream()) == NULL) {
    fprintf(stderr, "no CUDA stream\n");
    return 1;
  }
#endif
  GeozlGpuMemory *memory = geozl_gpu_alloc(gpu, outBytes, err, sizeof err);
  uint8_t *got = malloc(outBytes);
  double *times = malloc((size_t)reps * (nSizes + 1) * sizeof(*times));
  if (memory == NULL || got == NULL || times == NULL) {
    fprintf(stderr, "allocation: %s\n", err);
    return 1;
  }
  Call call = {gpu,
               memory,
               {geozl_gpu_pointer(memory), 0, outBytes, stream},
               frames,
               copies,
               allHost ? forceHost : NULL,
               useStatus ? status : NULL,
               nFrames / cells,
               outBytes / cells};
  printf("gpu       %s public decode, %zu threads%s%s\n",
         device == GEOZL_GPU_DEVICE_METAL    ? "metal"
         : device == GEOZL_GPU_DEVICE_VULKAN ? "vulkan"
                                             : "cuda",
         threads,
         useStatus ? ", status"
         : allHost ? ", forced host"
                   : "",
         useStream ? ", non-blocking stream" : "");
  int mismatch = 0;
  for (size_t s = 0; strstr(mode, "steady") != NULL && s < nSizes; ++s) {
    const size_t k = sizes[s];
    for (int r = 0; r < reps; ++r) {
      const double t0 = now_seconds();
      if (decode(&call, k * call.perCell) || sync_gpu(&call))
        return 1;
      times[r] = now_seconds() - t0;
      if (r == 0 || r == reps - 1)
        mismatch |= differs(&call, k, orig, got);
    }
    const double mb = (double)(k * call.cellBytes) / 1e6, first = times[0];
    const double median = quantile(times + 1, (size_t)reps - 1, 0.5);
    const double p95 = quantile(times + 1, (size_t)reps - 1, 0.95);
    printf("steady    %2zu cells %7.1f MB  first %8.2f ms  best %8.2f ms  "
           "median %8.2f ms  p95 %8.2f ms  %7.1f GB/s\n",
           k, mb, first * 1e3, times[1] * 1e3, median * 1e3, p95 * 1e3,
           mb / 1e3 / median);
  }
  for (size_t s = 0; strstr(mode, "pipe") != NULL && s < nSizes; ++s) {
    const size_t k = sizes[s];
    double perCall[7];
    if (decode(&call, k * call.perCell) || sync_gpu(&call))
      return 1;
    for (int r = 0; r < 7; ++r) {
      const double t0 = now_seconds();
      for (int i = 0; i < reps; ++i)
        if (decode(&call, k * call.perCell))
          return 1;
      if (sync_gpu(&call))
        return 1;
      perCall[r] = (now_seconds() - t0) / reps;
    }
    mismatch |= differs(&call, k, orig, got);
    const double mb = (double)(k * call.cellBytes) / 1e6;
    const double median = quantile(perCall, 7, 0.5);
    printf("pipe      %2zu cells %7.1f MB  %8.2f ms per call  %7.1f GB/s  "
           "(median of 7 x %d calls)\n",
           k, mb, median * 1e3, mb / 1e3 / median, reps);
  }
  if (strstr(mode, "grow") != NULL) {
    // Warmed with one frame, so kernels are built but staging and scratch
    // start small.
    double *steps = times + reps;
    double mb = 0;
    for (int r = 0; r < reps; ++r) {
      Call fresh = call;
      fresh.gpu =
          geozl_gpu_create(device, 0, threads, outBytes, 1, err, sizeof err);
      if (fresh.gpu == NULL) {
        fprintf(stderr, "%s\n", err);
        return 1;
      }
      if (decode(&fresh, 1) || sync_gpu(&fresh))
        return 1;
      const double t0 = now_seconds();
      for (size_t s = 0; s < nSizes; ++s) {
        const double ts = now_seconds();
        if (decode(&fresh, sizes[s] * call.perCell))
          return 1;
        steps[s * (size_t)reps + (size_t)r] = now_seconds() - ts;
      }
      if (sync_gpu(&fresh))
        return 1;
      times[r] = now_seconds() - t0;
      if (r == 0 || r == reps - 1)
        mismatch |= differs(&fresh, sizes[nSizes - 1], orig, got);
      geozl_gpu_destroy(fresh.gpu);
    }
    printf("grow      host ms per call, median:");
    for (size_t s = 0; s < nSizes; ++s) {
      mb += (double)(sizes[s] * call.cellBytes) / 1e6;
      printf("  %zu cells %.2f", sizes[s],
             quantile(steps + s * (size_t)reps, (size_t)reps, 0.5) * 1e3);
    }
    const double median = quantile(times, (size_t)reps, 0.5);
    const double p95 = quantile(times, (size_t)reps, 0.95);
    printf("\ngrow      sequence %7.1f MB  median %8.2f ms  p95 %8.2f ms  "
           "%7.1f GB/s\n",
           mb, median * 1e3, p95 * 1e3, mb / 1e3 / median);
  }
  printf("check     %s\n", mismatch ? "MISMATCH against the source samples"
                                    : "bit-identical to the source samples");
  geozl_gpu_free(memory);
  geozl_gpu_destroy(gpu);
  return mismatch;
}
