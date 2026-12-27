# In the order of geozl_codec_kind in geozl/chain.h.
.codecs <- c("Nodata", "QuantLinear", "QuantLog", "QuantSqrt", "Tokenize",
             "Delta", "Planar", "Med", "Average", "WpStatic", "Zigzag",
             "Transpose", "Entropy", "Zstd", "FieldLz", "Categorical", "Sparse",
             "Pfor", "Lanes", "EcL1C", "EcL2A", "EcLandsatL1", "EcLandsatL2")

.codec <- function(name, ...)
  structure(list(name = name, ...), class = "geozl_codec")

.number <- function(value, name) {
  if (!is.numeric(value) || length(value) != 1L)
    stop(sprintf("`%s` must be a single number", name), call. = FALSE)
  as.double(value)
}

.whole <- function(value, name) {
  if (!is.numeric(value) || length(value) != 1L || is.na(value) ||
      value < 1 || value > .Machine$integer.max || value != floor(value))
    stop(sprintf("`%s` must be a whole number from 1 to %d", name,
                 .Machine$integer.max), call. = FALSE)
  as.double(value)
}

# NA stands for NaN, the hole of a float raster.
.nodata <- function(value) {
  if (length(value) == 1L && is.na(value)) NaN else .number(value, "nodata")
}

# The fraction that a text such as "1%" stands for.
.percent <- function(text) {
  number <- if (is.character(text) && length(text) == 1L && grepl("%$", text))
    suppressWarnings(as.numeric(sub("%$", "", text)))
  if (is.null(number) || is.na(number))
    stop("`max_error` is a percentage of each sample, such as \"1%\"",
         call. = FALSE)
  number / 100
}

