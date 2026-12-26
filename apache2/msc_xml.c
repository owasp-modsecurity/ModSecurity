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

#include "msc_xml.h"

/**
 * Appends datalen bytes to the NUL terminated buffer *buf, which holds *len
 * bytes in *size allocated bytes. The buffer grows geometrically, so building
 * a path or a value costs memory and time linear in its final length, however
 * many pieces it arrives in. Returns -1, leaving the buffer as it was, if the
 * new length would overflow size_t or the memory could not be allocated.
 */
static int msc_xml_buf_append(apr_pool_t *mp, char **buf, size_t *len,
    size_t *size, const char *data, size_t datalen)
{
    size_t needed;

    if (datalen > (size_t)-1 - *len - 1) return -1;
    needed = *len + datalen + 1; // +1 for the '\0'

    if (*buf == NULL || needed > *size) {
        size_t newsize = (*size > 0) ? *size : 64;
        char *newbuf;

        while (newsize < needed) {
            if (newsize > (size_t)-1 / 2) {
                newsize = needed;
                break;
            }
            newsize *= 2;
        }
        newbuf = apr_palloc(mp, newsize);
        if (newbuf == NULL) return -1;
        if (*buf != NULL && *len > 0) memcpy(newbuf, *buf, *len);
        *buf = newbuf;
        *size = newsize;
    }

    if (datalen > 0) memcpy(*buf + *len, data, datalen);
    *len += datalen;
    (*buf)[*len] = '\0';

    return 0;
}

/**
 * Tells whether the text is empty or only the white space between two
 * tags (line ends, indentation).
 */
static int msc_xml_is_blank(const char *text, size_t len) {
    size_t i;

    if (text == NULL) return 1;
    for (i = 0; i < len; i++) {
        if (text[i] != ' ' && text[i] != '\t' && text[i] != '\n' && text[i] != '\r') return 0;
    }

    return 1;
}

/**
 * Adds one XML argument (element text or attribute value), observing the
 * budget of argument bytes and SecArgumentsLimit. Returns -1 if either was
 * reached; the parser is then stopped.
 */
static int msc_xml_add_argument(modsec_rec *msr, char *name, size_t name_len,
    char *value, size_t value_len)
{
    if (value == NULL) {
        value = apr_pstrndup(msr->mp, "", 0);
        value_len = 0;
    }

    /* Every argument name repeats the names of all its parent elements;
     * going over the budget stops parsing and is reported as a request
     * body error (see msc_args_budget_charge()).
     */
    if (!msc_args_budget_charge(&msr->xml->args_budget, name_len, value_len)) {
        msr->msc_reqbody_error = 1;
        msr->xml->xml_error = msc_args_budget_message(msr->mp, &msr->xml->args_budget);
        if (msr->txcfg->debuglog_level >= 4) {
            msr_log(msr, 4, "XML: %s", msr->xml->xml_error);
        }
        if (msr->xml->parsing_ctx_arg != NULL) {
            xmlStopParser((xmlParserCtxtPtr)msr->xml->parsing_ctx_arg);
        }
        return -1;
    }

    if (apr_table_elts(msr->arguments)->nelts >= msr->txcfg->arguments_limit) {
        if (msr->txcfg->debuglog_level >= 4) {
            msr_log(msr, 4, "Skipping request argument, over limit (XML): name \"%s\", value \"%s\"",
                    log_escape_ex(msr->mp, name, name_len),
                    log_escape_ex(msr->mp, value, value_len));
        }
        msr->msc_reqbody_error = 1;
        msr->xml->xml_error = apr_psprintf(msr->mp, "More than %ld ARGS (GET + XML)", msr->txcfg->arguments_limit);
        if (msr->xml->parsing_ctx_arg != NULL) {
            xmlStopParser((xmlParserCtxtPtr)msr->xml->parsing_ctx_arg);
        }
        return -1;
    }

    msc_arg * arg = (msc_arg *) apr_pcalloc(msr->mp, sizeof(msc_arg));

    arg->name = name;
    arg->name_len = name_len;
    arg->value = value;
    arg->value_len = value_len;
    arg->value_origin_len = arg->value_len;
    arg->origin = "XML";

    if (msr->txcfg->debuglog_level >= 9) {
        msr_log(msr, 9, "Adding XML argument '%s' with value '%s'",
            arg->name, arg->value);
    }

    apr_table_addn(msr->arguments,
        log_escape_nq_ex(msr->mp, arg->name, arg->name_len), (void *) arg);

    return 1;
}

/**
 * Copies an attribute value. Without entity substitution libxml2 hands an
 * ampersand ("&amp;" or "&#38;" in the body) to the SAX handler as the
 * five characters "&#38;"; the other predefined entities and character
 * references arrive decoded. Turn "&#38;" back into "&". A reference to
 * any other entity is not resolved by this parser and not decoded here: it
 * is left to the ARGS parser's getEntity handler, which reports it as a
 * request body error.
 */
static char *msc_xml_attribute_value(apr_pool_t *mp, const char *value,
    size_t len, size_t *outlen)
{
    char *out = apr_palloc(mp, len + 1);
    size_t i = 0, j = 0;

    while (i < len) {
        if (value[i] == '&' && len - i >= 5 && memcmp(value + i, "&#38;", 5) == 0) {
            out[j++] = '&';
            i += 5;
        }
        else {
            out[j++] = value[i++];
        }
    }
    out[j] = '\0';
    *outlen = j;

    return out;
}

/**
 * Copies a namespace URI (NULL for xmlns=""). libxml2 before 2.13 hands an
 * ampersand in it over as "&#38;" like in an attribute value; later
 * versions always decode namespace URIs.
 */
