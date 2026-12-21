/*
* ModSecurity for Apache 2.x, http://www.modsecurity.org/
* Copyright (c) 2004-2022 Trustwave Holdings, Inc. (http://www.trustwave.com/)
*
* You may not use this file except in compliance with
* the License.  You may obtain a copy of the License at
*
*     http://www.apache.org/licenses/LICENSE-2.0
*
* If any of the files related to licensing are missing or if you have any
* other questions related to licensing please contact Trustwave Holdings, Inc.
* directly using the email address security@modsecurity.org.
*/

#include "modsecurity.h"
#include <ctype.h>
#include <sys/stat.h>

#include "msc_multipart.h"
#include "msc_util.h"
#include "msc_parsers.h"

static const char* mime_charset_special = "!#$%&+-^_`{}~";
static const char* attr_char_special = "!#$&+-.^_`~";

/**
 * Checks the charset label of filename* and its percent-decoded value
 * (len bytes, NUL bytes included). The label must be utf-8, iso-8859-1
 * or us-ascii, matched case-insensitively. Under iso-8859-1 the bytes
 * 0x80-0x9F are not accepted (the WHATWG Encoding Standard reads that
 * label as windows-1252, so backends disagree on them), under us-ascii
 * no byte 0x80 or above is. The value is not converted.
 * Returns 0 if the label and the value are accepted, 1 if the label is
 * not, and 2 if a byte of the value is not.
 */
static int filename_star_charset_check(const char *charset,
    const unsigned char *value, int len)
{
    int i;
    unsigned char lo = 0, hi = 0;

    if (strcasecmp(charset, "utf-8") == 0) {
        return 0;
    } else if (strcasecmp(charset, "iso-8859-1") == 0) {
        lo = 0x80; hi = 0x9f;
    } else if (strcasecmp(charset, "us-ascii") == 0) {
        lo = 0x80; hi = 0xff;
    } else {
        return 1;
    }

    for (i = 0; i < len; i++) {
        if ((value[i] >= lo) && (value[i] <= hi)) return 2;
    }
    return 0;
}

void validate_quotes(modsec_rec *msr, char *data, char quote)  {
    assert(msr != NULL);
    int i, len;

    if(msr->mpd == NULL)
        return;

    if(data == NULL)
        return;

    // if the value was enclosed in double quotes, then we don't care about
    // a single quote character within the name.
    if (quote == '"') {
        return;
    }

    len = strlen(data);

    for(i = 0; i < len; i++)   {

        if(data[i] == '\'') {
            if (msr->txcfg->debuglog_level >= 9) {
                msr_log(msr, 9, "Multipart: Invalid quoting detected: %s length %d bytes",
                        log_escape_nq(msr->mp, data), len);
            }
            msr->mpd->flag_invalid_quoting = 1;
        }
    }
}

/**
 * Returns 1 when the string holds an RFC 2047 encoded-word:
 * "=?" charset "?" ("B" / "b" / "Q" / "q") "?" encoded-text "?=". The
 * charset is any text without "?" (so it may be empty or carry an RFC 2231
 * language, e.g. "utf-8*en"); the encoded-text may be empty.
 */
static int contains_rfc2047_encoded_word(const char *s) {
    const char *p, *last_end = NULL;

    /* An encoded-word needs a "?=" after its "?B?" / "?Q?": the last one is
     * enough to know whether one follows.
     */
    for (p = s; (p = strstr(p, "?=")) != NULL; p++) {
        last_end = p;
    }
    if (last_end == NULL) return 0;

    for (p = s; (p = strstr(p, "=?")) != NULL; p++) {
        const char *q = p + 2;

        while ((*q != '\0') && (*q != '?')) q++; /* charset */
        if (*q == '\0') return 0;
        if (((q[1] == 'B') || (q[1] == 'b') || (q[1] == 'Q') || (q[1] == 'q'))
            && (q[2] == '?') && (last_end >= q + 3))
        {
            return 1;
        }
    }

    return 0;
}

#if 0
static char *multipart_construct_filename(modsec_rec *msr) {
    char c, *p, *q = msr->mpd->mpp->filename;
    char *filename;

    /* find the last backward slash and consider the
     * filename to be only what's right from it
     */
    p = strrchr(q, '\\');
    if (p != NULL) q = p + 1;

    /* do the same for the forward slash */
    p = strrchr(q, '/');
    if (p != NULL) q = p + 1;

    /* allow letters, digits and dots, replace
     * everything else with underscores
     */
    p = filename = apr_pstrdup(msr->mp, q);
    while((c = *p) != 0) {
        if (!( isalnum(c) || (c == '.') )) *p = '_';
        p++;
    }

    return filename;
}
#endif

/**
 * Returns 1 if a byte in the first len bytes of s is 0x00-0x1F or 0x7F.
 */
static int has_control_byte(const char *s, int len) {
    int i;
    for (i = 0; i < len; i++) {
        if ((unsigned char)s[i] < 0x20 || s[i] == 0x7f) return 1;
    }
    return 0;
}

/**
 * Returns 1 if the part has both filename and filename*, and they differ.
 */
int multipart_filenames_differ(const multipart_part *part) {
    return part->filename != NULL && part->filename_star != NULL
        && ((int)strlen(part->filename) != part->filename_star_len
            || memcmp(part->filename, part->filename_star, part->filename_star_len) != 0);
}

/**
 * Parses the Content-Disposition header value. *filename_param_space gets
 * bit 1 when "filename" or "filename*", and bit 2 when "name", has whitespace
 * before or after "=", which crude parsers looking for "filename=" miss and
 * parsers that want a token or a quoted string directly after "=" (e.g.
 * Werkzeug) drop.
 */
