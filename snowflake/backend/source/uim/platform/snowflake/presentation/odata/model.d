/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API
/// and the CLI.
///
/// Entity set scopes (read / write): accounts and what lives in them Read /
/// Manage (starting, suspending and synchronizing are actions: Operate);
/// provisioning requests Read / Operate (their processing: Manage); users,
/// roles, the audit log and the tenants Admin. "SnowflakeRoles" are the roles
/// inside the accounts, "Roles" those of this service.
/// Passwords are write-only; computed values are marked as such. Times are
/// Edm.DateTimeOffset.
module uim.platform.snowflake.presentation.odata.model;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.snowflake";

/// Audit properties (all computed).
private ODataEntitySetDef audited(ODataEntitySetDef set) {
  return set.property("tenantId", Edm.string_, "Tenant")
    .property("createdAt", Edm.dateTimeOffset, "Created At")
    .property("createdBy", Edm.string_, "Created By")
    .property("updatedAt", Edm.dateTimeOffset, "Changed At")
    .property("updatedBy", Edm.string_, "Changed By")
    .computed("tenantId", "createdAt", "createdBy", "updatedAt", "updatedBy");
}

/// A list valued attribute and its computed text form ("roles" + "rolesText").
private ODataEntitySetDef listed(ODataEntitySetDef set, string name, string label) {
  return set.collection(name, Edm.string_, label).property(name ~ "Text", Edm.string_, label).computed(name ~ "Text");
}

