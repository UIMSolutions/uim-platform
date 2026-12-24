/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.snowflake.ports.repositories.repositories;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : ISnowflakeRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : ISnowflakeRepository!(Role, RoleId) {
}

interface IUserAccountRepository : ISnowflakeRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : ISnowflakeRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// All repositories (passed to the interactors as one bundle).
struct SnowflakeRepositories {
  ISnowflakeRepository!(SnowflakeAccount, SnowflakeAccountId) accounts;
  // these reference their account ("accountId"); shares also their connector ("connectorId")
  ISnowflakeRepository!(ZerocopyConnector, ZerocopyConnectorId) connectors;
  ISnowflakeRepository!(SnowflakeWarehouse, SnowflakeWarehouseId) warehouses;
  ISnowflakeRepository!(SnowflakeDatabase, SnowflakeDatabaseId) databases;
  ISnowflakeRepository!(DataProductShare, DataProductShareId) shares;
  ISnowflakeRepository!(SnowflakeRole, SnowflakeRoleId) snowflakeRoles;
  ISnowflakeRepository!(ProvisioningRequest, ProvisioningRequestId) requests;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