static int multipart_parse_content_disposition(modsec_rec *msr, char *c_d_value,
    int *filename_param_space)
{
    assert(msr != NULL);
    assert(c_d_value != NULL);
    assert(filename_param_space != NULL);
    char *p = NULL, *t = NULL;

    /* accept only what we understand */
    if (strncmp(c_d_value, "form-data", 9) != 0) {
        return -1;
    }

    /* see if there are any other parts to parse */

    p = c_d_value + 9;
    while((*p == '\t') || (*p == ' ')) p++;
    if (*p == '\0') return 1; /* this is OK */

    if (*p != ';') return -2;
    p++;

    /* parse the appended parts */

    while(*p != '\0') {
        char *name = NULL, *value = NULL, *start = NULL;

        /* go over the whitespace */
        while((*p == '\t') || (*p == ' ')) p++;
        if (*p == '\0') return -3;

        start = p;
        while((*p != '\0') && (*p != '=') && (*p != '\t') && (*p != ' ')) p++;
        if (*p == '\0') return -4;

        name = apr_pstrmemdup(msr->mp, start, (p - start));

        int space_before_eq = (*p != '=');
        while((*p == '\t') || (*p == ' ')) p++;
        if (*p == '\0') return -5;

        if (*p != '=') return -13;
        p++;

        int space_after_eq = ((*p == '\t') || (*p == ' '));
        if (space_before_eq || space_after_eq) {
            if ((strcmp(name, "filename") == 0) || (strcmp(name, "filename*") == 0)) {
                *filename_param_space |= 1;
            } else if (strcmp(name, "name") == 0) {
                *filename_param_space |= 2;
            }
        }

        while((*p == '\t') || (*p == ' ')) p++;
        if (*p == '\0') return -6;

        /* Accept both quotes as some backends will accept them, but
         * technically "'" is invalid and so flag_invalid_quoting is
         * set so the user can deal with it in the rules if they so wish.
         */

        char quote = '\0';
        if (strcmp(name, "filename*") == 0) {
            /* filename*=charset'[optional-language]'filename */
            /* Read beyond the charset and the optional language*/
            const char* start_of_charset = p;
            while ((*p != '\0') && (isalnum(*p) || (strchr(mime_charset_special, *p)))) {
                p++;
            }
            if ((*p != '\'') || (p == start_of_charset)) {
                /* A double quote where the charset should be (e.g. a quoted
                 * filename*="UTF-8''...") is a quoting problem; a missing or
                 * invalid charset alone (e.g. filename*=a.txt) is not.
                 * A single quote is left out on purpose: in this position
                 * it is the delimiter after an empty charset (e.g.
                 * filename*=''a.txt), which is a syntax error, and a
                 * single-quoted value (filename*='UTF-8''a.txt') cannot be
                 * told apart from it here.
                 */
                if (*p == '"') {
                    msr->mpd->flag_invalid_quoting = 1;
                }
                return -16; // Must be at least one legit char before ' for start of language
            }
            msr->mpd->mpp->filename_charset = apr_pstrmemdup(msr->mp, start_of_charset, (p - start_of_charset));
            if (msr->txcfg->debuglog_level >= 9) {
                msr_log(msr, 9, "Multipart: Content-Disposition filename* charset: %s",
                    log_escape_nq(msr->mp, msr->mpd->mpp->filename_charset));
            }
            p++;
            const char* start_of_language = p;
            /* RFC 8187 allows only an RFC 5646 language tag here (ASCII
             * letters, digits and '-') or nothing. Any other byte, such as
             * a quote, a backslash, ';', '=' or a blank, would let a parser
             * that does not handle filename* split the header differently,
             * so it is treated like a missing closing quote.
             */
            while ((*p != '\0') && (*p != '\'')) {
                if (!(((*p >= 'A') && (*p <= 'Z')) || ((*p >= 'a') && (*p <= 'z'))
                    || ((*p >= '0') && (*p <= '9')) || (*p == '-')))
                {
                    msr->mpd->flag_invalid_quoting = 1;
                    return -17; // Invalid character in the language
                }
                p++;
            }
            if (*p != '\'') {
                msr->mpd->flag_invalid_quoting = 1;
                return -17; // Single quote for end-of-language not found
            }
            msr->mpd->mpp->filename_language = apr_pstrmemdup(msr->mp, start_of_language, (p - start_of_language));
            if (msr->txcfg->debuglog_level >= 9) {
                msr_log(msr, 9, "Multipart: Content-Disposition filename* language: %s",
                    log_escape_nq(msr->mp, msr->mpd->mpp->filename_language));
            }
            p++;

            /* Now read what should be the actual filename */
            const char* start_of_filename = p;
            while ((*p != '\0') && (*p != ';')) {
                if (*p == '%') {
                    if ((*(p+1) == '\0') || (*(p+2) == '\0') || (!isxdigit(*(p+1))) || (!isxdigit(*(p+2)))) {
                        return -18;
                    }
                    p += 3;
                } else if (isalnum(*p) || strchr(attr_char_special, *p)) {
                    p++;
                } else {
                    /* a quote in the value, e.g. filename*=UTF-8''"a.txt" */
                    if ((*p == '"') || (*p == '\'')) {
                        msr->mpd->flag_invalid_quoting = 1;
                    }
                    return -19;
                }
            }
            value = apr_pstrmemdup(msr->mp, start_of_filename, p - start_of_filename);
        } else if ((*p == '"') || (*p == '\'')) {
            /* quoted */
            quote = *p; // remember which quote character was used for the value

            if (quote == '\'') {
                msr->mpd->flag_invalid_quoting = 1;
            }

            p++;
            if (*p == '\0') {
                msr->mpd->flag_invalid_quoting = 1;
                return -7; /* nothing after the opening quote */
            }

            start = p;
            value = apr_pstrdup(msr->mp, p);
            t = value;

            while(*p != '\0') {
                if (*p == '\\') {
                    if (*(p + 1) == '\0') {
                        /* improper escaping */
                        msr->mpd->flag_invalid_quoting = 1;
                        return -8;
                    }
                    /* Backends read a backslash in a field name in
                     * different ways (as an escape before any character,
                     * only before a quote, or as a plain character), so
                     * any backslash in a quoted name is a quoting problem.
                     * The file name keeps the tolerance below (Windows
                     * paths sent by old browsers).
                     */
                    if (strcmp(name, "name") == 0) {
                        if (msr->txcfg->debuglog_level >= 4) {
                            msr_log(msr, 4, "Multipart: Warning: backslash in a quoted "
                                "Content-Disposition name");
                        }
                        msr->mpd->flag_invalid_quoting = 1;
                    }
                    /* only quote and \ can be escaped */
                    if ((*(p + 1) == quote) || (*(p + 1) == '\\')) {
                        p++;
                    }
                    else {
                        /* improper escaping */

                        /* We allow for now because IE sends
                         * improperly escaped content and there's
                         * nothing we can do about it.
                         *
                         * return -9;
                         */
                    }
                }
                else if (*p == quote) {
                    *t = '\0';
                    break;
                }

                *(t++) = *(p++);
            }
            if (*p == '\0') {
                msr->mpd->flag_invalid_quoting = 1;
                return -10; /* closing quote not found */
            }

            p++; /* go over the quote at the end */

        } else {
            /* not quoted */

            start = p;
            while((*p != '\0') && (is_token_char(*p))) p++;
            value = apr_pstrmemdup(msr->mp, start, (p - start));

            /* "{" and "}" are token characters to RFC 2045 (and so to
             * is_token_char()) but not to RFC 9110. "*" is an RFC 9110 token
             * character, but RFC 2231 gives it a meaning in a parameter, and
             * the backends we measured drop or cut such a value. "'" is
             * handled by validate_quotes().
             */
            if (strpbrk(value, "{}*") != NULL) {
                if (msr->txcfg->debuglog_level >= 4) {
                    msr_log(msr, 4, "Multipart: Warning: invalid character in an unquoted "
                        "Content-Disposition value: %s", log_escape_nq(msr->mp, value));
                }
                msr->mpd->flag_invalid_quoting = 1;
            }
        }

        /* evaluate part */

        if (strcmp(name, "name") == 0) {

            validate_quotes(msr, value, quote);

            /* RFC 2047 does not allow an encoded-word in a quoted string,
             * but some backends decode one in a field name and read
             * another name than the rules see. The file name is not
             * checked: .NET sends a non-ASCII file name that way. An
             * unquoted value ends at "=" or "?", and the header is
             * rejected below.
             */
            if ((quote != '\0') && contains_rfc2047_encoded_word(value)) {
                if (msr->txcfg->debuglog_level >= 4) {
                    msr_log(msr, 4, "Multipart: Warning: RFC 2047 encoded-word in a quoted "
                        "Content-Disposition name: %s", log_escape_nq(msr->mp, value));
                }
                msr->mpd->flag_invalid_quoting = 1;
            }

            if (msr->mpd->mpp->name != NULL) {
                msr->mpd->flag_duplicate_part_header = 1;
                msr_log(msr, 4, "Multipart: Warning: Duplicate Content-Disposition name: %s",
                    log_escape_nq(msr->mp, value));
                return -14;
            }
            msr->mpd->mpp->name = value;

            if (msr->txcfg->debuglog_level >= 9) {
                msr_log(msr, 9, "Multipart: Content-Disposition name: %s",
                    log_escape_nq(msr->mp, value));
            }
        }
        else if (strcmp(name, "filename") == 0) {
            // check if the 'filename' (and not the `filename*`) is already added from the header, if yes then return error
            if (msr->mpd->mpp->filename != NULL) {
                msr->mpd->flag_duplicate_part_header = 1;
                msr_log(msr, 4, "Multipart: Warning: Duplicate Content-Disposition filename: %s",
                    log_escape_nq(msr->mp, value));
                return -15;
            }
            else {
                validate_quotes(msr, value, quote);

                msr->mpd->mpp->filename = apr_pstrdup(msr->mp, value);

                if (msr->txcfg->debuglog_level >= 9) {
                    msr_log(msr, 9, "Multipart: Content-Disposition filename: %s",
                        log_escape_nq(msr->mp, value));
                }
            }
        } else if (strcmp(name, "filename*") == 0) {
            // check if the 'filename*' (and not the `filename`) is already added from the header, if yes then return error
            if (msr->mpd->mpp->filename_star != NULL) {
                msr->mpd->flag_duplicate_part_header = 1;
                msr_log(msr, 4,
                    "Multipart: Warning: Duplicate Content-Disposition filename*: %s.",  log_escape_nq(msr->mp, value));
                return -15;
            }
            int invalid_count = 0;
            int changed = 0;
            char *decoded_value = apr_pstrdup(msr->mp, value);
            int decoded_len = urldecode_nonstrict_inplace_ex_plus((unsigned char *)decoded_value, strlen(decoded_value), 0, &invalid_count, &changed);
            int charset_check = filename_star_charset_check(msr->mpd->mpp->filename_charset,
                (const unsigned char *)decoded_value, decoded_len);
            if (charset_check != 0) {
                msr->mpd->flag_invalid_part = 1;
                msr_log(msr, 4, (charset_check == 1)
                    ? "Multipart: Warning: filename* charset not allowed: %s."
                    : "Multipart: Warning: filename* byte not allowed under charset %s.",
                    log_escape_nq(msr->mp, msr->mpd->mpp->filename_charset));
            }
            if (invalid_count > 0) {
                msr->mpd->flag_invalid_part = 1;
            }
            msr->mpd->mpp->filename_star = apr_pstrmemdup(msr->mp, decoded_value, decoded_len);
            msr->mpd->mpp->filename_star_len = decoded_len;
            if (msr->txcfg->debuglog_level >= 9) {
                msr_log(msr, 9, "Multipart: Content-Disposition filename*: %s.",
                    log_escape_nq_ex(msr->mp, decoded_value, decoded_len));
            }
        }
        else return -11;

        if (*p != '\0') {
            const char *after_value = p;
            int name_or_filename = (strcmp(name, "name") == 0)
                || (strcmp(name, "filename") == 0);

            /* Whitespace after an unquoted name value: parsers that read
             * the value up to the next ";" keep the whitespace in the name
             * (name=id ; ... becomes "id ").
             */
            if ((quote == '\0') && (strcmp(name, "name") == 0)
                && ((*p == '\t') || (*p == ' ')))
            {
                msr_log(msr, 4, "Multipart: Warning: whitespace after the unquoted "
                    "Content-Disposition name value");
                msr->mpd->flag_invalid_quoting = 1;
            }

            while((*p == '\t') || (*p == ' ')) p++;
            /* the next character must be a zero or a semi-colon */
            if (*p == '\0') {
                /* Trailing whitespace after the name or filename value:
                 * parsers that want the value to end the header or to be
                 * followed by "; " do not see the parameter.
                 */
                if ((p != after_value) && name_or_filename) {
                    msr_log(msr, 4, "Multipart: Warning: trailing whitespace after the "
                        "Content-Disposition %s value", name);
                    msr->mpd->flag_invalid_quoting = 1;
                }
                return 1; /* this is OK */
            }
            if (*p != ';') {
                p--;
                /* A quote is a quoting problem both before the bad character
                 * (a quoted value followed by more data, e.g. name="a"b) and
                 * as the bad character itself (a quote after an unquoted
                 * value or after whitespace, e.g. name=a"b" or
                 * name="a" 'b').
                 */
                if (*p == '\'' || *p == '\"' || p[1] == '\'' || p[1] == '\"') {
                    if (msr->txcfg->debuglog_level >= 9) {
                        msr_log(msr, 9, "Multipart: Invalid quoting detected: %s length %zu bytes",
                                log_escape_nq(msr->mp, p), strlen(p));
                    }
                    msr->mpd->flag_invalid_quoting = 1;
                }
                // p++;
                return -12;
            }
            /* Another parameter after the filename value: only "; " right
             * after the value lets every backend see the end of the value
             * (some read "a";name=… or "a" ;… as part of it, and some want a
             * space, not a tab, after the ";").
             */
            if ((strcmp(name, "filename") == 0) && (*(p + 1) != '\0')
                && !((p == after_value) && (*(p + 1) == ' ')))
            {
                if (msr->txcfg->debuglog_level >= 4) {
                    msr_log(msr, 4, "Multipart: Warning: filename value not followed by \"; \"");
                }
                msr->mpd->flag_invalid_quoting = 1;
            }

            p++; /* move over the semi-colon */

            /* A semicolon that ends the header after the name or filename
             * value hides the parameter from the same parsers.
             */
            if ((*p == '\0') && name_or_filename) {
                msr_log(msr, 4, "Multipart: Warning: trailing semicolon after the "
                    "Content-Disposition %s value", name);
                msr->mpd->flag_invalid_quoting = 1;
            }
        }

        /* loop will stop when (*p == '\0') */
    }

    return 1;
}

/**
 * Records the complete value of a folded part header in the part header
 * line, once the header has ended.
 */
static void multipart_finish_folded_header(modsec_rec *msr) {
    multipart_part *mpp = msr->mpd->mpp;

    if (mpp->folded_value == NULL) return;

    if ((mpp->last_header_line != NULL) && (mpp->last_header_name != NULL)) {
        mpp->last_header_line = apr_psprintf(msr->mp, "%s: %s",
            mpp->last_header_name, mpp->folded_value);
    }

    mpp->folded_value = NULL;
    mpp->folded_value_len = 0;
    mpp->folded_value_size = 0;
}

/**
 *
 */
