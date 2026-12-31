test_that("NA in an integer raster round trips through a sentinel", {
  x <- round(smooth_raster(40, 30, -2000, 2000))
  x[c(5, 77, 1200)] <- NA
  chain <- geozl_chain(Nodata(-9999), Planar(), openzl$Zigzag(), Pfor())
  frame <- geozl_compress(x, chain, "INT2S")
  back <- geozl_decompress(frame, "INT2S", dim = dim(x), nodata = -9999)
  expect_identical(back, x)
  raw_values <- geozl_decompress(frame, "int16", dim = dim(x))
  expect_identical(raw_values[c(5, 77, 1200)], rep(-9999, 3))
})

test_that("a float raster keeps its NA and NaN", {
  x <- smooth_raster(40, 30, 0, 1)
  x[c(2, 300)] <- NaN
  x[400] <- NA
  chain <- geozl_chain(Planar(), openzl$Zigzag(), openzl$TransposeSplit(),
                       openzl$Entropy())
  back <- geozl_decompress(geozl_compress(x, chain), "float64", dim = dim(x))
  # Lossless float64 keeps NA and NaN apart, payloads and all.
  expect_identical(back, x)
  expect_true(is.na(back[400]) && !is.nan(back[400]))
  expect_true(all(is.nan(back[c(2, 300)])))

  # A quantizer cannot carry a NaN, so a lossy frame masks every hole and
  # writes them back with the first payload. A chain does so on every tile, also
  # after a clean one.
  lossy <- geozl_chain(QuantLinear(0.01), Planar(), openzl$Zigzag(),
                       openzl$TransposeSplit(), openzl$Entropy())
  for (tile in list(replace(x, is.na(x), 0), x)) {
    back <- geozl_decompress(geozl_compress(tile, lossy, "float32"), "float32",
                             dim = dim(x))
    expect_identical(which(is.na(back)), which(is.na(tile)))
    expect_lte(max(abs(back - tile), na.rm = TRUE), 0.01 + 1e-6)
  }
})

test_that("float32 and float16 store NA and NaN as one NaN", {
  x <- matrix(c(NA, NaN, 1:14), 4, 4)
  for (dtype in c("float32", "float16")) {
    frame <- geozl_compress(x, geozl_chain(openzl$Zstd()), dtype)
    back <- geozl_decompress(frame, dtype, dim = dim(x))
    expect_true(all(is.nan(back[1:2])))
  }
})

test_that("a sentinel takes NaN as well as NA", {
  x <- matrix(c(NA, NaN, 1:14), 4, 4)
  frame <- geozl_compress(x, geozl_chain(Nodata(-9999), openzl$Zstd()),
                          "float32")
  raw_values <- geozl_decompress(frame, "float32", dim = dim(x))
  expect_identical(raw_values[1:2], rep(-9999, 2))
})

test_that("a float sentinel maps NA both ways", {
  x <- smooth_raster(20, 20, 0, 100)
  x[c(3, 50)] <- NA
  frame <- geozl_compress(x, geozl_chain(Nodata(-1), openzl$Zstd()), "FLT4S")
  back <- geozl_decompress(frame, "FLT4S", dim = dim(x), nodata = -1)
  expect_identical(which(is.na(back)), c(3L, 50L))
})

test_that("float sentinels are matched at their storage type", {
  x <- matrix(c(NA, seq(0.2, 1.6, length.out = 15)), 4, 4)
  frame <- geozl_compress(x, geozl_chain(Nodata(0.1), openzl$Zstd()), "float32")
  back <- geozl_decompress(frame, "float32", dim = dim(x), nodata = 0.1)
  expect_true(is.na(back[1]))
  expect_false(anyNA(back[-1]))
})

test_that("the lowest float32 is a sentinel in the digits NumPy prints", {
  x <- matrix(c(NA, 1:15), 4, 4)
  store <- function(tile, nodata) geozl_compress(
    tile, geozl_chain(Nodata(nodata), QuantLinear(0.5), openzl$Zstd()),
    "float32")
  lowest <- -(2 - 2^-23) * 2^127
  frame <- store(x, lowest)
  expect_identical(store(x, -3.4028235e+38), frame)
  expect_identical(store(replace(x, 1, -3.4028235e+38), lowest), frame)
  back <- geozl_decompress(frame, "float32", dim = dim(x),
                           nodata = -3.4028235e+38)
  expect_identical(which(is.na(back)), 1L)

  # Half a step further rounds to infinity.
  past <- -(2 - 2^-24) * 2^127
  expect_error(store(replace(x, 1, 0), past), "does not fit float32")
  expect_error(store(replace(x, 1, past), 0), "float32 range")
})

test_that("negative zero sentinel does not hide positive zero", {
  x <- matrix(c(NA, 0, 1:14), 4, 4)
  frame <- geozl_compress(x, geozl_chain(Nodata(-0), openzl$Zstd()))
  back <- geozl_decompress(frame, "float64", dim = dim(x), nodata = -0)
  expect_true(is.na(back[1]))
  expect_false(is.na(back[2]))
  expect_identical(1 / back[2], Inf)
})

test_that("float16 has no sentinel", {
  expect_error(geozl_compress(matrix(1, 8, 8), geozl_chain(Nodata(-1), Pfor()),
                              "float16"),
               "a half float carries no sentinel, NaN still works on one",
               fixed = TRUE)
})

test_that("NaN nodata reads every NaN of a float dtype as NA", {
  x <- matrix(c(NaN, NA, -1.5, 0, 2.25, 1:11), 4, 4)
  for (dtype in c("float16", "float32", "float64")) {
    frame <- geozl_compress(x, geozl_chain(Nodata(), openzl$Zstd()), dtype)
    plain <- geozl_decompress(frame, dtype, dim = dim(x))
    for (nodata in list(NaN, NA)) {
      back <- geozl_decompress(frame, dtype, dim = dim(x), nodata = nodata)
      expect_identical(back[1:2], c(NA_real_, NA_real_), label = dtype)
      expect_false(any(is.nan(back)), label = dtype)
      expect_identical(back[-(1:2)], plain[-(1:2)], label = dtype)
    }
  }
})

test_that("a number given as integer64 is read as a number", {
  int64 <- function(hi, lo) integer64(le64(hi, lo))
  x <- matrix(as.double(c(NA, 1:15)), 4, 4)
  chain <- geozl_chain(Nodata(int64(0, 9999)), openzl$Zstd())
  expect_identical(chain, geozl_chain(Nodata(9999), openzl$Zstd()))
  frame <- geozl_compress(x, chain, "int16")
  dims <- integer64(c(le64(0, 4), le64(0, 4)))
  back <- geozl_decompress(frame, "int16", dim = dims,
                           nodata = int64(0, 9999),
                           max_output_size = int64(0, 32))
  expect_identical(back, x)
  expect_error(geozl_decompress(frame, max_output_size = int64(0, 31)), "31")
  # -9999, whose bytes are a NaN.
  expect_identical(Nodata(int64(2^32 - 1, 2^32 - 9999)), Nodata(-9999))
  expect_error(Nodata(int64(2^21, 1)), "more digits than a double")
})
