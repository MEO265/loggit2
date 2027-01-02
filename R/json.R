#' Sanitization for ndJSON.
#'
#' Escape strings for loggit2's UTF-8 NDJSON format or reverse the escaping.
#' Quotes, backslashes and control characters are escaped in one pass.
#'
#' @param string A character vector.
#' @return A character vector.
#' @name sanitizers
#' @keywords internal
NULL

#' @rdname sanitizers
default_ndjson_sanitizer <- function(string) {
  string <- enc2utf8(string)
  # enc2utf8() can leave malformed bytes in strings marked as UTF-8.
  # Mark those bytes before writing so one bad field cannot invalidate the file.
  invalid <- !validUTF8(string) | Encoding(string) == "bytes"
  if (any(invalid)) {
    string[invalid] <- iconv(string[invalid], from = "UTF-8", to = "UTF-8", sub = "byte")
  }
  .Call(c_transform_strings, string, TRUE)
}

#' @rdname sanitizers
default_ndjson_unsanitizer <- function(string) {
  .Call(c_transform_strings, enc2utf8(string), FALSE)
}


#' Write ndJSON-formatted log file
#'
#' @param log_df A `data.frame` with one record per row, or a named list of scalar fields for one record.
#' @param logfile A `connection`, or a character string naming the file to write to.
#' @param echo Should the log entry (json) be echoed to `stdout` as well?
#' @param overwrite Overwrite previous log file?
#'
#' @return Invisible `NULL`.
#'
#' @keywords internal
write_ndjson <- function(log_df, logfile = get_logfile(), echo = get_echo(), overwrite = FALSE) {

  # logdata will be built into a character vector where each element is a valid
  # JSON object, constructed from each row of the log data frame.
  # A single condition already supplies a named list of scalar fields.
  logdata <- character(if (is.data.frame(log_df)) nrow(log_df) else 1L)
  columns <- lapply(log_df, function(field) {
    if (is.character(field)) return(default_ndjson_sanitizer(field))
    text <- as.character(field)
    # Class methods can produce arbitrary text, such as a factor label.
    if (is.object(field)) default_ndjson_sanitizer(text) else text
  })
  row_names <- paste0("\"", default_ndjson_sanitizer(names(log_df)), "\"")

  for (row in seq_along(logdata)) {
    row_data <- vapply(columns, `[[`, character(1L), row, USE.NAMES = FALSE)

    na_entries <- is.na(row_data)
    row_data[!na_entries] <- paste0("\"", row_data[!na_entries], "\"")
    row_data[na_entries] <- "null"
    row_data <- paste(row_names, row_data, sep = ": ", collapse = ", ")
    logdata[row] <- paste0("{", row_data, "}")
  }

  # Cat out if echo is on, and write to log file
  if (echo) cat(logdata, sep = "\n")
  tryCatch({
    if (!inherits(logfile, "connection")) {
      logfile <- open_log_file(logfile, if (overwrite) "w" else "a")
      if (is.null(logfile)) return(invisible(NULL))
      on.exit(close(logfile))
    }
    writeLines(logdata, logfile, useBytes = TRUE)
  }, error = report_log_failure)
}

#' Open a log file for writing
#'
#' @param path The path to the log file.
#' @param mode The file mode, either `"a"` to append or `"w"` to overwrite.
#' @return An open connection or `NULL` if opening the file failed.
#' @keywords internal
open_log_file <- function(path, mode) {
  # file() can warn with the path and OS error before raising "cannot open the connection".
  # Observe the warning without muffling it so callers receive the detailed diagnostic.
  state <- new.env(parent = emptyenv())
  state$warned <- FALSE
  tryCatch(
    withCallingHandlers(file(path, open = mode), warning = function(w) state$warned <- TRUE),
    error = function(e) {
      # Normally the warning already explains the failure. With warn >= 2, R promotes
      # it to an error before printing it. We catch that error here, so we must report
      # it even though the calling handler saw a warning. A bare error also needs reporting.
      if (!state$warned || getOption("warn") >= 2L) report_log_failure(e)
      NULL
    }
  )
}

#' Report a failed log write
#'
#' Warn about the failed write without masking the condition being logged.
#' If warnings are promoted to errors, report the failure as a message.
#'
#' @param error The error raised while opening or writing the log.
#' @return Invisible `NULL`.
#' @keywords internal
report_log_failure <- function(error) {
  detail <- conditionMessage(error)
  # This new warning can itself become an error under warn >= 2. Report it as a
  # message in that case so the wrapper can still signal the original condition.
  # Otherwise a failed log write during stop("original") would hide "original".
  tryCatch(
    base::warning("Unable to write the log file: ", detail, call. = FALSE),
    error = function(e) base::message("Unable to write the log file: ", detail)
  )
  invisible(NULL)
}

#' Read ndJSON-formatted log file
#'
#' @param logfile Path to log file to read from.
#' @param unsanitize Should escaped special characters be unescaped?
#' @param last_first Should the last log entry be the first row of the data frame?
#'
#' @return A `data.frame`, with the columns as the fields in the log file.
#'
#' @keywords internal
read_ndjson <- function(logfile, unsanitize = TRUE, last_first = FALSE) {

  # Read in lines of log data
  logdata <- readLines(logfile, encoding = "UTF-8")
  # Older loggit2 files may contain native bytes, and interrupted writes can split a UTF-8 sequence.
  # Decoding the entire line in the current locale could corrupt valid UTF-8 alongside the bad bytes.
  invalid <- !validUTF8(logdata)
  if (any(invalid)) {
    logdata[invalid] <- iconv(logdata[invalid], from = "UTF-8", to = "UTF-8", sub = "byte")
    base::warning(
      "Replaced invalid UTF-8 bytes in log file at line(s) ", toString(which(invalid)), ".",
      call. = FALSE
    )
  }

  log_kvs <- split_ndjson(logdata)

  rowcount <- length(log_kvs)

  all_keys <- unique(unlist(lapply(log_kvs, FUN = function(x) x[["keys"]])))

  log_df <- rep(list(rep(NA_character_, rowcount)), length(all_keys))
  names(log_df) <- all_keys
  for (lognum in seq_len(rowcount)) {
    lognum_df <- if (last_first) rowcount - lognum + 1L else lognum
    row <- log_kvs[[lognum_df]]
    keys <- row[["keys"]]
    values <- row[["values"]]
    for (i in seq_along(keys)) {
      log_df[[keys[i]]][lognum] <- values[i]
    }
  }

  if (unsanitize && length(log_df) > 0L) {
    names(log_df) <- default_ndjson_unsanitizer(names(log_df))
    log_df <- lapply(log_df, default_ndjson_unsanitizer)
  }

  log_df <- as.data.frame(log_df, stringsAsFactors = FALSE, check.names = FALSE, fix.empty.names = FALSE)

  log_df
}
