previous_locking <- set_safe_multi_process(TRUE, confirm = FALSE)

test_that("concurrent first use and long appends preserve every ID exactly once", {
  path <- paste0(tempfile(), "-\u65e5\u672c.log")
  n <- 30L
  with_log_workers(2L, function(cl, pids) {
    start <- as.numeric(Sys.time()) + 0.5
    result <- apply_log_workers(cl, seq_along(cl), function(worker, path, n, start) {
      Sys.sleep(max(0L, start - as.numeric(Sys.time())))
      # Alternate equivalent paths, including before the first file exists.
      if (worker %% 2L) path <- file.path(dirname(path), ".", basename(path))
      payload <- paste0(strrep("long payload ", 6000L), "\nquoted \"text\"\\\r")
      for (i in seq_len(n)) {
        loggit2::set_logfile(path, confirm = FALSE, create = TRUE)
        loggit2::loggit("INFO", payload, id = paste(worker, i, sep = ":"), echo = FALSE)
      }
      loggit2::get_logfile()
    }, path, n, start)
    expect_length(unique(unlist(result)), 1L)
  })
  expect_length(expect_valid_log_json(path), 2L * n)
  logs <- read_logs(path)
  expected <- unlist(lapply(1:2, function(i) paste(i, seq_len(n), sep = ":")))
  expect_identical(sort(logs$id), sort(expected))
  expect_true(all(endsWith(logs$log_msg, "\nquoted \"text\"\\\r")))
  expect_true(file.exists(paste0(path, ".lock")))
})

test_that("append and explicit rotation use one continuous lock", {
  path <- tempfile(fileext = ".log")
  loggit("INFO", "seed", id = "seed", logfile = path, echo = FALSE)
  with_log_workers(2L, function(cl, pids) {
    # Repeated coordinated starts exercise state rechecking. Retain all records
    # for completeness; destructive retention is checked separately below.
    for (round in 1:4) {
      start <- as.numeric(Sys.time()) + 0.1
      apply_log_workers(cl, 1:2, function(worker, path, round, start) {
        Sys.sleep(max(0L, start - as.numeric(Sys.time())))
        for (i in 1:20) {
          if (worker == 2L) {
            loggit2::rotate_logs(10000L, path)
          } else {
            loggit2::loggit("INFO", "entry\nwith newline", id = paste(round, worker, i, sep = ":"),
                            logfile = path, echo = FALSE)
          }
        }
      }, path, round, start)
    }
  })
  expect_length(expect_valid_log_json(path), 81L)
  expected <- c("seed", unlist(lapply(1:4, paste, 1L, 1:20, sep = ":")))
  expect_identical(sort(read_logs(path)$id), sort(expected))
})

test_that("small retention races keep complete ordered suffixes", {
  path <- tempfile(fileext = ".log")
  loggit("INFO", "seed", logfile = path, echo = FALSE)
  with_log_workers(2L, function(cl, pids) {
    start <- as.numeric(Sys.time()) + 0.2
    apply_log_workers(cl, 1:2, function(worker, path, start) {
      Sys.sleep(max(0L, start - as.numeric(Sys.time())))
      for (i in 1:50) {
        if (worker == 2L) {
          loggit2::rotate_logs(i %% 5L, path)
        } else {
          loggit2::loggit("INFO", strrep("x", 2000L), worker = worker, id = i, logfile = path, echo = FALSE)
        }
      }
    }, path, start)
  })
  lines <- expect_valid_log_json(path)
  before <- read_logs(path)
  ids <- as.integer(before$id[which(before$worker == "1")])
  expect_identical(anyDuplicated(ids), 0L)
  expect_true(all(diff(ids) == 1L))
  rotate_logs(3L, path)
  expect_identical(readLines(path), tail(lines, 3L))
  rotate_logs(0L, path)
  expect_identical(file.info(path)$size, 0.0)
  expect_true(file.exists(paste0(path, ".lock")))
})

