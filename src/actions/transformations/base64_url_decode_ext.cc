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

#include "base64_url_decode_ext.h"

#include "src/utils/base64.h"

#include <algorithm>
#include <utility>


namespace modsecurity::actions::transformations {


bool Base64UrlDecodeExt::transform(std::string &value,
    const Transaction *trans) const {
    if (value.empty()) return false;

    // Read '-' and '_' as the URL-safe digits 62 and 63 (RFC 4648,
    // section 5); '+' and '/' keep their standard meaning. Everything
    // else is decoded as by base64DecodeExt.
    std::string data(value);
    std::replace(data.begin(), data.end(), '-', '+');
    std::replace(data.begin(), data.end(), '_', '/');

    std::string transformedValue;
    if (!Utils::Base64::decode_forgiven(data, &transformedValue)) {
        return false;
    }

    value = std::move(transformedValue);
    return true;
}


}  // namespace modsecurity::actions::transformations
