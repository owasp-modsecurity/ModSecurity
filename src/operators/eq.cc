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

#include "src/operators/eq.h"

#include <charconv>
#include <string>

#include "src/operators/operator.h"


namespace modsecurity {
namespace operators {


bool Eq::evaluate(Transaction *transaction, const std::string &input) {
    // Keep the original behavior that used `std::stoi` function
    const auto parse = [](std::string_view s) -> int {
        while (!s.empty() &&
               std::isspace(static_cast<unsigned char>(s.front()))) {
            s.remove_prefix(1);
        }

        if (s.empty()) {
            return 0;
        }

        if (s.front() == '+') {
            s.remove_prefix(1);
            if (s.empty() || s.front() == '-') {
                return 0;
            }
        }

        int value = 0;
        std::from_chars(s.data(), s.data() + s.size(), value);
        return value;
    };

    const std::string pt(m_string->evaluate(transaction));

    return parse(pt) == parse(input);
}


}  // namespace operators
}  // namespace modsecurity
