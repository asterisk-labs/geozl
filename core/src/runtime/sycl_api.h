#ifndef GEOZL_GPU_SYCL_API_H
#define GEOZL_GPU_SYCL_API_H

#include <stddef.h>
#include <stdint.h>

// Copies of what the import uses from Level Zero's ze_api.h and from the C++
// library of SYCL, so that no build needs either of them.

typedef int32_t ze_result_t;
typedef int32_t ze_structure_type_t;
typedef struct ZeContext *ze_context_handle_t;
typedef struct ZeDevice *ze_device_handle_t;

enum {
  ZE_RESULT_SUCCESS = 0,
  ZE_RESULT_ERROR_DEVICE_LOST = 0x70000001,
  ZE_STRUCTURE_TYPE_DEVICE_PROPERTIES = 0x3,
  ZE_STRUCTURE_TYPE_DEVICE_MEM_ALLOC_DESC = 0x15,
  ZE_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMPORT_FD = 0x19,
  ZE_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMPORT_WIN32 = 0x22,
  ZE_STRUCTURE_TYPE_MEMORY_FREE_EXT_DESC = 0x1000a,
  ZE_STRUCTURE_TYPE_DEVICE_LUID_EXT_PROPERTIES = 0x1000d,
  ZE_EXTERNAL_MEMORY_TYPE_FLAG_DMA_BUF = 0x2,
  ZE_EXTERNAL_MEMORY_TYPE_FLAG_OPAQUE_WIN32 = 0x4,
  ZE_DRIVER_MEMORY_FREE_POLICY_EXT_FLAG_BLOCKING_FREE = 0x1,
};

typedef struct {
  ze_structure_type_t stype;
  void *pNext;
  int32_t type;
  uint32_t vendorId;
  uint32_t deviceId;
  uint32_t flags;
  uint32_t subdeviceId;
  uint32_t coreClockRate;
  uint64_t maxMemAllocSize;
  uint32_t maxHardwareContexts;
  uint32_t maxCommandQueuePriority;
  uint32_t numThreadsPerEU;
  uint32_t physicalEUSimdWidth;
  uint32_t numEUsPerSubslice;
  uint32_t numSubslicesPerSlice;
  uint32_t numSlices;
  uint64_t timerResolution;
  uint32_t timestampValidBits;
  uint32_t kernelTimestampValidBits;
  uint8_t uuid[16];
  char name[256];
} ze_device_properties_t;

typedef struct {
  ze_structure_type_t stype;
  void *pNext;
  uint8_t luid[8];
  uint32_t nodeMask;
} ze_device_luid_ext_properties_t;

typedef struct {
  ze_structure_type_t stype;
  const void *pNext;
  uint32_t flags;
  uint32_t ordinal;
} ze_device_mem_alloc_desc_t;

typedef struct {
  ze_structure_type_t stype;
  const void *pNext;
  uint32_t flags;
  int fd;
} ze_external_memory_import_fd_t;

typedef struct {
  ze_structure_type_t stype;
  const void *pNext;
  uint32_t flags;
  void *handle;
  const void *name;
} ze_external_memory_import_win32_handle_t;

typedef struct {
  ze_structure_type_t stype;
  const void *pNext;
  uint32_t freePolicy;
} ze_memory_free_ext_desc_t;

#define ZE_API(X)                                                              \
  X(zeInit, (uint32_t))                                                        \
  X(zeDeviceGetProperties, (ze_device_handle_t, ze_device_properties_t *))     \
  X(zeDeviceGetStatus, (ze_device_handle_t))                                   \
  X(zeMemAllocDevice,                                                          \
    (ze_context_handle_t, const ze_device_mem_alloc_desc_t *, size_t, size_t,  \
     ze_device_handle_t, void **))                                             \
  X(zeMemFreeExt,                                                              \
    (ze_context_handle_t, const ze_memory_free_ext_desc_t *, void *))

// The methods below keep their exported names in SYCL 8 and 9, the versions
// that PyTorch ships. A sycl::queue and a sycl::context hold one
// std::shared_ptr. So does a sycl::device in SYCL 8, and in SYCL 9 it holds one
// pointer that nobody owns.
enum {
  SYCL_BACKEND_LEVEL_ZERO = 2,
  SYCL_QUEUE_EXECUTING = 0,
};

