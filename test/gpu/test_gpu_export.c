// Decodes into exported targets and reads the samples through their dma_buf.
// A driver that cannot export must give the fixed error.

#include "geozl/dtype.h"
#include "geozl/geozl.h"
#include "geozl/gpu.h"

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef __linux__
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/dma-buf.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <unistd.h>
#endif

#define NO_EXPORT "GPU memory cannot be exported as a dma_buf"

static int fail(const char *message) {
  fprintf(stderr, "test_gpu_export: %s\n", message);
  return 1;
}

static int check_refusal(GeozlGpu *gpu) {
  char error[512] = "";
  GeozlGpuExport out;
  GeozlGpuMemory *memory =
      geozl_gpu_alloc_export(gpu, 1, &out, error, sizeof(error));
  if (memory == NULL && out.fd == -1 && strcmp(error, NO_EXPORT) == 0)
    return 0;
  fprintf(stderr, "test_gpu_export: a refusal gave memory %p, fd %d, \"%s\"\n",
          (void *)memory, out.fd, error);
  geozl_gpu_free(memory);
  return 1;
}

#ifdef __linux__
// A tile is not a whole number of pages.
enum { PLANES = 3, ROWS = 64, WIDTH = 301, COUNT = PLANES * ROWS * WIDTH };
#define TILE_BYTES (COUNT * sizeof(uint16_t))

typedef struct {
  uint8_t *frame;
  size_t size;
  uint16_t samples[COUNT];
} Tile;

// A driver need not support mmap. The test keeps the errno and goes on.
static int mapError;

static int tile_open(Tile *tile, const char *recipe) {
  static uint32_t noise = 1;
  char error[256] = "";
  geozl_2d_graph *graph = NULL;
  const size_t bound = geozl_2d_compress_bound_c(TILE_BYTES, 0);
  tile->frame = malloc(bound);
  if (tile->frame == NULL)
    return fail("out of memory");
  for (size_t i = 0; i < COUNT; ++i) {
    noise = noise * 1664525u + 1013904223u;
    tile->samples[i] = (uint16_t)(1000 + i % WIDTH + (noise >> 28));
  }
  const int failed =
      geozl_2d_graph_open_c(&graph, recipe, WIDTH, PLANES, NULL, GEOZL_DT_U16,
                            GEOZL_NODATA_NONE, 0, tile->samples, COUNT, 2,
                            error, sizeof(error)) != 0 ||
      geozl_2d_compress_graph_c(graph, tile->samples, COUNT, tile->frame, bound,
                                &tile->size, error, sizeof(error)) != 0;
  geozl_2d_graph_close_c(graph);
  return failed ? fail(error) : 0;
}

static int decode(GeozlGpu *gpu, const GeozlGpuMemory *memory,
                  const Tile *tile) {
  char error[512] = "";
  const GeozlGpuFrame frame = {tile->frame, tile->size, TILE_BYTES};
  const GeozlGpuCopy copy = {.sourceRow = TILE_BYTES,
                             .sourceStep = 2,
                             .destinationRow = TILE_BYTES,
                             .destinationStep = 2,
                             .width = COUNT,
                             .rows = 1};
  const GeozlGpuTarget target = {geozl_gpu_pointer(memory), 0, TILE_BYTES,
                                 NULL};
  return geozl_gpu_decode(gpu, &frame, 1, &copy, 1, 2, 2, &target, NULL, NULL,
                          error, sizeof(error)) != 0
             ? fail(error)
             : 0;
}

static int check_download(GeozlGpu *gpu, const GeozlGpuMemory *memory,
                          const Tile *tile) {
  static uint16_t got[COUNT];
  char error[512] = "";
  if (geozl_gpu_download(gpu, memory, got, TILE_BYTES, error, sizeof(error)) !=
      0)
    return fail(error);
  return memcmp(got, tile->samples, TILE_BYTES) != 0
             ? fail("a download differs from the samples")
             : 0;
}

static GeozlGpuMemory *alloc_export(GeozlGpu *gpu, size_t bytes,
                                    GeozlGpuExport *out) {
  static const uint8_t none[16];
  char error[512] = "";
  GeozlGpuMemory *memory =
      geozl_gpu_alloc_export(gpu, bytes, out, error, sizeof(error));
  if (memory == NULL) {
    fail(error);
    return NULL;
  }
  const off_t end = lseek(out->fd, 0, SEEK_END);
  if (out->bytes >= bytes && end >= 0 && (size_t)end >= out->bytes &&
      memcmp(out->uuid, none, 16) != 0)
    return memory;
  fail("an export has a wrong descriptor, size or uuid");
  close(out->fd);
  geozl_gpu_free(memory);
  return NULL;
}

static int sync_read(int fd, uint64_t edge) {
  const struct dma_buf_sync sync = {.flags = edge | DMA_BUF_SYNC_READ};
  while (ioctl(fd, DMA_BUF_IOCTL_SYNC, &sync) != 0) {
    if (errno != EINTR && errno != EAGAIN)
      return fail("DMA_BUF_IOCTL_SYNC failed");
  }
  return 0;
}