test_that("repeated destructive rotation accounts for every appended ID", {
  path <- normalize_logfile(tempfile())
  loggit("INFO", "seed", id = "seed", logfile = path, echo = FALSE)
  removed <- with_log_workers(2L, function(cl, pids) {
    start <- as.numeric(Sys.time()) + 0.2
    results <- apply_log_workers(cl, 1:2, function(worker, path, start) {
      Sys.sleep(max(0L, start - as.numeric(Sys.time())))
      removed <- character()
      for (i in 1:40) {
        if (worker == 2L) {
          # Record intentional retention losses inside the same lock as the
          # unlocked rotation primitive. These are test records, not archives.
          dropped <- asNamespace("loggit2")$with_log_lock(path, {
            before <- readLines(path, encoding = "UTF-8")
            asNamespace("loggit2")$rotate_logs_unlocked(2L, path)
            head(before, max(0L, length(before) - 2L))
          })
          removed <- c(removed, dropped)
        } else {
          loggit2::loggit("INFO", strrep("entry", 2000L), id = paste(worker, i, sep = ":"),
                          logfile = path, echo = FALSE)
        }
        Sys.sleep(0.002)
      }
      removed
    }, path, start)
    results[[2L]]
  })
  expect_gt(length(removed), 0L)
  combined <- tempfile()
  writeLines(c(removed, readLines(path, encoding = "UTF-8")), combined, useBytes = TRUE)
  expect_length(expect_valid_log_json(combined), 41L)
  expected <- c("seed", paste(1L, 1:40, sep = ":"))
  expect_identical(sort(read_logs(combined)$id), sort(expected))
})

test_that("a waiter blocks and appends only after the holder closes its scope", {
  path <- normalize_logfile(tempfile(fileext = ".log"))
  ready <- tempfile()
  started <- tempfile()
  release <- tempfile()
  with_log_workers(2L, function(cl, pids) {
    send_log_job(cl[[1L]], function(path, ready, release) {
      asNamespace("loggit2")$with_log_lock(path, {
        file.create(ready)
        deadline <- Sys.time() + 10L
        while (!file.exists(release)) {
          if (Sys.time() > deadline) base::stop("Holder timed out")
          Sys.sleep(0.01)
        }
      })
      TRUE
    }, path, ready, release)
    wait_for_log_marker(ready)
    send_log_job(cl[[2L]], function(path, started) {
      file.create(started)
      loggit2::loggit("INFO", "waited", logfile = path, echo = FALSE)
      TRUE
    }, path, started)
    wait_for_log_marker(started)
    expect_false(socketSelect(list(cl[[2L]]$con), timeout = 0.2))
    expect_false(file.exists(path))
    file.create(release)
    expect_true(receive_log_job(cl[[1L]]))
    expect_true(receive_log_job(cl[[2L]]))
  })
  expect_identical(read_logs(path)$log_msg, "waited")
})

test_that("native unwind and R on.exit release errors and interrupts", {
  path <- normalize_logfile(tempfile(fileext = ".log"))
  with_log_workers(1L, function(cl, pids) {
    fail <- function(condition) base::stop(condition)
    expect_error(with_log_lock(path, fail("injected failure")), "injected failure")
    expect_error(with_log_lock(path, with_log_lock(path, NULL)), "Recursive")
    # Also exercise the native guard directly, bypassing the R wrapper.
    token <- .Call(c_new_log_lock, paste0(path, ".lock"))
    on.exit(.Call(c_unlock_log, token), add = TRUE)
    expect_error(with_log_lock(path, .Call(c_lock_log, token)), "Recursive")
    condition <- structure(list(message = "injected interrupt", call = NULL),
                           class = c("interrupt", "condition"))
    interrupted <- tryCatch(with_log_lock(path, fail(condition)), interrupt = function(e) TRUE)
    expect_true(interrupted)
    expect_true(call_log_workers(cl, function(path) {
      loggit2::loggit("INFO", "recovered", logfile = path, echo = FALSE)
      TRUE
    }, path)[[1L]])
  })
})

