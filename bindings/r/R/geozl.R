# A tile as C takes it, its samples as bytes and the dimensions that they fill.
.tile <- function(x, dt, codecs) {
  # Only Nodata has a value. When it is NaN, NA and NaN stay as they are.
  nodata <- if (length(codecs)) codecs[[1L]]$value
  bytes <- .Call(geozl_r_pack, x, dt$code, if (!isTRUE(is.nan(nodata))) nodata)
  # Not dim(), which a class can define as it likes and C would believe.
  dims <- attr(x, "dim", exact = TRUE)
  if (length(dims) < 2L) {
    dims <- length(bytes) / dt$itemsize
  } else if (is.raw(x) && dt$itemsize > 1L) {
    if (dims[[1L]] != dt$itemsize)
      stop(sprintf(paste("a raw array of %s needs %d as its first dimension,",
                         "the bytes of a sample"), dt$name, dt$itemsize),
           call. = FALSE)
    dims <- dims[-1L]
  }
  list(bytes = bytes, dims = as.double(dims))
}

#' Compress a tile
#'
#' The first dimension of `x` runs along a row. An array shaped `(columns, rows)` or
#' `(columns, rows, bands)`, as `stars` holds a raster, gives the same frame as
#' Python does for `(rows, columns)` or `(bands, rows, columns)`. A vector
#' without dimensions is a single row, so it has no row above for [Planar()].
#'
#' Samples are converted to `dtype` first. Integer types refuse values that are
#' not whole or do not fit, and float types round to nearest. `NA` and `NaN` are
#' stored as the value of the [Nodata()] in the chain. Without one a float type
#' stores them as NaN, and an integer type refuses them.
#'
#' A quantizer cuts its grid for each tile. It keeps NaN as NaN, and refuses an
#' infinity that [Nodata()] does not mark.
#'
#' A bad argument stops with a plain error, and so does a tile that the chain
#' cannot take. The second one also has class `geozl_invalid` and the ZL error
#' code in its `code` field. Any other refusal signals a condition of class
#' `geozl_error`, whose `code` is `NA` when there is none. Every error has a
#' `NULL` call.
#'
#' @param x Tile samples, a double, integer, bit64 `integer64` or raw vector or
#'   array. A raw one holds native samples of `dtype` already. When a sample has
#'   more than one byte they are its first dimension, as in
#'   `c(2, columns, rows)` for uint16.
#' @param chain A chain from [geozl_chain()].
#' @param dtype Storage type, such as `"uint16"`, terra's `"INT2U"` or GDAL's
#'   `"UInt16"`, for 8, 16, 32 and 64 bit integers and 16, 32 and 64 bit
#'   floats. Defaults to `"int32"` for integer, `"float64"` for double,
#'   `"int64"` for bit64 `integer64` and `"uint8"` for raw input.
#' @param coeffs Optional list of integer vectors to attach to this frame. Read
#'   them back with [geozl_coeffs()]; geozl assigns them no meaning.
#' @return The frame, as a raw vector.
#' @examples
#' tile <- outer(1:64, 1:64, function(x, y) 1000 + 3 * x + 2 * y)
#' chain <- geozl_chain(Planar(), openzl$Zigzag(), Pfor())
#' frame <- geozl_compress(tile, chain, "uint16")
#' back <- geozl_decompress(frame, "uint16", dim = dim(tile))
#' identical(back, tile)
#' @export
geozl_compress <- function(x, chain, dtype = NULL, coeffs = NULL) {
  if (!inherits(chain, "geozl_chain"))
    stop("`chain` must come from geozl_chain()", call. = FALSE)
  dt <- .dtype(dtype, x)
  tile <- .tile(x, dt, chain)
  .Call(geozl_r_compress, tile$bytes, tile$dims, dt$code, .fields(chain),
        coeffs)
}

