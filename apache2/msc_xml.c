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

    // pathlen contains the concatenated strings of tags with '.'
    // eg xml.root.level1.leaf
    xml_parser_state->pathlen += (taglen + 1);
    char *newpath = apr_pstrcat(msr->mp, xml_parser_state->currpath, ".", (char *)localname, NULL);
    xml_parser_state->currpath = newpath;
    xml_parser_state->currpathbufflen += taglen + 1; // +1 for the '.' character here too

    int *new_stack_item = (int *)apr_array_push(xml_parser_state->has_child_stack);
    *new_stack_item = 0;
    xml_parser_state->depth++;
    // set the current value to null
    // this is necessary because if there is any text between the tags (new line, etc)
    // it will be added to the current value
    xml_parser_state->currval = NULL;
    xml_parser_state->currvalbufflen = 0;

    // if there is an item before the current one we set that has a child
    if (xml_parser_state->depth > 1) {
        int *parent_stack_item = &((int *)xml_parser_state->has_child_stack->elts)[xml_parser_state->has_child_stack->nelts - 2];
        *parent_stack_item = 1;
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

    // if the node is a leaf we add it as argument
    // get the top item from the stack which tells this info
    int * top_stack_item = apr_array_pop(xml_parser_state->has_child_stack);
    if (*top_stack_item == 0) {

        if (apr_table_elts(msr->arguments)->nelts >= msr->txcfg->arguments_limit) {
            if (msr->txcfg->debuglog_level >= 4) {
                msr_log(msr, 4, "Skipping request argument, over limit (XML): name \"%s\", value \"%s\"",
                        log_escape_ex(msr->mp, xml_parser_state->currpath, xml_parser_state->currpathbufflen),
                        log_escape_ex(msr->mp,
                                      (xml_parser_state->currval == NULL ? apr_pstrndup(msr->mp, "", 0) : xml_parser_state->currval),
                                      xml_parser_state->currvalbufflen
                                     )
                        );
            }
            msr->msc_reqbody_error = 1;
            msr->xml->xml_error = apr_psprintf(msr->mp, "More than %ld ARGS (GET + XML)", msr->txcfg->arguments_limit);
            if (msr->xml->parsing_ctx_arg != NULL) {
                xmlStopParser((xmlParserCtxtPtr)msr->xml->parsing_ctx_arg);
            }
        }
        else {

            msc_arg * arg = (msc_arg *) apr_pcalloc(msr->mp, sizeof(msc_arg));

            arg->name = xml_parser_state->currpath;
            arg->name_len = xml_parser_state->currpathbufflen;
            arg->value = (xml_parser_state->currval == NULL) ? apr_pstrndup(msr->mp, "", 0) : xml_parser_state->currval;
            arg->value_len = xml_parser_state->currvalbufflen;
            arg->value_origin_len = arg->value_len;
            arg->origin = "XML";

            if (msr->txcfg->debuglog_level >= 9) {
                msr_log(msr, 9, "Adding XML argument '%s' with value '%s'",
                    arg->name, arg->value);
            }

            apr_table_addn(msr->arguments,
                log_escape_nq_ex(msr->mp, arg->name, arg->name_len), (void *) arg);
        } // end else
    } // end top_stack_item == 0

    // decrease the length of current path length - +1 because of the '\0'
    xml_parser_state->pathlen -= (taglen + 1);

    // -1 is needed because we don't need the last '.'
    char * newpath = apr_pstrndup(msr->mp, xml_parser_state->currpath, xml_parser_state->pathlen - 1);
    xml_parser_state->currpath = newpath;
    xml_parser_state->currpathbufflen = xml_parser_state->pathlen - 1;

    xml_parser_state->depth--;
    xml_parser_state->currval = NULL;
    xml_parser_state->currvalbufflen = 0;
}

