#include "codecs/planar_zigzag_lanes/gpu/planar_scan.h"

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

static int check_valid_plan(void) {
  const GeozlGpuFrameShape frames[] = {
      {0, 24, 4, 2},
      {24, 12, 3, 1},
  };
  GeozlGpuPlanePlan plan;
  if (geozl_gpu_plane_plan_build(&plan, frames, 2, NULL) != 0)
    return 1;
  const int failed = plan.count != 4 || plan.rowTasks != 0 ||
                     plan.columnTasks != 0 || plan.tasks[0].outBase != 0 ||
                     plan.tasks[0].width != 4 || plan.tasks[0].rows != 3 ||
                     plan.tasks[1].outBase != 12 ||
                     plan.tasks[2].outBase != 24 || plan.tasks[2].width != 3 ||
                     plan.tasks[2].rows != 4 || plan.tasks[3].rows != 0;
  if (failed)
    fprintf(stderr,
            "valid plane plan has unexpected tasks: count=%zu rows=%zu "
            "columns=%zu bases=%u,%u,%u pad=%u\n",
            plan.count, plan.rowTasks, plan.columnTasks, plan.tasks[0].outBase,
            plan.tasks[1].outBase, plan.tasks[2].outBase, plan.tasks[3].rows);
  geozl_gpu_plane_plan_free(&plan);
  return failed;
}

// What the kernels of planar_scan.slang do with the first sample of a row and
// of a column, one bit for each pass.
enum { WHOLE = 1, ROW = 2, COLUMN = 4 };

static int mark(uint8_t *seen, size_t at, uint8_t pass) {
  const int twice = seen[at] & pass;
  seen[at] |= pass;
  return twice != 0;
}

static int marks_twice(const GeozlGpuPlanePlan *plan, uint8_t *seen) {
  int twice = 0;
  for (size_t i = 0; i < plan->count; ++i) {
    const GeozlGpuPlaneTask *task = &plan->tasks[i];
    if (task->width <= GEOZL_GPU_SCAN_SEGMENT && task->rows != 0)
      twice |= mark(seen, task->outBase, WHOLE);
    if (i < plan->rowTasks && task->firstColumn == 0)
      for (size_t y = 0; y < plan->rowsPerTask && y < task->rows; ++y)
        twice |= mark(seen, task->outBase + y * task->width, ROW);
    if (i < plan->columnTasks)
      for (size_t x = task->firstColumn;
           x < task->firstColumn + plan->columnsPerTask && x < task->width; ++x)
        twice |= mark(seen, task->outBase + (task->rows - 1) * task->width + x,
                      COLUMN);
  }
  return twice;
}

// Returns the groups of scan_rows and scan_columns, or 0 when a pass misses a
// part of a plane.
static size_t covered(const GeozlGpuFrameShape *frames, size_t count) {
  const size_t end = frames[count - 1].outOff + frames[count - 1].nbElts;
  uint8_t *seen = calloc(end, 1);
  GeozlGpuPlanePlan plan = {0};
  int failed = seen == NULL ||
               geozl_gpu_plane_plan_build(&plan, frames, count, NULL) != 0 ||
               plan.rowsPerTask % 4 != 0 || plan.columnsPerTask % 128 != 0 ||
               marks_twice(&plan, seen);
  for (size_t i = 0; i < count && !failed; ++i) {
    const GeozlGpuFrameShape *frame = &frames[i];
    const size_t rows = frame->nbElts / frame->planes / frame->width;
    for (size_t at = 0; at < frame->nbElts && !failed; ++at) {
      const size_t y = at / frame->width % rows, x = at % frame->width;
      const int wide = frame->width > GEOZL_GPU_SCAN_SEGMENT;
      const int want = (!wide && y == 0 && x == 0 ? WHOLE : 0) |
                       (wide && x == 0 ? ROW : 0) |
                       (wide && rows > 1 && y == rows - 1 ? COLUMN : 0);
      failed = seen[frame->outOff + at] != want;
    }
  }
  const size_t groups = plan.rowTasks * plan.rowsPerTask / 4 +
                        plan.columnTasks * plan.columnsPerTask / 128;
  free(seen);
  geozl_gpu_plane_plan_free(&plan);
  return failed ? 0 : groups;
}

