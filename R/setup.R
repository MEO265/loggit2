# Read the startup default once. The setter only changes this R session.
setup_safe_multi_process <- function() {
  setting <- trimws(Sys.getenv("SAFE_MULTI_PROCESS_LOGGIT2"))
  enabled <- isTRUE(as.logical(setting))
  set_safe_multi_process(enabled, confirm = FALSE)
  if (!enabled && is_parallel_worker()) {
    base::warning(
      "loggit2 loaded in a parallel worker with file locking disabled. ",
      "If processes share a local log, set SAFE_MULTI_PROCESS_LOGGIT2=TRUE ",
      "before loading loggit2 and starting workers.",
      call. = FALSE
    )
  }
}

# parallel has no public worker predicate. Check the fork flag where available
# and the actual worker loop on the stack, without loading parallel ourselves.
is_parallel_worker <- function() {
  if (!"parallel" %in% loadedNamespaces()) return(FALSE)
  ns <- asNamespace("parallel")
  is_child <- ns[["isChild"]]
  if (is.function(is_child) && isTRUE(is_child())) return(TRUE)

  worker_loop <- ns[["workLoop"]]
  if (!is.function(worker_loop)) return(FALSE)
  for (i in seq_len(sys.nframe())) {
    if (identical(sys.function(i), worker_loop)) return(TRUE)
  }
  FALSE
}

#' Set up the logfile for the application
#'
#' This function retrieves the logfile path from the environment variable "FILE_LOGGIT2".
#' If the environment variable is set, it will be used as the logfile path.
#' If the environment variable is not set, the logfile path will be set to the default value.
#'
#' @inherit set_logfile return
#'
#' @keywords internal
setup_logfile <- function() {
  logfile <- Sys.getenv(x = "FILE_LOGGIT2", unset = "")
  call_arg <- list(confirm = FALSE, create = FALSE)
  if (nzchar(logfile)) call_arg <- c(logfile = logfile, call_arg)
  do.call(set_logfile, call_arg)
}

#' Set up the timestamp format for the application
#'
#' This function retrieves the timestamp format from the environment variable "TIMESTAMP_LOGGIT2".
#' If the environment variable is set, it will be used as the timestamp format.
#' If the environment variable is not set, the timestamp format will be set to the default value.
#'
#' @inherit set_timestamp_format return
#'
#' @keywords internal
setup_timestamp_format <- function() {
  ts_format <- Sys.getenv(x = "TIMESTAMP_LOGGIT2", unset = "")
  call_arg <- list(confirm = FALSE)
  if (nzchar(ts_format)) call_arg <- c(ts_format = ts_format, call_arg)
  do.call(set_timestamp_format, call_arg)
}

#' Set up the echo for the application
#'
#' This function retrieves the echo setting from the environment variable "ECHO_LOGGIT2".
#' If the environment variable is set, it will be used as the echo setting.
#' If the environment variable is not set, the echo setting will be set to the default value.
#'
#' @details The environment variable must be set to one of: "TRUE" or "FALSE".
#'
#' @inherit set_echo return
#'
#' @keywords internal
setup_echo <- function() {
  echo <- Sys.getenv(x = "ECHO_LOGGIT2", unset = "")
  call_arg <- list(confirm = FALSE)
  if (nzchar(echo)) {
    echo <- as.logical(echo)
    if (!is.na(echo)) call_arg <- c(echo = echo, call_arg)
  }
  do.call(set_echo, call_arg)
}

#' Set up the log level for the application
#'
#' This function retrieves the log level from the environment variable "LEVEL_LOGGIT2".
#' If the environment variable is set, it will be used as the log level.
#' If the environment variable is not set, the log level will be set to the default value.
#'
#' @details The environment variable must be set to one of: "DEBUG", "INFO", "WARN", "ERROR" or "NONE".
#'
#' @inherit set_log_level return
#'
#' @keywords internal
setup_log_level <- function() {
  log_level <- Sys.getenv(x = "LEVEL_LOGGIT2", unset = "")
  call_arg <- list(confirm = FALSE)
  if (nzchar(log_level)) {
    log_level <- tryCatch({
      convert_lvl_input(log_level)
    }, error = function(e) {
      NULL
    })
    call_arg <- c(level = log_level, call_arg)
  }
  do.call(set_log_level, call_arg)
}

#' Set up the call options for the application
#'
#' This function sets the call options for the application.
#'
#' @inherit set_call_options return
#'
#' @keywords internal
setup_call_options <- function() {
  set_call_options(log_call = FALSE, full_stack = FALSE, confirm = FALSE)
}
