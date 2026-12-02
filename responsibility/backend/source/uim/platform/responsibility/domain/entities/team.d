/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A team: a named group of members that responsibilities are assigned to.
/// Teams form a hierarchy (parentTeamId) used by hierarchical rules to
/// escalate; the scope (global, regional with e.g. "EMEA", site with e.g.
/// "Walldorf") documents where the team works.
module uim.platform.responsibility.domain.entities.team;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

struct Team {
  mixin TenantEntity!TeamId;

  string name;
  string description;
  TeamTypeId teamTypeId; /// optional
  TeamCategoryId categoryId; /// the category of the type (or set directly without type)
  TeamId parentTeamId; /// optional: escalation target of hierarchical rules
  TeamStatus status = TeamStatus.active;
  AssignmentScope scope_ = AssignmentScope.global_;
  string scopeValue; /// region or site of a regional / site team
  string email; /// shared mailbox of the team

  bool isActive() const {
    return status == TeamStatus.active;
  }

  void validate() const {
    requireId(id.value, "teamId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 2000, "description");
    requireOptionalId(teamTypeId.value, "teamTypeId");
    requireOptionalId(categoryId.value, "categoryId");
    requireOptionalId(parentTeamId.value, "parentTeamId");
    if (parentTeamId == id)
      throw RspException.ruleViolation("rule.teamCycle", id.value, parentTeamId.value);
    requireScope(scope_, scopeValue);
    requireEmail(email);
  }
}

/// A regional or site scope needs its value; a global one has none.
void requireScope(AssignmentScope scope_, string scopeValue) {
  requireMaxLength(scopeValue, 64, "scopeValue");
  if (scope_ != AssignmentScope.global_ && scopeValue.strip.length == 0)
    throw RspException.ruleViolation("rule.scopeValue", cast(string) scope_);
}

///
unittest {
  Team t;
  t.id = TeamId("ap");
  t.name = "Accounts Payable";
  t.validate();
  assert(t.isActive);
  t.scope_ = AssignmentScope.regional;
  assert(failsWith(RspErrorKind.ruleViolation, () { t.validate(); }));
  t.scopeValue = "EMEA";
  t.validate();
  t.parentTeamId = TeamId("ap");
  assert(failsWith(RspErrorKind.ruleViolation, () { t.validate(); }));
}
