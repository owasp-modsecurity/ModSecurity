/*
 * ModSecurity, http://www.modsecurity.org/
 * Copyright (c) 2015 - 2021 Trustwave Holdings, Inc. (http://www.trustwave.com/)
 *
 * You may not use this file except in compliance with
 * the License.  You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * If any of the files related to licensing are missing or if you have any
 * other questions related to licensing please contact Trustwave Holdings, Inc.
 * directly using the email address security@modsecurity.org.
 *
 */

#include "src/request_body_processor/xml.h"

#include <list>
#include <iostream>
#include <string>
#include <cstring>


namespace modsecurity {
namespace RequestBodyProcessor {

#ifdef WITH_LIBXML2

/*
* NodeData for parsing XML into args
*/
NodeData::NodeData() {
    has_child = false;
}

NodeData::~NodeData() {};

/*
* XMLNodes for parsing XML into args
*/
XMLNodes::XMLNodes(Transaction *transaction) 
    : nodes{},
    node_depth(0),
    currpath(""),
    currval(""),
    currval_is_set(false),
    m_transaction(transaction),
    parsing_ctx_arg(NULL)
    {}

XMLNodes::~XMLNodes() {};

/*
* SAX handler for parsing XML into args
*/
class MSCSAXHandler {
    public:
        void onStartElement(void * ctx, const xmlChar *localname) {

            std::string name = reinterpret_cast<const char*>(localname);

            XMLNodes* xml_data = static_cast<XMLNodes*>(ctx);
            xml_data->nodes.push_back(std::make_shared<NodeData>());
            xml_data->node_depth++;
            // FIXME - later if we want to check the depth of XML tree
            /* if (max_depth > 0 && max_depth > xml_data->node_depth) {
                std::cout << "Depth of XML tree reached the given maximum value " << xml_data->node_depth << std::endl;
                exit(1);
            } */
            // if it's not the first (root) item, then append a '.'
            // note, the condition should always be true because there is always a pseudo root element: 'xml'
            if (xml_data->nodes.size() > 1) {
                xml_data->currpath.append(".");
                xml_data->nodes[xml_data->nodes.size()-2]->has_child = true;
            }
            xml_data->currpath.append(name);
            // set the current value empty
            // this is necessary because if there is any text between the tags (new line, etc)
            // it will be added to the current value
            xml_data->currval = "";
            xml_data->currval_is_set = false;
        }

        void onEndElement(void * ctx, const xmlChar *localname) {
            std::string name = reinterpret_cast<const char*>(localname);
            XMLNodes* xml_data = static_cast<XMLNodes*>(ctx);
            const std::shared_ptr<NodeData>& nd = xml_data->nodes[xml_data->nodes.size()-1];
            if (nd->has_child == false) {
                // check the return value
                // if false, then stop parsing
                // this means the number of arguments reached the limit
                if (xml_data->m_transaction->addArgument("XML", xml_data->currpath, xml_data->currval, 0) == false
		        && xml_data->parsing_ctx_arg != NULL) {
                    xmlStopParser(xml_data->parsing_ctx_arg);
                }
            }
            if (xml_data->currpath.length() > 0) {
                // set an offset to store whether this is the first item, in order to know whether to remove the '.'
                int offset = (xml_data->nodes.size() > 1) ? 1 : 0;
                xml_data->currpath.erase(xml_data->currpath.length() - (name.length()+offset));
            }
            xml_data->nodes.pop_back();
            xml_data->node_depth--;
            xml_data->currval = "";
            xml_data->currval_is_set = false;
        }

