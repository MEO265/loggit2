test_that("message works as it does in base R", {
  # message works as in base R (with echo = TRUE)
  expect_identical_message(message(), base::message())
  expect_identical_message(message("this is a message test"), base::message("this is a message test"))
  expect_identical_message(message("this", "is a", "message test"), base::message("this", "is a", "message test"))
  expect_identical_message(message("Some numbers", 3L, 1:5, "!"), base::message("Some numbers", 3L, 1:5, "!"))

  # message works as in base R (with echo = FALSE)
  expect_identical_message(message(echo = FALSE), base::message(), ignore_call = TRUE)
  expect_identical_message(
    message("this is a message test", echo = FALSE),
    base::message("this is a message test"),
    ignore_call = TRUE
  )
  expect_identical_message(
    message("this", "is a", "message test", echo = FALSE),
    base::message("this", "is a", "message test"),
    ignore_call = TRUE
  )
  expect_identical_message(
    message("Some numbers", c(3.12, 1L, 2L), 1:5, "!", echo = FALSE),
    base::message("Some numbers", c(3.12, 1L, 2L), 1:5, "!"),
    ignore_call = TRUE
  )

  # Multiple args are concatenated
  # Test looks different to get around the message() call
  expect_output(suppressMessages(message("this should be ", "concatenated ", "in the log")))
  expect_silent(suppressMessages(message("this should be ", "concatenated ", "in the log", echo = FALSE)))
  logdata <- read_logs()
  logdata <- logdata[nrow(logdata),]
  expect_identical(logdata[["log_lvl"]], "INFO")
  expect_identical(logdata[["log_msg"]], "this should be concatenated in the log\n")

  # Condition is accepted as input
  sm <- simpleMessage(message = "Test message", call = str2lang("base::print(x)"))
  expect_identical_message(message(sm), base::message(sm))
})

cleanup()

test_that("warning works as it does in base R", {
  # warning works as in base R (with echo = TRUE)
  expect_identical_warning(warning(), base::warning())
  expect_identical_warning(warning("this is a warning test"), base::warning("this is a warning test"))
  expect_identical_warning(warning("this", "is a", "warning test"), base::warning("this", "is a", "warning test"))
  expect_identical_warning(warning("Some numbers", 3L, 1:5, "!"), base::warning("Some numbers", 3L, 1:5, "!"))

  # warning works as in base R (with echo = FALSE)
  expect_identical_warning(warning(echo = FALSE), base::warning())
  expect_identical_warning(warning("this is a warning test", echo = FALSE), base::warning("this is a warning test"))
  expect_identical_warning(
    warning("this", "is a", "warning test", echo = FALSE),
    base::warning("this", "is a", "warning test")
  )
  expect_identical_warning(
    warning("Some numbers", c(3.12, 1L, 2L), 1:5, "!", echo = FALSE),
    base::warning("Some numbers", c(3.12, 1L, 2L), 1:5, "!")
  )

  # Multiple args are concatenated
  # Test looks different to get around the warning() call
  expect_output(suppressWarnings(warning("this should be ", "concatenated ", "in the log")))
  expect_silent(suppressWarnings(warning("this should be ", "concatenated ", "in the log", echo = FALSE)))
  logdata <- read_logs()
  logdata <- logdata[nrow(logdata),]
  expect_identical(logdata[["log_lvl"]], "WARN")
  expect_identical(logdata[["log_msg"]], "this should be concatenated in the log")

  # Condition is accepted as input
  sw <- simpleWarning(message = "Test message", call = str2lang("base::print(x)"))
  expect_identical_warning(warning(sw), base::warning(sw))
})

cleanup()


