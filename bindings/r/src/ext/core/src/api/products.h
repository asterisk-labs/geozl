// Recipes that code the bands of one satellite product with the wavelet codec.

#ifndef GEOZL_PRODUCTS_H
#define GEOZL_PRODUCTS_H

#include "openzl/zl_compressor.h"

#include <stddef.h>
#include <stdint.h>

typedef struct geozl_product_s geozl_product;

// Returns NULL for a name that is not a product.
const geozl_product *geozl_product_find(const char *name);

// Nonzero, with a message in err, for a raster that is not of this product.
int geozl_product_refused(const geozl_product *product, uint32_t width,
                          uint32_t planes, int dtype, char *err,
                          size_t errSize);

// rmse is the V of "WAVELET:RMSE=V", in units of the samples.
ZL_GraphID geozl_product_graph(ZL_Compressor *c, const geozl_product *product,
                               uint32_t width, double rmse);

#endif // GEOZL_PRODUCTS_H
