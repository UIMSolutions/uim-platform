/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Pure rules of the connectivity model: the state of an instance follows
/// from its endpoints, and bindings resolve to the ready endpoint.
module uim.platform.private_link.domain.services.connectivity;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

/// The state of an instance from the states of its endpoints:
/// suspended wins; any ready endpoint → ready; any endpoint on its way
/// (pending, approved, disconnected) → provisioning; only rejected / failed
/// ones → failed; none → pending.
InstanceStatus deriveInstanceStatus(bool suspended, const PrivateEndpoint[] endpoints) pure {
  if (suspended)
    return InstanceStatus.suspended;
  if (endpoints.length == 0)
    return InstanceStatus.pending;
  if (endpoints.any!(e => e.status == EndpointStatus.ready))
    return InstanceStatus.ready;
  if (endpoints.any!(e => e.status == EndpointStatus.pendingAcceptance || e.status == EndpointStatus.approved
      || e.status == EndpointStatus.disconnected))
    return InstanceStatus.provisioning;
  return InstanceStatus.failed;
}

/// The endpoint the bindings of an instance use: the oldest ready one
/// (stable while it stays ready), else the newest one (for display);
/// PrivateEndpoint.init if there is none.
PrivateEndpoint currentEndpoint(const PrivateEndpoint[] endpoints) {
  PrivateEndpoint newest;
  foreach (e; endpoints) {
    if (e.isReady)
      return e;
    newest = e;
  }
  return newest;
}

/// The ready endpoint of an instance with a complete address, or
/// PrivateEndpoint.init (not reachable).
PrivateEndpoint resolveEndpoint(const ServiceInstance instance, const PrivateEndpoint[] endpoints) {
  if (instance.suspended)
    return PrivateEndpoint.init;
  foreach (e; endpoints)
    if (e.isReady && e.hasAddress)
      return e;
  return PrivateEndpoint.init;
}

///
unittest {
  PrivateEndpoint pending, ready, rejected;
  pending.id = PrivateEndpointId("p");
  ready.id = PrivateEndpointId("r");
  ready.status = EndpointStatus.ready;
  ready.privateIpAddress = "10.0.0.5";
  ready.hostname = "db.privatelink.example.com";
  ready.port = 5432;
  rejected.id = PrivateEndpointId("x");
  rejected.status = EndpointStatus.rejected;
  assert(deriveInstanceStatus(false, []) == InstanceStatus.pending);
  assert(deriveInstanceStatus(false, [rejected, pending]) == InstanceStatus.provisioning);
  assert(deriveInstanceStatus(false, [rejected, pending, ready]) == InstanceStatus.ready);
  assert(deriveInstanceStatus(false, [rejected]) == InstanceStatus.failed);
  assert(deriveInstanceStatus(true, [ready]) == InstanceStatus.suspended);
  assert(currentEndpoint([pending, ready, rejected]).id.value == "r" && currentEndpoint([pending, rejected]).id.value == "x");
  ServiceInstance i;
  assert(resolveEndpoint(i, [pending, ready]).id.value == "r");
  i.suspended = true;
  assert(resolveEndpoint(i, [ready]).isNull, "suspended instances are not reachable");
}
