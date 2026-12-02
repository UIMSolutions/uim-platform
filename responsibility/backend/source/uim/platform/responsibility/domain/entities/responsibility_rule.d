/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A responsibility rule of a context: how agents are found (see
/// RuleType and domain.services.determination). Active rules are evaluated
/// by priority (lower first); the first rule that yields agents wins.
module uim.platform.responsibility.domain.entities.responsibility_rule;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

enum int maxRuleAgents = 100;
enum int maxHierarchyLevels = 10;

struct ResponsibilityRule {
  mixin TenantEntity!ResponsibilityRuleId;

  ResponsibilityContextId contextId;
  string name;
  string description;
  RuleType ruleType = RuleType.teamBased;
  RuleStatus status = RuleStatus.active;
  int priority = 100; /// 1 (first) … 9999
  TeamId teamId; /// team of teamBased, hierarchical and (optionally) businessRule rules
  string[] agents; /// users of directAssignment (and of businessRule rules without team)
  string[] functionIds; /// only members with one of these functions ([] = all)
  string[] roles; /// only members with one of these RACI roles ([] = responsible, accountable)
  string expression; /// condition of businessRule rules (see domain.services.expressions)
  int maxLevels = 3; /// hierarchical: parent teams to climb at most

  bool isActive() const {
    return status == RuleStatus.active;
  }

  /// The RACI roles of the agents.
  MemberRole[] agentRoles() const {
    if (roles.length == 0)
      return defaultAgentRoles.dup;
    return roles.map!(r => domainEnumOr!MemberRole(r, MemberRole.responsible)).array;
  }

  void validate() const {
    requireId(id.value, "ruleId");
    requireId(contextId.value, "contextId");
    requireText(name, "name");
    requireMaxLength(name, 200, "name");
    requireMaxLength(description, 2000, "description");
    requireRange(priority, 1, 9999, "priority");
    requireRange(maxLevels, 0, maxHierarchyLevels, "maxLevels");
    requireOptionalId(teamId.value, "teamId");
    if (agents.length > maxRuleAgents)
      throw RspException.invalid("error.tooMany", "@field.agents", maxRuleAgents.to!string);
    foreach (a; agents)
      requireUserRef(a, "agents");
    foreach (f; functionIds)
      requireId(f, "functionIds");
    foreach (r; roles)
      parseDomainEnum!MemberRole(r, "roles");
    requireMaxLength(expression, 4000, "expression");
    final switch (ruleType) {
    case RuleType.directAssignment:
      if (agents.length == 0)
        throw RspException.ruleViolation("rule.ruleNeedsAgents");
      break;
    case RuleType.teamBased:
    case RuleType.hierarchical:
      if (teamId.isNull)
        throw RspException.ruleViolation("rule.ruleNeedsTeam", cast(string) ruleType);
      break;
    case RuleType.businessRule:
      if (expression.strip.length == 0)
        throw RspException.ruleViolation("rule.ruleNeedsExpression");
      if (teamId.isNull && agents.length == 0)
        throw RspException.ruleViolation("rule.ruleNeedsTeam", cast(string) ruleType);
      parseExpression(expression);
      break;
    }
  }
}

///
unittest {
  ResponsibilityRule r;
  r.id = ResponsibilityRuleId("r1");
  r.contextId = ResponsibilityContextId("po");
  r.name = "AP team";
  assert(failsWith(RspErrorKind.ruleViolation, () { r.validate(); }), "team required");
  r.teamId = TeamId("ap");
  r.validate();
  assert(r.agentRoles == [MemberRole.responsible, MemberRole.accountable]);
  r.roles = ["informed"];
  assert(r.agentRoles == [MemberRole.informed]);
  r.roles = ["boss"];
  assert(failsWith(RspErrorKind.invalid, () { r.validate(); }));
  r.roles = null;
  r.ruleType = RuleType.directAssignment;
  assert(failsWith(RspErrorKind.ruleViolation, () { r.validate(); }), "agents required");
  r.agents = ["ada"];
  r.validate();
  r.ruleType = RuleType.businessRule;
  assert(failsWith(RspErrorKind.ruleViolation, () { r.validate(); }), "expression required");
  r.expression = "amount >";
  assert(failsWith(RspErrorKind.invalid, () { r.validate(); }));
  r.expression = "amount > 10000";
  r.validate();
}
