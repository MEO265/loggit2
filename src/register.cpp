#include <R.h>
#include <Rinternals.h>
#include <R_ext/Rdynload.h>
#include <R_ext/Visibility.h>
#include "loggit.h"

extern "C" {
static const R_CallMethodDef CallEntries[] = {
    {"c_split_ndjson", (DL_FUNC) &split_ndjson, 1},
    {"c_throw_error", (DL_FUNC) &throw_error, 2},
    {"c_signal_warning", (DL_FUNC) &signal_warning, 3},
    {"c_transform_strings", (DL_FUNC) &transform_strings, 2},
    {NULL, NULL, 0}
};
}

extern "C" attribute_visible void R_init_loggit2(DllInfo *dll) {
    R_registerRoutines(dll, NULL, CallEntries, NULL, NULL);
    R_useDynamicSymbols(dll, FALSE);
    R_forceSymbols(dll, TRUE);
}