test_that("readers wait for the shared lock even during first initialization", {
  path <- normalize_logfile(tempfile())
  ready <- tempfile()
  started <- tempfile()
  release <- tempfile()
  with_log_workers(2L, function(cl, pids) {
    send_log_job(cl[[1L]], function(path, ready, release) {
      asNamespace("loggit2")$with_log_lock(path, {
        file.create(ready)
        deadline <- Sys.time() + 10L
        while (!file.exists(release)) {
          if (Sys.time() > deadline) base::stop("Holder timed out")
          Sys.sleep(0.01)
        }
        writeLines("{\"log_msg\": \"seed\"}", path, useBytes = TRUE)
      })
    }, path, ready, release)
    wait_for_log_marker(ready)
    send_log_job(cl[[2L]], function(path, started) {
      file.create(started)
      loggit2::read_logs(path)$log_msg
    }, path, started)
    wait_for_log_marker(started)
    expect_false(socketSelect(list(cl[[2L]]$con), timeout = 0.2))
    expect_false(file.exists(path))
    file.create(release)
    receive_log_job(cl[[1L]])
    expect_identical(receive_log_job(cl[[2L]]), "seed")
  })
})

test_that("concurrent reads see complete records during appends and rotation", {
  path <- normalize_logfile(tempfile())
  payload <- paste0(strrep("payload", 10000L), "\nquoted \"text\"")
  loggit("INFO", payload, id = 0L, logfile = path, echo = FALSE)
  result <- with_log_workers(2L, function(cl, pids) {
    start <- as.numeric(Sys.time()) + 0.2
    apply_log_workers(cl, 1:2, function(worker, path, payload, start) {
      Sys.sleep(max(0L, start - as.numeric(Sys.time())))
      for (i in 1:60) {
        if (worker == 1L) {
          loggit2::loggit("INFO", payload, id = i, logfile = path, echo = FALSE)
          loggit2::rotate_logs(5L, path)
        } else {
          snapshot <- loggit2::read_logs(path)
          base::stopifnot(nrow(snapshot) >= 1L, nrow(snapshot) <= 6L,
                          snapshot$log_msg == payload, !anyNA(snapshot$id),
                          anyDuplicated(snapshot$id) == 0L)
        }
      }
      TRUE
    }, path, payload, start)
  })
  expect_true(all(unlist(result)))
  expect_length(expect_valid_log_json(path), 5L)
  expect_identical(read_logs(path)$id, as.character(56:60))
})

test_that("JSON parsing runs after releasing the read lock", {
  path <- normalize_logfile(tempfile())
  loggit("INFO", "seed", logfile = path, echo = FALSE)
  parse <- split_ndjson
  local_mocked_bindings(split_ndjson = function(lines) {
    with_log_lock(path, NULL)
    parse(lines)
  })
  expect_identical(read_logs(path)$log_msg, "seed")
})

test_that("unlocking is idempotent and acquisition errors release the token", {
  path <- normalize_logfile(tempfile())
  token <- .Call(c_new_log_lock, paste0(path, ".lock"))
  on.exit(.Call(c_unlock_log, token), add = TRUE)
  .Call(c_lock_log, token)
  expect_null(.Call(c_unlock_log, token))
  expect_null(.Call(c_unlock_log, token))
  expect_error(.Call(c_lock_log, token), "already been released")
  expect_silent(with_log_lock(path, NULL))
})

test_that("terminating a holder releases its OS lock", {
  path <- normalize_logfile(tempfile(fileext = ".log"))
  ready <- tempfile()
  with_log_workers(2L, function(cl, pids) {
    send_log_job(cl[[1L]], function(path, ready) {
      asNamespace("loggit2")$with_log_lock(path, {
        file.create(ready)
        Sys.sleep(15L)
      })
    }, path, ready)
    wait_for_log_marker(ready)
    send_log_job(cl[[2L]], function(path) {
      loggit2::loggit("INFO", "after termination", logfile = path, echo = FALSE)
      TRUE
    }, path)
    expect_false(socketSelect(list(cl[[2L]]$con), timeout = 0.2))
    tools::pskill(pids[[1L]])
    expect_true(receive_log_job(cl[[2L]]))
  })
  expect_identical(read_logs(path)$log_msg, "after termination")
})

