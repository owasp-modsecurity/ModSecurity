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


#include <memory>

#include "src/run_time_string.h"

#include "modsecurity/variable_value.h"
#include "modsecurity/transaction.h"
#include "src/variables/rule.h"
#include "src/variables/tx.h"
#include "src/variables/highest_severity.h"
#include "src/utils/string.h"
#include "src/variables/variable.h"


namespace modsecurity {


void RunTimeString::appendText(const std::string &text) {
    auto r = std::make_unique<RunTimeElementHolder>();
    r->m_string = text;
    m_elements.push_back(std::move(r));
}


void RunTimeString::appendVar(
    std::unique_ptr<modsecurity::variables::Variable> var) {
    auto r = std::make_unique<RunTimeElementHolder>();
    r->m_var = std::move(var);
    m_elements.push_back(std::move(r));
    m_containsMacro = true;
}


std::string RunTimeString::evaluate(Transaction *t) {
    return evaluate(t, NULL);
}


std::string RunTimeString::evaluate(Transaction *t, Rule *r) {
    return evaluate(t, r, nullptr);
}


namespace {

/**
 * The variable a macro expansion shows the value of, as COLLECTION:key:
 * MATCHED_VAR and MATCHED_VARS show the matched variable, and TX:0 to TX:9
 * (capture) a part of the variable the operator took it from, which may be
 * another one than the last matched (the parent of a chain, an earlier
 * rule). A capture no operator wrote (setvar) counts as the matched
 * variable.
 */
std::string spanSource(const Transaction &t, const VariableValue &v) {
    const std::string &collection = v.getCollection();
    const std::string &key = v.getKey();
    if (collection.empty() && key == "MATCHED_VAR") {
        return t.m_variableMatchedVarName.m_value;
    }
    if (utils::string::tolower(collection) == "matched_vars") {
        return key;
    }
    if (utils::string::tolower(collection) == "tx" && key.size() == 1
        && key[0] >= '0' && key[0] <= '9') {
        const std::string &source = t.m_sanitizeCaptureSources[key[0] - '0'];
        return source.empty() ? t.m_variableMatchedVarName.m_value : source;
    }
    return v.getKeyWithCollection();
}

}  // namespace


std::string RunTimeString::evaluate(Transaction *t, Rule *r,
    std::vector<RuleMessage::Span> *spans) {
    std::string s;
    for (auto &z : m_elements) {
        if (z->m_string.size() > 0) {
            s.append(z->m_string);
        } else if (z->m_var != NULL && t != NULL) {
            std::vector<const VariableValue *> l;
            // FIXME: This cast should be removed.
            RuleWithOperator *rr = dynamic_cast<RuleWithOperator *>(r);
            z->m_var->evaluate(t, rr, &l);
            if (l.size() > 0) {
                const std::string &value = l[0]->getValue();
                if (spans != nullptr && !value.empty()) {
                    spans->push_back({s.size(), value.size(),
                        spanSource(*t, *l[0])});
                }
                s.append(value);
            }
            for (auto &i : l) {
                delete i;
            }
        }
    }
    return s;
}

}  // namespace modsecurity
