// Runs geozl_gpu_alloc_sycl without a card. fake_sycl.cpp and
// fake_level_zero.c take the place of Intel's libraries, and the Vulkan driver
// here exports plain shared memory. Each set of libraries needs its own
// process, because GeoZL keeps the ones that it finds.

#include "geozl/gpu.h"

#include "fake_sycl.h"
#include "runtime/dlpack_api.h"
#include "runtime/runtime_internal.h"

#include <stdlib.h>

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#define SYCL_8 "sycl8.dll"
#define SYCL_9 "sycl9.dll"
#define LEVEL_ZERO "ze_loader.dll"
#else
#include <dlfcn.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <unistd.h>
#define SYCL_8 "libsycl.so.8"
#define SYCL_9 "libsycl.so.9"
#define LEVEL_ZERO "libze_loader.so.1"
#endif

// Drivers round the size up, and an import has to use theirs.
#define ASKED 1000
#define EXPORTED 65536
// The Vulkan device that is the queue's GPU.
#define QUEUE_GPU 1

typedef struct {
  GeozlGpuMemory base;
  uint8_t *data;
} FakeMemory;

typedef struct {
  const char *name;
  Fake fake;
  int noUuid;
  int decoder;         // Vulkan device of the decoder
  const char *error;   // NULL when the caller gets the memory
  const char *release; // what geozl_gpu_free does, in order
} Case;

static const uint8_t uuids[2][16] = {{1}, {2, 3}};
static const uint8_t luids[2][8] = {{4}, {5, 6}};
static Fake fake;
static intptr_t handle; // of the last export
static int memories;
static int failures;
static const char *current = "";

static void *(*queue_create)(void);
static void (*queue_destroy)(void *queue);
static long (*queue_uses)(const void *queue, int member);

