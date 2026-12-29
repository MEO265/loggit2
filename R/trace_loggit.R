#' Log Function Calls
#'
#' Register DEBUG log entries at the beginning and/or end of subsequent calls to
#' a function using [base::trace()].
#'
#' @param fun A function reference, such as `utils::write.table` or `my_function`.
#'   Character names are not supported. Bare names are looked up in `where`.
#'   Qualified names use the namespace resolution of [base::trace()].
#' @param message An entry message template, or `NULL` to disable entry logging.
#'   Placeholders such as `{file}` must name explicit formal arguments of `fun`.
#'   The `...` argument and expressions such as `{nrow(x)}` are not supported.
#' @param exit An exit message template, or `NULL` to disable exit logging.
#'   The only supported placeholder is `{returnValue}`.
#' @param where Where to look for the function, as in [base::trace()].
#'
#' @details
#' Templates consist of literal text and placeholders. Double braces (`{{` and
#' `}}`) produce literal braces. Surrounding whitespace in placeholders is ignored.
#' Templates are checked before tracing is installed. At least one template must
#' be supplied.
#'
#' Referenced arguments are evaluated on entry, including their default values.
#' Omitted arguments with no default are shown as `"<missing>"`. Values that
#' cannot be converted to character are shown by type, e.g. `"<environment>"`.
#' Unreferenced arguments are not evaluated by the tracer. Vectors are collapsed
#' with `", "`, and `NULL` is rendered as `"NULL"`. On exit, `{returnValue}` is
#' obtained from [base::returnValue()]; it is rendered as `"<unavailable>"` when
#' no return value is available, for example after an error.
#'
#' Entries use the current `loggit()` configuration with `echo = FALSE`. When the
#' current log level excludes DEBUG, templates and argument values are not
#' evaluated. Local settings of [with_loggit()] do not apply to these direct
#' `loggit()` calls.
#'
#' The restrictions of `trace()` also apply: tracing replaces an existing trace,
#' and cleanup removes only the trace installed by this registration.
#' An `on.exit()` call with `add = FALSE` in the target function can replace
#' the exit hook. Only calls
#' through the traced binding are affected; previously saved function copies are
#' unchanged. Entry logs record attempted calls, including calls that later fail.
#' Trace expressions do not recursively trigger other tracers.
#'
#' Functions such as `utils::write.csv()` expose only `...`, so their entry
#' templates cannot contain argument placeholders. Trace `utils::write.table()`
#' to log the actual `file` argument used by `write.csv()` and `write.csv2()`.
#'
#' @return Invisibly, a function with no arguments that removes the trace.
#'
#' @examples
#' \dontrun{
#' set_log_level("DEBUG")
#' double_value <- function(x) x * 2
#' stop_trace <- trace_loggit(
#'   double_value,
#'   message = "Start: x={x}",
#'   exit = "End: result={returnValue}"
#' )
#' double_value(21)
#' stop_trace()
#'
#' stop_writes <- trace_loggit(
#'   utils::write.table,
#'   message = "Writing to {file}; append={append}"
#' )
#' utils::write.csv(iris, file = tempfile(fileext = ".csv"))
#' stop_writes()
#' }
#' @export
trace_loggit <- function(fun, message = NULL, exit = NULL, where = topenv(parent.frame())) {
  caller <- parent.frame()
  force(where)
  reference <- substitute(fun)
  # With a symbol, trace() can take the definition from the caller but install
  # it in another environment. Resolve the name in the same place for both.
  lookup <- if (is.function(where)) environment(where) else where
  if (is.symbol(reference) && is.environment(lookup)) {
    reference <- as.character(reference)
    resolve <- function() get0(reference, envir = lookup, mode = "function")
  } else {
    resolve <- function() eval(reference, envir = caller)
  }
  target <- resolve()
  if (!is.function(target)) {
    base::stop("Expected a function reference, not a name.", call. = FALSE)
  }
  if (is.null(message) && is.null(exit)) {
    base::stop("Supply at least one of 'message' or 'exit'.", call. = FALSE)
  }

  args <- formals(target)
  required <- names(args)[vapply(args, identical, logical(1L), y = quote(expr = ))]
  entry_formatter <- compile_log_message(message, setdiff(names(args), "..."), "message", required)
  exit_formatter <- compile_log_message(exit, "returnValue", "exit")

  entry_tracer <- if (!is.null(entry_formatter)) substitute(
    if (LEVEL() >= 4L) LOGGER("DEBUG", FORMAT(base::environment()), echo = FALSE),
    list(LEVEL = get_log_level, LOGGER = loggit, FORMAT = entry_formatter)
  )
  exit_tracer <- if (!is.null(exit_formatter)) substitute(
    if (LEVEL() >= 4L) LOGGER(
      "DEBUG", FORMAT(base::list(returnValue = base::returnValue(default = "<unavailable>"))), echo = FALSE
    ),
    list(LEVEL = get_log_level, LOGGER = loggit, FORMAT = exit_formatter)
  )

  trace_call <- substitute(
    base::trace(FUN, tracer = quote(ENTRY), exit = quote(EXIT), where = WHERE, print = FALSE),
    list(FUN = reference, ENTRY = entry_tracer, EXIT = exit_tracer, WHERE = where)
  )
  untrace_call <- substitute(
    base::untrace(FUN, where = WHERE),
    list(FUN = reference, WHERE = where)
  )
  eval(trace_call, envir = caller)
  state <- new.env(parent = emptyenv())
  state$traced <- resolve()

  invisible(function() {
    if (!is.null(state$traced) && identical(resolve(), state$traced)) {
      eval(untrace_call, envir = caller)
    }
    state$traced <- NULL
    invisible(NULL)
  })
}

compile_log_message <- function(template, allowed, argument, required = character()) {
  if (is.null(template)) return(NULL)
  if (!is.character(template) || length(template) != 1L || is.na(template)) {
    base::stop("'", argument, "' must be a single, non-missing character string or NULL.", call. = FALSE)
  }

  parts <- regmatches(template, gregexpr("\\{\\{|\\}\\}|\\{[^{}]*\\}|[^{}]+|[{}]", template, perl = TRUE))[[1L]]
  if (any(parts %in% c("{", "}"))) {
    base::stop("Unmatched brace in '", argument, "' template.", call. = FALSE)
  }
  slots <- startsWith(parts, "{") & parts != "{{"
  fields <- trimws(substring(parts[slots], 2L, nchar(parts[slots]) - 1L))
  unknown <- setdiff(fields, allowed)
  if (length(unknown) > 0L) {
    base::stop("Invalid placeholders in '", argument, "': ", toString(unknown), call. = FALSE)
  }

  parts[parts == "{{"] <- "{"
  parts[parts == "}}"] <- "}"

  function(values) {
    result <- parts
    formatted <- vapply(unique(fields), function(name) {
      if (name %in% required && eval(as.call(list(base::missing, name)), envir = values)) return("<missing>")
      value <- if (is.environment(values)) get(name, envir = values, inherits = FALSE) else values[[name]]
      if (is.null(value)) return("NULL")
      tryCatch(toString(as.character(value)), error = function(e) paste0("<", typeof(value), ">"))
    }, character(1L))
    result[slots] <- formatted[fields]
    paste(result, collapse = "")
  }
}
