#ifndef GEOZL_API_PRODUCTS_H
#define GEOZL_API_PRODUCTS_H

#include "chain.h"

#include "openzl/zl_compressor.h"

// Build the graph of an EC codec, which codes the bands of one satellite
// product with the wavelet codec. Returns ZL_GRAPH_ILLEGAL, with a message in
// err, for a tile that is not of the product.
ZL_GraphID geozl_product_graph(ZL_Compressor *c, const geozl_codec *codec,
                               const geozl_tile *tile, char *err,
                               size_t errSize);

#endif // GEOZL_API_PRODUCTS_H
