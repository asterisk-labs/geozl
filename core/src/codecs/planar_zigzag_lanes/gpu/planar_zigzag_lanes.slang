// GPU decoder for the planar_zigzag_lanes codec. It joins the lanes, undoes
// zigzag while it stores the samples, and then scans every plane.

#define JOIN_UNZIGZAG
#include "../../lanes/gpu/lanes.slang"
#include "planar_scan.slang"
