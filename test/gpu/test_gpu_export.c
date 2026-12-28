// Decodes into exported targets and reads the samples through another API, the
// kernel's dma_buf on Linux and CUDA on Windows. A driver that cannot export
// must give the fixed error.

#include "geozl/dtype.h"
#include "geozl/geozl.h"
#include "geozl/gpu.h"

#include "chains.h"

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
#elif defined(_WIN32)
#include "runtime/cuda_api.h"
#endif

#define NO_EXPORT "GPU memory cannot be exported"

static int fail(const char *message) {
  fprintf(stderr, "test_gpu_export: %s\n", message);
  return 1;
}

static int check_refusal(GeozlGpu *gpu) {
  char error[512] = "";
  GeozlGpuExport out;
  GeozlGpuMemory *memory =
      geozl_gpu_alloc_export(gpu, 1, &out, error, sizeof(error));
  if (memory == NULL && out.handle == -1 && strcmp(error, NO_EXPORT) == 0)
    return 0;
  fprintf(stderr,
          "test_gpu_export: a refusal gave memory %p, handle %lld, \"%s\"\n",
          (void *)memory, (long long)out.handle, error);
  geozl_gpu_free(memory);
  return 1;
}

#if defined(__linux__) || defined(_WIN32)
// A tile is not a whole number of pages.
enum { BANDS = 3, ROWS = 64, WIDTH = 301, COUNT = BANDS * ROWS * WIDTH };
#define TILE_BYTES (COUNT * sizeof(uint16_t))

typedef struct {
  uint8_t *frame;
  size_t size;
  uint16_t samples[COUNT];
} Tile;

// Why the other API could not read the memory. The test goes on without it.
static char unread[256];

static int tile_open(Tile *tile, const Chain *chain) {
  static const size_t shape[] = {BANDS, ROWS, WIDTH};
  static uint32_t noise = 1;
  char error[256] = "";
  const size_t bound = geozl_2d_compress_bound_c(TILE_BYTES, 0);
  tile->frame = malloc(bound);
  if (tile->frame == NULL)
    return fail("out of memory");
  for (size_t i = 0; i < COUNT; ++i) {
    noise = noise * 1664525u + 1013904223u;
    tile->samples[i] = (uint16_t)(1000 + i % WIDTH + (noise >> 28));
  }
  return geozl_2d_compress_c(chain->codecs, chain->length, GEOZL_DT_U16, shape,
                             3, tile->samples, NULL, 0, tile->frame, bound,
                             &tile->size, error, sizeof(error)) != 0
             ? fail(error)
             : 0;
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
  if (geozl_gpu_download(gpu, memory, 0, got, TILE_BYTES, error,
                         sizeof(error)) != 0)
    return fail(error);
  return memcmp(got, tile->samples, TILE_BYTES) != 0
             ? fail("a download differs from the samples")
             : 0;
}

#ifdef __linux__
static void close_handle(intptr_t handle) { close((int)handle); }

static int handle_fits(const GeozlGpuExport *out) {
  const off_t end = lseek((int)out->handle, 0, SEEK_END);
  return end >= 0 && (size_t)end >= out->bytes;
}

static int count_handles(void) {
  int count = 0;
  DIR *directory = opendir("/proc/self/fd");
  if (directory == NULL)
    return 0;
  while (readdir(directory) != NULL)
    ++count;
  closedir(directory);
  return count;
}

// A driver need not support mmap, which the first read finds out.
static int reader_open(const GeozlGpuExport *out) {
  (void)out;
  return 0;
}

static int sync_read(int fd, uint64_t edge) {
  const struct dma_buf_sync sync = {.flags = edge | DMA_BUF_SYNC_READ};
  while (ioctl(fd, DMA_BUF_IOCTL_SYNC, &sync) != 0) {
    if (errno != EINTR && errno != EAGAIN)
      return fail("DMA_BUF_IOCTL_SYNC failed");
  }
  return 0;
}