#' Chain codecs to compress a tile
#'
#' A chain is a list of codecs. [geozl_compress()] runs a tile through them in
#' the order they are written, and the last one stores it.
#'
#' Neighbouring pixels are alike, so most chains first subtract from each sample
#' a guess made with its neighbours. What is left are small numbers, and the end
#' of the chain stores them in few bits. [geozl_profile()] tries the usual chains
#' on a tile.
#'
#' These codecs read the values of the tile. `Nodata()` goes first, and a
#' quantizer goes first or right after it.
#'
#' * `Nodata(-9999)` keeps the samples with this value apart from the others, and
#'   they come back exactly. `Nodata()` does it with the NaN of a float raster.
#' * `QuantLinear(2)` rounds each sample to within 2 of its value.
#' * `QuantLog("1%")` rounds each sample to within 1% of its value.
#' * `QuantSqrt(1, a = 4, b = 1)` rounds each sample `x` to within
#'   `1 * sqrt(4 + 1 * x)`, the noise of a sensor that counts photons. Without
#'   `a` and `b` every tile gets its own.
#'
#' These make the samples smaller or more alike. They take any order and can
#' repeat.
#'
#' * `Delta()` subtracts the previous sample along `axis`.
#' * `Planar()` subtracts `left + above - above left`. Above is the previous row,
#'   or the previous band with `axis = 3`.
#' * `Med()` subtracts the median of left, above and `left + above - above left`,
#'   as JPEG-LS does.
#' * `Average()` subtracts the mean of left and above.
#' * `WpStatic()` subtracts left plus a weighted sum of four samples above, with
#'   weights fitted to each tile.
#' * `Zigzag()` stores the signed differences of those five as small unsigned
#'   numbers. A chain without it works too, but small negative differences look
#'   like large numbers there, and the frame is usually larger.
#' * `Tokenize()` replaces each value by its position in a sorted table.
#' * `Transpose()` puts the first byte of every sample together, then the second,
#'   and so on. It does not swap the dimensions of the tile.
#'
#' These end a chain.
#'
#' * `Entropy()` gives short codes to frequent samples, of 1 or 2 bytes. Wider
#'   ones need `Transpose()` before it.
#' * `Zstd()` is Zstandard. Samples of 2 bytes or more usually do better with
#'   `Transpose()` before it.
#' * `FieldLz()` looks for repeated runs of samples, not of bytes.
#' * `Categorical()` is for classes and masks of 1 or 2 bytes. It works as
#'   `FieldLz()` when one value fills almost all of the tile and as `Entropy()`
#'   otherwise.
#' * `Sparse()` is for tiles where one value fills most of the samples. It stores
#'   the other values and the distances between them.
#' * `Pfor()` packs the samples in as few bits as most of them need, and decodes
#'   fast. The name is short for patched frame of reference.
#' * `Lanes()` is entropy coding that a GPU can decode. Each byte of the sample is
#'   a lane with its own codes. It also decodes faster than `Entropy()` on a CPU,
#'   for a slightly larger frame.
#' * `EcL1C(rmse = 20)`, `EcL2A(rmse = 20)`, `EcLandsatL1(rmse = 20)` and
#'   `EcLandsatL2(rmse = 20)` store a uint16 image with all its bands, the 13 of
#'   Sentinel-2 L1C, the 12 of Sentinel-2 L2A, the 11 of Landsat 8 and 9 Level 1
#'   or the 8 of their Level 2. They read the values of the tile, so only
#'   `Nodata()` can go before them. A sample of 0 has no data for them.
#'
#' @param ... The codecs, in order.
#' @param value The value of the samples without data. `NA` is the same as NaN.
#' @param max_error The largest error of a sample. It is a text such as `"1%"`
#'   in `QuantLog()` and a number in the other two.
#' @param a,b The noise of the sensor, whose variance at a value `x` is
#'   `a + b * x`.
#' @param axis The dimension to look back along. In an array shaped
#'   `(columns, rows, bands)` 1 is the pixel before in the row, 2 is the row above
#'   and 3 is the previous band.
#' @param rmse The largest root mean square error, in units of the samples. It is
#'   measured over many samples of bands that look alike, so a single one can be
#'   further off.
#' @return `geozl_chain()` returns a `geozl_chain`, a list of codecs, and the
#'   others return a codec. Both are plain data and print as the code that builds
#'   them. One chain serves tiles of different shapes and types.
#' @examples
#' chain <- geozl_chain(Planar(), Zigzag(), Pfor())
#' chain
#'
#' # Lossy, with each pixel predicted from the previous band.
#' geozl_chain(QuantLinear(2), Planar(axis = 3), Zigzag(), Transpose(), Entropy())
#' @export
geozl_chain <- function(...) {
  chain <- structure(unname(list(...)), class = "geozl_chain")
  for (codec in chain)
    if (!inherits(codec, "geozl_codec"))
      stop(sprintf("a chain takes codecs, such as Planar(), not a %s",
                   class(codec)[[1L]]), call. = FALSE)
  .Call(geozl_r_chain_check, .fields(chain))
  chain
}

#' @rdname geozl_chain
#' @export
Nodata <- function(value = NaN) .codec("Nodata", value = .nodata(value))

#' @rdname geozl_chain
#' @export
QuantLinear <- function(max_error)
  .codec("QuantLinear", max_error = .number(max_error, "max_error"))

#' @rdname geozl_chain
#' @export
QuantLog <- function(max_error) {
  .percent(max_error)
  .codec("QuantLog", max_error = max_error)
}

#' @rdname geozl_chain
#' @export
QuantSqrt <- function(max_error, a = NULL, b = NULL) {
  max_error <- .number(max_error, "max_error")
  if (is.null(a) != is.null(b))
    stop("QuantSqrt takes both `a` and `b`, or neither", call. = FALSE)
  if (!is.null(b)) {
    a <- .number(a, "a")
    b <- .number(b, "b")
    # C fits the noise when both are 0.
    if (identical(b, 0))
      stop("`b` must be a positive number", call. = FALSE)
  }
  .codec("QuantSqrt", max_error = max_error, a = a, b = b)
}

#' @rdname geozl_chain
#' @export
Tokenize <- function() .codec("Tokenize")

#' @rdname geozl_chain
#' @export
Delta <- function(axis = 1) .codec("Delta", axis = .whole(axis, "axis"))

#' @rdname geozl_chain
#' @export
Planar <- function(axis = 2) .codec("Planar", axis = .whole(axis, "axis"))

#' @rdname geozl_chain
#' @export
Med <- function(axis = 2) .codec("Med", axis = .whole(axis, "axis"))

