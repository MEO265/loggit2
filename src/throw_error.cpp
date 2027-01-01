#include <R.h>
#include <Rinternals.h>
#include "loggit.h"

//' Signal a plain R error without adding a wrapper to the traceback.
//'
//' @param message A length-one character vector containing the error text.
//' @param call The original call or `NULL`.
//' @return Does not return.
//' @keywords internal
extern "C" SEXP throw_error(SEXP message, SEXP call) {
    Rf_errorcall(call, "%s", Rf_translateChar(STRING_ELT(message, 0)));
}