static char *msc_xml_namespace_value(apr_pool_t *mp, const char *uri,
    size_t *outlen)
{
    if (uri == NULL) {
        *outlen = 0;
        return apr_pstrdup(mp, "");
    }
    if (atoi(xmlParserVersion) < 21300) {
        return msc_xml_attribute_value(mp, uri, strlen(uri), outlen);
    }
    *outlen = strlen(uri);
    return apr_pstrmemdup(mp, uri, *outlen);
}

static void msc_xml_on_start_elementns(
    void *ctx,
    const xmlChar *localname,
    const xmlChar *prefix,
    const xmlChar *URI,
    int nb_namespaces,
    const xmlChar **namespaces,
    int nb_attributes,
    int nb_defaulted,
    const xmlChar **attributes
) {

    // get the length of XML tag (localname)
    size_t taglen = strlen((const char *)localname);
    modsec_rec * msr = (modsec_rec *)ctx;
    msc_xml_parser_state * xml_parser_state = msr->xml->xml_parser_state;

    // append ".localname" to the path in place (currpathbufflen grows by
    // taglen + 1), instead of copying the whole path for every element;
    // eg xml.root.level1.leaf
    size_t oldpathlen = xml_parser_state->currpathbufflen;
    if (msc_xml_buf_append(msr->mp, &xml_parser_state->currpath,
            &xml_parser_state->currpathbufflen, &xml_parser_state->currpathbuffsize, ".", 1) != 0
        || msc_xml_buf_append(msr->mp, &xml_parser_state->currpath,
            &xml_parser_state->currpathbufflen, &xml_parser_state->currpathbuffsize,
            (const char *)localname, taglen) != 0) {
        // leave the path as it was, also if only the "." was appended
        xml_parser_state->currpathbufflen = oldpathlen;
        xml_parser_state->currpath[oldpathlen] = '\0';
        msr->xml->xml_error = apr_psprintf(msr->mp, "Failed to append XML path (too long or out of memory).");
        if (msr->xml->parsing_ctx_arg != NULL) {
            xmlStopParser((xmlParserCtxtPtr)msr->xml->parsing_ctx_arg);
        }
        return;
    }

    // the text of every open element is kept in the currval buffer, one
    // after the other; the parent's text stays there while this child is
    // open, and the child's text starts where the parent's ends
    msc_xml_text *new_text_item = (msc_xml_text *)apr_array_push(xml_parser_state->text_stack);
    new_text_item->start = xml_parser_state->currvalbufflen;
    new_text_item->has_child = 0;
    xml_parser_state->depth++;

    // if there is an item before the current one we set that has a child
    if (xml_parser_state->depth > 1) {
        msc_xml_text *parent_text_item = &((msc_xml_text *)xml_parser_state->text_stack->elts)[xml_parser_state->text_stack->nelts - 2];
        parent_text_item->has_child = 1;
    }

    int i;
    // every namespace declaration becomes an argument named <path>.@xmlns
    // or <path>.@xmlns:<prefix>; libxml2 passes them as (prefix, URI)
    // pairs, not as attributes, and a parser that is not namespace aware
    // reads them as ordinary attributes
    for (i = 0; i < nb_namespaces; i++) {
        const char *nsprefix = (const char *)namespaces[i * 2];
        const char *nsuri = (const char *)namespaces[i * 2 + 1];
        size_t argvaluelen = 0;
        char *argvalue = msc_xml_namespace_value(msr->mp, nsuri, &argvaluelen);
        char *argname = (nsprefix != NULL)
            ? apr_pstrcat(msr->mp, xml_parser_state->currpath, ".@xmlns:", nsprefix, NULL)
            : apr_pstrcat(msr->mp, xml_parser_state->currpath, ".@xmlns", NULL);

        if (msc_xml_add_argument(msr, argname, strlen(argname), argvalue, argvaluelen) < 0) {
            return;
        }
    }

    // every attribute becomes an argument named <path>.@<name>
    // (<path>.@<prefix>:<name> with a namespace prefix); libxml2 passes
    // them as 5-tuples (localname, prefix, URI, value, value end), and the
    // value is not NUL terminated; the last nb_defaulted ones are defaults
    // from an <!ATTLIST> declaration, which is part of the body as well
    // (an external DTD is not loaded here), and a parser that applies DTD
    // defaults sees them like written attributes
    for (i = 0; i < nb_attributes; i++) {
        const char *attrname = (const char *)attributes[i * 5];
        const char *attrprefix = (const char *)attributes[i * 5 + 1];
        const char *value = (const char *)attributes[i * 5 + 3];
        size_t valuelen = (size_t)((const char *)attributes[i * 5 + 4] - value);
        size_t argvaluelen = 0;
        char *argvalue = msc_xml_attribute_value(msr->mp, value, valuelen, &argvaluelen);
        char *argname = (attrprefix != NULL)
            ? apr_pstrcat(msr->mp, xml_parser_state->currpath, ".@", attrprefix, ":", attrname, NULL)
            : apr_pstrcat(msr->mp, xml_parser_state->currpath, ".@", attrname, NULL);

        if (msc_xml_add_argument(msr, argname, strlen(argname), argvalue, argvaluelen) < 0) {
            break;
        }
    }

}

