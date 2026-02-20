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

#include "msc_crypt.h"
#include "msc_util.h"
#include "apr_sha1.h"
#include "apr_uri.h"
#include "apr_base64.h"
#include "acmp.h"
#include "libxml/HTMLtree.h"
#include "libxml/uri.h"
#include <string.h>

/**
 * \brief Normalize path in URI
 *
 * \param msr ModSecurity transaction resource
 * \param input The URI to be normalized
 *
 * \retval input normalized input
 * \retval NULL on fail
 */
char *normalize_path(modsec_rec *msr, char *input) {
    assert(msr != NULL);
    assert(input != NULL);
    xmlURI *uri = NULL;
    char *parsed_content = NULL;
    char *content = NULL;

    uri = xmlParseURI(input);

    if(uri != NULL && uri->path)    {
        if(uri->scheme) {
            content = apr_psprintf(msr->mp, "%s://", uri->scheme);
            parsed_content = apr_pstrcat(msr->mp, content, NULL);
        }

        if(uri->server) {
            content = apr_psprintf(msr->mp, "%s", uri->server);
            if(parsed_content)
                parsed_content = apr_pstrcat(msr->mp, parsed_content, content, NULL);
            else
                parsed_content = apr_pstrcat(msr->mp, content, NULL);
        }

        if(uri->port)   {
            content = apr_psprintf(msr->mp, ":%d", uri->port);
            if(parsed_content)
                parsed_content = apr_pstrcat(msr->mp, parsed_content, content, NULL);
            else
                parsed_content = apr_pstrcat(msr->mp, content, NULL);
        }

        if(uri->path)   {
            char *Uri = NULL;
            /*int i;*/
            char *abs_link = NULL;
            char *filename = NULL;
            char *abs_path = NULL;
            char *abs_uri = NULL;

            if (uri->path[0] != '/') {
                /* uri->path is relative. make it absolute */
                filename = file_basename(msr->mp, msr->r->parsed_uri.path);

                if(filename == NULL || (strlen(msr->r->parsed_uri.path) - strlen(filename) < 0))
                    return NULL;

                abs_path = apr_pstrndup(msr->mp, msr->r->parsed_uri.path, strlen(msr->r->parsed_uri.path) - strlen(filename));
                abs_uri = apr_pstrcat(msr->mp, abs_path, uri->path, NULL);

                abs_link = apr_pstrdup(msr->mp, abs_uri);
            }
            else {
                abs_link = apr_pstrdup(msr->mp, uri->path);
            }

            xmlNormalizeURIPath(abs_link);

            Uri = apr_pstrdup(msr->mp, abs_link);

/*
            for(i = 0; i < (int)strlen(Uri); i++)    {
                if(Uri[i] != '.' && Uri[i] != '/')  {
                    if (i - 1 < 0)
                        i = 0;
                    else
                        i--;
                    if(Uri[i] == '/')
                        --bytes;
                    break;
                }   else    {
                    bytes++;
                }
            }

            if(bytes >= (int)strlen(uri->path))
                return NULL;
*/

            content = apr_psprintf(msr->mp, "%s", Uri);

            if(parsed_content)
                parsed_content = apr_pstrcat(msr->mp, parsed_content, content, NULL);
            else
                parsed_content = apr_pstrcat(msr->mp, content, NULL);

        }

        if(uri->query_raw)  {
            content = apr_psprintf(msr->mp, "?%s", uri->query_raw);
            if(parsed_content)
                parsed_content = apr_pstrcat(msr->mp, parsed_content, content, NULL);
            else
                parsed_content = apr_pstrcat(msr->mp, content, NULL);
        }

        if(uri->fragment)   {
            content = apr_psprintf(msr->mp, "#%s", uri->fragment);
            if(parsed_content)
                parsed_content = apr_pstrcat(msr->mp, parsed_content, content, NULL);
            else
                parsed_content = apr_pstrcat(msr->mp, content, NULL);
        }
        xmlFreeURI(uri);
        return apr_pstrdup(msr->mp, parsed_content);
    }

    if(uri != NULL) xmlFreeURI(uri);
    return apr_pstrdup(msr->mp, input);
}

/**
 * \brief Create a random password
 *
 * \param mp ModSecurity transaction memory pool
 *
 * \retval key random key
 */
char *getkey(apr_pool_t *mp) {
    unsigned char digest[APR_SHA1_DIGESTSIZE];
    char *sig, *key, *value;
    apr_sha1_ctx_t ctx;
    char salt[64];

    apr_generate_random_bytes(salt, sizeof(salt));
    key = apr_psprintf(mp,"%.*s",(int)sizeof(salt),salt);

    apr_sha1_init (&ctx);
    apr_sha1_update (&ctx, (const char*)key, strlen(key));
    apr_sha1_update (&ctx, "\0", 1);

    apr_generate_random_bytes(salt, sizeof(salt));
    value = apr_psprintf(mp,"%.*s",(int)sizeof(salt),salt);

    apr_sha1_update (&ctx, value, strlen (value));
    apr_sha1_final (digest, &ctx);

    sig = apr_pcalloc (mp, apr_base64_encode_len (sizeof (digest)));
    apr_base64_encode (sig, (const char*)digest, sizeof (digest));

    return sig;
}


/**
 * \brief Generate the MAC for a given message
 *
 * \param msr ModSecurity transaction resource
 * \param key The key used within HMAC
 * \param key_len Key length
 * \param msg The message to generate the MAC
 * \param msglen The message length
 *
 * \retval hex_digest The MAC
 */
