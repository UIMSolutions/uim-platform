/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.alert_notification.ports.repositories.repositories;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

interface IServicePlanRepository : IAnsRepository!(ServicePlan, PlanId) {
}

interface IServiceInstanceRepository : IAnsRepository!(ServiceInstance, InstanceId) {
}

interface IServiceBindingRepository : IAnsRepository!(ServiceBinding, BindingId) {
}

interface IAccessRuleRepository : IAnsRepository!(AccessRule, AccessRuleId) {
}

interface IBackupRepository : IAnsRepository!(Backup, BackupId) {
}

interface ICacheEntryRepository : IAnsRepository!(CacheEntry, CacheEntryId) {
}

interface IRoleRepository : IAnsRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IAnsRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IAnsRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
}

/// All repositories (passed to the interactors as one bundle).
struct AnsRepositories {
  IServicePlanRepository plans;
  IServiceInstanceRepository instances;
  IServiceBindingRepository bindings;
  IAccessRuleRepository accessRules;
  IBackupRepository backups;
  ICacheEntryRepository cacheEntries;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