test_that("stop works as it does in base R", {
  # stop works as in base R (with echo = TRUE)
  expect_identical_error(stop(), base::stop())
  expect_identical_error(stop("this is a stop test"), base::stop("this is a stop test"))
  expect_identical_error(stop("this", "is a", "stop test"), base::stop("this", "is a", "stop test"))
  expect_identical_error(stop("Some numbers", 3L, 1:5, "!"), base::stop("Some numbers", 3L, 1:5, "!"))

  # stop works as in base R (with echo = FALSE)
  expect_identical_error(stop(echo = FALSE), base::stop())
  expect_identical_error(stop("this is a stop test", echo = FALSE), base::stop("this is a stop test"))
  expect_identical_error(stop("this", "is a", "stop test", echo = FALSE), base::stop("this", "is a", "stop test"))
  expect_identical_error(
    stop("Some numbers", c(3.12, 1L, 2L), 1:5, "!", echo = FALSE),
    base::stop("Some numbers", c(3.12, 1L, 2L), 1:5, "!")
  )

  # Multiple args are concatenated
  # Test looks different to get around the stop() call
  expect_output(try(stop("this should be ", "concatenated ", "in the log"), silent = TRUE))
  expect_silent(try(stop("this should be ", "concatenated ", "in the log", echo = FALSE), silent = TRUE))
  logdata <- read_logs()
  logdata <- logdata[nrow(logdata),]
  expect_identical(logdata[["log_lvl"]], "ERROR")
  expect_identical(logdata[["log_msg"]], "this should be concatenated in the log")

  # Condition is accepted as input
  se <- simpleError(message = "Test message", call = str2lang("base::print(x)"))
  expect_identical_error(stop(se), base::stop(se))
})

cleanup()

test_that("stopifnot", {
  # stopifnot works as in base R (with echo = TRUE)
  expect_no_error(stopifnot())
  expect_identical_error(stopifnot(FALSE), base::stopifnot(FALSE))
  f <- function(x, ...) x
  expect_identical_error(stopifnot(f(x = FALSE)), base::stopifnot(f(x = FALSE)))
  g <- function() f(FALSE)
  expect_identical_error(stopifnot(4L == 4L, g()), base::stopifnot(4L == 4L, g()))
  expect_identical_error(stopifnot(4L == 4L, Test = g()), base::stopifnot(4L == 4L, Test = g()))
  expect_identical_error(stopifnot(exprs = { TRUE; FALSE }), base::stopifnot(exprs = { TRUE; FALSE }))
  expect_identical_error(stopifnot(exprObject = { TRUE; FALSE }), base::stopifnot(exprObject = { TRUE; FALSE }))
  expect_no_error(stopifnot(TRUE, 3L == 3L))

  # stopifnot works as in base R (with echo = FALSE)
  expect_no_error(stopifnot(echo = FALSE))
  expect_identical_error(stopifnot(FALSE, echo = FALSE), base::stopifnot(FALSE))
  f <- function(x, ...) x
  expect_identical_error(stopifnot(f(x = FALSE), echo = FALSE), base::stopifnot(f(x = FALSE)))
  g <- function() f(FALSE)
  expect_identical_error(stopifnot(4L == 4L, g(), echo = FALSE), base::stopifnot(4L == 4L, g()))
  expect_identical_error(stopifnot(4L == 4L, "A Test" = g(), echo = FALSE), base::stopifnot(4L == 4L, "A Test" = g()))
  expect_identical_error(stopifnot(exprs = { TRUE; FALSE }, echo = FALSE), base::stopifnot(exprs = { TRUE; FALSE }))
  expect_identical_error(
    stopifnot(exprObject = { TRUE; FALSE }, echo = FALSE),
    base::stopifnot(exprObject = { TRUE; FALSE })
  )
  expect_no_error(stopifnot(TRUE, 3L == 3L, echo = FALSE))

  cleanup()

  # Test for logging
  expect_output(try(stopifnot("This is a stop if not error" = FALSE), silent = TRUE))
  expect_silent(try(stopifnot("Should not echo" = FALSE, echo = FALSE), silent = TRUE))
  stopifnot("Should not show" = TRUE)
  log_actual <- read_logs()
  expect_setequal(names(log_actual), c("timestamp", "log_lvl", "log_msg"))
  log_actual[["timestamp"]] <- NULL
  log_expected <- data.frame(
    log_lvl = "ERROR", log_msg = c("This is a stop if not error", "Should not echo"), stringsAsFactors = FALSE
  )
  expect_identical(log_actual, log_expected)
})

