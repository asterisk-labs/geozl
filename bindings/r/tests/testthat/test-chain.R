test_that("codecs and chains print as the code that builds them", {
  codecs <- c("Nodata()", "Nodata(-9999)", "QuantLinear(2)", "QuantLinear(0.1)",
              "QuantLog(\"1%\")", "QuantSqrt(1)", "QuantSqrt(1, a = 4, b = 1)",
              "Delta()", "Delta(axis = 2)", "Planar()", "Planar(axis = 3)",
              "Med()", "Average()", "WpStatic()", "Categorical()", "Sparse()",
              "Pfor()", "Lanes()", "Wavelet(list(Group(1, rmse = 0.1)))",
              paste("Wavelet(list(Group(c(1, 3), rmse = 20),",
                    "Group(2, rmse = 5, predicted_by = 1),",
                    "Group(4, rmse = 5, predicted_by = c(1, 2))))"),
              paste0("openzl$", names(openzl), "()"),
              "openzl$TokenizeNumeric(sort = TRUE)",
              "openzl$DivideBy(divisor = 10)",
              "openzl$Zstd(compression_level = 19)",
              "openzl$FieldLz(compression_level = -1)")
  for (code in codecs)
    expect_output(print(eval(parse(text = code))), paste0("^\\Q", code, "\\E$"),
                  perl = TRUE)
  third <- QuantLinear(1 / 3)
  expect_identical(eval(parse(text = format(third))), third)
  chain <- geozl_chain(Nodata(NA), Planar(axis = 2), openzl$Zigzag(), Pfor())
  expect_output(print(chain),
                "geozl_chain(Nodata(), Planar(), openzl$Zigzag(), Pfor())",
                fixed = TRUE)
})

test_that("a chain that no tile can use is refused", {
  expect_error(geozl_chain(), "no codecs")
  expect_error(geozl_chain(Planar(), openzl$Zigzag()), "cannot end with Zigzag")
  expect_error(geozl_chain(openzl$Zstd(), Pfor()), "Zstd ends a chain")
  expect_error(geozl_chain(Planar(), QuantLinear(2), Pfor()), "goes first")
  expect_error(geozl_chain(QuantLinear(-1), Pfor()), "positive number")
  expect_error(geozl_chain(Planar, Pfor()), "such as Planar\\(\\)")
  expect_error(geozl_chain(EcL2A(rmse = 0)), "rmse of 0")
  expect_error(geozl_chain(Wavelet(list())), "0 groups")
  expect_error(geozl_chain(Wavelet(rep(list(Group(1, rmse = 1)), 9))), "9 groups")
  expect_error(geozl_chain(Wavelet(list(Group(c(1, 3), rmse = 1)))),
               "the 2nd band is in no group")
})

test_that("a satellite is the list of its groups", {
  m10 <- Group(c(2, 3, 4, 8), rmse = 20)
  m20 <- Group(c(5, 6, 7, 9, 11, 12), rmse = 20, predicted_by = m10)
  m60 <- Group(c(1, 10), rmse = 20, predicted_by = list(m20, m10))
  expect_identical(EcL2A(rmse = 20), Wavelet(list(m10, m20, m60)))
  for (before in list(1:2, c(m10, m20))) {
    last <- Group(c(1, 10), rmse = 20, predicted_by = before)
    expect_identical(EcL2A(rmse = 20), Wavelet(c(m10, m20, last)))
  }
  expect_identical(Wavelet(m10), Wavelet(list(m10)))
  bands <- function(codec) sort(unlist(lapply(codec$groups, `[[`, "bands")))
  expect_equal(bands(EcL1C(20)), 1:13)
  expect_equal(bands(EcLandsatL1(20)), 1:11)
  expect_equal(bands(EcLandsatL2(20)), 1:8)
  expect_error(Wavelet(list(m20)), "not in the list")
  expect_error(Wavelet(1), "a list of groups")
  expect_error(Group(0, rmse = 1), "`bands` must be a whole number")
  expect_error(Group(1:9, rmse = 1), "1 to 8 bands")
  expect_error(Group(1, rmse = "1"), "`rmse` must be a single number")
  expect_error(Group(1, rmse = 1, predicted_by = 0), "`predicted_by` must be")
})

test_that("a codec checks its arguments", {
  for (axis in list(0, -2, 1.5, NA, "row"))
    expect_error(Planar(axis = axis), "`axis` must be a whole number")
  expect_error(QuantLinear("1%"), "single number")
  for (max_error in list(1, "1", "x%"))
    expect_error(QuantLog(max_error), "such as \"1%\"", fixed = TRUE)
  expect_error(QuantSqrt(1, a = 4), "both")
  expect_error(QuantSqrt(1, a = 4, b = 0), "positive")
  expect_error(QuantSqrt(1, a = 0, b = 0), "positive")
  expect_error(Nodata("none"), "single number")
  for (divisor in list(0, 1.5, 2^54))
    expect_error(openzl$DivideBy(divisor), "`divisor` must be a whole number")
  expect_error(openzl$Zstd("9"), "`compression_level` must be a whole number")
  expect_error(openzl$TokenizeNumeric(sort = 1), "TRUE or FALSE")
  expect_identical(openzl$Zstd(0), openzl$Zstd())
})

test_that("axis counts the dimensions of the tile", {
  cube <- array(round(smooth_raster(16, 12 * 3, 0, 4000)), c(16, 12, 3))
  frame <- function(x, first)
    geozl_compress(x, geozl_chain(first, openzl$Zigzag(), Pfor()), "uint16")
  # A row that holds a whole band has the previous band above it.
  bands <- matrix(cube, 16 * 12)
  expect_identical(frame(cube, Planar(axis = 3)), frame(bands, Planar()))
  expect_identical(frame(cube, Delta()), frame(matrix(cube, 16), Delta(axis = 1)))
  expect_false(identical(frame(cube, Planar()), frame(cube, Planar(axis = 3))))
  expect_error(frame(bands, Planar(axis = 3)), "axis")
  expect_error(frame(as.vector(cube), Planar()), "Reshape the tile")
})

test_that("one chain serves tiles of different shapes and dtypes", {
  chain <- geozl_chain(Planar(), openzl$Zigzag(), openzl$Zstd())
  for (dim in list(c(48, 32), c(16, 12, 8))) for (dtype in c("uint16", "int32")) {
    x <- array(round(smooth_raster(48, 32, 0, 4000)), dim)
    frame <- geozl_compress(x, chain, dtype)
    expect_identical(geozl_decompress(frame, dtype, dim = dim), x)
  }
})