#ifdef __NetBSD__
char *mschmac(modsec_rec *msr, const char *key, int key_len,
        unsigned char *msg, int msglen) {
#else
char *hmac(modsec_rec *msr, const char *key, int key_len,
        unsigned char *msg, int msglen) {
#endif
    assert(msr != NULL);
    assert(msg != NULL);
    apr_sha1_ctx_t ctx;
    unsigned char digest[APR_SHA1_DIGESTSIZE];
    unsigned char hmac_ipad[HMAC_PAD_SIZE], hmac_opad[HMAC_PAD_SIZE];
    unsigned char nkey[APR_SHA1_DIGESTSIZE];
    unsigned char *hmac_key = (unsigned char *) key;
    char hex_digest[APR_SHA1_DIGESTSIZE * 2 + 1], *hmac_digest;
    const char hex[] = "0123456789abcdef";
    int i;

    if (key_len > HMAC_PAD_SIZE-1) {
        hmac_key = nkey;
        key_len = APR_SHA1_DIGESTSIZE;
    }

    memset ((void *) hmac_ipad, 0, sizeof (hmac_ipad));
    memset ((void *) hmac_opad, 0, sizeof (hmac_opad));
    memmove (hmac_ipad, hmac_key, key_len);
    memmove (hmac_opad, hmac_key, key_len);

    for (i = 0; i < HMAC_PAD_SIZE-1; i++)  {
        hmac_ipad[i] ^= 0x36;
        hmac_opad[i] ^= 0x5c;
    }

    apr_sha1_init (&ctx);
    apr_sha1_update_binary (&ctx, hmac_ipad, HMAC_PAD_SIZE-1);
    apr_sha1_update_binary (&ctx, (const unsigned char *) msg, msglen);
    apr_sha1_final (digest, &ctx);

    apr_sha1_init (&ctx);
    apr_sha1_update_binary (&ctx, hmac_opad, HMAC_PAD_SIZE-1);
    apr_sha1_update_binary (&ctx, digest, sizeof (digest));
    apr_sha1_final (digest, &ctx);

    hmac_digest = hex_digest;
    for (i = 0; i < sizeof (digest); i++) {
        *hmac_digest++ = hex[digest[i] >> 4];
        *hmac_digest++ = hex[digest[i] & 0xF];
    }

    *hmac_digest = '\0';

    return apr_pstrdup (msr->mp, hex_digest);
}


/* The hash engine rewrites a page only in an encoding where what libxml2
 * writes means the same to a browser as the original page: UTF-8 (lossless),
 * ISO-8859-1/windows-1252 (one byte per character, nothing in the ASCII
 * range changes) or, for a body that is plain ASCII, ASCII with character
 * references for everything else (read the same way in any charset a
 * browser can apply to an ASCII page). Any other page is sent unchanged:
 * re-encoding through libxml2 and iconv changes bytes in the ASCII range
 * for charsets such as Shift_JIS, GBK or Big5 (a trail byte 0x5C, or the
 * yen sign written as 0x5C), which can end a script string. */
#define HTML_CS_NONE    0
#define HTML_CS_UTF8    1
#define HTML_CS_LATIN1  2
#define HTML_CS_UTF16   3
#define HTML_CS_OTHER   4

/* WHATWG Encoding labels of UTF-8, UTF-16 and windows-1252. */
static const char *const html_labels_utf8[] = {
    "unicode-1-1-utf-8", "unicode11utf8", "unicode20utf8", "utf-8", "utf8",
    "x-unicode20utf8", NULL
};
static const char *const html_labels_utf16[] = {
    "csunicode", "iso-10646-ucs-2", "ucs-2", "unicode", "unicodefeff",
    "utf-16", "utf-16le", "unicodefffe", "utf-16be", NULL
};
static const char *const html_labels_latin1[] = {
    "ansi_x3.4-1968", "ascii", "cp1252", "cp819", "csisolatin1", "ibm819",
    "iso-8859-1", "iso-ir-100", "iso8859-1", "iso88591", "iso_8859-1",
    "iso_8859-1:1987", "l1", "latin1", "us-ascii", "windows-1252", "x-cp1252",
    NULL
};

static int html_label_in(const char *label, const char *const *list) {
    int i;

    for (i = 0; list[i] != NULL; i++) {
        if (strcasecmp(label, list[i]) == 0) return 1;
    }
    return 0;
}

/**
 * \brief Classify a charset label
 *
 * \param label Label, without surrounding spaces or quotes
 *
 * \retval HTML_CS_UTF8, HTML_CS_UTF16, HTML_CS_LATIN1 or HTML_CS_OTHER
 */
static int html_label_class(const char *label) {
    if (html_label_in(label, html_labels_utf8)) return HTML_CS_UTF8;
    if (html_label_in(label, html_labels_utf16)) return HTML_CS_UTF16;
    if (html_label_in(label, html_labels_latin1)) return HTML_CS_LATIN1;
    return HTML_CS_OTHER;
}

static int html_is_space(int c) {
    return c == ' ' || c == '\t' || c == '\n' || c == '\f' || c == '\r';
}

/**
 * \brief Extract the charset from the content attribute of a meta element
 *        (WHATWG HTML, "extracting a character encoding from a meta element");
 *        the Content-Type header is parsed by html_header_charset()
 *
 * \param mp Memory pool
 * \param s Value of the content attribute
 *
 * \retval The label, NULL if there is none
 */
static char *html_extract_charset(apr_pool_t *mp, const char *s) {
    const char *p = s;
    const char *start;

    for (;;) {
        p = m_strcasestr(p, "charset");
        if (p == NULL) return NULL;
        p += 7;
        while (html_is_space((unsigned char)*p)) p++;
        if (*p != '=') continue;
        p++;
        while (html_is_space((unsigned char)*p)) p++;
        if (*p == '"' || *p == '\'') {
            char q = *p++;
            const char *end = strchr(p, q);

            if (end == NULL) return NULL;
            return apr_pstrndup(mp, p, end - p);
        }
        if (*p == '\0') return NULL;
        start = p;
        while (*p != '\0' && !html_is_space((unsigned char)*p) && *p != ';') p++;
        return apr_pstrndup(mp, start, p - start);
    }
}

static int html_is_token(unsigned char c) {
    return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
        || (c != '\0' && strchr("!#$%&'*+-.^_`|~", c) != NULL);
}

static int html_is_http_space(unsigned char c) {
    return c == ' ' || c == '\t' || c == '\n' || c == '\r';
}

/**
 * \brief Read the charset parameter of a Content-Type header
 *
 * The value is parsed with the WHATWG MIME Sniffing "parse a MIME type"
 * steps. Only a parameter whose name is exactly "charset" counts, and only
 * the first one: "x-charset=utf-8" or "foo=charset=utf-8" name no charset.
 * A comma outside a quoted string makes the header "not a MIME type": a
 * browser (Fetch, "extract a MIME type") splits the value at such commas and
 * can take its charset from a later part, so the charset is left unknown.
 *
 * \param mp Memory pool
 * \param s Content-Type value
 * \param label Set to the parameter value (it can be empty)
 *
 * \retval 1 The header has a charset parameter
 * \retval 0 The header has none
 * \retval -1 The header is not a MIME type
 */
static int html_header_charset(apr_pool_t *mp, const char *s, char **label) {
    const unsigned char *p = (const unsigned char *)s;
    const unsigned char *e;
    const unsigned char *start;

    *label = NULL;
    while (html_is_http_space(*p)) p++;
    e = p + strlen((const char *)p);
    while (e > p && html_is_http_space(e[-1])) e--;

    /* A comma outside a quoted string: several media types. */
    {
        const unsigned char *q;
        int quoted = 0;

        for (q = p; q < e; q++) {
            if (quoted) {
                if (*q == '\\') {
                    if (q + 1 < e) q++;
                } else if (*q == '"') {
                    quoted = 0;
                }
            } else if (*q == '"') {
                quoted = 1;
            } else if (*q == ',') {
                return -1;
            }
        }
    }

    /* type "/" subtype */
    start = p;
    while (p < e && *p != '/') p++;
    if (p == start || p >= e) return -1;
    for (; start < p; start++) if (!html_is_token(*start)) return -1;
    p++;
    start = p;
    while (p < e && *p != ';') p++;
    {
        const unsigned char *q = p;
        while (q > start && html_is_http_space(q[-1])) q--;
        if (q == start) return -1;
        for (; start < q; start++) if (!html_is_token(*start)) return -1;
    }

    /* parameters */
    while (p < e) {
        const unsigned char *ns, *nend;
        char *value = NULL;
        int valid = 1;

        p++; /* ';' */
        while (p < e && html_is_http_space(*p)) p++;
        ns = p;
        while (p < e && *p != ';' && *p != '=') p++;
        nend = p;
        if (p < e && *p == ';') continue;
        if (p >= e) break;
        p++; /* '=' */
        if (p >= e) break;
        if (*p == '"') {
            /* quoted string: a backslash takes the next byte as it is */
            char *v = apr_palloc(mp, (e - p) + 1);
            apr_size_t vl = 0;

            p++;
            for (;;) {
                while (p < e && *p != '"' && *p != '\\') v[vl++] = (char)*p++;
                if (p >= e) break;
                if (*p == '\\') {
                    p++;
                    if (p >= e) { v[vl++] = '\\'; break; }
                    v[vl++] = (char)*p++;
                } else {
                    p++;
                    break;
                }
            }
            v[vl] = '\0';
            value = v;
            while (p < e && *p != ';') p++;
        } else {
            const unsigned char *vs = p, *ve;
            while (p < e && *p != ';') p++;
            ve = p;
            while (ve > vs && html_is_http_space(ve[-1])) ve--;
            if (ve == vs) continue;
            value = apr_pstrndup(mp, (const char *)vs, ve - vs);
        }
        if (nend - ns != 7 || strncasecmp((const char *)ns, "charset", 7) != 0) continue;
        {
            const unsigned char *c;
            for (c = (const unsigned char *)value; *c; c++) {
                if (!(*c == '\t' || (*c >= 0x20 && *c != 0x7F))) { valid = 0; break; }
            }
        }
        /* An invalid value is dropped, a later charset parameter can then
         * still be the first one kept. */
        if (!valid) continue;
        *label = value;
        return 1;
    }
    return 0;
}

static char *html_trim(apr_pool_t *mp, const char *s) {
    const char *end;

    while (html_is_space((unsigned char)*s)) s++;
    end = s + strlen(s);
    while (end > s && html_is_space((unsigned char)end[-1])) end--;
    return apr_pstrndup(mp, s, end - s);
}

/**
 * \brief Find the charset the page declares in its meta elements
 *
 * Conservative: if two declarations differ, or the browser's prescan of
 * the first 1024 bytes (see html_prescan_agrees()) does not find exactly
 * that label, the result is ambiguous.
 *
 * \param msr ModSecurity transaction resource
 * \param node Node to search from, in document order
 * \param label Set to the declared label
 *
 * \retval 1 Found, 0 none, -1 ambiguous
 */
static int html_declared_charset_walk(modsec_rec *msr, xmlNodePtr node, char **label) {
    int rc;

    for (; node != NULL; node = node->next) {
        if (node->type != XML_ELEMENT_NODE) continue;
        if (node->name != NULL && xmlStrcasecmp(node->name, BAD_CAST "meta") == 0) {
            xmlChar *value = xmlGetProp(node, BAD_CAST "charset");
            char *found = NULL;

            if (value != NULL) {
                found = html_trim(msr->mp, (const char *)value);
                xmlFree(value);
            } else {
                xmlChar *equiv = xmlGetProp(node, BAD_CAST "http-equiv");

                if (equiv != NULL) {
                    if (strcasecmp((const char *)equiv, "content-type") == 0) {
                        xmlChar *content = xmlGetProp(node, BAD_CAST "content");

                        if (content != NULL) {
                            found = html_extract_charset(msr->mp, (const char *)content);
                            if (found != NULL) found = html_trim(msr->mp, found);
                            xmlFree(content);
                        }
                    }
                    xmlFree(equiv);
                }
            }
            if (found != NULL) {
                if (*found == '\0') return -1;
                if (*label == NULL) {
                    *label = found;
                } else if (strcasecmp(*label, found) != 0) {
                    return -1;
                }
            }
        }
        if (node->children != NULL) {
            rc = html_declared_charset_walk(msr, node->children, label);
            if (rc < 0) return rc;
        }
    }
    return *label != NULL ? 1 : 0;
}

static int html_prescan_space(unsigned char c) {
    return c == 0x09 || c == 0x0A || c == 0x0C || c == 0x0D || c == 0x20;
}

static int html_prescan_alpha(unsigned char c) {
    return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z');
}

/**
 * \brief Read one attribute of a tag, as the WHATWG prescan does
 *
 * \retval 1 An attribute (name and value lowercased into the pool)
 * \retval 0 End of the tag
 * \retval -1 End of the data
 */
static int html_prescan_attr(apr_pool_t *mp, const unsigned char *b, apr_size_t n,
        apr_size_t *pos, char **name, char **value) {
    apr_size_t i = *pos;
    apr_size_t ns, nl = 0, vs = 0, vl = 0;
    unsigned char quote = 0;

    while (i < n && (html_prescan_space(b[i]) || b[i] == '/')) i++;
    if (i >= n) return -1;
    if (b[i] == '>') { *pos = i + 1; return 0; }

    ns = i;
    for (;;) {
        if (i >= n) return -1;
        if (b[i] == '=' && nl > 0) { i++; goto value; }
        if (html_prescan_space(b[i])) break;
        if (b[i] == '/' || b[i] == '>') goto done;
        i++; nl++;
    }
    while (i < n && html_prescan_space(b[i])) i++;
    if (i >= n) return -1;
    if (b[i] != '=') goto done;
    i++;
value:
    while (i < n && html_prescan_space(b[i])) i++;
    if (i >= n) return -1;
    if (b[i] == '"' || b[i] == '\'') {
        quote = b[i++];
        vs = i;
        while (i < n && b[i] != quote) i++;
        if (i >= n) return -1;
        vl = i - vs;
        i++;
        goto done;
    }
    if (b[i] == '>') goto done;
    vs = i;
    while (i < n && !html_prescan_space(b[i]) && b[i] != '>') i++;
    if (i >= n) return -1;
    vl = i - vs;
done:
    *pos = i;
    {
        char *p;
        *name = apr_pstrndup(mp, (const char *)b + ns, nl);
        *value = apr_pstrndup(mp, (const char *)b + vs, vl);
        for (p = *name; *p; p++) if (*p >= 'A' && *p <= 'Z') *p += 0x20;
        for (p = *value; *p; p++) if (*p >= 'A' && *p <= 'Z') *p += 0x20;
    }
    return 1;
}

/**
 * \brief Check that a browser's prescan finds the charset label
 *
 * Runs the WHATWG "prescan a byte stream to determine its encoding" over
 * the first 1024 bytes: comments are skipped, other tags' attributes are
 * read, and a "<meta" counts wherever it is (also in a script).
 *
 * \param mp Memory pool
 * \param data Page
 * \param len Page length
 * \param expect The label the page is parsed with
 *
 * \retval 1 At least one meta declaration there, and all name the label
 * \retval 0 Otherwise
 */
static int html_prescan_agrees(apr_pool_t *mp, const char *data, apr_size_t len,
        const char *expect) {
    const unsigned char *b = (const unsigned char *)data;
    apr_size_t n = len < 1024 ? len : 1024;
    apr_size_t pos = 0;
    int found = 0;

    while (pos < n) {
        if (n - pos >= 4 && memcmp(b + pos, "<!--", 4) == 0) {
            apr_size_t i = pos + 2;
            while (i + 2 < n && memcmp(b + i, "-->", 3) != 0) i++;
            if (i + 2 >= n) break;
            pos = i + 3;
        } else if (n - pos >= 6 && strncasecmp((const char *)b + pos, "<meta", 5) == 0
                && (html_prescan_space(b[pos + 5]) || b[pos + 5] == '/')) {
            char *name, *value, *charset = NULL;
            int got_pragma = 0, need_pragma = -1, seen_he = 0, seen_ct = 0, seen_cs = 0, rc;

            pos += 6;
            while ((rc = html_prescan_attr(mp, b, n, &pos, &name, &value)) == 1) {
                if (strcmp(name, "http-equiv") == 0) {
                    if (seen_he++) continue;
                    if (strcmp(value, "content-type") == 0) got_pragma = 1;
                } else if (strcmp(name, "content") == 0) {
                    if (seen_ct++) continue;
                    if (charset == NULL) {
                        char *c = html_extract_charset(mp, value);
                        if (c != NULL) { charset = c; need_pragma = 1; }
                    }
                } else if (strcmp(name, "charset") == 0) {
                    if (seen_cs++) continue;
                    charset = value;
                    need_pragma = 0;
                }
            }
            if (rc < 0) break;
            if (need_pragma == -1 || (need_pragma == 1 && !got_pragma) || charset == NULL) continue;
            found = 1;
            if (strcasecmp(html_trim(mp, charset), expect) != 0) return 0;
        } else if (b[pos] == '<' && n - pos >= 2 && (html_prescan_alpha(b[pos + 1])
                || (b[pos + 1] == '/' && n - pos >= 3 && html_prescan_alpha(b[pos + 2])))) {
            char *name, *value;
            int rc;

            pos++;
            while (pos < n && !html_prescan_space(b[pos]) && b[pos] != '>') pos++;
            if (pos >= n) break;
            if (b[pos] == '>') { pos++; continue; }
            while ((rc = html_prescan_attr(mp, b, n, &pos, &name, &value)) == 1);
            if (rc < 0) break;
        } else if (b[pos] == '<' && n - pos >= 2 && (b[pos + 1] == '!' || b[pos + 1] == '/'
                || b[pos + 1] == '?')) {
            while (pos < n && b[pos] != '>') pos++;
            if (pos >= n) break;
            pos++;
        } else {
            pos++;
        }
    }
    return found;
}

static int html_declared_charset(modsec_rec *msr, xmlDocPtr doc, char **label) {
    int rc;

    *label = NULL;
    rc = html_declared_charset_walk(msr, xmlDocGetRootElement(doc), label);
    if (rc != 1) return rc;

    /* A browser finds the declaration with the prescan of the first 1024
     * bytes: it must find this label there, and no other. */
    if (!html_prescan_agrees(msr->mp, msr->resbody_data, msr->resbody_length, *label)) return -1;
    return 1;
}

/* 1 if the body starts with a UTF-8 byte order mark. */
static int html_utf8_bom(modsec_rec *msr) {
    const unsigned char *b = (const unsigned char *)msr->resbody_data;

    return msr->resbody_length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF;
}

/* 1 if the body is plain ASCII without ESC (ISO-2022 escapes) and NUL
 * (a UTF-16 page without a byte order mark). */
static int html_body_ascii(modsec_rec *msr) {
    apr_size_t i;

    for (i = 0; i < msr->resbody_length; i++) {
        unsigned char c = (unsigned char)msr->resbody_data[i];
        if (c >= 0x80 || c == 0x1B || c == 0x00) return 0;
    }
    return 1;
}

/* 1 if the body is valid UTF-8 (no overlong forms, surrogates or values
 * above U+10FFFF). */
static int html_body_utf8(modsec_rec *msr) {
    const unsigned char *p = (const unsigned char *)msr->resbody_data;
    apr_size_t i = 0, n = msr->resbody_length;

    while (i < n) {
        unsigned char c = p[i];
        apr_size_t len, k;
        unsigned long cp;

        if (c < 0x80) { i++; continue; }
        else if (c >= 0xC2 && c <= 0xDF) { len = 2; cp = c & 0x1F; }
        else if (c >= 0xE0 && c <= 0xEF) { len = 3; cp = c & 0x0F; }
        else if (c >= 0xF0 && c <= 0xF4) { len = 4; cp = c & 0x07; }
        else return 0;
        if (n - i < len) return 0;
        for (k = 1; k < len; k++) {
            if ((p[i + k] & 0xC0) != 0x80) return 0;
            cp = (cp << 6) | (p[i + k] & 0x3F);
        }
        if ((len == 3 && (cp < 0x800 || (cp >= 0xD800 && cp <= 0xDFFF)))
                || (len == 4 && (cp < 0x10000 || cp > 0x10FFFF))) return 0;
        i += len;
    }
    return 1;
}

/**
 * \brief Choose how the page is read and written back
 *
 * \param msr ModSecurity transaction resource
 * \param parse_as Set to the encoding to parse the body with
 *
 * \retval The encoding to write the page in, NULL if the page must be sent
 *         unchanged
 */
static const char *html_page_encoding(modsec_rec *msr, const char **parse_as, const char **declared) {
    const unsigned char *b = (const unsigned char *)msr->resbody_data;
    apr_size_t n = msr->resbody_length;
    const char *ctype;
    char *label = NULL;
    int cls = HTML_CS_NONE;
    int header = 0;
    int rc;
    int bom = html_utf8_bom(msr);
    int ascii = html_body_ascii(msr);

    *parse_as = "ISO-8859-1";
    *declared = NULL;

    /* NUL: a UTF-16 page without a byte order mark (a browser recognises
     * it by its XML declaration), or no HTML page a browser reads as ours. */
    if (memchr(msr->resbody_data, 0, n) != NULL) {
        msr_log(msr, 3, "html_page_encoding: NUL byte, the response is not rewritten.");
        return NULL;
    }

    /* A byte order mark decides the encoding for a browser, whatever the
     * header or the page declares (WHATWG Encoding, "decode"). A UTF-8 page
     * with one is parsed and written as UTF-8 (without the mark, which
     * inject_hashed_response_body() puts back); a UTF-16 one is not
     * rewritten. */
    if (bom) {
        if (html_body_utf8(msr)) {
            *parse_as = "UTF-8";
            return "UTF-8";
        }
        msr_log(msr, 3, "html_page_encoding: UTF-8 byte order mark on a body that is "
                    "not UTF-8, the response is not rewritten.");
        return NULL;
    }
    if (n >= 2 && ((b[0] == 0xFE && b[1] == 0xFF) || (b[0] == 0xFF && b[1] == 0xFE))) {
        msr_log(msr, 3, "html_page_encoding: UTF-16 byte order mark, the response is not rewritten.");
        return NULL;
    }

    /* The Content-Type the client gets: Apache adds AddDefaultCharset when
     * it sends the headers. */
#if !(defined(VERSION_IIS)) && !(defined(VERSION_STANDALONE)) && !(defined(VERSION_NGINX))
    ctype = ap_make_content_type(msr->r, msr->r->content_type);
#else
    ctype = msr->r->content_type;
#endif
    if (ctype == NULL) ctype = "";

    /* Charset in the header: a browser uses it, not the page's. Only the
     * MIME parameter named charset counts; a header that is not a MIME type
     * leaves the charset unknown. */
    rc = html_header_charset(msr->mp, ctype, &label);
    if (rc < 0) {
        cls = HTML_CS_OTHER;
        header = 1;
    } else if (rc == 1) {
        label = html_trim(msr->mp, label);
        cls = (*label != '\0') ? html_label_class(label) : HTML_CS_OTHER;
        header = 1;
    }

    /* A plain ASCII body reads the same in any charset a browser can apply
     * to it (except UTF-16, which only a header can select): write it as
     * ASCII, with character references for everything else, whatever it
     * declares. */
    if (ascii && cls != HTML_CS_UTF16) return "ASCII";

    if (!header) {
        xmlDocPtr doc = htmlReadMemory(msr->resbody_data, msr->resbody_length, NULL,
                "ISO-8859-1", HTML_PARSE_RECOVER | HTML_PARSE_NOBLANKS | HTML_PARSE_NOERROR | HTML_PARSE_NOWARNING);
        int rc = 0;

        if (doc != NULL) {
            rc = html_declared_charset(msr, doc, &label);
            xmlFreeDoc(doc);
        }
        if (rc == 1) {
            cls = html_label_class(label);
            /* A meta element cannot declare UTF-16: browsers use UTF-8. */
            if (cls == HTML_CS_UTF16) cls = HTML_CS_UTF8;
        } else if (rc < 0) {
            cls = HTML_CS_OTHER;
        }
    }

    if (!header && label != NULL) *declared = label;
    if (cls == HTML_CS_UTF8 && html_body_utf8(msr)) {
        *parse_as = "UTF-8";
        return "UTF-8";
    }
    if (cls == HTML_CS_LATIN1) return "ISO-8859-1";

    msr_log(msr, 3, "html_page_encoding: Charset [%s] cannot be kept, "
                "the response is not rewritten.",
                label ? log_escape_ex(msr->mp, label, strlen(label) > 64 ? 64 : strlen(label)) : "none");
    return NULL;
}

/**
 * \brief Init html response body parser
 *
 * \param msr ModSecurity transaction resource
 *
 * \retval 1 on success
 * \retval -1 on fail
 */
int init_response_body_html_parser(modsec_rec *msr)   {
    const char *parse_as = NULL;
    const char *encoding = NULL;
    const char *declared = NULL;
    int skip;

    if(msr == NULL) return -1;

    if(msr->r == NULL) return -1;

    if(msr->r->content_type == NULL) return -1;

    if(msr->crypto_html_tree != NULL){
        xmlFreeDoc(msr->crypto_html_tree);
        msr->crypto_html_tree = NULL;
    }
    msr->crypto_html_encoding = NULL;
    msr->crypto_html_declared = NULL;

    if((strncmp("text/html",msr->r->content_type,  9) != 0)){
        if (msr->txcfg->debuglog_level >= 4)
            msr_log(msr, 4,
                    "init_response_body_html_parser: skipping html_tree generation for Content[%s].", msr->r->content_type);
        if(msr->crypto_html_tree != NULL){
            xmlFreeDoc(msr->crypto_html_tree);
            msr->crypto_html_tree = NULL;
        }
        return -1;
    }

    if (msr->resbody_length == 0) {
        if (msr->txcfg->debuglog_level >= 4)
            msr_log(msr, 4, "init_response_body_html_parser: skipping html_tree generation for zero length respomse body.");
        msr->crypto_html_tree = NULL;
        return 0;
    }

    if ((msr->r->content_encoding != NULL)
            && (apr_strnatcasecmp(msr->r->content_encoding, "(null)") != 0)) {
        /* The body is encoded (compressed): it was parsed with the
         * Content-Encoding value as a charset. */
        msr_log(msr, 3, "init_response_body_html_parser: Content-Encoding [%s], "
                    "the response is not rewritten.", log_escape_ex(msr->mp, msr->r->content_encoding,
                    strlen(msr->r->content_encoding) > 64 ? 64 : strlen(msr->r->content_encoding)));
        return -1;
    }

    encoding = html_page_encoding(msr, &parse_as, &declared);
    if (encoding == NULL) return -1;

    if (msr->txcfg->debuglog_level >= 4)
        msr_log(msr, 4, "init_response_body_html_parser: Parsing as [%s], writing as [%s].",
                parse_as, encoding);

    /* The page keeps its own declaration: it used to be replaced with
     * ISO-8859-1, so a browser read a Shift_JIS, GBK or Big5 page as
     * ISO-8859-1. */
    /* A UTF-8 byte order mark is left out of the tree (libxml2 versions
     * differ in what they do with it) and put back when the page is
     * written. */
    skip = html_utf8_bom(msr) ? 3 : 0;
    msr->crypto_html_tree = htmlReadMemory(msr->resbody_data + skip, msr->resbody_length - skip, NULL,
            parse_as, HTML_PARSE_RECOVER | HTML_PARSE_NOBLANKS | HTML_PARSE_NOERROR | HTML_PARSE_NOWARNING);
    if (msr->crypto_html_tree != NULL) {
        msr->crypto_html_encoding = encoding;
        msr->crypto_html_declared = declared;
    }

    if(msr->crypto_html_tree == NULL){
        if (msr->txcfg->debuglog_level >= 4)
            msr_log(msr, 4,
                    "init_response_body_html_parser: Failed to parse response body.");
        return -1;
    }
    else {
        if (msr->txcfg->debuglog_level >= 4)
            msr_log(msr, 4,
                    "init_response_body_html_parser: Successfully html parser generated.");
        return 1;
    }

    return 1;
}

/**
 * \brief Execute all hash methods
 *
 * \param msr ModSecurity transaction resource
 * \param link The html attr value to be checked
 * \param type The hash method type
 *
 * \retval 1 Match
 * \retval 0 No Match
 * \retval -1 on fail
 */
int do_hash_method(modsec_rec *msr, char *link, int type)   {
    assert(msr != NULL);
    assert(link != NULL);
    hash_method **em = NULL;
    int i = 0;
    char *error_msg = NULL;
    char *my_error_msg = NULL;
    int ovector[33];
    int rc;

    if(msr == NULL) return -1;

    em = (hash_method **)msr->txcfg->hash_method->elts;

    if(msr->txcfg->hash_method->nelts == 0)
        return 1;

    for (i = 0; i < msr->txcfg->hash_method->nelts; i++) {

        if(em[i] != NULL && em[i]->param_data != NULL){

            switch(type)    {
                case HASH_URL_HREF_HASH_PM:
                    if(em[i]->type == HASH_URL_HREF_HASH_PM)   {
                        const char *match = NULL;
                        apr_status_t rc = 0;
                        ACMPT pt;

                        pt.parser = (ACMP *)em[i]->param_data;
                        pt.ptr = NULL;

                        rc = acmp_process_quick(&pt, &match, link, strlen(link));

                        if (rc) {
                            return 1;
                        } else  {
                            return 0;
                        }
                    }
                    break;
                case HASH_URL_HREF_HASH_RX:
                    if(em[i]->type == HASH_URL_HREF_HASH_RX)   {
                        rc = msc_regexec_capture(em[i]->param_data, link, strlen(link), ovector, 30, &my_error_msg);
#ifndef WITH_PCRE
                        if ((rc == PCRE2_ERROR_MATCHLIMIT) || (rc == PCRE2_ERROR_RECURSIONLIMIT)) {
#else
                        if ((rc == PCRE_ERROR_MATCHLIMIT) || (rc == PCRE_ERROR_RECURSIONLIMIT)) {
#endif
                            msc_string *s = (msc_string *)apr_pcalloc(msr->mp, sizeof(msc_string));

                            if (s == NULL) return -1;
                            s->name = apr_pstrdup(msr->mp, "MSC_PCRE_LIMITS_EXCEEDED");
                            if (s->name == NULL) return -1;
                            s->name_len = strlen(s->name);
                            s->value = apr_pstrdup(msr->mp, "1");
                            if (s->value == NULL) return -1;
                            s->value_len = 1;
                            apr_table_setn(msr->tx_vars, s->name, (void *)s);

                            error_msg = apr_psprintf(msr->mp,
                                    "Execution error - "
                                    "PCRE limits exceeded for Hash regex [%s] (%d): %s",
                                    em[i]->param,rc, my_error_msg);

                            if (msr->txcfg->debuglog_level >= 4)
                                msr_log(msr, 4, "%s.", error_msg);

                            return 0; /* No match. */
                        }
                        else if (rc < -1) {
                            error_msg = apr_psprintf(msr->mp, "Regex execution failed (%d): %s",
                                    rc, my_error_msg);
                            if (msr->txcfg->debuglog_level >= 4)
                                msr_log(msr, 4, "%s.", error_msg);
                            return -1;
                        }
#ifndef WITH_PCRE
                        if (rc != PCRE2_ERROR_NOMATCH) { /* Match. */
#else
                        if (rc != PCRE_ERROR_NOMATCH) { /* Match. */
#endif
                            return 1;
                        }
                    }
                    break;
                case HASH_URL_FACTION_HASH_PM:
                    if(em[i]->type == HASH_URL_FACTION_HASH_PM)   {
                       const char *match = NULL;
                        apr_status_t rc = 0;
                        ACMPT pt;

                        pt.parser = (ACMP *)em[i]->param_data;
                        pt.ptr = NULL;

                        rc = acmp_process_quick(&pt, &match, link, strlen(link));

                        if (rc) {
                            return 1;
                        } else  {
                            return 0;
                        }
                    }
                    break;
                case HASH_URL_FACTION_HASH_RX:
                    if(em[i]->type == HASH_URL_FACTION_HASH_RX)   {
                        rc = msc_regexec_capture(em[i]->param_data, link, strlen(link), ovector, 30, &my_error_msg);
#ifndef WITH_PCRE
                        if ((rc == PCRE2_ERROR_MATCHLIMIT) || (rc == PCRE2_ERROR_RECURSIONLIMIT)) {
#else
                        if ((rc == PCRE_ERROR_MATCHLIMIT) || (rc == PCRE_ERROR_RECURSIONLIMIT)) {
#endif
                            msc_string *s = (msc_string *)apr_pcalloc(msr->mp, sizeof(msc_string));

                            if (s == NULL) return -1;
                            s->name = apr_pstrdup(msr->mp, "MSC_PCRE_LIMITS_EXCEEDED");
                            if (s->name == NULL) return -1;
                            s->name_len = strlen(s->name);
                            s->value = apr_pstrdup(msr->mp, "1");
                            if (s->value == NULL) return -1;
                            s->value_len = 1;
                            apr_table_setn(msr->tx_vars, s->name, (void *)s);

                            error_msg = apr_psprintf(msr->mp,
                                    "Execution error - "
                                    "PCRE limits exceeded for Hash regex [%s] (%d): %s",
                                    em[i]->param,rc, my_error_msg);

                            if (msr->txcfg->debuglog_level >= 4)
                                msr_log(msr, 4, "%s.", error_msg);

                            return 0; /* No match. */
                        }
                        else if (rc < -1) {
                            error_msg = apr_psprintf(msr->mp, "Regex execution failed (%d): %s",
                                    rc, my_error_msg);
                            if (msr->txcfg->debuglog_level >= 4)
                                msr_log(msr, 4, "%s.", error_msg);
                            return -1;
                        }
#ifndef WITH_PCRE
                        if (rc != PCRE2_ERROR_NOMATCH) { /* Match. */
#else
                        if (rc != PCRE_ERROR_NOMATCH) { /* Match. */
#endif
                            return 1;
                        }
                    }
                    break;
                case HASH_URL_LOCATION_HASH_PM:
                    if(em[i]->type == HASH_URL_LOCATION_HASH_PM)   {
                       const char *match = NULL;
                        apr_status_t rc = 0;
                        ACMPT pt;

                        pt.parser = (ACMP *)em[i]->param_data;
                        pt.ptr = NULL;

                        rc = acmp_process_quick(&pt, &match, link, strlen(link));

                        if (rc) {
                            return 1;
                        } else  {
                            return 0;
                        }
                    }
                    break;
                case HASH_URL_LOCATION_HASH_RX:
                    if(em[i]->type == HASH_URL_LOCATION_HASH_RX)   {
                        rc = msc_regexec_capture(em[i]->param_data, link, strlen(link), ovector, 30, &my_error_msg);
#ifndef WITH_PCRE
                        if ((rc == PCRE2_ERROR_MATCHLIMIT) || (rc == PCRE2_ERROR_RECURSIONLIMIT)) {
#else
                        if ((rc == PCRE_ERROR_MATCHLIMIT) || (rc == PCRE_ERROR_RECURSIONLIMIT)) {
#endif
                            msc_string *s = (msc_string *)apr_pcalloc(msr->mp, sizeof(msc_string));

                            if (s == NULL) return -1;
                            s->name = apr_pstrdup(msr->mp, "MSC_PCRE_LIMITS_EXCEEDED");
                            if (s->name == NULL) return -1;
                            s->name_len = strlen(s->name);
                            s->value = apr_pstrdup(msr->mp, "1");
                            if (s->value == NULL) return -1;
                            s->value_len = 1;
                            apr_table_setn(msr->tx_vars, s->name, (void *)s);

                            error_msg = apr_psprintf(msr->mp,
                                    "Execution error - "
                                    "PCRE limits exceeded for Hash regex [%s] (%d): %s",
                                    em[i]->param,rc, my_error_msg);

                            if (msr->txcfg->debuglog_level >= 4)
                                msr_log(msr, 4, "%s.", error_msg);

                            return 0; /* No match. */
                        }
                        else if (rc < -1) {
                            error_msg = apr_psprintf(msr->mp, "Regex execution failed (%d): %s",
                                    rc, my_error_msg);
                            if (msr->txcfg->debuglog_level >= 4)
                                msr_log(msr, 4, "%s.", error_msg);
                            return -1;
                        }
#ifndef WITH_PCRE
                        if (rc != PCRE2_ERROR_NOMATCH) { /* Match. */
#else
                        if (rc != PCRE_ERROR_NOMATCH) { /* Match. */
#endif
                            return 1;
                        }
                    }
                    break;
                case HASH_URL_IFRAMESRC_HASH_PM:
                    if(em[i]->type == HASH_URL_IFRAMESRC_HASH_PM)   {
                       const char *match = NULL;
                        apr_status_t rc = 0;
                        ACMPT pt;

                        pt.parser = (ACMP *)em[i]->param_data;
                        pt.ptr = NULL;

                        rc = acmp_process_quick(&pt, &match, link, strlen(link));

                        if (rc) {
                            return 1;
                        } else  {
                            return 0;
                        }
                    }
                    break;
                case HASH_URL_IFRAMESRC_HASH_RX:
                    if(em[i]->type == HASH_URL_IFRAMESRC_HASH_RX)   {
                        rc = msc_regexec_capture(em[i]->param_data, link, strlen(link), ovector, 30, &my_error_msg);
#ifndef WITH_PCRE
                        if ((rc == PCRE2_ERROR_MATCHLIMIT) || (rc == PCRE2_ERROR_RECURSIONLIMIT)) {
#else
                        if ((rc == PCRE_ERROR_MATCHLIMIT) || (rc == PCRE_ERROR_RECURSIONLIMIT)) {
#endif
                            msc_string *s = (msc_string *)apr_pcalloc(msr->mp, sizeof(msc_string));

                            if (s == NULL) return -1;
                            s->name = apr_pstrdup(msr->mp, "MSC_PCRE_LIMITS_EXCEEDED");
                            if (s->name == NULL) return -1;
                            s->name_len = strlen(s->name);
                            s->value = apr_pstrdup(msr->mp, "1");
                            if (s->value == NULL) return -1;
                            s->value_len = 1;
                            apr_table_setn(msr->tx_vars, s->name, (void *)s);

                            error_msg = apr_psprintf(msr->mp,
                                    "Execution error - "
                                    "PCRE limits exceeded for Hash regex [%s] (%d): %s",
                                    em[i]->param,rc, my_error_msg);

                            if (msr->txcfg->debuglog_level >= 4)
                                msr_log(msr, 4, "%s.", error_msg);

                            return 0; /* No match. */
                        }
                        else if (rc < -1) {
                            error_msg = apr_psprintf(msr->mp, "Regex execution failed (%d): %s",
                                    rc, my_error_msg);
                            if (msr->txcfg->debuglog_level >= 4)
                                msr_log(msr, 4, "%s.", error_msg);
                            return -1;
                        }
#ifndef WITH_PCRE
                        if (rc != PCRE2_ERROR_NOMATCH) { /* Match. */
#else
                        if (rc != PCRE_ERROR_NOMATCH) { /* Match. */
#endif
                            return 1;
                        }
                    }
                    break;
                case HASH_URL_FRAMESRC_HASH_PM:
                    if(em[i]->type == HASH_URL_FRAMESRC_HASH_PM)   {
                       const char *match = NULL;
                        apr_status_t rc = 0;
                        ACMPT pt;

                        pt.parser = (ACMP *)em[i]->param_data;
                        pt.ptr = NULL;

                        rc = acmp_process_quick(&pt, &match, link, strlen(link));

                        if (rc) {
                            return 1;
                        } else  {
                            return 0;
                        }
                    }
                    break;
                case HASH_URL_FRAMESRC_HASH_RX:
                    if(em[i]->type == HASH_URL_FRAMESRC_HASH_RX)   {
                        rc = msc_regexec_capture(em[i]->param_data, link, strlen(link), ovector, 30, &my_error_msg);
#ifndef WITH_PCRE
                        if ((rc == PCRE2_ERROR_MATCHLIMIT) || (rc == PCRE2_ERROR_RECURSIONLIMIT)) {
#else
                        if ((rc == PCRE_ERROR_MATCHLIMIT) || (rc == PCRE_ERROR_RECURSIONLIMIT)) {
#endif
                            msc_string *s = (msc_string *)apr_pcalloc(msr->mp, sizeof(msc_string));

                            if (s == NULL) return -1;
                            s->name = apr_pstrdup(msr->mp, "MSC_PCRE_LIMITS_EXCEEDED");
                            if (s->name == NULL) return -1;
                            s->name_len = strlen(s->name);
                            s->value = apr_pstrdup(msr->mp, "1");
                            if (s->value == NULL) return -1;
                            s->value_len = 1;
                            apr_table_setn(msr->tx_vars, s->name, (void *)s);

                            error_msg = apr_psprintf(msr->mp,
                                    "Execution error - "
                                    "PCRE limits exceeded for Hash regex [%s] (%d): %s",
                                    em[i]->param,rc, my_error_msg);

                            if (msr->txcfg->debuglog_level >= 4)
                                msr_log(msr, 4, "%s.", error_msg);

                            return 0; /* No match. */
                        }
                        else if (rc < -1) {
                            error_msg = apr_psprintf(msr->mp, "Regex execution failed (%d): %s",
                                    rc, my_error_msg);
                            if (msr->txcfg->debuglog_level >= 4)
                                msr_log(msr, 4, "%s.", error_msg);
                            return -1;
                        }
#ifndef WITH_PCRE
                        if (rc != PCRE2_ERROR_NOMATCH) { /* Match. */
#else
                        if (rc != PCRE_ERROR_NOMATCH) { /* Match. */
#endif
                            return 1;
                        }
                    }
                    break;
            }
        }

    }
    return 0;
}

/**
 * \brief Tell whether a SecHashMethod* applies to the links in the response body
 *
 * \param msr ModSecurity transaction resource
 *
 * \retval 1 if a href, form action, iframe src or frame src method is set
 * \retval 0 otherwise
 */
int response_body_has_hash_method(modsec_rec *msr) {
    directory_config *dcfg = msr->txcfg;

    return dcfg->crypto_hash_href_rx || dcfg->crypto_hash_href_pm
        || dcfg->crypto_hash_faction_rx || dcfg->crypto_hash_faction_pm
        || dcfg->crypto_hash_iframesrc_rx || dcfg->crypto_hash_iframesrc_pm
        || dcfg->crypto_hash_framesrc_rx || dcfg->crypto_hash_framesrc_pm;
}

/**
 * \brief Hash the html elements
 *
 * \param msr ModSecurity transaction resource
 *
 * \retval 1 On success
 * \retval 0 No element was changed
 * \retval -1 On fail
 */
int hash_response_body_links(modsec_rec *msr)   {
    int lsize = 0, fsize = 0, lcount = 0, fcount = 0, i;
    int isize = 0, icount = 0, frsize = 0, frcount = 0;
    size_t bytes = 0;
    xmlXPathContextPtr  xpathCtx = NULL;
    xmlXPathObjectPtr   xpathObj = NULL;
    xmlChar *content_option = NULL;
    char *mac_link = NULL;
    int rc, elts = 0;

    if(msr == NULL)
        return -1;

    if (msr->crypto_html_tree == NULL) {
        if (msr->txcfg->debuglog_level >= 4)
            msr_log(msr, 4, "hash_response_body_links: Cannot parse NULL html tree");
        return -1;
    }

    if (!response_body_has_hash_method(msr))
        return -1;

    xpathCtx = xmlXPathNewContext(msr->crypto_html_tree);
    if(xpathCtx == NULL) {
        if (msr->txcfg->debuglog_level >= 4)
            msr_log(msr, 4, "hash_response_body_links: Unable to create Xpath context.");
        goto ctx_error;
    }

    lcount=fcount=0;

    if(msr->txcfg->crypto_hash_href_rx == 1 || msr->txcfg->crypto_hash_href_pm == 1)    {

        xpathObj = xmlXPathEvalExpression((xmlChar*)"//*[@href]", xpathCtx);
        if(xpathObj == NULL) {
            if (msr->txcfg->debuglog_level >= 4)
                msr_log(msr, 4,
                        "hash_response_body_links: Unable to evaluate xpath expression.");
            goto obj_error;
        }

        lsize = (xpathObj->nodesetval) ? xpathObj->nodesetval->nodeNr : 0;
        for(i = lsize - 1; i >=0; i--) {
            register xmlNodePtr cur;

            cur = xpathObj->nodesetval->nodeTab[i];
            if(cur != NULL){
                xmlChar *href = xmlGetProp(cur, (const xmlChar *) "href");
                char *content_href = normalize_path(msr, (char *)href);

                if(content_href != NULL && strstr(content_href,msr->txcfg->crypto_param_name) == NULL) {
                    if(msr->txcfg->crypto_hash_href_rx == 1)    {
                        rc = do_hash_method(msr, (char *)content_href, HASH_URL_HREF_HASH_RX);
                        if(rc > 0)  {
                            mac_link = NULL;
                            mac_link = do_hash_link(msr, (char *)content_href, FULL_LINK);
                            if(mac_link != NULL) {
                                xmlSetProp(cur, (const xmlChar *) "href", (const xmlChar *) mac_link);
                                lcount++;
                                bytes += strlen(mac_link);
                                msr->of_stream_changed = 1;
                            }
                            mac_link = NULL;
                            if(href != NULL)
                                xmlFree(href);
                            continue;
                        }
                    }
                    if(msr->txcfg->crypto_hash_href_pm == 1)    {
                        rc = do_hash_method(msr, (char *)content_href, HASH_URL_HREF_HASH_PM);
                        if(rc > 0)  {
                            mac_link = NULL;
                            mac_link = do_hash_link(msr, (char *)content_href, FULL_LINK);
                            if(mac_link != NULL) {
                                xmlSetProp(cur, (const xmlChar *) "href", (const xmlChar *) mac_link);
                                lcount++;
                                bytes += strlen(mac_link);
                                msr->of_stream_changed = 1;
                            }
                            mac_link = NULL;
                            if(href != NULL)
                                xmlFree(href);
                            continue;
                        }
                    }
                }

                if(href != NULL)    {
                    xmlFree(href);
                    href = NULL;
                }
            }
        }

        if(xpathObj != NULL)
            xmlXPathFreeObject(xpathObj);
    }

    if(msr->txcfg->crypto_hash_faction_rx == 1 || msr->txcfg->crypto_hash_faction_pm == 1) {
        xpathObj = xmlXPathEvalExpression((xmlChar*)"//form", xpathCtx);
        if(xpathObj == NULL) {
            if (msr->txcfg->debuglog_level >= 4)
                msr_log(msr, 4,
                        "hash_response_body_links: Unable to evaluate xpath expression.");
            goto obj_error;
        }

        fsize = (xpathObj->nodesetval) ? xpathObj->nodesetval->nodeNr : 0;
        for(i = fsize - 1; i >=0; i--) {
            register xmlNodePtr cur;

            cur = xpathObj->nodesetval->nodeTab[i];
            if((cur != NULL)){
                xmlChar *action = NULL;
                char *content_action = NULL;

                if(content_option)
                    xmlFree(content_option);

                action = xmlGetProp(cur, (const xmlChar *) "action");
                content_action = normalize_path(msr, (char *)action);
                content_option = xmlGetProp(cur, (const xmlChar *) "option");

                if(content_action != NULL && content_option == NULL && strstr(content_action,msr->txcfg->crypto_param_name) == NULL) {
                    if(msr->txcfg->crypto_hash_faction_rx == 1) {
                        rc = do_hash_method(msr, (char *)content_action, HASH_URL_FACTION_HASH_RX);
                        if(rc > 0)  {
                            mac_link = NULL;
                            mac_link = do_hash_link(msr, (char *)content_action, FULL_LINK);
                            if(mac_link != NULL) {
                                xmlSetProp(cur, (const xmlChar *) "action", (const xmlChar *) mac_link);
                                fcount++;
                                bytes += strlen(mac_link);
                                msr->of_stream_changed = 1;
                            }
                            mac_link = NULL;
                            if(action != NULL)
                                xmlFree(action);
                            continue;
                        }
                    }
                    if(msr->txcfg->crypto_hash_faction_pm == 1) {
                        rc = do_hash_method(msr, (char *)content_action, HASH_URL_FACTION_HASH_PM);
                        if(rc > 0)  {
                            mac_link = NULL;
                            mac_link = do_hash_link(msr, (char *)content_action, FULL_LINK);
                            if(mac_link != NULL) {
                                xmlSetProp(cur, (const xmlChar *) "action", (const xmlChar *) mac_link);
                                fcount++;
                                bytes += strlen(mac_link);
                                msr->of_stream_changed = 1;
                            }
                            mac_link = NULL;
                            if(action != NULL)
                                xmlFree(action);
                            continue;
                        }
                    }
                }

                if(action != NULL)  {
                    xmlFree(action);
                    action = NULL;
                }

                if(content_option)  {
                    xmlFree(content_option);
                    content_option = NULL;
                }
            }
        }

        if(xpathObj != NULL)
            xmlXPathFreeObject(xpathObj);
    }

    if(msr->txcfg->crypto_hash_iframesrc_rx == 1 || msr->txcfg->crypto_hash_iframesrc_pm == 1) {
        xpathObj = xmlXPathEvalExpression((xmlChar*)"//iframe", xpathCtx);
        if(xpathObj == NULL) {
            if (msr->txcfg->debuglog_level >= 4)
                msr_log(msr, 4,
                        "hash_response_body_links: Unable to evaluate xpath expression.");
            goto obj_error;
        }

        isize = (xpathObj->nodesetval) ? xpathObj->nodesetval->nodeNr : 0;
        for(i = isize - 1; i >=0; i--) {
            register xmlNodePtr cur;

            cur = xpathObj->nodesetval->nodeTab[i];
            if((cur != NULL)){

                xmlChar *src = xmlGetProp(cur, (const xmlChar *) "src");
                char *content_src = normalize_path(msr, (char *)src);

                if(content_src != NULL && strstr(content_src,msr->txcfg->crypto_param_name) == NULL) {
                    if(msr->txcfg->crypto_hash_iframesrc_rx == 1) {
                        rc = do_hash_method(msr, (char *)content_src, HASH_URL_IFRAMESRC_HASH_RX);
                        if(rc > 0)  {
                            mac_link = NULL;
                            mac_link = do_hash_link(msr, (char *)content_src, FULL_LINK);
                            if(mac_link != NULL) {
                                xmlSetProp(cur, (const xmlChar *) "src", (const xmlChar *) mac_link);
                                icount++;
                                bytes += strlen(mac_link);
                                msr->of_stream_changed = 1;
                            }
                            mac_link = NULL;
                            if(src != NULL)
                                xmlFree(src);
                            continue;
                        }
                    }
                    if(msr->txcfg->crypto_hash_iframesrc_pm == 1) {
                        rc = do_hash_method(msr, (char *)content_src, HASH_URL_IFRAMESRC_HASH_PM);
                        if(rc > 0)  {
                            mac_link = NULL;
                            mac_link = do_hash_link(msr, (char *)content_src, FULL_LINK);
                            if(mac_link != NULL) {
                                xmlSetProp(cur, (const xmlChar *) "src", (const xmlChar *) mac_link);
                                icount++;
                                bytes += strlen(mac_link);
                                msr->of_stream_changed = 1;
                            }
                            mac_link = NULL;
                            if(src != NULL)
                                xmlFree(src);
                            continue;
                        }
                    }
                }

                if(src != NULL) {
                    xmlFree(src);
                    src = NULL;
                }
            }
        }

        if(xpathObj != NULL)
            xmlXPathFreeObject(xpathObj);
    }

    if(msr->txcfg->crypto_hash_framesrc_rx == 1 || msr->txcfg->crypto_hash_framesrc_pm == 1) {
        xpathObj = xmlXPathEvalExpression((xmlChar*)"//frame", xpathCtx);
        if(xpathObj == NULL) {
            if (msr->txcfg->debuglog_level >= 4)
                msr_log(msr, 4,
                        "hash_response_body_links: Unable to evaluate xpath expression.");
            goto obj_error;
        }

        frsize = (xpathObj->nodesetval) ? xpathObj->nodesetval->nodeNr : 0;
        for(i = frsize - 1; i >=0; i--) {
            register xmlNodePtr cur;

            cur = xpathObj->nodesetval->nodeTab[i];
            if((cur != NULL)){

                xmlChar *src = xmlGetProp(cur, (const xmlChar *) "src");
                char *content_src = normalize_path(msr, (char *)src);

                if(content_src != NULL && strstr(content_src,msr->txcfg->crypto_param_name) == NULL) {
                    if(msr->txcfg->crypto_hash_framesrc_rx == 1) {
                        rc = do_hash_method(msr, (char *)content_src, HASH_URL_FRAMESRC_HASH_RX);
                        if(rc > 0)  {
                            mac_link = NULL;
                            mac_link = do_hash_link(msr, (char *)content_src, FULL_LINK);
                            if(mac_link != NULL) {
                                xmlSetProp(cur, (const xmlChar *) "src", (const xmlChar *) mac_link);
                                frcount++;
                                bytes += strlen(mac_link);
                                msr->of_stream_changed = 1;
                            }
                            mac_link = NULL;
                            if(src != NULL)
                                xmlFree(src);
                            continue;
                        }
                    }
                    if(msr->txcfg->crypto_hash_framesrc_pm == 1) {
                        rc = do_hash_method(msr, (char *)content_src, HASH_URL_FRAMESRC_HASH_PM);
                        if(rc > 0)  {
                            mac_link = NULL;
                            mac_link = do_hash_link(msr, (char *)content_src, FULL_LINK);
                            if(mac_link != NULL) {
                                xmlSetProp(cur, (const xmlChar *) "src", (const xmlChar *) mac_link);
                                frcount++;
                                bytes += strlen(mac_link);
                                msr->of_stream_changed = 1;
                            }
                            mac_link = NULL;
                            if(src != NULL)
                                xmlFree(src);
                            continue;
                        }
                    }
                }

                if(src != NULL) {
                    xmlFree(src);
                    src = NULL;
                }
            }
        }

        if(xpathObj != NULL)
            xmlXPathFreeObject(xpathObj);
    }

    if(xpathCtx != NULL)
        xmlXPathFreeContext(xpathCtx);

    if (msr->txcfg->debuglog_level >= 4)    {
        msr_log(msr, 4, "hash_response_body_links: Processed [%d] iframe src, [%d] hashed.",isize, icount);
        msr_log(msr, 4, "hash_response_body_links: Processed [%d] frame src, [%d] hashed.",frsize, frcount);
        msr_log(msr, 4, "hash_response_body_links: Processed [%d] form actions, [%d] hashed.",fsize, fcount);
        msr_log(msr, 4, "hash_response_body_links: Processed [%d] links, [%d] hashed.",lsize, lcount);
    }

    if(msr->of_stream_changed == 0) {
        if(msr->crypto_html_tree != NULL)   {
            xmlFreeDoc(msr->crypto_html_tree);
            msr->crypto_html_tree = NULL;
        }
        return 0;
    }

    elts = (icount+frcount+fcount+lcount);

    if((elts >= INT32_MAX) || (elts < 0))
        return 0;

    return bytes;

obj_error:
    if(xpathCtx != NULL)
    xmlXPathFreeContext(xpathCtx);
ctx_error:
    return -1;
}

/**
 * \brief Inject the new response body
 *
 * \param msr ModSecurity transaction resource
 * \param elts Number of hashed elements
 *
 * \retval 1 On success
 * \retval 0 The page is sent unchanged on purpose (already logged)
 * \retval -1 On fail
 */
int inject_hashed_response_body(modsec_rec *msr, int elts) {
    assert(msr != NULL);
    xmlOutputBufferPtr output_buf = NULL;
    xmlCharEncodingHandlerPtr  handler = NULL;
    const char *encoding = NULL;
    char *content_value = NULL;
    int ret = -1;

    if(msr == NULL) return -1;

    if(msr->r == NULL) goto cleanup;

    if (msr->crypto_html_tree == NULL) {
        if (msr->txcfg->debuglog_level >= 4)
            msr_log(msr, 4, "inject_hashed_response_body: Cannot parse NULL html tree");
        return -1;
    }

    /* Write the page back in the encoding it was parsed in
     * (init_response_body_html_parser()), so that it means the same to
     * a browser. */
    encoding = msr->crypto_html_encoding;
    if (encoding == NULL) goto cleanup;
    handler = xmlFindCharEncodingHandler(encoding);

    if (msr->txcfg->debuglog_level >= 4)
        msr_log(msr, 4, "inject_hashed_response_body: Detected encoding type [%s].", encoding);

    if(handler == NULL) goto cleanup;

    /* The Content-Type header is left as it is: the page is written back in
     * the charset that header (or the page) selects for a browser. */

    output_buf = xmlAllocOutputBuffer(handler);
    if (output_buf == NULL) {
        if (msr->txcfg->debuglog_level >= 4)
            msr_log(msr, 4, "inject_hashed_response_body: Unable to allocate memory buffer.");
        goto cleanup;
    }

    htmlDocContentDumpFormatOutput(output_buf, msr->crypto_html_tree, NULL, 0);

    /* With an encoder, libxml2 converts the output from "buffer" into "conv"
     * in chunks and keeps the last, unconverted part in "buffer". Flush to
     * convert the rest, then take the whole document from "conv" (from
     * "buffer" when there is no encoder). A failed flush leaves only part of
     * the document: send the original response instead. */
    if (xmlOutputBufferFlush(output_buf) < 0 || output_buf->error != 0) {
        msr_log(msr, 4, "inject_hashed_response_body: Unable to serialise the html tree.");
        goto cleanup;
    }

#ifdef  LIBXML2_NEW_BUFFER

    /* xmlOutputBufferGetSize()/GetContent() cannot be used to read "conv":
     * libxml2 2.9 returns "buffer" there (empty after the flush), newer
     * versions return "conv". */
    if (output_buf->encoder == NULL) {

        if(output_buf->buffer == NULL || xmlOutputBufferGetSize(output_buf) == 0)  {
            msr->of_stream_changed = 0;
            msr_log(msr, 4, "inject_hashed_response_body: NEW_BUFFER Output buffer is null.");
            goto cleanup;
        }

        if(msr->stream_output_data != NULL) {
            free(msr->stream_output_data);
            msr->stream_output_data =  NULL;
        }

        msr->stream_output_length = xmlOutputBufferGetSize(output_buf);
        msr->stream_output_data = (char *)malloc(msr->stream_output_length+1);

        if (msr->stream_output_data == NULL) {
            msr_log(msr, 4, "inject_hashed_response_body: NEW BUFFER Stream Output is null.");
            goto cleanup;
        }

        memcpy(msr->stream_output_data, xmlOutputBufferGetContent(output_buf), msr->stream_output_length);
        msr->stream_output_data[msr->stream_output_length] = '\0';

        if (msr->txcfg->debuglog_level >= 4)
            msr_log(msr, 4, "inject_hashed_response_body: Copying XML tree from CONTENT to stream buffer [%zu] bytes.", xmlOutputBufferGetSize(output_buf));

    } else {

        if(output_buf->conv == NULL || xmlBufUse(output_buf->conv) == 0)  {
            msr->of_stream_changed = 0;
            msr_log(msr, 4, "inject_hashed_response_body: Conv is null.");
            goto cleanup;
        }

        if(msr->stream_output_data != NULL) {
            free(msr->stream_output_data);
            msr->stream_output_data =  NULL;
        }

        msr->stream_output_length = xmlBufUse(output_buf->conv);
        msr->stream_output_data = (char *)malloc(msr->stream_output_length+1);

        if (msr->stream_output_data == NULL) {
            msr_log(msr, 4, "inject_hashed_response_body: Stream Output data is NULL.");
            goto cleanup;
        }

        memcpy(msr->stream_output_data, xmlBufContent(output_buf->conv), msr->stream_output_length);
        msr->stream_output_data[msr->stream_output_length] = '\0';

        if (msr->txcfg->debuglog_level >= 4)
            msr_log(msr, 4, "inject_hashed_response_body: Copying XML tree from CONV to stream buffer [%zu] bytes.", msr->stream_output_length);

    }

#else

    if (output_buf->conv == NULL || (output_buf->conv && output_buf->conv->use == 0)) {

        if(output_buf->buffer == NULL || output_buf->buffer->use == 0)  {
            msr_log(msr, 4, "inject_hashed_response_body: Output buffer is null.");
            msr->of_stream_changed = 0;
            goto cleanup;
        }

        if(msr->stream_output_data != NULL) {
            free(msr->stream_output_data);
            msr->stream_output_data =  NULL;
        }

        msr->stream_output_length = output_buf->buffer->use;
        msr->stream_output_data = (char *)malloc(msr->stream_output_length+1);

        if (msr->stream_output_data == NULL) {
            msr_log(msr, 4, "inject_hashed_response_body: Stream Output is null.");
            goto cleanup;
        }

        memcpy(msr->stream_output_data, (char *)xmlBufferContent(output_buf->buffer), msr->stream_output_length);
        //memcpy(msr->stream_output_data, output_buf->buffer->content, msr->stream_output_length);
        msr->stream_output_data[msr->stream_output_length] = '\0';

        if (msr->txcfg->debuglog_level >= 4)
            msr_log(msr, 4, "inject_hashed_response_body: Copying XML tree from CONTENT to stream buffer [%d] bytes.", msr->stream_output_length);

    } else {

        if(output_buf->conv == NULL || output_buf->conv->use == 0)  {
            msr->of_stream_changed = 0;
            msr_log(msr, 4, "inject_hashed_response_body: Stream Output is null.");
            goto cleanup;
        }

        if(msr->stream_output_data != NULL) {
            free(msr->stream_output_data);
            msr->stream_output_data =  NULL;
        }

        msr->stream_output_length = output_buf->conv->use;
        msr->stream_output_data = (char *)malloc(msr->stream_output_length+1);

        if (msr->stream_output_data == NULL) {
            msr_log(msr, 4, "inject_hashed_response_body: Stream Output Data is null.");
            goto cleanup;
        }

        memcpy(msr->stream_output_data, (char *)xmlBufferContent(output_buf->conv), msr->stream_output_length);
        //memcpy(msr->stream_output_data, output_buf->conv->content, msr->stream_output_length);
        msr->stream_output_data[msr->stream_output_length] = '\0';

        if (msr->txcfg->debuglog_level >= 4)
            msr_log(msr, 4, "inject_hashed_response_body: Copying XML tree from CONV to stream buffer [%d] bytes.", msr->stream_output_length);

    }

#endif

    /* The UTF-8 byte order mark of the page (left out of the tree by
     * init_response_body_html_parser()) is written back in front: it is what
     * makes a browser read the page as UTF-8. */
    if (msr->stream_output_data != NULL && strcmp(encoding, "UTF-8") == 0 && html_utf8_bom(msr)) {
        char *with_bom = (char *)malloc(msr->stream_output_length + 3 + 1);

        if (with_bom == NULL) {
            /* flatten_response_body() would copy the original body into
             * this buffer, which can be shorter: drop it, as for the
             * other allocation failures here. */
            msr_log(msr, 1, "inject_hashed_response_body: Memory allocation for the page with "
                    "its byte order mark failed. Asked for: %" APR_SIZE_T_FMT,
                    msr->stream_output_length + 3 + 1);
            free(msr->stream_output_data);
            msr->stream_output_data = NULL;
            msr->stream_output_length = 0;
            goto cleanup;
        }
        memcpy(with_bom, "\xEF\xBB\xBF", 3);
        memcpy(with_bom + 3, msr->stream_output_data, msr->stream_output_length + 1);
        free(msr->stream_output_data);
        msr->stream_output_data = with_bom;
        msr->stream_output_length += 3;
    }

    /* ESC can come from a character reference (&#27;). It switches an
     * ISO-2022 decoder in the browser (ESC ( J makes 0x5C a yen sign), so a
     * page with ESC in it is not sent rewritten. flatten_response_body()
     * copies the original body into stream_output_data: give it back its
     * original size. */
    /* A charset declared in the page must still be where a browser looks
     * for it: the rewrite (a DOCTYPE added, for example) can move it out of
     * the first 1024 bytes. */
    if (msr->stream_output_data != NULL && msr->stream_output_length > 0
            && (memchr(msr->stream_output_data, 0x1B, msr->stream_output_length) != NULL
            || (msr->crypto_html_declared != NULL
                && !html_prescan_agrees(msr->mp, msr->stream_output_data, msr->stream_output_length,
                        msr->crypto_html_declared)))) {
        msr_log(msr, 3, "inject_hashed_response_body: The rewritten page contains ESC, or "
                    "a browser would not find its charset, the response is not rewritten.");
        free(msr->stream_output_data);
        msr->stream_output_length = 0;
        msr->stream_output_data = (char *)malloc(msr->resbody_length + 1);
        /* a decision, not an error: the caller logs nothing more */
        ret = 0;
        goto cleanup;
    }

    /* The rewritten page replaces the response only with
     * SecContentInjection On (inject_content_to_of_brigade()); otherwise the
     * original body goes out, and its Content-Length must stay. */
    if (msr->txcfg->content_injection_enabled) {
        content_value = (char*)apr_psprintf(msr->mp, "%"APR_SIZE_T_FMT, msr->stream_output_length);
        apr_table_unset(msr->r->headers_out,"Content-Length");

        if (msr->txcfg->debuglog_level >= 4)
            msr_log(msr, 4, "inject_hashed_response_body: Setting new content value %s", content_value);
        apr_table_set(msr->r->headers_out, "Content-Length", content_value);
    }

    if (msr->txcfg->debuglog_level >= 4)
        msr_log(msr, 4, "inject_hashed_response_body: Stream buffer [%"APR_SIZE_T_FMT"]. Done",msr->stream_output_length);

    ret = 1;

cleanup:
    /* Every exit but the NULL msr and NULL tree checks comes here: the
     * output buffer and the tree are freed once, on success and on every
     * error. */
    if (output_buf != NULL) xmlOutputBufferClose(output_buf);
    /* On an error, or when the page is sent unchanged on purpose (ret 0),
     * the hashed body was not injected: the original one is sent, so it
     * must not be treated as changed. */
    if (ret != 1) msr->of_stream_changed = 0;
    if (msr->crypto_html_tree != NULL) {
        xmlFreeDoc(msr->crypto_html_tree);
        msr->crypto_html_tree = NULL;
    }

    return ret;
}

/**
 * \brief Parse and MAC html elements
 *
 * \param msr ModSecurity transaction resource
 * \param link The html attr value to be checked
 * \param type The hash method type
 *
 * \retval mac_link MACed link
 * \retval NULL on fail
 */
char *do_hash_link(modsec_rec *msr, char *link, int type)  {
    assert(msr != NULL);
    assert(link != NULL);
    char  *mac_link = NULL;
    char *path_chunk = NULL;
    char *hash_value = NULL;
    char *qm = NULL;

    if(strlen(link) > 7 && strncmp("http:",(char*)link,5)==0){
        path_chunk = strchr(link+7,'/');
        if(path_chunk != NULL)  {
            if (msr->txcfg->debuglog_level >= 4)    {
                msr_log(msr, 4, "Signing data [%s]", log_escape_nq(msr->mp, path_chunk+1));
                }

            if(msr->txcfg->crypto_key_add == HASH_KEYONLY)
#ifdef __NetBSD__
                hash_value =  mschmac(msr, msr->txcfg->crypto_key, msr->txcfg->crypto_key_len, (unsigned char *) path_chunk+1, strlen((char*)path_chunk)-1);
#else
                hash_value =  hmac(msr, msr->txcfg->crypto_key, msr->txcfg->crypto_key_len, (unsigned char *) path_chunk+1, strlen((char*)path_chunk)-1);
#endif
            if(msr->txcfg->crypto_key_add == HASH_SESSIONID)  {
                if(msr->sessionid == NULL || strlen(msr->sessionid) == 0)   {
#if AP_SERVER_MAJORVERSION_NUMBER > 1 && AP_SERVER_MINORVERSION_NUMBER > 2
                    const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->r->connection->client_ip);
#else
                    const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->r->connection->remote_ip);
#endif
                    if (msr->txcfg->debuglog_level >= 4)
                        msr_log(msr, 4, "Session id is empty. Using REMOTE_IP");
                    msr->txcfg->crypto_key_len = strlen(new_pwd);
#ifdef __NetBSD__
                    hash_value = mschmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) path_chunk+1, strlen((char*)path_chunk)-1);
#else
                    hash_value = hmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) path_chunk+1, strlen((char*)path_chunk)-1);
#endif
                } else {
                    const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->sessionid);
                    if (msr->txcfg->debuglog_level >= 4)
                        msr_log(msr, 4, "Using session id [%s]", msr->sessionid);
                    msr->txcfg->crypto_key_len = strlen(new_pwd);
#ifdef __NetBSD__
                    hash_value = mschmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) path_chunk+1, strlen((char*)path_chunk)-1);
#else
                    hash_value = hmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) path_chunk+1, strlen((char*)path_chunk)-1);
#endif
                }
            }

            if(msr->txcfg->crypto_key_add == HASH_REMOTEIP)   {
#if AP_SERVER_MAJORVERSION_NUMBER > 1 && AP_SERVER_MINORVERSION_NUMBER > 2
                const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->r->connection->client_ip);
#else
                const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->r->connection->remote_ip);
#endif
                msr->txcfg->crypto_key_len = strlen(new_pwd);
#ifdef __NetBSD__
                hash_value = mschmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) path_chunk+1, strlen((char*)path_chunk)-1);
