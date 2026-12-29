#ifndef GEOZL_GPU_DLPACK_API_H
#define GEOZL_GPU_DLPACK_API_H

#include "geozl/export.h"

#include <stdint.h>

// Copy of what GeoZL uses from DLPack 1, since this project does not include
// dlpack.h.

enum { kDLCUDA = 2, kDLMetal = 8, kDLROCM = 10, kDLOneAPI = 14 };

typedef struct {
  int32_t device_type;
  int32_t device_id;
} DLDevice;

typedef struct {
  uint8_t code;
  uint8_t bits;
  uint16_t lanes;
} DLDataType;

typedef struct {
  void *data;
  DLDevice device;
  int32_t ndim;
  DLDataType dtype;
  int64_t *shape;
  int64_t *strides;
  uint64_t byte_offset;
} DLTensor;

// The object before DLPack 1.
typedef struct DLManagedTensor {
  DLTensor dl_tensor;
  void *manager_ctx;
  void (*deleter)(struct DLManagedTensor *self);
} DLManagedTensor;

typedef struct {
  uint32_t major;
  uint32_t minor;
} DLPackVersion;

typedef struct DLManagedTensorVersioned {
  DLPackVersion version;
  void *manager_ctx;
  void (*deleter)(struct DLManagedTensorVersioned *self);
  uint64_t flags;
  DLTensor dl_tensor;
} DLManagedTensorVersioned;

// For the Python package, which has no compiled part. Returns the destructor of
// a PyCapsule that holds an object of geozl_gpu_dlpack, which frees the object
// when no consumer took it. Python code cannot do that, because a consumer that
// refuses an object drops the capsule while its exception is set. The caller
// passes PyCapsule_IsValid and PyCapsule_GetPointer, so GeoZL does not link to
// Python.
GEOZL_API void *geozl_gpu_capsule_destructor(void *isValid, void *getPointer);

#endif // GEOZL_GPU_DLPACK_API_H
