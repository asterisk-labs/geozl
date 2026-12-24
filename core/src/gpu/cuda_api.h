#ifndef GEOZL_GPU_CUDA_API_H
#define GEOZL_GPU_CUDA_API_H

#include "platform.h"
#include "runtime_internal.h"

#include <stdint.h>
#include <string.h>

// One table gives the CUDA and HIP symbol of each shared driver call. A file
// that defines GEOZL_HIP before this header calls HIP by the CUDA names.

typedef int CUresult;
typedef int CUdevice;
typedef unsigned long long CUdeviceptr;
typedef struct CUctx_st *CUcontext;
typedef struct CUmod_st *CUmodule;
typedef struct CUfunc_st *CUfunction;
typedef struct CUstream_st *CUstream;
typedef struct CUevent_st *CUevent;
typedef struct CUmemPoolHandle_st *CUmemoryPool;
typedef int CUjit_option;

// Copy of CUmemPoolProps, since this file does not include cuda.h.
typedef struct {
  int allocType;
  int handleTypes;
  int locationType;
  int locationId;
  void *win32SecurityAttributes;
  unsigned char reserved[64];
} CudaPoolProps;

#define CUDA_SUCCESS 0
#define CU_STREAM_NON_BLOCKING 1
#define CU_EVENT_DEFAULT 0
#define CU_EVENT_DISABLE_TIMING 2
#define CU_FUNC_ATTRIBUTE_MAX_THREADS_PER_BLOCK 0
#define CU_MEM_ALLOCATION_TYPE_PINNED 1
#define CU_MEM_LOCATION_TYPE_DEVICE 1
#define CU_MEMPOOL_ATTR_RELEASE_THRESHOLD 4

// HIP numbers its device attributes differently.
#ifdef GEOZL_HIP
#define DRIVER_NAME "HIP"
#define DRIVER_PREFIX "hip"
#define DRIVER_LIBRARY "libamdhip64.so.7"
#define DRIVER_MISSING "no ROCm runtime"
#define DRIVER_SYMBOL(cuda, hip) hip
#define CU_DEVICE_ATTRIBUTE_MAX_THREADS_PER_BLOCK 56
#define CU_DEVICE_ATTRIBUTE_MAX_GRID_DIM_X 29
#define CU_DEVICE_ATTRIBUTE_MAX_GRID_DIM_Y 30
#define CU_DEVICE_ATTRIBUTE_MEMORY_POOLS_SUPPORTED 88
// HIP 7.2 to 10.2 frees a block twice after one of its pools runs out of
// memory, and the process aborts. HIP uses spares until AMD fixes that.
#define DRIVER_POOLS 0
#else
#define DRIVER_NAME "CUDA"
#define DRIVER_PREFIX "cu"
#define DRIVER_LIBRARY CUDA_LIBRARY
#define DRIVER_MISSING "no NVIDIA driver"
#define DRIVER_SYMBOL(cuda, hip) cuda
#define CU_DEVICE_ATTRIBUTE_MAX_THREADS_PER_BLOCK 1
#define CU_DEVICE_ATTRIBUTE_MAX_GRID_DIM_X 5
#define CU_DEVICE_ATTRIBUTE_MAX_GRID_DIM_Y 6
#define CU_DEVICE_ATTRIBUTE_MEMORY_POOLS_SUPPORTED 115
#define DRIVER_POOLS 1
#endif

#define CU_API(X)                                                              \
  X(cuInit, "cuInit", "hipInit", (unsigned))                                   \
  X(cuGetErrorString, "cuGetErrorString", "hipDrvGetErrorString",              \
    (CUresult, const char **))                                                 \
  X(cuDeviceGet, "cuDeviceGet", "hipDeviceGet", (CUdevice *, int))             \
  X(cuDeviceGetName, "cuDeviceGetName", "hipDeviceGetName",                    \
    (char *, int, CUdevice))                                                   \
  X(cuDeviceGetAttribute, "cuDeviceGetAttribute", "hipDeviceGetAttribute",     \
    (int *, int, CUdevice))                                                    \
  X(cuModuleUnload, "cuModuleUnload", "hipModuleUnload", (CUmodule))           \
  X(cuModuleGetFunction, "cuModuleGetFunction", "hipModuleGetFunction",        \
    (CUfunction *, CUmodule, const char *))                                    \
  X(cuModuleGetGlobal, "cuModuleGetGlobal_v2", "hipModuleGetGlobal",           \
    (CUdeviceptr *, size_t *, CUmodule, const char *))                         \
  X(cuFuncGetAttribute, "cuFuncGetAttribute", "hipFuncGetAttribute",           \
    (int *, int, CUfunction))                                                  \
  X(cuMemHostAlloc, "cuMemHostAlloc", "hipHostMalloc",                         \
    (void **, size_t, unsigned))                                               \
  X(cuMemFreeHost, "cuMemFreeHost", "hipHostFree", (void *))                   \
  X(cuMemAlloc, "cuMemAlloc_v2", "hipMalloc", (CUdeviceptr *, size_t))         \
  X(cuMemFree, "cuMemFree_v2", "hipFree", (CUdeviceptr))                       \
  X(cuMemGetAddressRange, "cuMemGetAddressRange_v2", "hipMemGetAddressRange",  \
    (CUdeviceptr *, size_t *, CUdeviceptr))                                    \
  X(cuMemcpyHtoDAsync, "cuMemcpyHtoDAsync_v2", "hipMemcpyHtoDAsync",           \
    (CUdeviceptr, const void *, size_t, CUstream))                             \
  X(cuMemcpyDtoH, "cuMemcpyDtoH_v2", "hipMemcpyDtoH",                          \
    (void *, CUdeviceptr, size_t))                                             \
  X(cuMemcpyDtoHAsync, "cuMemcpyDtoHAsync_v2", "hipMemcpyDtoHAsync",           \
    (void *, CUdeviceptr, size_t, CUstream))                                   \
  X(cuStreamCreate, "cuStreamCreate", "hipStreamCreateWithFlags",              \
    (CUstream *, unsigned))                                                    \
  X(cuStreamDestroy, "cuStreamDestroy_v2", "hipStreamDestroy", (CUstream))     \
  X(cuStreamSynchronize, "cuStreamSynchronize", "hipStreamSynchronize",        \
    (CUstream))                                                                \
  X(cuEventCreate, "cuEventCreate", "hipEventCreateWithFlags",                 \
    (CUevent *, unsigned))                                                     \
  X(cuEventDestroy, "cuEventDestroy_v2", "hipEventDestroy", (CUevent))         \
  X(cuEventRecord, "cuEventRecord", "hipEventRecord", (CUevent, CUstream))     \
  X(cuEventSynchronize, "cuEventSynchronize", "hipEventSynchronize",           \
    (CUevent))                                                                 \
  X(cuEventElapsedTime, "cuEventElapsedTime", "hipEventElapsedTime",           \
    (float *, CUevent, CUevent))                                               \
  X(cuLaunchKernel, "cuLaunchKernel", "hipModuleLaunchKernel",                 \
    (CUfunction, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned,   \
     unsigned, CUstream, void **, void **))