cleanup()

test_that("Test for call", {
  f <- function() warning("This is a stop error")
  expect_identical_warning(f(), base::warning(simpleWarning(message = "This is a stop error", call = str2lang("f()"))))
  f <- function() warning("This is a stop error", call. = FALSE)
  expect_identical_warning(f(), base::warning(simpleWarning(message = "This is a stop error", call = NULL)))

  f <- function() stop("This is a stop error")
  expect_identical_error(f(), base::stop(simpleError(message = "This is a stop error", call = str2lang("f()"))))
  f <- function() stop("This is a stop error", call. = FALSE)
  expect_identical_error(f(), base::stop(simpleError(message = "This is a stop error", call = NULL)))
})


cleanup()

test_that("split_ndjson error", {
  expect_error(split_ndjson(3L), "Input must be a character vector.")
})

run_handler_script <- function(lines) {
  script <- tempfile(fileext = ".R")
  on.exit(unlink(script))
  source_dir <- normalizePath(testthat::test_path("../.."), winslash = "/")
  # covr runs tests inside an installed package that also has a DESCRIPTION.
  # Only load from source when the native sources are present.
  load_package <- if (file.exists(file.path(source_dir, "src", "register.cpp"))) {
    sprintf("pkgload::load_all(%s, quiet = TRUE, recompile = FALSE)", deparse(source_dir))
  } else {
    sprintf("library(loggit2, lib.loc = %s)", deparse(dirname(find.package("loggit2"))))
  }
  writeLines(c(load_package, "set_echo(FALSE, confirm = FALSE)", lines), script)
  suppressWarnings(system2(
    file.path(R.home("bin"), "Rscript"), c("--vanilla", shQuote(script)), stdout = TRUE, stderr = TRUE
  ))
}

test_that("warning respects immediate. for the current warning and leaves subsequent warnings alone", {
  script <- c(
    "options(warn = 0L)",
    "f <- function() {",
    "  warn('first', immediate. = TRUE)",
    "  cat('after first\\n', file = stderr())",
    "  invisible(as.numeric('invalid'))",
    "  warn('second', immediate. = FALSE, call. = FALSE)",
    "  cat('after second\\n', file = stderr())",
    "}",
    "f()"
  )
  expected <- run_handler_script(c("warn <- base::warning", script))
  actual <- run_handler_script(c("warn <- loggit2::warning", script))
  expect_null(attr(expected, "status"))
  expect_identical(actual, expected)
})

test_that("warning matches base R for every combination of warn, immediate. and noBreaks.", {
  script <- c(
    "f <- function(immediate, breaks) {",
    "  warning(strrep('word ', 25L), immediate. = immediate, noBreaks. = breaks)",
    "}",
    "run <- function(level) {",
    "  options(warn = level)",
    "  for (immediate in c(FALSE, TRUE)) {",
    "    for (breaks in c(FALSE, TRUE)) {",
    "      cat(level, immediate, breaks, '\\n', file = stderr())",
    "      result <- tryCatch(withVisible(f(immediate, breaks)), error = identity)",
    "      if (inherits(result, 'error')) print(result) else print(result$visible)",
    "    }",
    "  }",
    "}",
    sprintf("run(%dL)", -1:2)
  )
  expected <- run_handler_script(c("warning <- base::warning", script))
  actual <- run_handler_script(c("warning <- loggit2::warning", script))
  expect_null(attr(expected, "status"))
  expect_identical(actual, expected)
})

