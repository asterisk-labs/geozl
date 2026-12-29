# R and Python write the same frames, refuse the same requests and read the same
# values. Runs when GEOZL_PYTHON names a Python with geozl, as `make r` sets it.
skip_without_python <- function() {
  skip_if(!nzchar(Sys.getenv("GEOZL_PYTHON")), "GEOZL_PYTHON not set")
  skip_if_not_installed("jsonlite")
}

cube <- array(round(smooth_raster(32, 24 * 3, 0, 900)), c(32, 24, 3))
holes <- replace(smooth_raster(40, 30, 0, 1), c(2, 300, 400), c(NaN, NA, NaN))
marked <- replace(round(smooth_raster(30, 30, -100, 100)), c(4, 9), NA)

cases <- list(
  list(round(smooth_raster(64, 48, 0, 4000)), "uint16",
       geozl_chain(Planar(), openzl$Zigzag(), Pfor())),
  list(cube, "uint16", geozl_chain(Planar(), openzl$Zigzag(), Lanes())),
  list(cube, "uint16", geozl_chain(Planar(axis = 3), openzl$Zigzag(), Pfor())),
  list(cube, "uint16", geozl_chain(Delta(), openzl$Zigzag(), openzl$Entropy())),
  list(cube, "uint16",
       geozl_chain(Delta(axis = 3), Med(), openzl$Zigzag(), openzl$Zstd())),
  list(as.vector(cube), "uint16",
       geozl_chain(Delta(), openzl$Zigzag(), openzl$FieldLz())),
  list(round(smooth_raster(40, 40, 0, 255)), "uint8",
       geozl_chain(openzl$TokenizeNumeric(sort = TRUE), Categorical())),
  list(smooth_raster(48, 40, 0, 500), "float32",
       geozl_chain(QuantLinear(0.1), Average(), openzl$Zigzag(),
                   openzl$TransposeSplit(), openzl$Entropy())),
  list(smooth_raster(48, 40, 1, 500), "float64",
       geozl_chain(QuantLog("1%"), WpStatic(), openzl$Zigzag(),
                   openzl$TransposeSplit(), openzl$Zstd())),
  list(smooth_raster(48, 40, 1, 500), "float32",
       geozl_chain(QuantSqrt(1, a = 4, b = 1), Planar(), openzl$Zigzag(),
                   Sparse())),
  list(marked, "int16",
       geozl_chain(Nodata(-9999), Planar(), openzl$Zigzag(), Pfor())),
  list(holes, "float64",
       geozl_chain(Planar(), openzl$Zigzag(), openzl$TransposeSplit(),
                   openzl$Entropy())),
  list(holes, "float32",
       geozl_chain(Nodata(), QuantLinear(0.01), Planar(), openzl$Zigzag(),
                   openzl$Zstd())),
  list(smooth_raster(16, 16, -3, 3), "float16", geozl_chain(openzl$Zstd())),
  list(cube, "uint16",
       geozl_chain(openzl$DeltaInt(), openzl$Zigzag(), openzl$Huffman())),
  list(cube * 10, "uint16",
       geozl_chain(openzl$DivideBy(), Planar(), openzl$Zigzag(),
                   openzl$Bitpack())),
  list(cube * 10, "uint16",
       geozl_chain(openzl$DivideBy(divisor = 5), openzl$RangePack(),
                   openzl$Compress())),
  list(cube, "uint16",
       geozl_chain(openzl$TokenizeNumeric(), openzl$FieldLz(-1))),
  list(cube, "uint16",
       geozl_chain(openzl$TransposeSplit(), openzl$Zstd(19))),
  list(smooth_raster(48, 40, 0, 500), "float16",
       geozl_chain(openzl$Float16Deconstruct(), openzl$Fse())),
  list(cube, "uint16",
       geozl_chain(openzl$BFloat16Deconstruct(), openzl$Flatpack())),
  list(smooth_raster(48, 40, 0, 500), "float32",
       geozl_chain(openzl$Float32Deconstruct(), openzl$Store())),
  list(matrix(7, 16, 16), "uint8", geozl_chain(openzl$Constant())),
  list(cube, "uint16",
       geozl_chain(Wavelet(list(Group(c(1, 3), rmse = 3),
                                Group(2, rmse = 5, predicted_by = 1))))),
  list(array(cube, c(24, 8, 12)), "uint16", geozl_chain(EcL2A(rmse = 5))),
  list(marked, "int16",
       geozl_chain(Nodata(-9999), Wavelet(list(Group(1, rmse = 3))))),
  list(matrix(integer(), 0, 8), "int16", geozl_chain(openzl$Zstd()))
)

test_that("the cases use every codec of OpenZL", {
  used <- unlist(lapply(cases, function(case) lapply(case[[3]], `[[`, "name")))
  expect_setequal(grep("openzl.", used, fixed = TRUE, value = TRUE),
                  paste0("openzl.", names(openzl)))
})

test_that("R and Python write identical frames", {
  skip_without_python()
  for (case in cases) {
    x <- case[[1]]
    chain <- case[[3]]
    expect_identical(geozl_compress(x, chain, case[[2]]),
                     python_frame(x, chain, case[[2]]), label = format(chain))
  }
})

