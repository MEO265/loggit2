#include <vector>
#include <string>
#include <R.h>
#include <Rinternals.h>
#include "loggit.h"

//' Convert a JSON string
//'
//' Split one loggit2 record into keys and values.
//'
//' @param line A single R character element containing a loggit2 record.
//' @param missing A list to receive field names for missing value tokens.
//' @param row The zero-based input line number.
//'
//' @return A list of two character vectors: `keys` and `values`.
//'
//' @keywords internal
static SEXP split_json(SEXP line, SEXP missing, int row) {
    const char* str = Rf_translateCharUTF8(line);
    std::vector<std::string> keys;
    std::vector<std::string> values;
    std::vector<bool> keysNA;
    std::vector<bool> valuesNA;
    std::vector<size_t> missingFields;
    std::string token;
    bool inQuotes = false;
    bool escaped = false;
    bool isKey = true;

    size_t start = 0;
    size_t end = strlen(str);

    // Ignore leading and trailing whitespaces
    while (start < end && str[start] == ' ') start++;
    while (start < end && str[end - 1] == ' ') end--;

    // Check for '{' and '}' and adjust the boundaries
    if (start < end && str[start] == '{') start++;
    if (start < end && str[end - 1] == '}') end--;

    for (size_t i = start; i < end; ++i) {
        char ch = str[i];
        if (ch == ' ' && !inQuotes) continue; // Skip spaces outside quotes

        if (ch == '\\') {
            escaped = !escaped;
            token += ch;
        } else if (!escaped && ch == '"') {
            inQuotes = !inQuotes;
            token += ch;
            escaped = false;
        } else if (!inQuotes && (ch == ',' || ch == ':')) {
            if (!isKey && token.empty()) missingFields.push_back(keys.size() - 1);
            bool isNA = token.empty() || token == "null";
            if (token.size() > 1 && token.front() == '"' && token.back() == '"') {
                token = token.substr(1, token.size() - 2); // Remove quotes
            }
            if (isKey) {
                keys.push_back(token);
                keysNA.push_back(isNA);
                isKey = false; // Next token will be a value
            } else {
                values.push_back(token);
                valuesNA.push_back(isNA);
                isKey = true; // Next token will be a key
            }
            token.clear();
            escaped = false;
        } else {
            token += ch;
            escaped = false;
        }
    }

    // Check the last token
    if (!isKey && token.empty()) missingFields.push_back(keys.size() - 1);
    if (!token.empty() && token != "null") {
        if (token.size() > 1 && token.front() == '"' && token.back() == '"') {
            token = token.substr(1, token.size() - 2); // Remove quotes
        }
        values.push_back(token);
        valuesNA.push_back(false);
    } else {
        values.push_back("");
        valuesNA.push_back(true);
    }

    SEXP ans = PROTECT(Rf_allocVector(VECSXP, 2)); // List with two elements
    SEXP keysR = PROTECT(Rf_allocVector(STRSXP, keys.size()));
    SEXP valuesR = PROTECT(Rf_allocVector(STRSXP, values.size()));

    for (size_t j = 0; j < keys.size(); ++j) {
        SET_STRING_ELT(keysR, j, keysNA[j] ? NA_STRING : Rf_mkCharCE(keys[j].c_str(), CE_UTF8));
    }
    for (size_t j = 0; j < values.size(); ++j) {
        SET_STRING_ELT(valuesR, j, valuesNA[j] ? NA_STRING : Rf_mkCharCE(values[j].c_str(), CE_UTF8));
    }

    SET_VECTOR_ELT(ans, 0, keysR);
    SET_VECTOR_ELT(ans, 1, valuesR);

    // Keep the locations separate from NA: a JSON null is a valid value.
    if (!missingFields.empty()) {
        SEXP fields = PROTECT(Rf_allocVector(STRSXP, missingFields.size()));
        for (size_t j = 0; j < missingFields.size(); ++j) {
            SET_STRING_ELT(fields, j, STRING_ELT(keysR, missingFields[j]));
        }
        SET_VECTOR_ELT(missing, row, fields);
        UNPROTECT(1);
    }

    SEXP names = PROTECT(Rf_allocVector(STRSXP, 2));
    SET_STRING_ELT(names, 0, Rf_mkChar("keys"));
    SET_STRING_ELT(names, 1, Rf_mkChar("values"));
    Rf_setAttrib(ans, R_NamesSymbol, names);

    UNPROTECT(4);
    return ans;
}


//' Convert a ndJSON object
//'
//' Split a vector of JSON strings into a list of R objects.
//'
//' @param strVecSEXP A vector of JSON strings.
//'
//' @return A list with the same length as `x`, each containing two character vectors: `keys` and `values`.
//'
//' @keywords internal
extern "C" SEXP split_ndjson(SEXP strVecSEXP) {
    if (!Rf_isString(strVecSEXP)) {
        Rf_error("Input must be a character vector.");
    }

    int n = Rf_length(strVecSEXP);
    SEXP result = PROTECT(Rf_allocVector(VECSXP, n));
    SEXP missing = PROTECT(Rf_allocVector(VECSXP, n));

    // The input vector keeps each string alive. Pass its CHARSXP directly
    // instead of allocating and protecting a one-element vector per line.
    for (int i = 0; i < n; i++) {
        SET_VECTOR_ELT(result, i, split_json(STRING_ELT(strVecSEXP, i), missing, i));
    }

    Rf_setAttrib(result, Rf_install("missing_fields"), missing);
    UNPROTECT(2);
    return result;
}

