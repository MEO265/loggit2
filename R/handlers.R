#' Message Log Handler
#'
#' This function is identical to base R's [`message`][base::message],
#' but it includes logging of the exception message via `loggit()`.
#'
#' @param .loggit Should the condition message be added to the log?
#'   If `NA` the log level set by `set_log_level()` is used to determine if the condition should be logged.
#'
#' @inheritParams base::message
#' @inheritParams loggit
#'
#' @return Invisible `NULL`.
#'
#' @family handlers
#'
#' @examples
#' \dontrun{
#'   message("Don't say such silly things!")
#'
#'   message("Don't say such silly things!", appendLF = FALSE, echo = FALSE)
#' }
#' @export
message <- function(..., domain = NULL, appendLF = TRUE, .loggit = NA, echo = get_echo()) {
  is_condition <- ...length() == 1L && inherits(..1, "condition")
  condition <- if (is_condition) {
    ..1
  } else {
    simpleMessage(.makeMessage(..., domain = domain, appendLF = appendLF), call = sys.call())
  }
  if (isTRUE(.loggit) || (!isFALSE(.loggit) && get_log_level() >= 3L)) {
    call_options <- get_call_options()
    if (is_condition) call_options[["full_stack"]] <- FALSE
    loggit_internal(
      log_lvl = "INFO", log_msg = conditionMessage(condition), log_call = conditionCall(condition),
      echo = echo, call_options = call_options
    )
  }
  base::message(condition)
}


#' Warning Log Handler
#'
#' This function is identical to base R's [`warning`][base::warning],
#' but it includes logging of the exception message via `loggit()`.
#'
#' @inherit base::warning params return
#' @inheritParams message
#'
#' @family handlers
#'
#' @examples
#' \dontrun{
#'   warning("You may want to review that math")
#'
#'   warning("You may want to review that math", immediate = FALSE, echo = FALSE)
#' }
#'
#' @export
warning <- function(..., call. = TRUE, immediate. = FALSE, noBreaks. = FALSE,
                    domain = NULL, .loggit = NA, echo = get_echo()) {
  is_condition <- ...length() == 1L && inherits(..1, "condition")
  condition <- if (is_condition) {
    ..1
  } else {
    # Base R only omits the call when the first coerced flag is FALSE.
    call <- if (!isFALSE(as.logical(call.)[1L])) find_call()
    simpleWarning(.makeMessage(..., domain = domain), call = call)
  }
  if (isTRUE(.loggit) || (!isFALSE(.loggit) && get_log_level() >= 2L)) {
    call_options <- get_call_options()
    if (is_condition) call_options[["full_stack"]] <- FALSE
    loggit_internal(
      log_lvl = "WARN", log_msg = conditionMessage(condition), log_call = conditionCall(condition),
      echo = echo, call_options = call_options
    )
  }
  if (is_condition) {
    # Base R reports ignored display arguments when a condition is supplied.
    if (!missing(call.) || !missing(immediate.) || !missing(noBreaks.) || !missing(domain)) {
      return(base::warning(condition, call. = call.))
    }
    return(base::warning(condition))
  }

  text <- conditionMessage(condition)
  # The condition form of base::warning() ignores both display options. Only
  # the text form supports noBreaks. and a promoted warning has no line to wrap.
  # Base R coerces the first value and treats only FALSE as disabled.
  if (!isFALSE(as.logical(noBreaks.)[1L]) && getOption("warn") < 2L) {
    # Signal the original call while Base R's display options are active.
    # Muffle the outer warning so only the warning with the caller's call escapes.
    withCallingHandlers(
      base::warning(text, call. = FALSE, immediate. = immediate., noBreaks. = TRUE, domain = NA),
      warning = function(w) {
        base::warning(condition)
        invokeRestart("muffleWarning")
      }
    )
  } else {
    invisible(.Call(c_signal_warning, text, conditionCall(condition), immediate.))
  }
}

