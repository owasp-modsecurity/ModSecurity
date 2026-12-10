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

#include <string>

#include "modsecurity/actions/action.h"

#ifndef SRC_ACTIONS_SANITIZE_H_
#define SRC_ACTIONS_SANITIZE_H_


namespace modsecurity {
class Transaction;
namespace actions {


/**
 * sanitizeArg, sanitizeMatched, sanitizeMatchedBytes, sanitizeRequestHeader
 * and sanitizeResponseHeader (ADR-0033): mark a value so that the audit log
 * and the error log write the mask "**sanitized**" in its place. The
 * variables keep their values; only logging changes.
 */
class Sanitize : public Action {
 public:
    enum class Target {
        Arg,
        Matched,
        MatchedBytes,
        RequestHeader,
        ResponseHeader,
    };

    Sanitize(const std::string &action, Target target)
        : Action(action),
        m_target(target) { }

    bool init(std::string *error) override;
    bool evaluate(RuleWithActions *rule, Transaction *transaction) override;

 private:
    const Target m_target;
    std::string m_markName;
    size_t m_keepHead = 0;
    size_t m_keepTail = 0;
};


}  // namespace actions
}  // namespace modsecurity

#endif  // SRC_ACTIONS_SANITIZE_H_
