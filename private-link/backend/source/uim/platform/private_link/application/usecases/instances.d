/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Service instances (IManageInstances): unique names, plan quota, provider
/// and resource fixed after creation, state derived from the endpoints,
/// suspend / resume by operators, resolution of the ready endpoint.
module uim.platform.private_link.application.usecases.instances;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

class ManageInstancesUseCase : ResourceInteractor!(ServiceInstance, ServiceInstanceId, InstanceInput), IManageInstances {
  this(PrivateLinkRepositories repos, IClock clock, IAuditTrail audit, IPrivateLinkUnitOfWork unitOfWork, PrivateLinkPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IPrivateLinkRepository!(ServiceInstance, ServiceInstanceId) store() {
    return repos.instances;
  }

  protected override string term() {
    return "instance";
  }

  protected override string eventPrefix() {
    return "instance";
  }

  protected override string writeScope() {
    return manageScope;
  }

  /// Another provider resource would invalidate every endpoint.
  protected override string[] immutableAttributes() {
    return ["iaasProvider", "resourceId"];
  }

  protected override InstanceInput toInput(const ServiceInstance e) {
    return inputOf!InstanceInput(e);
  }

  protected override void fromInput(TenantId t, ref ServiceInstance e, InstanceInput i, bool creating, const Caller caller) {
    assignInput(e, i);
    e.region = e.region.toLower;
  }

  protected override void beforeSave(TenantId t, ref ServiceInstance e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.instances.findAll(t), e, "instance");
    if (creating) {
      auto q = tenantQuotaOf(t);
      if (TenantQuota.exceeded(q.instances, repos.instances.countAll(t)))
        throw PrivateLinkException.ruleViolation("rule.quotaInstances", t.value, q.instances.to!string);
    } else if (changed.canFind("plan") && e.plan == ServicePlan.standard
      && repos.endpoints.countByReference(t, "serviceInstanceId", e.id.value) > 1)
      throw PrivateLinkException.ruleViolation("rule.endpointsPerInstance", e.name, cast(string) e.plan);
  }

  /// Refused while applications are bound; endpoints and revoked bindings go with it.
  protected override Json beforeRemove(TenantId t, const ServiceInstance e, const Caller caller) {
    auto bindings = repos.bindings.findByReference(t, "serviceInstanceId", e.id.value);
    auto active = bindings.count!(b => b.isActive);
    if (active > 0)
      throw PrivateLinkException.ruleViolation("rule.instanceBound", e.name, active.to!string);
    auto endpoints = repos.endpoints.removeByReference(t, "serviceInstanceId", e.id.value);
    repos.bindings.removeByReference(t, "serviceInstanceId", e.id.value);
    return Json(["endpoints": Json(endpoints), "bindings": Json(bindings.length)]);
  }

  ServiceInstance suspend(TenantId t, ServiceInstanceId id, string reason, const Caller caller) {
    caller.require(manageScope);
    auto i = get(t, id, caller);
    if (i.suspended)
      throw PrivateLinkException.ruleViolation("rule.instanceSuspended", i.name);
    requireMaxLength(reason, 1000, "statusMessage");
    i.suspended = true;
    i.statusMessage = reason.strip;
    return switchState(t, i, "instance.suspended", caller);
  }

  ServiceInstance resume(TenantId t, ServiceInstanceId id, const Caller caller) {
    caller.require(manageScope);
    auto i = get(t, id, caller);
    if (!i.suspended)
      throw PrivateLinkException.ruleViolation("rule.instanceNotSuspended", i.name);
    i.suspended = false;
    i.statusMessage = "";
    return switchState(t, i, "instance.resumed", caller);
  }

  PrivateEndpoint resolve(TenantId t, ServiceInstanceId id, const Caller caller) {
    caller.require(readScope);
    auto i = get(t, id, caller);
    if (i.suspended)
      throw PrivateLinkException.ruleViolation("rule.instanceSuspended", i.name);
    auto e = resolveEndpoint(i, repos.endpoints.findByReference(t, "serviceInstanceId", id.value));
    if (e.isNull)
      throw PrivateLinkException.ruleViolation("rule.instanceNotReady", i.name);
    return e;
  }

  private ServiceInstance switchState(TenantId t, ServiceInstance i, string event, const Caller caller) {
    i.status = deriveInstanceStatus(i.suspended, repos.endpoints.findByReference(t, "serviceInstanceId", i.id.value));
    stampUpdated(i, caller.user, now);
    repos.instances.save(i);
    emit(event, t, caller.user, i.id.value, auditData(i));
    return i;
  }
}
