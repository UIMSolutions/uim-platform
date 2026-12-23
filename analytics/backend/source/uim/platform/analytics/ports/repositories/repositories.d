/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.analytics.ports.repositories.repositories;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

interface IConnectionRepository : IAnalyticsRepository!(DataConnection, ConnectionId) {
}

/// Assets reference their connection ("connectionId").
interface IAssetRepository : IAnalyticsRepository!(InsightAsset, AssetId) {
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : IAnalyticsRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : IAnalyticsRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IAnalyticsRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IAnalyticsRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// All repositories (passed to the interactors as one bundle).
struct AnalyticsRepositories {
  IConnectionRepository connections;
  IAssetRepository assets;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
