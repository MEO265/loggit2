# Easy-to-use, dependencyless Logger for R

<!-- badges: start -->

[![CRAN_Status_Badge](http://www.r-pkg.org/badges/version/loggit2)](https://cran.r-project.org/package=loggit2)
[![R-CMD-check](https://github.com/MEO265/loggit2/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/MEO265/loggit2/actions/workflows/R-CMD-check.yaml)
[![codecov](https://codecov.io/gh/MEO265/loggit2/graph/badge.svg)](https://codecov.io/gh/MEO265/loggit2)

------------------------------------------------------------------------

<!-- badges: end -->

`loggit2` is an easy-to-use R logging package, without external
dependencies.

Please see below for some quick examples, and read the
[vignettes](https://r-loggit.org/articles) for more.

## Why use `loggit2`?

`loggit2` is simple but powerful:

- Easy integration, even into existing code
- Logs immediately available as `data.frame` object,
  [ndJSON](https://github.com/ndjson/ndjson-spec) and CSV file
- Simple external logging (e.g., in containers) via ndJSON [echo to
  stdout](https://r-loggit.org/reference/set_echo.html)
- Flexible logs with automatic field creation
- Zero external dependencies

## Usage

`loggit2` provides logging-enabled counterparts to base R’s `message()`,
`warning()`, `stop()` and `stopifnot()` functions. They preserve the
functionality of their base equivalents while adding logging.

Thus, it is sufficient to import the `loggit2` namespace, for example by
using `library("loggit2")`, or by prefixing `loggit2::` at the desired
locations.

``` r
base::message("This is a message")
#> This is a message
loggit2::message("This is another message")
#> This is another message

base::warning("This is a warning")
#> Warning: This is a warning
loggit2::warning("This is another warning")
#> Warning: This is another warning

base::stop("This is an error")
#> Error:
#> ! This is an error
loggit2::stop("This is another error")
#> Error:
#> ! This is another error

base::stopifnot("This is a condition" = FALSE)
#> Error:
#> ! This is a condition
loggit2::stopifnot("This is another condition" = FALSE)
#> Error:
#> ! This is another condition
```

For debug messages without signaling a condition, use `debuginfo()`:

``` r
loggit2::debuginfo("This is a debug message")
```

You can also directly use the logging function `loggit()` to compose
much more custom logs, e.g. to include custom fields or to prevent
throwing actual conditions.

``` r
loggit2::loggit("DEBUG", "This will log anything", you_want = 123)

# Read log file into data frame to implement logic based on entries
loggit2::read_logs()
#>                  timestamp log_lvl                   log_msg you_want
#> 1 2027-01-02T14:31:33+0100    INFO This is another message\n     <NA>
#> 2 2027-01-02T14:31:33+0100    WARN   This is another warning     <NA>
#> 3 2027-01-02T14:31:33+0100   ERROR     This is another error     <NA>
#> 4 2027-01-02T14:31:33+0100   ERROR This is another condition     <NA>
#> 5 2027-01-02T14:31:33+0100   DEBUG   This is a debug message     <NA>
#> 6 2027-01-02T14:31:33+0100   DEBUG    This will log anything      123
```

No further configurations are necessary for this: just throw nearly
whatever you want at it, and it’ll become a structured log.

Use `with_loggit()` to log conditions from existing code without
modifying it:

``` r
loggit2::with_loggit(base::message("A message from existing code"))
#> A message from existing code
```

Check out the [vignettes](https://r-loggit.org/articles) for more
details and features.

## Installation

You can install the latest CRAN release of `loggit2` via

    install.packages("loggit2")

or, get the latest development version from GitHub via

    devtools::install_github("MEO265/loggit2")

## Acknowledgments

This package is based on the [“loggit” package by Ryan
Price](https://github.com/ryapric/loggit), specifically version 2.1.1.
