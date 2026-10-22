#include "products.h"

#include "codecs/wavelet/layout.h" // WAVELET_MAX_EXTENT
#include "common/recipe_parse.h"   // geozl_recipe_fail
#include "geozl/dtype.h"
#include "geozl/geozl.h"

#include "openzl/codecs/zl_store.h" // ZL_GRAPH_STORE

#include <string.h>

#define PRODUCT_GROUPS 4

struct geozl_product_s {
  const char *name;
  uint32_t planes;
  wavelet_group groups[PRODUCT_GROUPS]; // up to the first one without planes
};

// The bands of each product, in the groups that the wavelet codec takes. There
// is a plane for each band, counted from 0 in the order of the band numbers,
// with B8A after B08. Bit k of predictedBy is set when group k of the product
// predicts this one.
//
// Here rmse is a share of the error that the caller asks for. It is 1 for the
// bands of reflectance, except B10 of Sentinel-2 and B9 of Landsat, which do
// not see the ground and take a fifth. The thermal bands of Landsat take the
// share that leaves about 0.2 kelvin where reflectance has an error of 0.002.
static const geozl_product kProducts[] = {
    {"ec-l1c",
     13,
     {
         {4, {1, 2, 3, 7}, 0, 1.0},         // B02 B03 B04 B08
         {6, {4, 5, 6, 8, 11, 12}, 1, 1.0}, // B05 B06 B07 B8A B11 B12,
                                            // predicted by group 0
         {2, {0, 9}, 3, 1.0}, // B01 B09, predicted by groups 0 and 1
         {1, {10}, 0, 0.2},   // B10
     }},
    {"ec-l2a", // has no B10
     12,
     {
         {4, {1, 2, 3, 7}, 0, 1.0},         // B02 B03 B04 B08
         {6, {4, 5, 6, 8, 10, 11}, 1, 1.0}, // B05 B06 B07 B8A B11 B12,
                                            // predicted by group 0
         {2, {0, 9}, 3, 1.0}, // B01 B09, predicted by groups 0 and 1
     }},
    {"ec-landsat-l1",
     11,
     {
         {1, {7}, 0, 1.0},                   // B8
         {7, {0, 1, 2, 3, 4, 5, 6}, 1, 1.0}, // B1 to B7, predicted by group 0
         {1, {8}, 0, 0.2},                   // B9
         {2, {9, 10}, 0, 0.78},              // B10 B11
     }},
    {"ec-landsat-l2",
     8,
     {
         {7, {0, 1, 2, 3, 4, 5, 6}, 0, 1.0}, // SR_B1 to SR_B7
         {1, {7}, 0, 0.806},                 // ST_B10
     }},
};

const geozl_product *geozl_product_find(const char *name) {
  for (size_t i = 0; i < sizeof(kProducts) / sizeof(*kProducts); ++i)
    if (strcmp(kProducts[i].name, name) == 0)
      return &kProducts[i];
  return NULL;
}

int geozl_product_refused(const geozl_product *product, uint32_t width,
                          uint32_t planes, int dtype, char *err,
                          size_t errSize) {
  if (dtype != GEOZL_DT_U16)
    return geozl_recipe_fail(err, errSize, "method \"%s\" takes uint16 samples",
                             product->name);
  if (planes != product->planes)
    return geozl_recipe_fail(err, errSize,
                             "method \"%s\" takes %u planes, one for each "
                             "band, and this raster has %u",
                             product->name, (unsigned)product->planes,
                             (unsigned)planes);
  if (width == 0 || width > WAVELET_MAX_EXTENT)
    return geozl_recipe_fail(err, errSize,
                             "method \"%s\" takes rows of 1 to %d samples, not "
                             "%u",
                             product->name, WAVELET_MAX_EXTENT,
                             (unsigned)width);
  return 0;
}

ZL_GraphID geozl_product_graph(ZL_Compressor *c, const geozl_product *product,
                               uint32_t width, double rmse) {
  wavelet_group groups[PRODUCT_GROUPS];
  size_t count = 0;
  for (; count < PRODUCT_GROUPS && product->groups[count].numPlanes != 0;
       ++count) {
    groups[count] = product->groups[count];
    groups[count].rmse *= rmse;
  }
  const ZL_NodeID node =
      geozl_node_wavelet(c, width, product->planes, groups, count);
  if (!ZL_NodeID_isValid(node))
    return ZL_GRAPH_ILLEGAL;
  return ZL_Compressor_registerStaticGraph_fromNode1o(c, node, ZL_GRAPH_STORE);
}