#' Stop Log Handler
#'
#' This function is identical to base R's [`stop`][base::stop],
#' but it includes logging of the exception message via `loggit()`.
#'
#' @inherit base::stop params
#' @inheritParams message
#'
#' @return No return value.
#'
#' @family handlers
#'
#' @examples
#' \dontrun{
#'   stop("This is a completely false condition")
#'
#'   stop("This is a completely false condition", echo = FALSE)
#' }
#'
#' @export
stop <- function(..., call. = TRUE, domain = NULL, .loggit = NA, echo = get_echo()) {
  is_condition <- ...length() == 1L && inherits(..1, "condition")
  error <- if (is_condition) {
    ..1
  } else {
    call <- if (!isFALSE(as.logical(call.)[1L])) find_call()
    simpleError(.makeMessage(..., domain = domain), call = call)
  }
  if (isTRUE(.loggit) || (!isFALSE(.loggit) && get_log_level() >= 1L)) {
    call_options <- get_call_options()
    if (is_condition) call_options[["full_stack"]] <- FALSE
    loggit_internal(
      log_lvl = "ERROR", log_msg = conditionMessage(error), log_call = conditionCall(error),
      echo = echo, call_options = call_options
    )
  }
  if (is_condition) base::stop(error)
  .Call(c_throw_error, conditionMessage(error), conditionCall(error))
}


#' Conditional Stop Log Handler
#'
#' This function is identical to base R's [`stopifnot`][base::stopifnot],
#' but it includes logging of the exception message via `loggit()`.
#'
#' @param ...,exprs any number of `R` expressions, which should each evaluate to (a logical vector of all) `TRUE`.
#' Use *either* `...` *or* `exprs`, the latter typically an unevaluated expression of the form
#' ```
#' {
#'   expr1
#'   expr2
#'   ....
#' }
#' ```
#' Note that e.g., positive numbers are not `TRUE`, even when they are coerced to `TRUE`, e.g., inside `if(.)` or
#' in arithmetic computations in `R`.
#' If names are provided to `...`, they will be used in lieu of the default error message.
#'
#' @inheritParams base::stopifnot
#' @inheritParams message
#'
#' @family handlers
#'
#' @examples
#' \dontrun{
#'  stopifnot("This is a completely false condition" = FALSE)
#'
#'  stopifnot(5L == 5L, "This is a completely false condition" = FALSE, echo = FALSE)
#' }
#'
#' @export
stopifnot <- function(..., exprs, exprObject, local, .loggit = NA, echo = get_echo()) {
  # Forward the original expressions so base R can evaluate them one at a time.
  caller <- sys.parent()
  original <- sys.call()
  stop_call <- match.call()
  stop_call[[1L]] <- quote(base::stopifnot)
  if (!missing(.loggit)) stop_call[[".loggit"]] <- NULL
  if (!missing(echo)) stop_call[["echo"]] <- NULL

  # A calling handler sees the error before R unwinds the failing argument.
  # Only direct failures need a restart to remove the wrapper's evaluation frames.
  error <- withRestarts(
    withCallingHandlers(eval(stop_call, parent.frame()), error = function(e) {
      direct <- identical(conditionCall(e), stop_call)
      if (direct) e[["call"]] <- original
      if (isTRUE(.loggit) || (!isFALSE(.loggit) && get_log_level() >= 1L)) {
        loggit_internal(log_lvl = "ERROR", log_msg = conditionMessage(e), log_call = conditionCall(e), echo = echo)
      }
      if (direct || identical(conditionCall(e), sys.call(caller))) invokeRestart("loggit2_assertion", e)
    }),
    loggit2_assertion = identity
  )
  if (is.null(error)) return(invisible(NULL))
  # Rf_errorcall only carries a message and a call. Preserve richer errors intact.
  if (!identical(class(error), c("simpleError", "error", "condition")) ||
        !identical(names(error), c("message", "call")) ||
        nchar(conditionMessage(error), type = "bytes") >= 8190L) {
    base::stop(error)
  }
  .Call(c_throw_error, conditionMessage(error), conditionCall(error))
}