static void msc_xml_on_end_elementns(
    void* ctx,
    const xmlChar* localname,
    const xmlChar* prefix,
    const xmlChar* URI
) {

    size_t taglen = strlen((const char *)localname);
    modsec_rec * msr = (modsec_rec *)ctx;
    msc_xml_parser_state * xml_parser_state = msr->xml->xml_parser_state;

    // if the node is a leaf we add it as argument; an element with children
    // is added too when its own text (mixed content) is more than the white
    // space between the tags
    // get the top item from the stack which tells this info
    msc_xml_text * top_text_item = apr_array_pop(xml_parser_state->text_stack);
    size_t textstart = top_text_item->start;
    const char *text = (xml_parser_state->currval != NULL) ? xml_parser_state->currval + textstart : NULL;
    size_t textlen = xml_parser_state->currvalbufflen - textstart;

    if (top_text_item->has_child == 0 || !msc_xml_is_blank(text, textlen)) {
        // the path and value buffers are reused for the next elements,
        // so the argument gets its own copies
        msc_xml_add_argument(msr,
            apr_pstrmemdup(msr->mp, xml_parser_state->currpath, xml_parser_state->currpathbufflen),
            xml_parser_state->currpathbufflen,
            (text == NULL) ? NULL : apr_pstrmemdup(msr->mp, text, textlen),
            textlen);
    }

    // cut ".localname" off the path in place (the start handler appended
    // taglen + 1 bytes)
    if (xml_parser_state->currpathbufflen >= taglen + 1) {
        xml_parser_state->currpathbufflen -= taglen + 1;
    }
    xml_parser_state->currpath[xml_parser_state->currpathbufflen] = '\0';

    xml_parser_state->depth--;
    // drop this element's text; the parent continues after its own text
    xml_parser_state->currvalbufflen = textstart;
    if (xml_parser_state->currval != NULL) {
        xml_parser_state->currval[textstart] = '\0';
    }
}

static void msc_xml_on_characters(void *ctx, const xmlChar *ch, int len) {

    modsec_rec * msr = (modsec_rec *)ctx;
    msc_xml_parser_state * xml_parser_state = msr->xml->xml_parser_state;

    // libxml2 SAX parser will call this function multiple times
    // during the parsing of a single node (for example once per entity or
    // character reference and per line end), so we need to concatenate the
    // values; they are appended in place instead of copying the text
    // collected so far on every call
    if (len < 0) {
        msr->xml->xml_error = apr_psprintf(msr->mp, "Invalid length of XML value.");
        if (msr->xml->parsing_ctx_arg != NULL) {
            xmlStopParser((xmlParserCtxtPtr)msr->xml->parsing_ctx_arg);
        }
        return;
    }
    if (msc_xml_buf_append(msr->mp, &xml_parser_state->currval,
            &xml_parser_state->currvalbufflen, &xml_parser_state->currvalbuffsize,
            (const char *)ch, (size_t)len) != 0) {
        msr->xml->xml_error = apr_psprintf(msr->mp, "Failed to append XML value (too long or out of memory).");
	if (msr->xml->parsing_ctx_arg != NULL) {
            xmlStopParser((xmlParserCtxtPtr)msr->xml->parsing_ctx_arg);
	}
    }

}

/**
 * The ARGS parser does not resolve entities: libxml2 asks this handler for
 * every reference to an entity other than the five predefined ones, in
 * element text and in attribute values. When the DOCTYPE has an external
 * identifier, or the internal subset has a parameter entity reference
 * (hasPErefs), libxml2 only warns about an entity it cannot find and goes
 * on without its text, so the text would silently be missing from the
 * argument while the application may expand it. Such a reference is
 * reported as a request body error when the parse completes. References in
 * attribute values are reported as well: with the attribute fix of the same
 * release attribute values become ARGS too (<path>.@<name>), and would lose
 * the text the same way. The
 * parser is not stopped, so the rest of the document still reaches ARGS for
 * rules that do not deny on REQBODY_ERROR. Inside the DTD (inSubset)
 * libxml2 also calls this handler for each entity declaration; those are
 * not references in the document and are left alone here.
 */
static xmlEntityPtr msc_xml_on_get_entity(void *ctx, const xmlChar *name) {

    modsec_rec * msr = (modsec_rec *)ctx;
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)msr->xml->parsing_ctx_arg;

    if (ctxt != NULL && ctxt->inSubset != 0) {
        return NULL;
    }

    // keep the first one for the error message
    if (msr->xml->unresolved_entity == NULL) {
        msr->xml->unresolved_entity = log_escape(msr->mp, (const char *)name);
    }

    return NULL;
}


static xmlParserInputBufferPtr
xml_unload_external_entity(const char *URI, xmlCharEncoding enc)    {
    return NULL;
}

/**
 * A request body with an internal DTD subset is refused: its entity and
 * attribute-list declarations would make the tree (and the ARGS view) differ
 * from what the application's parser reads, and expanding them costs memory
 * and CPU. Every internal subset is refused, an empty one too; a DOCTYPE with
 * only an external identifier is accepted (the external subset is never
 * loaded). The parser is stopped at the DOCTYPE, so nothing after it is
 * parsed.
 */
static void xml_reject_internal_subset(modsec_rec *msr, xmlParserCtxtPtr ctxt) {
    msr->xml->dtd_rejected = 1;
    if (msr->xml->xml_error == NULL) {
        msr->xml->xml_error = apr_psprintf(msr->mp,
            "XML: DTD internal subset is not allowed.");
    }
    if (ctxt != NULL) {
        xmlStopParser(ctxt);
    }
}

/**
 * libxml2 calls internalSubset right after the DOCTYPE name and external
 * identifier; the next byte is '[' when an internal subset follows.
 */
static int xml_doctype_has_internal_subset(xmlParserCtxtPtr ctxt) {
    return (ctxt != NULL && ctxt->input != NULL && ctxt->input->cur != NULL
        && *ctxt->input->cur == '[');
}

/* Tree parser: userData is the parser context, _private is msr. */
static void xml_tree_on_internal_subset(void *ctx, const xmlChar *name,
    const xmlChar *ExternalID, const xmlChar *SystemID)
{
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    modsec_rec *msr;

    assert(ctxt != NULL);
    msr = (modsec_rec *)ctxt->_private;
    assert(msr != NULL);

    if (xml_doctype_has_internal_subset(ctxt)) {
        xml_reject_internal_subset(msr, ctxt);
        return;
    }
    xmlSAX2InternalSubset(ctx, name, ExternalID, SystemID);
}

