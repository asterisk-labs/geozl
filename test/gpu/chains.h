// The chains whose frames a GPU decodes, for the tests and the benchmarks.

#ifndef GEOZL_TEST_GPU_CHAINS_H
#define GEOZL_TEST_GPU_CHAINS_H

#include "geozl/chain.h"

typedef struct {
  const char *name; // of the codec that the GPU finds in the frame
  size_t length;
  geozl_codec codecs[3];
} Chain;

static const Chain pforChain = {"pfor", 1, {{.kind = GEOZL_CODEC_PFOR}}};
static const Chain lanesChain = {"lanes", 1, {{.kind = GEOZL_CODEC_LANES}}};
static const Chain planarPforChain = {"planar_zigzag_pfor",
                                      3,
                                      {{.kind = GEOZL_CODEC_PLANAR, .axis = -2},
                                       {.kind = GEOZL_OPENZL_ZIGZAG},
                                       {.kind = GEOZL_CODEC_PFOR}}};
static const Chain planarLanesChain = {
    "planar_zigzag_lanes",
    3,
    {{.kind = GEOZL_CODEC_PLANAR, .axis = -2},
     {.kind = GEOZL_OPENZL_ZIGZAG},
     {.kind = GEOZL_CODEC_LANES}}};

#endif // GEOZL_TEST_GPU_CHAINS_H
