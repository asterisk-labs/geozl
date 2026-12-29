// The rules of a list of groups, without the encoder.

#ifndef GEOZL_WAVELET_GROUPS_H
#define GEOZL_WAVELET_GROUPS_H

#include "geozl/wavelet_params.h"

#include <stddef.h>

// Every plane goes in one group, and the groups before one may predict it with
// 16 planes at most. Returns nonzero when these groups break a rule, with a
// line about it in err, which may be NULL.
int wavelet_groups_refused(const wavelet_group *groups, size_t numGroups,
                           size_t planes, char *err, size_t errSize);

#endif // GEOZL_WAVELET_GROUPS_H