#else
                hash_value = hmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) path_chunk+1, strlen((char*)path_chunk)-1);
#endif
            }
        } else  {
            return NULL;
        }
    } else
        if(strlen(link) > 8 && strncmp("https",(char*)link,5)==0){
            path_chunk = strchr(link+8,'/');
            if(path_chunk != NULL)  {
                if (msr->txcfg->debuglog_level >= 4)    {
                    msr_log(msr, 4, "Signing data [%s]", log_escape_nq(msr->mp, path_chunk+1));
                }

                if(msr->txcfg->crypto_key_add == HASH_KEYONLY)
#ifdef __NetBSD__
                    hash_value =  mschmac(msr, msr->txcfg->crypto_key, msr->txcfg->crypto_key_len, (unsigned char *) path_chunk+1, strlen((char*)path_chunk)-1);
#else
                    hash_value =  hmac(msr, msr->txcfg->crypto_key, msr->txcfg->crypto_key_len, (unsigned char *) path_chunk+1, strlen((char*)path_chunk)-1);
#endif
                if(msr->txcfg->crypto_key_add == HASH_SESSIONID)  {
                    if(msr->sessionid == NULL || strlen(msr->sessionid) == 0)   {
#if AP_SERVER_MAJORVERSION_NUMBER > 1 && AP_SERVER_MINORVERSION_NUMBER > 2
                        const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->r->connection->client_ip);
#else
                        const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->r->connection->remote_ip);
#endif
                        if (msr->txcfg->debuglog_level >= 4)
                            msr_log(msr, 4, "Session id is empty. Using REMOTE_IP");
                        msr->txcfg->crypto_key_len = strlen(new_pwd);
#ifdef __NetBSD__
                        hash_value = mschmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) path_chunk+1, strlen((char*)path_chunk)-1);
