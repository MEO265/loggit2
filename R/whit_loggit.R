#' Log any expressions
#'
#' Log code without having to explicitly use the `loggit2` handlers.
#' This is particularly useful for code that cannot be customized, e.g. from third-party packages.
#'
#' @param exp An `expression` to evaluate.
#' @param log_level The log level to use.
#' @param logfile Path of log file to write to.
#' @inheritParams loggit
#'
#' @details If `loggit2` handlers are already used in the expression, this can lead to conditions being logged
#' twice (in the same or different files).
#' By default the connection opens before `exp` runs. A newly created log
#' is removed if it remains empty. With process locking enabled, the first
#' logged condition opens the connection. Opening, writing and closing each
#' take the lock separately. Evaluating `exp` does not hold it.
#' Conditions raised inside a locked log operation propagate unchanged.
#' The handler skips logging them to avoid recursively acquiring a lock.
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
  log_error <- log_level >= 1L
  log_warn <- log_level >= 2L
  log_info <- log_level >= 3L

  lockfile <- NULL
  remove_empty <- FALSE
  connection <- new.env(parent = emptyenv())
  if (get_safe_multi_process()) {
    logfile <- normalize_logfile(logfile)
    lockfile <- paste0(logfile, ".lock")
  } else {
    # Keep the original eager open and error timing for single-process use.
    remove_empty <- !file.exists(logfile)
    connection$con <- file(logfile, open = "a")
    if (remove_empty) logfile <- normalizePath(logfile, winslash = "/", mustWork = FALSE)
  }
  on.exit({
    if (!is.null(connection$con)) {
      tryCatch(with_log_lock(logfile, close(connection$con), lockfile = lockfile), error = function(e) NULL)
    }
    if (remove_empty && isTRUE(file.size(logfile) == 0L)) file.remove(logfile)
  }, add = TRUE)
  # Never delete an empty shared file that another process might already use.
  get_log_con <- function() {
    if (is.null(connection$con)) {
      with_log_lock(logfile, connection$con <- file(logfile, open = "a"), lockfile = lockfile)
    }
    connection$con
  }

  # Closing the connection explicitly lets close errors reach the caller.
  # Returning the saved value alone would make even invisible results print.
  result <- withVisible(withCallingHandlers(
    exp,
    error = function(e) {
      if (log_error && !.Call(c_log_lock_active)) {
        loggit_internal(
          log_lvl = "ERROR", log_msg = conditionMessage(e), log_call = conditionCall(e),
          echo = echo, logfile = get_log_con(), lockfile = lockfile
        )
      }
    },
    warning = function(w) {
      if (log_warn && !.Call(c_log_lock_active)) {
        loggit_internal(
          log_lvl = "WARN", log_msg = conditionMessage(w), log_call = conditionCall(w),
          echo = echo, logfile = get_log_con(), lockfile = lockfile
        )
      }
    },
    message = function(m) {
      if (log_info && !.Call(c_log_lock_active)) {
        loggit_internal(
          log_lvl = "INFO", log_msg = conditionMessage(m), log_call = conditionCall(m),
          echo = echo, logfile = get_log_con(), lockfile = lockfile
        )
      }
    }
  ))
  if (!is.null(connection$con)) {
    with_log_lock(logfile, close(connection$con), lockfile = lockfile)
    connection$con <- NULL
  }
  if (result$visible) result$value else invisible(result$value)
}
