/*
 * ModSecurity, http://www.modsecurity.org/
 * Copyright (c) 2026 OWASP Foundation.  All Rights Reserved.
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

#include "src/actions/sanitize.h"

#include <algorithm>
#include <cctype>
#include <string>

#include "modsecurity/rules_set.h"
#include "modsecurity/transaction.h"
#include "src/utils/string.h"


namespace modsecurity {
namespace actions {


bool Sanitize::init(std::string *error) {
    const std::string &p = m_parser_payload;

    switch (m_target) {
        case Target::Arg:
        case Target::RequestHeader:
        case Target::ResponseHeader:
            if (p.empty()) {
                error->assign(*m_name + ": missing the argument or header name");
                return false;
            }
            m_markName = utils::string::tolower(p);
            return true;
        case Target::MatchedBytes:
            if (p.empty()) {
                return true;
            }
            if (p.size() != 3 || !isdigit(p[0]) || p[1] != '/'
                || !isdigit(p[2])) {
                error->assign(*m_name + ": expected N/M with single digits, "
                    "got '" + p + "'");
                return false;
            }
            m_keepHead = p[0] - '0';
            m_keepTail = p[2] - '0';
            return true;
        case Target::Matched:
            return true;
    }
    return true;
}


namespace {

/* The action runs on every match: add each mark once. */
void addMark(Transaction::SanitizeMarks *marks, const std::string &name,
    const Transaction::SanitizeMark &mark) {
    const auto range = marks->equal_range(name);
    for (auto it = range.first; it != range.second; ++it) {
        if (it->second.m_bytes == mark.m_bytes
            && it->second.m_keepHead == mark.m_keepHead
            && it->second.m_keepTail == mark.m_keepTail) {
            return;
        }
    }
    marks->emplace(name, mark);
}

}  // namespace


bool Sanitize::evaluate(RuleWithActions *rule, Transaction *t) {
    switch (m_target) {
        case Target::Arg:
            addMark(&t->m_sanitizeArgs, m_markName, {});
            return true;
        case Target::RequestHeader:
            addMark(&t->m_sanitizeRequestHeaders, m_markName, {});
            return true;
        case Target::ResponseHeader:
            addMark(&t->m_sanitizeResponseHeaders, m_markName, {});
            return true;
        case Target::Matched:
        case Target::MatchedBytes:
            break;
    }

    /* MATCHED_VAR_NAME is "<COLLECTION>:<key>". */
    const std::string &name = t->m_variableMatchedVarName.m_value;
    const size_t colon = name.find(':');
    const std::string collection = name.substr(0, colon);
    Transaction::SanitizeMarks *marks = nullptr;
    if (colon == std::string::npos) {
        marks = nullptr;
    } else if (collection == "ARGS" || collection == "ARGS_GET"
        || collection == "ARGS_POST" || collection == "ARGS_NAMES") {
        marks = &t->m_sanitizeArgs;
    } else if (collection == "REQUEST_HEADERS"
        || collection == "REQUEST_HEADERS_NAMES") {
        marks = &t->m_sanitizeRequestHeaders;
    } else if (collection == "RESPONSE_HEADERS"
        || collection == "RESPONSE_HEADERS_NAMES") {
        marks = &t->m_sanitizeResponseHeaders;
    }
    if (marks == nullptr) {
        ms_dbg_a(t, 4, *m_name + ": nothing to mark for variable '"
            + name + "'");
        return true;
    }

    const std::string key = utils::string::tolower(name.substr(colon + 1));
    Transaction::SanitizeMark mark;
    if (m_target == Target::MatchedBytes) {
        /* Empty when the operator did not say what it matched: the mark
         * then covers the whole value. */
        mark.m_bytes = t->m_sanitizeMatchedBytes;
        mark.m_keepHead = m_keepHead;
        mark.m_keepTail = m_keepTail;
    } else if (collection.find("_NAMES") == std::string::npos) {
        /* MATCHED_VAR holds the value after the rule's transformations,
         * which is what a msg or logdata macro of this rule shows. */
        const std::string &value = t->m_variableMatchedVar.m_value;
        auto &strings = t->m_sanitizeStrings;
        if (std::find(strings.begin(), strings.end(), value)
            == strings.end()) {
            strings.push_back(value);
        }
    }
    addMark(marks, key, mark);

    return true;
}


}  // namespace actions
}  // namespace modsecurity