test_that("a real POSIX interrupt during acquisition cleans the waiting descriptor", {
  skip_on_os("windows")
  path <- normalize_logfile(tempfile(fileext = ".log"))
  ready <- tempfile()
  started <- tempfile()
  release <- tempfile()
  on.exit(file.create(release), add = TRUE)
  with_log_workers(2L, function(cl, pids) {
    send_log_job(cl[[1L]], function(path, ready, release) {
      asNamespace("loggit2")$with_log_lock(path, {
        file.create(ready)
        deadline <- Sys.time() + 10L
        while (!file.exists(release)) {
          if (Sys.time() > deadline) base::stop("Holder timed out")
          Sys.sleep(0.01)
        }
      })
      TRUE
    }, path, ready, release)
    wait_for_log_marker(ready)
    # PSOCK workers inherit SIGINT ignored from their background shell. Send
    # the signal to this foreground process, which owns the waiting descriptor.
    send_log_job(cl[[2L]], function(pid, started, release) {
      deadline <- Sys.time() + 10L
      while (!file.exists(started)) {
        if (Sys.time() > deadline) base::stop("Waiter timed out")
        Sys.sleep(0.01)
      }
      Sys.sleep(0.2)
      tools::pskill(pid, tools::SIGINT)
      # Also bound platforms whose syscall is restarted by the signal.
      Sys.sleep(0.2)
      file.create(release)
    }, Sys.getpid(), started, release)
    interrupted <- tryCatch({
      file.create(started)
      loggit("INFO", "must be interrupted", logfile = path, echo = FALSE)
      FALSE
    }, interrupt = function(e) TRUE)
    expect_true(interrupted)
    expect_true(receive_log_job(cl[[1L]]))
    expect_true(receive_log_job(cl[[2L]]))
    loggit("INFO", "resumed after interrupt", logfile = path, echo = FALSE)
    expect_true(call_log_workers(cl, function(path) {
      loggit2::loggit("INFO", "after interrupt", logfile = path, echo = FALSE)
      TRUE
    }, path)[[1L]])
  })
  expect_false("must be interrupted" %in% read_logs(path)$log_msg)
})

test_that("I/O failures include the path and never leave a lock held", {
  path <- normalize_logfile(tempfile())
  dir.create(paste0(path, ".lock"))
  expect_error(loggit("INFO", "blocked", logfile = path, echo = FALSE), "Open lock.*OS error")
  expect_false(file.exists(path))
  unlink(paste0(path, ".lock"), recursive = TRUE)
  dir.create(path)
  expect_error(suppressWarnings(loggit("INFO", "cannot write directory", logfile = path, echo = FALSE)))
  expect_error(suppressWarnings(rotate_logs(0L, path)))
  unlink(path, recursive = TRUE)
  expect_error(rotate_logs(0L, path), "Log file does not exist")
  with_log_workers(1L, function(cl, pids) {
    expect_true(call_log_workers(cl, function(path) {
      loggit2::loggit("INFO", "after I/O errors", logfile = path, echo = FALSE)
      TRUE
    }, path)[[1L]])
  })
  expect_identical(read_logs(path)$log_msg, "after I/O errors")
})

test_that("rotation copies large suffixes and preserves exact retention rules", {
  path <- tempfile()
  payload <- vapply(1:20, function(i) paste0(i, strrep("x", 10000L)), character(1L))
  writeLines(payload, path, useBytes = TRUE)
  rotate_logs(12L, path)
  expect_identical(readLines(path), tail(payload, 12L))
  rotate_logs(100L, path)
  expect_identical(readLines(path), tail(payload, 12L))
  rotate_logs(1L, path)
  expect_identical(readLines(path), tail(payload, 1L))
  rotate_logs(0L, path)
  expect_length(readLines(path), 0L)
  # Existing readLines/write semantics add a newline to an incomplete tail.
  writeChar("a\nb\nc", path, eos = NULL)
  expect_warning(rotate_logs(2L, path), "incomplete final line")
  expect_identical(readLines(path), c("b", "c"))
})

test_that("overwrites also take the shared lock and retain the sidecar", {
  path <- tempfile()
  write_ndjson(data.frame(value = "first", stringsAsFactors = FALSE), path, echo = FALSE)
  lock <- paste0(path, ".lock")
  before <- file.info(lock)$mtime
  write_ndjson(data.frame(value = "replacement", stringsAsFactors = FALSE), path, echo = FALSE, overwrite = TRUE)
  expect_identical(read_logs(path)$value, "replacement")
  expect_identical(file.info(lock)$mtime, before)
})