// Maps fd anew each time, which also shows that it is still open.
static int check_dma_buf(const GeozlGpuExport *out, const Tile *tile,
                         const char *message) {
  void *mapped = mmap(NULL, out->bytes, PROT_READ, MAP_SHARED, out->fd, 0);
  if (mapped == MAP_FAILED) {
    mapError = errno;
    return 0;
  }
  int failed = sync_read(out->fd, DMA_BUF_SYNC_START);
  if (!failed && memcmp(mapped, tile->samples, TILE_BYTES) != 0)
    failed = fail(message);
  failed = sync_read(out->fd, DMA_BUF_SYNC_END) || failed;
  munmap(mapped, out->bytes);
  return failed;
}

static int count_descriptors(void) {
  int count = 0;
  DIR *directory = opendir("/proc/self/fd");
  if (directory == NULL)
    return 0;
  while (readdir(directory) != NULL)
    ++count;
  closedir(directory);
  return count;
}

// No size here is a multiple of a page. The driver may open files of its own,
// but a leak adds a descriptor every round.
static int check_rounds(GeozlGpu *gpu) {
  enum { ROUNDS = 200 };
  const int before = count_descriptors();
  for (size_t round = 0; round < ROUNDS; ++round) {
    GeozlGpuExport out;
    GeozlGpuMemory *memory = alloc_export(gpu, 1 + round * 4099, &out);
    if (memory == NULL)
      return 1;
    close(out.fd);
    geozl_gpu_free(memory);
  }
  return count_descriptors() - before >= ROUNDS
             ? fail("exports left descriptors open")
             : 0;
}

// The dma_buf shows every decode into its target and keeps the last one after
// both the target and the decoder are gone. Destroys gpu.
static int check_export(GeozlGpu *gpu, const Tile *first, const Tile *second) {
  GeozlGpuExport out, other;
  GeozlGpuMemory *memory = alloc_export(gpu, TILE_BYTES, &out);
  if (memory == NULL) {
    geozl_gpu_destroy(gpu);
    return 1;
  }
  int failed =
      decode(gpu, memory, first) ||
      check_dma_buf(&out, first, "exported memory differs from the samples") ||
      decode(gpu, memory, second) ||
      check_dma_buf(&out, second,
                    "exported memory did not update after a decode") ||
      check_download(gpu, memory, second);
  geozl_gpu_free(memory);
  memory = failed ? NULL : alloc_export(gpu, TILE_BYTES, &other);
  if (memory != NULL) {
    failed = decode(gpu, memory, first) ||
             check_dma_buf(&other, first,
                           "a second export differs from the samples") ||
             check_dma_buf(&out, second,
                           "exported memory changed after geozl_gpu_free");
    close(other.fd);
    geozl_gpu_free(memory);
  } else {
    failed = 1;
  }
  geozl_gpu_destroy(gpu);
  failed = failed ||
           check_dma_buf(&out, second,
                         "exported memory changed after geozl_gpu_destroy");
  close(out.fd);
  return failed;
}

static int exports(GeozlGpu *gpu) {
  GeozlGpuExport out;
  GeozlGpuMemory *memory = geozl_gpu_alloc_export(gpu, 1, &out, NULL, 0);
  if (memory == NULL)
    return 0;
  close(out.fd);
  geozl_gpu_free(memory);
  return 1;
}
#endif

static int test_device(const char *chosen) {
  if (chosen != NULL && strcmp(chosen, "vulkan") == 0)
    return GEOZL_GPU_DEVICE_VULKAN;
  if (chosen != NULL && strcmp(chosen, "hip") == 0)
    return GEOZL_GPU_DEVICE_HIP;
#ifdef __APPLE__
  return GEOZL_GPU_DEVICE_METAL;
#else
  return GEOZL_GPU_DEVICE_CUDA;
#endif
}

int main(void) {
  const char *chosen = getenv("GEOZL_TEST_GPU");
  const int device = test_device(chosen);
  if (!geozl_gpu_available(device)) {
    if (chosen != NULL) {
      fprintf(stderr, "test_gpu_export: %s is not built in\n", chosen);
      return 1;
    }
    puts("test_gpu_export: skipped, no GPU backend");
    return 0;
  }
  char error[512] = "";
  GeozlGpu *gpu =
      geozl_gpu_create(device, 0, 2, 1 << 20, 1, error, sizeof(error));
  if (gpu == NULL)
    return fail(error);
#ifdef __linux__
  if (exports(gpu)) {
    static Tile tiles[2];
    int failed = tile_open(&tiles[0], "planar_zigzag_pfor") ||
                 tile_open(&tiles[1], "planar_zigzag_lanes") ||
                 check_rounds(gpu);
    if (failed)
      geozl_gpu_destroy(gpu);
    else
      failed = check_export(gpu, &tiles[0], &tiles[1]);
    free(tiles[0].frame);
    free(tiles[1].frame);
    if (failed)
      return 1;
    if (mapError != 0)
      printf("test_gpu_export: ok, exported but not read, mmap gave \"%s\"\n",
             strerror(mapError));
    else
      puts("test_gpu_export: ok, exported and read back");
    return 0;
  }
#endif
  const int failed = check_refusal(gpu);
  geozl_gpu_destroy(gpu);
  if (failed)
    return 1;
  puts("test_gpu_export: ok, this driver cannot export");
  return 0;
}