/* Defence in depth: the parser stops at the DOCTYPE, so no declaration
 * reaches these handlers; if one ever did, it is refused as well. */
static void xml_tree_on_entity_decl(void *ctx, const xmlChar *name, int type,
    const xmlChar *publicId, const xmlChar *systemId, xmlChar *content)
{
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    assert(ctxt != NULL);
    assert(ctxt->_private != NULL);
    xml_reject_internal_subset((modsec_rec *)ctxt->_private, ctxt);
}

static void xml_tree_on_attribute_decl(void *ctx, const xmlChar *elem,
    const xmlChar *fullname, int type, int def, const xmlChar *defaultValue,
    xmlEnumerationPtr tree)
{
    xmlParserCtxtPtr ctxt = (xmlParserCtxtPtr)ctx;
    assert(ctxt != NULL);
    assert(ctxt->_private != NULL);
    if (tree != NULL) {
        xmlFreeEnumeration(tree);
    }
    xml_reject_internal_subset((modsec_rec *)ctxt->_private, ctxt);
}

/* ARGS (SAX) parser: userData is msr. */
static void msc_xml_on_internal_subset(void *ctx, const xmlChar *name,
    const xmlChar *ExternalID, const xmlChar *SystemID)
{
    modsec_rec *msr = (modsec_rec *)ctx;

    assert(msr != NULL);
    if (xml_doctype_has_internal_subset(msr->xml->parsing_ctx_arg)) {
        xml_reject_internal_subset(msr, msr->xml->parsing_ctx_arg);
    }
}

static void msc_xml_on_entity_decl(void *ctx, const xmlChar *name, int type,
    const xmlChar *publicId, const xmlChar *systemId, xmlChar *content)
{
    modsec_rec *msr = (modsec_rec *)ctx;
    assert(msr != NULL);
    xml_reject_internal_subset(msr, msr->xml->parsing_ctx_arg);
}

static void msc_xml_on_attribute_decl(void *ctx, const xmlChar *elem,
    const xmlChar *fullname, int type, int def, const xmlChar *defaultValue,
    xmlEnumerationPtr tree)
{
    modsec_rec *msr = (modsec_rec *)ctx;
    assert(msr != NULL);
    if (tree != NULL) {
        xmlFreeEnumeration(tree);
    }
    xml_reject_internal_subset(msr, msr->xml->parsing_ctx_arg);
}

/**
 * Logs (debug level 4) why libxml2 stopped: its error code and message, so
 * that a body it could not decode can be told apart from a syntax error.
 */
static void xml_log_parse_error(modsec_rec *msr, xmlParserCtxtPtr ctxt, int rc) {
    const xmlError *err;
    char *msg;
    size_t len;

    if (msr->txcfg->debuglog_level < 4) {
        return;
    }
    err = xmlCtxtGetLastError(ctxt);
    if (err == NULL || err->message == NULL) {
        msr_log(msr, 4, "XML: libxml2 error %d.", rc);
        return;
    }
    msg = apr_pstrdup(msr->mp, err->message);
    len = strlen(msg);
    while (len > 0 && (msg[len - 1] == '\n' || msg[len - 1] == '\r')) {
        msg[--len] = '\0';
    }
    msr_log(msr, 4, "XML: libxml2 error %d: %s", err->code, log_escape(msr->mp, msg));
}

/**
 * libxml2 implements XML 1.0 only: a document declared as another 1.x
 * version is parsed by the 1.0 rules with only a warning. XML 1.1 reads
 * U+0085 and U+2028 as line ends (white space), XML 1.0 does not, so an
 * XML 1.1 application would read the body differently from the rules.
 * Only version 1.0 (or no XML declaration) is accepted.
 */
static int xml_version_is_supported(xmlParserCtxtPtr ctxt) {
    return (ctxt->version == NULL
        || xmlStrEqual(ctxt->version, (const xmlChar *)"1.0"));
}

/**
 * Character encodings accepted for an XML request body, by family. libxml2
 * decodes the body in the encoding its first bytes show or its XML
 * declaration names; one that does not read the ASCII bytes as ASCII
 * (7-bit national variants such as KOI-7 or ISO646-DE, EBCDIC code pages,
 * UTF-7, multi-byte sets whose bytes after the first can be ASCII, such as
 * Shift_JIS, Big5, GBK, GB18030 or ISO-2022) turns markup-free ASCII text
 * into other letters, so the rules would read something else than an
 * application that decodes the body as UTF-8 or by its Content-Type. Names
 * are compared upper case and without punctuation ("utf-8", "UTF8" and
 * "Utf_8" are the same).
 */
#define XML_ENC_REFUSED 0
#define XML_ENC_ASCII   1   /* reads every ASCII byte as that character */
#define XML_ENC_UTF16   2
#define XML_ENC_UCS4    3

static const char *const xml_ascii_encodings[] = {
    "UTF8",
    "USASCII", "ASCII",
    "ISOLATIN1", "LATIN1", "LATIN2", "LATIN3", "LATIN4", "LATIN5",
    "LATIN6", "LATIN7", "LATIN8", "LATIN9", "LATIN10",
    "ISO88591", "ISO88592", "ISO88593", "ISO88594", "ISO88595",
    "ISO88596", "ISO88597", "ISO88598", "ISO88599", "ISO885910",
    "ISO885911", "ISO885913", "ISO885914", "ISO885915", "ISO885916",
    "WINDOWS1250", "WINDOWS1251", "WINDOWS1252", "WINDOWS1253",
    "WINDOWS1254", "WINDOWS1255", "WINDOWS1256", "WINDOWS1257",
    "WINDOWS1258", "WINDOWS874",
    "CP1250", "CP1251", "CP1252", "CP1253", "CP1254", "CP1255",
    "CP1256", "CP1257", "CP1258", "CP874",
    "KOI8R", "KOI8U",
    "TIS620",
    /* multi-byte, but every byte of a multi-byte character is >= 0x80 */
    "EUCJP", "EUCKR", "EUCCN", "GB2312",
    NULL
};

