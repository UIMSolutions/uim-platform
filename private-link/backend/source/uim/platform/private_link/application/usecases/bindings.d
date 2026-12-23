/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Bindings of applications (IManageBindings): an application is bound to a
/// ready, not suspended instance and gets the address of its ready endpoint;
/// revoking keeps the binding for the audit until the housekeeping.
module uim.platform.private_link.application.usecases.bindings;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

class ManageBindingsUseCase : ResourceInteractor!(ServiceBinding, ServiceBindingId, BindingInput), IManageBindings {
  this(PrivateLinkRepositories repos, IClock clock, IAuditTrail audit, IPrivateLinkUnitOfWork unitOfWork, PrivateLinkPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IPrivateLinkRepository!(ServiceBinding, ServiceBindingId) store() {
    return repos.bindings;
  }

  protected override string term() {
    return "binding";
  }

  protected override string eventPrefix() {
    return "binding";
  }

  protected override string writeScope() {
    return bindScope;
  }

  protected override string[] immutableAttributes() {
    return ["serviceInstanceId", "applicationId"];
  }

  protected override BindingInput toInput(const ServiceBinding e) {
    return inputOf!BindingInput(e);
  }

  protected override Json auditData(const ServiceBinding e) {
    return Json(["name": Json(e.name), "serviceInstanceId": Json(e.serviceInstanceId.value),
      "applicationId": Json(e.applicationId)]);
  }

  protected override void fromInput(TenantId t, ref ServiceBinding e, BindingInput i, bool creating, const Caller caller) {
    assignInput(e, i);
    if (e.name.length == 0)
      e.name = e.applicationId;
    if (!creating)
      return;
    auto instance = instanceOf(t, e.serviceInstanceId.value);
    if (instance.suspended)
      throw PrivateLinkException.ruleViolation("rule.instanceSuspended", instance.name);
    auto endpoint = resolveEndpoint(instance, repos.endpoints.findByReference(t, "serviceInstanceId", instance.id.value));
    if (endpoint.isNull)
      throw PrivateLinkException.ruleViolation("rule.instanceNotReady", instance.name);
    e.privateEndpointId = endpoint.id;
    e.hostname = endpoint.hostname;
    e.privateIpAddress = endpoint.privateIpAddress;
    e.port = endpoint.port;
    e.status = BindingStatus.active;
  }

  protected override void beforeSave(TenantId t, ref ServiceBinding e, bool creating, const string[] changed,
    const Caller caller) {
    auto others = repos.bindings.findByReference(t, "serviceInstanceId", e.serviceInstanceId.value)
      .filter!(o => o.id != e.id && o.isActive).array;
    requireUniqueName(others, e, "binding");
    if (!creating)
      return;
    if (others.any!(o => o.applicationId == e.applicationId))
      throw PrivateLinkException.conflict("rule.bindingExists", e.applicationId, instanceOf(t, e.serviceInstanceId.value).name);
    auto q = tenantQuotaOf(t);
    if (TenantQuota.exceeded(q.bindings, repos.bindings.countActive(t)))
      throw PrivateLinkException.ruleViolation("rule.quotaBindings", t.value, q.bindings.to!string);
  }

  ServiceBinding revoke(TenantId t, ServiceBindingId id, const Caller caller) {
    caller.require(bindScope);
    auto b = get(t, id, caller);
    if (!b.isActive)
      throw PrivateLinkException.ruleViolation("rule.bindingRevoked", b.name);
    b.status = BindingStatus.revoked;
    b.revokedAt = now;
    stampUpdated(b, caller.user, now);
    repos.bindings.save(b);
    emit("binding.revoked", t, caller.user, b.id.value, auditData(b));
    return b;
  }
}
