// Targets that kernels of a SYCL queue read. PyTorch on Intel reads only memory
// of its own SYCL context, so Level Zero imports an exported target there.

#include "geozl/gpu.h"

#include "runtime/platform.h"
#include "runtime/runtime_internal.h"
#include "runtime/sycl_api.h"

#include <stdlib.h>
#include <string.h>

#ifndef _WIN32
#include <stdatomic.h>
#include <sys/stat.h>
#include <unistd.h>
#endif

#define ZE_DECLARE(name, args) ze_result_t(*name) args;
#define COUNT(entries) (sizeof(entries) / sizeof((entries)[0]))

typedef struct {
  const char *name;
  const char *symbol;
  void *pointer;
} Entry;

typedef struct {
  ZE_API(ZE_DECLARE)
} ZeApi;

// What Level Zero calls the GPU of a queue. The queue keeps the context and the
// device alive.
typedef struct {
  ze_context_handle_t context;
  ze_device_handle_t device;
  uint8_t uuid[16];
  uint8_t luid[8];
} NativeQueue;

typedef struct {
  GeozlGpuImport base;
  NativeQueue native;
  SyclObject queue;
} SyclImport;

static pthread_mutex_t syclLock = PTHREAD_MUTEX_INITIALIZER;
static int syclVersion;
static SyclApi sycl;
static ZeApi ze;

// Use the libraries that made the queue. Another copy cannot know its objects.
#ifdef _WIN32
#define SYCL_8 "sycl8.dll"
#define SYCL_9 "sycl9.dll"
#define ZE_LOADER "ze_loader.dll"

static void *loaded_library(const char *name) {
  HMODULE library = NULL;
  return GetModuleHandleExA(0, name, &library) ? (void *)library : NULL;
}
#else
#define SYCL_8 "libsycl.so.8"
#define SYCL_9 "libsycl.so.9"
#define ZE_LOADER "libze_loader.so.1"

static void *loaded_library(const char *name) {
  return dlopen(name, RTLD_LAZY | RTLD_NOLOAD);
}
#endif

static int load_entries(void *library, const char *owner, const Entry entries[],
                        size_t count, char *error, size_t errorCapacity) {
  for (size_t i = 0; i < count; ++i) {
    void *address = dlsym(library, entries[i].symbol);
    if (address == NULL)
      return geozl_gpu_error(error, errorCapacity, "%s lacks %s", owner,
                             entries[i].name);
    memcpy(entries[i].pointer, &address, sizeof(address));
  }
  return 0;
}

static int ze_ok(ze_result_t result, const char *operation, char *error,
                 size_t errorCapacity) {
  if (result == ZE_RESULT_SUCCESS)
    return 1;
  geozl_gpu_error(error, errorCapacity, "%s failed with 0x%x", operation,
                  (unsigned)result);
  return 0;
}

static int open_libraries_locked(char *error, size_t errorCapacity) {
#define ZE_ENTRY(name, args) {#name, #name, &ze.name},
#define SYCL_ENTRY(member, method, symbol) {method, symbol, &sycl.member},
  const Entry zeEntries[] = {ZE_API(ZE_ENTRY)};
  const Entry syclEntries[] = {SYCL_API(SYCL_ENTRY)};
  static void *sycl8, *sycl9, *loader;
  if (sycl8 == NULL)
    sycl8 = loaded_library(SYCL_8);
  if (sycl9 == NULL)
    sycl9 = loaded_library(SYCL_9);
  if (sycl8 == NULL && sycl9 == NULL)
    return geozl_gpu_error(error, errorCapacity, "SYCL 8 or 9 is not loaded");
  // Nothing tells which of them made the queue, and the second can come later.
  if (sycl8 != NULL && sycl9 != NULL)
    return geozl_gpu_error(error, errorCapacity,
                           "two versions of SYCL are loaded");
  if (syclVersion != 0)
    return 0;
  if (loader == NULL)
    loader = loaded_library(ZE_LOADER);
  if (loader == NULL)
    return geozl_gpu_error(error, errorCapacity, "Level Zero is not loaded");
  void *library = sycl8 != NULL ? sycl8 : sycl9;
  if (load_entries(loader, "Level Zero", zeEntries, COUNT(zeEntries), error,
                   errorCapacity) != 0 ||
      load_entries(library, "SYCL", syclEntries, COUNT(syclEntries), error,
                   errorCapacity) != 0)
    return 1;
#ifdef _WIN32
  const Entry device[] = {SYCL_DEVICE_API(SYCL_ENTRY)};
  if (sycl8 != NULL && load_entries(library, "SYCL", device, COUNT(device),
                                    error, errorCapacity) != 0)
    return 1;
#endif
  // SYCL has called this already. Level Zero wants it from every library, and
  // its functions go through a null table without it.
  if (!ze_ok(ze.zeInit(0), "zeInit", error, errorCapacity))
    return 1;
  syclVersion = sycl8 != NULL ? 8 : 9;
  return 0;
}

