/*
 * ModSecurity, http://www.modsecurity.org/
 * Copyright (c) 2015 - 2021 Trustwave Holdings, Inc. (http://www.trustwave.com/)
 *               2024 - 2026 OWASP (https://owasp.org)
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

#include "src/actions/ctl/rule_remove_target_by_id.h"

#include <iostream>
#include <string>
#include <vector>
#include <utility>
#include <memory>

#include "modsecurity/transaction.h"
#include "modsecurity/rule_remove_target_entry.h"
#include "src/utils/regex.h"
#include "src/utils/string.h"


namespace modsecurity {
namespace actions {
namespace ctl {


bool RuleRemoveTargetById::init(std::string *error) {
    size_t pos = m_parser_payload.find("=");
    if (pos == std::string::npos) {
        error->assign(m_parser_payload + " is not a valid 'ID;VARIABLE'");
        return false;
    }
    std::string what = m_parser_payload.substr(pos + 1);
    // Split at the first ';'; extractTarget() then keeps a ';' that is
    // inside a regex target (ARGS:/^a;b$/) and ends a literal target at
    // the next ';', as before.
    size_t sep = what.find(';');
    if (sep == std::string::npos || sep + 1 >= what.size()) {
        error->assign(what + " is not a valid 'ID;VARIABLE'");
        return false;
    }
    std::vector<std::string> param = {what.substr(0, sep),
        RuleRemoveTargetSpec::extractTarget(what.substr(sep + 1))};

    try {
        m_id = std::stoi(param[0]);
    } catch(...) {
        error->assign("Not able to convert '" + param[0] +
            "' into a number");
        return false;
    }

    m_target = param[1];

    return RuleRemoveTargetSpec::detectAndCompileRegex(
        m_target, &m_regex, "ruleRemoveTargetById", error);
}

bool RuleRemoveTargetById::evaluate(RuleWithActions *rule, Transaction *transaction) {
    RuleRemoveTargetByIdEntry entry;
    entry.id = m_id;
    entry.target.literal = m_target;
    entry.target.regex = m_regex;
    transaction->m_ruleRemoveTargetById.push_back(std::move(entry));
    return true;
}


}  // namespace ctl
}  // namespace actions
}  // namespace modsecurity
