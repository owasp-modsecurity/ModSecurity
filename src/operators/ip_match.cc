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

#include "src/operators/ip_match.h"

#include <string.h>
#include <string>

#include "modsecurity/transaction.h"
#include "src/utils/msc_tree.h"
#include "src/operators/operator.h"

namespace modsecurity {
namespace operators {


bool IpMatch::init(const std::string &file, std::string *error) {
    std::string e("");
    bool res = m_tree.addFromBuffer(m_param, &e);

    if (res == false) {
        error->assign(e);
    }

    return res;
}


bool IpMatch::evaluate(Transaction *transaction, const std::string &input) {
    /* A value with a NUL byte is not an IP address, but comparing only
     * the part before the NUL let "10.0.0.1\0x" through a !@ipMatch
     * allow-list. Such a value makes the rule fire whatever the list
     * holds, negated or not. The negation is applied by
     * Operator::evaluateInternal() after this call, so a negated operator
     * returns false here. @ipMatchFromFile and @ipMatchF inherit this. */
    if (input.find('\0') != std::string::npos) {
        ms_dbg_a(transaction, 1, m_op + ": value with a NUL byte is not "
            "an address; the rule matches whether or not the operator "
            "is negated");
        return !m_negation;
    }

    return m_tree.contains(input);
}


}  // namespace operators
}  // namespace modsecurity