static int multipart_process_part_header(modsec_rec *msr, char **error_msg) {
    assert(msr != NULL);
    assert(error_msg != NULL);
    int i, len, rc;

    *error_msg = NULL;

    /* Check for nul bytes. */
    len = MULTIPART_BUF_SIZE - msr->mpd->bufleft;
    for(i = 0; i < len; i++) {
        if (msr->mpd->buf[i] == '\0') {
            *error_msg = apr_psprintf(msr->mp, "Multipart: Nul byte in part headers.");
            return -1;
        }
    }

    /* The buffer is data so increase the data length counter. */
    msr->msc_reqbody_no_files_length += (MULTIPART_BUF_SIZE - msr->mpd->bufleft);

    if (len > 1) {
        if (msr->mpd->buf[len - 2] == '\r') {
            msr->mpd->flag_crlf_line = 1;
        } else {
            msr->mpd->flag_lf_line = 1;
        }
    } else {
        msr->mpd->flag_lf_line = 1;
    }

    /* A CR is allowed only in the CRLF that ends the line. Backends that
     * end a header line at a bare CR read the part headers differently.
     */
    {
        int content_len = len;
        if ((content_len > 0) && (msr->mpd->buf[content_len - 1] == '\n')) {
            content_len--;
            if ((content_len > 0) && (msr->mpd->buf[content_len - 1] == '\r')) {
                content_len--;
            }
        }
        if ((content_len > 0) && (memchr(msr->mpd->buf, '\r', content_len) != NULL)) {
            msr->mpd->flag_invalid_part = 1;
            msr_log(msr, 4, "Multipart: Warning: CR not followed by LF in a part header line.");
        }
    }

    /* Is this an empty line? */
    if (   ((msr->mpd->buf[0] == '\r')
                &&(msr->mpd->buf[1] == '\n')
                &&(msr->mpd->buf[2] == '\0') )
            || ((msr->mpd->buf[0] == '\n')
                &&(msr->mpd->buf[1] == '\0') ) )
    { /* Empty line. */
        char *header_value = NULL;
        int filename_param_space = 0;

        multipart_finish_folded_header(msr);

        header_value = (char *)apr_table_get(msr->mpd->mpp->headers, "Content-Disposition");
        if (header_value == NULL) {
            *error_msg = apr_psprintf(msr->mp, "Multipart: Part missing Content-Disposition header.");
            return -1;
        }

        rc = multipart_parse_content_disposition(msr, header_value, &filename_param_space);
        if (rc < 0) {
            *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid Content-Disposition header (%d): %s.",
                    rc, log_escape_nq(msr->mp, header_value));
            return -1;
        }

        if (msr->mpd->mpp->name == NULL) {
            *error_msg = apr_psprintf(msr->mp, "Multipart: Content-Disposition header missing name field.");
            return -1;
        }

        /* Backends disagree on which of filename and filename* they use
         * (PHP takes filename, RFC 2231 decoders take filename*). Both
         * are inspected; set TX:MSC_MULTIPART_FILENAME_MISMATCH when they
         * differ. The flag is not part of MULTIPART_STRICT_ERROR; rule
         * 200005 in modsecurity.conf-recommended blocks on it.
         */
        if (multipart_filenames_differ(msr->mpd->mpp)) {
            msre_op_set_tx_flag(msr, "MSC_MULTIPART_FILENAME_MISMATCH");
            msr_log(msr, 4, "Multipart: Warning: filename and filename* differ: %s / %s. "
                "Set TX.MSC_MULTIPART_FILENAME_MISMATCH to 1.",
                log_escape_nq(msr->mp, msr->mpd->mpp->filename),
                log_escape_nq_ex(msr->mp, msr->mpd->mpp->filename_star,
                    msr->mpd->mpp->filename_star_len));
        }

        /* Strict: an empty filename* next to a non-empty filename, or a
         * control byte in either value, is an invalid part.
         */
        if ((msr->mpd->mpp->filename_star != NULL && msr->mpd->mpp->filename_star_len == 0
                && msr->mpd->mpp->filename != NULL && msr->mpd->mpp->filename[0] != '\0')
            || (msr->mpd->mpp->filename != NULL
                && has_control_byte(msr->mpd->mpp->filename, strlen(msr->mpd->mpp->filename)))
            || (msr->mpd->mpp->filename_star != NULL
                && has_control_byte(msr->mpd->mpp->filename_star, msr->mpd->mpp->filename_star_len)))
        {
            msr->mpd->flag_invalid_part = 1;
            msr_log(msr, 4, "Multipart: Warning: empty filename* or control byte in "
                "filename/filename* of part \"%s\".", log_escape_nq(msr->mp, msr->mpd->mpp->name));
        }

        /* Some parsers use crude methods to extract the name and filename
         * values from the C-D header. We need to check for the case where they
         * didn't understand C-D but we did: whitespace before or after the
         * "=" of "name", "filename" or "filename*". Each parameter is checked
         * on its own, so the presence of the other one (or of "filename="
         * somewhere else in the header, e.g. inside the name value) does not
         * hide it.
         */
        if (filename_param_space) {
            *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid Content-Disposition header (%s).",
                (filename_param_space & 1) ? "filename" : "name");
            return -1;
        }

        /* RFC 7578 (4.2) does not allow filename* in multipart/form-data:
         * a part with filename* needs a non-empty filename. A part that
         * carries filename* (whatever its value) with no filename, or with
         * an empty one, is flagged as invalid, so that MULTIPART_STRICT_ERROR
         * catches it: backends which decode filename* treat it as a file
         * upload. Its type does not change: without filename it stays a form
         * field (its value goes to ARGS, as backends which only know
         * filename= read it), with an empty filename it stays a file, so
         * FILES and @inspectFile keep seeing it. The log names the part, not
         * the decoded filename* value, which can hold CR/LF.
         */
        if (msr->mpd->mpp->filename_star != NULL
            && (msr->mpd->mpp->filename == NULL || msr->mpd->mpp->filename[0] == '\0'))
        {
            msr->mpd->flag_invalid_part = 1;
            msr_log(msr, 4, "Multipart: Warning: filename* without a non-empty "
                "filename in Content-Disposition, part \"%s\".",
                log_escape_nq(msr->mp, msr->mpd->mpp->name));
        }

        if (msr->mpd->mpp->filename != NULL) {
            msr->mpd->mpp->type = MULTIPART_FILE;
        } else {
            msr->mpd->mpp->type = MULTIPART_FORMDATA;
        }

        /* A part that declares a multipart media type of its own holds a
         * nested multipart body. It is not parsed (at any depth), so the
         * files inside it never reach FILES, while some backends unpack
         * them, whatever the part's filename says. Report every such
         * part; its body is still passed on as an opaque value (ARGS, or
         * FILES for a file part), and its headers to
         * MULTIPART_PART_HEADERS.
         * MULTIPART_INVALID_PART makes the reason visible in the message
         * of the recommended strict-validation rule, and level 3 puts
         * the first such line into the error log. A level 3 line is also
         * an alert, so the first such part makes the request relevant
         * for SecAuditEngine RelevantOnly and SecUploadKeepFiles
         * RelevantOnly, even where the strict-validation rule is not
         * active.
         *
         * This also rejects an ordinary saved web page (.mht), which is
         * uploaded as a file part with multipart/related; a site that
         * accepts such uploads needs an exception.
         */
        header_value = (char *)apr_table_get(msr->mpd->mpp->headers, "Content-Type");
        if (header_value != NULL) {
            const unsigned char *ct = (const unsigned char *)header_value;
            /* Skip every leading byte up to 0x20 and every leading byte
             * from 0x80 up: backends trim control characters and
             * (Unicode) white space from a header value before they read
             * the media type.
             */
            while ((*ct != '\0') && ((*ct <= 0x20) || (*ct >= 0x80))) ct++;
            /* A multipart media type, matched case-insensitively:
             * "multipart" followed by '/', by ';', by a skipped byte or
             * by the end of the value (a bare "multipart"). If the
             * first 9 bytes match, ct[9] exists: it is the next byte or
             * the terminating NUL.
             */
            if ((strncasecmp((const char *)ct, "multipart", 9) == 0)
                && ((ct[9] == '/') || (ct[9] == ';')
                    || (ct[9] <= 0x20) || (ct[9] >= 0x80))) {
                /* Level 3 reaches the error log: write it once per request. */
                msr_log(msr, (msr->mpd->flag_nested_multipart == 0) ? 3 : 4,
                    "Multipart: Invalid part (nested multipart body is not "
                    "inspected): name \"%s\", Content-Type: %s",
                    log_escape(msr->mp, msr->mpd->mpp->name),
                    log_escape(msr->mp, header_value));
                msr->mpd->flag_nested_multipart = 1;
                msr->mpd->flag_invalid_part = 1;
            }
        }

        msr->mpd->mpp_state = 1;
        msr->mpd->mpp_substate_part_data_read = 0;
        msr->mpd->mpp->last_header_name = NULL;

        /* Record the last part header line in the collection */
        if (msr->mpd->mpp->last_header_line != NULL) {
            *(char **)apr_array_push(msr->mpd->mpp->header_lines) = msr->mpd->mpp->last_header_line;
            msr_log(msr, 9, "Multipart: Added part header line \"%s\"", msr->mpd->mpp->last_header_line);
        }

        /* MULTIPART_PART_HEADERS gives every header line of the part its
         * own copy of the part name. The lines themselves were counted as
         * body data above, the name copies were not: count them against
         * SecRequestBodyNoFilesLimit too. Once the limit is exceeded the
         * request body is in error (see modsecurity_request_body_store()
         * and modsecurity_request_body_end()), and the header lines over the
         * limit are not kept, so the copies stay bounded also for the rules
         * of phases 3 to 5, which still run on the error response.
         */
        {
            apr_size_t name_len = strlen(msr->mpd->mpp->name);
            apr_size_t lines = (apr_size_t)msr->mpd->mpp->header_lines->nelts;
            apr_size_t limit = (apr_size_t)msr->txcfg->reqbody_no_files_limit;
            apr_size_t fit;

            if (msr->msc_reqbody_no_files_length > limit) {
                /* Already over the limit: keep no line of this part. */
                msr->mpd->mpp->header_lines->nelts = 0;
            } else if ((name_len > 0) && (lines > 0)) {
                fit = (limit - msr->msc_reqbody_no_files_length) / name_len;
                if (lines <= fit) {
                    msr->msc_reqbody_no_files_length += lines * name_len;
                } else {
                    /* Keep the lines under the limit, count the first one
                     * over it, as v3 does.
                     */
                    msr->msc_reqbody_no_files_length += (fit + 1) * name_len;
                    msr->mpd->mpp->header_lines->nelts = (int)fit;
                    msr_log(msr, 4, "Multipart: MULTIPART_PART_HEADERS reached "
                        "SecRequestBodyNoFilesLimit (%ld), %" APR_SIZE_T_FMT
                        " of %" APR_SIZE_T_FMT " part header lines kept.",
                        msr->txcfg->reqbody_no_files_limit, fit, lines);
                }
            }
        }
    } else {
        /* Header line. */

        if (isspace(msr->mpd->buf[0])) {
            multipart_part *mpp = msr->mpd->mpp;
            const char *header_value = NULL;
            char *data;
            apr_size_t data_len, new_len;

            /* header folding, add data to the header we are building */
            msr->mpd->flag_header_folding = 1;

            /* RFC-2557 states header folding is SP / HTAB, but PHP and
             * perhaps others will take any whitespace.  So, we accept,
             * but with a flag set.
             */
            if ((msr->mpd->buf[0] != '\t') && (msr->mpd->buf[0] != ' ')) {
                msr->mpd->flag_invalid_header_folding = 1;
            }

            if (msr->mpd->mpp->last_header_name == NULL) {
                /* we are not building a header at this moment */
                *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid part header (folding error).");
                return -1;
            }

            /* locate the beginning of data */
            data = msr->mpd->buf;
            while(isspace(*data)) {
                /* Flag invalid header folding if an invalid RFC-2557 character is used anywhere
                 * in the folding prefix.
                 */
                if ((*data != '\t') && (*data != ' ')) {
                    msr->mpd->flag_invalid_header_folding = 1;
                }
                data++;
            }

            /* the continuation without its line ending */
            data_len = strlen(data);
            if ((data_len > 0) && (data[data_len - 1] == '\n')) {
                data_len--;
                if ((data_len > 0) && (data[data_len - 1] == '\r')) {
                    data_len--;
                }
            }

            /* The value is built in one buffer per header that grows by
             * doubling, instead of a new copy of the whole value for every
             * continuation line. The part header line is recorded once the
             * header ends (multipart_finish_folded_header()).
             */
            if (mpp->folded_value == NULL) {
                header_value = apr_table_get(mpp->headers, mpp->last_header_name);
                mpp->folded_value_len = (header_value != NULL) ? strlen(header_value) : 0;
                mpp->folded_value_size = 0;
            }

            if (msr->txcfg->debuglog_level >= 9) {
                msr_log(msr, 9, "Multipart: Continued folder header \"%s\" with \"%s\"",
                    log_escape(msr->mp, mpp->last_header_name),
                    log_escape(msr->mp, data));
            }

            new_len = mpp->folded_value_len + 1 + data_len;
            if (new_len > MULTIPART_BUF_SIZE) {
                *error_msg = apr_psprintf(msr->mp, "Multipart: Part header too long.");
                return -1;
            }

            if (new_len + 1 > mpp->folded_value_size) {
                apr_size_t new_size = mpp->folded_value_size * 2;
                char *new_buf;

                if (new_size < new_len + 1) new_size = new_len + 1;
                if (new_size > MULTIPART_BUF_SIZE + 1) new_size = MULTIPART_BUF_SIZE + 1;
                new_buf = apr_palloc(msr->mp, new_size);
                if (mpp->folded_value != NULL) {
                    memcpy(new_buf, mpp->folded_value, mpp->folded_value_len);
                } else if (mpp->folded_value_len > 0) {
                    memcpy(new_buf, header_value, mpp->folded_value_len);
                }
                mpp->folded_value = new_buf;
                mpp->folded_value_size = new_size;

                /* the table holds the buffer, which is then updated in place */
                apr_table_setn(mpp->headers, mpp->last_header_name, mpp->folded_value);
            }

            mpp->folded_value[mpp->folded_value_len] = ' ';
            memcpy(mpp->folded_value + mpp->folded_value_len + 1, data, data_len);
            mpp->folded_value_len = new_len;
            mpp->folded_value[new_len] = '\0';

        } else {
            char *header_name, *header_value, *data;

            /* new header */

            multipart_finish_folded_header(msr);

            /* Record the most recently-seen part header line in the collection */
            if (msr->mpd->mpp->last_header_line != NULL) {
                *(char **)apr_array_push(msr->mpd->mpp->header_lines) = msr->mpd->mpp->last_header_line;
                msr_log(msr, 9, "Multipart: Added part header line \"%s\"", msr->mpd->mpp->last_header_line);
            }

            data = msr->mpd->buf;

            msr->mpd->mpp->last_header_line = apr_pstrdup(msr->mp, data);
            remove_lf_crlf_inplace(msr->mpd->mpp->last_header_line);

            while((*data != ':') && (*data != '\0')) data++;
            if (*data == '\0') {
                *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid part header (colon missing): %s.",
                    log_escape_nq(msr->mp, msr->mpd->buf));
                return -1;
            }

            /* extract header name */
            header_name = apr_pstrmemdup(msr->mp, msr->mpd->buf, (data - msr->mpd->buf));
            if (data == msr->mpd->buf) {
                *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid part header (header name missing).");

                 return -1;
            }

            /* check if multipart header contains any invalid characters */
            char *ch = header_name;
            while(*ch != '\0') {
                if (*ch < 33 || *ch > 126) {
                    *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid part header (contains invalid character).");
                    return -1;
                }
                ch++;
            }

            /* extract the value value */
            data++;
            while((*data == '\t') || (*data == ' ')) data++;
            header_value = apr_pstrdup(msr->mp, data);
            remove_lf_crlf_inplace(header_value);

            /* error if the name already exists */
            if (apr_table_get(msr->mpd->mpp->headers, header_name) != NULL) {
                msr->mpd->flag_duplicate_part_header = 1;
                *error_msg = apr_psprintf(msr->mp, "Multipart: Duplicate part header: %s.",
                    log_escape_nq(msr->mp, header_name));
                return -1;
            }

            apr_table_setn(msr->mpd->mpp->headers, header_name, header_value);
            msr->mpd->mpp->last_header_name = header_name;

            if (msr->txcfg->debuglog_level >= 9) {
                msr_log(msr, 9, "Multipart: Added part header \"%s\" \"%s\"",
                    log_escape(msr->mp, header_name),
                    log_escape(msr->mp, header_value));
            }
        }
    }

    return 1;
}

