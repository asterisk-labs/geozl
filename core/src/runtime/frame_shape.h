#ifndef GEOZL_GPU_FRAME_SHAPE_H
#define GEOZL_GPU_FRAME_SHAPE_H

#include <stddef.h>
#include <stdint.h>

// Where one decoded frame lands in the output, in elements.
typedef struct {
  size_t outOff;
  size_t nbElts;
  size_t width;
  uint32_t planes;
} GeozlGpuFrameShape;

#endif // GEOZL_GPU_FRAME_SHAPE_H
