/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the Snowflake resources. Reading needs Read. Creating,
/// changing and deleting needs Manage; the operations of the daily work
/// (warehouses on and off, synchronization, requests) need Operate.
module uim.platform.snowflake.ports.usecases.snowflake;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

/// Accounts: names are unique per tenant; quota of the plan. An account is
/// not deleted while warehouses run or connectors and shares are active in it;
/// everything else in it goes with it.
interface IManageAccounts : IManageResource!(SnowflakeAccount, SnowflakeAccountId, AccountInput) {
  /// → active; the URLs of the activation are optional ("" keeps the stored ones) (Manage).
  SnowflakeAccount activate(TenantId t, SnowflakeAccountId id, string organizationUrl, string activationUrl,
    const Caller caller);
  /// active → suspended; its running warehouses are suspended, too (Manage).
  SnowflakeAccount suspend(TenantId t, SnowflakeAccountId id, const Caller caller);
}

/// Zero-copy connectors. One used by shares cannot be deleted.
interface IManageConnectors : IManageResource!(ZerocopyConnector, ZerocopyConnectorId, ConnectorInput) {
  /// → active with the BDC tenant ("" keeps the stored one); the account must be active (Manage).
  ZerocopyConnector enroll(TenantId t, ZerocopyConnectorId id, string bdcTenantId, const Caller caller);
  /// → revoked; its shares are revoked, too (Manage).
  ZerocopyConnector revoke(TenantId t, ZerocopyConnectorId id, const Caller caller);
}

/// Warehouses; quota of the plan.
interface IManageWarehouses : IManageResource!(SnowflakeWarehouse, SnowflakeWarehouseId, WarehouseInput) {
  /// → started; the account must be active (Operate).
  SnowflakeWarehouse start(TenantId t, SnowflakeWarehouseId id, const Caller caller);
  /// → suspended (Operate).
  SnowflakeWarehouse suspend(TenantId t, SnowflakeWarehouseId id, const Caller caller);
}

/// Databases.
interface IManageDatabases : IManageResource!(SnowflakeDatabase, SnowflakeDatabaseId, DatabaseInput) {
  /// → dropped: it can be restored within its retention (Manage).
  SnowflakeDatabase drop(TenantId t, SnowflakeDatabaseId id, const Caller caller);
  /// dropped → active, within the retention (Manage).
  SnowflakeDatabase restore(TenantId t, SnowflakeDatabaseId id, const Caller caller);
}

/// Data product shares.
interface IManageShares : IManageResource!(DataProductShare, DataProductShareId, ShareInput) {
  /// Record a synchronization: → active; the account (and the connector, if
  /// there is one) must be active (Operate).
  DataProductShare sync(TenantId t, DataProductShareId id, const Caller caller);
  /// → revoked (Manage).
  DataProductShare revoke(TenantId t, DataProductShareId id, const Caller caller);
}

/// The roles inside the accounts (privileges).
interface IManageSnowflakeRoles : IManageResource!(SnowflakeRole, SnowflakeRoleId, SnowflakeRoleInput) {
}

/// Requests for new accounts: created with Operate, processed with Manage;
/// they cannot be changed.
interface IManageRequests : IManageResource!(ProvisioningRequest, ProvisioningRequestId, RequestInput) {
  /// pending | failed → processing (Manage).
  ProvisioningRequest process(TenantId t, ProvisioningRequestId id, const Caller caller);
  /// → completed with the account of the request; "" creates it from the
  /// request (pending, until it is activated) (Manage).
  ProvisioningRequest complete(TenantId t, ProvisioningRequestId id, string accountId, const Caller caller);
  /// → failed with the reason (Manage).
  ProvisioningRequest fail(TenantId t, ProvisioningRequestId id, string errorMessage, const Caller caller);
  /// pending → cancelled (Operate for the own request, else Manage).
  ProvisioningRequest cancel(TenantId t, ProvisioningRequestId id, const Caller caller);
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
  /// Purge the dropped databases beyond their time travel, the finished
  /// provisioning requests and the audit log beyond their retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