/**
 *
 */
static int multipart_process_part_data(modsec_rec *msr, char **error_msg) {
    assert(msr != NULL);
    assert(error_msg != NULL);
    char *p = msr->mpd->buf + (MULTIPART_BUF_SIZE - msr->mpd->bufleft);
    char localreserve[2] = { '\0', '\0' }; /* initialized to quiet warning */
    int bytes_reserved = 0;

    *error_msg = NULL;

    msr->mpd->mpp_substate_part_data_read = 1;

    /* Preserve some bytes for later. */
    if (   ((MULTIPART_BUF_SIZE - msr->mpd->bufleft) >= 1)
        && (*(p - 1) == '\n') )
    {
        if (   ((MULTIPART_BUF_SIZE - msr->mpd->bufleft) >= 2)
            && (*(p - 2) == '\r') )
        {
            /* Two bytes. */
            bytes_reserved = 2;
            localreserve[0] = *(p - 2);
            localreserve[1] = *(p - 1);
            msr->mpd->bufleft += 2;
            *(p - 2) = 0;
        } else {
            /* Only one byte. */
            bytes_reserved = 1;
            localreserve[0] = *(p - 1);
            localreserve[1] = 0;
            msr->mpd->bufleft += 1;
            *(p - 1) = 0;
        }
    }

    /* add data to the part we are building */
    if (msr->mpd->mpp->type == MULTIPART_FILE) {
        int extract = msr->upload_extract_files;

        /* remember where we started */
        if (msr->mpd->mpp->length == 0) {
            msr->mpd->mpp->offset = msr->mpd->buf_offset;
        }

        /* check if the file limit has been reached */
        if (extract && (msr->mpd->nfiles >= msr->txcfg->upload_file_limit)) {
            if (msr->mpd->flag_file_limit_exceeded == 0) {
                *error_msg = apr_psprintf(msr->mp,
                            "Multipart: Upload file limit exceeded "
                            "SecUploadFileLimit %d.",
                            msr->txcfg->upload_file_limit);
                msr_log(msr, 3, "%s", *error_msg);

                msr->mpd->flag_file_limit_exceeded = 1;
            }

            extract = 0;
        }

        /* only store individual files on disk if we are going
         * to keep them or if we need to have them approved later
         */
        if (extract) {
            /* first create a temporary file if we don't have it already */
            if (msr->mpd->mpp->tmp_file_fd == 0) {
                /* construct temporary file name */
                msr->mpd->mpp->tmp_file_name = apr_psprintf(msr->mp, "%s/%s-%s-file-XXXXXX",
                    msr->txcfg->tmp_dir, current_filetime(msr->mp), msr->txid);
                msr->mpd->mpp->tmp_file_fd = msc_mkstemp_ex(msr->mpd->mpp->tmp_file_name, msr->txcfg->upload_filemode);

                /* do we have an opened file? */
                if (msr->mpd->mpp->tmp_file_fd < 0) {
                    *error_msg = apr_psprintf(msr->mp, "Multipart: Failed to create file: %s",
                        log_escape_nq(msr->mp, msr->mpd->mpp->tmp_file_name));
                    return -1;
                }

                /* keep track of the files count */
                msr->mpd->nfiles++;

                if (msr->txcfg->debuglog_level >= 4) {
                    msr_log(msr, 4,
                        "Multipart: Created temporary file %d (mode %04o): %s",
                        msr->mpd->nfiles,
                        (unsigned int)msr->txcfg->upload_filemode,
                        log_escape_nq(msr->mp, msr->mpd->mpp->tmp_file_name));
                }
            }

            /* write the reserve first */
            if (msr->mpd->reserve[0] != 0) {
                if (write(msr->mpd->mpp->tmp_file_fd, &msr->mpd->reserve[1], msr->mpd->reserve[0]) != msr->mpd->reserve[0]) {
                    *error_msg = apr_psprintf(msr->mp, "Multipart: writing to \"%s\" failed",
                        log_escape(msr->mp, msr->mpd->mpp->tmp_file_name));
                    return -1;
                }

                msr->mpd->mpp->tmp_file_size += msr->mpd->reserve[0];
                msr->mpd->mpp->length += msr->mpd->reserve[0];
            }

            /* write data to the file */
            if (write(msr->mpd->mpp->tmp_file_fd, msr->mpd->buf, MULTIPART_BUF_SIZE - msr->mpd->bufleft)
                != (MULTIPART_BUF_SIZE - msr->mpd->bufleft))
            {
                *error_msg = apr_psprintf(msr->mp, "Multipart: writing to \"%s\" failed",
                    log_escape(msr->mp, msr->mpd->mpp->tmp_file_name));
                return -1;
            }

            msr->mpd->mpp->tmp_file_size += (MULTIPART_BUF_SIZE - msr->mpd->bufleft);
            msr->mpd->mpp->length += (MULTIPART_BUF_SIZE - msr->mpd->bufleft);
        } else {
            /* just keep track of the file size */
            msr->mpd->mpp->tmp_file_size += (MULTIPART_BUF_SIZE - msr->mpd->bufleft) + msr->mpd->reserve[0];
            msr->mpd->mpp->length += (MULTIPART_BUF_SIZE - msr->mpd->bufleft)  + msr->mpd->reserve[0];
        }
    }
    else if (msr->mpd->mpp->type == MULTIPART_FORMDATA) {
        value_part_t *value_part = apr_pcalloc(msr->mp, sizeof(value_part_t));

        /* The buffer contains data so increase the data length counter. */
        msr->msc_reqbody_no_files_length += (MULTIPART_BUF_SIZE - msr->mpd->bufleft) + msr->mpd->reserve[0];

        /* add this part to the list of parts */

        /* remember where we started */
        if (msr->mpd->mpp->length == 0) {
            msr->mpd->mpp->offset = msr->mpd->buf_offset;
        }

        if (msr->mpd->reserve[0] != 0) {
            value_part->data = apr_palloc(msr->mp, (MULTIPART_BUF_SIZE - msr->mpd->bufleft) + msr->mpd->reserve[0]);
            memcpy(value_part->data, &(msr->mpd->reserve[1]), msr->mpd->reserve[0]);
            memcpy(value_part->data + msr->mpd->reserve[0], msr->mpd->buf, (MULTIPART_BUF_SIZE - msr->mpd->bufleft));

            value_part->length = (MULTIPART_BUF_SIZE - msr->mpd->bufleft) + msr->mpd->reserve[0];
            msr->mpd->mpp->length += value_part->length;
        } else {
            value_part->length = (MULTIPART_BUF_SIZE - msr->mpd->bufleft);
            value_part->data = apr_pstrmemdup(msr->mp, msr->mpd->buf, value_part->length);
            msr->mpd->mpp->length += value_part->length;
        }

        *(value_part_t **)apr_array_push(msr->mpd->mpp->value_parts) = value_part;

        if (msr->txcfg->debuglog_level >= 9) {
            msr_log(msr, 9, "Multipart: Added data to variable: %s",
                log_escape_nq_ex(msr->mp, value_part->data, value_part->length));
        }
    }
    else {
        *error_msg = apr_psprintf(msr->mp, "Multipart: unknown part type %d", msr->mpd->mpp->type);
        return -1;
    }

    /* store the reserved bytes to the multipart
     * context so that they don't get lost
     */
    if (bytes_reserved) {
        msr->mpd->reserve[0] = bytes_reserved;
        msr->mpd->reserve[1] = localreserve[0];
        msr->mpd->reserve[2] = localreserve[1];
        msr->mpd->buf_offset += bytes_reserved;
    }
    else {
        msr->mpd->buf_offset -= msr->mpd->reserve[0];
        msr->mpd->reserve[0] = 0;
    }

    return 1;
}

