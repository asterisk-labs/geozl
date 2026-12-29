# Smooth test rasters: a gradient of sines spanning [lo, hi], shaped (x, y).
smooth_raster <- function(nx, ny, lo, hi) {
  v <- outer(seq_len(nx), seq_len(ny), function(i, j) sin(i / 9) + cos(j / 7))
  lo + (v - min(v)) / diff(range(v)) * (hi - lo)
}

# Eight little-endian bytes of the 64-bit integer hi * 2^32 + lo, with hi and
# lo whole numbers below 2^32.
le64 <- function(hi, lo) {
  word <- function(v) as.raw(v %/% 256^(0:3) %% 256)
  c(word(lo), word(hi))
}

# Little-endian int64 bytes as bit64 holds them, each one in a double.
integer64 <- function(bytes, dim = NULL)
  structure(readBin(bytes, "double", length(bytes) / 8, endian = "little"),
            dim = dim, class = "integer64")

# The golden corpus the Python tests keep, found from the repository or
# from GEOZL_GOLDEN_DIR.
golden_dir <- function() {
  dir <- Sys.getenv("GEOZL_GOLDEN_DIR")
  if (!nzchar(dir))
    dir <- test_path("..", "..", "..", "python", "test", "golden")
  if (file.exists(file.path(dir, "manifest.json"))) normalizePath(dir) else ""
}

# The output of a Python script, or NULL when no Python with geozl is named by
# GEOZL_PYTHON.
python_run <- function(script) {
  python <- Sys.getenv("GEOZL_PYTHON")
  if (!nzchar(python))
    return(NULL)
  env <- character()
  if (identical(Sys.info()[["sysname"]], "Linux")) {
    python_lib <- file.path(dirname(dirname(normalizePath(python))), "lib")
    library_path <- c(python_lib, Sys.getenv("LD_LIBRARY_PATH"))
    env <- paste0("LD_LIBRARY_PATH=", paste(library_path[nzchar(library_path)],
                                             collapse = .Platform$path.sep))
  }
  output <- suppressWarnings(system2(python, c("-c", shQuote(script)),
                                     env = env,
                                     stdout = TRUE, stderr = TRUE))
  status <- attr(output, "status")
  if (is.null(status))
    status <- 0L
  if (status != 0)
    stop(paste(c("python failed:", output), collapse = "\n"), call. = FALSE)
  output
}

# The last line a Python script prints, read as JSON.
python_json <- function(script) {
  output <- python_run(script)
  jsonlite::fromJSON(output[[length(output)]], simplifyVector = FALSE)
}

# The chain as Python writes it, where an axis counts back from the last one and
# bands and groups count from 0.
py_chain <- function(chain) {
  last <- chain[[length(chain)]]
  if (last$name == "Wavelet") {
    from0 <- function(x) sprintf("[%s]", paste(x - 1, collapse = ", "))
    groups <- vapply(last$groups, function(group)
      sprintf("Group(%s, %.17g, %s)", from0(group$bands), group$rmse,
              from0(group$predicted_by)), "")
    before <- if (length(chain) == 2) sprintf("%s, ", format(chain[[1]])) else ""
    return(sprintf("geozl.chain(%sWavelet([%s]))", before,
                   paste(groups, collapse = ", ")))
  }
  code <- gsub("openzl$", "openzl.", sub("geozl_", "", format(chain)),
               fixed = TRUE)
  code <- gsub(" = TRUE", "=True", gsub("axis = ", "axis=-", code))
  gsub("(divisor|compression_level) = ", "\\1=", code)
}

# Write native samples of x to a file and return the Python that loads them
# as `name`, shaped as Python holds the same samples.
py_samples <- function(x, dtype, name = "a", nodata = NULL) {
  dt <- geozl:::.dtype(dtype)
  path <- tempfile(fileext = ".bin")
  writeBin(.Call(geozl:::geozl_r_pack, x, dt$code,
                 if (!is.null(nodata) && !is.na(nodata)) nodata), path)
  shape <- if (is.null(dim(x))) length(x) else rev(dim(x))
  sprintf("%s = np.fromfile('%s', '%s').reshape(%s)", name, path, dt$name,
          paste0("(", paste(shape, collapse = ", "), ",)"))
}

# Write a raw vector to a file and return the Python that reads it as `name`.
py_bytes <- function(bytes, name) {
  path <- tempfile(fileext = ".zl")
  writeBin(bytes, path)
  sprintf("%s = open('%s', 'rb').read()", name, path)
}

# Python's catch of an error, as JSON fields the R side compares.
py_caught <- paste(
  "def caught(f):",
  "    try:",
  "        f()",
  "    except Exception as e:",
  "        return {'value_error': isinstance(e, ValueError),",
  "                'geozl_error': isinstance(e, geozl.GeoZLError),",
  "                'code': getattr(e, 'code', None), 'message': str(e)}",
  "    return None", sep = "\n")

# The frame Python writes for the same samples.
python_frame <- function(x, chain, dtype) {
  frame <- tempfile(fileext = ".zl")
  on.exit(unlink(frame))
  python_run(paste(
    "import numpy as np, geozl", "from geozl import *",
    py_samples(x, dtype, nodata = chain[[1]]$value),
    sprintf("open('%s', 'wb').write(geozl.compress(a, %s))", frame,
            py_chain(chain)), sep = "\n"))
  readBin(frame, "raw", file.size(frame))
}

# An R error as the fields py_caught writes.
caught <- function(expr) {
  e <- tryCatch({
    expr
    NULL
  }, error = identity)
  if (is.null(e))
    return(NULL)
  list(geozl_error = inherits(e, "geozl_error"),
       invalid = inherits(e, "geozl_invalid"), code = e$code,
       message = conditionMessage(e), call = conditionCall(e))
}

# A message without the call prefix, `geozl_compress failed: ` in R and
# `geozl.compress failed: ` in Python.
reason <- function(message)
  sub("^geozl[._][a-z]+( failed)?: ", "", message)

# The ZL error code an error message ends with, or NA.
message_code <- function(message) {
  pattern <- "\\(ZL error code ([0-9]+)\\)$"
  m <- regmatches(message, regexec(pattern, message))[[1]]
  if (length(m)) as.numeric(m[[2]]) else NA_real_
}
