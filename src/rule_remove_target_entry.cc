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

#include "modsecurity/rule_remove_target_entry.h"

#include <algorithm>
#include <cctype>
#include <memory>
#include <string>
#include <string_view>
#include <utility>

#include "src/utils/regex.h"
#include "src/variables/variable.h"


namespace modsecurity {

using variables::VariableMonkeyResolution;

static bool collectionPrefixMatches(std::string_view literal,
                                    size_t litColon,
                                    std::string_view candidate,
                                    size_t candColon) {
    if (litColon != candColon) {
        return false;
    }
    return std::equal(literal.begin(), literal.begin() + litColon,
                      candidate.begin(),
                      [](char a, char b) {
                          return std::tolower(static_cast<unsigned char>(a)) ==
                                 std::tolower(static_cast<unsigned char>(b));
                      });
}


// An XML selector is an XPath expression (XML://@*, XML:/root/a), never a
// regex.
static bool isXmlCollection(std::string_view target, size_t colon) {
    return colon == 3 &&
        std::tolower(static_cast<unsigned char>(target[0])) == 'x' &&
        std::tolower(static_cast<unsigned char>(target[1])) == 'm' &&
        std::tolower(static_cast<unsigned char>(target[2])) == 'l';
}


std::string RuleRemoveTargetSpec::extractTarget(const std::string &rest) {
    size_t colon = rest.find(':');
    size_t semi = rest.find(';');
    if (bool isRegex = colon != std::string::npos &&
            !isXmlCollection(rest, colon) &&
            (semi == std::string::npos || colon < semi) &&
            colon + 1 < rest.size() && rest[colon + 1] == '/';
        !isRegex) {
        return rest.substr(0, semi);
    }
    // The pattern runs to the last '/' (the body may hold '/' and ';').
    // Text after it that starts with ';' is ignored, as for a literal.
    if (size_t close = rest.rfind('/'); close > colon + 1) {
        size_t after = close + 1;
        if (after == rest.size() || rest[after] == ';') {
            return rest.substr(0, after);
        }
    }
    // Unclosed, or text after the closing '/': a literal key that ends at
    // the next ';', as on v3/master (ARGS:/foo, ARGS:/a/b).
    return rest.substr(0, semi);
}


bool RuleRemoveTargetSpec::detectAndCompileRegex(
    const std::string &target,
    std::shared_ptr<Utils::Regex> *regex_out,
    const char *action_name,
    std::string *error) {
    if (regex_out == nullptr || error == nullptr || action_name == nullptr) {
        return false;
    }
    regex_out->reset();
    // Detect regex format: COLLECTION:/pattern/ (e.g. ARGS:/mixpanel$/)
    if (target.size() < 4) {
        return true;
    }
    size_t colon = target.find(':');
    if (colon == std::string::npos || colon + 1 >= target.size() ||
        target[colon + 1] != '/' || isXmlCollection(target, colon)) {
        return true;
    }
    // The scanner hands over a :/ target that holds an unsupported character
    // (see BADCHAR in seclang-scanner.ll) so that the load fails clearly.
    if (target.find_first_of("!<>#%&~", colon + 2) != std::string::npos) {
        error->assign(std::string("Unclosed regex or unsupported character "
            "in ctl:") + action_name + ": " + target);
        return false;
    }
    // Only a closed, non-empty COLLECTION:/pattern/ is a regex. An unclosed
    // (ARGS:/foo) or empty (ARGS://) target stays a literal key, as on
    // v3/master.
    size_t pattern_start = colon + 2;
    if (target.back() != '/' || target.size() <= pattern_start + 1) {
        return true;
    }
    size_t pattern_end = target.size() - 1;
    std::string pattern = target.substr(pattern_start,
        pattern_end - pattern_start);
    auto compiled = std::make_shared<Utils::Regex>(pattern, true);
    if (compiled->hasError()) {
        error->assign(std::string("Invalid regex in ctl:") + action_name +
            ": " + target);
        return false;
    }
    *regex_out = std::move(compiled);
    return true;
}


bool RuleRemoveTargetSpec::matchesKeyWithCollection(
    const std::string &key,
    const std::string &keyWithCollection) const {
    if (regex) {
        size_t litColon = literal.find(':');
        size_t kwcColon = keyWithCollection.find(':');
        // Collection-scoped target cannot match a scalar variable.
        if (litColon != std::string::npos && kwcColon == std::string::npos) {
            return false;
        }
        // Regex targets match only the key portion; verify collection prefix
        // separately so ARGS:/.../ does not exclude REQUEST_HEADERS variables.
        if (litColon != std::string::npos && kwcColon != std::string::npos) {
            if (!collectionPrefixMatches(literal, litColon,
                                         keyWithCollection, kwcColon)) {
                return false;
            }
        }
        return regex->search(key) > 0;
    }
    // Literal keys match case-insensitively, as getFinalVars() does for the
    // whole-target check (GHSA-q794-hcfq-9599).
    return VariableMonkeyResolution::compCaseless(literal, keyWithCollection);
}


bool RuleRemoveTargetSpec::matchesFullName(const std::string &fullName) const {
    if (regex) {
        size_t litColon = literal.find(':');
        size_t fullColon = fullName.find(':');
        // Collection-scoped target cannot match a scalar variable.
        if (litColon != std::string::npos && fullColon == std::string::npos) {
            return false;
        }
        // Regex targets match only the key portion; verify collection prefix
        // separately so ARGS:/.../ does not exclude REQUEST_HEADERS variables.
        if (litColon != std::string::npos && fullColon != std::string::npos) {
            if (!collectionPrefixMatches(literal, litColon,
                                         fullName, fullColon)) {
                return false;
            }
        }
        std::string keyPart = (fullColon != std::string::npos &&
                               fullColon + 1 < fullName.size())
            ? fullName.substr(fullColon + 1) : fullName;
        // VariableRegex synthesizes fullName as "COLLECTION:regex(pattern)".
        // Never match that synthetic text with a target regex — key matching
        // happens at evaluate time via matchesKeyWithCollection.
        if (keyPart.size() >= 7 &&
            keyPart.compare(0, 6, "regex(") == 0 &&
            keyPart.back() == ')') {
            return false;
        }
        return regex->search(keyPart) > 0;
    }
    return VariableMonkeyResolution::compCaseless(literal, fullName);
}

}  // namespace modsecurity