/**
 *
 */
static char *multipart_combine_value_parts(modsec_rec *msr, apr_array_header_t *value_parts) {
    assert(msr != NULL);
    assert(value_parts != NULL);
    value_part_t **parts = NULL;
    char *rval = apr_palloc(msr->mp, msr->mpd->mpp->length + 1);
    unsigned long int offset;
    int i;

    if (rval == NULL) return NULL;

    offset = 0;
    parts = (value_part_t **)value_parts->elts;
    for(i = 0; i < value_parts->nelts; i++) {
        if (offset + parts[i]->length <= msr->mpd->mpp->length) {
            memcpy(rval + offset, parts[i]->data, parts[i]->length);
            offset += parts[i]->length;
        }
    }
    rval[offset] = '\0';

    return rval;
}

/**
 *
 */
static int multipart_process_boundary(modsec_rec *msr, int last_part, char **error_log) {
    assert(msr != NULL);
    /* if there was a part being built finish it */
    if (msr->mpd->mpp != NULL) {
        /* close the temp file */
        if ((msr->mpd->mpp->type == MULTIPART_FILE)
            &&(msr->mpd->mpp->tmp_file_name != NULL)
            &&(msr->mpd->mpp->tmp_file_fd != 0))
        {
            close(msr->mpd->mpp->tmp_file_fd);
            msr->mpd->mpp->tmp_file_fd = -1;
        }

        if (msr->mpd->mpp->type != MULTIPART_FILE) {
            /* now construct a single string out of the parts */
            msr->mpd->mpp->value = multipart_combine_value_parts(msr, msr->mpd->mpp->value_parts);
            if (msr->mpd->mpp->value == NULL) return -1;
        }

        if (msr->mpd->mpp->name) {
            /* add the part to the list of parts */
            *(multipart_part **)apr_array_push(msr->mpd->parts) = msr->mpd->mpp;
            if (msr->mpd->mpp->type == MULTIPART_FILE) {
                if (msr->txcfg->debuglog_level >= 9) {
                    msr_log(msr, 9, "Multipart: Added file part %pp to the list: name \"%s\" "
                        "file name \"%s\" (offset %u, length %u)",
                        msr->mpd->mpp, log_escape(msr->mp, msr->mpd->mpp->name),
                        log_escape(msr->mp, msr->mpd->mpp->filename),
                        msr->mpd->mpp->offset, msr->mpd->mpp->length);
                }
            }
            else {
                if (msr->txcfg->debuglog_level >= 9) {
                    msr_log(msr, 9, "Multipart: Added part %pp to the list: name \"%s\" "
                        "(offset %u, length %u)", msr->mpd->mpp, log_escape(msr->mp, msr->mpd->mpp->name),
                        msr->mpd->mpp->offset, msr->mpd->mpp->length);
                }
            }
        }
        else {
            msr->mpd->flag_invalid_part = 1;
            msr_log(msr, 3, "Multipart: Skipping invalid part %pp (part name missing): "
                "(offset %u, length %u)", msr->mpd->mpp,
                msr->mpd->mpp->offset, msr->mpd->mpp->length);
        }

        msr->mpd->mpp = NULL;
    }

    if (last_part == 0) {
        /* start building a new part */
        msr->mpd->mpp = (multipart_part *)apr_pcalloc(msr->mp, sizeof(multipart_part));
        if (msr->mpd->mpp == NULL) return -1;
        msr->mpd->mpp->type = MULTIPART_FORMDATA;
        msr->mpd->mpp_state = 0;
        msr->mpd->mpp_substate_part_data_read = 0;

        msr->mpd->mpp->headers = apr_table_make(msr->mp, 10);
        if (msr->mpd->mpp->headers == NULL) return -1;
        msr->mpd->mpp->last_header_name = NULL;
        msr->mpd->mpp->last_header_line = NULL;
        msr->mpd->mpp->header_lines = apr_array_make(msr->mp, 2, sizeof(char *));
        if (msr->mpd->mpp->header_lines == NULL) return -1;

        msr->mpd->reserve[0] = 0;
        msr->mpd->reserve[1] = 0;
        msr->mpd->reserve[2] = 0;
        msr->mpd->reserve[3] = 0;

        msr->mpd->mpp->value_parts = apr_array_make(msr->mp, 10, sizeof(value_part_t *));
    }

    return 1;
}

static int multipart_boundary_characters_valid(char *boundary) {
    unsigned char *p = (unsigned char *)boundary;
    unsigned char c;

    if (p == NULL) return -1;

    while ((c = *p) != '\0') {
        // Check against allowed list defined in RFC2046 page 21
        if (!(
            ('0' <= c && c <= '9')
            || ('A' <= c && c <= 'Z')
            || ('a' <= c && c <= 'z')
            || (c == ' ' && *(p + 1) != '\0') // space allowed, but not as last character
            || c == '\''
            || c == '('
            || c == ')'
            || c == '+'
            || c == '_'
            || c == ','
            || c == '-'
            || c == '.'
            || c == '/'
            || c == ':'
            || c == '='
            || c == '?'
            )) {
            return 0;
        }

        p++;
    }

    return 1;
}

static int multipart_count_boundary_params(apr_pool_t *mp, const char *header_value) {
    char *duplicate = NULL;
    char *s = NULL;
    int count = 0;

    if (header_value == NULL) return -1;
    duplicate = apr_pstrdup(mp, header_value);
    if (duplicate == NULL) return -1;

    /* Performing a case-insensitive search. */
    strtolower_inplace((unsigned char *)duplicate);

    s = duplicate;
    while((s = strstr(s, "boundary")) != NULL) {
        s += 8;

        if (strchr(s, '=') != NULL) {
            count++;
        }
    }

    return count;
}

/**
 *
 */
