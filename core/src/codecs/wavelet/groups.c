#include "groups.h"

#include "codecs/wavelet/layout.h"

#include "common/fail.h"

// Marks the planes of a group in seen, which has those of the groups before it
static int planes_refused(const wavelet_group *g, int group, uint8_t *seen,
                          size_t planes, char *err, size_t errSize) {
  if (g->numPlanes < 1 || g->numPlanes > WAVELET_MAX_GROUP_PLANES)
    return geozl_fail(err, errSize,
                      "group %d has %d planes, a group takes 1 to %d", group,
                      g->numPlanes, WAVELET_MAX_GROUP_PLANES);
  for (int k = 0; k < g->numPlanes; ++k) {
    const int plane = g->planes[k];
    if ((size_t)plane >= planes)
      return geozl_fail(err, errSize,
                        "group %d names plane %d and there are %zu", group,
                        plane, planes);
    if (seen[plane]++)
      return geozl_fail(err, errSize, "plane %d is in a group twice", plane);
  }
  return 0;
}

static int prediction_refused(const wavelet_group *groups, int group, char *err,
                              size_t errSize) {
  const unsigned predictedBy = groups[group].predictedBy;
  int refs = 0;
  if (predictedBy >> group)
    return geozl_fail(err, errSize,
                      "group %d is predicted by one that does not come before",
                      group);
  for (int k = 0; k < group; ++k)
    refs += predictedBy >> k & 1 ? groups[k].numPlanes : 0;
  if (refs > WV_MAX_REFS)
    return geozl_fail(err, errSize,
                      "group %d is predicted by %d planes, more than %d", group,
                      refs, WV_MAX_REFS);
  return 0;
}

int wavelet_groups_refused(const wavelet_group *groups, size_t numGroups,
                           size_t planes, char *err, size_t errSize) {
  uint8_t seen[UINT8_MAX + 1] = {0};
  if (planes < 1 || planes > WAVELET_MAX_PLANES)
    return geozl_fail(err, errSize, "%zu planes, the codec takes 1 to %d",
                      planes, WAVELET_MAX_PLANES);
  if (groups == NULL || numGroups < 1 || numGroups > WAVELET_MAX_GROUPS)
    return geozl_fail(err, errSize, "%zu groups, the codec takes 1 to %d",
                      numGroups, WAVELET_MAX_GROUPS);
  for (int i = 0; i < (int)numGroups; ++i) {
    if (planes_refused(&groups[i], i, seen, planes, err, errSize))
      return 1;
    if (!(groups[i].rmse > 0 && groups[i].rmse <= UINT16_MAX))
      return geozl_fail(err, errSize,
                        "group %d has an rmse of %g, it must be over 0 "
                        "and at most %d",
                        i, groups[i].rmse, UINT16_MAX);
    if (prediction_refused(groups, i, err, errSize))
      return 1;
  }
  for (size_t k = 0; k < planes; ++k)
    if (!seen[k])
      return geozl_fail(err, errSize, "plane %zu is in no group", k);
  return 0;
}
