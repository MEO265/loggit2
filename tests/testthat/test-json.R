# Testing both the ability to write to, and read from ndjson here, since it
# would be hard to test that the file is ndjson without reading it back in
# anyway
test_that("write_logs() and read_logs() work in tandem", {
  loggit("INFO", "msg1", echo = FALSE)
  loggit("INFO", "msg2", echo = FALSE)
  loggit("INFO", "msg3", echo = FALSE)
  loggit("INFO", "msg4: should: be :displayed:", extra = "fields", echo = FALSE)

  log_df_want <- data.frame(
    log_lvl = "INFO",
    log_msg = c("msg1", "msg2", "msg3", "msg4: should: be :displayed:"),
    extra = c(NA_character_, NA_character_, NA_character_, "fields"),
    stringsAsFactors = FALSE
  )

  log_df_got <- read_logs()

  # jk, set timestamps equal, since CRAN tests started failing because of
  # just-barely-different results
  log_df_got[["timestamp"]] <- NULL

  expect_identical(log_df_want, log_df_got)
})
cleanup()

test_that("read_logs() works with unsanitizers", {
  loggit("INFO", 'default { } , " \r \n unsanitizer', echo = FALSE)

  expect_identical('default { } , " \r \n unsanitizer', read_logs()[1L, "log_msg"])
})
cleanup()


test_that("write_logs() special cases", {
  # Ignore NAs
  log_data <- data.frame(log_lvl = c("foo", "bar"), log_msg = NA_character_, stringsAsFactors = FALSE)
  write_ndjson(log_data, echo = FALSE)
  log_file <- read_logs()
  expect_identical(log_file, data.frame(log_lvl = c("foo", "bar"), log_msg = NA_character_, stringsAsFactors = FALSE))
})
cleanup()

test_that("empty lines and incomplete records stay within parser bounds", {
  lines <- c("", "   ", "{", "}", "{}", "{\"a\":", "{\"a\": , \"b\": \"1\"}", "  {\"a\": \"ok\"}  ")
  expect_warning(records <- split_ndjson(lines), "line 6, field 'a', line 7, field 'a'", fixed = TRUE)
  expect_length(records, length(lines))
  for (record in records[1:5]) expect_identical(record$keys, character())
  expect_identical(records[[6L]]$values, NA_character_)
  expect_identical(records[[7L]]$values, c(NA_character_, "1"))
  expect_identical(records[[8L]]$values, "ok")
})

test_that("a missing value does not hide the next field or the following record", {
  path <- tempfile()
  on.exit(unlink(path))
  writeLines(c("{\"id\": , \"state\": \"partial\"}", "{\"id\": \"2\", \"state\": \"complete\"}"), path)
  expect_warning(records <- read_logs(path), "line 1, field 'id'", fixed = TRUE)
  expect_identical(records$id, c(NA_character_, "2"))
  expect_identical(records$state, c("partial", "complete"))
})

test_that("only missing JSON tokens warn, with file positions even when rows are reversed", {
  path <- tempfile()
  on.exit(unlink(path))
  writeLines(c(
    '{"id": null, "state": ""}', '{"state": "ok"}',
    '{"id": , "state": }', '{"id": "4", "state": }'
  ), path)
  expect_warning(
    records <- read_logs(path, last_first = TRUE),
    "line 3, field 'id', line 3, field 'state', line 4, field 'state'", fixed = TRUE
  )
  expect_identical(records$id, c("4", NA_character_, NA_character_, NA_character_))
  expect_identical(records$state, c(NA_character_, NA_character_, "ok", ""))
})
