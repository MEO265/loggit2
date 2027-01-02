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

`loggit2` provides, among other functions, a set of wrappings for base
R’s `message()`, `warning()`, `stop()` and `stopifnot()` functions that
maintain identical functionality, except the additional logging.

Thus, it is sufficient to import the `loggit2` namespace, for example by
using `library("loggit2")`, or by prefixing `loggit2::` at the desired
locations.

``` r
base::message("This is another message")
#> This is another message
loggit2::message("This is a message")
#> This is a message

base::warning("This is another warning")
#> Warning: This is another warning
loggit2::warning("This is a warning")
#> Warning: This is a warning

base::stop("This is another error")
#> Error:
#> ! This is another error
loggit2::stop("This is an error")
#> Error:
#> ! This is an error

base::stopifnot("This is another condition" = FALSE)
#> Error:
#> ! This is another condition
loggit2::stopifnot("This is another condition" = FALSE)
#> Error:
#> ! This is another condition
```

You can also directly use the logging function `loggit()` to compose
much more custom logs, e.g. to include custom fields or to prevent
throwing actual conditions.

``` r
loggit2::loggit("ERROR", "This will log an error", anything_else = "you want to include")

# Read log file into data frame to implement logic based on entries
loggit2::read_logs()
#>                  timestamp log_lvl                   log_msg       anything_else
#> 1 2027-01-02T11:45:37+0100    INFO       This is a message\n                <NA>
#> 2 2027-01-02T11:45:37+0100    WARN         This is a warning                <NA>
#> 3 2027-01-02T11:45:37+0100   ERROR          This is an error                <NA>
#> 4 2027-01-02T11:45:37+0100   ERROR This is another condition                <NA>
#> 5 2027-01-02T11:45:37+0100   ERROR    This will log an error you want to include
```

No further configurations are necessary for this: just throw nearly
whatever you want at it, and it’ll become a structured log.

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
