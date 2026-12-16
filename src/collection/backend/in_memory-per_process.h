/*
 * ModSecurity, http://www.modsecurity.org/
 * Copyright (c) 2015 - 2023 Trustwave Holdings, Inc. (http://www.trustwave.com/)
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


#ifdef __cplusplus
#include <string>
#include <iostream>
#include <unordered_map>
#include <chrono>
#include <list>
#include <vector>
#include <algorithm>
#include <memory>
#include <shared_mutex>
#endif


#include "modsecurity/variable_value.h"
#include "modsecurity/collection/collection.h"
#include "src/collection/backend/collection_data.h"
#include "src/variables/variable.h"
#include "src/utils/string.h"

#ifndef SRC_COLLECTION_BACKEND_IN_MEMORY_PER_PROCESS_H_
#define SRC_COLLECTION_BACKEND_IN_MEMORY_PER_PROCESS_H_

#ifdef __cplusplus
namespace modsecurity {
namespace collection {
namespace backend {


struct MyEqual {
    bool operator()(const std::string& Left, const std::string& Right) const {
        return utils::string::asciiCaseInsensitiveEqual(Left, Right);
    }
};

struct MyHash{
    size_t operator()(const std::string& Keyval) const {
        return utils::string::asciiCaseInsensitiveFnvHash(Keyval);
    }
};

class InMemoryPerProcess :
    public Collection {
 public:
    explicit InMemoryPerProcess(const std::string &name);
    ~InMemoryPerProcess() override;
    void store(const std::string &key, const std::string &value);

    bool storeOrUpdateFirst(const std::string &key,
        const std::string &value) override;

    bool updateFirst(const std::string &key,
        const std::string &value) override;

    void del(const std::string& key) override;

    void delIfExpired(const std::string& key);

    void setExpiry(const std::string& key, int32_t expiry_seconds) override;

    std::unique_ptr<std::string> resolveFirst(const std::string& var) override;

    void resolveSingleMatch(const std::string& var,
        std::vector<const VariableValue *> *l) override;
    void resolveMultiMatches(const std::string& var,
        std::vector<const VariableValue *> *l,
        variables::KeyExclusions &ke) override;
    void resolveRegularExpression(const std::string& var,
        std::vector<const VariableValue *> *l,
        variables::KeyExclusions &ke) override;
    void resolveRegularExpression(const std::string& var,
        std::string compartment, std::vector<const VariableValue *> *l,
        variables::KeyExclusions &ke) override;
    void resolveRegularExpression(const std::string& var,
        std::string compartment, std::string compartment2,
        std::vector<const VariableValue *> *l,
        variables::KeyExclusions &ke) override;

    /* store */
    virtual void store(const std::string &key, std::string &compartment,
        std::string value) {
        const auto nkey = compartment + "::" + key;
        store(nkey, value);
    }


    virtual void store(const std::string &key, const std::string &compartment,
        std::string compartment2, std::string value) {
        const auto nkey = compartment + "::" + compartment2 + "::" + key;
        store(nkey, value);
    }

 private:
    void resolveRegularExpressionWithPrefix(const std::string &prefix,
        const std::string& var, std::vector<const VariableValue *> *l,
        variables::KeyExclusions &ke);

    std::unordered_multimap<std::string, CollectionData,
        /*std::hash<std::string>*/MyHash, MyEqual> m_map;
    std::shared_mutex m_mutex;
};

}  // namespace backend
}  // namespace collection
}  // namespace modsecurity
#endif


#endif  // SRC_COLLECTION_BACKEND_IN_MEMORY_PER_PROCESS_H_
