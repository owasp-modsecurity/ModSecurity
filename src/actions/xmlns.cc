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

#include "src/actions/xmlns.h"

#include <string>

#ifdef WITH_LIBXML2
#include <libxml/tree.h>
#include <libxml/uri.h>
#endif

#include "modsecurity/actions/action.h"
#include "modsecurity/transaction.h"

namespace modsecurity {
namespace actions {


bool XmlNS::init(std::string *error) {
    const size_t pos = m_parser_payload.find('=');
    if (pos == std::string::npos) {
        error->assign("XMLS: Bad format, missing equals sign.");
        return false;
    }
    m_scope = m_parser_payload.substr(0, pos);
    m_href = m_parser_payload.substr(pos + 1);

    if (m_href.empty() || m_scope.empty()) {
        error->assign("XMLS: XMLNS is invalid. Expecting a " \
            "name=value format.");
        return false;
    }

    if (m_href.front() == '\'') {
        if (m_href.size() < 3 || m_href.back() != '\'') {
            error->assign("XMLS: Invalid quoted namespace URI.");
            return false;
        }
        m_href = m_href.substr(1, m_href.size() - 2);
    }

    if (m_href.find(':') == std::string::npos) {
        error->assign("XMLS: Missing xmlns href for prefix: " \
            "`" + m_href + "'.");
        return false;
    }

#ifdef WITH_LIBXML2
    if (xmlValidateNCName(reinterpret_cast<const xmlChar *>(m_scope.c_str()), 0) != 0) {
        error->assign("XMLS: Invalid namespace prefix: `" + m_scope + "'.");
        return false;
    }

    xmlURIPtr uri = xmlParseURI(m_href.c_str());
    const bool absoluteUri = uri != nullptr && uri->scheme != nullptr;
    xmlFreeURI(uri);
    if (!absoluteUri) {
        error->assign("XMLS: Invalid namespace URI: `" + m_href + "'.");
        return false;
    }
#endif

    return true;
}


}  // namespace actions
}  // namespace modsecurity
