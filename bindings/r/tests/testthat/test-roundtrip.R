# Each dtype with values that fit it exactly, extremes included.
cases <- list(
  uint8 = function(x) round(x * 255),
  uint16 = function(x) round(x * 65535),
  uint32 = function(x) round(x * 4294967295),
  uint64 = function(x) round(x * 2^53),
  int8 = function(x) round(x * 255) - 128,
  int16 = function(x) round(x * 65535) - 32768,
  int32 = function(x) round(x * 4294967294) - 2147483647,
  int64 = function(x) round(x * 2^54) - 2^53,
  float16 = function(x) round(x * 4096) - 2048,
  float32 = function(x) (round(x * 2^20) - 2^19) / 1024,
  float64 = function(x) x * 1e300 - 5e299
)

base <- smooth_raster(40, 24, 0, 1)

for (name in names(cases)) {
  test_that(sprintf("%s round trips", name), {
    x <- cases[[name]](base)
    for (chain in list(geozl_chain(openzl$Zstd()),
                       geozl_chain(Planar(), openzl$Zigzag(), Pfor()),
                       geozl_chain(Med(), openzl$Zigzag(), Lanes()))) {
      back <- geozl_decompress(geozl_compress(x, chain, name), name,
                               dim = dim(x))
      expect_identical(back, x, label = format(chain))
    }
  })
}

test_that("integer input and output stay integer", {
  x <- matrix(as.integer(cases$uint16(base)), nrow(base))
  frame <- geozl_compress(x, geozl_chain(openzl$Zstd()), "INT2U")
  back <- geozl_decompress(frame, "UInt16", dim = dim(x), as = "integer")
  expect_identical(back, x)
})

test_that("raw input is native samples and raw output returns them", {
  x <- cases$int16(base)
  chain <- geozl_chain(Planar(), openzl$Zigzag(), Pfor())
  frame <- geozl_compress(x, chain, "int16")
  bytes <- geozl_decompress(frame)
  expect_type(bytes, "raw")
  expect_length(bytes, 2 * length(x))
  expect_identical(geozl_decompress(frame, "int16", as = "raw"), bytes)
  dim(bytes) <- c(2, dim(x))
  expect_identical(geozl_compress(bytes, chain, "int16"), frame)
  expect_error(geozl_compress(bytes, chain, "int32"), "first dimension")
  # An array of one dimension is a vector, so it has no bytes to set apart.
  row <- geozl_chain(Delta(), openzl$Zstd())
  expect_identical(geozl_compress(array(as.raw(1:8), 8), row, "int16"),
                   geozl_compress(as.raw(1:8), row, "int16"))
})

test_that("a frame with no samples decodes to empty raw and typed output", {
  for (x in list(matrix(integer(), 8, 0), matrix(integer(), 0, 8))) {
    chain <- geozl_chain(Planar(), openzl$Zigzag(), openzl$Zstd())
    frame <- geozl_compress(x, chain, "int16")
    expect_identical(geozl_decompress(frame, max_output_size = 0), raw())
    expect_identical(geozl_decompress(frame, verify = FALSE), raw())
    expect_identical(geozl_decompress(frame, "int16", dim = dim(x),
                                      as = "integer"), x)
    expect_gt(nrow(geozl_profile(x, dtype = "int16", reps = 1)), 0)
  }
})

test_that("terra and GDAL datatype names map to the same storage", {
  pairs <- list(c("INT1U", "Byte", "uint8"), c("INT2S", "Int16", "int16"),
                c("INT4U", "UInt32", "uint32"), c("INT8S", "Int64", "int64"),
                c("FLT4S", "Float32", "float32"), c("FLT8S", "Float64", "float64"))
  for (p in pairs) {
    expect_identical(geozl:::.dtype(p[[1]])$name, p[[3]])
    expect_identical(geozl:::.dtype(p[[2]])$name, p[[3]])
  }
  expect_identical(geozl:::.dtype("Float16")$name, "float16")
})

test_that("float16 rounds to nearest even and keeps exact values", {
  x <- c(0.5, -1.5, 65504, -65504, 2^-24, 2^-14, 0, 1/3, 2049)
  frame <- geozl_compress(x, geozl_chain(openzl$Zstd()), "float16")
  back <- geozl_decompress(frame, "float16")
  expect_identical(back, c(0.5, -1.5, 65504, -65504, 2^-24, 2^-14, 0,
                           0.333251953125, 2048))
})

test_that("the dtype defaults from the R type", {
  expect_identical(geozl:::.dtype(NULL, 1L)$name, "int32")
  expect_identical(geozl:::.dtype(NULL, 1)$name, "float64")
  expect_identical(geozl:::.dtype(NULL, as.raw(1))$name, "uint8")
  expect_identical(geozl:::.dtype(NULL, integer64(le64(0, 1)))$name, "int64")
})

test_that("integer64 gives the frames of the numbers it holds", {
  # As doubles, the bytes of a negative one are a NaN.
  # Adding 0 turns the -0 of round() into 0, since integers have only one.
  x <- round(smooth_raster(40, 24, -1000, 1000)) + 0
  samples <- geozl_decompress(geozl_compress(x, geozl_chain(openzl$Store()),
                                             "int64"))
  wide <- integer64(samples, dim(x))
  for (chain in list(geozl_chain(Planar(), openzl$Zigzag(), openzl$Zstd()),
                     geozl_chain(QuantLinear(2), openzl$Zstd()),
                     geozl_chain(Nodata(-7), QuantLog("20%"), openzl$Zstd()))) {
    expect_identical(geozl_compress(wide, chain),
                     geozl_compress(x, chain, "int64"), label = format(chain))
    for (dtype in c("int16", "int64", "float32", "float64"))
      expect_identical(geozl_compress(wide, chain, dtype),
                       geozl_compress(x, chain, dtype), label = dtype)
  }
  expect_identical(geozl_profile(wide, error = 2, reps = 1)$bytes,
                   geozl_profile(x, error = 2, reps = 1, dtype = "int64")$bytes)
  expect_error(geozl_compress(wide, geozl_chain(openzl$Zstd()), "uint8"),
               "does not fit uint8")
})

test_that("integer64 keeps every digit and has its own NA", {
  chain <- geozl_chain(openzl$Zstd())
  # 2^53 + 1, 2^63 - 1 and the smallest that is not NA.
  bytes <- c(le64(2^21, 1), le64(2^31 - 1, 2^32 - 1), le64(2^31, 1))
  expect_identical(geozl_decompress(geozl_compress(integer64(bytes), chain)),
                   bytes)
  positive <- bytes[1:16]
  expect_identical(
    geozl_decompress(geozl_compress(integer64(positive), chain, "uint64")),
    positive)
  expect_error(geozl_compress(integer64(bytes), chain, "uint64"),
               "position 3 does not fit uint64")

  holes <- integer64(c(le64(0, 5), le64(2^31, 0)))
  expect_error(geozl_compress(holes, chain), "NA at position 2")
  marked <- geozl_chain(Nodata(-9999), openzl$Zstd())
  expect_identical(geozl_decompress(geozl_compress(holes, marked), "int64"),
                   c(5, -9999))
  expect_identical(geozl_decompress(geozl_compress(holes, chain, "float64"),
                                    "float64", nodata = NA), c(5, NA))
})