#' @rdname geozl_chain
#' @export
Average <- function(axis = 2) .codec("Average", axis = .whole(axis, "axis"))

#' @rdname geozl_chain
#' @export
WpStatic <- function(axis = 2) .codec("WpStatic", axis = .whole(axis, "axis"))

#' @rdname geozl_chain
#' @export
Zigzag <- function() .codec("Zigzag")

#' @rdname geozl_chain
#' @export
Transpose <- function() .codec("Transpose")

#' @rdname geozl_chain
#' @export
Entropy <- function() .codec("Entropy")

#' @rdname geozl_chain
#' @export
Zstd <- function() .codec("Zstd")

#' @rdname geozl_chain
#' @export
FieldLz <- function() .codec("FieldLz")

#' @rdname geozl_chain
#' @export
Categorical <- function() .codec("Categorical")

#' @rdname geozl_chain
#' @export
Sparse <- function() .codec("Sparse")

#' @rdname geozl_chain
#' @export
Pfor <- function() .codec("Pfor")

#' @rdname geozl_chain
#' @export
Lanes <- function() .codec("Lanes")

#' @rdname geozl_chain
#' @export
EcL1C <- function(rmse) .codec("EcL1C", rmse = .number(rmse, "rmse"))

#' @rdname geozl_chain
#' @export
EcL2A <- function(rmse) .codec("EcL2A", rmse = .number(rmse, "rmse"))

#' @rdname geozl_chain
#' @export
EcLandsatL1 <- function(rmse) .codec("EcLandsatL1", rmse = .number(rmse, "rmse"))

#' @rdname geozl_chain
#' @export
EcLandsatL2 <- function(rmse) .codec("EcLandsatL2", rmse = .number(rmse, "rmse"))

# An argument as code. A number gets the digits that it needs to read back the
# same.
.argument <- function(value) {
  if (is.character(value))
    return(dQuote(value, FALSE))
  for (digits in 15:17) {
    text <- format(value, digits = digits)
    if (identical(as.numeric(text), value))
      break
  }
  text
}

#' @export
format.geozl_codec <- function(x, ...) {
  defaults <- formals(x$name)
  args <- character()
  for (name in names(x)[-1L]) {
    if (identical(x[[name]], defaults[[name]]))
      next
    text <- .argument(x[[name]])
    # The first argument of these goes without its name.
    if (!name %in% c("value", "max_error"))
      text <- paste(name, "=", text)
    args <- c(args, text)
  }
  sprintf("%s(%s)", x$name, paste(args, collapse = ", "))
}

#' @export
print.geozl_codec <- function(x, ...) {
  cat(format(x), "\n", sep = "")
  invisible(x)
}

#' @export
format.geozl_chain <- function(x, ...)
  sprintf("geozl_chain(%s)", paste(vapply(x, format, ""), collapse = ", "))

#' @export
print.geozl_chain <- print.geozl_codec

# A geozl_codec of geozl/chain.h in each column. The value of Nodata goes as a
# number, because its bits depend on the dtype.
.fields <- function(codecs) vapply(codecs, function(codec) {
  # $a would find axis.
  field <- function(name) if (is.null(codec[[name]])) 0 else codec[[name]]
  error <- field(if (startsWith(codec$name, "Ec")) "rmse" else "max_error")
  if (is.character(error))
    error <- .percent(error)
  c(match(codec$name, .codecs, 0L) - 1, -field("axis"), error, field("a"),
    field("b"), field("value"))
}, numeric(6))

# The lossless chains that are worth a try on a tile, each a list of codecs.
.candidates <- function(full, dt, dims) {
  out <- list()
  while (!is.null(found <- .Call(geozl_r_candidate, length(out), full, dt$code,
                                 dims)))
    out[[length(out) + 1L]] <- lapply(seq_len(ncol(found)), function(i) {
      codec <- get(.codecs[[found[[1L, i]] + 1L]])
      axis <- found[[2L, i]]
      if (is.null(formals(codec)))
        codec()
      else # C counts from its last axis when negative, or from 0.
        codec(axis = if (axis < 0) -axis else length(dims) - axis)
    })
  out
}
