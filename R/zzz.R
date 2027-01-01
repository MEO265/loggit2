#' Initialize logging options when the package is loaded.
#'
#' @param libname The library containing the package.
#' @param pkgname The package name.
#' @return Invisibly returns the result of the last setup call.
#' @noRd
.onLoad <- function(libname, pkgname) {
  setup_echo()
  setup_log_level()
  setup_logfile()
  setup_timestamp_format()
  setup_call_options()
}
