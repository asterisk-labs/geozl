x <- round(smooth_raster(64, 48, 0, 4000))

test_that("profile ranks the chains that suit a tile", {
  p <- geozl_profile(x, dtype = "uint16", reps = 1)
  expect_s3_class(p, "geozl_profile")
  expect_named(p, c("chain", "bytes", "ratio", "encode_mbps", "decode_mbps",
                    "shannon_pct", "gpu"))
  expect_true(all(diff(p$ratio) <= 0))
  expect_setequal(vapply(p$chain[p$gpu], format, ""), c(
    "geozl_chain(Pfor())", "geozl_chain(Lanes())",
    "geozl_chain(Planar(), openzl$Zigzag(), Pfor())",
    "geozl_chain(Planar(), openzl$Zigzag(), Lanes())"))
  expect_length(geozl_compress(x, p$chain[[1]], "uint16"), p$bytes[[1]])
  expect_identical(attr(p, "dims"), c(64, 48))
  expect_identical(attr(p, "dtype"), "uint16")
  expect_identical(attr(p, "raw_bytes"), 64L * 48L * 2L)
  expect_gt(nrow(geozl_profile(x, full = TRUE, dtype = "uint16", reps = 1)),
            nrow(p))
})

test_that("profile checks its options", {
  for (reps in list(0, Inf, .Machine$integer.max + 1))
    expect_error(geozl_profile(x, reps = reps), "whole number")
  expect_error(geozl_profile(x, full = NA), "TRUE or FALSE")
  expect_error(geozl_profile(x, error = Planar()), "single number")
  expect_error(geozl_profile(x, error = "abc"), "percentage")
})

test_that("profile puts nodata and error in front of every chain", {
  x[5] <- NA
  front <- function(...) {
    p <- geozl_profile(x, nodata = 0, reps = 1, dtype = "uint16", ...)
    lapply(p$chain[[1]], format)[1:2]
  }
  expect_identical(front(error = 2), list("Nodata(0)", "QuantLinear(2)"))
  expect_identical(front(error = "1%"), list("Nodata(0)", "QuantLog(\"1%\")"))
  expect_identical(front(error = QuantSqrt(1, a = 4, b = 1)),
                   list("Nodata(0)", "QuantSqrt(1, a = 4, b = 1)"))
})

test_that("profile prints a table with the chains", {
  out <- capture.output(print(geozl_profile(x, dtype = "uint16", reps = 1)))
  expect_identical(out[1:6], c(
    "input", "  dim      c(64, 48)  [columns, rows]",
    "  dtype    uint16  [2 bytes/sample]", "  raw      0.01 MB",
    "  profile  1 rep", ""))
  expect_match(out[7], "^chain +ratio  enc MB/s  dec MB/s  shan%  gpu$")
  expect_match(out, "^Planar\\(\\), openzl\\$Zigzag\\(\\), Pfor\\(\\) .* yes$",
               all = FALSE)

  p <- geozl_profile(x, error = 2, nodata = 0, dtype = "uint16", reps = 1)
  out <- capture.output(print(p))
  expect_match(out[7], "chain  Nodata(0), QuantLinear(2), ... ", fixed = TRUE)
  expect_true(any(startsWith(out, "Planar(), openzl$Zigzag(), openzl$Zstd() ")))

  label <- function(...) capture.output(print(
    geozl_profile(array(x, c(...)), dtype = "uint16", reps = 1)))[2]
  expect_identical(label(32, 32, 3),
                   "  dim      c(32, 32, 3)  [columns, rows, bands]")
  expect_identical(label(32, 16, 3, 2),
                   "  dim      c(32, 16, 3, 2)  [columns, rows, bands, ...]")
})

test_that("a part of a profile still prints", {
  p <- geozl_profile(x, nodata = 0, dtype = "uint16", reps = 1)
  out <- capture.output(print(subset(p, bytes > 0)))
  expect_match(out[1], "^chain +ratio  enc MB/s  dec MB/s  shan%  gpu$")
  expect_length(out, 1 + nrow(p))
  expect_true(any(startsWith(out, "Nodata(0), Pfor() ")))
  expect_identical(capture.output(print(subset(p, ratio > 1e6))), "no rows")

  out <- capture.output(print(p[c("chain", "bytes")]))
  expect_match(out, "geozl_chain(Nodata(0), Pfor())", fixed = TRUE, all = FALSE)
  sizes <- c("bytes", "ratio")
  expect_identical(capture.output(print(p[, sizes])),
                   capture.output(print(as.data.frame(p)[, sizes])))
})

test_that("joined profiles print the codecs of every row", {
  profile <- function(...) geozl_profile(x, dtype = "uint16", reps = 1, ...)
  p <- profile(error = 2)
  for (other in list(profile(), profile(error = 4),
                     profile(error = 2, nodata = 0))) {
    rows <- rbind(p, other)
    out <- capture.output(print(rows))
    expect_match(out[7], "^chain +ratio ")
    chains <- sub(")$", " ", vapply(rows$chain, format, ""))
    expect_true(all(startsWith(paste0("geozl_chain(", out[-(1:7)]), chains)))
  }
  out <- capture.output(print(rbind(p, p)))
  expect_match(out[7], "chain  QuantLinear(2), ... ", fixed = TRUE)
})

test_that("a profile where every chain fails stops with the first reason", {
  e <- caught(geozl_profile(replace(x, 5, Inf), error = 1, reps = 1))
  expect_false(e$geozl_error)
  expect_true(e$invalid)
  expect_null(e$call)
  expect_match(e$message, "^geozl_profile failed: .*infinity")
  expect_identical(e$code, message_code(e$message))
})