int multipart_init(modsec_rec *msr, char **error_msg) {
    assert(msr != NULL);
    assert(error_msg != NULL);
    *error_msg = NULL;

    msr->mpd = (multipart_data *)apr_pcalloc(msr->mp, sizeof(multipart_data));
    if (msr->mpd == NULL) return -1;

    msr->mpd->parts = apr_array_make(msr->mp, 10, sizeof(multipart_part *));
    msr->mpd->bufleft = MULTIPART_BUF_SIZE;
    msr->mpd->bufptr = msr->mpd->buf;
    msr->mpd->buf_contains_line = 1;
    msr->mpd->mpp = NULL;

    if (msr->request_content_type == NULL) {
        msr->mpd->flag_error = 1;
        *error_msg = apr_psprintf(msr->mp, "Multipart: Content-Type header not available.");
        return -1;
    }

    if (strlen(msr->request_content_type) > 1024) {
        msr->mpd->flag_error = 1;
        *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid boundary in C-T (length).");
        return -1;
    }

    if (strncasecmp(msr->request_content_type, "multipart/form-data", 19) != 0) {
        msr->mpd->flag_error = 1;
        *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid MIME type.");
        return -1;
    }

    /* Count how many times the word "boundary" appears in the C-T header. */
    if (multipart_count_boundary_params(msr->mp, msr->request_content_type) > 1) {
        msr->mpd->flag_error = 1;
        *error_msg = apr_psprintf(msr->mp, "Multipart: Multiple boundary parameters in C-T.");
        return -1;
    }

    msr->mpd->boundary = strstr(msr->request_content_type, "boundary");
    if (msr->mpd->boundary != NULL) {
        char *p = NULL;
        char *b = NULL;
        int seen_semicolon = 0;
        int len = 0;

        /* Check for extra characters before the boundary. */
        for (p = (char *)(msr->request_content_type + 19); p < msr->mpd->boundary; p++) {
            if (!isspace(*p)) {
                if ((seen_semicolon == 0) && (*p == ';')) {
                    seen_semicolon = 1; /* It is OK to have one semicolon. */
                } else {
                    msr->mpd->flag_error = 1;
                    *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid boundary in C-T (malformed).");
                    return -1;
                }
            }
        }

        /* Have we seen the semicolon in the header? */
        if (seen_semicolon == 0) {
            msr->mpd->flag_missing_semicolon = 1;
        }

        b = strchr(msr->mpd->boundary + 8, '=');
        if (b == NULL) {
            msr->mpd->flag_error = 1;
            *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid boundary in C-T (malformed).");
            return -1;
        }

        /* Check parameter name ends well. */
        if (b != (msr->mpd->boundary + 8)) {
            /* Check all characters between the end of the boundary
             * and the = character.
             */
            for (p = msr->mpd->boundary + 8; p < b; p++) {
                if (isspace(*p)) {
                    /* Flag for whitespace after parameter name. */
                    msr->mpd->flag_boundary_whitespace = 1;
                } else {
                    msr->mpd->flag_error = 1;
                    *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid boundary in C-T (parameter name).");
                    return -1;
                }
            }
        }

        b++; /* Go over the = character. */
        len = strlen(b);

        /* Flag for whitespace before parameter value. */
        if (isspace(*b)) {
            msr->mpd->flag_boundary_whitespace = 1;
        }

        /* Is the boundary quoted? */
        if ((len >= 2) && (*b == '"') && (*(b + len - 1) == '"')) {
            /* Quoted. */
            msr->mpd->boundary = apr_pstrndup(msr->mp, b + 1, len - 2);
            if (msr->mpd->boundary == NULL) return -1;
            msr->mpd->flag_boundary_quoted = 1;
        } else {
            /* Not quoted. */

            /* Test for partial quoting. */
            if (   (*b == '"')
                || ((len >= 2) && (*(b + len - 1) == '"')) )
            {
                msr->mpd->flag_error = 1;
                *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid boundary in C-T (quote).");
                return -1;
            }

            msr->mpd->boundary = apr_pstrdup(msr->mp, b);
            if (msr->mpd->boundary == NULL) return -1;
            msr->mpd->flag_boundary_quoted = 0;
        }

        /* Case-insensitive test for the string "boundary" in the boundary. */
        if (multipart_count_boundary_params(msr->mp, msr->mpd->boundary) != 0) {
            msr->mpd->flag_error = 1;
            *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid boundary in C-T (content).");
            return -1;
        }

        /* Validate the characters used in the boundary. */
        if (multipart_boundary_characters_valid(msr->mpd->boundary) != 1) {
            msr->mpd->flag_error = 1;
            *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid boundary in C-T (characters).");
            return -1;
        }

        /* An unquoted boundary may hold only letters, digits and
         * "+", "_", "-", ".". Space, the tspecials "(", ")", ",", "/", ":",
         * "=", "?" and the apostrophe are allowed only in a quoted boundary:
         * backends cut an unquoted value at them or remove the apostrophes,
         * and so use another boundary.
         */
        if (msr->mpd->flag_boundary_quoted == 0) {
            const char *q;

            for (q = msr->mpd->boundary; *q != '\0'; q++) {
                if (!(   ((*q >= '0') && (*q <= '9'))
                      || ((*q >= 'A') && (*q <= 'Z'))
                      || ((*q >= 'a') && (*q <= 'z'))
                      || (*q == '+') || (*q == '_') || (*q == '-') || (*q == '.')))
                {
                    msr->mpd->flag_invalid_quoting = 1;
                    if (msr->txcfg->debuglog_level >= 4) {
                        msr_log(msr, 4, "Multipart: Warning: unquoted boundary contains a "
                            "character that requires quoting: %s",
                            log_escape_nq(msr->mp, msr->mpd->boundary));
                    }
                    break;
                }
            }
        }

        if (msr->txcfg->debuglog_level >= 9) {
            msr_log(msr, 9, "Multipart: Boundary%s: %s",
                (msr->mpd->flag_boundary_quoted ? " (quoted)" : ""),
                log_escape_nq(msr->mp, msr->mpd->boundary));
        }

        if (strlen(msr->mpd->boundary) == 0) {
            msr->mpd->flag_error = 1;
            *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid boundary in C-T (empty).");
            return -1;
        }

        /* Prepare the search for the delimiter ("--" + boundary) in the
         * middle of a line (KMP failure table).
         */
        {
            unsigned int i, k = 0;

            msr->mpd->delim = apr_pstrcat(msr->mp, "--", msr->mpd->boundary, NULL);
            if (msr->mpd->delim == NULL) return -1;
            msr->mpd->delim_len = strlen(msr->mpd->delim);
            msr->mpd->delim_fail = apr_pcalloc(msr->mp,
                msr->mpd->delim_len * sizeof(unsigned int));
            if (msr->mpd->delim_fail == NULL) return -1;

            for (i = 1; i < msr->mpd->delim_len; i++) {
                while ((k > 0) && (msr->mpd->delim[i] != msr->mpd->delim[k])) {
                    k = msr->mpd->delim_fail[k - 1];
                }
                if (msr->mpd->delim[i] == msr->mpd->delim[k]) k++;
                msr->mpd->delim_fail[i] = k;
            }
        }
    }
    else { /* Could not find boundary in the C-T header. */
        msr->mpd->flag_error = 1;

        /* Test for case-insensitive boundary. Allowed by the RFC but highly unusual. */
        if (multipart_count_boundary_params(msr->mp, msr->request_content_type) > 0) {
            *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid boundary in C-T (case sensitivity).");
            return -1;
        }

        *error_msg = apr_psprintf(msr->mp, "Multipart: Boundary not found in C-T.");
        return -1;
    }

    return 1;
}

/**
 * Finalise multipart processing. This method is invoked at the end, when it
 * is clear that there is no more data to be processed.
 */
int multipart_complete(modsec_rec *msr, char **error_msg) {
    assert(msr != NULL);
    assert(error_msg != NULL);
    if (msr->mpd == NULL) return 1;

    if (msr->txcfg->debuglog_level >= 4) {
        if (msr->mpd->flag_data_before) {
            msr_log(msr, 4, "Multipart: Warning: seen data before first boundary.");
        }

        if (msr->mpd->flag_data_after) {
            msr_log(msr, 4, "Multipart: Warning: seen data after last boundary.");
        }

        if (msr->mpd->flag_boundary_quoted) {
            msr_log(msr, 4, "Multipart: Warning: boundary was quoted.");
        }

        if (msr->mpd->flag_boundary_whitespace) {
            msr_log(msr, 4, "Multipart: Warning: boundary whitespace in C-T header.");
        }

        if (msr->mpd->flag_header_folding) {
            msr_log(msr, 4, "Multipart: Warning: header folding used.");
        }

        if (msr->mpd->flag_crlf_line && msr->mpd->flag_lf_line) {
            msr_log(msr, 4, "Multipart: Warning: mixed line endings used (CRLF/LF).");
        }
        else if (msr->mpd->flag_lf_line) {
            msr_log(msr, 4, "Multipart: Warning: incorrect line endings used (LF).");
        }

        if (msr->mpd->flag_missing_semicolon) {
            msr_log(msr, 4, "Multipart: Warning: missing semicolon in C-T header.");
        }

        if (msr->mpd->flag_invalid_quoting) {
            msr_log(msr, 4, "Multipart: Warning: invalid quoting used.");
        }

        if (msr->mpd->flag_invalid_part) {
            msr_log(msr, 4, "Multipart: Warning: invalid part parsing.");
        }

        if (msr->mpd->flag_invalid_header_folding) {
            msr_log(msr, 4, "Multipart: Warning: invalid header folding used.");
        }

        if (msr->mpd->flag_nested_multipart) {
            msr_log(msr, 4, "Multipart: Warning: nested multipart part not inspected.");
        }
    }

    if ((msr->mpd->seen_data != 0) && (msr->mpd->is_complete == 0)) {
        if (msr->mpd->boundary_count > 0) {
            /* Check if we have the final boundary (that we haven't
             * processed yet) in the buffer.
             */
            if (msr->mpd->buf_contains_line) {
                if ( ((unsigned int)(MULTIPART_BUF_SIZE - msr->mpd->bufleft) == (4 + strlen(msr->mpd->boundary)))
                    && (*(msr->mpd->buf) == '-')
                    && (*(msr->mpd->buf + 1) == '-')
                    && (strncmp(msr->mpd->buf + 2, msr->mpd->boundary, strlen(msr->mpd->boundary)) == 0)
                    && (*(msr->mpd->buf + 2 + strlen(msr->mpd->boundary)) == '-')
                    && (*(msr->mpd->buf + 2 + strlen(msr->mpd->boundary) + 1) == '-') )
                {
                    if ((msr->mpd->crlf_state_buf_end == 2) && (msr->mpd->flag_lf_line != 1)) {
                        msr->mpd->flag_lf_line = 1;
                        if (msr->mpd->flag_crlf_line) {
                            msr_log(msr, 4, "Multipart: Warning: mixed line endings used (CRLF/LF).");
                        } else {
                            msr_log(msr, 4, "Multipart: Warning: incorrect line endings used (LF).");
                        }
                    }
                    if (msr->mpd->mpp_substate_part_data_read == 0) {
                        /* it looks like the final boundary, but it's where part data should begin */
                        msr->mpd->flag_invalid_part = 1;
                        msr_log(msr, 4, "Multipart: Warning: Invalid part (data contains final boundary)");
                    }
                    /* Looks like the final boundary - process it. */
                    if (multipart_process_boundary(msr, 1 /* final */, error_msg) < 0) {
                        msr->mpd->flag_error = 1;
                        return -1;
                    }

                    /* Same transition as in multipart_process_chunk(): the
                       unmatched line was followed by a valid (final) boundary. */
                    if ((msr->mpd->flag_unmatched_boundary == 1)
                        && (msr->mpd->flag_unmatched_boundary_preamble == 0)) {
                        msr->mpd->flag_unmatched_boundary = 2;
                    }

                    /* The payload is complete after all. */
                    msr->mpd->is_complete = 1;
                }
            }

            if (msr->mpd->is_complete == 0) {
                /* The body is no longer rejected with a 500 here, so the
                 * error must also reach MULTIPART_STRICT_ERROR, like the
                 * other multipart errors.
                 */
                msr->mpd->flag_error = 1;
                *error_msg = apr_psprintf(msr->mp, "Multipart: Final boundary missing.");
                return -1;
            }
        } else {
            msr->mpd->flag_error = 1;
            *error_msg = apr_psprintf(msr->mp, "Multipart: No boundaries found in payload.");
            return -1;
        }
    }

    return 1;
}

