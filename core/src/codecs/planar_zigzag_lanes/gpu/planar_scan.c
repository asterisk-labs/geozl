#include "planar_scan.h"

#include <limits.h>
#include <stdlib.h>

_Static_assert(sizeof(GeozlGpuPlaneTask) == 16,
               "GeozlGpuPlaneTask must match Slang");

void geozl_gpu_plane_plan_free(GeozlGpuPlanePlan *plan) {
  if (plan == NULL)
    return;
  if (!plan->borrowed)
    free(plan->tasks);
  *plan = (GeozlGpuPlanePlan){0};
}

int geozl_gpu_plane_shape_fits(const GeozlGpuFrameShape *frame,
                               int gridLimited) {
  const size_t planeElts = frame->nbElts / frame->planes;
  if (frame->planes > 1 && planeElts < GEOZL_GPU_SCAN_SEGMENT)
    return 0;
  return !gridLimited || frame->width <= GEOZL_GPU_SCAN_SEGMENT ||
         (frame->width <= GEOZL_GPU_SCAN_MAX_WIDTH &&
          planeElts / frame->width <= GEOZL_GPU_SCAN_MAX_ROWS);
}

static size_t plane_rows(const GeozlGpuFrameShape *frame) {
  return frame->nbElts / frame->planes / frame->width;
}

static int shape_ok(const GeozlGpuFrameShape *frame) {
  return frame->nbElts != 0 && frame->planes != 0 && frame->width != 0 &&
         frame->nbElts % frame->planes == 0 &&
         frame->nbElts / frame->planes % frame->width == 0 &&
         frame->outOff <= UINT32_MAX &&
         frame->nbElts <= UINT32_MAX - frame->outOff;
}

static GeozlGpuPlaneTask plane_task(const GeozlGpuFrameShape *frame,
                                    uint32_t k) {
  const size_t planeElts = frame->nbElts / frame->planes;
  return (GeozlGpuPlaneTask){(uint32_t)(frame->outOff + k * planeElts),
                             (uint32_t)frame->width,
                             (uint32_t)plane_rows(frame), 0};
}

int geozl_gpu_plane_plan_build(GeozlGpuPlanePlan *plan,
                               const GeozlGpuFrameShape *frames,
                               size_t frameCount,
                               const GeozlGpuHostAlloc *alloc) {
  if (plan == NULL)
    return 1;
  *plan = (GeozlGpuPlanePlan){0};
  if (frames == NULL || frameCount == 0)
    return 1;

  size_t count = 0, wide = 0, wideRows = 0, tall = 0, tallWidth = 0;
  for (size_t i = 0; i < frameCount; ++i) {
    const GeozlGpuFrameShape *frame = &frames[i];
    if (!shape_ok(frame) || frame->planes > SIZE_MAX / 3 - 3 - count)
      return 1;
    count += frame->planes;
    if (frame->width <= GEOZL_GPU_SCAN_SEGMENT)
      continue;
    const size_t rows = plane_rows(frame);
    wide += frame->planes;
    wideRows += frame->planes * rows;
    if (rows == 1) // nothing to add down its columns
      continue;
    tall += frame->planes;
    tallWidth += frame->planes * frame->width;
  }

  // A pass starts the same number of groups for every task, and a small plane
  // leaves most of them idle. So a task of scan_rows covers the mean height and
  // one of scan_columns the mean width. A larger plane gets extra tasks, in all
  // at most as many as the pass has planes.
  if (wide != 0)
    plan->rowsPerTask = ((wideRows + wide - 1) / wide + 3) / 4 * 4;
  if (tall != 0)
    plan->columnsPerTask = ((tallWidth + tall - 1) / tall + 127) / 128 * 128;
  for (size_t i = 0; i < frameCount; ++i)
    if (frames[i].width > GEOZL_GPU_SCAN_SEGMENT && plane_rows(&frames[i]) > 1)
      plan->columnTasks +=
          frames[i].planes * ((frames[i].width - 1) / plan->columnsPerTask + 1);
  plan->tasks = geozl_gpu_host_calloc(alloc, (count + 2 * wide + 3) / 4 * 4,
                                      sizeof(*plan->tasks));
  if (plan->tasks == NULL) {
    *plan = (GeozlGpuPlanePlan){0};
    return 2;
  }
  plan->borrowed = alloc != NULL;

  size_t first = 0, other = tall, next = plan->columnTasks;
  for (size_t i = 0; i < frameCount; ++i) {
    if (frames[i].width <= GEOZL_GPU_SCAN_SEGMENT)
      continue;
    for (uint32_t k = 0; k < frames[i].planes; ++k) {
      GeozlGpuPlaneTask plane = plane_task(&frames[i], k);
      plan->tasks[plane.rows == 1 ? next++ : first++] = plane;
      for (size_t y = plan->rowsPerTask; y < plane.rows; y += plan->rowsPerTask)
        plan->tasks[next++] =
            (GeozlGpuPlaneTask){plane.outBase + (uint32_t)y * plane.width,
                                plane.width, plane.rows - (uint32_t)y, 0};
      if (plane.rows == 1)
        continue;
      for (size_t x = plan->columnsPerTask; x < plane.width;
           x += plan->columnsPerTask) {
        plane.firstColumn = (uint32_t)x;
        plan->tasks[other++] = plane;
      }
    }
  }
  plan->rowTasks = next;
  for (size_t i = 0; i < frameCount; ++i) {
    if (frames[i].width > GEOZL_GPU_SCAN_SEGMENT)
      continue;
    for (uint32_t k = 0; k < frames[i].planes; ++k)
      plan->tasks[next++] = plane_task(&frames[i], k);
  }
  plan->count = (next + 3) / 4 * 4;
  return 0;
}
