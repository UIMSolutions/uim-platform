/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A targeting rule of a flag: who gets which variation while the flag is
/// enabled. Rules are evaluated by ascending priority (then creation); the
/// first matching rule wins:
///
///   identifiers  the identifier of the context is one of the identifiers
///   percentage   the identifier falls into the first <percentage> of 100
///                sticky buckets (the same identifier always gets the same
///                bucket of a flag; raising the percentage only adds people)
///   attribute    the attribute of the context compares with the values
///                (equals, in, contains, greaterThan, …)
///
/// A disabled rule is skipped.
module uim.platform.feature_flags.domain.entities.rule;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

/// Most identifiers of a rule.
enum size_t maxIdentifiers = 1000;
/// Most values of an attribute rule.
enum size_t maxRuleValues = 100;

struct Rule {
  mixin TenantEntity!RuleId;

  FlagId flagId;
  InstanceId instanceId; /// of the flag (cascades, search)
  string name;
  string description;
  RuleType ruleType = RuleType.identifiers;
  int priority = 100; /// ascending: 0 first
  bool enabled = true;
  string variation; /// served when the rule matches
  string[] identifiers; /// identifiers rule
  int percentage; /// percentage rule: 0-100
  string attribute; /// attribute rule: the context attribute
  RuleOperator operator_ = RuleOperator.equals;
  string[] values; /// attribute rule: compared values
  long matchedCount;
  long lastMatchedAt;

  void validate() const {
    requireId(id.value, "ruleId");
    requireId(flagId.value, "flagId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 1000, "description");
    requireRange(priority, 0, 9999, "priority");
    requireText(variation, "variation");
    final switch (ruleType) {
    case RuleType.identifiers:
      if (identifiers.length == 0)
        throw FflException.invalid("error.required", "@field.identifiers");
      if (identifiers.length > maxIdentifiers)
        throw FflException.invalid("error.tooManyValues", "@field.identifiers", maxIdentifiers.to!string);
      foreach (i; identifiers)
        requireMaxLength(i, 256, "identifiers");
      break;
    case RuleType.percentage:
      requireRange(percentage, 0, 100, "percentage");
      break;
    case RuleType.attribute:
      requireAttributeName(attribute);
      if (values.length == 0)
        throw FflException.invalid("error.required", "@field.values");
      if (values.length > maxRuleValues)
        throw FflException.invalid("error.tooManyValues", "@field.values", maxRuleValues.to!string);
      if (!isSetOperator(operator_) && values.length > 1)
        throw FflException.invalid("error.singleValue", cast(string) operator_);
      foreach (v; values)
        requireMaxLength(v, 256, "values");
      break;
    }
  }
}

/// "country in DE, AT", "5 % of the identifiers", "3 identifiers" (lists, CLI).
string ruleSummary(const Rule r) {
  immutable string[string] symbols = [
    "equals": "=", "notEquals": "≠", "in": "in", "notIn": "not in", "contains": "contains",
    "startsWith": "starts with", "endsWith": "ends with", "greaterThan": ">", "lessThan": "<"
  ];
  final switch (r.ruleType) {
  case RuleType.identifiers:
    return r.identifiers.length <= 3 ? r.identifiers.join(", ") : r.identifiers[0 .. 3].join(", ") ~ " … (+"
      ~ (r.identifiers.length - 3).to!string ~ ")";
  case RuleType.percentage:
    return r.percentage.to!string ~ " %";
  case RuleType.attribute:
    return r.attribute ~ " " ~ symbols.get(cast(string) r.operator_, cast(string) r.operator_) ~ " " ~ r.values.join(", ");
  }
}

///
unittest {
  Rule r;
  r.id = RuleId("r1");
  r.flagId = FlagId("f1");
  r.name = "Beta testers";
  r.variation = "true";
  assert(failsWith(FflErrorKind.invalid, () { r.validate(); }), "identifiers required");
  r.identifiers = ["ada", "bob"];
  r.validate();
  assert(ruleSummary(r) == "ada, bob");
  r.ruleType = RuleType.percentage;
  r.percentage = 101;
  assert(failsWith(FflErrorKind.invalid, () { r.validate(); }));
  r.percentage = 25;
  r.validate();
  assert(ruleSummary(r) == "25 %");
  r.ruleType = RuleType.attribute;
  r.attribute = "country";
  r.values = ["DE", "AT"];
  assert(failsWith(FflErrorKind.invalid, () { r.validate(); }), "equals takes one value");
  r.operator_ = RuleOperator.in_;
  r.validate();
  assert(ruleSummary(r) == "country in DE, AT");
}
