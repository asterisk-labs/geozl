.mbps <- function(bytes, seconds) ifelse(seconds <= 0, Inf, bytes / seconds / 1e6)

# Order-0 entropy of the bytes, in bits per byte.
.order0_bits <- function(bytes) {
  if (length(bytes) == 0L)
    return(0)
  p <- tabulate(as.integer(bytes) + 1L, 256L) / length(bytes)
  p <- p[p > 0]
  -sum(p * log2(p))
}

# The quantizer that `error` asks for, or nothing for a lossless profile.
.quantizer <- function(error) {
  if (inherits(error, "geozl_codec") && startsWith(error$name, "Quant"))
    return(list(error))
  if (is.character(error))
    return(list(QuantLog(error)))
  if (is.null(error) || identical(.number(error, "error"), 0))
    return(NULL)
  list(QuantLinear(error))
}

#' Try the chains that suit a tile
#'
#' Compresses and decompresses `x` with each chain and sorts them by compression
#' ratio. By default it tries the usual endings, alone and after [Planar()], from
#' the row above and from the previous band. A vector gets [Delta()] in its place.
#' A chain that cannot take the tile is left out. When none can, the first reason
#' stops with `geozl_profile failed`, as [geozl_compress()] would.
#'
#' @inheritParams geozl_compress
#' @param full `TRUE` tries the other predictors too.
#' @param error Puts a quantizer in front of every chain. A number is
#'   [QuantLinear()], a text such as `"1%"` is [QuantLog()], and any of the three
#'   quantizers can be given as it is. `NULL` and 0 are lossless.
#' @param nodata Puts [Nodata()] with this value before that.
#' @param reps Round trips per chain, from 1 to 2147483647; the best time is
#'   kept.
#' @param verify Whether to check checksums while timing decode. The frames
#'   carry checksums either way.
#' @return A data frame with a row for each chain and the columns `chain`,
#'   `bytes`, `ratio`, `encode_mbps`, `decode_mbps`, `shannon_pct` and `gpu`.
#'   `chain` is a list, so the best one is `rows$chain[[1]]`, ready for
#'   [geozl_compress()]. `shannon_pct` is the order-0 entropy bound as a
#'   percentage of the frame size, and `gpu` says whether GeoZL can decode the
#'   frame on a GPU. The attributes `dims`, `dtype`, `raw_bytes`, `reps` and
#'   `front`, the codecs of `nodata` and `error`, keep the input and settings.
#' @examples
#' tile <- outer(1:64, 1:64, function(x, y) 1000 + 3 * x + 2 * y)
#' rows <- geozl_profile(tile, dtype = "uint16", reps = 1)
#' rows
#' frame <- geozl_compress(tile, rows$chain[[1]], "uint16")
#' @export
geozl_profile <- function(x, full = FALSE, error = NULL, nodata = NULL,
                          reps = 5L, verify = FALSE, dtype = NULL) {
  if (!isTRUE(full) && !isFALSE(full))
    stop("`full` must be TRUE or FALSE", call. = FALSE)
  if (!isTRUE(verify) && !isFALSE(verify))
    stop("`verify` must be TRUE or FALSE", call. = FALSE)
  reps <- .whole(reps, "reps")
  front <- c(if (!is.null(nodata)) list(Nodata(nodata)), .quantizer(error))
  dt <- .dtype(dtype, x)
  tile <- .tile(x, dt, front)
  raw_bytes <- length(tile$bytes)
  ideal <- raw_bytes * .order0_bits(tile$bytes) / 8

  chains <- lapply(.candidates(full, dt, tile$dims), function(candidate)
    do.call(geozl_chain, c(front, candidate)))
  runs <- lapply(chains, function(chain)
    .Call(geozl_r_bench, tile$bytes, tile$dims, dt$code, .fields(chain), reps,
          verify))
  failed <- vapply(runs, inherits, NA, what = "condition")
  if (all(failed)) {
    failure <- runs[[1L]]
    failure$message <- paste("geozl_profile failed:", conditionMessage(failure))
    stop(failure)
  }
  runs <- do.call(rbind, runs[!failed])
  bytes <- runs[, 1L]
  out <- data.frame(chain = I(chains[!failed]), bytes = bytes,
                    ratio = raw_bytes / bytes,
                    encode_mbps = .mbps(raw_bytes, runs[, 2L]),
                    decode_mbps = .mbps(raw_bytes, runs[, 3L]),
                    shannon_pct = 100 * ideal / bytes, gpu = runs[, 4L] != 0)
  out <- out[order(-out$ratio), ]
  rownames(out) <- NULL
  structure(out, dims = tile$dims, dtype = dt$name, raw_bytes = raw_bytes,
            reps = reps, front = front,
            class = c("geozl_profile", "data.frame"))
}

#' @export
print.geozl_profile <- function(x, ...) {
  if (!all(c("chain", "ratio", "encode_mbps", "decode_mbps", "shannon_pct",
             "gpu") %in% names(x))) {
    rows <- as.data.frame(x)
    if ("chain" %in% names(x))
      rows$chain <- vapply(x$chain, format, "")
    print(rows, ...)
    return(invisible(x))
  }
  # subset() drops the attributes, and the table is right without them.
  d <- attr(x, "dims")
  if (!is.null(d)) {
    axes <- switch(as.character(length(d)), "1" = "samples",
                   "2" = "columns, rows", "3" = "columns, rows, bands",
                   "columns, rows, bands, ...")
    reps <- attr(x, "reps")
    cat("input\n")
    cat(sprintf("  dim      c(%s)  [%s]\n", paste(d, collapse = ", "), axes))
    cat(sprintf("  dtype    %s  [%d bytes/sample]\n", attr(x, "dtype"),
                .dtype(attr(x, "dtype"))$itemsize))
    cat(sprintf("  raw      %.2f MB\n", attr(x, "raw_bytes") / 1e6))
    cat(sprintf("  profile  %s\n\n",
                paste(format(reps), if (reps == 1) "rep" else "reps")))
  }
  if (nrow(x) == 0L) {
    cat("no rows\n")
    return(invisible(x))
  }
  # rbind() keeps the `front` of the first profile, even if later rows differ.
  front <- vapply(attr(x, "front"), format, "")
  chains <- lapply(x$chain, function(chain) vapply(chain, format, ""))
  common <- vapply(chains, function(codecs)
    identical(codecs[seq_along(front)], front), NA)
  if (!all(common))
    front <- character()
  names <- vapply(chains, function(codecs)
    paste(codecs[seq_along(codecs) > length(front)], collapse = ", "), "")
  title <- if (length(front))
    sprintf("chain  %s, ...", paste(front, collapse = ", ")) else "chain"
  width <- max(nchar(c(title, names)))
  cat(sprintf("%-*s %6s %9s %9s %6s %4s\n", width, title, "ratio", "enc MB/s",
              "dec MB/s", "shan%", "gpu"))
  cat(sub(" +$", "", sprintf("%-*s %6.2f %9.1f %9.1f %6.0f %4s", width, names,
                             x$ratio, x$encode_mbps, x$decode_mbps,
                             x$shannon_pct, ifelse(x$gpu, "yes", ""))),
      sep = "\n")
  invisible(x)
}