test_that("warning respects noBreaks. with and without a call", {
  script <- c(
    "options(warn = 1L)",
    "f <- function() {",
    "  text <- strrep('word ', 25L)",
    "  warn(text, noBreaks. = TRUE)",
    "  warn(text, noBreaks. = FALSE)",
    "  warn(text, noBreaks. = TRUE, call. = FALSE)",
    "  warn(text, noBreaks. = FALSE, call. = FALSE)",
    "  warn(text, noBreaks. = 1L)",
    "  warn(text, noBreaks. = NA)",
    "  warn(text, noBreaks. = 0L)",
    "  options(warn = -1L)",
    "  warn('immediate', immediate. = NA)",
    "  warn('ignored', immediate. = 0L)",
    "}",
    "f()"
  )
  expected <- run_handler_script(c("warn <- base::warning", script))
  actual <- run_handler_script(c("warn <- loggit2::warning", script))
  expect_null(attr(expected, "status"))
  expect_identical(actual, expected)
})

test_that("warnings promoted to errors retain the base R call and traceback", {
  script <- c("options(warn = 2L)", "f <- function() g()", "g <- function() warning('failed %s')", "f()")
  expected <- run_handler_script(c("warning <- base::warning", script))
  actual <- run_handler_script(c("warning <- loggit2::warning", script))
  expect_identical(attr(expected, "status"), 1L)
  expect_identical(actual, expected)
})

test_that("warning evaluates its arguments once and returns the base R value invisibly", {
  run <- function(handler) {
    state <- new.env(parent = emptyenv())
    state$count <- 0L
    value <- function(x) {
      state$count <- state$count + 1L
      x
    }
    result <- withCallingHandlers(
      withVisible(handler(value("test "), value(42L), call. = value(TRUE), immediate. = value(TRUE),
                          noBreaks. = value(TRUE), domain = value(NA))),
      warning = function(w) invokeRestart("muffleWarning")
    )
    list(result = result, count = state$count)
  }
  old <- set_echo(FALSE, confirm = FALSE)
  on.exit(set_echo(old, confirm = FALSE))
  expect_identical(run(warning), run(base::warning))
})

test_that("warning forwards condition objects intact and ignores display options as in base R", {
  condition <- warningCondition("original", class = "custom_warning", code = 42L, call = quote(f()))
  run <- function(handler) {
    output <- capture.output({
      result <- tryCatch(handler(condition, call. = FALSE, immediate. = TRUE, noBreaks. = TRUE, domain = NA),
                         warning = identity)
    }, type = "message")
    list(condition = result, output = output)
  }
  old <- set_echo(FALSE, confirm = FALSE)
  on.exit(set_echo(old, confirm = FALSE))
  expect_identical(run(warning), run(base::warning))
})

test_that("uncaught errors terminate a script without an extra wrapper in the traceback", {
  expressions <- c(
    "stop('failed %s')", "stopifnot(FALSE)",
    "stop('failed %s', .loggit = FALSE)", "stopifnot(FALSE, .loggit = FALSE)"
  )
  for (expr in expressions) {
    output <- run_handler_script(c("f <- function() g()", paste0("g <- function() ", expr), "f()", "cat('continued')"))
    expect_identical(attr(output, "status"), 1L)
    expect_false(any(grepl("continued", output, fixed = TRUE)))
    expect_true(any(grepl("g()", output, fixed = TRUE)))
    if (startsWith(expr, "stop(")) expect_true(any(grepl("failed %s", output, fixed = TRUE)))
    expect_false(any(grepl("<Anonymous>", output, fixed = TRUE)))
  }
})

test_that("stopifnot keeps the failing argument's calls in an uncaught traceback", {
  script <- c(
    "f <- function() g()",
    "g <- function() h()",
    "h <- function() base::stop('failed')",
    "run <- function() stopifnot(f())",
    "run()"
  )
  expected <- run_handler_script(c("stopifnot <- base::stopifnot", script))
  actual <- run_handler_script(c("stopifnot <- loggit2::stopifnot", script))
  expect_identical(attr(actual, "status"), 1L)
  expect_identical(actual[1L], expected[1L])
  expect_true(any(grepl("f -> g -> h", expected, fixed = TRUE)))
  expect_true(any(grepl("f -> g -> h", actual, fixed = TRUE)))
})

