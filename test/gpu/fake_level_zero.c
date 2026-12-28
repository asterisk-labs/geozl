// A stand-in for the Level Zero loader. An import maps the memory for the CPU.

#include "fake_sycl.h"

#include "runtime/sycl_api.h"

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#else
#include <fcntl.h>
#include <sys/mman.h>
#include <unistd.h>
#endif

// The numbers and the layouts of the public ze_api.h. GeoZL and this file share
// the copy in sycl_api.h, so without them a wrong one would pass.
#define PUBLIC(name, value) _Static_assert((name) == (value), #name)
PUBLIC(ZE_RESULT_ERROR_DEVICE_LOST, 0x70000001);
PUBLIC(ZE_STRUCTURE_TYPE_DEVICE_PROPERTIES, 0x3);
PUBLIC(ZE_STRUCTURE_TYPE_DEVICE_MEM_ALLOC_DESC, 0x15);
PUBLIC(ZE_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMPORT_FD, 0x19);
PUBLIC(ZE_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMPORT_WIN32, 0x22);
PUBLIC(ZE_STRUCTURE_TYPE_MEMORY_FREE_EXT_DESC, 0x1000a);
PUBLIC(ZE_STRUCTURE_TYPE_DEVICE_LUID_EXT_PROPERTIES, 0x1000d);
PUBLIC(ZE_EXTERNAL_MEMORY_TYPE_FLAG_DMA_BUF, 0x2);
PUBLIC(ZE_EXTERNAL_MEMORY_TYPE_FLAG_OPAQUE_WIN32, 0x4);
PUBLIC(ZE_DRIVER_MEMORY_FREE_POLICY_EXT_FLAG_BLOCKING_FREE, 0x1);
PUBLIC(sizeof(ze_device_properties_t), 368);
PUBLIC(offsetof(ze_device_properties_t, uuid), 96);
PUBLIC(sizeof(ze_device_luid_ext_properties_t), 32);
PUBLIC(offsetof(ze_device_luid_ext_properties_t, luid), 16);
PUBLIC(sizeof(ze_device_mem_alloc_desc_t), 24);
PUBLIC(offsetof(ze_external_memory_import_fd_t, fd), 20);
PUBLIC(offsetof(ze_external_memory_import_win32_handle_t, handle), 24);
PUBLIC(offsetof(ze_memory_free_ext_desc_t, freePolicy), 16);

#define EXPECT(condition)                                                      \
  do {                                                                         \
    if (!(condition)) {                                                        \
      fprintf(stderr, "Level Zero got a wrong call: %s\n", #condition);        \
      ++fake->wrong;                                                           \
    }                                                                          \
  } while (0)

static Fake *fake;
static int started;

FAKE_EXPORT void fake_start(Fake *state) { fake = state; }

FAKE_EXPORT ze_result_t zeInit(uint32_t flags) {
  EXPECT(flags == 0);
  started = fake->start == ZE_RESULT_SUCCESS;
  return fake->start;
}

FAKE_EXPORT ze_result_t zeDeviceGetProperties(
    ze_device_handle_t device, ze_device_properties_t *properties) {
  EXPECT(started);
  EXPECT((uintptr_t)device == FAKE_DEVICE);
  EXPECT(properties->stype == ZE_STRUCTURE_TYPE_DEVICE_PROPERTIES);
  memcpy(properties->uuid, fake->uuid, sizeof(properties->uuid));
  ze_device_luid_ext_properties_t *adapter = properties->pNext;
  if (adapter == NULL)
    return ZE_RESULT_SUCCESS;
  EXPECT(adapter->stype == ZE_STRUCTURE_TYPE_DEVICE_LUID_EXT_PROPERTIES);
  EXPECT(adapter->pNext == NULL);
  memcpy(adapter->luid, fake->luid, sizeof(adapter->luid));
  return fake->refusesLuid;
}

FAKE_EXPORT ze_result_t zeDeviceGetStatus(ze_device_handle_t device) {
  EXPECT((uintptr_t)device == FAKE_DEVICE);
  fake_call(fake, "status");
  return fake->lost ? ZE_RESULT_ERROR_DEVICE_LOST : ZE_RESULT_SUCCESS;
}

#ifdef _WIN32
static void *map_source(const void *next, size_t bytes) {
  const ze_external_memory_import_win32_handle_t *source = next;
  EXPECT(source->stype == ZE_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMPORT_WIN32);
  EXPECT(source->pNext == NULL);
  EXPECT(source->flags == ZE_EXTERNAL_MEMORY_TYPE_FLAG_OPAQUE_WIN32);
  EXPECT(source->name == NULL);
  return MapViewOfFile(source->handle, FILE_MAP_ALL_ACCESS, 0, 0, bytes);
}

static void unmap(void *pointer) { UnmapViewOfFile(pointer); }
#else
static void *map_source(const void *next, size_t bytes) {
  const ze_external_memory_import_fd_t *source = next;
  EXPECT(source->stype == ZE_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMPORT_FD);
  EXPECT(source->pNext == NULL);
  EXPECT(source->flags == ZE_EXTERNAL_MEMORY_TYPE_FLAG_DMA_BUF);
  void *pointer =
      mmap(NULL, bytes, PROT_READ | PROT_WRITE, MAP_SHARED, source->fd, 0);
  if (fake->closes)
    close(source->fd);
  if (fake->reuses)
    EXPECT(open("/dev/null", O_RDONLY) == source->fd);
  return pointer == MAP_FAILED ? NULL : pointer;
}

static void unmap(void *pointer) { munmap(pointer, fake->imported); }
#endif

FAKE_EXPORT ze_result_t zeMemAllocDevice(ze_context_handle_t context,
                                         const ze_device_mem_alloc_desc_t *desc,
                                         size_t bytes, size_t alignment,
                                         ze_device_handle_t device,
                                         void **pointer) {
  EXPECT((uintptr_t)context == FAKE_CONTEXT);
  EXPECT((uintptr_t)device == FAKE_DEVICE);
  EXPECT(desc->stype == ZE_STRUCTURE_TYPE_DEVICE_MEM_ALLOC_DESC);
  EXPECT(desc->flags == 0 && desc->ordinal == 0 && alignment == 0);
  fake_call(fake, "import");
  if (fake->refusal != 0)
    return fake->refusal;
  *pointer = map_source(desc->pNext, bytes);
  EXPECT(*pointer != NULL);
  fake->imported = bytes;
  return ZE_RESULT_SUCCESS;
}

FAKE_EXPORT ze_result_t zeMemFreeExt(ze_context_handle_t context,
                                     const ze_memory_free_ext_desc_t *desc,
                                     void *pointer) {
  EXPECT((uintptr_t)context == FAKE_CONTEXT);
  EXPECT(desc->stype == ZE_STRUCTURE_TYPE_MEMORY_FREE_EXT_DESC);
  EXPECT(desc->pNext == NULL);
  EXPECT(desc->freePolicy ==
         ZE_DRIVER_MEMORY_FREE_POLICY_EXT_FLAG_BLOCKING_FREE);
  fake_call(fake, "free");
  unmap(pointer);
  return ZE_RESULT_SUCCESS;
}
