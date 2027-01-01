test_that("Message, warning, and error get writen to the log file", {

  test_function <- function(x) {
    base::message("A message")
    base::warning("A warning")
  }

  expect_warning(
    expect_message(
      with_loggit(test_function(y), echo = FALSE),
      "A message"
    ),
    "A warning"
  )

  expect_error(
    with_loggit({
      base::message("A message")
      base::stop("An error")
    }, echo = FALSE),
    "An error"
  )

  logs_json <- read_logs()
  expect_identical(nrow(logs_json), 4L)
  expect_identical(logs_json[["log_lvl"]], c("INFO", "WARN", "INFO", "ERROR"))
  expect_identical(logs_json[["log_msg"]], c("A message\n", "A warning", "A message\n", "An error"))
})
cleanup()

test_that("Different log files for handler and with_loggit", {

  default_logfile <- get_logfile()
  with_logfile <- file.path(tempdir(), "with_loggit.log")

  test_function <- function(x) {
    with_loggit({
      base::message("A message")
      base::warning("A warning")
    }, echo = FALSE, logfile = default_logfile)
  }

  expect_warning(
    expect_message(
      with_loggit(test_function(y), echo = FALSE, logfile = with_logfile),
      "A message"
    ),
    "A warning"
  )

  expect_identical(get_logfile(), default_logfile)
  default_log <- read_logs(logfile = default_logfile)
  with_log <- read_logs(logfile = with_logfile)
  expect_identical(default_log[["log_lvl"]], with_log[["log_lvl"]])
  expect_identical(default_log[["log_msg"]], with_log[["log_msg"]])

})
cleanup()

test_that("Combination of tryCatch and with_loggit", {
  # Message
  expect_message(
    tryCatch({
      with_loggit(base::message("A message"), echo = FALSE)
    }, message = function(e)  base::message("tryCatch")
    ),
    "tryCatch"
  )

  # Warning
  expect_message(
    tryCatch({
      with_loggit(base::warning("A message"), echo = FALSE)
    }, warning = function(e)  base::message("tryCatch")
    ),
    "tryCatch"
  )
})
cleanup()

test_that("NONE evaluates the expression without touching the log file", {
  path <- file.path(tempfile(), "log")
  result <- withVisible(with_loggit(invisible(42L), logfile = path, log_level = "NONE"))
  expect_identical(result, list(value = 42L, visible = FALSE))
  expect_false(file.exists(path))
  expect_identical_error(with_loggit(base::stop("original"), logfile = path, log_level = "NONE"),
                         base::stop("original"), ignore_call = TRUE)
})

test_that("cleanup uses the original path after a working directory change", {
  root <- tempfile()
  dir.create(root)
  other <- file.path(root, "other")
  dir.create(other)
  old <- setwd(root)
  on.exit({
    setwd(old)
    unlink(root, recursive = TRUE)
  })
  file.create(file.path(other, "app.log"))
  result <- with_loggit({
    setwd(other)
    42L
  }, logfile = "app.log")
  expect_identical(result, 42L)
  expect_false(file.exists(file.path(root, "app.log")))
  expect_true(file.exists(file.path(other, "app.log")))
})

test_that("a removed log does not mask a result or an error", {
  path <- tempfile()
  on.exit(unlink(path))
  remove_log <- function() {
    if (.Platform$OS.type == "windows") {
      # Windows requires the connection to be closed before unlinking the file.
      connections <- showConnections()
      id <- which(connections[, "description"] == path)
      close(getConnection(as.integer(rownames(connections)[id])))
    }
    unlink(path)
  }
  expect_identical(with_loggit({ remove_log(); 42L }, logfile = path), 42L)
  expect_error(
    suppressWarnings(with_loggit({ remove_log(); base::stop("original") }, logfile = path, echo = FALSE)),
    "original"
  )
  expect_false(file.exists(path))
})

test_that("a scope without eligible conditions removes only an empty file it created", {
  path <- tempfile()
  on.exit(unlink(path))
  run <- function() {
    with_loggit({
      suppressMessages(base::message("below threshold"))
      invisible(42L)
    }, logfile = path, log_level = "ERROR", echo = FALSE)
  }
  expect_identical(withVisible(run()), list(value = 42L, visible = FALSE))
  expect_false(file.exists(path))
  file.create(path)
  expect_identical(withVisible(run()), list(value = 42L, visible = FALSE))
  expect_true(file.exists(path))
  expect_identical(readLines(path), character())
})
