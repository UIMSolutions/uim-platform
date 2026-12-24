/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Pure rules of the automation model: evaluating rule conditions against a
/// situation, choosing the rule that runs and computing target times.
module uim.platform.situation_automation.domain.services.automation;

import std.uni : icmp;
import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

/// The value of a condition field of a situation: severity, entityId,
/// entityType, name, assignedTo or a member of the context data ("" if
/// missing; numbers and booleans as text).
string conditionFieldValue(const Situation s, string field) @trusted {
  switch (field.strip) {
  case "severity":
    return cast(string) s.severity;
  case "entityId":
    return s.entityId;
  case "entityType":
    return s.entityType;
  case "name":
    return s.name;
  case "assignedTo":
    return s.assignedTo;
  default:
    auto c = s.context();
    auto key = field.strip;
    if (key !in c)
      return "";
    auto v = c[key];
    switch (v.type) {
    case Json.Type.string:
      return v.get!string;
    case Json.Type.int_:
      return v.get!long.to!string;
    case Json.Type.float_:
      return v.get!double.to!string;
    case Json.Type.bool_:
      return v.get!bool ? "true" : "false";
    case Json.Type.null_:
    case Json.Type.undefined:
      return "";
    default:
      return v.toString;
    }
  }
}

/// Compare as numbers if both are numbers, else as text (case insensitive);
/// severities compare by their rank.
private int compareValues(string field, string a, string b) {
  if (field.strip == "severity") {
    auto x = domainEnumOr!SituationSeverity(a, SituationSeverity.low);
    auto y = domainEnumOr!SituationSeverity(b, SituationSeverity.low);
    return severityRank(x) - severityRank(y);
  }
  try {
    auto x = a.strip.to!double, y = b.strip.to!double;
    return x < y ? -1 : x > y ? 1 : 0;
  } catch (Exception) {
    return icmp(a, b);
  }
}

/// Does the situation meet the condition of the rule?
bool ruleMatches(const AutomationRule r, const Situation s) {
  if (r.conditionOperator == ConditionOperator.always)
    return true;
  auto v = conditionFieldValue(s, r.conditionField);
  auto w = r.conditionValue;
  final switch (r.conditionOperator) {
  case ConditionOperator.always:
    return true;
  case ConditionOperator.isEmpty:
    return v.strip.length == 0;
  case ConditionOperator.isNotEmpty:
    return v.strip.length > 0;
  case ConditionOperator.equals:
    return v.length > 0 && compareValues(r.conditionField, v, w) == 0;
  case ConditionOperator.notEquals:
    return compareValues(r.conditionField, v, w) != 0;
  case ConditionOperator.contains:
    return v.toLower.canFind(w.toLower);
  case ConditionOperator.startsWith:
    return v.toLower.startsWith(w.toLower);
  case ConditionOperator.greaterThan:
    return v.length > 0 && compareValues(r.conditionField, v, w) > 0;
  case ConditionOperator.lessThan:
    return v.length > 0 && compareValues(r.conditionField, v, w) < 0;
  case ConditionOperator.greaterOrEqual:
    return v.length > 0 && compareValues(r.conditionField, v, w) >= 0;
  case ConditionOperator.lessOrEqual:
    return v.length > 0 && compareValues(r.conditionField, v, w) <= 0;
  }
}

/// The active rules of the situation's template in evaluation order
/// (priority, then name).
AutomationRule[] evaluationOrder(const AutomationRule[] rules, const Situation s) {
  auto own = rules.filter!(r => r.isActive && r.situationTemplateId == s.situationTemplateId)
    .map!(r => cast(AutomationRule) r).array;
  own.sort!((a, b) => a.priority != b.priority ? a.priority < b.priority : icmp(a.name, b.name) < 0);
  return own;
}

/// The rule that runs for a situation (the first matching active rule whose
/// action is active), or AutomationRule.init.
AutomationRule ruleToRun(const AutomationRule[] rules, const Situation s, scope bool delegate(SituationActionId) @safe actionActive) {
  foreach (r; evaluationOrder(rules, s))
    if (ruleMatches(r, s) && actionActive(r.actionId))
      return r;
  return AutomationRule.init;
}

/// The target time of a situation detected at `detectedAt` (0 = none).
long dueAtFor(long detectedAt, int resolutionHours) pure {
  return resolutionHours > 0 ? plusSeconds(detectedAt, resolutionHours * 3600L) : 0;
}

///
unittest {
  Situation s;
  s.situationTemplateId = SituationTemplateId("t");
  s.severity = SituationSeverity.high;
  s.entityId = "4500001234";
  s.contextData = `{"delayDays": 2, "supplier": "ACME Corp", "express": true}`;
  AutomationRule r;
  r.situationTemplateId = s.situationTemplateId;
  assert(ruleMatches(r, s), "always");
  r.conditionField = "delayDays";
  r.conditionOperator = ConditionOperator.lessOrEqual;
  r.conditionValue = "3";
  assert(ruleMatches(r, s));
  r.conditionValue = "10";
  r.conditionOperator = ConditionOperator.greaterThan;
  assert(!ruleMatches(r, s), "2 > 10 is false (numbers, not text)");
  r.conditionField = "supplier";
  r.conditionOperator = ConditionOperator.contains;
  r.conditionValue = "acme";
  assert(ruleMatches(r, s));
  r.conditionField = "severity";
  r.conditionOperator = ConditionOperator.greaterOrEqual;
  r.conditionValue = "medium";
  assert(ruleMatches(r, s));
  r.conditionValue = "critical";
  assert(!ruleMatches(r, s));
  r.conditionField = "express";
  r.conditionOperator = ConditionOperator.equals;
  r.conditionValue = "TRUE";
  assert(ruleMatches(r, s));
  r.conditionField = "missing";
  r.conditionOperator = ConditionOperator.isEmpty;
  assert(ruleMatches(r, s));

  AutomationRule a, b, c;
  a.id = AutomationRuleId("a");
  a.name = "late";
  a.priority = 20;
  a.situationTemplateId = s.situationTemplateId;
  a.actionId = SituationActionId("x");
  b = a;
  b.id = AutomationRuleId("b");
  b.priority = 10;
  b.status = RuleStatus.inactive;
  c = a;
  c.id = AutomationRuleId("c");
  c.priority = 30;
  c.situationTemplateId = SituationTemplateId("other");
  assert(evaluationOrder([a, b, c], s).length == 1);
  assert(ruleToRun([c, b, a], s, (SituationActionId id) => true).id.value == "a");
  assert(ruleToRun([a], s, (SituationActionId id) => false).isNull, "inactive actions do not run");
  assert(dueAtFor(0, 0) == 0 && dueAtFor(100, 1) == 100 + 3600 * hnsecsPerSecondL);
}
