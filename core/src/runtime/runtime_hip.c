#define GEOZL_HIP
#include "cuda_api.h"

#include <stdlib.h>

typedef struct _hiprtcProgram *hiprtcProgram;

#define HIP_ONLY_API(X)                                                        \
  X(hipGetDevice, , "hipGetDevice", (int *))                                   \
  X(hipSetDevice, , "hipSetDevice", (int))                                     \
  X(hipModuleLoadData, , "hipModuleLoadData", (CUmodule *, const void *))

#define HIPRTC_API(X)                                                          \
  X(hiprtcCreateProgram, , "hiprtcCreateProgram",                              \
    (hiprtcProgram *, const char *, const char *, int, const char *const *,    \
     const char *const *))                                                     \
  X(hiprtcCompileProgram, , "hiprtcCompileProgram",                            \
    (hiprtcProgram, int, const char *const *))                                 \
  X(hiprtcGetCodeSize, , "hiprtcGetCodeSize", (hiprtcProgram, size_t *))       \
  X(hiprtcGetCode, , "hiprtcGetCode", (hiprtcProgram, char *))                 \
  X(hiprtcGetProgramLogSize, , "hiprtcGetProgramLogSize",                      \
    (hiprtcProgram, size_t *))                                                 \
  X(hiprtcGetProgramLog, , "hiprtcGetProgramLog", (hiprtcProgram, char *))     \
  X(hiprtcDestroyProgram, , "hiprtcDestroyProgram", (hiprtcProgram *))

HIP_ONLY_API(DRIVER_DECLARE)
HIPRTC_API(DRIVER_DECLARE)
static const DriverEntry hipOnlyApi[] = {HIP_ONLY_API(DRIVER_ENTRY)};
static const DriverEntry hiprtcApi[] = {HIPRTC_API(DRIVER_ENTRY)};

static int load_backend_api(void *library, char *error, size_t errorCapacity) {
  return load_entries(library, DRIVER_LIBRARY, hipOnlyApi,
                      DRIVER_COUNT(hipOnlyApi), error, errorCapacity) != 0 ||
         open_library("libhiprtc.so.7", hiprtcApi, DRIVER_COUNT(hiprtcApi),
                      error, errorCapacity) == NULL;
}

// HIP selects a device instead of a context, and hipCtxPopCurrent leaves the
// pushed device selected. A context here is its device number plus one, and
// pushes do not nest.
static _Thread_local int callerDevice;

static CUresult cuDevicePrimaryCtxRetain(CUcontext *context, CUdevice device) {
  *context = (CUcontext)((uintptr_t)device + 1);
  return CUDA_SUCCESS;
}

static CUresult cuDevicePrimaryCtxRelease(CUdevice device) {
  (void)device;
  return CUDA_SUCCESS;
}

static CUresult cuCtxPushCurrent(CUcontext context) {
  const CUresult result = hipGetDevice(&callerDevice);
  return result != CUDA_SUCCESS ? result
                                : hipSetDevice((int)((uintptr_t)context - 1));
}

static CUresult cuCtxPopCurrent(CUcontext *context) {
  (void)context;
  return hipSetDevice(callerDevice);
}

static void compile_error(hiprtcProgram program, char *error,
                          size_t errorCapacity) {
  geozl_gpu_error(error, errorCapacity, "hipRTC cannot compile the kernels");
  size_t size = 0;
  if (hiprtcGetProgramLogSize(program, &size) != 0 || size == 0)
    return;
  char *log = calloc(1, size + 1);
  if (log != NULL && hiprtcGetProgramLog(program, log) == 0)
    append_log(log, error, errorCapacity);
  free(log);
}

// HIP does not copy the code it loads, so the caller keeps it.
static int load_module(CUmodule *module, void **code, const void *source,
                       size_t sourceSize, char *error, size_t errorCapacity) {
  char *text = malloc(sourceSize + 1);
  if (text == NULL)
    return geozl_gpu_error(error, errorCapacity, "out of memory");
  memcpy(text, source, sourceSize);
  text[sourceSize] = 0;

  int failed = 1;
  hiprtcProgram program = NULL;
  size_t codeSize = 0;
  if (hiprtcCreateProgram(&program, text, "geozl", 0, NULL, NULL) != 0) {
    geozl_gpu_error(error, errorCapacity, "hipRTC cannot create a program");
    goto done;
  }
  // Without options hipRTC compiles for the current device.
  if (hiprtcCompileProgram(program, 0, NULL) != 0 ||
      hiprtcGetCodeSize(program, &codeSize) != 0 || codeSize == 0) {
    compile_error(program, error, errorCapacity);
    goto done;
  }
  *code = malloc(codeSize);
  if (*code == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    goto done;
  }
  if (hiprtcGetCode(program, *code) != 0) {
    geozl_gpu_error(error, errorCapacity, "hipRTC returned no code");
    goto done;
  }
  failed = !cuda_ok(hipModuleLoadData(module, *code), "cuModuleLoadData", error,
                    errorCapacity);
  if (failed)
    *module = NULL;

done:
  if (program != NULL)
    hiprtcDestroyProgram(&program);
  free(text);
  return failed;
}

#include "runtime_cuda.c"
