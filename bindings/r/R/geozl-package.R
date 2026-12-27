#' geozl: Geospatial Codec Extensions for 'OpenZL'
#'
#' R bindings to libgeozl, the geospatial codec extensions for OpenZL.
#' [geozl_chain()] lists the codecs that a tile goes through,
#' [geozl_compress()] runs them and [geozl_decompress()] reads the tile back.
#' [geozl_profile()] tries the usual chains on a tile.
#'
#' @author Cesar Aybar \email{cesar@asterisk.coop}
#' @keywords internal
#' @useDynLib geozl, .registration = TRUE
"_PACKAGE"
