#include <cstring>
#include <string>
#include <R.h>
#include <Rinternals.h>
#include "loggit.h"

namespace {
const char controls[] = "\b\f\n\r\t";
const char escapes[] = "bfnrt";
const char hex[] = "0123456789abcdef";

//' Append a UTF-8 string with JSON escapes for quotes, backslashes and controls.
//' @param input A null-terminated UTF-8 string.
//' @param output The destination buffer.
//' @keywords internal
void encode(const char* input, std::string& output) {
    for (const unsigned char* p = reinterpret_cast<const unsigned char*>(input); *p; ++p) {
        if (*p == '"' || *p == '\\') {
            output += '\\';
            output += *p;
        } else if (*p < 0x20) {
            const char* match = std::strchr(controls, *p);
            if (match) {
                output += '\\';
                output += escapes[match - controls];
            } else {
                output += "\\u00";
                output += hex[*p >> 4];
                output += hex[*p & 15];
            }
        } else {
            output += *p;
        }
    }
}

//' Append a decoded loggit2 string to the destination buffer.
//'
//' A literal backslash consumes its partner, so the following `n` in a
//' Windows path stays an `n`.
//' @param input A null-terminated string with loggit2 escapes.
//' @param output The destination buffer.
//' @keywords internal
void decode(const char* input, std::string& output) {
    for (const char* p = input; *p; ++p) {
        if (*p != '\\' || !p[1]) {
            output += *p;
            continue;
        }
        const char* match = std::strchr(escapes, p[1]);
        if (match) {
            output += controls[match - escapes];
            ++p;
        } else if (p[1] == '\\' || p[1] == '"') {
            output += *++p;
        } else if (p[1] == 'u' && p[2] == '0' && p[3] == '0' && p[4] && p[5]) {
            const char* high = std::strchr(hex, p[4]);
            const char* low = std::strchr(hex, p[5]);
            if (high && low) {
                int code = (high - hex) * 16 + (low - hex);
                if (code > 0 && code < 0x20) {
                    output += static_cast<char>(code);
                    p += 5;
                    continue;
                }
            }
            output += *p;
        } else {
            output += *p;
        }
    }
}
}

//' Escape or unescape a vector of loggit2 fields.
//'
//' @param strings A UTF-8 character vector.
//' @param escape A logical scalar selecting encoding or decoding.
//' @return A UTF-8 character vector with missing values preserved.
//' @keywords internal
extern "C" SEXP transform_strings(SEXP strings, SEXP escape) {
    const bool encoding = Rf_asLogical(escape);
    const R_xlen_t count = XLENGTH(strings);
    SEXP result = PROTECT(Rf_allocVector(STRSXP, count));
    std::string output;
    for (R_xlen_t i = 0; i < count; ++i) {
        SEXP value = STRING_ELT(strings, i);
        if (value == NA_STRING) {
            SET_STRING_ELT(result, i, NA_STRING);
            continue;
        }
        const char* input = CHAR(value);
        output.clear();
        if (encoding) encode(input, output);
        else decode(input, output);
        SET_STRING_ELT(result, i, Rf_mkCharCE(output.c_str(), CE_UTF8));
    }
    UNPROTECT(1);
    return result;
}
