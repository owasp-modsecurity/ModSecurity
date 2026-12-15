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

#include "src/variables/xml.h"

#include <time.h>
#include <stdio.h>
#include <string.h>
#include <sys/types.h>
#include <sys/stat.h>
#include <fcntl.h>
#ifdef WITH_LIBXML2
#include <libxml/xmlschemas.h>
#include <libxml/xpath.h>
#include <libxml/tree.h>
#include <libxml/parser.h>
#include <libxml/xpathInternals.h>
#endif

#include <iostream>
#include <memory>
#include <string>
#include <vector>
#include <list>
#include <utility>

#include "modsecurity/transaction.h"
#include "modsecurity/rules_set_properties.h"
#include "modsecurity/rules_set.h"

#include "src/request_body_processor/xml.h"
#include "modsecurity/actions/action.h"
#include "src/actions/xmlns.h"

namespace modsecurity {
namespace variables {

#ifndef WITH_LIBXML2
void XML::evaluate(Transaction *t,
    RuleWithActions *rule,
    std::vector<const VariableValue *> *l) { }
#else

void XML::evaluate(Transaction *t,
    RuleWithActions *rule,
    std::vector<const VariableValue *> *l) {
    std::string param;
    const xmlChar* xpathExpr = NULL;
    //size_t pos;

    param = m_name;
    /*
    pos = m_name.find_first_of(":");
    if (pos == std::string::npos) {
        param = "";
    } else {
        param = std::string(m_name, pos+1, m_name.length() - (pos + 1));
    }
    */
    /* Is there an XML document tree at all? */
    if (t->m_xml->m_data.doc == NULL) {
        /* Sorry, we've got nothing to give! */
        return;
    }

    /* Process the XPath expression. */
    xpathExpr = reinterpret_cast<const xmlChar*>(param.c_str());
    std::unique_ptr<xmlXPathContext, decltype(&xmlXPathFreeContext)> xpathCtx(
        xmlXPathNewContext(t->m_xml->m_data.doc), xmlXPathFreeContext);
    if (!xpathCtx) {
        ms_dbg_a(t, 1, "XML: Unable to create new XPath context. : ");
        return;
    }

    if (rule == NULL) {
        ms_dbg_a(t, 2, "XML: Can't look for xmlns, internal error.");
    } else {
        std::vector<actions::Action *> acts = rule->getActionsByName("xmlns", t);
        for (auto &x : acts) {
            actions::XmlNS *z = static_cast<actions::XmlNS *>(x);
            if (xmlXPathRegisterNs(xpathCtx.get(), reinterpret_cast<const xmlChar*>(z->m_scope.c_str()),
                    reinterpret_cast<const xmlChar*>(z->m_href.c_str())) != 0) {
                ms_dbg_a(t, 1, "Failed to register XML namespace href \"" + \
                    z->m_href + "\" prefix \"" + z->m_scope + "\".");
                return;
            }

            ms_dbg_a(t, 4, "Registered XML namespace href \"" + z->m_href + \
                "\" prefix \"" + z->m_scope + "\"");
        }
    }

    /* Initialise XPath expression. */
    std::unique_ptr<xmlXPathObject, decltype(&xmlXPathFreeObject)> xpathObj(
        xmlXPathEvalExpression(xpathExpr, xpathCtx.get()), xmlXPathFreeObject);
    if (!xpathObj) {
        ms_dbg_a(t, 1, "XML: Unable to evaluate xpath expression.");
        return;
    }
    /* Evaluate XPath expression. */
    xmlNodeSetPtr nodes = xpathObj->nodesetval;
    if (nodes == nullptr || m_keyExclusion.toOmit(*m_fullName)) {
        return;
    }
    /* Create one variable for each node in the result. */
    for (int i = 0; i < nodes->nodeNr; i++) {
        std::unique_ptr<xmlChar, xmlFreeFunc> content(
            xmlNodeGetContent(nodes->nodeTab[i]), xmlFree);
        if (content) {
            const std::string value(reinterpret_cast<const char *>(content.get()));
            auto var = std::make_unique<VariableValue>(m_fullName.get(), &value);
            l->push_back(var.get());
            var.release();
        }
    }
}

#endif

}  // namespace variables
}  // namespace modsecurity
