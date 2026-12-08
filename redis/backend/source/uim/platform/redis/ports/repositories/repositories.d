/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.redis.ports.repositories.repositories;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

interface IServicePlanRepository : IRdsRepository!(ServicePlan, ServicePlanId) {
}

interface IServiceInstanceRepository : IRdsRepository!(ServiceInstance, ServiceInstanceId) {
}

interface IServiceBindingRepository : IRdsRepository!(ServiceBinding, ServiceBindingId) {
}

interface IAccessRuleRepository : IRdsRepository!(AccessRule, AccessRuleId) {
}

interface IBackupRepository : IRdsRepository!(Backup, BackupId) {
}

interface ICacheEntryRepository : IRdsRepository!(CacheEntry, CacheEntryId) {
}

interface IRoleRepository : IRdsRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IRdsRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IRdsRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
}

/// All repositories (passed to the interactors as one bundle).
struct RdsRepositories {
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
