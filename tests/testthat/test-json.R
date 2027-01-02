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

test_that("NDJSON round trips escaped keys, literal paths, UTF-8 and every R control character", {
  controls <- intToUtf8(1:31)
  windows_path <- paste0("C:", "\\new\\report.txt")
  values <- c(windows_path, "\\\\n", "\"quoted\"\r\n", controls, "\u00e4\u65e5", "", NA_character_)
  key <- "field\\new\t\""
  data <- data.frame(value = values, stringsAsFactors = FALSE)
  names(data) <- key
  path <- tempfile()
  on.exit(unlink(path))
  write_ndjson(data, path, echo = FALSE)
  lines <- readLines(path, encoding = "UTF-8")
  expect_length(lines, length(values))
  expect_false(any(grepl("[[:cntrl:]]", lines)))
  expect_true(grepl("\\u001b", lines[[4L]], fixed = TRUE))
  expect_true(grepl("\\t", lines[[4L]], fixed = TRUE))
  expect_identical(read_logs(path), data)
  raw <- read_logs(path, unsanitize = FALSE)
  expect_identical(raw[[1L]][1L], "C:\\\\new\\\\report.txt")
  expect_named(raw, "field\\\\new\\t\\\"")
})

test_that("old loggit2 files distinguish quoted null from missing values in every position", {
  path <- tempfile()
  on.exit(unlink(path))
  writeLines(c(
    "{\"a\": \"null\", \"b\": null, \"c\": \"C:\\\\new\\\\report\"}",
    "{\"a\": null, \"b\": \"\", \"c\": \"null\"}"
  ), path)
  result <- read_logs(path)
  expect_identical(result$a, c("null", NA_character_))
  expect_identical(result$b, c(NA_character_, ""))
  expect_identical(result$c, c(paste0("C:", "\\new\\report"), "null"))
})

test_that("invalid bytes cannot produce invalid UTF-8 in the log", {
  value <- rawToChar(as.raw(c(0xc3, 0xa4, 0x20, 0xff, 0x20, 0xe4)))
  Encoding(value) <- "UTF-8"
  path <- tempfile()
  on.exit(unlink(path))
  loggit("INFO", value, logfile = path, echo = FALSE)
  Encoding(value) <- "bytes"
  loggit("INFO", value, logfile = path, echo = FALSE)
  expect_true(all(validUTF8(readLines(path, encoding = "UTF-8"))))
  expect_identical(read_logs(path)$log_msg, rep("\u00e4 <ff> <e4>", 2L))
})

test_that("invalid UTF-8 is marked with a warning that identifies the original file lines", {
  path <- tempfile()
  on.exit(unlink(path))
  bytes <- c(
    charToRaw("{\"msg\": \"first\"}\n{\"msg\": \""), as.raw(c(0xc3, 0xa4, 0xff)),
    charToRaw("\"}\n{\"msg\": \"third\"}\n{\"msg\": \""), as.raw(0xe4), charToRaw("\"}\n")
  )
  writeBin(bytes, path)
  expect_warning(rows <- read_logs(path, last_first = TRUE), "line(s) 2, 4", fixed = TRUE)
  expect_identical(rows$msg, c("<e4>", "third", "\u00e4<ff>", "first"))
  expect_identical(readBin(path, "raw", n = length(bytes)), bytes)
})

test_that("NDJSON converts marked text and non-character columns to UTF-8 strings", {
  path <- tempfile()
  on.exit(unlink(path))
  text <- iconv("\u00e4", to = "latin1")
  write_ndjson(data.frame(text = text, id = 42L, ok = TRUE, stringsAsFactors = FALSE), path, echo = FALSE)
  result <- read_logs(path)
  expect_identical(result$text, "\u00e4")
  expect_identical(result$id, "42")
  expect_identical(result$ok, "TRUE")
})

test_that("plain atomic fields are converted while factor labels are escaped", {
  path <- tempfile()
  on.exit(unlink(path))
  label <- "a \"quoted\" label\n"
  loggit("INFO", 42L, flag = TRUE, value = 2.5, label = factor(label), logfile = path, echo = FALSE)
  result <- read_logs(path)
  expect_identical(result$log_msg, "42")
  expect_identical(result$flag, "TRUE")
  expect_identical(result$value, "2.5")
  expect_identical(result$label, label)
  expect_length(readLines(path), 1L)
})

test_that("literal escape sequences stay distinct from controls in both read orders", {
  path <- tempfile()
  on.exit(unlink(path))
  data <- data.frame(
    text = c("\\n\\t\\u001b", "\n\t\033", "ends in \\", "\\\""),
    id = c(1L, NA_integer_, 3L, 4L),
    stringsAsFactors = FALSE
  )
  write_ndjson(data, path, echo = FALSE)
  expect_identical(readLines(path), c(
    "{\"text\": \"\\\\n\\\\t\\\\u001b\", \"id\": \"1\"}",
    "{\"text\": \"\\n\\t\\u001b\", \"id\": null}",
    "{\"text\": \"ends in \\\\\", \"id\": \"3\"}",
    "{\"text\": \"\\\\\\\"\", \"id\": \"4\"}"
  ))
  data$id <- as.character(data$id)
  expect_identical(read_logs(path), data)
  expect_identical(read_logs(path, last_first = TRUE)$text, rev(data$text))
  expect_identical(read_logs(path, unsanitize = FALSE)$text[2L], "\\n\\t\\u001b")
})