static void msc_xml_on_characters(void *ctx, const xmlChar *ch, int len) {

    modsec_rec * msr = (modsec_rec *)ctx;
    msc_xml_parser_state * xml_parser_state = msr->xml->xml_parser_state;

    // libxml2 SAX parser will call this function multiple times
    // during the parsing of a single node, if the value has multibyte
    // characters, so we need to concatenate the values
    xml_parser_state->currval = apr_pstrcat(msr->mp,
                                            ((xml_parser_state->currval != NULL) ? xml_parser_state->currval : ""),
                                            apr_pstrndup(msr->mp, (const char *)ch, len),
                                            NULL);
    xml_parser_state->currvalbufflen += len;
    // check if the memory allocation was successful
    if (xml_parser_state->currval == NULL) {
        msr->xml->xml_error = apr_psprintf(msr->mp, "Failed to allocate memory for XML value.");
	if (msr->xml->parsing_ctx_arg != NULL) {
            xmlStopParser((xmlParserCtxtPtr)msr->xml->parsing_ctx_arg);
	}
    }

}


static xmlParserInputBufferPtr
xml_unload_external_entity(const char *URI, xmlCharEncoding enc)    {
    return NULL;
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

        // set the parser state struct
        msr->xml->xml_parser_state                  = apr_pcalloc(msr->mp, sizeof(msc_xml_parser_state));
        msr->xml->xml_parser_state->depth           = 0;
        msr->xml->xml_parser_state->pathlen         = 4; // "xml\0"
        msr->xml->xml_parser_state->currpath        = apr_pstrdup(msr->mp, "xml");
        msr->xml->xml_parser_state->currpathbufflen = 3; // "xml"
        msr->xml->xml_parser_state->currval         = NULL;
        msr->xml->xml_parser_state->currvalbufflen  = 0;
        // initialize the stack with item of 10
        // this will store the information about nodes
        // 10 is just an initial value, it can be automatically incremented
        msr->xml->xml_parser_state->has_child_stack = apr_array_make(msr->mp, 10, sizeof(int));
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
        }
    } else {

        /* Not a first invocation. */
        msr_log(msr, 4, "XML: Continue parsing.");
        if (msr->xml->parsing_ctx != NULL &&
            msr->txcfg->parse_xml_into_args != MSC_XML_ARGS_ONLYARGS) {
            xmlParseChunk(msr->xml->parsing_ctx, buf, size, 0);
            if (msr->xml->parsing_ctx->wellFormed != 1) {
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
 * xmlFreeParserCtxt() does not free it. libxml2 before 2.13 never frees it
 * itself in a push parse; later versions do, but not after a
 * well-formedness error or xmlStopParser().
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
            int encoding_ok;

            /* This is how we signal the end of parsing to libxml. */
            xmlParseChunk(msr->xml->parsing_ctx, NULL, 0, 1);

            /* Preserve the results for our reference. */
            msr->xml->well_formed = msr->xml->parsing_ctx->wellFormed;
            msr->xml->doc = msr->xml->parsing_ctx->myDoc;
            encoding_ok = xml_encoding_is_allowed(msr, msr->xml->parsing_ctx);

            /* Clean up everything else. */
            xmlFreeParserCtxt(msr->xml->parsing_ctx);
            msr->xml->parsing_ctx = NULL;
            msr_log(msr, 4, "XML: Parsing complete (well_formed %u).", msr->xml->well_formed);

            /* Checked first: a body in a refused encoding is refused also
             * when libxml2 could not decode it (no such converter). */
            if (!encoding_ok) {
                xml_refuse_body(msr, "XML: Unsupported character encoding.");
                /* The ARGS parser is not finished: a refused body adds no
                 * more arguments. */
                xml_free_args_parser(msr);
                return 1;
            }

            if (msr->xml->well_formed != 1) {
                *error_msg = apr_psprintf(msr->mp, "XML: Failed to parse document.");
                return -1;
            }
        }

        if (msr->xml->parsing_ctx_arg != NULL &&
            msr->txcfg->parse_xml_into_args != MSC_XML_ARGS_OFF) {
            int rc = xmlParseChunk(msr->xml->parsing_ctx_arg, NULL, 0, 1);
            int encoding_ok = xml_encoding_is_allowed(msr, msr->xml->parsing_ctx_arg);

            xml_free_args_parser(msr);

            if (!encoding_ok) {
                xml_refuse_body(msr, "XML: Unsupported character encoding.");
                return 1;
            }

            if (rc != 0) {
                if (msr->xml->xml_error) {
                    *error_msg = msr->xml->xml_error;
                }
                else {
                    *error_msg = apr_psprintf(msr->mp, "XML: Failed to parse document for ARGS.");
                }
                return -1;
            }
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
