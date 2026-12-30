#' Resolve the log file path used for locking
#'
#' Resolve the parent directory even before the log file exists.
#' For an existing file, resolve the target as well so that a symbolic link
#' and its target use the same `.lock` file.
#'
#' @param logfile A single non-empty path to a log file.
#'
#' @details The parent directory must exist. A dangling symbolic link raises
#' an error because creating its target could change the lock path. Keep
#' symbolic links stable while the log is in use.
#'
#' @return An absolute path to the log file. This function creates no files.
#'
#' @keywords internal
normalize_logfile <- function(logfile) {
  base::stopifnot("logfile must be a non-empty path" =
                    is.character(logfile) && length(logfile) == 1L &&
                    !is.na(logfile) && nzchar(logfile))
  logfile <- path.expand(logfile)
  parent <- normalizePath(dirname(logfile), winslash = "/", mustWork = TRUE)
  target <- file.path(parent, basename(logfile))
  # Windows file.exists() can report a dangling link as existing.
  .Call(c_check_log_alias, target)
  if (file.exists(target)) {
    target <- normalizePath(target, winslash = "/", mustWork = TRUE)
  }
  target
}

#' Evaluate a file operation under an optional exclusive lock
#'
#' When [get_safe_multi_process()] is `FALSE`, evaluate `code` directly.
#' Otherwise, wait for an exclusive lock on the first byte of the persistent
#' `.lock` file before evaluating `code`.
#'
#' @param logfile A log file path or a file connection opened with an absolute
#'   path. For a connection, its description supplies the path.
#' @param code An expression to evaluate in the caller's environment. Keep
#'   unrelated work such as JSON formatting and parsing outside the lock.
#' @param lockfile Optional precomputed lock path for `logfile`. By default,
#'   append `.lock` to the path returned by [normalize_logfile()].
#'
#' @details Nested lock acquisitions in the same process raise an error,
#' even for different log files. Tracing is suspended during acquisition,
#' file access and release to prevent traced I/O functions from logging
#' recursively. The previous tracing state is restored on exit.
#'
#' Native cleanup handles interrupted or failed acquisition. If `code`
#' raises an error or is interrupted, exit cleanup attempts to release the
#' lock and preserves the original condition. On normal completion, errors
#' during release propagate to the caller.
#'
#' @return The value of `code`.
#'
#' @keywords internal
with_log_lock <- function(logfile, code, lockfile = NULL) {
  if (!get_safe_multi_process()) return(force(code))
  if (is.null(lockfile)) {
    if (inherits(logfile, "file")) logfile <- summary(logfile)$description
    lockfile <- paste0(normalize_logfile(logfile), ".lock")
  }
  # The token owns no OS resource until cleanup is registered and acquisition starts.
  lock <- .Call(c_new_log_lock, lockfile)
  # Fallback cleanup must not replace the original error or interrupt.
  on.exit(tryCatch(.Call(c_unlock_log, lock), error = function(e) NULL), add = TRUE)
  # A trace on write(), cat() or readLines() can itself log. Run only the
  # locked I/O without tracing and restore the caller's state after unlocking.
  tracing <- tracingState()
  on.exit(tracingState(tracing), add = TRUE, after = TRUE)
  tracingState(FALSE)
  .Call(c_lock_log, lock)
  result <- force(code)
  .Call(c_unlock_log, lock)
  result
}
