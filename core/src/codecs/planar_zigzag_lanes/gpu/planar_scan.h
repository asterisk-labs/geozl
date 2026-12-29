#ifndef GEOZL_GPU_PLANAR_SCAN_H
#define GEOZL_GPU_PLANAR_SCAN_H

#include "runtime/frame_shape.h"
#include "runtime/host_alloc.h"

#include <stddef.h>
#include <stdint.h>

// Planes wider than one segment of the scan kernels take the row and column
// passes instead of scan_planes. CUDA caps grid Y at 65535, and those passes
// cover four rows or 128 columns per group. The limit of rows is for
// scan_planes too. There one wave adds the rows of a plane one after another,
// so a tiny frame with millions of rows would keep the GPU busy for long.
#define GEOZL_GPU_SCAN_SEGMENT 256
#define GEOZL_GPU_SCAN_MAX_ROWS ((size_t)65535 * 4)
#define GEOZL_GPU_SCAN_MAX_WIDTH ((size_t)65535 * 128)

// Mirrors plane_task in planar_scan.slang.
typedef struct {
  uint32_t outBase;
  uint32_t width;
  uint32_t rows;
  uint32_t firstColumn;
} GeozlGpuPlaneTask;

// Each pass takes the tasks from the first one. Those of scan_columns come
// first, then what else scan_rows takes, then what only scan_planes does.
typedef struct {
  GeozlGpuPlaneTask *tasks;
  size_t count; // a multiple of 4, as scan_planes takes them
  size_t rowTasks;
  size_t rowsPerTask; // that scan_rows covers, a multiple of 4
  size_t columnTasks;
  size_t columnsPerTask; // that scan_columns covers, a multiple of 128
  int borrowed; // tasks belong to the allocator the plan was built with
} GeozlGpuPlanePlan;

// A checked planar shape returns zero when it should decode on the host.
// Very short planes could need more task bytes than decoded data, and very tall
// ones would keep the GPU busy for long. gridLimited, set outside Metal, also
// rejects planes that are too wide for a grid.
int geozl_gpu_plane_shape_fits(const GeozlGpuFrameShape *frame,
                               int gridLimited);

// Allocates tasks through alloc, or calloc if alloc is NULL. Returns 1 for
// invalid geometry and 2 for allocation failure.
int geozl_gpu_plane_plan_build(GeozlGpuPlanePlan *plan,
                               const GeozlGpuFrameShape *frames,
                               size_t frameCount,
                               const GeozlGpuHostAlloc *alloc);
void geozl_gpu_plane_plan_free(GeozlGpuPlanePlan *plan);

#endif // GEOZL_GPU_PLANAR_SCAN_H
