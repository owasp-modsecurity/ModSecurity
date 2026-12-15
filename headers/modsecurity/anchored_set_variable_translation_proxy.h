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
#include <algorithm>
#include <memory>
#include <functional>
#include <iostream>
#endif

#include "modsecurity/variable_value.h"
#include "modsecurity/anchored_set_variable.h"


#ifndef HEADERS_MODSECURITY_ANCHORED_SET_VARIABLE_TRANSLATION_PROXY_H_
#define HEADERS_MODSECURITY_ANCHORED_SET_VARIABLE_TRANSLATION_PROXY_H_

#ifdef __cplusplus

namespace modsecurity {


class AnchoredSetVariableTranslationProxy {
 public:
    AnchoredSetVariableTranslationProxy(
        const std::string &name,
        AnchoredSetVariable *fount)
        : m_name(name),
        m_fount(fount)
    {
        m_translate = [](const std::string *name, std::vector<const VariableValue *> *l) {
            translateNames(name, l, 0);
        };
    }

    virtual ~AnchoredSetVariableTranslationProxy()
    { }

    void resolve(std::vector<const VariableValue *> *l) {
        m_fount->resolve(l);
        m_translate(&m_name, l);
    }

    void resolve(std::vector<const VariableValue *> *l,
        variables::KeyExclusions &ke) {
        m_fount->resolve(l, ke);
        m_translate(&m_name, l);
    }

    void resolve(const std::string &key,
        std::vector<const VariableValue *> *l) {
        m_fount->resolve(key, l);
        m_translate(&m_name, l);
    };

    void resolve(const std::string &key,
        std::vector<const VariableValue *> *l,
        const variables::KeyExclusions &ke) const {
        const size_t first = l->size();
        m_fount->resolve(key, l, ke);
        translateNames(&m_name, l, first);
    }

    void resolveRegularExpression(Utils::Regex *r,
        std::vector<const VariableValue *> *l) {
        m_fount->resolveRegularExpression(r, l);
        m_translate(&m_name, l);
    };

    void resolveRegularExpression(Utils::Regex *r,
        std::vector<const VariableValue *> *l,
        variables::KeyExclusions &ke) {
        m_fount->resolveRegularExpression(r, l, ke);
        m_translate(&m_name, l);
    };

    std::unique_ptr<std::string> resolveFirst(const std::string &key) {
        std::vector<const VariableValue *> l;
        resolve(&l);

        if (l.empty()) {
            return nullptr;
        }

        auto ret = std::make_unique<std::string>(l[0]->getValue());

        for(auto a : l) {
            delete a;
        }

        return ret;
    }

    std::string m_name;
 private:
    /** Replace values from first onward with their names and origins. */
    static void translateNames(const std::string *name,
        std::vector<const VariableValue *> *l, size_t first) {
        for (size_t i = first; i < l->size(); ++i) {
            const VariableValue *oldValue = (*l)[i];
            const std::string &key = oldValue->getKey();
            auto newValue = std::make_unique<VariableValue>(name, &key, &key);
            newValue->reserveOrigin(oldValue->getOrigin().size());
            for (const auto &origin : oldValue->getOrigin()) {
                newValue->addOrigin(key.size(), origin.m_offset - key.size() - 1);
            }
            const std::unique_ptr<const VariableValue> replacedValue(oldValue);
            (*l)[i] = newValue.release();
        }
    }

    AnchoredSetVariable *m_fount;
    std::function<void(std::string *name, std::vector<const VariableValue *> *l)> m_translate;
};

}  // namespace modsecurity

#endif


#endif  // HEADERS_MODSECURITY_ANCHORED_SET_VARIABLE_TRANSLATION_PROXY_H_
