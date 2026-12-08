/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Connectivity: service bindings (Operate) and network access rules
/// (Provision; checking an address: Read).
///
/// A binding needs a running instance and stays within the binding limit
/// of the plan; its name is unique per instance. The service generates the
/// password: it is returned by the credentials and rotate operations only
/// (each one audited), never by lists. A revoked or expired binding cannot
/// be rotated or read. Access rules of an instance have unique CIDR blocks
/// (canonical form, at most 100 per instance).
module uim.platform.redis.application.usecases.connectivity;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

enum size_t maxAccessRulesPerInstance = 100;

class ManageBindingsUseCase : ResourceInteractor!(ServiceBinding, BindingId, BindingInput), IManageBindings {
  protected ISecretGenerator secrets;

  this(RdsRepositories repos, IClock clock, IAuditTrail audit, IRdsUnitOfWork unitOfWork, RdsPolicy policy,
    ISecretGenerator secrets) {
    super(repos, clock, audit, unitOfWork, policy);
    this.secrets = secrets;
  }

  protected override IRdsRepository!(ServiceBinding, BindingId) store() {
    return repos.bindings;
  }

  protected override string term() {
    return "binding";
  }

  protected override string eventPrefix() {
    return "binding";
  }

  protected override string writeScope() {
    return operateScope;
  }

  protected override string[] immutableAttributes() {
    return ["instanceId", "name"];
  }

  protected override BindingInput toInput(const ServiceBinding e) {
    return BindingInput(e.instanceId.value, e.name, e.appName, e.description, validityText(e.expiresAt, true));
  }

  protected override void fromInput(TenantId t, ref ServiceBinding e, BindingInput i, bool creating,
    const Caller caller) {
    e.name = i.name.strip;
    e.appName = i.appName.strip;
    e.description = i.description.strip;
    e.expiresAt = validityTime(i.expiresAt, "expiresAt", true);
    if (e.expiresAt > 0 && e.expiresAt <= now && (creating || e.isUsableAt(now)))
      throw RdsException.ruleViolation("rule.expiryPast");
    if (creating) {
      auto instance = runningInstanceOf(t, i.instanceId);
      e.instanceId = instance.id;
      e.username = e.name;
      e.password = secrets.secret;
      e.rotatedAt = now;
      e.status = BindingStatus.active;
    }
  }

  protected override void beforeSave(TenantId t, ref ServiceBinding e, bool creating, const string[] changed,
    const Caller caller) {
    auto siblings = repos.bindings.findByReference(t, "instanceId", e.instanceId.value);
    requireUniqueName(siblings, e, "binding");
    if (!creating)
      return;
    auto instance = instanceOf(t, e.instanceId.value);
    auto plan = planOf(t, instance.planId.value);
    auto active = siblings.count!(b => b.isUsableAt(now));
    if (active >= plan.maxBindings)
      throw RdsException.ruleViolation("rule.bindingLimit", instance.name, plan.maxBindings.to!string);
  }

  protected override Json beforeRemove(TenantId t, const ServiceBinding e, const Caller caller) {
    return Json(["instanceId": Json(e.instanceId.value)]);
  }

  protected BindingCredentials credentialsOf(TenantId t, const ServiceBinding b) {
    auto instance = instanceOf(t, b.instanceId.value);
    BindingCredentials c;
    c.bindingId = b.id.value;
    c.instanceId = instance.id.value;
    c.host = instance.host;
    c.port = instance.port;
    c.username = b.username;
    c.password = b.password;
    c.tls = instance.tlsEnabled;
    c.uri = redisUri(b.username, b.password, instance.host, instance.port, instance.tlsEnabled);
    return c;
  }

  protected ServiceBinding usable(TenantId t, BindingId id, const Caller caller) {
    auto b = get(t, id, caller);
    if (!b.isUsableAt(now))
      throw RdsException.ruleViolation("rule.bindingNotUsable", b.name, b.status == BindingStatus.revoked
          ? cast(string) BindingStatus.revoked : "expired");
    return b;
  }

  BindingCredentials credentials(TenantId t, BindingId id, const Caller caller) {
    caller.require(operateScope);
    auto b = usable(t, id, caller);
    auto c = credentialsOf(t, b);
    emit("binding.credentialsRead", t, caller.user, id.value, Json(["instanceId": Json(c.instanceId)]));
    return c;
  }

  BindingCredentials rotate(TenantId t, BindingId id, const Caller caller) {
    caller.require(operateScope);
    auto b = usable(t, id, caller);
    auto at = now;
    b.password = secrets.secret;
    b.rotatedAt = at;
    stampUpdated(b, caller.user, at);
    repos.bindings.save(b);
    emit("binding.rotated", t, caller.user, id.value, Json(["instanceId": Json(b.instanceId.value)]));
    return credentialsOf(t, b);
  }

  ServiceBinding revoke(TenantId t, BindingId id, const Caller caller) {
    caller.require(operateScope);
    auto b = get(t, id, caller);
    if (b.status == BindingStatus.revoked)
      return b;
    auto at = now;
    b.status = BindingStatus.revoked;
    b.revokedAt = at;
    stampUpdated(b, caller.user, at);
    repos.bindings.save(b);
    emit("binding.revoked", t, caller.user, id.value, Json(["instanceId": Json(b.instanceId.value)]));
    return b;
  }
}

class ManageAccessRulesUseCase : ResourceInteractor!(AccessRule, AccessRuleId, AccessRuleInput), IManageAccessRules {
  this(RdsRepositories repos, IClock clock, IAuditTrail audit, IRdsUnitOfWork unitOfWork, RdsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IRdsRepository!(AccessRule, AccessRuleId) store() {
    return repos.accessRules;
  }

  protected override string term() {
    return "accessRule";
  }

  protected override string eventPrefix() {
    return "accessRule";
  }

  protected override string writeScope() {
    return provisionScope;
  }

  protected override string[] immutableAttributes() {
    return ["instanceId"];
  }

  protected override AccessRuleInput toInput(const AccessRule e) {
    return AccessRuleInput(e.instanceId.value, e.cidr, cast(string) e.action, e.priority, e.description,
      cast(string) e.status);
  }

  protected override void fromInput(TenantId t, ref AccessRule e, AccessRuleInput i, bool creating,
    const Caller caller) {
    if (creating)
      e.instanceId = liveInstanceOf(t, i.instanceId).id;
    e.cidr = requireCidr(i.cidr);
    e.action = parseDomainEnumOr!AccessAction(i.action, AccessAction.allow, "action");
    e.priority = i.priority;
    e.description = i.description.strip;
    e.status = parseDomainEnumOr!RuleStatus(i.status, RuleStatus.active, "status");
  }

  protected override void beforeSave(TenantId t, ref AccessRule e, bool creating, const string[] changed,
    const Caller caller) {
    auto siblings = repos.accessRules.findByReference(t, "instanceId", e.instanceId.value);
    foreach (o; siblings)
      if (o.id != e.id && o.cidr == e.cidr)
        throw RdsException.conflict("rule.cidrExists", e.cidr, o.id.value);
    if (creating && siblings.length >= maxAccessRulesPerInstance)
      throw RdsException.ruleViolation("rule.tooManyRules", maxAccessRulesPerInstance.to!string);
  }

  AccessDecision check(TenantId t, InstanceId instance, string address, const Caller caller) {
    caller.require(readScope);
    auto i = instanceOf(t, instance.value);
    return decideAccess(repos.accessRules.findByReference(t, "instanceId", i.id.value), address);
  }
}
