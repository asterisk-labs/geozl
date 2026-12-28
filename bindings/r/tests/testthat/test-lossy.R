x <- smooth_raster(64, 48, 200, 3000) +
  matrix(sin(seq_len(64 * 48)) * 3, 64, 48)

test_that("an absolute bound holds on every sample", {
  read <- function(...)
    geozl_decompress(geozl_compress(x, geozl_chain(...), "float32"), "float32")
  back <- read(QuantLinear(0.5), Planar(), openzl$Zigzag(),
               openzl$TransposeSplit(), openzl$Entropy())
  ref <- read(openzl$Zstd())
  expect_lte(max(abs(back - ref)), 0.5)
})

test_that("a relative bound holds on every sample", {
  chain <- geozl_chain(QuantLog("1%"), Planar(), openzl$Zigzag(),
                       openzl$TransposeSplit(), openzl$Entropy())
  back <- geozl_decompress(geozl_compress(x, chain), "float64", dim = dim(x))
  expect_true(all(abs(back - x) <= 0.01 * abs(x)))
})

test_that("a quantizer refuses an infinity that Nodata does not mark", {
  x[7] <- Inf
  expect_error(geozl_compress(x, geozl_chain(QuantLinear(0.5), openzl$Zstd())),
               "infinity")
  frame <- geozl_compress(x, geozl_chain(Nodata(Inf), QuantLinear(0.5), Pfor()))
  back <- geozl_decompress(frame, "float64", dim = dim(x))
  expect_identical(back[7], Inf)
  expect_lte(max(abs(back - x)[-7]), 0.5)
})