#else
                        hash_value = hmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) path_chunk+1, strlen((char*)path_chunk)-1);
#endif
                    } else {
                        const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->sessionid);
                        if (msr->txcfg->debuglog_level >= 4)
                            msr_log(msr, 4, "Using session id [%s]", msr->sessionid);
                        msr->txcfg->crypto_key_len = strlen(new_pwd);
#ifdef __NetBSD__
                        hash_value = mschmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) path_chunk+1, strlen((char*)path_chunk)-1);
#else
                        hash_value = hmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) path_chunk+1, strlen((char*)path_chunk)-1);
#endif
                    }
                }

                if(msr->txcfg->crypto_key_add == HASH_REMOTEIP)   {
#if AP_SERVER_MAJORVERSION_NUMBER > 1 && AP_SERVER_MINORVERSION_NUMBER > 2
                    const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->r->connection->client_ip);
#else
                    const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->r->connection->remote_ip);
#endif
                    msr->txcfg->crypto_key_len = strlen(new_pwd);
#ifdef __NetBSD__
                    hash_value = mschmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) path_chunk+1, strlen((char*)path_chunk)-1);
#else
                    hash_value = hmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) path_chunk+1, strlen((char*)path_chunk)-1);
#endif
                }
            } else  {
                return NULL;
            }
        }
        else if(*link=='/'){
            if (msr->txcfg->debuglog_level >= 4)    {
                msr_log(msr, 4, "Signing data [%s]", log_escape_nq(msr->mp, link+1));
                }

            if(msr->txcfg->crypto_key_add == HASH_KEYONLY)
#ifdef __NetBSD__
                hash_value = mschmac(msr, msr->txcfg->crypto_key, msr->txcfg->crypto_key_len, (unsigned char *) link+1, strlen((char*)link)-1);
#else
                hash_value = hmac(msr, msr->txcfg->crypto_key, msr->txcfg->crypto_key_len, (unsigned char *) link+1, strlen((char*)link)-1);
#endif
            if(msr->txcfg->crypto_key_add == HASH_SESSIONID)  {
                if(msr->sessionid == NULL || strlen(msr->sessionid) == 0)   {
#if AP_SERVER_MAJORVERSION_NUMBER > 1 && AP_SERVER_MINORVERSION_NUMBER > 2
                    const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->r->connection->client_ip);
#else
                    const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->r->connection->remote_ip);
#endif
                    if (msr->txcfg->debuglog_level >= 4)
                        msr_log(msr, 4, "Session id is empty. Using REMOTE_IP");
                    msr->txcfg->crypto_key_len = strlen(new_pwd);
#ifdef __NetBSD__
                    hash_value = mschmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) link+1, strlen((char*)link)-1);
