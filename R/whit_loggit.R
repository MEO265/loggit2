#' Log any expressions
#'
#' Log code without having to explicitly use the `loggit2` handlers.
#' This is particularly useful for code that cannot be customized, e.g. from third-party packages.
#'
#' @param exp An `expression` to evaluate.
#' @param log_level The log level to use. At `"NONE"`, the expression runs without opening a log file.
#' @inheritParams loggit
#'
#' @details If `loggit2` handlers are already used in the expression, this can lead to conditions being logged
#' twice (in the same or different files).
#'
#' @return The result of the expression.
#'
#' @examples
#' \dontrun{
#'  x <- with_loggit(5L + 5L)
#'
#'  with_loggit(base::message("Test log message"))
#'
#'  with_loggit(base::warning("Test log message"), echo = FALSE, logfile = "my_log.log")
#'
#'  x <- with_loggit({
#'     y <- 5L
#'     base::message("Test log message")
#'     base::warning("Test log message")
#'     1L + y
#'  })
#' }
#'
#' @export
with_loggit <- function(exp, logfile = get_logfile(), echo = get_echo(), log_level = get_log_level()) {
  log_level <- convert_lvl_input(log_level)
  if (log_level == 0L) return(exp)
  log_error <- log_level >= 1L
  log_warn <- log_level >= 2L
  log_info <- log_level >= 3L

  exists_on_start <- file.exists(logfile)
  log_con <- open_log_file(logfile, "a")
  if (is.null(log_con)) return(exp)
  if (!exists_on_start) logfile <- normalizePath(logfile, winslash = "/", mustWork = FALSE)
  on.exit({
    if (tryCatch(isOpen(log_con), error = function(e) FALSE)) close(log_con)
    if (!exists_on_start && isTRUE(file.size(logfile) == 0L)) file.remove(logfile)
  }, add = TRUE, after = FALSE)


  withCallingHandlers(
    exp,
    error = function(e) {
      if (log_error) {
        loggit_internal(
          log_lvl = "ERROR", log_msg = conditionMessage(e), log_call = conditionCall(e), echo = echo, logfile = log_con
        )
      }
    },
    warning = function(w) {
      if (log_warn) {
        loggit_internal(
          log_lvl = "WARN", log_msg = conditionMessage(w), log_call = conditionCall(w), echo = echo, logfile = log_con
        )
      }
    },
    message = function(m) {
      if (log_info) {
        loggit_internal(
          log_lvl = "INFO", log_msg = conditionMessage(m), log_call = conditionCall(m), echo = echo, logfile = log_con
        )
      }
    }
  )
}
