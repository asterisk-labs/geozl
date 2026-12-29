#include "geozl/gpu.h"

#include "runtime/dlpack_api.h"
#include "runtime/runtime_internal.h"

#include <stdatomic.h>
#include <stdlib.h>
#include <string.h>

// The deleters use no Python calls, so any thread can release manager_ctx,
// including while Python exits.
typedef struct {
  union {
    DLManagedTensorVersioned versioned;
    DLManagedTensor legacy;
  } object;
  int64_t shape;
  int64_t stride;
  GeozlGpuMemory *memory;
} Export;

// PyTorch may drop a tensor while kernels that read it are still queued. So the
// last object waits for them, unless the memory goes with it, whose free waits.
// Another export can come and go during the wait, and then that one waits too.
static void release(Export *out) {
  GeozlGpuMemory *memory = out->memory;
  int failed = 0;
  if (atomic_fetch_sub(&memory->objects, 1) == 1 &&
      memory->ops->memory_wait != NULL && atomic_load(&memory->references) > 1)
    failed = memory->ops->memory_wait(memory);
  if (!failed)
    atomic_fetch_sub(&memory->busy, 1);
  geozl_gpu_memory_destroy(memory);
  free(out);
}

static void delete_versioned(DLManagedTensorVersioned *self) {
  release(self->manager_ctx);
}

static void delete_legacy(DLManagedTensor *self) { release(self->manager_ctx); }

// Where another library finds the memory, or 0 when none can. A handle keeps
// the offset apart. An address includes it, because PyTorch before 2.10 ignores
// byte_offset.
static int locate(const GeozlGpuMemory *memory, size_t offset,
                  DLTensor *tensor) {
  const GeozlGpuBackendOps *ops = memory->ops;
  // The address already names the GPU to a SYCL library.
  if (memory->import != NULL) {
    tensor->device = (DLDevice){kDLOneAPI, 0};
    tensor->data = (uint8_t *)memory->import->pointer + offset;
    return 1;
  }
  if (ops->dlpackDevice == 0)
    return 0;
  uint8_t *data = ops->memory_data(memory);
  tensor->device = (DLDevice){ops->dlpackDevice, memory->device};
  tensor->data = ops->dlpackHandle ? data : data + offset;
  tensor->byte_offset = ops->dlpackHandle ? offset : 0;
  return 1;
}

void *geozl_gpu_dlpack(GeozlGpuMemory *memory, size_t offset, size_t count,
                       uint8_t code, uint8_t bits, int versioned, char *error,
                       size_t errorCapacity) {
  if (error != NULL && errorCapacity != 0)
    error[0] = '\0';
  const size_t bytes = bits / 8;
  if (memory == NULL || bytes == 0 || bits % 8 != 0 || offset % bytes != 0 ||
      offset > memory->bytes || count > (memory->bytes - offset) / bytes) {
    geozl_gpu_error(error, errorCapacity, "invalid DLPack export");
    return NULL;
  }
  DLTensor tensor = {.ndim = 1, .dtype = {code, bits, 1}};
  if (!locate(memory, offset, &tensor)) {
    geozl_gpu_error(error, errorCapacity,
                    "GPU memory cannot be exported to DLPack");
    return NULL;
  }
  // DLPack wants no pointer in an empty tensor. PyTorch refuses that from SYCL,
  // where it finds the GPU with the pointer. The offset could be past the end.
  if (count == 0) {
    tensor.data = memory->import != NULL ? memory->import->pointer : NULL;
    tensor.byte_offset = 0;
  }
  Export *out = calloc(1, sizeof(*out));
  if (out == NULL) {
    geozl_gpu_error(error, errorCapacity, "out of memory");
    return NULL;
  }
  out->shape = (int64_t)count;
  out->stride = 1;
  out->memory = geozl_gpu_memory_retain(memory);
  atomic_fetch_add(&memory->busy, 1);
  atomic_fetch_add(&memory->objects, 1);
  tensor.shape = &out->shape;
  tensor.strides = &out->stride;
  if (!versioned) {
    out->object.legacy = (DLManagedTensor){tensor, out, delete_legacy};
    return &out->object.legacy;
  }
  out->object.versioned = (DLManagedTensorVersioned){
      .version = {1, 0},
      .manager_ctx = out,
      .deleter = delete_versioned,
      .dl_tensor = tensor,
  };
  return &out->object.versioned;
}

int geozl_gpu_idle(const GeozlGpuMemory *memory) {
  return memory != NULL && memory->ops->memory_wait != NULL &&
         atomic_load(&memory->busy) == 0;
}

typedef int (*IsValid)(void *capsule, const char *name);
typedef void *(*GetPointer)(void *capsule, const char *name);

// Atomic because two threads may export for the first time at once.
static _Atomic(IsValid) capsuleIsValid;
static _Atomic(GetPointer) capsuleGetPointer;

// A consumer renames the capsule when it takes the object, and then it calls
// the deleter itself.
static void destroy_capsule(void *capsule) {
  const IsValid valid = atomic_load(&capsuleIsValid);
  const GetPointer pointer = atomic_load(&capsuleGetPointer);
  if (valid(capsule, "dltensor_versioned")) {
    DLManagedTensorVersioned *object = pointer(capsule, "dltensor_versioned");
    object->deleter(object);
  } else if (valid(capsule, "dltensor")) {
    DLManagedTensor *object = pointer(capsule, "dltensor");
    object->deleter(object);
  }
}

void *geozl_gpu_capsule_destructor(void *isValid, void *getPointer) {
  void (*const destructor)(void *) = destroy_capsule;
  IsValid valid;
  GetPointer pointer;
  void *address;
  memcpy(&valid, &isValid, sizeof(valid));
  memcpy(&pointer, &getPointer, sizeof(pointer));
  memcpy(&address, &destructor, sizeof(address));
  atomic_store(&capsuleIsValid, valid);
  atomic_store(&capsuleGetPointer, pointer);
  return address;
}