#else
                    hash_value = hmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) link+1, strlen((char*)link)-1);
#endif
                } else  {
                    const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->sessionid);
                    if (msr->txcfg->debuglog_level >= 4)
                        msr_log(msr, 4, "Using session id [%s]", msr->sessionid);
                    msr->txcfg->crypto_key_len = strlen(new_pwd);
#ifdef __NetBSD__
                    hash_value = mschmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) link+1, strlen((char*)link)-1);
#else
                    hash_value = hmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) link+1, strlen((char*)link)-1);
#endif
                }
            }

            if(msr->txcfg->crypto_key_add == HASH_REMOTEIP)   {
#if AP_SERVER_MAJORVERSION_NUMBER > 1 && AP_SERVER_MINORVERSION_NUMBER > 2
                const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->r->connection->client_ip);
#else
                const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->r->connection->remote_ip);
#endif
                msr->txcfg->crypto_key_len = strlen(new_pwd);
#ifdef __NetBSD__
                hash_value = mschmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) link+1, strlen((char*)link)-1);
#else
                hash_value = hmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) link+1, strlen((char*)link)-1);
#endif
            }

        }
        else {
            char *relative_link = NULL;
            char *filename = NULL;
            char *relative_path = NULL;
            char *relative_uri = NULL;

            filename = file_basename(msr->mp, msr->r->parsed_uri.path);

            if(filename == NULL || (strlen(msr->r->parsed_uri.path) - strlen(filename) < 0))
                return NULL;

            relative_path = apr_pstrndup(msr->mp, msr->r->parsed_uri.path, strlen(msr->r->parsed_uri.path) - strlen(filename));

            /* A relative link is signed as the request path's directory
             * part followed by the link, without the leading '/'. On a
             * request path that does not start with '/' there is no such
             * '/' to drop, so a relative link cannot be signed there.
             */
            if (relative_path[0] != '/')
                return NULL;

            relative_uri = apr_pstrcat(msr->mp, relative_path, link, NULL);

            relative_link = relative_uri+1;

            if (msr->txcfg->debuglog_level >= 4)    {
                msr_log(msr, 4, "Signing data [%s] size %" APR_SIZE_T_FMT, log_escape_nq(msr->mp, relative_link), strlen(relative_link));
                }

            if(msr->txcfg->crypto_key_add == HASH_KEYONLY)
#ifdef __NetBSD__
                hash_value = mschmac(msr, msr->txcfg->crypto_key, msr->txcfg->crypto_key_len, (unsigned char *) relative_link, strlen((char*)relative_link));
#else
                hash_value = hmac(msr, msr->txcfg->crypto_key, msr->txcfg->crypto_key_len, (unsigned char *) relative_link, strlen((char*)relative_link));
#endif

            if(msr->txcfg->crypto_key_add == HASH_SESSIONID)  {
                if(msr->sessionid == NULL || strlen(msr->sessionid) == 0)   {
#if AP_SERVER_MAJORVERSION_NUMBER > 1 && AP_SERVER_MINORVERSION_NUMBER > 2
                    const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->r->connection->client_ip);
#else
                    const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->r->connection->remote_ip);
#endif
                    if (msr->txcfg->debuglog_level >= 4)
                        msr_log(msr, 4, "Session id is empty. Using REMOTE_IP");
                    msr->txcfg->crypto_key_len = strlen(new_pwd);
#ifdef __NetBSD__
                    hash_value = mschmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) relative_link, strlen((char*)relative_link));
