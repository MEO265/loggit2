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

//' Signal a plain R warning with its original call and timing.
//'
//' @param message A length-one character vector containing the warning text.
//' @param call The original call or `NULL`.
//' @param immediate Whether to display the warning immediately.
//' @return The warning text.
//' @keywords internal
extern "C" SEXP signal_warning(SEXP message, SEXP call, SEXP immediate) {
    const char* text = Rf_translateChar(STRING_ELT(message, 0));
    if (Rf_asLogical(immediate) != FALSE) {
        Rf_warningcall_immediate(call, "%s", text);
    } else {
        Rf_warningcall(call, "%s", text);
    }
    return message;
}