        void onCharacters(void *ctx, const xmlChar *ch, int len) {
            XMLNodes* xml_data = static_cast<XMLNodes*>(ctx);
            std::string content(reinterpret_cast<const char *>(ch), len);

            // libxml2 SAX parser will call this function multiple times
            // during the parsing of a single node, if the value has multibyte
            // characters, so we need to concatenate the values
            if (xml_data->currval_is_set == false) {
                xml_data->currval = content;
                xml_data->currval_is_set = true;
            } else {
                xml_data->currval += content;
            }
        }
};

extern "C" {
    void MSC_startElement(void *userData,
        const xmlChar *name,
        const xmlChar *prefix,
        const xmlChar *URI,
        int nb_namespaces,
        const xmlChar **namespaces,
        int nb_attributes,
        int nb_defaulted,
        const xmlChar **attributes) {

            MSCSAXHandler* handler = static_cast<MSCSAXHandler*>(userData);
            handler->onStartElement(userData, name);
    }

    void MSC_endElement(
        void *userData,
        const xmlChar *name,
        const xmlChar* prefix,
        const xmlChar* URI) {

            MSCSAXHandler* handler = static_cast<MSCSAXHandler*>(userData);
            handler->onEndElement(userData, name);
    }

    void MSC_xmlcharacters(void *userData, const xmlChar *ch, int len) {
        MSCSAXHandler* handler = static_cast<MSCSAXHandler*>(userData);
        handler->onCharacters(userData, ch, len);
    }
}

namespace {

/*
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
enum class EncodingFamily { Refused, Ascii, Utf16, Ucs4 };

const char *const kAsciiEncodings[] = {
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
    // multi-byte, but every byte of a multi-byte character is >= 0x80
    "EUCJP", "EUCKR", "EUCCN", "GB2312",
};

const char *const kUtf16Encodings[] = {
    "UTF16", "UTF16LE", "UTF16BE", "UCS2", "UCS2LE", "UCS2BE",
    "ISO10646UCS2",
};

const char *const kUcs4Encodings[] = {
    "UCS4", "UCS4LE", "UCS4BE", "ISO10646UCS4", "UTF32", "UTF32LE",
    "UTF32BE",
};

template <size_t N>
bool nameIn(const std::string &name, const char *const (&list)[N]) {
    for (const char *entry : list) {
        if (name == entry) {
            return true;
        }
    }
    return false;
}

/* The family of an encoding name, Refused if it is not accepted. */
EncodingFamily encodingFamily(const char *encoding) {
    std::string name;
    for (const char *p = encoding; *p != '\0'; p++) {
        char c = *p;
        if (c >= 'a' && c <= 'z') {
            c = static_cast<char>(c - 'a' + 'A');
        }
        if ((c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')) {
            if (name.size() >= 31) {
                return EncodingFamily::Refused;
            }
            name.push_back(c);
        }
    }
    if (nameIn(name, kAsciiEncodings)) {
        return EncodingFamily::Ascii;
    }
    if (nameIn(name, kUtf16Encodings)) {
        return EncodingFamily::Utf16;
    }
    if (nameIn(name, kUcs4Encodings)) {
        return EncodingFamily::Ucs4;
    }
    return EncodingFamily::Refused;
}

/*
 * The family the first bytes of the body show, as libxml2 detects it: a
 * UTF-16 or UCS-4 byte order mark or "<?" in UTF-16 / UCS-4; "<?xm" in
 * EBCDIC is refused; anything else is read as ASCII-compatible.
 */
EncodingFamily bodyFamily(const xml_data &data) {
    switch (xmlDetectCharEncoding(data.head, static_cast<int>(data.head_len))) {
        case XML_CHAR_ENCODING_UTF16LE:
        case XML_CHAR_ENCODING_UTF16BE:
            return EncodingFamily::Utf16;
        case XML_CHAR_ENCODING_UCS4LE:
        case XML_CHAR_ENCODING_UCS4BE:
        case XML_CHAR_ENCODING_UCS4_2143:
        case XML_CHAR_ENCODING_UCS4_3412:
            return EncodingFamily::Ucs4;
        case XML_CHAR_ENCODING_EBCDIC:
            return EncodingFamily::Refused;
        default:
            return EncodingFamily::Ascii;
    }
}

/*
 * Tells whether the body is in an accepted encoding. This is decided from
 * the body, not from names alone: the first bytes of the body must show an
 * accepted family, and both the encoding the XML declaration names (if
 * any) and the decoder libxml2 actually used (none means UTF-8) must be of
 * that same family. So EBCDIC is refused whatever the declaration says,
 * and so is a UTF-16 or UCS-4 declaration inside a prolog that starts in
 * ASCII.
 */
bool encodingIsAllowed(const xml_data &data, xmlParserCtxtPtr ctxt) {
    EncodingFamily family = bodyFamily(data);
    const char *decoder = "UTF-8";

    if (family == EncodingFamily::Refused) {
        return false;
    }
    if (ctxt->encoding != nullptr
        && encodingFamily(reinterpret_cast<const char *>(ctxt->encoding))
            != family) {
        return false;
    }
    // after libxml2 stopped the parse (a fatal error, or xmlStopParser()),
    // libxml2 before 2.14 has freed the input buffer and its decoder: the
    // first bytes and the declared name are all there is to check then
    if (ctxt->input == nullptr || ctxt->input->buf == nullptr) {
        return true;
    }
    if (ctxt->input->buf->encoder != nullptr
        && ctxt->input->buf->encoder->name != nullptr) {
        decoder = ctxt->input->buf->encoder->name;
    }
    return encodingFamily(decoder) == family;
}

}  // namespace

XML::XML(Transaction *transaction)
    : m_transaction(transaction) {
    m_data.doc = NULL;
    m_data.parsing_ctx = NULL;
    m_data.sax_handler = NULL;
    m_data.xml_error = "";
    m_data.parsing_ctx_arg = NULL;
    m_data.xml_parser_state = NULL;
}


XML::~XML() {
    if (m_data.parsing_ctx != NULL) {
        xmlFreeParserCtxt(m_data.parsing_ctx);
        m_data.parsing_ctx = NULL;
    }
    freeArgsParserCtx();
    if (m_data.doc != NULL) {
        xmlFreeDoc(m_data.doc);
        m_data.doc = NULL;
    }
}


void XML::freeArgsParserCtx() {
    if (m_data.parsing_ctx_arg != nullptr) {
        /* Even in SAX mode libxml2 creates myDoc to keep the internal
         * general entity declarations of the DTD in, and xmlFreeParserCtxt()
         * does not free it. libxml2 before 2.13 never frees it itself in a
         * push parse; later versions do, but not after a well-formedness
         * error or xmlStopParser(). */
        if (m_data.parsing_ctx_arg->myDoc != nullptr) {
            xmlFreeDoc(m_data.parsing_ctx_arg->myDoc);
            m_data.parsing_ctx_arg->myDoc = nullptr;
        }
        xmlFreeParserCtxt(m_data.parsing_ctx_arg);
        m_data.parsing_ctx_arg = nullptr;
    }
    if (m_data.xml_parser_state) {
        m_data.xml_parser_state->parsing_ctx_arg = nullptr;
    }
}

bool XML::init() {
    //xmlParserInputBufferCreateFilenameFunc entity;
    if (m_transaction->m_rules->m_secXMLExternalEntity
        == RulesSetProperties::TrueConfigBoolean) {
        /*entity = */xmlParserInputBufferCreateFilenameDefault(
            __xmlParserInputBufferCreateFilename);
    } else {
        /*entity = */xmlParserInputBufferCreateFilenameDefault(
            this->unloadExternalEntity);
    }
    if (m_transaction->m_secXMLParseXmlIntoArgs
        == RulesSetProperties::TrueConfigXMLParseXmlIntoArgs ||
        m_transaction->m_secXMLParseXmlIntoArgs
        == RulesSetProperties::OnlyArgsConfigXMLParseXmlIntoArgs) {
        ms_dbg_a(m_transaction, 9,
                "XML: SecParseXmlIntoArgs is set to " \
                + RulesSetProperties::configXMLParseXmlIntoArgsString(static_cast<RulesSetProperties::ConfigXMLParseXmlIntoArgs>(m_transaction->m_secXMLParseXmlIntoArgs)));
        m_data.sax_handler = std::make_unique<xmlSAXHandler>();
        memset(m_data.sax_handler.get(), 0, sizeof(xmlSAXHandler));

        m_data.sax_handler->initialized = XML_SAX2_MAGIC;
        m_data.sax_handler->startElementNs = &MSC_startElement;
        m_data.sax_handler->endElementNs = &MSC_endElement;
        m_data.sax_handler->characters = &MSC_xmlcharacters;

        // set the parser state struct
        m_data.xml_parser_state                  = std::make_unique<XMLNodes>(m_transaction);
        m_data.xml_parser_state->node_depth      = 0;
        m_data.xml_parser_state->currval         = "";
        // the XML will contain at least one node, which is the pseudo root node 'xml'
        m_data.xml_parser_state->currpath        = "xml.";
    }

    return true;
}


xmlParserInputBufferPtr XML::unloadExternalEntity(const char *URI,
    xmlCharEncoding enc) {
    return NULL;
}


bool XML::processChunk(const char *buf, unsigned int size,
    std::string *error) {
    // keep the first bytes of the body: they show the encoding family the
    // document is in (see encodingIsAllowed())
    if (size > 0 && m_data.head_len < sizeof(m_data.head)) {
        unsigned int n = static_cast<unsigned int>(sizeof(m_data.head))
            - m_data.head_len;
        if (n > size) {
            n = size;
        }
        memcpy(m_data.head + m_data.head_len, buf, n);
        m_data.head_len += n;
    }

    /* We want to initialise our parsing context here, to
     * enable us to pass it the first chunk of data so that
     * it can attempt to auto-detect the encoding.
     */
    if (m_data.parsing_ctx == NULL && m_data.parsing_ctx_arg == NULL) {
        /* First invocation. */

        ms_dbg_a(m_transaction, 4, "XML: Initialising parser.");

        /* NOTE When Sax interface is used libxml will not
         *      create the document object, but we need it.

        msr->xml->sax_handler = (xmlSAXHandler *)apr_pcalloc(msr->mp,
            sizeof(xmlSAXHandler));
        if (msr->xml->sax_handler == NULL) return -1;
        msr->xml->sax_handler->error = xml_receive_sax_error;
        msr->xml->sax_handler->warning = xml_receive_sax_error;
        msr->xml->parsing_ctx = xmlCreatePushParserCtxt(msr->xml->sax_handler,
            msr, buf, size, "body.xml");

        */

        if (m_transaction->m_secXMLParseXmlIntoArgs
            != RulesSetProperties::OnlyArgsConfigXMLParseXmlIntoArgs) {
            m_data.parsing_ctx = xmlCreatePushParserCtxt(NULL, NULL,
                buf, size, "body.xml");

            if (m_data.parsing_ctx == NULL) {
                ms_dbg_a(m_transaction, 4,
                    "XML: Failed to create parsing context.");
                error->assign("XML: Failed to create parsing context.");
                return false;
            }
            // disable parser errors being printed to stderr
            m_data.parsing_ctx->options |= XML_PARSE_NOWARNING | XML_PARSE_NOERROR;
        }

        if (m_transaction->m_secXMLParseXmlIntoArgs
            == RulesSetProperties::OnlyArgsConfigXMLParseXmlIntoArgs ||
            m_transaction->m_secXMLParseXmlIntoArgs
            == RulesSetProperties::TrueConfigXMLParseXmlIntoArgs) {
            m_data.parsing_ctx_arg = xmlCreatePushParserCtxt(
                m_data.sax_handler.get(),
                m_data.xml_parser_state.get(),
                buf,
                size,
                NULL);
            if (m_data.parsing_ctx_arg == NULL) {
                error->assign("XML: Failed to create parsing context for ARGS.");
                return false;
            }
            // disable parser errors being printed to stderr
            m_data.parsing_ctx_arg->options |= XML_PARSE_NOWARNING | XML_PARSE_NOERROR;
            // the SAX callback (onEndElement) stops parsing through this
            // context when SecArgumentsLimit is hit; it must be set here,
            // not only in the multi-chunk branch below.
            m_data.xml_parser_state->parsing_ctx_arg = m_data.parsing_ctx_arg;
        }

        return true;
    }

    /* Not a first invocation. */
    if (m_data.parsing_ctx != NULL &&
        m_transaction->m_secXMLParseXmlIntoArgs
        != RulesSetProperties::OnlyArgsConfigXMLParseXmlIntoArgs) {
        xmlParseChunk(m_data.parsing_ctx, buf, size, 0);
        if (m_data.xml_parser_state) {
            m_data.xml_parser_state->parsing_ctx_arg = m_data.parsing_ctx_arg;
        }
        if (m_data.parsing_ctx->wellFormed != 1) {
            error->assign("XML: Failed to parse document.");
            ms_dbg_a(m_transaction, 4, "XML: Failed to parse document.");
            return false;
        }
    }

    if (m_data.parsing_ctx_arg != NULL &&
        (
            m_transaction->m_secXMLParseXmlIntoArgs
              == RulesSetProperties::OnlyArgsConfigXMLParseXmlIntoArgs
            ||
            m_transaction->m_secXMLParseXmlIntoArgs
              == RulesSetProperties::TrueConfigXMLParseXmlIntoArgs)
        ) {
        xmlParseChunk(m_data.parsing_ctx_arg, buf, size, 0);
        if (m_data.parsing_ctx_arg->wellFormed != 1) {
            error->assign("XML: Failed to parse document for ARGS.");
            ms_dbg_a(m_transaction, 4, "XML: Failed to parse document for ARGS.");
            return false;
        }
    }

    return true;
}


bool XML::complete(std::string *error) {
    /* Only if we have a context, meaning we've done some work. */
    if (m_data.parsing_ctx != NULL || m_data.parsing_ctx_arg != NULL) {
        if (m_data.parsing_ctx != NULL &&
            m_transaction->m_secXMLParseXmlIntoArgs
            != RulesSetProperties::OnlyArgsConfigXMLParseXmlIntoArgs) {
            /* This is how we signal the end of parsing to libxml. */
            xmlParseChunk(m_data.parsing_ctx, NULL, 0, 1);

            /* Preserve the results for our reference. */
            m_data.well_formed = m_data.parsing_ctx->wellFormed;
            m_data.doc = m_data.parsing_ctx->myDoc;
            bool encoding_ok = encodingIsAllowed(m_data, m_data.parsing_ctx);

            /* Clean up everything else. */
            xmlFreeParserCtxt(m_data.parsing_ctx);
            m_data.parsing_ctx = NULL;
            ms_dbg_a(m_transaction, 4, "XML: Parsing complete (well_formed " \
                + std::to_string(m_data.well_formed) + ").");

            // checked first: a body in a refused encoding is refused also
            // when libxml2 could not decode it (no such converter)
            if (!encoding_ok) {
                // a request body error (REQBODY_ERROR is the signal): the
                // tree is dropped, so XML is empty, and well_formed is
                // cleared for @validateDTD / @validateSchema. The ARGS
                // parser is not finished, so with SecParseXmlIntoArgs On
                // the body adds no ARGS; with OnlyArgs (below) the SAX
                // parser has already added them when the encoding is known.
                m_data.well_formed = 0;
                xmlFreeDoc(m_data.doc);
                m_data.doc = NULL;
                error->assign("XML: Unsupported character encoding.");
                ms_dbg_a(m_transaction, 4, "XML: Unsupported character encoding.");
                freeArgsParserCtx();
                return false;
            }
            if (m_data.well_formed != 1) {
                error->assign("XML: Failed to parse document.");
                ms_dbg_a(m_transaction, 4, "XML: Failed to parse document.");
                freeArgsParserCtx();
                return false;
            }
        }
        if (m_data.parsing_ctx_arg != NULL &&
            (
                m_transaction->m_secXMLParseXmlIntoArgs
                  == RulesSetProperties::OnlyArgsConfigXMLParseXmlIntoArgs
                  ||
                m_transaction->m_secXMLParseXmlIntoArgs
                  == RulesSetProperties::TrueConfigXMLParseXmlIntoArgs)
            ) {
            /* This is how we signale the end of parsing to libxml. */
            int rc = xmlParseChunk(m_data.parsing_ctx_arg, NULL, 0, 1);
            if (!encodingIsAllowed(m_data, m_data.parsing_ctx_arg)) {
                error->assign("XML: Unsupported character encoding.");
                ms_dbg_a(m_transaction, 4, "XML: Unsupported character encoding.");
                freeArgsParserCtx();
                return false;
            }
            if (rc != 0) {
                if (m_data.xml_error != "") {
                    error->assign(m_data.xml_error);
                }
                else {
                    error->assign("XML: Failed to parse document for ARGS.");
                }
                freeArgsParserCtx();
                return false;
            }
            freeArgsParserCtx();
        }
    }

    return true;
}

#endif

}  // namespace RequestBodyProcessor
}  // namespace modsecurity
