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

#include "modsecurity/rule_with_operator.h"

#include <stdio.h>

#include <algorithm>
#include <iostream>
#include <string>
#include <cstring>
#include <list>
#include <utility>
#include <memory>
#include <vector>

#include "modsecurity/rules_set.h"
#include "src/operators/operator.h"
#include "modsecurity/actions/action.h"
#include "modsecurity/modsecurity.h"
#include "src/actions/transformations/none.h"
#include "src/actions/tag.h"
#include "src/utils/string.h"
#include "modsecurity/rule_message.h"
#include "src/actions/msg.h"
#include "src/actions/log_data.h"
#include "src/actions/severity.h"
#include "src/actions/capture.h"
#include "src/actions/multi_match.h"
#include "src/actions/set_var.h"
#include "src/actions/block.h"
#include "src/variables/variable.h"


namespace modsecurity {

using operators::Operator;
using actions::Action;

namespace {

/* What one match of a rule adds to the rule's message. */
struct KeptMatch {
    std::string match;
    std::string reference;
    std::string data;
    std::string message;
    std::list<std::string> tags;
    bool hasData = false;
    bool hasMessage = false;
};

/*
 * Takes what one match added to the rule message out of it, once its tags,
 * msg and logdata have been expanded, and resets the message for the next
 * match.
 */
KeptMatch takeMatch(RuleMessage &ruleMessage, bool hasData, bool hasMessage) {
    KeptMatch kept;
    kept.match = std::move(ruleMessage.m_match);
    kept.reference = std::move(ruleMessage.m_reference);
    kept.data = std::move(ruleMessage.m_data);
    kept.message = std::move(ruleMessage.m_message);
    kept.tags = std::move(ruleMessage.m_tags);
    kept.hasData = hasData;
    kept.hasMessage = hasMessage;
    ruleMessage.reset(false);
    return kept;
}

}  // namespace
using variables::Variable;
using variables::VariableMonkeyResolution;
using actions::transformations::None;


RuleWithOperator::RuleWithOperator(Operator *op,
    variables::Variables *_variables,
    std::vector<Action *> *actions,
    Transformations *transformations,
    const std::string &fileName,
    int lineNumber)
    : RuleWithActions(actions, transformations, fileName, lineNumber),
    m_variables(_variables),
    m_operator(op) { /* */ }


RuleWithOperator::~RuleWithOperator() {
    if (m_operator != NULL) {
        delete m_operator;
    }

    while (m_variables != NULL && m_variables->empty() == false) {
        auto *a = m_variables->back();
        m_variables->pop_back();
        delete a;
    }

    if (m_variables != NULL) {
        delete m_variables;
    }
}


void RuleWithOperator::updateMatchedVars(Transaction *trans, const std::string &key,
    const std::string &value) {
    ms_dbg_a(trans, 9, "Matched vars updated.");
    /* set() adds an origin: these two hold the last match only. */
    trans->m_variableMatchedVar.unset();
    trans->m_variableMatchedVarName.unset();
    trans->m_variableMatchedVar.set(value, trans->m_variableOffset);
    trans->m_variableMatchedVarName.set(key, trans->m_variableOffset);

    trans->m_variableMatchedVars.set(key, value, trans->m_variableOffset);
    trans->m_variableMatchedVarsNames.set(key, key, trans->m_variableOffset);
}


bool RuleWithOperator::executeOperatorAt(Transaction *trans, const std::string &key,
    const std::string &value, RuleMessage &ruleMessage) {
#if MSC_EXEC_CLOCK_ENABLED
    clock_t begin = clock();
    clock_t end;
    double elapsed_s = 0;
#endif
    bool ret;

    ms_dbg_a(trans, 9, "Target value: \"" + utils::string::limitTo(80,
        utils::string::toHexIfNeeded(value)) \
        + "\" (Variable: " + key + ")");

    ret = this->m_operator->evaluateInternal(trans, this, value, ruleMessage);

    if (ret == false) {
        return false;
    }

#if MSC_EXEC_CLOCK_ENABLED
    end = clock();
    elapsed_s = static_cast<double>(end - begin) / CLOCKS_PER_SEC;

    ms_dbg_a(trans, 5, "Operator completed in " + \
        std::to_string(elapsed_s) + " seconds");
#endif
    return ret;
}


template<typename MapType, typename Operation>
void getVariablesExceptionsHelper(
    variables::Variables *exclusion, variables::Variables *addition,
    const MapType &map, Operation op) {
    for (const auto &[x, v] : map) {
        if (op(x)) {
            auto b = v.get();
            if (auto vme = dynamic_cast<variables::VariableModificatorExclusion*>(b)) {
                exclusion->push_back(vme->m_base.get());
            } else {
                addition->push_back(b);
            }
        }
    }
}


void RuleWithOperator::getVariablesExceptions(Transaction &t,
    variables::Variables *exclusion, variables::Variables *addition) {
    getVariablesExceptionsHelper(exclusion, addition,
        t.m_rules->m_exceptions.m_variable_update_target_by_tag, 
        [this, &t](const auto &tag) { return containsTag(*tag.get(), &t); });

    getVariablesExceptionsHelper(exclusion, addition,
        t.m_rules->m_exceptions.m_variable_update_target_by_msg,
        [this, &t](const auto &msg) { return containsMsg(*msg.get(), &t); });

    getVariablesExceptionsHelper(exclusion, addition,
        t.m_rules->m_exceptions.m_variable_update_target_by_id,
        [this](const auto &id) { return m_ruleId == id; });
}


inline void RuleWithOperator::getFinalVars(variables::Variables *vars,
    variables::Variables *exclusion, Transaction *trans) {
    variables::Variables addition;
    getVariablesExceptions(*trans, exclusion, &addition); // cppcheck-suppress ctunullpointer

    for (std::size_t i = 0; i < m_variables->size(); i++) {
        Variable *variable = m_variables->at(i);
        if (exclusion->contains(variable)) {
            continue;
        }
        if (std::find_if(trans->m_ruleRemoveTargetById.begin(),
                trans->m_ruleRemoveTargetById.end(),
                [&, variable, this](const auto &m) -> bool {
                    return m.first == m_ruleId
                        && VariableMonkeyResolution::compCaseless(
                            m.second, *variable->m_fullName.get());
                }) != trans->m_ruleRemoveTargetById.end()) {
            continue;
        }
        if (std::find_if(trans->m_ruleRemoveTargetByTag.begin(),
                    trans->m_ruleRemoveTargetByTag.end(),
                    [&, variable, trans, this](
                        const auto &m) -> bool {
                        return containsTag(m.first, trans)
                            && VariableMonkeyResolution::compCaseless(
                                m.second, *variable->m_fullName.get());
                    }) != trans->m_ruleRemoveTargetByTag.end()) {
            continue;
        }
        vars->push_back(variable);
    }

    for (auto *variable : addition) {
        vars->push_back(variable);
    }
}


bool RuleWithOperator::evaluate(Transaction *trans,
    RuleMessage &ruleMessage) {
    bool globalRet = false;
    bool recursiveGlobalRet;
    bool containsBlock = hasBlockAction();
    std::string eparam;
    variables::Variables vars;
    vars.reserve(4);
    variables::Variables exclusion;
    /*
     * A rule that is not part of a chain logs every target it matches, and a
     * chain starter with multiMatch logs every match once the chain has
     * matched. These matches are kept here until the rule's actions have
     * run. For a rule that is not chained, the last match is not kept: it
     * goes on as the rule's own message.
     */
    const bool logsEachMatch = m_chainedRuleParent == nullptr
        && (!isChained() || hasMultimatch());
    std::vector<KeptMatch> keptMatches;
    /* Whether the rule's message will be saved, known at the first match. */
    int savesMessages = -1;

    RuleWithActions::evaluate(trans, ruleMessage);


    // FIXME: Make a class runTimeException to handle this cases.
    for (const auto &i : trans->m_ruleRemoveById) {
        if (m_ruleId != i) {
            continue;
        }
        ms_dbg_a(trans, 9, "Rule id: " + std::to_string(m_ruleId) +
            " was skipped due to a ruleRemoveById action...");
        return true;
    }
    for (const auto &i : trans->m_ruleRemoveByIdRange) {
        if (!(i.first <= m_ruleId && i.second >= m_ruleId)) {
            continue;
        }
        ms_dbg_a(trans, 9, "Rule id: " + std::to_string(m_ruleId) +
            " was skipped due to a ruleRemoveById action...");
        return true;
    }

    if (m_operator->m_string) {
        eparam = m_operator->m_string->evaluate(trans);

        if (m_operator->m_string->containsMacro()) {
            eparam = "\"" + eparam + "\" Was: \"" \
                + m_operator->m_string->evaluate(NULL) + "\"";
        } else {
            eparam = "\"" + eparam + "\"";
        }
    ms_dbg_a(trans, 4, "(Rule: " + std::to_string(m_ruleId) \
        + ") Executing operator \"" + getOperatorName() \
        + "\" with param " \
        + eparam \
        + " against " \
        + m_variables + ".");
    } else {
        ms_dbg_a(trans, 4, "(Rule: " + std::to_string(m_ruleId) \
            + ") Executing operator \"" + getOperatorName() \
            + " against " \
            + m_variables + ".");
    }


    getFinalVars(&vars, &exclusion, trans);

    for (auto &var : vars) {
        std::vector<const VariableValue *> e;
        if (!var) {
            continue;
        }
        var->evaluate(trans, this, &e);
        for (const VariableValue *v : e) {
            const std::string &value = v->getValue();
            const std::string &key = v->getKeyWithCollection();

            if (exclusion.contains(v) ||
                std::find_if(trans->m_ruleRemoveTargetById.begin(),
                    trans->m_ruleRemoveTargetById.end(),
                    [&, v, this](const auto &m) -> bool {
                        return m.first == m_ruleId
                            && VariableMonkeyResolution::compCaseless(
                                m.second, v->getKeyWithCollection());
                    }) != trans->m_ruleRemoveTargetById.end()
            ) {
                delete v;
                v = nullptr;
                continue;
            }
            if (exclusion.contains(v) ||
                std::find_if(trans->m_ruleRemoveTargetByTag.begin(),
                    trans->m_ruleRemoveTargetByTag.end(),
                    [&, v, trans, this](const auto &m) -> bool {
                        return containsTag(m.first, trans)
                            && VariableMonkeyResolution::compCaseless(
                                m.second, v->getKeyWithCollection());
                    }) != trans->m_ruleRemoveTargetByTag.end()
            ) {
                delete v;
                v = nullptr;
                continue;
            }

            TransformationResults values;

            executeTransformations(trans, value, values);

            for (const auto &valueTemp : values) {
                const auto &valueAfterTrans = valueTemp.first;

                const bool ret = executeOperatorAt(trans, key, valueAfterTrans, ruleMessage);

                if (ret == true) {
                    ruleMessage.m_match = m_operator->resolveMatchMessage(trans,
                        key, value);
                    for (const auto &i : v->getOrigin()) {
                        operators::Operator::appendReference(ruleMessage,
                            i.toText());
                    }

                    operators::Operator::appendReference(ruleMessage,
                        *valueTemp.second);
                    updateMatchedVars(trans, key, valueAfterTrans);
                    executeActionsIndependentOfChainedRuleResult(trans,
                        &containsBlock, ruleMessage);

                    if (logsEachMatch && savesMessages < 0) {
                        savesMessages = savesMessage(trans) ? 1 : 0;
                    }
                    if (logsEachMatch && savesMessages == 1) {
                        /*
                         * Expand tag, msg and logdata now, while MATCHED_VAR
                         * and the captures still belong to this match.
                         */
                        bool hasData = false;
                        bool hasMessage = false;
                        expandMatchMetadata(trans, ruleMessage, &hasData,
                            &hasMessage);
                        keptMatches.push_back(takeMatch(ruleMessage, hasData,
                            hasMessage));
                    } else if (logsEachMatch && !isChained()) {
                        /*
                         * Nothing of this rule is logged (nolog): keep only
                         * the match and reference of the last match, which
                         * go on as the rule's own message.
                         */
                        keptMatches.clear();
                        keptMatches.push_back(takeMatch(ruleMessage, false,
                            false));
                    }

                    globalRet = true;
                }
            }
            delete v;
            v = NULL;
        }
        e.clear();
        e.reserve(4);
    }

    if (globalRet == false) {
        ms_dbg_a(trans, 4, "Rule returned 0.");
        goto end_clean;
    }
    ms_dbg_a(trans, 4, "Rule returned 1.");

    if (logsEachMatch && !isChained()) {
        /*
         * The last match goes on as the rule's own message. Its tags, msg
         * and logdata are expanded again by executeActionsAfterFullMatch().
         */
        ruleMessage.m_match = std::move(keptMatches.back().match);
        ruleMessage.m_reference = std::move(keptMatches.back().reference);
        keptMatches.pop_back();
    }

    if (this->isChained() == false) {
        goto end_exec;
    }

    /* FIXME: this check should happens on the parser. */
    if (this->m_chainedRuleChild == nullptr) {
        ms_dbg_a(trans, 4, "Rule is marked as chained but there " \
            "isn't a subsequent rule.");
        goto end_clean;
    }

    ms_dbg_a(trans, 4, "Executing chained rule.");
    recursiveGlobalRet = m_chainedRuleChild->evaluate(trans, ruleMessage);

    if (recursiveGlobalRet == true) {
        goto end_exec;
    }

end_clean:
    return false;

end_exec:
    const size_t tagsBeforeRuleActions = ruleMessage.m_tags.size();
    executeActionsAfterFullMatch(trans, containsBlock, ruleMessage);

    /*
     * The kept matches take everything the rule's actions set from the
     * rule's message, and only describe their own match. A msg or logdata
     * that only a chained rule has stays as the chain set it. Each kept
     * match keeps the tags the message had before the rule's own actions
     * ran, which are those of any chained rule, and takes its own tags
     * instead of the ones executeActionsAfterFullMatch() expanded for the
     * last match. The disruptive action ran once, for the rule's message, so
     * the kept matches are logged as warnings.
     */
    for (auto &kept : keptMatches) {
        RuleMessage m(ruleMessage);
        m.m_match = std::move(kept.match);
        m.m_reference = std::move(kept.reference);
        m.m_tags.resize(tagsBeforeRuleActions);
        m.m_tags.splice(m.m_tags.end(), kept.tags);
        if (kept.hasData) {
            m.m_data = std::move(kept.data);
        }
        if (kept.hasMessage) {
            m.m_message = std::move(kept.message);
        }
        m.m_isDisruptive = false;
        performLogging(trans, m, true, true);
    }

    /* last rule in the chain. */
    performLogging(trans, ruleMessage, true, true);
    return true;
}


const std::string& RuleWithOperator::getOperatorName() const { return m_operator->m_op; }


}  // namespace modsecurity