static int check_mixed_shapes(void) {
  // A tall or a wide plane among small ones used to give all of them its size.
  const GeozlGpuFrameShape mixed[] = {
      {0, 3 * 64 * 40, 64, 3},     {7680, 1000 * 257, 257, 1},
      {264680, 99 * 257, 257, 99}, {290123, 2 * 3 * 1000, 1000, 2},
      {296123, 5000, 5000, 1},     {301123, 2 * 40001, 40001, 1},
  };
  const size_t groups = covered(mixed, sizeof(mixed) / sizeof(mixed[0]));
  if (groups == 0 || groups > 1500) {
    fprintf(stderr, "a mixed batch takes %zu groups\n", groups);
    return 1;
  }
  const GeozlGpuFrameShape equal[] = {{0, 2 * 30 * 300, 300, 2},
                                      {18000, 30 * 300, 300, 1}};
  if (covered(equal, 2) != 3 * 8 + 3 * 3) {
    fprintf(stderr, "planes of one shape take more groups than they need\n");
    return 1;
  }
  return 0;
}

static int check_invalid_geometry(void) {
  const GeozlGpuFrameShape invalid[] = {
      {0, 0, 4, 1},
      {0, 16, 0, 1},
      {0, 16, 4, 0},
      {0, 17, 4, 1},
      {(size_t)UINT32_MAX + 1, 16, 4, 1},
      {UINT32_MAX - 15, 16, 4, 1},
  };
  for (size_t i = 0; i < sizeof(invalid) / sizeof(invalid[0]); ++i) {
    GeozlGpuPlanePlan plan;
    if (geozl_gpu_plane_plan_build(&plan, &invalid[i], 1, NULL) != 1) {
      fprintf(stderr, "invalid geometry %zu was not reported\n", i);
      geozl_gpu_plane_plan_free(&plan);
      return 1;
    }
  }
  return 0;
}

static void *no_memory(void *context, size_t bytes) {
  (void)context;
  (void)bytes;
  return NULL;
}

static int check_allocation_failure(void) {
  const GeozlGpuFrameShape frame = {0, 16, 4, 1};
  const GeozlGpuHostAlloc alloc = {no_memory, NULL};
  GeozlGpuPlanePlan plan;
  if (geozl_gpu_plane_plan_build(&plan, &frame, 1, &alloc) != 2 ||
      plan.tasks != NULL) {
    fprintf(stderr, "a failed allocation was not reported\n");
    return 1;
  }
  return 0;
}

// 262140 rows and 8388480 columns are the largest that need 65535 groups. The
// limit of rows is for narrow planes too, where one wave takes every row.
static int check_shape_limits(void) {
  const struct {
    GeozlGpuFrameShape frame;
    int fits;
  } cases[] = {
      {{0, 7, 7, 1}, 1},
      {{0, (size_t)1 << 20, 1, (uint32_t)1 << 20}, 0},
      {{0, 2 * 255, 255, 2}, 0},
      {{0, 2 * 256, 256, 2}, 1},
      {{0, 2 * 256, 1, 2}, 1},
      {{0, 262140, 1, 1}, 1},
      {{0, 262141, 1, 1}, 0},
      {{0, (size_t)256 * 262140, 256, 1}, 1},
      {{0, (size_t)256 * 1048576, 256, 1}, 0},
      {{0, (size_t)2 * 256 * 262141, 256, 2}, 0},
      {{0, (size_t)257 * 262140, 257, 1}, 1},
      {{0, (size_t)257 * 262141, 257, 1}, 0},
      {{0, 8388480, 8388480, 1}, 1},
      {{0, 8388481, 8388481, 1}, 0},
  };
  for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
    if (geozl_gpu_plane_shape_fits(&cases[i].frame, 1) != cases[i].fits) {
      fprintf(stderr, "shape %zu took the wrong route\n", i);
      return 1;
    }
  }
  // Metal has no such grid, so a wide plane stays on the device there.
  const GeozlGpuFrameShape wide = {0, 8388481, 8388481, 1};
  const GeozlGpuFrameShape tall = {0, (size_t)257 * 262141, 257, 1};
  const GeozlGpuFrameShape narrow = {0, 262141, 1, 1};
  const GeozlGpuFrameShape shortPlanes = {0, 2 * 255, 255, 2};
  if (!geozl_gpu_plane_shape_fits(&wide, 0) ||
      geozl_gpu_plane_shape_fits(&tall, 0) ||
      geozl_gpu_plane_shape_fits(&narrow, 0) ||
      geozl_gpu_plane_shape_fits(&shortPlanes, 0)) {
    fprintf(stderr, "a backend with no grid limit took the wrong route\n");
    return 1;
  }
  return 0;
}

int main(void) {
  if (check_valid_plan() || check_mixed_shapes() || check_invalid_geometry() ||
      check_allocation_failure() || check_shape_limits()) {
    fprintf(stderr, "test_planar_scan: failed\n");
    return 1;
  }
  puts("test_planar_scan: ok");
  return 0;
}
