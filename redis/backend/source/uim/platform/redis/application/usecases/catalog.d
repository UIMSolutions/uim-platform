/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The service plan catalog (Configure).
///
/// Codes are unique per tenant. A plan cannot shrink below one of its
/// instances (they must still fit) and cannot be deleted while instances
/// use it; deprecating it keeps the instances but takes no new ones.
module uim.platform.redis.application.usecases.catalog;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

class ManagePlansUseCase : ResourceInteractor!(ServicePlan, PlanId, PlanInput), IManagePlans {
  this(RdsRepositories repos, IClock clock, IAuditTrail audit, IRdsUnitOfWork unitOfWork, RdsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IRdsRepository!(ServicePlan, PlanId) store() {
    return repos.plans;
  }

  protected override string term() {
    return "plan";
  }

  protected override string eventPrefix() {
    return "plan";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override string[] immutableAttributes() {
    return ["status"];
  }

  protected override PlanInput toInput(const ServicePlan e) {
    return PlanInput(e.name, e.description, e.code, cast(string) e.tier, cast(string) e.status, e.hyperscalers.dup,
      e.memoryMb, e.maxConnections, e.maxBindings, e.haSupported, e.persistenceSupported, e.backupRetentionDays);
  }

  protected override void fromInput(TenantId t, ref ServicePlan e, PlanInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.code = i.code.strip.toUpper;
    e.tier = parseDomainEnumOr!PlanTier(i.tier, PlanTier.standard, "tier");
    if (creating)
      e.status = parseDomainEnumOr!PlanStatus(i.status, PlanStatus.available, "status");
    string[] hyperscalers;
    foreach (h; cleanList(i.hyperscalers)) {
      auto value = cast(string) parseDomainEnum!Hyperscaler(h, "hyperscalers");
      if (!hyperscalers.canFind(value))
        hyperscalers ~= value;
    }
    e.hyperscalers = hyperscalers;
    e.memoryMb = i.memoryMb;
    e.maxConnections = i.maxConnections;
    e.maxBindings = i.maxBindings;
    e.haSupported = i.haSupported;
    e.persistenceSupported = i.persistenceSupported;
    e.backupRetentionDays = i.backupRetentionDays;
  }

  protected override void beforeSave(TenantId t, ref ServicePlan e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueCode(repos.plans.findAll(t), e, "plan");
    if (creating)
      return;
    // the instances of the plan must still fit
    foreach (i; repos.instances.findByReference(t, "planId", e.id.value))
      if (!i.isDeleted)
        i.requireWithin(e);
  }

  protected override Json beforeRemove(TenantId t, const ServicePlan e, const Caller caller) {
    auto used = repos.instances.findByReference(t, "planId", e.id.value).count!(i => !i.isDeleted);
    if (used > 0)
      throw RdsException.ruleViolation("rule.planInUse", e.code, used.to!string);
    return Json.emptyObject;
  }

  ServicePlan setStatus(TenantId t, PlanId id, string status, const Caller caller) {
    caller.require(configureScope);
    auto e = get(t, id, caller);
    auto to = parseDomainEnum!PlanStatus(status, "status");
    if (e.status == to)
      return e;
    auto from = e.status;
    e.status = to;
    stampUpdated(e, caller.user, now);
    repos.plans.save(e);
    emit("plan." ~ cast(string) to, t, caller.user, id.value, Json([
        "from": Json(cast(string) from), "to": Json(cast(string) to)
      ]));
    return e;
  }
}
