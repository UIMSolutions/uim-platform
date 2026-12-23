/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Values of the connectivity model: service instances, their private
/// endpoints and the bindings of applications.
module uim.platform.private_link.domain.enumerations.connectivity;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

/// IaaS provider hosting the target service.
enum IaasProvider : string {
  azure = "azure",
  aws = "aws",
  gcp = "gcp"
}

/// Service plan of a private link service instance.
enum ServicePlan : string {
  standard = "standard",
  premium = "premium" /// several endpoints per instance, IPv6
}

/// Lifecycle of a service instance — derived from its endpoints, except
/// suspended (set by an operator; no new bindings, endpoints unresolvable).
enum InstanceStatus : string {
  pending = "pending", /// no endpoint yet
  provisioning = "provisioning", /// an endpoint awaits acceptance or activation
  ready = "ready", /// at least one endpoint is ready
  failed = "failed", /// every endpoint failed or was rejected
  suspended = "suspended"
}

/// Connection state of a private endpoint (approval by the owner of the
/// IaaS resource, then activation of the network path).
enum EndpointStatus : string {
  pendingAcceptance = "pendingAcceptance",
  approved = "approved",
  rejected = "rejected",
  ready = "ready",
  disconnected = "disconnected",
  failed = "failed"
}

/// State of the binding of an application.
enum BindingStatus : string {
  active = "active",
  revoked = "revoked"
}

/// May an endpoint go from one state to the other?
///
///   pendingAcceptance → approved | rejected | failed
///   approved          → ready | disconnected | failed
///   ready             → disconnected | failed
///   disconnected      → ready | failed
///   rejected, failed  → pendingAcceptance (request again)
bool canTransition(EndpointStatus from, EndpointStatus to) pure {
  if (from == to)
    return false;
  final switch (from) {
  case EndpointStatus.pendingAcceptance:
    return to == EndpointStatus.approved || to == EndpointStatus.rejected || to == EndpointStatus.failed;
  case EndpointStatus.approved:
    return to == EndpointStatus.ready || to == EndpointStatus.disconnected || to == EndpointStatus.failed;
  case EndpointStatus.ready:
    return to == EndpointStatus.disconnected || to == EndpointStatus.failed;
  case EndpointStatus.disconnected:
    return to == EndpointStatus.ready || to == EndpointStatus.failed;
  case EndpointStatus.rejected:
  case EndpointStatus.failed:
    return to == EndpointStatus.pendingAcceptance;
  }
}

/// An endpoint that needs attention (no traffic, nobody is waiting on it).
bool isBroken(EndpointStatus s) pure {
  return s == EndpointStatus.rejected || s == EndpointStatus.failed || s == EndpointStatus.disconnected;
}

///
unittest {
  assert(canTransition(EndpointStatus.pendingAcceptance, EndpointStatus.approved));
  assert(canTransition(EndpointStatus.approved, EndpointStatus.ready));
  assert(!canTransition(EndpointStatus.pendingAcceptance, EndpointStatus.ready), "approval first");
  assert(!canTransition(EndpointStatus.ready, EndpointStatus.ready));
  assert(canTransition(EndpointStatus.rejected, EndpointStatus.pendingAcceptance));
  assert(isBroken(EndpointStatus.disconnected) && !isBroken(EndpointStatus.approved));
}
