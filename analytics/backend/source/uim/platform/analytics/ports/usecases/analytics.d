/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the analytics: data connections, insight assets, the
/// tenant registry and the housekeeping.
module uim.platform.analytics.ports.usecases.analytics;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

/// Data connections (read: Read; write and check: Manage). Names are unique
/// per tenant; connections that assets use cannot be deleted.
interface IManageConnections : IManageResource!(DataConnection, ConnectionId, ConnectionInput) {
  /// Check the configuration and store the outcome (active / error).
  ConnectionCheckResult check(TenantId t, ConnectionId id, const Caller caller, string language = "en");
}

/// Insight assets (read: Read, drafts and private assets only for their
/// creator and administrators; write: Manage). Names are unique per folder.
interface IManageAssets : IManageResource!(InsightAsset, AssetId, AssetInput) {
  /// publish / unpublish (Publish), archive / restore (Manage).
  InsightAsset transition(TenantId t, AssetId id, AssetAction action, const Caller caller);
  /// A new draft with the attributes of the asset ("" name: "<name> (copy)").
  InsightAsset copy(TenantId t, AssetId id, string name, const Caller caller);
  /// The visible assets by kind.
  long[AssetKind] countByKind(TenantId t, const Caller caller);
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
  /// Check the connections that are due and purge the audit log beyond
  /// its retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