// Imports the handle anew each time, which also shows that it is still open.
static int check_shared(const GeozlGpuExport *out, const Tile *tile,
                        const char *message) {
  const int fd = (int)out->handle;
  void *mapped = mmap(NULL, out->bytes, PROT_READ, MAP_SHARED, fd, 0);
  if (mapped == MAP_FAILED) {
    snprintf(unread, sizeof(unread), "mmap gave \"%s\"", strerror(errno));
    return 0;
  }
  int failed = sync_read(fd, DMA_BUF_SYNC_START);
  if (!failed && memcmp(mapped, tile->samples, TILE_BYTES) != 0)
    failed = fail(message);
  failed = sync_read(fd, DMA_BUF_SYNC_END) || failed;
  munmap(mapped, out->bytes);
  return failed;
}
#else
// The imports of cuda.h, which GeoZL itself does not use.
typedef struct {
  int type;
  union {
    int fd;
    struct {
      void *handle;
      const void *name;
    } win32;
    const void *nvSciBufObject;
  } handle;
  unsigned long long size;
  unsigned flags;
  unsigned reserved[16];
} CudaHandleDesc;

typedef struct {
  unsigned long long offset;
  unsigned long long size;
  unsigned flags;
  unsigned reserved[16];
} CudaBufferDesc;

#define CU_EXTERNAL_MEMORY_HANDLE_TYPE_OPAQUE_WIN32 2
#define CUDA_EXTERNAL_MEMORY_DEDICATED 1

#define IMPORT_API(X)                                                          \
  X(cuDeviceGetCount, "cuDeviceGetCount", , (int *))                           \
  X(cuDeviceGetUuid, "cuDeviceGetUuid", , (uint8_t *, CUdevice))               \
  X(cuDevicePrimaryCtxRetain, "cuDevicePrimaryCtxRetain", ,                    \
    (CUcontext *, CUdevice))                                                   \
  X(cuCtxSetCurrent, "cuCtxSetCurrent", , (CUcontext))                         \
  X(cuImportExternalMemory, "cuImportExternalMemory", ,                        \
    (void **, const CudaHandleDesc *))                                         \
  X(cuExternalMemoryGetMappedBuffer, "cuExternalMemoryGetMappedBuffer", ,      \
    (CUdeviceptr *, void *, const CudaBufferDesc *))                           \
  X(cuDestroyExternalMemory, "cuDestroyExternalMemory", , (void *))
IMPORT_API(DRIVER_DECLARE)
static const DriverEntry importApi[] = {IMPORT_API(DRIVER_ENTRY)};

static void close_handle(intptr_t handle) { CloseHandle((HANDLE)handle); }

static int handle_fits(const GeozlGpuExport *out) {
  DWORD flags;
  return GetHandleInformation((HANDLE)out->handle, &flags) != 0;
}

static int count_handles(void) {
  DWORD count = 0;
  GetProcessHandleCount(GetCurrentProcess(), &count);
  return (int)count;
}

// Only CUDA reads the memory here, so other vendors' cards stay unread.
static int reader_open(const GeozlGpuExport *out) {
  void *library = open_library(CUDA_LIBRARY, cudaApi, DRIVER_COUNT(cudaApi),
                               unread, sizeof(unread));
  if (library == NULL ||
      load_entries(library, CUDA_LIBRARY, importApi, DRIVER_COUNT(importApi),
                   unread, sizeof(unread)) != 0)
    return 0;
  int count = 0;
  if (!cuda_ok(cuInit(0), "cuInit", unread, sizeof(unread)) ||
      !cuda_ok(cuDeviceGetCount(&count), "cuDeviceGetCount", unread,
               sizeof(unread)))
    return 0;
  for (int i = 0; i < count; ++i) {
    CUdevice device;
    uint8_t uuid[16];
    CUcontext context;
    if (cuDeviceGet(&device, i) != CUDA_SUCCESS ||
        cuDeviceGetUuid(uuid, device) != CUDA_SUCCESS ||
        memcmp(uuid, out->uuid, sizeof(uuid)) != 0)
      continue;
    char error[256] = "";
    return cuda_ok(cuDevicePrimaryCtxRetain(&context, device),
                   "cuDevicePrimaryCtxRetain", error, sizeof(error)) &&
                   cuda_ok(cuCtxSetCurrent(context), "cuCtxSetCurrent", error,
                           sizeof(error))
               ? 0
               : fail(error);
  }
  snprintf(unread, sizeof(unread), "no CUDA device has the uuid of Vulkan's");
  return 0;
}