test_that("R and Python refuse the same requests the same way", {
  skip_without_python()
  tile <- round(smooth_raster(32, 32, 0, 4000))
  frame <- geozl_compress(tile, geozl_chain(Planar(), openzl$Zigzag(), Pfor()),
                          "uint16")
  flipped <- frame
  flipped[length(flipped) - 4] <- xor(flipped[length(flipped) - 4], as.raw(1))
  garbage <- as.raw(0:63)
  py <- python_json(paste(
    "import json, numpy as np, geozl", "from geozl import *", py_caught,
    py_samples(tile, "float32"), py_bytes(frame, "frame"),
    py_bytes(flipped, "flipped"), py_bytes(garbage, "garbage"),
    "print(json.dumps({",
    "    'chain': caught(lambda: geozl.chain(Planar(), openzl.Zigzag())),",
    "    'tile': caught(lambda: geozl.compress(",
    "        a, geozl.chain(openzl.Entropy()))),",
    "    'limit': caught(lambda: geozl.decompress(frame,",
    "                                             max_output_size=100)),",
    "    'flipped': caught(lambda: geozl.decompress(flipped)),",
    "    'garbage': caught(lambda: geozl.decompress(garbage))}))", sep = "\n"))
  r <- list(
    chain = caught(geozl_chain(Planar(), openzl$Zigzag())),
    tile = caught(geozl_compress(tile, geozl_chain(openzl$Entropy()),
                                 "float32")),
    limit = caught(geozl_decompress(frame, max_output_size = 100)),
    flipped = caught(geozl_decompress(flipped)),
    garbage = caught(geozl_decompress(garbage)))
  for (name in names(r)) {
    e <- r[[name]]
    p <- py[[name]]
    expect_null(e$call, label = name)
    # A plain R error is a ValueError, a geozl_invalid one also a GeoZLError,
    # and a geozl_error a GeoZLError alone.
    expect_identical(p$value_error, !e$geozl_error, label = name)
    expect_identical(p$geozl_error && !p$value_error, e$geozl_error,
                     label = name)
    expect_identical(p$geozl_error && p$value_error, e$invalid, label = name)
    code <- if (is.null(e$code)) message_code(e$message) else e$code
    expect_identical(code, if (is.null(p$code)) NA_real_ else
                       as.numeric(p$code), label = name)
    expect_identical(reason(e$message), reason(p$message), label = name)
  }
})

test_that("R and Python profile alike and fail alike", {
  skip_without_python()
  t <- outer(1:48, 1:32, function(x, y) 1000 + 3 * (x - 1) + 2 * (y - 1))
  py <- python_json(paste(
    "import json, numpy as np, geozl", py_caught, py_samples(t, "uint16"),
    "def rows(**options):",
    "    r = geozl.profile(a, reps=1, **options)",
    "    return {'chain': [repr(row['chain']).replace('geozl.', '') for row in r],",
    "            'bytes': [row['bytes'] for row in r],",
    "            'gpu': [row['gpu'] for row in r]}",
    "print(json.dumps({'usual': rows(error=2, nodata=0), 'full': rows(full=True),",
    "    'failure': caught(lambda: geozl.profile(np.full((8, 8), np.inf),",
    "                                            error=1, reps=1))}))",
    sep = "\n"))
  r <- list(usual = geozl_profile(t, error = 2, nodata = 0, reps = 1,
                                  dtype = "uint16"),
            full = geozl_profile(t, full = TRUE, reps = 1, dtype = "uint16"))
  for (name in names(r)) {
    expect_identical(vapply(r[[name]]$chain, py_chain, ""),
                     unlist(py[[name]]$chain), label = name)
    expect_equal(r[[name]]$bytes, unlist(py[[name]]$bytes), label = name)
    expect_identical(r[[name]]$gpu, unlist(py[[name]]$gpu), label = name)
  }
  e <- caught(geozl_profile(matrix(Inf, 8, 8), error = 1, reps = 1))
  expect_null(e$call)
  expect_identical(e$geozl_error,
                   py$failure$geozl_error && !py$failure$value_error)
  expect_identical(e$invalid,
                   py$failure$geozl_error && py$failure$value_error)
  expect_identical(e$code, as.numeric(py$failure$code))
  expect_identical(reason(e$message), reason(py$failure$message))
})

test_that("R reads 64-bit extremes as Python does and warns on lost digits", {
  skip_without_python()
  values <- list(
    uint64 = c("0", "1", "9007199254740992", "9007199254740993",
               "9007199254740994", "9223372036854775808",
               "18446744073709551615"),
    int64 = c("-9223372036854775808", "-9223372036854775807",
              "-9007199254740993", "-1", "0", "9007199254740993",
              "9223372036854775807"))
  for (dtype in names(values)) {
    path <- tempfile(fileext = ".zl")
    py <- python_json(paste(
      "import json, numpy as np, geozl",
      sprintf("a = np.array([%s], '%s')",
              paste(values[[dtype]], collapse = ", "), dtype),
      "f = geozl.compress(a, geozl.chain(geozl.openzl.Zstd()))",
      sprintf("open('%s', 'wb').write(f)", path),
      sprintf("v = [int(x) for x in geozl.decompress(f).view('%s')]", dtype),
      "d = np.array([float(x) for x in v], np.float64)",
      paste("print(json.dumps({'read': [str(x) for x in v],",
            "'doubles': d.tobytes().hex(),",
            "'lost': sum(int(float(x)) != x for x in v)}))"), sep = "\n"))
    expect_identical(unlist(py$read), values[[dtype]], label = dtype)
    # R cannot parse 19 digits exactly, so Python sends each double's bytes.
    hex <- py$doubles
    starts <- seq(1L, nchar(hex), by = 2L)
    doubles <- readBin(as.raw(strtoi(substring(hex, starts, starts + 1L), 16L)),
                       "double", nchar(hex) / 16L)
    frame <- readBin(path, "raw", file.size(path))
    expect_warning(back <- geozl_decompress(frame, dtype),
                   sprintf("^%d %s values lost precision", py$lost, dtype))
    expect_identical(back, doubles, label = dtype)
  }
})