// Memory pool calls. When the driver lacks them, each program keeps a few
// freed buffers to reuse, its spares.
#define CU_POOL_API(X)                                                         \
  X(cuCtxSynchronize, "cuCtxSynchronize", "hipDeviceSynchronize", (void))      \
  X(cuMemPoolCreate, "cuMemPoolCreate", "hipMemPoolCreate",                    \
    (CUmemoryPool *, const CudaPoolProps *))                                   \
  X(cuMemPoolDestroy, "cuMemPoolDestroy", "hipMemPoolDestroy", (CUmemoryPool)) \
  X(cuMemPoolSetAttribute, "cuMemPoolSetAttribute", "hipMemPoolSetAttribute",  \
    (CUmemoryPool, int, void *))                                               \
  X(cuMemAllocFromPoolAsync, "cuMemAllocFromPoolAsync",                        \
    "hipMallocFromPoolAsync", (CUdeviceptr *, size_t, CUmemoryPool, CUstream)) \
  X(cuMemFreeAsync, "cuMemFreeAsync", "hipFreeAsync", (CUdeviceptr, CUstream))

// A driver function and the pointer that receives its address.
typedef struct {
  const char *symbol;
  void *pointer;
} DriverEntry;

#define DRIVER_DECLARE(name, cuda, hip, args) static CUresult(*name) args;
#define DRIVER_ENTRY(name, cuda, hip, args) {DRIVER_SYMBOL(cuda, hip), &name},
#define DRIVER_COUNT(entries) (sizeof(entries) / sizeof((entries)[0]))

CU_API(DRIVER_DECLARE)
CU_POOL_API(DRIVER_DECLARE)
static const DriverEntry cudaApi[] = {CU_API(DRIVER_ENTRY)};
static const DriverEntry cudaPoolApi[] = {CU_POOL_API(DRIVER_ENTRY)};

static int driver_entry(void *library, const DriverEntry *entry) {
  void *address = dlsym(library, entry->symbol);
  memcpy(entry->pointer, &address, sizeof(address));
  return address != NULL;
}

static int load_entries(void *library, const char *file,
                        const DriverEntry entries[], size_t count, char *error,
                        size_t errorCapacity) {
  for (size_t i = 0; i < count; ++i)
    if (!driver_entry(library, &entries[i]))
      return geozl_gpu_error(error, errorCapacity, "%s lacks %s", file,
                             entries[i].symbol);
  return 0;
}

static void *open_library(const char *file, const DriverEntry entries[],
                          size_t count, char *error, size_t errorCapacity) {
  void *library = dlopen(file, RTLD_NOW | RTLD_LOCAL);
#ifdef GEOZL_HIP
  // Try ROCm's default library directory.
  if (library == NULL) {
    char path[64];
    snprintf(path, sizeof(path), "/opt/rocm/lib/%s", file);
    library = dlopen(path, RTLD_NOW | RTLD_LOCAL);
  }
#endif
  if (library == NULL) {
    geozl_gpu_error(error, errorCapacity, DRIVER_MISSING ": %s", dlerror());
    return NULL;
  }
  if (load_entries(library, file, entries, count, error, errorCapacity) != 0) {
    dlclose(library);
    return NULL;
  }
  return library;
}

// Call sites name the CUDA function, and HIP reports it with its own prefix.
static int cuda_ok(CUresult result, const char *operation, char *error,
                   size_t errorCapacity) {
  if (result == CUDA_SUCCESS)
    return 1;
  const char *message = NULL;
  if (cuGetErrorString != NULL)
    cuGetErrorString(result, &message);
  geozl_gpu_error(error, errorCapacity, DRIVER_PREFIX "%s: %s",
                  operation + strlen("cu"),
                  message == NULL ? DRIVER_NAME " error" : message);
  return 0;
}

// Adds the first line of a compiler log to an error already written.
static void append_log(const char *log, char *error, size_t errorCapacity) {
  const int line = (int)strcspn(log, "\n");
  if (line == 0 || error == NULL || errorCapacity == 0)
    return;
  const size_t used = strlen(error);
  snprintf(error + used, errorCapacity - used, ": %.*s", line, log);
}

#endif // GEOZL_GPU_CUDA_API_H
