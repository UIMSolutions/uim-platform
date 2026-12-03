/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The responsibilities (Configure): contexts, rules and definitions.
///
/// The object type of a context is unique. Rules and definitions belong to
/// one context for good; a definition's rule must be of the same context.
/// Referenced teams and functions must exist. A context with rules or
/// definitions and a rule used by definitions cannot be deleted.
module uim.platform.responsibility.application.usecases.configuration;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

class ManageContextsUseCase : ResourceInteractor!(ResponsibilityContext, ResponsibilityContextId, ContextInput),
IManageContexts {
  this(RspRepositories repos, IClock clock, IAuditTrail audit, IRspUnitOfWork unitOfWork, RspPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IRspRepository!(ResponsibilityContext, ResponsibilityContextId) store() {
    return repos.contexts;
  }

  protected override string term() {
    return "context";
  }

  protected override string eventPrefix() {
    return "context";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override ContextInput toInput(const ResponsibilityContext e) {
    return ContextInput(e.name, e.description, e.objectType, e.namespace_, cast(string) e.status);
  }

  protected override void fromInput(TenantId t, ref ResponsibilityContext e, ContextInput i, bool creating,
    const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.objectType = i.objectType.strip;
    e.namespace_ = i.namespace_.strip;
    e.status = parseDomainEnumOr!ContextStatus(i.status, ContextStatus.active, "status");
  }

  protected override void beforeSave(TenantId t, ref ResponsibilityContext e, bool creating, const string[] changed,
    const Caller caller) {
    import std.uni : icmp;

    foreach (o; repos.contexts.findAll(t))
      if (o.id != e.id && icmp(o.objectType, e.objectType) == 0)
        throw RspException.conflict("rule.objectTypeExists", e.objectType);
  }

  protected override Json beforeRemove(TenantId t, const ResponsibilityContext e, const Caller caller) {
    auto used = repos.rules.countByReference(t, "contextId", e.id.value) + repos.definitions.countByReference(t,
      "contextId", e.id.value);
    if (used > 0)
      throw RspException.ruleViolation("rule.contextInUse", e.id.value, used.to!string);
    return Json.emptyObject;
  }
}

class ManageRulesUseCase : ResourceInteractor!(ResponsibilityRule, ResponsibilityRuleId, RuleInput), IManageRules {
  this(RspRepositories repos, IClock clock, IAuditTrail audit, IRspUnitOfWork unitOfWork, RspPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IRspRepository!(ResponsibilityRule, ResponsibilityRuleId) store() {
    return repos.rules;
  }

  protected override string term() {
    return "rule";
  }

  protected override string eventPrefix() {
    return "rule";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override string[] immutableAttributes() {
    return ["contextId"];
  }

  protected override RuleInput toInput(const ResponsibilityRule e) {
    return RuleInput(e.contextId.value, e.name, e.description, cast(string) e.ruleType, cast(string) e.status,
      e.priority, e.teamId.value, e.agents.dup, e.functionIds.dup, e.roles.dup, e.expression, e.maxLevels);
  }

  protected override void fromInput(TenantId t, ref ResponsibilityRule e, RuleInput i, bool creating,
    const Caller caller) {
    e.contextId = contextOf(t, i.contextId).id;
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.ruleType = parseDomainEnumOr!RuleType(i.ruleType, RuleType.teamBased, "ruleType");
    e.status = parseDomainEnumOr!RuleStatus(i.status, RuleStatus.active, "status");
    e.priority = i.priority;
    e.teamId = i.teamId.strip.length ? teamOf(t, i.teamId).id : TeamId.init;
    e.agents = cleanList(i.agents);
    e.functionIds = functionIdsOf(t, i.functionIds);
    e.roles = cleanList(i.roles).map!(r => cast(string) parseDomainEnum!MemberRole(r, "roles")).array;
    e.expression = i.expression.strip;
    e.maxLevels = i.maxLevels;
  }

  protected override Json beforeRemove(TenantId t, const ResponsibilityRule e, const Caller caller) {
    auto definitions = repos.definitions.countByReference(t, "ruleId", e.id.value);
    if (definitions > 0)
      throw RspException.ruleViolation("rule.ruleInUse", e.id.value, definitions.to!string);
    return Json.emptyObject;
  }

  ResponsibilityRule setStatus(TenantId t, ResponsibilityRuleId id, string status, const Caller caller) {
    caller.require(configureScope);
    auto e = get(t, id, caller);
    auto to = parseDomainEnum!RuleStatus(status, "status");
    if (e.status == to)
      return e;
    auto from = e.status;
    e.status = to;
    e.validate();
    stampUpdated(e, caller.user, now);
    repos.rules.save(e);
    emit("rule." ~ (to == RuleStatus.active ? "activated" : to == RuleStatus.inactive ? "deactivated" : "drafted"), t,
      caller.user, id.value, Json(["from": Json(cast(string) from), "to": Json(cast(string) to)]));
    return e;
  }
}

class ManageDefinitionsUseCase : ResourceInteractor!(ResponsibilityDefinition, ResponsibilityDefinitionId,
DefinitionInput), IManageDefinitions {
  this(RspRepositories repos, IClock clock, IAuditTrail audit, IRspUnitOfWork unitOfWork, RspPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IRspRepository!(ResponsibilityDefinition, ResponsibilityDefinitionId) store() {
    return repos.definitions;
  }

  protected override string term() {
    return "definition";
  }

  protected override string eventPrefix() {
    return "definition";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override string[] immutableAttributes() {
    return ["contextId"];
  }

  protected override DefinitionInput toInput(const ResponsibilityDefinition e) {
    return DefinitionInput(e.contextId.value, e.name, e.description, e.ruleId.value, e.teamId.value,
      cast(string) e.status, cast(string) e.scope_, e.scopeValue, e.priority, validityText(e.validFrom),
      validityText(e.validTo, true), e.functionIds.dup);
  }

  protected override void fromInput(TenantId t, ref ResponsibilityDefinition e, DefinitionInput i, bool creating,
    const Caller caller) {
    e.contextId = contextOf(t, i.contextId).id;
    e.name = i.name.strip;
    e.description = i.description.strip;
    if (i.ruleId.strip.length) {
      auto rule = ruleOf(t, i.ruleId);
      if (rule.contextId != e.contextId)
        throw RspException.ruleViolation("rule.otherContext", rule.id.value, rule.contextId.value);
      e.ruleId = rule.id;
    } else
      e.ruleId = ResponsibilityRuleId.init;
    e.teamId = i.teamId.strip.length ? teamOf(t, i.teamId).id : TeamId.init;
    e.status = parseDomainEnumOr!DefinitionStatus(i.status, DefinitionStatus.active, "status");
    e.scope_ = parseDomainEnumOr!AssignmentScope(i.scope_, AssignmentScope.global_, "scope");
    e.scopeValue = e.scope_ == AssignmentScope.global_ ? "" : i.scopeValue.strip;
    e.priority = i.priority;
    e.validFrom = validityTime(i.validFrom, "validFrom");
    e.validTo = validityTime(i.validTo, "validTo", true);
    e.functionIds = functionIdsOf(t, i.functionIds);
  }
}