static int open_libraries(char *error, size_t errorCapacity) {
  pthread_mutex_lock(&syclLock);
  const int failed = open_libraries_locked(error, errorCapacity);
  pthread_mutex_unlock(&syclLock);
  return failed;
}

#ifdef _WIN32
static void get_object(SyclGetter get, const void *queue, SyclObject *result) {
  get(queue, result);
}

static void copy_queue(SyclObject *result, const void *queue) {
  sycl.copy_queue(result, queue);
}

static void release_queue(SyclObject *queue) { sycl.destroy_queue(queue); }

static void release_context(SyclObject *context) {
  sycl.destroy_context(context);
}

static void release_device(SyclObject *device) { sycl.destroy_device(device); }
#else
// On Linux the library exports no copy and no destructor, because C++ compiles
// them inline. Each of these objects is a std::shared_ptr, whose second word
// points to the counts below. libstdc++ keeps this layout in its ABI.
typedef struct SharedCounts SharedCounts;
typedef struct {
  void (*destructors[2])(SharedCounts *);
  void (*dispose)(SharedCounts *);
  void (*destroy)(SharedCounts *);
} SharedVirtuals;

struct SharedCounts {
  const SharedVirtuals *virtuals;
  atomic_int uses;
  atomic_int weaks;
};

static void release_shared(const SyclObject *object) {
  SharedCounts *counts = object->words[1];
  if (counts == NULL || atomic_fetch_sub(&counts->uses, 1) != 1)
    return;
  counts->virtuals->dispose(counts);
  if (atomic_fetch_sub(&counts->weaks, 1) == 1)
    counts->virtuals->destroy(counts);
}

static void get_object(SyclGetter get, const void *queue, SyclObject *result) {
  *result = get(queue);
}

static void copy_queue(SyclObject *result, const void *queue) {
  memcpy(result, queue, 2 * sizeof(void *));
  SharedCounts *counts = result->words[1];
  if (counts != NULL)
    atomic_fetch_add(&counts->uses, 1);
}

static void release_queue(SyclObject *queue) { release_shared(queue); }
static void release_context(SyclObject *context) { release_shared(context); }
static void release_device(SyclObject *device) { release_shared(device); }
#endif

static int read_queue(const void *queue, NativeQueue *native, char *error,
                      size_t errorCapacity) {
  SyclObject context = {{NULL}}, device = {{NULL}};
  ze_device_luid_ext_properties_t adapter = {
      .stype = ZE_STRUCTURE_TYPE_DEVICE_LUID_EXT_PROPERTIES};
  ze_device_properties_t properties = {.stype =
                                           ZE_STRUCTURE_TYPE_DEVICE_PROPERTIES};
  if (open_libraries(error, errorCapacity) != 0)
    return 1;
  if (sycl.get_backend(queue) != SYCL_BACKEND_LEVEL_ZERO)
    return geozl_gpu_error(error, errorCapacity,
                           "the SYCL queue does not use Level Zero");
  get_object(sycl.get_context, queue, &context);
  native->context = (ze_context_handle_t)sycl.context_native(&context);
  release_context(&context);
  get_object(sycl.get_device, queue, &device);
  native->device = (ze_device_handle_t)sycl.device_native(&device);
  if (syclVersion == 8)
    release_device(&device);

  if (!ze_ok(ze.zeDeviceGetProperties(native->device, &properties),
             "zeDeviceGetProperties", error, errorCapacity))
    return 1;
  memcpy(native->uuid, properties.uuid, sizeof(native->uuid));
  // Asked apart, because a driver without a LUID may refuse the question.
  properties.pNext = &adapter;
  if (ze.zeDeviceGetProperties(native->device, &properties) !=
      ZE_RESULT_SUCCESS)
    memset(adapter.luid, 0, sizeof(adapter.luid));
  memcpy(native->luid, adapter.luid, sizeof(native->luid));
  return 0;
}

#ifdef _WIN32
static void close_handle(intptr_t handle) { CloseHandle((HANDLE)handle); }

static ze_result_t import_handle(const NativeQueue *native,
                                 const GeozlGpuExport *from, void **pointer) {
  const ze_external_memory_import_win32_handle_t source = {
      .stype = ZE_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMPORT_WIN32,
      .flags = ZE_EXTERNAL_MEMORY_TYPE_FLAG_OPAQUE_WIN32,
      .handle = (void *)from->handle};
  const ze_device_mem_alloc_desc_t desc = {
      .stype = ZE_STRUCTURE_TYPE_DEVICE_MEM_ALLOC_DESC, .pNext = &source};
  const ze_result_t result = ze.zeMemAllocDevice(
      native->context, &desc, from->bytes, 0, native->device, pointer);
  close_handle(from->handle);
  return result;
}
#else
static void close_handle(intptr_t handle) { close((int)handle); }