test_that("a missing directory cannot replace the original condition", {
  path <- file.path(tempfile(), "app.log")
  old <- set_logfile(path, create = FALSE, confirm = FALSE)
  on.exit(set_logfile(old, create = FALSE, confirm = FALSE))
  expect_warning(loggit("INFO", "entry", echo = FALSE), "app.log", fixed = TRUE)
  expect_warning(expect_message(message("original", echo = FALSE), "original"), "app.log", fixed = TRUE)
  expect_warning(expect_error(stop("original", echo = FALSE), "original"), "app.log", fixed = TRUE)
  expect_warning(expect_identical(with_loggit(42L), 42L), "app.log", fixed = TRUE)

  settings <- options(warn = 2L)
  on.exit(options(settings), add = TRUE)
  expect_message(expect_error(stop("original", echo = FALSE), "original"), "Unable to write")
  expect_message(expect_error(with_loggit(base::stop("original")), "original"), "Unable to write")
})

test_that("a failed write leaves the original warning and its call intact", {
  path <- file.path(tempfile(), "app.log")
  old <- set_logfile(path, create = FALSE, confirm = FALSE)
  echo <- set_echo(FALSE, confirm = FALSE)
  on.exit({
    set_logfile(old, create = FALSE, confirm = FALSE)
    set_echo(echo, confirm = FALSE)
  })
  emit <- function(handler) handler("original")
  handler <- base::warning
  expected <- tryCatch(emit(handler), warning = identity)
  handler <- warning
  state <- new.env(parent = emptyenv())
  state$warnings <- list()
  withCallingHandlers(
    emit(handler),
    warning = function(w) {
      state$warnings[[length(state$warnings) + 1L]] <- w
      invokeRestart("muffleWarning")
    }
  )
  expect_length(state$warnings, 2L)
  expect_match(conditionMessage(state$warnings[[1L]]), "app.log", fixed = TRUE)
  expect_identical(state$warnings[[2L]], expected)
})

test_that("an unavailable scoped log evaluates the expression once with its original visibility", {
  path <- file.path(tempfile(), "app.log")
  state <- new.env(parent = emptyenv())
  state$calls <- 0L
  run <- function() {
    state$calls <- state$calls + 1L
    invisible(42L)
  }
  expect_warning(result <- withVisible(with_loggit(run(), logfile = path)), "app.log", fixed = TRUE)
  expect_identical(result, list(value = 42L, visible = FALSE))
  expect_identical(state$calls, 1L)
})

test_that("a connection error without a preceding warning still produces a diagnostic", {
  connection <- textConnection("data", open = "r")
  on.exit(close(connection))
  expect_warning(write_ndjson(list(msg = "entry"), connection, echo = FALSE), "Unable to write")
})

