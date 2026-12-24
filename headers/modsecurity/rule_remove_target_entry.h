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

#ifndef HEADERS_MODSECURITY_RULE_REMOVE_TARGET_ENTRY_H_
#define HEADERS_MODSECURITY_RULE_REMOVE_TARGET_ENTRY_H_

#include <memory>
#include <string>

namespace modsecurity {

namespace Utils {
class Regex;
}

/**
 * Shared target-matching logic for ctl:ruleRemoveTarget{ById,ByTag}.
 * Supports literal target (e.g. ARGS:pwd) or regex (e.g. ARGS:/^json\.\d+\.JobDescription$/).
 * Regex is compiled at config load time.
 */
struct RuleRemoveTargetSpec {
    std::string literal;
    std::shared_ptr<Utils::Regex> regex;

    bool matchesKeyWithCollection(const std::string &key,
                                  const std::string &keyWithCollection) const;
    bool matchesFullName(const std::string &fullName) const;

    /**
     * Detect COLLECTION:/pattern/ in target, compile into *regex_out.
     * action_name is used in error strings (e.g. "ruleRemoveTargetById").
     * Returns false on unclosed/unsupported, empty, or invalid regex.
     */
    /**
     * Take the target from the text after the first ';' of the action.
     * A literal target ends at the next ';' (as before regex support,
     * so ARGS:a;ARGS:b and ARGS:a; keep excluding ARGS:a). A regex
     * target (COLLECTION:/pattern/) ends at its last '/', so the pattern
     * may hold ';'; text after it that starts with ';' is ignored.
     */
    static std::string extractTarget(const std::string &rest);

    static bool detectAndCompileRegex(const std::string &target,
                                      std::shared_ptr<Utils::Regex> *regex_out,
                                      const char *action_name,
                                      std::string *error);
};


struct RuleRemoveTargetByIdEntry {
    int id{};
    RuleRemoveTargetSpec target;
};


struct RuleRemoveTargetByTagEntry {
    std::string tag;
    RuleRemoveTargetSpec target;
};

}  // namespace modsecurity

#endif  // HEADERS_MODSECURITY_RULE_REMOVE_TARGET_ENTRY_H_
