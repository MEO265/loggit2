#ifndef LOGGIT
#define LOGGIT

extern "C"  SEXP split_ndjson(SEXP strVecSEXP);
extern "C" SEXP throw_error(SEXP message, SEXP call);

#endif
