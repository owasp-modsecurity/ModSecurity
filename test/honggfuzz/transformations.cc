// SPDX-License-Identifier: Apache-2.0

#include <cstddef>
#include <cstdint>
#include <string>

#include "actions/transformations/remove_nulls.h"
#include "actions/transformations/trim.h"

extern "C" int LLVMFuzzerTestOneInput(const std::uint8_t *data,
    std::size_t size) {
    using modsecurity::actions::transformations::RemoveNulls;
    using modsecurity::actions::transformations::Trim;

    std::string input;
    if (size != 0) {
        input.assign(reinterpret_cast<const char *>(data), size);
    }

    std::string trimmed = input;
    Trim("t:trim").transform(trimmed, nullptr);
    RemoveNulls("t:removeNulls").transform(input, nullptr);
    return 0;
}
