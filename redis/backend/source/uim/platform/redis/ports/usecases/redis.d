/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the service plan catalog, the service instances, their
/// bindings, access rules, backups and cache entries, and the housekeeping.
module uim.platform.redis.ports.usecases.redis;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

interface IManagePlans : IManageResource!(ServicePlan, ServicePlanId, PlanInput) {
  /// available | deprecated (Configure).
  ServicePlan setStatus(TenantId t, ServicePlanId id, string status, const Caller caller);
}

interface IManageInstances : IManageResource!(ServiceInstance, ServiceInstanceId, InstanceInput) {
  /// Along the status network: start / stop / finish an operation (Operate),
  /// deprovision (deleting: Provision). message: the new status message ("" keeps it).
  ServiceInstance setStatus(TenantId t, ServiceInstanceId id, string status, string message, const Caller caller);
  /// Remove every key of a running instance (FLUSHALL, Provision).
  FlushResult flush(TenantId t, ServiceInstanceId id, const Caller caller);
}

interface IManageBindings : IManageResource!(ServiceBinding, ServiceBindingId, BindingInput) {
  /// The connection data with the password (Operate).
  BindingCredentials credentials(TenantId t, ServiceBindingId id, const Caller caller);
  /// A new password for an active binding (Operate); returns the new credentials.
  BindingCredentials rotate(TenantId t, ServiceBindingId id, const Caller caller);
  /// Withdraw the access of the binding (Operate).
  ServiceBinding revoke(TenantId t, ServiceBindingId id, const Caller caller);
}

interface IManageAccessRules : IManageResource!(AccessRule, AccessRuleId, AccessRuleInput) {
  /// Would a client from the address reach the instance (Read)?
  AccessDecision check(TenantId t, ServiceInstanceId instance, string address, const Caller caller);
}

interface IManageBackups : IManageResource!(Backup, BackupId, BackupInput) {
  /// running | completed | failed (Operate); the housekeeping takes requested backups.
  Backup setStatus(TenantId t, BackupId id, string status, string message, const Caller caller);
  /// Restore a completed backup into its running instance (Operate): the
  /// keys of the instance are replaced by the keys of the snapshot.
  Backup restore(TenantId t, BackupId id, const Caller caller);
}

interface IManageCacheEntries : IManageResource!(CacheEntry, CacheEntryId, CacheEntryInput) {
  /// GET of a key (Operate): counts a hit (entry and instance) or a miss
  /// (instance; then notFound).
  CacheEntry lookup(TenantId t, ServiceInstanceId instance, string key, const Caller caller);
}

/// Periodic work of a tenant (the broker side of the asynchronous operations).
interface IHousekeeping {
  /// Finish pending instance operations, take requested and scheduled
  /// backups, expire keys and backups, remove instances deleted longer than
  /// the retention ago and purge the audit log beyond its retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