// Room for an object that a method returns. C++ returns these classes in memory
// that the caller gives, and the third word makes C do the same with this.
typedef struct {
  void *words[3];
} SyclObject;

// On Windows the address of that memory comes after the object in the
// arguments. On Linux it is where C has it for a function that returns a
// struct.
#ifdef _WIN32
typedef void *(*SyclGetter)(const void *self, SyclObject *result);
#define SYCL_NAME(itanium, microsoft) microsoft
#else
typedef SyclObject (*SyclGetter)(const void *self);
#define SYCL_NAME(itanium, microsoft) itanium
#endif

typedef struct {
  char (*get_backend)(const void *queue);
  int (*get_state)(const void *queue);
  SyclGetter get_context;
  SyclGetter get_device;
  uintptr_t (*context_native)(const void *context);
  uintptr_t (*device_native)(const void *device);
  void (*wait)(void *queue, const void *codeLocation);
#ifdef _WIN32
  void *(*copy_queue)(void *self, const void *queue);
  void (*destroy_queue)(void *queue);
  void (*destroy_context)(void *context);
  void (*destroy_device)(void *device);
#endif
} SyclApi;

// The pointer in SyclApi, the method and its exported name.
#define SYCL_METHODS(X)                                                        \
  X(get_backend, "queue::get_backend",                                         \
    SYCL_NAME("_ZNK4sycl3_V15queue11get_backendEv",                            \
              "?get_backend@queue@_V1@sycl@@QEBA?AW4backend@23@XZ"))           \
  X(get_state, "queue::ext_oneapi_get_state",                                  \
    SYCL_NAME("_ZNK4sycl3_V15queue20ext_oneapi_get_stateEv",                   \
              "?ext_oneapi_get_state@queue@_V1@sycl@@QEBA?AW4queue_state@"     \
              "experimental@oneapi@ext@23@XZ"))                                \
  X(get_context, "queue::get_context",                                         \
    SYCL_NAME("_ZNK4sycl3_V15queue11get_contextEv",                            \
              "?get_context@queue@_V1@sycl@@QEBA?AVcontext@23@XZ"))            \
  X(get_device, "queue::get_device",                                           \
    SYCL_NAME("_ZNK4sycl3_V15queue10get_deviceEv",                             \
              "?get_device@queue@_V1@sycl@@QEBA?AVdevice@23@XZ"))              \
  X(context_native, "context::getNative",                                      \
    SYCL_NAME("_ZNK4sycl3_V17context9getNativeEv",                             \
              "?getNative@context@_V1@sycl@@AEBA_KXZ"))                        \
  X(device_native, "device::getNative",                                        \
    SYCL_NAME("_ZNK4sycl3_V16device9getNativeEv",                              \
              "?getNative@device@_V1@sycl@@AEBA_KXZ"))                         \
  X(wait, "queue::wait_proxy",                                                 \
    SYCL_NAME("_ZN4sycl3_V15queue10wait_proxyERKNS0_6detail13code_locationE",  \
              "?wait_proxy@queue@_V1@sycl@@QEAAXAEBUcode_location@detail@23@@" \
              "Z"))

// Only the library for Windows exports these, and ~device only in SYCL 8.
#ifdef _WIN32
#define SYCL_API(X)                                                            \
  SYCL_METHODS(X)                                                              \
  X(copy_queue, "queue::queue", "??0queue@_V1@sycl@@QEAA@AEBV012@@Z")          \
  X(destroy_queue, "queue::~queue", "??1queue@_V1@sycl@@QEAA@XZ")              \
  X(destroy_context, "context::~context", "??1context@_V1@sycl@@QEAA@XZ")
#define SYCL_DEVICE_API(X)                                                     \
  X(destroy_device, "device::~device", "??1device@_V1@sycl@@QEAA@XZ")
#else
#define SYCL_API SYCL_METHODS
#endif

#endif // GEOZL_GPU_SYCL_API_H