ODataServiceModel snowflakeModel() {
  auto m = new ODataServiceModel(odataNamespace, "SnowflakeService", "Snowflake Connect");
  // ── Snowflake accounts ──────────────────────────────────────────────────
  audited(m.entitySet("Accounts", "Account")
      .property("id", Edm.string_, "ID", false)
      .property("name", Edm.string_, "Name")
      .property("region", Edm.string_, "Region")
      .property("adminEmail", Edm.string_, "Administrator E-Mail")
      .property("adminFirstName", Edm.string_, "Administrator First Name")
      .property("adminLastName", Edm.string_, "Administrator Last Name")
      .property("organizationUrl", Edm.string_, "Organization URL")
      .property("activationUrl", Edm.string_, "Activation URL")
      .property("entitlementSystemId", Edm.string_, "Entitlement System")
      .property("metadata", Edm.string_, "Metadata (JSON)")
      .property("status", Edm.string_, "Status")
      .property("activatedAt", Edm.dateTimeOffset, "Activated At")
      .property("nextStatuses", Edm.string_, "Next States")
      .property("connectors", Edm.int32, "Connectors")
      .property("warehouses", Edm.int32, "Warehouses")
      .property("runningWarehouses", Edm.int32, "Running Warehouses")
      .property("creditsPerHour", Edm.int32, "Credits per Hour")
      .property("databases", Edm.int32, "Databases")
      .property("shares", Edm.int32, "Shares")
      .property("snowflakeRoles", Edm.int32, "Snowflake Roles")
      .computed("activatedAt", "nextStatuses", "connectors", "warehouses", "runningWarehouses", "creditsPerHour", "databases", "shares", "snowflakeRoles"))
    .writable()
    .titled("Account", "Accounts", "name", "region")
    .columns("name", "region", "status", "warehouses", "creditsPerHour", "databases", "shares", "activatedAt")
    .filters("region", "status")
    .scopes(readScope, manageScope);
  audited(m.entitySet("Connectors", "Connector")
      .property("id", Edm.string_, "ID", false)
      .property("accountId", Edm.string_, "Account")
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("invitationLink", Edm.string_, "Invitation Link")
      .property("bdcTenantId", Edm.string_, "BDC Tenant")
      .property("metadata", Edm.string_, "Metadata (JSON)")
      .property("status", Edm.string_, "Status")
      .property("enrolledAt", Edm.dateTimeOffset, "Enrolled At")
      .property("nextStatuses", Edm.string_, "Next States")
      .property("accountName", Edm.string_, "Account Name")
      .property("shares", Edm.int32, "Shares")
      .computed("enrolledAt", "nextStatuses", "accountName", "shares"))
    .writable()
    .titled("Zero-Copy Connector", "Zero-Copy Connectors", "name", "bdcTenantId")
    .columns("name", "accountName", "status", "bdcTenantId", "shares", "enrolledAt")
    .filters("accountId", "status")
    .scopes(readScope, manageScope);
  audited(m.entitySet("Warehouses", "Warehouse")
      .property("id", Edm.string_, "ID", false)
      .property("accountId", Edm.string_, "Account")
      .property("name", Edm.string_, "Name")
      .property("comment", Edm.string_, "Comment")
      .property("size", Edm.string_, "Size")
      .property("autoSuspend", Edm.int32, "Auto Suspend (s)")
      .property("autoResume", Edm.boolean, "Auto Resume")
      .property("metadata", Edm.string_, "Metadata (JSON)")
      .property("status", Edm.string_, "Status")
      .property("nextStatuses", Edm.string_, "Next States")
      .property("accountName", Edm.string_, "Account Name")
      .property("creditsPerHour", Edm.int32, "Credits per Hour")
      .computed("nextStatuses", "accountName", "creditsPerHour"))
    .writable()
    .titled("Warehouse", "Warehouses", "name", "size")
    .columns("name", "accountName", "size", "status", "creditsPerHour", "autoSuspend", "autoResume")
    .filters("accountId", "size", "status")
    .scopes(readScope, manageScope);
  audited(m.entitySet("Databases", "Database")
      .property("id", Edm.string_, "ID", false)
      .property("accountId", Edm.string_, "Account")
      .property("name", Edm.string_, "Name")
      .property("comment", Edm.string_, "Comment")
      .property("retentionDays", Edm.int32, "Retention (Days)")
      .property("metadata", Edm.string_, "Metadata (JSON)")
      .property("status", Edm.string_, "Status")
      .property("droppedAt", Edm.dateTimeOffset, "Dropped At")
      .property("nextStatuses", Edm.string_, "Next States")
      .property("accountName", Edm.string_, "Account Name")
      .property("restorableUntil", Edm.dateTimeOffset, "Restorable Until")
      .computed("droppedAt", "nextStatuses", "accountName", "restorableUntil"))
    .writable()
    .titled("Database", "Databases", "name", "comment")
    .columns("name", "accountName", "status", "retentionDays", "restorableUntil")
    .filters("accountId", "status")
    .scopes(readScope, manageScope);
  audited(m.entitySet("Shares", "Share")
      .property("id", Edm.string_, "ID", false)
      .property("accountId", Edm.string_, "Account")
      .property("connectorId", Edm.string_, "Connector")
      .property("dataProductId", Edm.string_, "Data Product")
      .property("shareName", Edm.string_, "Share")
      .property("comment", Edm.string_, "Comment")
      .property("tableCount", Edm.int32, "Tables")
      .property("metadata", Edm.string_, "Metadata (JSON)")
      .property("status", Edm.string_, "Status")
      .property("sharedAt", Edm.dateTimeOffset, "Shared At")
      .property("lastSyncAt", Edm.dateTimeOffset, "Last Synchronization")
      .property("nextStatuses", Edm.string_, "Next States")
      .property("accountName", Edm.string_, "Account Name")
      .property("connectorName", Edm.string_, "Connector Name")
      .property("stale", Edm.boolean, "Not Synchronized")
      .computed("sharedAt", "lastSyncAt", "nextStatuses", "accountName", "connectorName", "stale"))
    .writable()
    .titled("Data Product Share", "Data Product Shares", "shareName", "dataProductId")
    .columns("shareName", "dataProductId", "accountName", "connectorName", "status", "tableCount", "lastSyncAt")
    .filters("accountId", "connectorId", "status")
    .scopes(readScope, manageScope);
  audited(listed(m.entitySet("SnowflakeRoles", "SnowflakeRole")
      .property("id", Edm.string_, "ID", false)
      .property("accountId", Edm.string_, "Account")
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description"), "privileges", "Privileges")
      .property("active", Edm.boolean, "Active")
      .property("metadata", Edm.string_, "Metadata (JSON)")
      .property("accountName", Edm.string_, "Account Name")
      .computed("accountName"))
    .writable()
    .titled("Snowflake Role", "Snowflake Roles", "name", "privilegesText")
    .columns("name", "accountName", "privilegesText", "active")
    .filters("accountId", "active")
    .scopes(readScope, manageScope);
  audited(m.entitySet("ProvisioningRequests", "ProvisioningRequest")
      .property("id", Edm.string_, "ID", false)
      .property("accountName", Edm.string_, "Account Name")
      .property("region", Edm.string_, "Region")
      .property("adminEmail", Edm.string_, "Administrator E-Mail")
      .property("adminFirstName", Edm.string_, "Administrator First Name")
      .property("adminLastName", Edm.string_, "Administrator Last Name")
      .property("metadata", Edm.string_, "Metadata (JSON)")
      .property("requestedBy", Edm.string_, "Requested By")
      .property("status", Edm.string_, "Status")
      .property("resultAccountId", Edm.string_, "Account")
      .property("errorMessage", Edm.string_, "Error")
      .property("completedAt", Edm.dateTimeOffset, "Completed At")
      .property("nextStatuses", Edm.string_, "Next States")
      .property("resultAccountName", Edm.string_, "Resulting Account")
      .computed("requestedBy", "status", "resultAccountId", "errorMessage", "completedAt", "nextStatuses", "resultAccountName"))
    .writable(true, false, true)
    .titled("Provisioning Request", "Provisioning Requests", "accountName", "region")
    .columns("accountName", "region", "status", "requestedBy", "createdAt", "completedAt")
    .filters("region", "status", "requestedBy")
    .scopes(readScope, operateScope);
  // ── multi tenancy ───────────────────────────────────────────────────────
  audited(m.entitySet("Tenants", "Tenant")
      .property("id", Edm.string_, "Tenant", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("plan", Edm.string_, "Plan")
      .property("status", Edm.string_, "Status")
      .property("adminUser", Edm.string_, "Administrator")
      .property("adminPassword", Edm.string_, "Administrator Password")
      .property("contactEmail", Edm.string_, "Contact E-Mail")
      .property("maxAccounts", Edm.int32, "Max. Accounts")
      .property("maxWarehouses", Edm.int32, "Max. Warehouses")
      .property("maxUsers", Edm.int32, "Max. Users")
      .property("accountQuota", Edm.int32, "Account Quota")
      .property("warehouseQuota", Edm.int32, "Warehouse Quota")
      .property("userQuota", Edm.int32, "User Quota")
      .property("accounts", Edm.int32, "Accounts")
      .property("warehouses", Edm.int32, "Warehouses")
      .property("users", Edm.int32, "Users")
      .computed("accountQuota", "warehouseQuota", "userQuota", "accounts", "warehouses", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "accounts", "warehouses", "users", "adminUser")
    .filters("plan", "status")
    .scopes(adminScope, adminScope);
  // ── identity and access management ──────────────────────────────────────
  audited(listed(listed(m.entitySet("Users", "User")
      .property("id", Edm.string_, "User", false)
      .property("displayName", Edm.string_, "Name")
      .property("email", Edm.string_, "E-Mail")
      .property("language", Edm.string_, "Language")
      .property("password", Edm.string_, "Password"), "roles", "Roles"), "scopes", "Scopes")
      .property("locked", Edm.boolean, "Locked")
      .property("temporarilyLocked", Edm.boolean, "Temporarily Locked")
      .property("failedLogins", Edm.int32, "Failed Logins")
      .property("lastLoginAt", Edm.dateTimeOffset, "Last Login")
      .computed("scopes", "temporarilyLocked", "failedLogins", "lastLoginAt"))
    .writable()
    .titled("User", "Users", "id", "displayName")
    .columns("id", "displayName", "email", "rolesText", "language", "locked", "lastLoginAt")
    .filters("locked", "language")
    .scopes(adminScope, adminScope);
  audited(listed(m.entitySet("Roles", "Role")
      .property("id", Edm.string_, "Role", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description"), "scopes", "Scopes")
      .property("builtIn", Edm.boolean, "Built-in")
      .property("userCount", Edm.int32, "Users")
      .computed("builtIn", "userCount"))
    .writable()
    .titled("Role", "Roles", "name", "description")
    .columns("id", "name", "scopesText", "builtIn", "userCount")
    .filters("builtIn")
    .scopes(adminScope, adminScope);
  audited(m.entitySet("LogEntries", "LogEntry")
      .property("id", Edm.string_, "Entry", false)
      .property("category", Edm.string_, "Category")
      .property("severity", Edm.string_, "Severity")
      .property("eventType", Edm.string_, "Event")
      .property("subject", Edm.string_, "Subject")
      .property("actor", Edm.string_, "User")
      .property("message", Edm.string_, "Message")
      .property("details", Edm.string_, "Details"))
    .writable(false, false, false)
    .titled("Log Entry", "Audit Log", "message", "eventType")
    .columns("createdAt", "severity", "category", "eventType", "actor", "message")
    .filters("category", "severity", "eventType", "actor", "subject")
    .scopes(adminScope, adminScope);

  // ── statistics ──────────────────────────────────────────────────────────
  auto stats = m.singletonSet("Statistics", "Statistic").keyed("tenantId")
    .property("tenantId", Edm.string_, "Tenant", false);
  foreach (name; statisticNames)
    stats.property(name, Edm.int32, statisticLabel(name));
  stats.titled("Statistics", "Statistics", "tenantId").scopes(readScope, manageScope);

  // ── result types ────────────────────────────────────────────────────────
  m.complexType("PurgeResult").property("entries", Edm.int32, "Entries");
  auto housekeeping = m.complexType("HousekeepingResult");
  foreach (name; housekeepingResultNames)
    housekeeping.property(name, Edm.int32);
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);
  // ── actions ─────────────────────────────────────────────────────────────
  m.action("ActivateAccount", "Account").parameter("id", Edm.string_, false).parameter("organizationUrl").parameter("activationUrl").labelled("Activate").requires(manageScope);
  m.action("SuspendAccount", "Account").parameter("id", Edm.string_, false).labelled("Suspend").requires(manageScope);
  m.action("EnrollConnector", "Connector").parameter("id", Edm.string_, false).parameter("bdcTenantId").labelled("Enroll").requires(manageScope);
  m.action("RevokeConnector", "Connector").parameter("id", Edm.string_, false).labelled("Revoke").requires(manageScope);
  m.action("StartWarehouse", "Warehouse").parameter("id", Edm.string_, false).labelled("Start").requires(operateScope);
  m.action("SuspendWarehouse", "Warehouse").parameter("id", Edm.string_, false).labelled("Suspend").requires(operateScope);
  m.action("DropDatabase", "Database").parameter("id", Edm.string_, false).labelled("Drop").requires(manageScope);
  m.action("RestoreDatabase", "Database").parameter("id", Edm.string_, false).labelled("Restore").requires(manageScope);
  m.action("SyncShare", "Share").parameter("id", Edm.string_, false).labelled("Synchronize").requires(operateScope);
  m.action("RevokeShare", "Share").parameter("id", Edm.string_, false).labelled("Revoke").requires(manageScope);
  m.action("ProcessRequest", "ProvisioningRequest").parameter("id", Edm.string_, false).labelled("Process").requires(manageScope);
  m.action("CompleteRequest", "ProvisioningRequest").parameter("id", Edm.string_, false).parameter("resultAccountId").labelled("Complete").requires(manageScope);
  m.action("FailRequest", "ProvisioningRequest").parameter("id", Edm.string_, false).parameter("errorMessage").labelled("Fail").requires(manageScope);
  m.action("CancelRequest", "ProvisioningRequest").parameter("id", Edm.string_, false).labelled("Cancel").requires(operateScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(manageScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(manageScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = ["accounts", "connectors", "warehouses", "databases", "shares", "snowflakeRoles", "requests"];
enum string[] housekeepingResultNames = ["logEntries", "databases", "requests"];

/// "completedLast24h" → "Completed (24 h)", "activeShares" → "Active Shares"
string statisticLabel(string name) {
  import std.uni : isUpper, toUpper;

  string suffix;
  foreach (unit, text; ["Last24h": " (24 h)"])
    if (name.endsWith(unit)) {
      name = name[0 .. $ - unit.length];
      suffix = text;
    }
  string label;
  foreach (i, dchar c; name) {
    if (i == 0)
      label ~= toUpper(c);
    else {
      if (isUpper(c))
        label ~= ' ';
      label ~= c;
    }
  }
  return label ~ suffix;
}

///
unittest {
  import std.traits : FieldNameTuple;

  auto m = snowflakeModel();
  m.validate();
  assert(m.has("Accounts") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("Accounts").propertyOf("activatedAt").computed && !m.find("Warehouses").propertyOf("status").computed);
  assert(m.findAction("EnrollConnector").returnEdmType == "uim.snowflake.Connector");
  assert(statisticLabel("completedLast24h") == "Completed (24 h)" && statisticLabel("activeShares") == "Active Shares");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
