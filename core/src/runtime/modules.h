#ifndef GEOZL_GPU_MODULES_H
#define GEOZL_GPU_MODULES_H

#include <stddef.h>

// Kernels compiled by tools/build_gpu_modules.py, named after their program
// and element width, such as pfor2. kind is the file extension: ptx for CUDA,
// hip for HIP, metal for Metal, spv for Vulkan and wgsl for WebGPU. WGSL data
// holds a name because JavaScript supplies the source.
typedef struct {
  const char *name;
  const char *kind;
  const unsigned char *data;
  size_t size;
} GeozlGpuModule;

extern const GeozlGpuModule geozl_gpu_modules[];
extern const size_t geozl_gpu_module_count;

#endif // GEOZL_GPU_MODULES_H