static const char *const xml_utf16_encodings[] = {
    "UTF16", "UTF16LE", "UTF16BE", "UCS2", "UCS2LE", "UCS2BE",
    "ISO10646UCS2",
    NULL
};

static const char *const xml_ucs4_encodings[] = {
    "UCS4", "UCS4LE", "UCS4BE", "ISO10646UCS4", "UTF32", "UTF32LE",
    "UTF32BE",
    NULL
};

static int xml_name_in(const char *name, const char *const *list) {
    size_t i;

    for (i = 0; list[i] != NULL; i++) {
        if (strcmp(name, list[i]) == 0) {
            return 1;
        }
    }
    return 0;
}

/**
 * The family of an encoding name, XML_ENC_REFUSED if it is not accepted.
 */
static int xml_encoding_family(const char *encoding) {
    char name[32];
    size_t i, j = 0;

    for (i = 0; encoding[i] != '\0'; i++) {
        char c = encoding[i];
        if (c >= 'a' && c <= 'z') {
            c = (char)(c - 'a' + 'A');
        }
        if ((c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')) {
            if (j >= sizeof(name) - 1) {
                return XML_ENC_REFUSED;
            }
            name[j++] = c;
        }
    }
    name[j] = '\0';

    if (xml_name_in(name, xml_ascii_encodings)) {
        return XML_ENC_ASCII;
    }
    if (xml_name_in(name, xml_utf16_encodings)) {
        return XML_ENC_UTF16;
    }
    if (xml_name_in(name, xml_ucs4_encodings)) {
        return XML_ENC_UCS4;
    }
    return XML_ENC_REFUSED;
}

/**
 * The family the first bytes of the body show, as libxml2 detects it: a
 * UTF-16 or UCS-4 byte order mark or "<?" in UTF-16 / UCS-4; "<?xm" in
 * EBCDIC is refused; anything else is read as ASCII-compatible.
 */
static int xml_body_family(modsec_rec *msr) {
    switch (xmlDetectCharEncoding(msr->xml->head, (int)msr->xml->head_len)) {
        case XML_CHAR_ENCODING_UTF16LE:
        case XML_CHAR_ENCODING_UTF16BE:
            return XML_ENC_UTF16;
        case XML_CHAR_ENCODING_UCS4LE:
        case XML_CHAR_ENCODING_UCS4BE:
        case XML_CHAR_ENCODING_UCS4_2143:
        case XML_CHAR_ENCODING_UCS4_3412:
            return XML_ENC_UCS4;
        case XML_CHAR_ENCODING_EBCDIC:
            return XML_ENC_REFUSED;
        default:
            return XML_ENC_ASCII;
    }
}

/**
 * Tells whether the body is in an accepted encoding. This is decided from
 * the body, not from names alone: the first bytes of the body must show an
 * accepted family, and both the encoding the XML declaration names (if
 * any) and the decoder libxml2 actually used (none means UTF-8) must be of
 * that same family. So EBCDIC is refused whatever the declaration says,
 * and so is a UTF-16 or UCS-4 declaration inside a prolog that starts in
 * ASCII.
 */
static int xml_encoding_is_allowed(modsec_rec *msr, xmlParserCtxtPtr ctxt) {
    int family = xml_body_family(msr);
    const char *decoder = "UTF-8";

    if (family == XML_ENC_REFUSED) {
        return 0;
    }
    if (ctxt->encoding != NULL
        && xml_encoding_family((const char *)ctxt->encoding) != family) {
        return 0;
    }
    /* After libxml2 stopped the parse (a fatal error, or xmlStopParser()),
     * libxml2 before 2.14 has freed the input buffer and its decoder: the
     * first bytes and the declared name are all there is to check then. */
    if (ctxt->input == NULL || ctxt->input->buf == NULL) {
        return 1;
    }
    if (ctxt->input->buf->encoder != NULL
        && ctxt->input->buf->encoder->name != NULL) {
        decoder = ctxt->input->buf->encoder->name;
    }
    return (xml_encoding_family(decoder) == family);
}

/**
 * Refuses a body the parser read but the rules must not rely on. This is a
 * request body error for the rules of phase 2 (REQBODY_ERROR, rule 200002),
 * not a failure of the request: returning -1 from xml_complete() would end
 * the request with 500 before phase 2, also with SecRuleEngine
 * DetectionOnly. The tree is dropped, so XML is empty, and well_formed is
 * cleared, so @validateDTD and @validateSchema match. ARGS the SAX parser
 * added before the refusal stay (SecParseXmlIntoArgs OnlyArgs, or input
 * chunks parsed before the last one): REQBODY_ERROR is the signal.
 */
static void xml_refuse_body(modsec_rec *msr, const char *reason) {
    msr->xml->well_formed = 0;
    if (msr->xml->doc != NULL) {
        xmlFreeDoc(msr->xml->doc);
        msr->xml->doc = NULL;
    }
    msr->msc_reqbody_error = 1;
    msr->msc_reqbody_error_msg = apr_psprintf(msr->mp,
        "XML parsing error: %s", reason);
    msr_log(msr, 2, "%s", msr->msc_reqbody_error_msg);
}


/**
 * Initialise XML parser.
 */
int xml_init(modsec_rec *msr, char **error_msg) {
    assert(msr != NULL);
    assert(error_msg != NULL);
    xmlParserInputBufferCreateFilenameFunc entity;

    *error_msg = NULL;

    msr->xml = apr_pcalloc(msr->mp, sizeof(xml_data));
    if (msr->xml == NULL) return -1;
    msc_args_budget_init(&msr->xml->args_budget, msr->request_content_length,
        msr->txcfg->reqbody_limit, msr->txcfg->reqbody_no_files_limit,
        msr->txcfg->reqbody_args_bytes_factor,
        msr->txcfg->reqbody_args_bytes_floor);

    if(msr->txcfg->xml_external_entity == 0)    {
        entity = xmlParserInputBufferCreateFilenameDefault(xml_unload_external_entity);
    }

    if (msr->txcfg->parse_xml_into_args != MSC_XML_ARGS_OFF) {

        msr->xml->sax_handler = (xmlSAXHandler *)apr_pcalloc(msr->mp, sizeof(xmlSAXHandler));
        memset(msr->xml->sax_handler, 0, sizeof(xmlSAXHandler));
        if (msr->xml->sax_handler == NULL) {
            *error_msg = apr_psprintf(msr->mp, "XML: Failed to create SAX handler.");
            return -1;
        }

        msr->xml->sax_handler->initialized = XML_SAX2_MAGIC;
        msr->xml->sax_handler->startElementNs = msc_xml_on_start_elementns;
        msr->xml->sax_handler->endElementNs = msc_xml_on_end_elementns;
        msr->xml->sax_handler->characters = msc_xml_on_characters;
        msr->xml->sax_handler->getEntity = msc_xml_on_get_entity;
        msr->xml->sax_handler->internalSubset = msc_xml_on_internal_subset;
        msr->xml->sax_handler->entityDecl = msc_xml_on_entity_decl;
        msr->xml->sax_handler->attributeDecl = msc_xml_on_attribute_decl;

        // set the parser state struct
        msr->xml->xml_parser_state                  = apr_pcalloc(msr->mp, sizeof(msc_xml_parser_state));
        msr->xml->xml_parser_state->depth           = 0;
        msr->xml->xml_parser_state->currpath        = apr_pstrdup(msr->mp, "xml");
        msr->xml->xml_parser_state->currpathbufflen = 3; // "xml"
        msr->xml->xml_parser_state->currpathbuffsize = 4; // "xml\0"
        msr->xml->xml_parser_state->currval         = NULL;
        msr->xml->xml_parser_state->currvalbufflen  = 0;
        msr->xml->xml_parser_state->currvalbuffsize = 0;
        // initialize the stack with item of 10
        // this will store the information about nodes
        // 10 is just an initial value, it can be automatically incremented
        msr->xml->xml_parser_state->text_stack      = apr_array_make(msr->mp, 10, sizeof(msc_xml_text));
	msr->xml->parsing_ctx_arg                   = NULL;
    }

    return 1;
}

#if 0
static void xml_receive_sax_error(void *data, const char *msg, ...) {
    modsec_rec *msr = (modsec_rec *)data;
    char message[256];

    if (msr == NULL) return;

    apr_snprintf(message, sizeof(message), "%s (line %d offset %d)",
        log_escape_nq(msr->mp, msr->xml->parsing_ctx->lastError.message),
        msr->xml->parsing_ctx->lastError.line,
        msr->xml->parsing_ctx->lastError.int2);

    msr_log(msr, 5, "XML: Parsing error: %s", message);
}
#endif

/**
 * Feed one chunk of data to the XML parser.
 */
int xml_process_chunk(modsec_rec *msr, const char *buf, unsigned int size, char **error_msg) {
    assert(msr != NULL);
    assert(error_msg != NULL);
    *error_msg = NULL;

    /* Keep the first bytes of the body: they show the encoding family the
     * document is in (see xml_encoding_is_allowed()). */
    if (size > 0 && msr->xml->head_len < sizeof(msr->xml->head)) {
        unsigned int n = (unsigned int)sizeof(msr->xml->head) - msr->xml->head_len;
        if (n > size) {
            n = size;
        }
        memcpy(msr->xml->head + msr->xml->head_len, buf, n);
        msr->xml->head_len += n;
    }

    msc_args_budget_add_body(&msr->xml->args_budget, size);

    /* We want to initialise our parsing context here, to
     * enable us to pass it the first chunk of data so that
     * it can attempt to auto-detect the encoding.
     */
    if (msr->xml->parsing_ctx == NULL && msr->xml->parsing_ctx_arg == NULL) {

        /* First invocation. */

        msr_log(msr, 4, "XML: Initialising parser.");

        /* NOTE When Sax interface is used libxml will not
         *      create the document object, but we need it.

        msr->xml->sax_handler = (xmlSAXHandler *)apr_pcalloc(msr->mp, sizeof(xmlSAXHandler));
        if (msr->xml->sax_handler == NULL) return -1;
        msr->xml->sax_handler->error = xml_receive_sax_error;
        msr->xml->sax_handler->warning = xml_receive_sax_error;
        msr->xml->parsing_ctx = xmlCreatePushParserCtxt(msr->xml->sax_handler, msr,
            buf, size, "body.xml");

        */

        if (msr->txcfg->parse_xml_into_args != MSC_XML_ARGS_ONLYARGS) {
            msr->xml->parsing_ctx = xmlCreatePushParserCtxt(NULL, NULL, buf, size, "body.xml");
            if (msr->xml->parsing_ctx == NULL) {
                *error_msg = apr_psprintf(msr->mp, "XML: Failed to create parsing context.");
                return -1;
            }
            /* The context owns its copy of the default SAX2 handler. */
            msr->xml->parsing_ctx->_private = msr;
            msr->xml->parsing_ctx->sax->internalSubset = xml_tree_on_internal_subset;
            msr->xml->parsing_ctx->sax->entityDecl = xml_tree_on_entity_decl;
            msr->xml->parsing_ctx->sax->attributeDecl = xml_tree_on_attribute_decl;
            /* Never load the external subset, validate or substitute
             * entities, whatever the process-wide libxml2 defaults are (the
             * options not given are turned off), and never fetch anything
             * over the network. */
            msr->xml->parsing_ctx->sax->externalSubset = NULL;
            xmlCtxtUseOptions(msr->xml->parsing_ctx, XML_PARSE_NONET);
        }
        if (msr->txcfg->parse_xml_into_args != MSC_XML_ARGS_OFF) {
            msr->xml->parsing_ctx_arg = xmlCreatePushParserCtxt(
                msr->xml->sax_handler,
                msr,
                buf,
                size,
                NULL);
            if (msr->xml->parsing_ctx_arg == NULL) {
                *error_msg = apr_psprintf(msr->mp, "XML: Failed to create parsing context for ARGS.");
                return -1;
            }
            xmlCtxtUseOptions(msr->xml->parsing_ctx_arg, XML_PARSE_NONET);
            /* The attribute values handed to the SAX handlers depend on
             * entity substitution (see msc_xml_attribute_value()). The
             * context takes it from the process-wide default, which
             * another module in the same process may have turned on
             * (xmlSubstituteEntitiesDefault()); this parser never
             * substitutes entities. */
#if LIBXML_VERSION >= 21400
            xmlCtxtSetOptions(msr->xml->parsing_ctx_arg,
                xmlCtxtGetOptions(msr->xml->parsing_ctx_arg) & ~XML_PARSE_NOENT);
#else
            msr->xml->parsing_ctx_arg->replaceEntities = 0;
            msr->xml->parsing_ctx_arg->options &= ~XML_PARSE_NOENT;
#endif
        }
    } else {

        /* Not a first invocation. */
        msr_log(msr, 4, "XML: Continue parsing.");
        if (msr->xml->parsing_ctx != NULL &&
            msr->txcfg->parse_xml_into_args != MSC_XML_ARGS_ONLYARGS) {
            /* libxml2 can stop on an input it cannot decode without
             * clearing wellFormed, so its return value is checked too. */
            int rc = xmlParseChunk(msr->xml->parsing_ctx, buf, size, 0);
            if (msr->xml->dtd_rejected) {
                *error_msg = msr->xml->xml_error;
                return -1;
            }
            if (rc != 0 || msr->xml->parsing_ctx->wellFormed != 1) {
                xml_log_parse_error(msr, msr->xml->parsing_ctx, rc);
                *error_msg = apr_psprintf(msr->mp, "XML: Failed to parse document.");
                return -1;
            }
        }

        if (msr->xml->parsing_ctx_arg != NULL &&
            msr->txcfg->parse_xml_into_args != MSC_XML_ARGS_OFF) {
            if (xmlParseChunk(msr->xml->parsing_ctx_arg, buf, size, 0) != 0) {
                if (msr->xml->xml_error) {
                    *error_msg = msr->xml->xml_error;
                }
                else {
                    *error_msg = apr_psprintf(msr->mp, "XML: Failed to parse document for ARGS.");
                }
                return -1;
            }
        }
        if (msr->xml->xml_error) {
            *error_msg = msr->xml->xml_error;
            return -1;
        }
    }

    return 1;
}

/**
 * Frees the ARGS (SAX) parser context and the document libxml2 may have
 * attached to it. Even in SAX mode libxml2 creates ctxt->myDoc to keep the
 * internal general entity declarations of the DTD in, and
 * xmlFreeParserCtxt() does not free it. A body with an internal subset is
 * now refused before any declaration is parsed, so this is defensive
 * cleanup: libxml2 before 2.13 never frees it itself in a push parse; later
 * versions do, but not after a well-formedness error or xmlStopParser().
 */
static void xml_free_args_parser(modsec_rec *msr) {
    if (msr->xml->parsing_ctx_arg == NULL) {
        return;
    }
    if (msr->xml->parsing_ctx_arg->myDoc != NULL) {
        xmlFreeDoc(msr->xml->parsing_ctx_arg->myDoc);
        msr->xml->parsing_ctx_arg->myDoc = NULL;
    }
    xmlFreeParserCtxt(msr->xml->parsing_ctx_arg);
    msr->xml->parsing_ctx_arg = NULL;
}

/**
 * Finalise XML parsing.
 */
int xml_complete(modsec_rec *msr, char **error_msg) {
    assert(msr != NULL);
    assert(error_msg != NULL);
    *error_msg = NULL;

    /* Only if we have a context, meaning we've done some work. */
    if (msr->xml->parsing_ctx != NULL || msr->xml->parsing_ctx_arg != NULL) {
        if (msr->xml->parsing_ctx != NULL &&
            msr->txcfg->parse_xml_into_args != MSC_XML_ARGS_ONLYARGS) {
            int version_ok;
            int encoding_ok;

            /* This is how we signal the end of parsing to libxml. */
            int rc = xmlParseChunk(msr->xml->parsing_ctx, NULL, 0, 1);

            /* Preserve the results for our reference. */
            msr->xml->well_formed = msr->xml->parsing_ctx->wellFormed;
            msr->xml->doc = msr->xml->parsing_ctx->myDoc;
            /* libxml2 can stop on an input it cannot decode without
             * clearing wellFormed, with no document or with only the part
             * read before the error: that is not a successful parse either. */
            if (rc != 0 || msr->xml->doc == NULL) {
                msr->xml->well_formed = 0;
            }
            if (msr->xml->well_formed != 1) {
                xml_log_parse_error(msr, msr->xml->parsing_ctx, rc);
            }
            version_ok = xml_version_is_supported(msr->xml->parsing_ctx);
            encoding_ok = xml_encoding_is_allowed(msr, msr->xml->parsing_ctx);

            /* Clean up everything else. */
            xmlFreeParserCtxt(msr->xml->parsing_ctx);
            msr->xml->parsing_ctx = NULL;
            if (msr->xml->dtd_rejected) {
                /* The parser stopped at the DOCTYPE: drop the partial tree. */
                msr->xml->well_formed = 0;
                if (msr->xml->doc != NULL) {
                    xmlFreeDoc(msr->xml->doc);
                    msr->xml->doc = NULL;
                }
            }
            msr_log(msr, 4, "XML: Parsing complete (well_formed %u).", msr->xml->well_formed);

            /* Checked first: a body in a refused encoding is refused also
             * when libxml2 could not decode it (no such converter). */
            if (!msr->xml->dtd_rejected && !encoding_ok) {
                xml_refuse_body(msr, "XML: Unsupported character encoding.");
                /* The ARGS parser is not finished: a refused body adds no
                 * more arguments. */
                xml_free_args_parser(msr);
                return 1;
            }

            if (!msr->xml->dtd_rejected && msr->xml->well_formed != 1) {
                *error_msg = apr_psprintf(msr->mp, "XML: Failed to parse document.");
                return -1;
            }

            if (!msr->xml->dtd_rejected && !version_ok) {
                xml_refuse_body(msr, "XML: Unsupported XML version (only 1.0 is accepted).");
                /* The ARGS parser is not finished: a refused body adds no
                 * more arguments. */
                xml_free_args_parser(msr);
                return 1;
            }
        }

        if (msr->xml->parsing_ctx_arg != NULL &&
            msr->txcfg->parse_xml_into_args != MSC_XML_ARGS_OFF) {
            int rc = xmlParseChunk(msr->xml->parsing_ctx_arg, NULL, 0, 1);
            int version_ok = xml_version_is_supported(msr->xml->parsing_ctx_arg);
            int encoding_ok = xml_encoding_is_allowed(msr, msr->xml->parsing_ctx_arg);

            xml_free_args_parser(msr);

            if (!msr->xml->dtd_rejected && !encoding_ok) {
                xml_refuse_body(msr, "XML: Unsupported character encoding.");
                return 1;
            }

            /* checked apart from rc: whatever xmlStopParser() makes libxml2
             * return, the arguments are incomplete. Reported as a request
             * body error for the rules to act on, as when it is found
             * while a chunk is parsed, not as a failure of the body.
             */
            if (msr->xml->args_budget.exceeded) {
                msr->msc_reqbody_error = 1;
                msr->msc_reqbody_error_msg = apr_psprintf(msr->mp, "XML parsing error: %s",
                    msr->xml->xml_error);
                msr_log(msr, 2, "%s", msr->msc_reqbody_error_msg);
                return 1;
            }
            if (!msr->xml->dtd_rejected && (rc != 0 || msr->xml->xml_error != NULL)) {
                if (msr->xml->xml_error) {
                    *error_msg = msr->xml->xml_error;
                }
                else {
                    *error_msg = apr_psprintf(msr->mp, "XML: Failed to parse document for ARGS.");
                }
                return -1;
            }

            if (!msr->xml->dtd_rejected && !version_ok) {
                xml_refuse_body(msr, "XML: Unsupported XML version (only 1.0 is accepted).");
                return 1;
            }
        }

        /* A refused internal subset is a request body error for the rules
         * of phase 2 (REQBODY_ERROR, rule 200002), not a failure of the
         * request: returning -1 here would end the request with 500 before
         * phase 2, also with SecRuleEngine DetectionOnly. This is also what
         * happens when the DOCTYPE arrives after the first input chunk. */
        if (msr->xml->dtd_rejected) {
            msr->msc_reqbody_error = 1;
            msr->msc_reqbody_error_msg = apr_psprintf(msr->mp,
                "XML parsing error: %s", msr->xml->xml_error);
            msr_log(msr, 2, "%s", msr->msc_reqbody_error_msg);
        }
        /* An unresolved entity reference is a request body error for the
         * rules of phase 2 (REQBODY_ERROR, rule 200002), not a failure of
         * the request: returning -1 here would end the request with 500
         * before phase 2, also with SecRuleEngine DetectionOnly, for a
         * document libxml2 itself accepts. */
        else if (msr->xml->unresolved_entity != NULL) {
            msr->msc_reqbody_error = 1;
            msr->msc_reqbody_error_msg = apr_psprintf(msr->mp,
                "XML parsing error: XML: Unresolved entity reference '%s' in document for ARGS.",
                msr->xml->unresolved_entity);
            msr_log(msr, 2, "%s", msr->msc_reqbody_error_msg);
        }
    }

    return 1;
}

/**
 * Frees the resources used for XML parsing.
 */
apr_status_t xml_cleanup(modsec_rec *msr) {
    assert(msr != NULL);
    assert(msr->xml != NULL);
    if (msr->xml->parsing_ctx != NULL) {
        if (msr->xml->parsing_ctx->myDoc) {
            xmlFreeDoc(msr->xml->parsing_ctx->myDoc);
            if (msr->xml->parsing_ctx->myDoc == msr->xml->doc) {
                msr->xml->doc = NULL;
            }
        }
        xmlFreeParserCtxt(msr->xml->parsing_ctx);
        msr->xml->parsing_ctx = NULL;
    }
    xml_free_args_parser(msr);
    if (msr->xml->doc != NULL) {
        xmlFreeDoc(msr->xml->doc);
        msr->xml->doc = NULL;
    }

    return 1;
}