test_that("nested messages and warnings complete the outer argument exactly once", {
  path <- tempfile()
  old <- set_logfile(path, confirm = FALSE)
  on.exit({
    set_logfile(old, confirm = FALSE, create = FALSE)
    unlink(path)
  })
  inner <- function() {
    message("inner", echo = FALSE)
    "done"
  }
  expect_identical_message(message("outer ", suppressMessages(inner()), echo = FALSE),
                           base::message("outer ", "done"), ignore_call = TRUE)
  expect_identical_warning(warning("outer ", suppressWarnings({ warning("inner", echo = FALSE); "done" }),
                                   echo = FALSE), base::warning("outer ", "done"), ignore_call = TRUE)
  state <- new.env(parent = emptyenv())
  state$signalled <- character()
  withCallingHandlers({
    message("outer ", inner(), echo = FALSE)
    warning("outer ", { warning("inner", echo = FALSE); "done" }, echo = FALSE)
  }, message = function(m) {
    state$signalled <- c(state$signalled, conditionMessage(m))
    invokeRestart("muffleMessage")
  }, warning = function(w) {
    state$signalled <- c(state$signalled, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  expect_identical(state$signalled, c("inner\n", "outer done\n", "inner", "outer done"))
  expect_identical(read_logs(path)$log_msg, rep(state$signalled, 2L))
})

test_that("a base R condition in an argument does not become the outer log entry", {
  path <- tempfile()
  old <- set_logfile(path, confirm = FALSE)
  on.exit({
    set_logfile(old, confirm = FALSE, create = FALSE)
    unlink(path)
  })
  value <- function() {
    base::message("inner")
    42L
  }
  suppressMessages(message("result: ", value(), appendLF = FALSE, echo = FALSE))
  input <- "bad"
  suppressWarnings(warning("result: ", as.numeric(input), echo = FALSE))
  expect_identical(read_logs(path)$log_msg, c("result: 42", "result: NA"))
})

test_that("forwarding an error to message or warning logs the original condition once", {
  path <- tempfile()
  old <- set_logfile(path, confirm = FALSE)
  on.exit({
    set_logfile(old, confirm = FALSE, create = FALSE)
    unlink(path)
  })
  error <- simpleError("forwarded", call = quote(f()))
  expect_identical_error(message(error, echo = FALSE), base::message(error))
  expect_identical_error(warning(error, echo = FALSE), base::warning(error))
  result <- read_logs(path)
  expect_identical(result$log_lvl, c("INFO", "WARN"))
  expect_identical(result$log_msg, rep("forwarded", 2L))
})

test_that("handlers translate in the caller's domain and log the same text as base R", {
  skip_if_not(capabilities("NLS"))
  catalog <- normalizePath(testthat::test_path("testdata", "locale"), winslash = "/")
  result <- tempfile()
  on.exit(unlink(result))
  # Isolate the language and domain binding from the rest of the test suite.
  probe <- function(catalog, result) {
    Sys.setenv(LANGUAGE = "de")
    bindtextdomain("R-stats", catalog)
    invoke <- function(handler, domain) handler("loggit2 translation test", domain = domain)
    environment(invoke) <- asNamespace("stats")
    capture <- function(package, domain) {
      vapply(c("message", "warning", "stop"), function(name) {
        handler <- getExportedValue(package, name)
        tryCatch(invoke(handler, domain), message = conditionMessage, warning = conditionMessage,
                 error = conditionMessage)
      }, character(1L), USE.NAMES = FALSE)
    }
    domains <- list(NULL, "R-stats", NA)
    expected <- unlist(lapply(domains, function(domain) capture("base", domain)))
    actual <- unlist(lapply(domains, function(domain) capture("loggit2", domain)))
    saveRDS(list(expected = expected, actual = actual, logged = read_logs()$log_msg), result)
  }
  output <- run_handler_script(c(
    "probe <-", deparse(probe), sprintf("probe(%s, %s)", deparse(catalog), deparse(result))
  ))
  expect_null(attr(output, "status"), info = paste(output, collapse = "\n"))
  values <- readRDS(result)
  expect_identical(values$expected[7L], "loggit2 translation test\n")
  # C.UTF-8 can disable gettext even on builds with native language support.
  skip_if(identical(values$expected[1L], values$expected[7L]), "Base R did not translate the test message.")
  expect_identical(values$expected[1L], "Uebersetzungstest\n")
  expect_identical(values$actual, values$expected)
  expect_identical(values$logged, values$expected)
})

test_that("stopifnot preserves the condition raised by an argument", {
  path <- tempfile()
  old <- set_logfile(path, confirm = FALSE)
  opts <- set_call_options(log_call = TRUE, confirm = FALSE)
  on.exit({
    set_call_options(.arg_list = opts, confirm = FALSE)
    set_logfile(old, confirm = FALSE, create = FALSE)
    unlink(path)
  })
  error <- errorCondition("not found", status = 404L, class = "http_404", call = quote(fetch()))
  fetch <- function() base::stop(error)
  actual <- tryCatch(stopifnot(fetch(), echo = FALSE), http_404 = identity)
  expect_identical(actual, error)
  expect_identical_error(stopifnot(log("a"), echo = FALSE), base::stopifnot(log("a")))
  expect_identical(read_logs(path)$log_call, c("fetch()", "log(\"a\")"))
  expect_identical(tryCatch(stop(error, echo = FALSE), http_404 = identity), error)
})

test_that("long error messages follow the corresponding base R function", {
  text <- strrep("x", 10000L)
  expect_identical_error(stop(text, .loggit = FALSE), base::stop(text))
  error <- simpleError(text)
  expect_identical_error(stopifnot(base::stop(error), .loggit = FALSE), base::stopifnot(base::stop(error)))
})

test_that("the four handlers report the same calls as base R in nested functions", {
  old <- set_echo(FALSE, confirm = FALSE)
  on.exit({
    set_echo(old, confirm = FALSE)
    cleanup()
  })
  capture_call <- function(handler, value, ...) {
    inner <- function(x) handler(x, ...)
    outer <- function() inner(value)
    condition <- tryCatch(outer(), message = identity, warning = identity, error = identity)
    conditionCall(condition)
  }
  for (name in c("message", "warning", "stop", "stopifnot")) {
    handler <- getExportedValue("loggit2", name)
    original <- getExportedValue("base", name)
    value <- if (name == "stopifnot") FALSE else "test"
    expected <- capture_call(original, value)
    expect_false(is.null(expected))
    expect_identical(capture_call(handler, value), expected)
    if (name %in% c("warning", "stop")) {
      expect_identical(capture_call(handler, value, call. = FALSE), capture_call(original, value, call. = FALSE))
    }
  }
})

test_that("warning and stop interpret call. like base R for NA, empty and coerced flags", {
  old <- set_echo(FALSE, confirm = FALSE)
  on.exit({
    set_echo(old, confirm = FALSE)
    cleanup()
  })
  capture <- function(handler, flag) {
    inner <- function() handler("test", call. = flag)
    tryCatch(inner(), warning = identity, error = identity)
  }
  for (flag in list(NA, logical(), 0L, 1L, c(FALSE, TRUE), c(TRUE, FALSE))) {
    expect_identical(capture(warning, flag), capture(base::warning, flag))
    expect_identical(capture(stop, flag), capture(base::stop, flag))
  }
})

test_that("an error raised directly in an assertion reports the caller's expression", {
  old <- set_echo(FALSE, confirm = FALSE)
  on.exit({
    set_echo(old, confirm = FALSE)
    cleanup()
  })
  capture_call <- function(assert) {
    fail_now <- base::stop
    tryCatch(assert(fail_now("bad")), error = conditionCall)
  }
  expect_identical(capture_call(stopifnot), capture_call(base::stopifnot))
})

test_that("stopifnot evaluates assertions in order and stops at the first failure", {
  path <- tempfile()
  old <- set_logfile(path, confirm = FALSE)
  on.exit({
    set_logfile(old, confirm = FALSE, create = FALSE)
    unlink(path)
  })
  state <- new.env(parent = emptyenv())
  state$evaluated <- integer()
  check <- function(n) {
    state$evaluated <- c(state$evaluated, n)
    n < 2L
  }
  expect_identical_error(
    stopifnot(check(1L), second = check(2L), check(3L), echo = FALSE),
    base::stopifnot(TRUE, second = FALSE, TRUE)
  )
  expect_identical(state$evaluated, c(1L, 2L))
  expect_identical(read_logs(path)$log_msg, "second")
  expect_identical(read_logs(path)$log_lvl, "ERROR")
})
