/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An automation rule of a template: when a new situation of the template
/// meets the condition, the rule runs its action — and, with autoResolve,
/// closes the situation without anybody touching it. Active rules are
/// evaluated by priority (lowest number first); the first match runs.
module uim.platform.situation_automation.domain.entities.automation_rule;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

struct AutomationRule {
  mixin TenantEntity!AutomationRuleId;

  SituationTemplateId situationTemplateId;
  SituationActionId actionId;
  string name;
  string description;
  string conditionField; /// severity, entityId, entityType, name or a member of the context data
  ConditionOperator conditionOperator = ConditionOperator.always;
  string conditionValue;
  int priority = 100; /// lower runs first
  bool autoResolve; /// close the situation after the action ran
  RuleStatus status = RuleStatus.active;
  // statistics (computed)
  int executions;
  long lastExecutedAt;

  bool isActive() const {
    return status == RuleStatus.active;
  }

  void validate() const {
    requireId(situationTemplateId.value, "situationTemplateId");
    requireId(actionId.value, "actionId");
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireMaxLength(conditionField, 100, "conditionField");
    requireMaxLength(conditionValue, 1000, "conditionValue");
    requireRange(priority, 0, 10_000, "priority");
    if (conditionOperator != ConditionOperator.always && conditionField.strip.length == 0)
      throw SituationAutomationException.invalid("error.required", "@field.conditionField");
  }
}

///
unittest {
  AutomationRule r;
  r.situationTemplateId = SituationTemplateId("late-delivery");
  r.actionId = SituationActionId("notify");
  r.name = "Small delays";
  r.validate();
  r.conditionOperator = ConditionOperator.lessThan;
  assert(failsWith(SituationAutomationErrorKind.invalid, () { r.validate(); }), "a comparison needs a field");
  r.conditionField = "delayDays";
  r.conditionValue = "3";
  r.validate();
  assert(r.isActive);
}
