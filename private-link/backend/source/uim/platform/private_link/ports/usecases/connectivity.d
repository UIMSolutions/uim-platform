/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Use cases of the connectivity model and of the platform around it.
///
/// Reading needs Read; binding applications and revoking bindings Bind;
/// maintaining instances and endpoints, the approval workflow and suspending
/// instances Manage. Admin may do everything.
module uim.platform.private_link.ports.usecases.connectivity;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

/// Service instances: names are unique per tenant; quota of the plan. The
/// state is derived from the endpoints. Deleting one is refused while it has
/// active bindings; its endpoints and revoked bindings go with it.
interface IManageInstances : IManageResource!(ServiceInstance, ServiceInstanceId, InstanceInput) {
  /// No new bindings, endpoints are not resolved (Manage).
  ServiceInstance suspend(TenantId t, ServiceInstanceId id, string reason, const Caller caller);
  ServiceInstance resume(TenantId t, ServiceInstanceId id, const Caller caller);
  /// Host name, IP address and port of the ready endpoint (Read); ruleViolation if there is none.
  PrivateEndpoint resolve(TenantId t, ServiceInstanceId id, const Caller caller);
}

/// Private endpoints: requested in state pendingAcceptance, provider and region
/// come from the instance; standard instances have one endpoint.
interface IManageEndpoints : IManageResource!(PrivateEndpoint, PrivateEndpointId, EndpointInput) {
  /// The owner of the IaaS resource accepted the request: address, host name
  /// and port are known (pendingAcceptance → approved).
  PrivateEndpoint approve(ApproveEndpointRequest r);
  /// pendingAcceptance → rejected.
  PrivateEndpoint reject(TenantId t, PrivateEndpointId id, string message, const Caller caller);
  /// Any allowed transition of the state machine (see canTransition).
  PrivateEndpoint changeStatus(TenantId t, PrivateEndpointId id, string status, string message, const Caller caller);
}

/// Bindings: one active binding per application and instance; the instance
/// must be ready. Create and revoke need Bind.
interface IManageBindings : IManageResource!(ServiceBinding, ServiceBindingId, BindingInput) {
  ServiceBinding revoke(TenantId t, ServiceBindingId id, const Caller caller);
}

/// The tenant registry (Admin of the provider tenant). Creating an entry
/// onboards the tenant (built-in roles, its administrator); deleting one
/// offboards it (all its data is removed).
interface IManageTenants : IManageResource!(TenantEntry, TenantEntryId, TenantInput) {
  /// The entry of a tenant (TenantEntry.init if it is not registered).
  TenantEntry entryOf(TenantId t);
  /// Is the tenant usable (not suspended)?
  bool isActive(TenantId t);
  /// The quotas of a tenant (unregistered: unlimited).
  TenantQuota quotaOf(TenantId t);
  /// Active registered tenants (worker).
  string[] activeTenants();
  /// The provider tenant.
  TenantId provider();
}

/// Periodic work of a tenant.
interface IHousekeeping {
  /// Purge revoked bindings and the audit log beyond their retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