#else
                    hash_value = hmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) relative_link, strlen((char*)relative_link));
#endif
                } else {
                    const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->sessionid);
                    if (msr->txcfg->debuglog_level >= 4)
                        msr_log(msr, 4, "Using session id [%s]", msr->sessionid);
                    msr->txcfg->crypto_key_len = strlen(new_pwd);
#ifdef __NetBSD__
                    hash_value = mschmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) relative_link, strlen((char*)relative_link));
#else
                    hash_value = hmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) relative_link, strlen((char*)relative_link));
#endif
                }
            }

            if(msr->txcfg->crypto_key_add == HASH_REMOTEIP)   {
#if AP_SERVER_MAJORVERSION_NUMBER > 1 && AP_SERVER_MINORVERSION_NUMBER > 2
                const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->r->connection->client_ip);
#else
                const char *new_pwd = apr_psprintf(msr->mp,"%s%s", msr->txcfg->crypto_key, msr->r->connection->remote_ip);
#endif
                msr->txcfg->crypto_key_len = strlen(new_pwd);
#ifdef __NetBSD__
                hash_value = mschmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) relative_link, strlen((char*)relative_link));
#else
                hash_value = hmac(msr, new_pwd, msr->txcfg->crypto_key_len, (unsigned char *) relative_link, strlen((char*)relative_link));
