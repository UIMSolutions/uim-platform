/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A responsibility definition binds a context to a rule and/or a team for
/// a scope (global, a region or a site) and a validity period: "from
/// 2026-01-01 the EMEA purchase orders go to the EMEA buyers". Matching
/// definitions are evaluated before the plain rules of the context, the
/// most specific scope first (site, regional, global), then by priority.
module uim.platform.responsibility.domain.entities.responsibility_definition;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

struct ResponsibilityDefinition {
  mixin TenantEntity!ResponsibilityDefinitionId;

  ResponsibilityContextId contextId;
  string name;
  string description;
  ResponsibilityRuleId ruleId; /// optional: the rule to apply
  TeamId teamId; /// optional: the team (replaces the team of the rule)
  DefinitionStatus status = DefinitionStatus.active;
  AssignmentScope scope_ = AssignmentScope.global_;
  string scopeValue; /// region / site the definition applies to
  int priority = 100;
  long validFrom; /// 0 = since ever
  long validTo; /// 0 = open end
  string[] functionIds; /// only members with one of these functions ([] = rule's functions)

  bool isValidAt(long at) const {
    return (validFrom == 0 || validFrom <= at) && (validTo == 0 || at <= validTo);
  }

  bool isExpiredAt(long at) const {
    return validTo != 0 && validTo < at;
  }

  /// Active, valid at the time and its scope matches the object attributes.
  bool appliesTo(Json attributes, long at) const {
    if (status != DefinitionStatus.active || !isValidAt(at))
      return false;
    final switch (scope_) {
    case AssignmentScope.global_:
      return true;
    case AssignmentScope.regional:
      return sameText(attributeText(attributes, regionAttribute), scopeValue);
    case AssignmentScope.site:
      return sameText(attributeText(attributes, siteAttribute), scopeValue);
    }
  }

  /// Site before regional before global.
  int specificity() const {
    final switch (scope_) {
    case AssignmentScope.site:
      return 2;
    case AssignmentScope.regional:
      return 1;
    case AssignmentScope.global_:
      return 0;
    }
  }

  void validate() const {
    requireId(id.value, "definitionId");
    requireId(contextId.value, "contextId");
    requireText(name, "name");
    requireMaxLength(name, 200, "name");
    requireMaxLength(description, 2000, "description");
    requireOptionalId(ruleId.value, "ruleId");
    requireOptionalId(teamId.value, "teamId");
    if (ruleId.isNull && teamId.isNull)
      throw RspException.ruleViolation("rule.definitionTarget");
    requireScope(scope_, scopeValue);
    requireRange(priority, 1, 9999, "priority");
    requireValidity(validFrom, validTo);
    foreach (f; functionIds)
      requireId(f, "functionIds");
  }
}

/// Case insensitive comparison of trimmed texts ("" never matches).
bool sameText(string a, string b) {
  import std.uni : icmp;

  auto x = a.strip;
  return x.length > 0 && icmp(x, b.strip) == 0;
}

///
unittest {
  ResponsibilityDefinition d;
  d.id = ResponsibilityDefinitionId("d1");
  d.contextId = ResponsibilityContextId("po");
  d.name = "EMEA buyers";
  assert(failsWith(RspErrorKind.ruleViolation, () { d.validate(); }), "rule or team");
  d.teamId = TeamId("emea-buyers");
  d.scope_ = AssignmentScope.regional;
  assert(failsWith(RspErrorKind.ruleViolation, () { d.validate(); }), "scope value");
  d.scopeValue = "EMEA";
  d.validate();
  auto emea = Json(["region": Json("emea")]);
  assert(d.appliesTo(emea, 1) && !d.appliesTo(Json(["region": Json("APJ")]), 1) && !d.appliesTo(Json.emptyObject, 1));
  d.validFrom = 10;
  assert(!d.appliesTo(emea, 5) && d.appliesTo(emea, 10) && d.specificity == 1);
}