#define CHECK(condition)                                                       \
  do {                                                                         \
    if (!(condition)) {                                                        \
      fprintf(stderr, "test_gpu_sycl: %s: %s\n", current, #condition);         \
      ++failures;                                                              \
    }                                                                          \
  } while (0)

#ifdef _WIN32
static uint8_t *export_memory(void) {
  HANDLE file = CreateFileMappingA(INVALID_HANDLE_VALUE, NULL, PAGE_READWRITE,
                                   0, EXPORTED, NULL);
  handle = (intptr_t)file;
  return MapViewOfFile(file, FILE_MAP_ALL_ACCESS, 0, 0, EXPORTED);
}

static void unmap(uint8_t *data) { UnmapViewOfFile(data); }

static int handle_open(void) {
  DWORD flags;
  return GetHandleInformation((HANDLE)handle, &flags) != 0;
}

static void *library_open(const char *path) { return LoadLibraryA(path); }

static void *library_symbol(void *library, const char *name) {
  return (void *)GetProcAddress(library, name);
}
#else
static uint8_t *export_memory(void) {
  const int fd = memfd_create("exported", 0);
  handle = fd;
  if (fd < 0 || ftruncate(fd, EXPORTED) != 0)
    return NULL;
  void *data = mmap(NULL, EXPORTED, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
  return data == MAP_FAILED ? NULL : data;
}

static void unmap(uint8_t *data) { munmap(data, EXPORTED); }
static int handle_open(void) { return fcntl((int)handle, F_GETFD) != -1; }
static void *library_open(const char *path) { return dlopen(path, RTLD_NOW); }

static void *library_symbol(void *library, const char *name) {
  return dlsym(library, name);
}
#endif

static GeozlGpuProgram *program_create(const void *module, size_t moduleSize,
                                       int device, const char *const kernels[],
                                       size_t kernelCount, char *error,
                                       size_t errorCapacity) {
  (void)module;
  (void)moduleSize;
  (void)device;
  (void)kernels;
  (void)kernelCount;
  (void)error;
  (void)errorCapacity;
  return calloc(1, sizeof(GeozlGpuProgram));
}

static void program_destroy(GeozlGpuProgram *program) { free(program); }

static int device_find(const uint8_t uuid[16], const uint8_t luid[8],
                       char *error, size_t errorCapacity) {
  for (int i = 0; i < 2; ++i) {
    if (geozl_gpu_same_id(uuid, uuids[i], 16) ||
        geozl_gpu_same_id(luid, luids[i], 8))
      return i;
  }
  geozl_gpu_error(error, errorCapacity, "not found");
  return -1;
}

static GeozlGpuMemory *memory_create_export(GeozlGpuProgram *program,
                                            size_t bytes, GeozlGpuExport *out,
                                            char *error, size_t errorCapacity) {
  FakeMemory *memory = calloc(1, sizeof(*memory));
  if (memory != NULL)
    memory->data = export_memory();
  if (memory == NULL || memory->data == NULL || bytes != ASKED) {
    free(memory);
    geozl_gpu_error(error, errorCapacity, "no memory to export");
    return NULL;
  }
  ++memories;
  out->handle = handle;
  out->bytes = EXPORTED;
  memcpy(out->uuid, uuids[program->device], sizeof(out->uuid));
  memcpy(out->luid, luids[program->device], sizeof(out->luid));
  return &memory->base;
}

static void memory_destroy(GeozlGpuMemory *base) {
  FakeMemory *memory = (FakeMemory *)base;
  --memories;
  fake_call(&fake, "vulkan");
  unmap(memory->data);
  free(memory);
}

static void *memory_data(const GeozlGpuMemory *memory) {
  return ((const FakeMemory *)memory)->data;
}

// The linker takes this one instead of the driver in the library.
const GeozlGpuBackendOps geozl_gpu_vulkan_ops = {
    .name = "vulkan",
    .program_create = program_create,
    .program_destroy = program_destroy,
    .device_find = device_find,
    .memory_create_export = memory_create_export,
    .memory_destroy = memory_destroy,
    .memory_data = memory_data,
};

static const Case cases[] = {
    {.name = "a driver that leaves the handle open",
     .decoder = QUEUE_GPU,
     .release = "status wait free ~queue vulkan "},
#ifndef _WIN32
    {.name = "a driver that closes the descriptor",
     .fake = {.closes = 1},
     .decoder = QUEUE_GPU,
     .release = "status wait free ~queue vulkan "},
    {.name = "a descriptor that is another file by now",
     .fake = {.closes = 1, .reuses = 1},
     .decoder = QUEUE_GPU,
     .release = "status wait free ~queue vulkan "},
#endif
    {.name = "a driver without a LUID",
     .fake = {.refusesLuid = 1},
     .decoder = QUEUE_GPU,
     .release = "status wait free ~queue vulkan "},
    {.name = "a driver without a uuid",
     .noUuid = 1,
     .decoder = QUEUE_GPU,
     .release = "status wait free ~queue vulkan "},
    {.name = "a queue that records a graph",
     .fake = {.recording = 1},
     .decoder = QUEUE_GPU,
     .release = "status free ~queue vulkan "},
    {.name = "a lost device",
     .fake = {.lost = 1},
     .decoder = QUEUE_GPU,
     .release = "status free ~queue vulkan "},
    {.name = "an import that fails",
     .fake = {.refusal = 0x70000002},
     .decoder = QUEUE_GPU,
     .error = "zeMemAllocDevice failed with 0x70000002"},
    {.name = "a queue of OpenCL",
     .fake = {.opencl = 1},
     .decoder = QUEUE_GPU,
     .error = "the SYCL queue does not use Level Zero"},
    {.name = "a decoder on another GPU",
     .decoder = !QUEUE_GPU,
     .error = "the SYCL queue is on another GPU"},
};

// A tensor carries the address of SYCL and holds its memory.
static DLManagedTensorVersioned *check_tensor(GeozlGpuMemory *memory,
                                              const uint8_t *pointer) {
  char error[256];
  DLManagedTensorVersioned *tensor = NULL;
  for (size_t count = 0; count < 20; count += 10) {
    if (tensor != NULL)
      tensor->deleter(tensor);
    const size_t offset = count == 0 ? ASKED : 4;
    tensor =
        geozl_gpu_dlpack(memory, offset, count, 1, 16, 1, error, sizeof(error));
    CHECK(tensor != NULL);
    if (tensor == NULL)
      return NULL;
    const DLTensor *got = &tensor->dl_tensor;
    CHECK(got->device.device_type == kDLOneAPI && got->device.device_id == 0);
    CHECK(got->data == pointer + (count == 0 ? 0 : 4) && got->byte_offset == 0);
    CHECK(got->shape[0] == (int64_t)count);
  }
  return tensor;
}

static void check_case(const Case *test) {
  char error[256];
  GeozlGpuMemory *memory[2];
  DLManagedTensorVersioned *tensor = NULL;
  current = test->name;
  fake = test->fake;
  memcpy(fake.luid, luids[QUEUE_GPU], sizeof(fake.luid));
  if (!test->noUuid)
    memcpy(fake.uuid, uuids[QUEUE_GPU], sizeof(fake.uuid));
  void *queue = queue_create();
  GeozlGpu *gpu = geozl_gpu_create(GEOZL_GPU_DEVICE_VULKAN, test->decoder, 1,
                                   1 << 20, 0, error, sizeof(error));
  CHECK(geozl_gpu_sycl_device(queue, error, sizeof(error)) ==
        (fake.opencl ? -1 : QUEUE_GPU));

  const int works = test->error == NULL;
  for (int i = 0; i < 2; ++i) {
    void *pointer = &fake;
    memory[i] =
        geozl_gpu_alloc_sycl(gpu, ASKED, queue, &pointer, error, sizeof(error));
    CHECK((memory[i] != NULL) == works && (pointer != NULL) == works);
    CHECK(strcmp(error, works ? "" : test->error) == 0);
    CHECK(handle_open() == fake.reuses);
#ifndef _WIN32
    if (fake.reuses)
      close((int)handle);
#endif
    if (memory[i] == NULL || pointer == NULL)
      continue;
    uint8_t *data = geozl_gpu_pointer(memory[i]);
    for (int k = 0; k < ASKED; ++k)
      data[k] = (uint8_t)(k * 7 + i);
    CHECK(memcmp(pointer, data, ASKED) == 0);
    CHECK(fake.imported == EXPORTED);
    if (i == 1)
      tensor = check_tensor(memory[i], pointer);
  }
  CHECK(memories == (works ? 2 : 0));

  // Nothing holds on to the context or the device, and each target holds the
  // queue.
  CHECK(queue_uses(queue, 0) == (works ? 3 : 1));
  CHECK(queue_uses(queue, 1) == 1);
  CHECK(queue_uses(queue, 2) == 1);
  geozl_gpu_free(memory[0]);
  CHECK(queue_uses(queue, 0) == (works ? 2 : 1));
  queue_destroy(queue);
  CHECK(fake.live == (works ? 3 : 0));
  fake.calls[0] = '\0';
  geozl_gpu_free(memory[1]);
  if (tensor != NULL) {
    CHECK(fake.calls[0] == '\0');
    tensor->deleter(tensor);
  }
  if (strcmp(fake.calls, works ? test->release : "") != 0) {
    fprintf(stderr, "test_gpu_sycl: %s: the release did \"%s\"\n", current,
            fake.calls);
    ++failures;
  }
  CHECK(fake.live == 0 && fake.wrong == 0 && memories == 0);
  geozl_gpu_destroy(gpu);
}

static void check_errors(const char *want) {
  const int queue = 0; // Nobody reads it without the libraries.
  char error[256];
  void *pointer = &fake;
  GeozlGpu *gpu = geozl_gpu_create(GEOZL_GPU_DEVICE_VULKAN, QUEUE_GPU, 1,
                                   1 << 20, 0, error, sizeof(error));
  current = want;
  CHECK(geozl_gpu_sycl_device(&queue, error, sizeof(error)) == -1);
  CHECK(strcmp(error, want) == 0);
  CHECK(geozl_gpu_alloc_sycl(gpu, ASKED, &queue, &pointer, error,
                             sizeof(error)) == NULL);
  CHECK(strcmp(error, want) == 0 && pointer == NULL && memories == 0);

  CHECK(geozl_gpu_sycl_device(NULL, error, sizeof(error)) == -1);
  CHECK(strcmp(error, "invalid SYCL queue") == 0);
  CHECK(geozl_gpu_alloc_sycl(NULL, ASKED, &queue, &pointer, error,
                             sizeof(error)) == NULL);
  CHECK(strcmp(error, "invalid SYCL allocation") == 0);
  CHECK(geozl_gpu_alloc_sycl(gpu, ASKED, NULL, &pointer, NULL, 0) == NULL);
  CHECK(geozl_gpu_alloc_sycl(gpu, ASKED, &queue, NULL, NULL, 0) == NULL);
  geozl_gpu_destroy(gpu);
}

static void *load(const char *folder, const char *name) {
  char path[1024];
  snprintf(path, sizeof(path), "%s/%s", folder, name);
  void *library = library_open(path);
  if (library == NULL) {
    fprintf(stderr, "test_gpu_sycl: cannot open %s\n", path);
    exit(1);
  }
  void (*start)(Fake *);
  void *address = library_symbol(library, "fake_start");
  memcpy(&start, &address, sizeof(address));
  start(&fake);
  return library;
}

static void run(const char *folder, const char *libraries) {
  if (strcmp(libraries, "both") == 0) {
    load(folder, SYCL_8);
    load(folder, SYCL_9);
    load(folder, LEVEL_ZERO);
    check_errors("two versions of SYCL are loaded");
    return;
  }
  if (strcmp(libraries, "older") == 0) {
    load(folder, "older/" SYCL_8);
    load(folder, LEVEL_ZERO);
    check_errors("SYCL lacks queue::get_context");
    return;
  }
  // A caller may ask before it imports PyTorch and again after.
  check_errors("SYCL 8 or 9 is not loaded");
  const int older = strcmp(libraries, "8") == 0;
  void *sycl = load(folder, older ? SYCL_8 : SYCL_9);
  check_errors("Level Zero is not loaded");
  load(folder, LEVEL_ZERO);
  fake.start = 0x78000001;
  check_errors("zeInit failed with 0x78000001");
  void *addresses[] = {library_symbol(sycl, "fake_queue_create"),
                       library_symbol(sycl, "fake_queue_destroy"),
                       library_symbol(sycl, "fake_queue_uses")};
  memcpy(&queue_create, &addresses[0], sizeof(void *));
  memcpy(&queue_destroy, &addresses[1], sizeof(void *));
  memcpy(&queue_uses, &addresses[2], sizeof(void *));
  for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i)
    check_case(&cases[i]);
  load(folder, older ? SYCL_9 : SYCL_8);
  check_errors("two versions of SYCL are loaded");
}

int main(int argc, char **argv) {
  static const char *const libraries[] = {"8", "9", "both", "older"};
  char folder[1024], command[1100];
  snprintf(folder, sizeof(folder), "%s", argv[0]);
  char *end = folder;
  for (char *c = folder; *c != '\0'; ++c) {
    if (*c == '/' || *c == '\\')
      end = c;
  }
  *end = '\0';
  if (argc == 2) {
    run(folder, argv[1]);
    return failures != 0;
  }
  for (size_t i = 0; i < sizeof(libraries) / sizeof(libraries[0]); ++i) {
    snprintf(command, sizeof(command), "\"%s\" %s", argv[0], libraries[i]);
    failures += system(command) != 0;
  }
  if (failures == 0)
    puts("test_gpu_sycl: ok");
  return failures != 0;
}