test_that("with_loggit keeps one flushed connection across external rotation", {
  path <- tempfile()
  expect_identical(with_loggit(42L, logfile = path), 42L)
  expect_false(file.exists(path))
  with_log_workers(1L, function(cl, pids) {
    suppressMessages(with_loggit({
      base::message("first")
      connections <- showConnections()
      connection_id <- rownames(connections)[connections[, "description"] == normalize_logfile(path)]
      expect_length(connection_id, 1L)
      expect_identical(call_log_workers(cl, function(path) {
        before <- loggit2::read_logs(path)$log_msg
        loggit2::rotate_logs(0L, path)
        loggit2::loggit("INFO", "external", logfile = path, echo = FALSE)
        before
      }, path)[[1L]], "first\n")
      base::message("second")
      expect_true(connection_id %in% rownames(showConnections()))
      expect_identical(call_log_workers(cl, function(path) {
        loggit2::read_logs(path)$log_msg
      }, path)[[1L]], c("external", "second\n"))
    }, logfile = path, echo = FALSE))
    expect_false(connection_id %in% rownames(showConnections()))
  })
  expect_identical(read_logs(path)$log_msg, c("external", "second\n"))
  expect_identical(withVisible(with_loggit(invisible(42L), logfile = path)),
                   list(value = 42L, visible = FALSE))
})

test_that("file connections use the same lock and remain owned by the caller", {
  path <- normalize_logfile(tempfile())
  con <- with_log_lock(path, file(path, open = "a"))
  on.exit(with_log_lock(path, close(con)), add = TRUE)
  with_log_workers(1L, function(cl, pids) {
    loggit("INFO", "connection", logfile = con, echo = FALSE)
    expect_identical(call_log_workers(cl, function(path) {
      before <- loggit2::read_logs(path)$log_msg
      loggit2::rotate_logs(0L, path)
      before
    }, path)[[1L]], "connection")
    loggit("INFO", "after rotation", logfile = con, echo = FALSE)
    expect_identical(read_logs(path)$log_msg, "after rotation")
  })
  expect_true(isOpen(con, "write"))
})

test_that("with_loggit closes its connection on errors and interrupts", {
  path <- normalize_logfile(tempfile())
  for (condition in list(simpleError("injected error"),
                         structure(list(message = "injected interrupt"), class = c("interrupt", "condition")))) {
    result <- tryCatch(suppressMessages(with_loggit({
      base::message("before failure")
      base::stop(condition)
    }, logfile = path, echo = FALSE)), error = identity, interrupt = identity)
    expect_identical(result, condition)
    expect_false(path %in% showConnections()[, "description"])
    with_log_workers(1L, function(cl, pids) {
      expect_true(call_log_workers(cl, function(path) {
        loggit2::loggit("INFO", "after failure", logfile = path, echo = FALSE)
        TRUE
      }, path)[[1L]])
    })
  }
})

test_that("persistent connections serialize long appends and rotation", {
  path <- normalize_logfile(tempfile())
  with_log_workers(2L, function(cl, pids) {
    start <- as.numeric(Sys.time()) + 0.2
    apply_log_workers(cl, 1:2, function(worker, path, start) {
      lock <- asNamespace("loggit2")$with_log_lock
      con <- lock(path, file(path, open = "a"))
      on.exit(lock(path, close(con)), add = TRUE)
      payload <- paste0(strrep("long entry ", 6000L), "\nquoted \"text\"")
      Sys.sleep(max(0L, start - as.numeric(Sys.time())))
      for (i in 1:20) {
        loggit2::loggit("INFO", payload, id = paste(worker, i, sep = ":"), logfile = con, echo = FALSE)
        loggit2::rotate_logs(10000L, path)
      }
    }, path, start)
  })
  expect_length(expect_valid_log_json(path), 40L)
  expected <- c(paste(1L, 1:20, sep = ":"), paste(2L, 1:20, sep = ":"))
  expect_identical(sort(read_logs(path)$id), sort(expected))
})

test_that("with_loggit preserves errors raised while holding a log lock", {
  path <- normalize_logfile(tempfile())
  expect_identical_error(with_loggit(read_logs(path), logfile = path, echo = FALSE), read_logs(path))
  expect_false(file.exists(path))
  with_log_workers(1L, function(cl, pids) {
    expect_true(call_log_workers(cl, function(path) {
      loggit2::loggit("INFO", "after handler failure", logfile = path, echo = FALSE)
      TRUE
    }, path)[[1L]])
  })
  expect_identical(read_logs(path)$log_msg, "after handler failure")
})

