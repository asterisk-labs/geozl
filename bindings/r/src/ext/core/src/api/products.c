#include "products.h"

#include "codecs/wavelet/layout.h" // WAVELET_MAX_EXTENT
#include "common/fail.h"           // geozl_fail
#include "geozl/dtype.h"
#include "geozl/geozl.h"

#include "openzl/codecs/zl_store.h" // ZL_GRAPH_STORE

#define PRODUCT_GROUPS 4

typedef struct {
  int kind;
  uint32_t planes;
  wavelet_group groups[PRODUCT_GROUPS]; // up to the first one without planes
} product;

// The bands of each product, in the groups that the wavelet codec takes. There
// is a plane for each band, counted from 0 in the order of the band numbers,
// with B8A after B08. Bit k of predictedBy is set when group k of the product
// predicts this one.
//
// Here rmse is a share of the error that the caller asks for. It is 1 for the
// bands of reflectance, except B10 of Sentinel-2 and B9 of Landsat, which do
// not see the ground and take a fifth. The thermal bands of Landsat take the
// share that leaves about 0.2 kelvin where reflectance has an error of 0.002.
static const product kProducts[] = {
    {GEOZL_CODEC_EC_L1C,
     13,
     {
         {4, {1, 2, 3, 7}, 0, 1.0},         // B02 B03 B04 B08
         {6, {4, 5, 6, 8, 11, 12}, 1, 1.0}, // B05 B06 B07 B8A B11 B12,
                                            // predicted by group 0
         {2, {0, 9}, 3, 1.0}, // B01 B09, predicted by groups 0 and 1
         {1, {10}, 0, 0.2},   // B10
     }},
    {GEOZL_CODEC_EC_L2A, // has no B10
     12,
     {
         {4, {1, 2, 3, 7}, 0, 1.0},         // B02 B03 B04 B08
         {6, {4, 5, 6, 8, 10, 11}, 1, 1.0}, // B05 B06 B07 B8A B11 B12,
                                            // predicted by group 0
         {2, {0, 9}, 3, 1.0}, // B01 B09, predicted by groups 0 and 1
     }},
    {GEOZL_CODEC_EC_LANDSAT_L1,
     11,
     {
         {1, {7}, 0, 1.0},                   // B8
         {7, {0, 1, 2, 3, 4, 5, 6}, 1, 1.0}, // B1 to B7, predicted by group 0
         {1, {8}, 0, 0.2},                   // B9
         {2, {9, 10}, 0, 0.78},              // B10 B11
     }},
    {GEOZL_CODEC_EC_LANDSAT_L2,
     8,
     {
         {7, {0, 1, 2, 3, 4, 5, 6}, 0, 1.0}, // SR_B1 to SR_B7
         {1, {7}, 0, 0.806},                 // ST_B10
     }},
};

static int refused(const product *p, const geozl_tile *tile, char *err,
                   size_t errSize) {
  const char *name = geozl_codec_name(p->kind);
  if (tile->dtype != GEOZL_DT_U16)
    return geozl_fail(err, errSize, "%s takes uint16 samples", name);
  size_t planes = 1;
  for (size_t i = 0; i + 2 < tile->ndim; ++i)
    planes *= tile->shape[i];
  if (planes != p->planes)
    return geozl_fail(err, errSize,
                      "%s takes a tile with the %u bands of its product, and "
                      "this one has %zu",
                      name, (unsigned)p->planes, planes);
  for (size_t i = tile->ndim - 2; i < tile->ndim; ++i)
    if (tile->shape[i] == 0 || tile->shape[i] > WAVELET_MAX_EXTENT)
      return geozl_fail(err, errSize,
                        "%s takes 1 to %d rows and columns, not %zu", name,
                        WAVELET_MAX_EXTENT, tile->shape[i]);
  return 0;
}

ZL_GraphID geozl_product_graph(ZL_Compressor *c, const geozl_codec *codec,
                               const geozl_tile *tile, char *err,
                               size_t errSize) {
  const product *p = kProducts;
  while (p->kind != codec->kind)
    ++p;
  if (refused(p, tile, err, errSize))
    return ZL_GRAPH_ILLEGAL;

  wavelet_group groups[PRODUCT_GROUPS];
  size_t count = 0;
  for (; count < PRODUCT_GROUPS && p->groups[count].numPlanes != 0; ++count) {
    groups[count] = p->groups[count];
    groups[count].rmse *= codec->error;
  }
  const uint32_t width = (uint32_t)tile->shape[tile->ndim - 1];
  const ZL_NodeID node = geozl_node_wavelet(c, width, p->planes, groups, count,
                                            GEOZL_DT_U16, 0);
  if (!ZL_NodeID_isValid(node))
    return ZL_GRAPH_ILLEGAL;
  return ZL_Compressor_registerStaticGraph_fromNode1o(c, node, ZL_GRAPH_STORE);
}