/**
 * Feeds one byte of the body to the search for the delimiter ("--" +
 * boundary). Records whether the delimiter was completed in the middle of
 * the current line or at its start.
 */
static void multipart_delim_feed(multipart_data *mpd, char c) {
    if (mpd->delim_fail == NULL) return;

    if (c == '\n') {
        /* the delimiter holds no LF */
        mpd->delim_matched = 0;
        mpd->line_len = 0;
        return;
    }

    mpd->line_len++;

    while ((mpd->delim_matched > 0) && (c != mpd->delim[mpd->delim_matched])) {
        mpd->delim_matched = mpd->delim_fail[mpd->delim_matched - 1];
    }
    if (c == mpd->delim[mpd->delim_matched]) {
        mpd->delim_matched++;
    }

    if (mpd->delim_matched == mpd->delim_len) {
        if (mpd->line_len == mpd->delim_len) {
            mpd->buf_delim_linestart = 1;
        } else {
            mpd->buf_delim_midline = 1;
        }
        mpd->delim_matched = mpd->delim_fail[mpd->delim_len - 1];
    }
}

/**
 *
 */
int multipart_process_chunk(modsec_rec *msr, const char *buf,
    unsigned int size, char **error_msg)
{
    assert(msr != NULL);
    assert(buf != NULL);
    assert(error_msg != NULL);
    char *inptr = (char *)buf;
    unsigned int inleft = size;

    *error_msg = NULL;

    if (size == 0) return 1;

    msr->mpd->seen_data = 1;

    if (msr->mpd->is_complete) {
        msr->mpd->flag_data_before = 1;

        if (msr->txcfg->debuglog_level >= 4) {
            msr_log(msr, 4, "Multipart: Ignoring data after last boundary (received %u bytes)", size);
        }

        return 1;
    }

    if (msr->mpd->bufleft == 0) {
        msr->mpd->flag_error = 1;
        *error_msg = apr_psprintf(msr->mp,
            "Multipart: Internal error in process_chunk: no space left in the buffer");
        return -1;
    }

    /* here we loop through the available data, one byte at a time */
    while(inleft > 0) {
        char c = *inptr;
        int process_buffer = 0;

        if ((c == '\r') && (msr->mpd->bufleft == 1)) {
            /* we don't want to take \r as the last byte in the buffer */
            process_buffer = 1;
        } else {
            inptr++;
            inleft = inleft - 1;

            *(msr->mpd->bufptr) = c;
            msr->mpd->bufptr++;
            msr->mpd->bufleft--;

            multipart_delim_feed(msr->mpd, c);
        }

        /* until we either reach the end of the line
         * or the end of our internal buffer
         */
        if ((c == '\n') || (msr->mpd->bufleft == 0) || (process_buffer)) {
            int processed_as_boundary = 0;

            *(msr->mpd->bufptr) = 0;

            /* Do we have something that looks like a boundary? Every
             * line that starts with "--" is tested, whatever its length:
             * a short line can be a delimiter to a backend too (e.g. "--"
             * LF for an empty boundary, or "--a" NUL for the boundary "a").
             * A line that does not match the boundary, a bare "--" line
             * included, is no strict error by itself (unless the quote or
             * whitespace check below rejects it): it sets the
             * unmatched-boundary flag, as such lines are ordinary data too
             * (SQL dumps, binary files).
             */
            if (   msr->mpd->buf_contains_line
                && (*(msr->mpd->buf) == '-')
                && (*(msr->mpd->buf + 1) == '-') )
            {
                /* Does it match our boundary? */
                if (   (strlen(msr->mpd->buf) >= strlen(msr->mpd->boundary) + 2)
                    && (strncmp(msr->mpd->buf + 2, msr->mpd->boundary, strlen(msr->mpd->boundary)) == 0) )
                {
                    if (msr->mpd->crlf_state_buf_end == 2) {
                        msr->mpd->flag_lf_line = 1;
                    }
                    if ((msr->mpd->mpp_substate_part_data_read == 0) && (msr->mpd->boundary_count > 0)) {
                        /* string matches our boundary, but it's where part data should begin */
                        msr->mpd->flag_invalid_part = 1;
                        msr_log(msr, 4, "Multipart: Warning: Invalid part (data contains boundary)");
                    } else {
                        char *boundary_end = msr->mpd->buf + 2 + strlen(msr->mpd->boundary);
                        int is_final = 0;

                        /* Is this the final boundary? */
                        if ((*boundary_end == '-') && (*(boundary_end + 1)== '-')) {
                            is_final = 1;
                            boundary_end += 2;

                            if (msr->mpd->is_complete != 0) {
                                msr->mpd->flag_error = 1;
                                *error_msg = apr_psprintf(msr->mp,
                                    "Multipart: Invalid boundary (final duplicate).");
                                return -1;
                            }
                        }

                        /* Allow for CRLF and LF line endings. */
                        if (   ( (*boundary_end == '\r')
                                  && (*(boundary_end + 1) == '\n')
                                  && (*(boundary_end + 2) == '\0') )
                            || ( (*boundary_end == '\n')
                                  && (*(boundary_end + 1) == '\0') ) )
                        {
                            if (*boundary_end == '\n') {
                                msr->mpd->flag_lf_line = 1;
                            } else {
                                msr->mpd->flag_crlf_line = 1;
                            }

                            if (multipart_process_boundary(msr, (is_final ? 1 : 0), error_msg) < 0) {
                                msr->mpd->flag_error = 1;
                                return -1;
                            }

                            /* The line is a valid boundary. If an unmatched
                               boundary was seen earlier inside a part (flag is 1),
                               set the flag to 2: the suspicious line was followed
                               by a valid boundary, so it was most likely part data
                               starting with "--". An unmatched line seen before
                               the first boundary (preamble) is not part data, so
                               the flag stays 1 in that case.
                               If no unmatched boundary was seen, the flag stays 0.
                               Rules using "!@eq 0" (strict) catch both 1 and 2,
                               while "@eq 1" (permissive) catches only unmatched
                               boundaries that are not followed by a valid one.
                               The same transition is done in multipart_complete()
                               for a final boundary without a trailing newline.
                            */
                            if ((msr->mpd->flag_unmatched_boundary == 1)
                                && (msr->mpd->flag_unmatched_boundary_preamble == 0)) {
                                msr->mpd->flag_unmatched_boundary = 2;
                            }

                            if (is_final) {
                                msr->mpd->is_complete = 1;
                            }

                            processed_as_boundary = 1;
                            msr->mpd->boundary_count++;
                        }
                        else {
                            /* error */
                            msr->mpd->flag_error = 1;
                            *error_msg = apr_psprintf(msr->mp,
                                "Multipart: Invalid boundary: %s",
                                log_escape_nq(msr->mp, msr->mpd->buf));
                            return -1;
                        }
                    }
                } else { /* It looks like a boundary but we couldn't match it. */
                    char *p = NULL;

                    /* Check if an attempt to use quotes around the boundary was made. */
                    if (   (msr->mpd->flag_boundary_quoted)
                        && (strlen(msr->mpd->buf) >= strlen(msr->mpd->boundary) + 3)
                        && (*(msr->mpd->buf + 2) == '"')
                        && (strncmp(msr->mpd->buf + 3, msr->mpd->boundary, strlen(msr->mpd->boundary)) == 0)
                    ) {
                        msr->mpd->flag_error = 1;
                        *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid boundary (quotes).");
                        return -1;
                    }

                    /* Check the beginning of the boundary for whitespace. */
                    p = msr->mpd->buf + 2;
                    while(isspace(*p)) {
                        p++;
                    }

                    if (   (p != msr->mpd->buf + 2)
                        && (strncmp(p, msr->mpd->boundary, strlen(msr->mpd->boundary)) == 0)
                    ) {
                        /* Found whitespace in front of a boundary. */
                        msr->mpd->flag_error = 1;
                        *error_msg = apr_psprintf(msr->mp, "Multipart: Invalid boundary (whitespace).");
                        return -1;
                    }

                    msr->mpd->flag_unmatched_boundary = 1;
                    if (msr->mpd->boundary_count == 0) {
                        /* Seen before the first boundary (preamble): it is not
                           part data, so it must not be changed to 2 later. */
                        msr->mpd->flag_unmatched_boundary_preamble = 1;
                    }
                }
            } else { /* We do not think the buffer contains a boundary. */
                /* The delimiter at the start of a line that the test
                 * above did not look at.
                 */
                if (msr->mpd->buf_contains_line && msr->mpd->buf_delim_linestart) {
                    msr->mpd->flag_unmatched_boundary = 1;
                    if (msr->mpd->boundary_count == 0) {
                        /* Preamble, not part data: the flag
                           must not be changed to 2 later. */
                        msr->mpd->flag_unmatched_boundary_preamble = 1;
                    }
                }
            }

            /* "--" + boundary in the middle of a line (anywhere in the line,
             * also after the first buffer or across two buffers): a backend
             * that does not require a line break before the delimiter splits
             * the body there, so it is ambiguous.
             */
            if ((processed_as_boundary == 0) && (msr->mpd->buf_delim_midline)) {
                msr->mpd->flag_unmatched_boundary = 1;
                if (msr->mpd->boundary_count == 0) {
                    /* Preamble, not part data: the flag
                       must not be changed to 2 later. */
                    msr->mpd->flag_unmatched_boundary_preamble = 1;
                }
                msr->mpd->flag_invalid_part = 1;
                msr_log(msr, 4, "Multipart: Warning: Invalid part (boundary in the middle of a line)");
            }
            msr->mpd->buf_delim_midline = 0;
            msr->mpd->buf_delim_linestart = 0;

            /* Process as data if it was not a boundary. */
            if (processed_as_boundary == 0) {
                if (msr->mpd->mpp == NULL) {
                    msr->mpd->flag_data_before = 1;

                    if (msr->txcfg->debuglog_level >= 4) {
                        msr_log(msr, 4, "Multipart: Ignoring data before first boundary.");
                    }
                } else {
                    if (msr->mpd->mpp_state == 0) {
                        if ((msr->mpd->bufleft == 0) || (process_buffer)) {
                            /* part header lines must be shorter than
                             * MULTIPART_BUF_SIZE bytes
                             */
                            msr->mpd->flag_error = 1;
                            msr->mpd->flag_invalid_part = 1;
                            *error_msg = apr_psprintf(msr->mp,
                                "Multipart: Part header line over %d bytes long",
                                MULTIPART_BUF_SIZE);
                            return -1;
                        }

                        if (multipart_process_part_header(msr, error_msg) < 0) {
                            msr->mpd->flag_error = 1;
                            msr->mpd->flag_invalid_part = 1;
                            return -1;
                        }
                    } else {
                        if (multipart_process_part_data(msr, error_msg) < 0) {
                            msr->mpd->flag_error = 1;
                            return -1;
                        }
                    }
                }
            }

            /* Update the offset of the data we are about
             * to process. This is to allow us to know the
             * offsets of individual files and variables.
             */
            msr->mpd->buf_offset += (MULTIPART_BUF_SIZE - msr->mpd->bufleft);

            /* reset the pointer to the beginning of the buffer
             * and continue to accept input data
             */
            msr->mpd->bufptr = msr->mpd->buf;
            msr->mpd->bufleft = MULTIPART_BUF_SIZE;
            msr->mpd->buf_contains_line = (c == 0x0a) ? 1 : 0;

            if (c == 0x0a) {
                if (msr->mpd->crlf_state == 1) {
                    msr->mpd->crlf_state = 3;
	        } else {
                    msr->mpd->crlf_state = 2;
	        }
	    }
            msr->mpd->crlf_state_buf_end = msr->mpd->crlf_state;
        }

        if (c == 0x0d) {
            msr->mpd->crlf_state = 1;
        } else if (c != 0x0a) {
            msr->mpd->crlf_state = 0;
        }

        if ((msr->mpd->is_complete) && (inleft != 0)) {
            msr->mpd->flag_data_after = 1;

            if (msr->txcfg->debuglog_level >= 4) {
                msr_log(msr, 4, "Multipart: Ignoring data after last boundary (%u bytes left)", inleft);
            }

            return 1;
        }
    }

    return 1;
}