test_that("a warning inside locked rotation does not abort it or disable later logging", {
  path <- tempfile()
  output <- tempfile()
  writeChar("a\nb\nc", path, eos = NULL)
  expect_warning(suppressMessages(with_loggit({
    base::message("before")
    rotate_logs(2L, path)
    base::message("after")
  }, logfile = output, echo = FALSE)), "incomplete final line")
  expect_identical(readLines(path), c("b", "c"))
  expect_identical(read_logs(output)$log_msg, c("before\n", "after\n"))
})

test_that("locked I/O cannot reenter logging through a trace", {
  path <- tempfile()
  original <- tracingState()
  on.exit(tracingState(original), add = TRUE)
  tracingState(TRUE)
  write_entry <- function() loggit("INFO", "nested", logfile = path, echo = FALSE)
  target <- function() 42L
  trace(target, tracer = write_entry, where = environment(), print = FALSE)
  on.exit(untrace(target, where = environment()), add = TRUE)
  expect_identical(with_log_lock(path, target()), 42L)
  expect_false(file.exists(path))
  expect_error(with_log_lock(path, base::stop("failed")), "failed")
  expect_true(tracingState())
  target()
  expect_identical(read_logs(path)$log_msg, "nested")
  tracingState(FALSE)
  expect_silent(with_log_lock(path, NULL))
  expect_false(tracingState())
})

test_that("with_loggit uses the shared lock for concurrent persistent writers", {
  path <- normalize_logfile(tempfile())
  with_log_workers(2L, function(cl, pids) {
    start <- as.numeric(Sys.time()) + 0.2
    apply_log_workers(cl, 1:2, function(worker, path, start) {
      payload <- paste0(strrep("long entry ", 6000L), "\nquoted \"text\"")
      suppressMessages(loggit2::with_loggit({
        Sys.sleep(max(0L, start - as.numeric(Sys.time())))
        for (i in 1:20) {
          base::message(sprintf("%d:%02d", worker, i), " ", payload)
          loggit2::rotate_logs(10000L, path)
        }
      }, logfile = path, echo = FALSE))
    }, path, start)
  })
  expect_length(expect_valid_log_json(path), 40L)
  expected <- sprintf("%d:%02d", rep(1:2, each = 20L), rep(1:20, 2L))
  expect_identical(sort(substr(read_logs(path)$log_msg, 1L, 4L)), sort(expected))
})

test_that("connection cleanup preserves an original error and reports normal failures", {
  path <- normalize_logfile(tempfile())
  lock_scope <- with_log_lock
  local_mocked_bindings(with_log_lock = function(logfile, code, lockfile = NULL) {
    closing <- is.call(substitute(code)) && identical(substitute(code)[[1L]], as.name("close"))
    result <- lock_scope(logfile, code, lockfile = lockfile)
    if (closing) base::stop("injected close failure")
    result
  })
  condition <- simpleError("original failure")
  result <- tryCatch(suppressMessages(with_loggit({
    base::message("before failure")
    base::stop(condition)
  }, logfile = path, echo = FALSE)), error = identity)
  expect_identical(result, condition)
  expect_false(path %in% showConnections()[, "description"])
  expect_error(suppressMessages(with_loggit(base::message("normal"), logfile = path, echo = FALSE)),
               "injected close failure")
  expect_false(path %in% showConnections()[, "description"])
})

test_that("existing symlink aliases share a canonical target", {
  skip_on_os("windows")
  dir <- tempfile()
  dir.create(dir)
  alias <- tempfile()
  expect_true(file.symlink(dir, alias))
  path <- file.path(dir, "new.log")
  expect_identical(normalize_logfile(file.path(alias, "new.log")), normalize_logfile(path))
  loggit("INFO", "first", logfile = file.path(alias, "new.log"), echo = FALSE)
  link <- tempfile()
  expect_true(file.symlink(path, link))
  expect_identical(normalize_logfile(link), normalize_logfile(path))
  loggit("INFO", "second", logfile = link, echo = FALSE)
  expect_identical(read_logs(path)$log_msg, c("first", "second"))
})

set_safe_multi_process(previous_locking, confirm = FALSE)