// Imports the handle anew each time, which also shows that it is still open.
static int check_shared(const GeozlGpuExport *out, const Tile *tile,
                        const char *message) {
  if (unread[0] != '\0')
    return 0;
  static uint16_t got[COUNT];
  char error[256] = "";
  void *external = NULL;
  CUdeviceptr data = 0;
  const CudaHandleDesc handle = {
      .type = CU_EXTERNAL_MEMORY_HANDLE_TYPE_OPAQUE_WIN32,
      .handle.win32.handle = (void *)out->handle,
      .size = out->bytes,
      .flags = CUDA_EXTERNAL_MEMORY_DEDICATED};
  const CudaBufferDesc buffer = {.size = out->bytes};
  if (!cuda_ok(cuImportExternalMemory(&external, &handle),
               "cuImportExternalMemory", error, sizeof(error)))
    return fail(error);
  int failed =
      !cuda_ok(cuExternalMemoryGetMappedBuffer(&data, external, &buffer),
               "cuExternalMemoryGetMappedBuffer", error, sizeof(error)) ||
      !cuda_ok(cuMemcpyDtoH(got, data, TILE_BYTES), "cuMemcpyDtoH", error,
               sizeof(error));
  if (failed)
    fail(error);
  else if (memcmp(got, tile->samples, TILE_BYTES) != 0)
    failed = fail(message);
  if (data != 0)
    cuMemFree(data);
  cuDestroyExternalMemory(external);
  return failed;
}
#endif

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
  if (out->bytes >= bytes && handle_fits(out) &&
      memcmp(out->uuid, none, sizeof(out->uuid)) != 0)
    return memory;
  fail("an export has a wrong handle, size or uuid");
  close_handle(out->handle);
  geozl_gpu_free(memory);
  return NULL;
}

// No size here is a multiple of a page. The driver may open handles of its own,
// but a leak adds one every round.
static int check_rounds(GeozlGpu *gpu) {
  enum { ROUNDS = 200 };
  const int before = count_handles();
  for (size_t round = 0; round < ROUNDS; ++round) {
    GeozlGpuExport out;
    GeozlGpuMemory *memory = alloc_export(gpu, 1 + round * 4099, &out);
    if (memory == NULL)
      return 1;
    close_handle(out.handle);
    geozl_gpu_free(memory);
  }
  return count_handles() - before >= ROUNDS ? fail("exports left handles open")
                                            : 0;
}

// The other API sees every decode into the target and keeps the last one after
// both the target and the decoder are gone. Destroys gpu.
static int check_export(GeozlGpu *gpu, const Tile *first, const Tile *second) {
  GeozlGpuExport out, other;
  GeozlGpuMemory *memory = alloc_export(gpu, TILE_BYTES, &out);
  if (memory == NULL) {
    geozl_gpu_destroy(gpu);
    return 1;
  }
  int failed =
      reader_open(&out) || decode(gpu, memory, first) ||
      check_shared(&out, first, "exported memory differs from the samples") ||
      decode(gpu, memory, second) ||
      check_shared(&out, second,
                   "exported memory did not update after a decode") ||
      check_download(gpu, memory, second);
  geozl_gpu_free(memory);
  memory = failed ? NULL : alloc_export(gpu, TILE_BYTES, &other);
  if (memory != NULL) {
    failed = decode(gpu, memory, first) ||
             check_shared(&other, first,
                          "a second export differs from the samples") ||
             check_shared(&out, second,
                          "exported memory changed after geozl_gpu_free");
    close_handle(other.handle);
    geozl_gpu_free(memory);
  } else {
    failed = 1;
  }
  geozl_gpu_destroy(gpu);
  failed =
      failed || check_shared(&out, second,
                             "exported memory changed after geozl_gpu_destroy");
  close_handle(out.handle);
  return failed;
}

static int exports(GeozlGpu *gpu) {
  GeozlGpuExport out;
  GeozlGpuMemory *memory = geozl_gpu_alloc_export(gpu, 1, &out, NULL, 0);
  if (memory == NULL)
    return 0;
  close_handle(out.handle);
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
#if defined(__linux__) || defined(_WIN32)
  if (exports(gpu)) {
    static Tile tiles[2];
    int failed = tile_open(&tiles[0], &planarPforChain) ||
                 tile_open(&tiles[1], &planarLanesChain) || check_rounds(gpu);
    if (failed)
      geozl_gpu_destroy(gpu);
    else
      failed = check_export(gpu, &tiles[0], &tiles[1]);
    free(tiles[0].frame);
    free(tiles[1].frame);
    if (failed)
      return 1;
    if (unread[0] != '\0')
      printf("test_gpu_export: ok, exported but not read, %s\n", unread);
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