/**
 *
 */
apr_status_t multipart_cleanup(modsec_rec *msr) {
    assert(msr != NULL);
    int keep_files = 0;

    if (msr->mpd == NULL) return -1;

    if (msr->txcfg->debuglog_level >= 4) {
        msr_log(msr, 4, "Multipart: Cleanup started (remove files %d).", msr->upload_remove_files);
    }

    if (msr->upload_remove_files == 0) {
        if (msr->txcfg->upload_dir == NULL) {
            msr_log(msr, 1, "Input filter: SecUploadDir is undefined, unable to store "
                    "multipart files.");
        } else {
            keep_files = 1;
        }
    }

    /* If the body ended, failed or was cut off inside a file part, that
     * part never reached multipart_process_boundary(): it is not in the
     * list of parts, so it was never in FILES or FILES_TMPNAMES and
     * @inspectFile did not run on it, but its temporary file is open.
     * Close the file and always delete it, even when SecUploadKeepFiles
     * is On or RelevantOnly: an upload that was never inspected must not
     * end up in SecUploadDir next to the inspected ones.
     */
    if (   (msr->mpd->mpp != NULL)
        && (msr->mpd->mpp->type == MULTIPART_FILE)
        && (msr->mpd->mpp->tmp_file_name != NULL))
    {
        if (msr->mpd->mpp->tmp_file_fd > 0) {
            close(msr->mpd->mpp->tmp_file_fd);
            msr->mpd->mpp->tmp_file_fd = -1;
        }

        if (unlink(msr->mpd->mpp->tmp_file_name) < 0) {
            /* ENOENT: the temporary file was never created (mkstemp failed). */
            msr_log(msr, (errno == ENOENT) ? 4 : 1,
                "Multipart: Failed to delete file (unfinished part) \"%s\" because %d(%s)",
                log_escape(msr->mp, msr->mpd->mpp->tmp_file_name), errno, strerror(errno));
        } else {
            if (msr->txcfg->debuglog_level >= 4) {
                msr_log(msr, 4, "Multipart: Deleted file (unfinished part) \"%s\"",
                    log_escape(msr->mp, msr->mpd->mpp->tmp_file_name));
            }
        }

        msr->mpd->mpp->tmp_file_name = NULL;
        msr->mpd->mpp = NULL;
    }

    /* Loop through the list of parts
     * and delete the temporary files, but only if
     * file storage was not requested, or if storage
     * of relevant files was requested and this isn't
     * such a request.
     */
    if (keep_files == 0) {
        multipart_part **parts;
        int i;

        parts = (multipart_part **)msr->mpd->parts->elts;
        for(i = 0; i < msr->mpd->parts->nelts; i++) {
            if (parts[i]->type == MULTIPART_FILE) {
                if (parts[i]->tmp_file_name != NULL) {
                    /* make sure it is closed first */
                    if (parts[i]->tmp_file_fd > 0) {
                        close(parts[i]->tmp_file_fd);
                        parts[i]->tmp_file_fd = -1;
                    }

                    if (unlink(parts[i]->tmp_file_name) < 0) {
                        msr_log(msr, 1, "Multipart: Failed to delete file (part) \"%s\" because %d(%s)",
                            log_escape(msr->mp, parts[i]->tmp_file_name), errno, strerror(errno));
                    } else {
                        if (msr->txcfg->debuglog_level >= 4) {
                            msr_log(msr, 4, "Multipart: Deleted file (part) \"%s\"",
                                log_escape(msr->mp, parts[i]->tmp_file_name));
                        }
                    }
                }
            }
        }
    } else {
        /* delete empty files, move the others to the upload dir */
        multipart_part **parts;
        int i;

        parts = (multipart_part **)msr->mpd->parts->elts;
        for(i = 0; i < msr->mpd->parts->nelts; i++) {
            if (    (parts[i]->type == MULTIPART_FILE)
                 && (parts[i]->tmp_file_size == 0))
            {
                /* Delete empty file. */
                if (parts[i]->tmp_file_name != NULL) {
                    /* make sure it is closed first */
                    if (parts[i]->tmp_file_fd > 0) {
                        close(parts[i]->tmp_file_fd);
                        parts[i]->tmp_file_fd = -1;
                    }

                    if (unlink(parts[i]->tmp_file_name) < 0) {
                        msr_log(msr, 1, "Multipart: Failed to delete empty file (part) \"%s\" because %d(%s)",
                            log_escape(msr->mp, parts[i]->tmp_file_name), errno, strerror(errno));
                    } else {
                        if (msr->txcfg->debuglog_level >= 4) {
                            msr_log(msr, 4, "Multipart: Deleted empty file (part) \"%s\"",
                                log_escape(msr->mp, parts[i]->tmp_file_name));
                        }
                    }
                }
            } else {
                /* Move file to the upload dir. */
                if (parts[i]->tmp_file_name != NULL) {
                    const char *new_filename = NULL;
                    const char *new_basename = NULL;

                    if (strcmp(msr->txcfg->upload_dir, msr->txcfg->tmp_dir) == 0) {
                        msr_log(msr, 4, "Not moving part to identical location");
                        continue;
                    }

                    /* make sure it is closed first */
                    if (parts[i]->tmp_file_fd > 0) {
                        close(parts[i]->tmp_file_fd);
                        parts[i]->tmp_file_fd = -1;
                    }

                    new_basename = file_basename(msr->mp, parts[i]->tmp_file_name);
                    if (new_basename == NULL) return -1;
                    new_filename = apr_psprintf(msr->mp, "%s/%s", msr->txcfg->upload_dir,
                        new_basename);
                    if (new_filename == NULL) return -1;

                    if (apr_file_rename(parts[i]->tmp_file_name, new_filename,
                        msr->msc_reqbody_mp) != APR_SUCCESS)
                    {
                        msr_log(msr, 1, "Input filter: Failed to rename file from \"%s\" to \"%s\".",
                            log_escape(msr->mp, parts[i]->tmp_file_name),
                            log_escape(msr->mp, new_filename));
                        return -1;
                    } else {
                        if (msr->txcfg->debuglog_level >= 4) {
                            msr_log(msr, 4, "Input filter: Moved file from \"%s\" to \"%s\".",
                                log_escape(msr->mp, parts[i]->tmp_file_name),
                                log_escape(msr->mp, new_filename));
                        }
                    }
                }
            }
        }
    }

    return 1;
}

/**
 *
 */
int multipart_get_arguments(modsec_rec *msr, char *origin, apr_table_t *arguments) {
    assert(msr != NULL);
    multipart_part **parts;
    int i;

    parts = (multipart_part **)msr->mpd->parts->elts;
    for(i = 0; i < msr->mpd->parts->nelts; i++) {
        if (parts[i]->type == MULTIPART_FORMDATA) {
            msc_arg *arg = (msc_arg *)apr_pcalloc(msr->mp, sizeof(msc_arg));
            if (arg == NULL) return -1;

            arg->name = parts[i]->name;
            arg->name_len = strlen(parts[i]->name);
            arg->value = parts[i]->value;
            arg->value_len = parts[i]->length;
            arg->value_origin_offset = parts[i]->offset;
            arg->value_origin_len = parts[i]->length;
            arg->origin = origin;

            add_argument(msr, arguments, arg);
        }
    }

    return 1;
}

/**
 *
 */
char *multipart_reconstruct_urlencoded_body_sanitize(modsec_rec *msr) {
    multipart_part **parts;
    char *body;
    unsigned int body_len;
    int i;

    if (msr->mpd == NULL) return NULL;

    /* calculate the size of the buffer */
    body_len = 1;
    parts = (multipart_part **)msr->mpd->parts->elts;
    for(i = 0; i < msr->mpd->parts->nelts; i++) {
        if (parts[i]->type == MULTIPART_FORMDATA) {
            body_len += 4;
            body_len += strlen(parts[i]->name) * 3;
            body_len += strlen(parts[i]->value) * 3;
        }
    }

    /* allocate the buffer */
    body = apr_palloc(msr->mp, body_len + 1);
    if ((body == NULL) || (body_len + 1 == 0)) return NULL;
    *body = 0;

    parts = (multipart_part **)msr->mpd->parts->elts;
    for(i = 0; i < msr->mpd->parts->nelts; i++) {
        if (parts[i]->type == MULTIPART_FORMDATA) {
            if (*body != 0) {
                strncat(body, "&", body_len - strlen(body));
            }
            strnurlencat(body, parts[i]->name, body_len - strlen(body));
            strncat(body, "=", body_len - strlen(body));

            /* Sanitise the variable. Since we are only doing this for
             * the logging we will actually write over the data we keep
             * in the memory.
             */
            if (msr->phase >= PHASE_LOGGING) {
                if (apr_table_get(msr->arguments_to_sanitize, parts[i]->name) != NULL) {
                    memset(parts[i]->value, '*', strlen(parts[i]->value));
                }
            }
            strnurlencat(body, parts[i]->value, body_len - strlen(body));
        }
    }

    return body;
}