#endif
            }

        link = relative_uri;

        }

    if(hash_value == NULL) return NULL;

    if(type == HASH_ONLY)
        return hash_value;

    qm = strchr((char*)link,'?');
    if(qm == NULL){
        mac_link= (char*)apr_psprintf(msr->mp, "%s?%s=%s", link, msr->txcfg->crypto_param_name, (char *)hash_value);
    }
    else{
        mac_link= (char*)apr_psprintf(msr->mp, "%s&%s=%s", link, msr->txcfg->crypto_param_name, (char*)hash_value);
    }

    return mac_link;
}

/**
 * \brief Modify Location in case of status 302 and 301
 *
 * \param msr ModSecurity transaction resource
 *
 * \retval 1 On Success
 * \retval 0 on fail
 */
int modify_response_header(modsec_rec *msr) {
    char *mac_link = NULL;
    const char *location = NULL;
    int rc = 0;

    if(msr == NULL) return 0;

    if (msr->txcfg->debuglog_level >= 9)
        msr_log(msr, 4, "HTTP status (%d)", msr->response_status);

    if(msr->response_status != HTTP_MOVED_TEMPORARILY &&
            msr->response_status != HTTP_MOVED_PERMANENTLY)    {
        if (msr->txcfg->debuglog_level >= 9)
            msr_log(msr, 4, "Skipping status other than 302 an 301");
        return 0;
    }

    location = apr_table_get(msr->r->headers_out, "Location");

    if(location == NULL || strlen(location) == 0)
        return 0;

    if (msr->txcfg->debuglog_level >= 9)
        msr_log(msr, 4, "Processing reponse header location [%s]", location);

    if(msr->txcfg->crypto_hash_location_rx == 1) {
        rc = do_hash_method(msr, (char *)location, HASH_URL_LOCATION_HASH_RX);

        if(rc > 0)  {
            mac_link = NULL;
            mac_link = do_hash_link(msr, (char *)location, FULL_LINK);
        }   else    {
            return 0;
        }

    } else if(msr->txcfg->crypto_hash_location_pm == 1) {
        rc = do_hash_method(msr, (char *)location, HASH_URL_LOCATION_HASH_PM);

        if(rc > 0)  {
            mac_link = NULL;
            mac_link = do_hash_link(msr, (char *)location, FULL_LINK);
        }   else    {
            return 0;
        }

    }

    if(mac_link == NULL)
        return 0;

    if (msr->txcfg->debuglog_level >= 9)
        msr_log(msr, 4, "Setting new reponse header location [%s]", mac_link);

    if(rc > 0)  {
        apr_table_unset(msr->r->headers_out,"Location");
        apr_table_set(msr->r->headers_out, "Location",(char*)apr_psprintf(msr->mp,"%s", mac_link));
    }

    return 1;
}
