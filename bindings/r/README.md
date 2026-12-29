# geozl for R

GeoZL makes rasters smaller. A tile goes through a chain of codecs, one after
another. The first ones turn its samples into small numbers, and the last one
stores them in few bits. This package writes the same frames as GeoZL for Python
and Julia, and reads theirs.

```r
library(geozl)

tile <- outer(1:1024, 1:1024, function(x, y) 2000 + 5 * (x - 1) + 8 * (y - 1))

chain <- geozl_chain(Planar(), openzl$Zigzag(), Pfor())
frame <- geozl_compress(tile, chain, "uint16")
back <- geozl_decompress(frame, "uint16", dim = dim(tile))
identical(back, tile)
```

`Planar()` guesses each pixel from its neighbours and keeps the difference,
`openzl$Zigzag()` writes those signed differences as small unsigned numbers, and
`Pfor()` packs them in few bits. `Zigzag()` comes from OpenZL, the library GeoZL
is built on, so it has `openzl$` in front. `?geozl_chain` explains the codecs of
GeoZL and `?openzl` those of OpenZL.

If you do not know which ones suit your data, `geozl_profile()` tries the usual
chains on a tile and puts the one with the smallest frame first.

```r
rows <- geozl_profile(tile, dtype = "uint16")
rows
frame <- geozl_compress(tile, rows$chain[[1]], "uint16")
```

A chain holds no data, so one serves tiles of different shapes and types.

## Install

The package compiles GeoZL and OpenZL from source with their own CMake files,
so it needs a 64-bit platform, CMake 3.21 or newer, and C and C++ compilers.
webR is not supported because it uses wasm32.

```r
remotes::install_github("asterisk-labs/geozl", subdir = "bindings/r")
```

From a checkout, `R CMD INSTALL bindings/r` builds the repository's `core/`
and `extern/openzl/` in place. Anywhere else the package builds the copy it
carries in `src/ext/`. That copy is kept in git, as taco and cozip keep theirs;
`make r-vendor` refreshes it after a change to the core, and a release fails
when it is out of date.

## Rasters

R holds rasters as double or integer, so `dtype` says how to store the samples.
It takes the names of numpy (`"uint16"`), terra (`"INT2U"`) and GDAL
(`"UInt16"`), for 8 to 64 bit integers and 16 to 64 bit floats. Integer types
refuse values that are not whole or do not fit, and float types round to
nearest. `geozl_decompress()` returns double by default, `as = "integer"` for
integer types, or `as = "raw"` for the native bytes. int64 and uint64 read as
double warn when a value does not convert exactly.

The first dimension of a tile runs along a row. An array shaped `(columns, rows)` or
`(columns, rows, bands)`, as stars holds a raster, gives the same frame as Python
does for `(rows, columns)` or `(bands, rows, columns)`. terra puts the rows first,
so swap them.

```r
tile <- aperm(terra::as.array(r), c(2, 1, 3))
```

Codecs that compare neighbours take the `axis` to look along, which counts the
dimensions of the tile from 1. `Delta()` subtracts the pixel before it in the row,
which is `axis = 1`. `Planar()` and the others look at the row above, which is
`axis = 2`, and `Planar(axis = 3)` looks at the previous band.

`Nodata(-9999)` at the start of a chain stores `NA` and `NaN` as -9999, and
`geozl_decompress(..., nodata = -9999)` turns them back into `NA`. A float raster
does not need it, and stores its missing values as NaN. A lossless float64 frame
keeps `NA` and `NaN` apart, while float32 and float16 store both as one NaN, so
`NA` reads back as `NaN`. A lossy frame writes every hole back with the first
one's bits.

A quantizer at the start of a chain rounds the samples to make the frame smaller,
and the error has a bound. `QuantLinear(0.5)` keeps every sample within 0.5 of its
value, and `QuantLog("1%")` within 1% of it. `QuantSqrt(1, a = 4, b = 1)` follows
the noise of the sensor. `geozl_profile(tile, error = 0.5)` puts
`QuantLinear(0.5)` in front of every chain that it tries. `Wavelet` stores a
satellite image with all its bands and needs no other codec. `EcL2A(rmse = 20)` and
the other `Ec` functions have the groups of bands of Sentinel-2 and Landsat, and for
another satellite you write them, as in `Wavelet(list(Group(1:4, rmse = 20)))`.

torch for R has no uint16, uint32 or uint64 tensors. Read other types without a
copy with `torch_tensor_from_buffer(geozl_decompress(frame, as = "raw"), shape,
dtype)`. The bytes are in C order, so `shape` is `(bands, rows, columns)`.

A frame does not record its dtype or shape. Keep them beside it, as Rumi
does.

## Errors

A bad argument stops with a plain error, and so does a tile that the chain cannot
take, with ZL error code 21 or 30. Any other refusal, such as a corrupt frame,
signals a condition of class `geozl_error` whose `code` field holds the ZL error
code. Every error has a `NULL` call.

```r
tryCatch(geozl_decompress(as.raw(0:63)), geozl_error = function(e) e$code)
```

## Development

```sh
make r          # roxygen2, then the tests from the checkout
make r-check    # vendor, build and R CMD check the source package
```

The tests decode every golden frame when they find
`bindings/python/test/golden` or `GEOZL_GOLDEN_DIR`. When `GEOZL_PYTHON` names
a Python with geozl, which `make r` sets, they compare frames, profile rows,
errors and 64-bit reads with Python's.
