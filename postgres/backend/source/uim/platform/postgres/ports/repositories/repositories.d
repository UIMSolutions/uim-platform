/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.postgres.ports.repositories.repositories;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : IPostgresRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : IPostgresRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IPostgresRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IPostgresRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// All repositories (passed to the interactors as one bundle).
struct PostgresRepositories {
  IPostgresRepository!(ServicePlan, ServicePlanId) plans;
  IPostgresRepository!(ServiceInstance, ServiceInstanceId) instances; /// reference their plan ("planId")
  // these reference their instance ("instanceId")
  IPostgresRepository!(ServiceBinding, ServiceBindingId) bindings;
  IPostgresRepository!(Configuration, ConfigurationId) configurations;
  IPostgresRepository!(BackupPolicy, BackupPolicyId) backupPolicies;
  IPostgresRepository!(DatabaseUser, DatabaseUserId) databaseUsers;
  IPostgresRepository!(DatabaseExtension, DatabaseExtensionId) extensions;
  IPostgresRepository!(MaintenanceWindow, MaintenanceWindowId) maintenanceWindows;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
