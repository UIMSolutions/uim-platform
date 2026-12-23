/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Private endpoints (IManageEndpoints): the connection request, its
/// approval or rejection by the owner of the IaaS resource and the further
/// states of the network path. Every change recomputes the state of the
/// instance.
module uim.platform.private_link.application.usecases.endpoints;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

/// Members of the input that make up the address handed to bound applications.
private enum string[] addressMembers = ["privateIpAddress", "hostname", "port"];

class ManageEndpointsUseCase : ResourceInteractor!(PrivateEndpoint, PrivateEndpointId, EndpointInput), IManageEndpoints {
  this(PrivateLinkRepositories repos, IClock clock, IAuditTrail audit, IPrivateLinkUnitOfWork unitOfWork, PrivateLinkPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IPrivateLinkRepository!(PrivateEndpoint, PrivateEndpointId) store() {
    return repos.endpoints;
  }

  protected override string term() {
    return "endpoint";
  }

  protected override string eventPrefix() {
    return "endpoint";
  }

  protected override string writeScope() {
    return manageScope;
  }

  protected override string[] immutableAttributes() {
    return ["serviceInstanceId"];
  }

  protected override EndpointInput toInput(const PrivateEndpoint e) {
    return inputOf!EndpointInput(e);
  }

  protected override void fromInput(TenantId t, ref PrivateEndpoint e, EndpointInput i, bool creating, const Caller caller) {
    assignInput(e, i);
    e.hostname = e.hostname.toLower;
    if (!creating)
      return;
    auto instance = instanceOf(t, e.serviceInstanceId.value);
    if (instance.suspended)
      throw PrivateLinkException.ruleViolation("rule.instanceSuspended", instance.name);
    e.iaasProvider = instance.iaasProvider;
    e.region = instance.region;
    e.status = EndpointStatus.pendingAcceptance;
    e.statusChangedAt = now;
  }

  /// The other endpoints of the same instance.
  protected PrivateEndpoint[] siblings(TenantId t, const PrivateEndpoint e) {
    return repos.endpoints.findByReference(t, "serviceInstanceId", e.serviceInstanceId.value).filter!(o => o.id != e.id)
      .array;
  }

  protected override void beforeSave(TenantId t, ref PrivateEndpoint e, bool creating, const string[] changed,
    const Caller caller) {
    auto others = siblings(t, e);
    requireUniqueName(others, e, "endpoint");
    if (creating) {
      auto instance = instanceOf(t, e.serviceInstanceId.value);
      if (instance.plan == ServicePlan.standard && others.length > 0)
        throw PrivateLinkException.ruleViolation("rule.endpointsPerInstance", instance.name, cast(string) instance.plan);
    } else if (changed.any!(f => addressMembers.canFind(f)))
      requireUnbound(t, e);
  }

  protected override void afterCreate(TenantId t, ref PrivateEndpoint e, const Caller caller) {
    refreshInstance(t, e.serviceInstanceId, caller.user);
  }

  protected override Json beforeRemove(TenantId t, const PrivateEndpoint e, const Caller caller) {
    requireUnbound(t, e);
    return Json.emptyObject;
  }

  override void remove(TenantId t, PrivateEndpointId id, const Caller caller) {
    auto e = get(t, id, caller);
    super.remove(t, id, caller);
    batch(() { refreshInstance(t, e.serviceInstanceId, caller.user); });
  }

  PrivateEndpoint approve(ApproveEndpointRequest r) {
    auto e = writable(r.tenantId, PrivateEndpointId(r.id), r.caller);
    requireTransition(e, EndpointStatus.approved);
    if (r.privateIpAddress.strip.length)
      e.privateIpAddress = r.privateIpAddress.strip;
    if (r.hostname.strip.length)
      e.hostname = r.hostname.strip.toLower;
    if (r.port > 0)
      e.port = r.port;
    if (r.providerEndpointId.strip.length)
      e.providerEndpointId = r.providerEndpointId.strip;
    if (!e.hasAddress)
      throw PrivateLinkException.ruleViolation("rule.endpointAddress", e.name);
    e.approvedAt = now;
    return transition(r.tenantId, e, EndpointStatus.approved, r.message, "endpoint.approved", r.caller);
  }

  PrivateEndpoint reject(TenantId t, PrivateEndpointId id, string message, const Caller caller) {
    auto e = writable(t, id, caller);
    requireTransition(e, EndpointStatus.rejected);
    return transition(t, e, EndpointStatus.rejected, message, "endpoint.rejected", caller);
  }

  PrivateEndpoint changeStatus(TenantId t, PrivateEndpointId id, string status, string message, const Caller caller) {
    auto e = writable(t, id, caller);
    auto to = parseDomainEnum!EndpointStatus(status, "status");
    if (to == EndpointStatus.approved)
      return approve(ApproveEndpointRequest(t, Caller(caller.user, caller.scopes.dup, caller.trusted), id.value, "", "", 0, "",
        message));
    requireTransition(e, to);
    if (to == EndpointStatus.ready && !e.hasAddress)
      throw PrivateLinkException.ruleViolation("rule.endpointAddress", e.name);
    if (to == EndpointStatus.pendingAcceptance)
      e.approvedAt = 0;
    return transition(t, e, to, message, to == EndpointStatus.rejected ? "endpoint.rejected" : "endpoint.statusChanged",
      caller);
  }

  // ── helpers ─────────────────────────────────────────────────────────────

  private PrivateEndpoint writable(TenantId t, PrivateEndpointId id, const Caller caller) {
    caller.require(manageScope);
    return get(t, id, caller);
  }

  private static void requireTransition(const PrivateEndpoint e, EndpointStatus to) {
    if (!canTransition(e.status, to))
      throw PrivateLinkException.ruleViolation("rule.endpointTransition", e.name, "@endpointStatus." ~ cast(string) e.status,
        "@endpointStatus." ~ cast(string) to);
  }

  private PrivateEndpoint transition(TenantId t, PrivateEndpoint e, EndpointStatus to, string message, string event,
    const Caller caller) {
    requireMaxLength(message, 1000, "statusMessage");
    auto from = e.status;
    e.status = to;
    e.statusMessage = message.strip;
    e.statusChangedAt = now;
    e.validate();
    stampUpdated(e, caller.user, now);
    batch(() {
      repos.endpoints.save(e);
      refreshInstance(t, e.serviceInstanceId, caller.user);
    });
    auto data = auditData(e);
    data["from"] = cast(string) from;
    data["to"] = cast(string) to;
    emit(event, t, caller.user, e.id.value, data);
    return e;
  }

  /// Active bindings carry the address of the endpoint: it cannot change or go.
  private void requireUnbound(TenantId t, const PrivateEndpoint e) {
    auto bound = repos.bindings.findByReference(t, "privateEndpointId", e.id.value).count!(b => b.isActive);
    if (bound > 0)
      throw PrivateLinkException.ruleViolation("rule.endpointInUse", e.name, bound.to!string);
  }
}