// Level Zero does not specify who closes the descriptor. Intel's driver closes
// it since 2026. Check the inode before closing it, as another thread may have
// reused the number.
static ze_result_t import_handle(const NativeQueue *native,
                                 const GeozlGpuExport *from, void **pointer) {
  const int fd = (int)from->handle;
  struct stat before, after;
  const int known = fstat(fd, &before) == 0;
  const ze_external_memory_import_fd_t source = {
      .stype = ZE_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMPORT_FD,
      .flags = ZE_EXTERNAL_MEMORY_TYPE_FLAG_DMA_BUF,
      .fd = fd};
  const ze_device_mem_alloc_desc_t desc = {
      .stype = ZE_STRUCTURE_TYPE_DEVICE_MEM_ALLOC_DESC, .pNext = &source};
  const ze_result_t result = ze.zeMemAllocDevice(
      native->context, &desc, from->bytes, 0, native->device, pointer);
  if (known && fstat(fd, &after) == 0 && after.st_dev == before.st_dev &&
      after.st_ino == before.st_ino)
    close_handle(fd);
  return result;
}
#endif

// The free waits for what Level Zero has, and the queue can hold kernels that
// Level Zero has not seen. The wait throws in C++ when the device is lost or
// the queue records a graph, and C cannot catch that, so those do not wait.
static void release_import(GeozlGpuImport *base) {
  SyclImport *import = (SyclImport *)base;
  static const uint64_t nowhere[4];
  const ze_memory_free_ext_desc_t desc = {
      .stype = ZE_STRUCTURE_TYPE_MEMORY_FREE_EXT_DESC,
      .freePolicy = ZE_DRIVER_MEMORY_FREE_POLICY_EXT_FLAG_BLOCKING_FREE};
  if (ze.zeDeviceGetStatus(import->native.device) !=
          ZE_RESULT_ERROR_DEVICE_LOST &&
      sycl.get_state(&import->queue) == SYCL_QUEUE_EXECUTING)
    sycl.wait(&import->queue, nowhere);
  ze.zeMemFreeExt(import->native.context, &desc, base->pointer);
  release_queue(&import->queue);
  free(import);
}

int geozl_gpu_sycl_device(const void *queue, char *error,
                          size_t errorCapacity) {
  NativeQueue native;
  if (error != NULL && errorCapacity != 0)
    error[0] = '\0';
  if (queue == NULL) {
    geozl_gpu_error(error, errorCapacity, "invalid SYCL queue");
    return -1;
  }
  if (read_queue(queue, &native, error, errorCapacity) != 0)
    return -1;
  return geozl_gpu_find_device(GEOZL_GPU_BACKEND_VULKAN, native.uuid,
                               native.luid, error, errorCapacity);
}

GeozlGpuMemory *geozl_gpu_alloc_sycl(GeozlGpu *gpu, size_t bytes,
                                     const void *queue, void **pointer,
                                     char *error, size_t errorCapacity) {
  GeozlGpuExport from;
  GeozlGpuMemory *memory = NULL;
  if (pointer != NULL)
    *pointer = NULL;
  if (error != NULL && errorCapacity != 0)
    error[0] = '\0';
  if (gpu == NULL || queue == NULL || pointer == NULL) {
    geozl_gpu_error(error, errorCapacity, "invalid SYCL allocation");
    return NULL;
  }
  SyclImport *import = calloc(1, sizeof(*import));
  if (import == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  if (read_queue(queue, &import->native, error, errorCapacity) != 0)
    goto failed;
  memory = geozl_gpu_alloc_export(gpu, bytes, &from, error, errorCapacity);
  if (memory == NULL)
    goto failed;
  if (!geozl_gpu_same_id(import->native.uuid, from.uuid, sizeof(from.uuid)) &&
      !geozl_gpu_same_id(import->native.luid, from.luid, sizeof(from.luid))) {
    close_handle(from.handle);
    geozl_gpu_error(error, errorCapacity, "the SYCL queue is on another GPU");
    goto failed;
  }
  if (!ze_ok(import_handle(&import->native, &from, &import->base.pointer),
             "zeMemAllocDevice", error, errorCapacity))
    goto failed;
  copy_queue(&import->queue, queue);
  import->base.release = release_import;
  memory->import = &import->base;
  *pointer = import->base.pointer;
  return memory;

failed:
  free(import);
  geozl_gpu_free(memory);
  return NULL;
}