#' Decompress a frame
#'
#' A frame does not record its dtype or shape; keep them beside it, as Rumi
#' does.
#'
#' A frame the library cannot read signals a `geozl_error`, as does one that
#' declares more bytes than an R vector holds or decodes to fewer than it
#' declares. A frame above `max_output_size` is a plain error. int64 and uint64
#' samples read as double warn when a value does not convert exactly.
#' A frame of a retired codec decodes with one warning per session. GeoZL 1.0
#' will not read it, so compress its tile again.
#'
#' @param frame A frame, as a raw vector.
#' @param dtype The storage type the frame was written with. Without it the
#'   result is the raw native bytes.
#' @param dim Optional dimensions for the result, whole numbers from 0 to
#'   2147483647 with a product of at most 2^52.
#' @param as `"double"` (the default when `dtype` is given, as terra and stars
#'   hold rasters), `"integer"`, or `"raw"` for the native bytes, which torch
#'   reads without a copy through `torch_tensor_from_buffer()`.
#' @param nodata Samples equal to this value become `NA`, and `NaN` or `NA`
#'   turns every NaN of a float dtype into `NA`. It needs a `dtype` with `as`
#'   other than `"raw"`.
#' @param verify Whether to check the frame's checksums.
#' @param max_output_size Refuse frames that declare more output bytes than
#'   this, a finite number of at least 0. Set it when reading untrusted frames.
#' @return A vector of samples, with `dim` when given.
#' @export
geozl_decompress <- function(frame, dtype = NULL, dim = NULL, as = NULL,
                             nodata = NULL, verify = TRUE,
                             max_output_size = NULL) {
  if (!is.raw(frame))
    stop("`frame` must be a raw vector", call. = FALSE)
  if (!isTRUE(verify) && !isFALSE(verify))
    stop("`verify` must be TRUE or FALSE", call. = FALSE)
  max_output_size <- .plain(max_output_size, "max_output_size")
  dim <- .plain(dim, "dim")
  if (!is.null(max_output_size) &&
      (!is.numeric(max_output_size) || length(max_output_size) != 1L ||
       !is.finite(max_output_size) || max_output_size < 0))
    stop("`max_output_size` must be a finite, non-negative number",
         call. = FALSE)
  if (!is.null(dim) && (!is.numeric(dim) || !length(dim) ||
                        !all(is.finite(dim) & dim >= 0 & dim == floor(dim) &
                             dim <= .Machine$integer.max) ||
                        prod(dim) > 2^52))
    stop(paste("`dim` must be whole numbers from 0 to 2147483647 with a",
               "product of at most 2^52"), call. = FALSE)
  if (is.null(as)) {
    as <- if (is.null(dtype)) "raw" else "double"
  } else if (!is.character(as) || length(as) != 1L ||
             !as %in% c("double", "integer", "raw")) {
    stop("`as` must be \"double\", \"integer\" or \"raw\"", call. = FALSE)
  }
  if (is.null(dtype)) {
    if (as != "raw")
      stop("`dtype` is needed to return samples", call. = FALSE)
    if (!is.null(nodata))
      stop("`dtype` is needed to find `nodata` samples", call. = FALSE)
  } else {
    dt <- .dtype(dtype)
    if (!is.null(dim) && as == "raw" && dt$itemsize > 1L)
      stop("`dim` counts samples, and as = \"raw\" returns bytes", call. = FALSE)
    if (!is.null(nodata) && as == "raw")
      stop("`nodata` marks samples as NA, and as = \"raw\" returns bytes",
           call. = FALSE)
    if (!is.null(nodata))
      nodata <- .nodata(nodata)
  }
  bytes <- .Call(geozl_r_decompress, frame, verify, max_output_size)
  if (is.null(dtype)) {
    out <- bytes
    n <- length(bytes)
  } else {
    out <- .Call(geozl_r_unpack, bytes, dt$code,
                 c(raw = 0L, double = 1L, integer = 2L)[[as]], nodata)
    n <- length(bytes) %/% dt$itemsize
  }
  if (!is.null(dim)) {
    if (prod(dim) != n)
      stop(sprintf("`dim` holds %s samples, the frame %s", format(prod(dim)),
                   format(n)), call. = FALSE)
    dim(out) <- dim
  }
  out
}

#' Read the coefficients attached to a frame
#'
#' Only the frame header is read; the payload is not decompressed.
#'
#' @param frame A frame, as a raw vector.
#' @return A list of vectors, or `NULL` when the frame carries none. Vectors are
#'   integers unless they contain -2147483648. Those vectors are doubles because
#'   R uses that integer for `NA`.
#' @export
geozl_coeffs <- function(frame) {
  if (!is.raw(frame))
    stop("`frame` must be a raw vector", call. = FALSE)
  .Call(geozl_r_coeffs, frame)
}
