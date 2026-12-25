/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API
/// and the CLI.
///
/// Entity set scopes (read / write): plans, instances and everything in them
/// Read / Manage (starting, stopping, backups, maintenance and locks are
/// actions: Operate); users, roles, the audit log and the tenants Admin.
/// "DatabaseUsers" live inside the instances, "Users" are those of this service.
/// Passwords are write-only; computed values are marked as such. Times are
/// Edm.DateTimeOffset.
module uim.platform.postgres.presentation.odata.model;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.postgres";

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

ODataServiceModel postgresModel() {
  auto m = new ODataServiceModel(odataNamespace, "PostgresService", "PostgreSQL Hyperscaler Option");
  // ── PostgreSQL instances and what belongs to them ──────────────────────
  audited(m.entitySet("Plans", "Plan")
      .property("id", Edm.string_, "ID", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("tier", Edm.string_, "Tier")
      .property("memoryGb", Edm.int32, "Memory (GB)")
      .property("storageGb", Edm.int32, "Storage (GB)")
      .property("maxConnections", Edm.int32, "Max. Connections")
      .property("multiAzSupported", Edm.boolean, "Multi-AZ Supported")
      .property("available", Edm.boolean, "Available")
      .property("pricingUnit", Edm.string_, "Pricing Unit")
      .property("instances", Edm.int32, "Instances")
      .computed("instances"))
    .writable()
    .titled("Service Plan", "Service Plans", "name", "description")
    .columns("name", "tier", "memoryGb", "storageGb", "maxConnections", "multiAzSupported", "available", "instances")
    .filters("tier", "available")
    .scopes(readScope, manageScope);
  audited(m.entitySet("Instances", "Instance")
      .property("id", Edm.string_, "ID", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("planId", Edm.string_, "Service Plan")
      .property("hyperscaler", Edm.string_, "Hyperscaler")
      .property("region", Edm.string_, "Region")
      .property("engineVersion", Edm.string_, "Engine Version")
      .property("memoryGb", Edm.int32, "Memory (GB)")
      .property("storageGb", Edm.int32, "Storage (GB)")
      .property("host", Edm.string_, "Host")
      .property("port", Edm.int32, "Port")
      .property("dbName", Edm.string_, "Database")
      .property("sslEnabled", Edm.boolean, "SSL")
      .property("multiAz", Edm.boolean, "Multi-AZ")
      .property("status", Edm.string_, "Status")
      .property("provisionedAt", Edm.dateTimeOffset, "Provisioned At")
      .property("nextStatuses", Edm.string_, "Next States")
      .property("planName", Edm.string_, "Plan Name")
      .property("bindings", Edm.int32, "Bindings")
      .property("databaseUsers", Edm.int32, "Database Users")
      .property("extensions", Edm.int32, "Extensions")
      .property("backupEnabled", Edm.boolean, "Backup")
      .computed("provisionedAt", "nextStatuses", "planName", "bindings", "databaseUsers", "extensions", "backupEnabled"))
    .writable()
    .titled("Service Instance", "Service Instances", "name", "region")
    .columns("name", "planName", "hyperscaler", "region", "engineVersion", "memoryGb", "storageGb", "status", "bindings", "backupEnabled")
    .filters("planId", "hyperscaler", "region", "engineVersion", "status")
    .scopes(readScope, manageScope);
  audited(m.entitySet("Bindings", "Binding")
      .property("id", Edm.string_, "ID", false)
      .property("instanceId", Edm.string_, "Instance")
      .property("appId", Edm.string_, "Application")
      .property("name", Edm.string_, "Name")
      .property("sslMode", Edm.string_, "SSL Mode")
      .property("expiresAt", Edm.dateTimeOffset, "Expires At")
      .property("status", Edm.string_, "Status")
      .property("username", Edm.string_, "Database User")
      .property("nextStatuses", Edm.string_, "Next States")
      .property("instanceName", Edm.string_, "Instance Name")
      .property("host", Edm.string_, "Host")
      .property("port", Edm.int32, "Port")
      .property("dbName", Edm.string_, "Database")
      .property("uri", Edm.string_, "Connection URI")
      .property("expiring", Edm.boolean, "Expires Soon")
      .computed("username", "nextStatuses", "instanceName", "host", "port", "dbName", "uri", "expiring"))
    .writable()
    .titled("Service Binding", "Service Bindings", "name", "appId")
    .columns("name", "appId", "instanceName", "status", "sslMode", "expiresAt")
    .filters("instanceId", "appId", "status")
    .scopes(readScope, manageScope);
  audited(listed(m.entitySet("Configurations", "Configuration")
      .property("id", Edm.string_, "ID", false)
      .property("instanceId", Edm.string_, "Instance"), "auditLogLevels", "Audit Log Levels")
      .property("locale", Edm.string_, "Locale")
      .property("maxConnections", Edm.int32, "Max. Connections")
      .property("workMem", Edm.int32, "Work Memory (KB)")
      .property("sharedBuffersMb", Edm.int32, "Shared Buffers (MB)")
      .property("instanceName", Edm.string_, "Instance Name")
      .computed("instanceName"))
    .writable()
    .titled("Configuration", "Configurations", "instanceName", "locale")
    .columns("instanceName", "maxConnections", "workMem", "sharedBuffersMb", "locale", "auditLogLevelsText")
    .filters("instanceId", "locale")
    .scopes(readScope, manageScope);
  audited(m.entitySet("BackupPolicies", "BackupPolicy")
      .property("id", Edm.string_, "ID", false)
      .property("instanceId", Edm.string_, "Instance")
      .property("retentionPeriod", Edm.int32, "Retention (Days)")
      .property("backupWindow", Edm.string_, "Backup Window (UTC)")
      .property("backupLocation", Edm.string_, "Backup Location")
      .property("status", Edm.string_, "Status")
      .property("lastBackupAt", Edm.dateTimeOffset, "Last Backup")
      .property("nextBackupAt", Edm.dateTimeOffset, "Next Backup")
      .property("lastError", Edm.string_, "Last Error")
      .property("nextStatuses", Edm.string_, "Next States")
      .property("instanceName", Edm.string_, "Instance Name")
      .property("overdue", Edm.boolean, "Overdue")
      .computed("lastBackupAt", "nextBackupAt", "lastError", "nextStatuses", "instanceName", "overdue"))
    .writable()
    .titled("Backup Policy", "Backup Policies", "instanceName", "backupWindow")
    .columns("instanceName", "status", "backupWindow", "retentionPeriod", "lastBackupAt", "nextBackupAt")
    .filters("instanceId", "status")
    .scopes(readScope, manageScope);
  audited(listed(m.entitySet("DatabaseUsers", "DatabaseUser")
      .property("id", Edm.string_, "ID", false)
      .property("instanceId", Edm.string_, "Instance")
      .property("username", Edm.string_, "User Name"), "roles", "Roles")
      .property("status", Edm.string_, "Status")
      .property("nextStatuses", Edm.string_, "Next States")
      .property("instanceName", Edm.string_, "Instance Name")
      .computed("nextStatuses", "instanceName"))
    .writable()
    .titled("Database User", "Database Users", "username", "rolesText")
    .columns("username", "instanceName", "rolesText", "status")
    .filters("instanceId", "status")
    .scopes(readScope, manageScope);
  audited(m.entitySet("Extensions", "Extension")
      .property("id", Edm.string_, "ID", false)
      .property("instanceId", Edm.string_, "Instance")
      .property("extensionName", Edm.string_, "Extension")
      .property("extensionVersion", Edm.string_, "Version")
      .property("schema", Edm.string_, "Schema")
      .property("status", Edm.string_, "Status")
      .property("nextStatuses", Edm.string_, "Next States")
      .property("instanceName", Edm.string_, "Instance Name")
      .computed("nextStatuses", "instanceName"))
    .writable()
    .titled("Extension", "Extensions", "extensionName", "extensionVersion")
    .columns("extensionName", "extensionVersion", "schema", "instanceName", "status")
    .filters("instanceId", "extensionName", "status")
    .scopes(readScope, manageScope);
  audited(m.entitySet("MaintenanceWindows", "MaintenanceWindow")
      .property("id", Edm.string_, "ID", false)
      .property("instanceId", Edm.string_, "Instance")
      .property("dayOfWeek", Edm.string_, "Weekday")
      .property("startHourUtc", Edm.int32, "Start Hour (UTC)")
      .property("durationHours", Edm.int32, "Duration (Hours)")
      .property("autoMinorVersionUpgrade", Edm.boolean, "Automatic Minor Upgrades")
      .property("status", Edm.string_, "Status")
      .property("lastMaintenanceAt", Edm.dateTimeOffset, "Last Maintenance")
      .property("nextMaintenanceAt", Edm.dateTimeOffset, "Next Maintenance")
      .property("nextStatuses", Edm.string_, "Next States")
      .property("instanceName", Edm.string_, "Instance Name")
      .property("upcoming", Edm.boolean, "Within a Day")
      .computed("lastMaintenanceAt", "nextMaintenanceAt", "nextStatuses", "instanceName", "upcoming"))
    .writable()
    .titled("Maintenance Window", "Maintenance Windows", "instanceName", "dayOfWeek")
    .columns("instanceName", "dayOfWeek", "startHourUtc", "durationHours", "status", "nextMaintenanceAt")
    .filters("instanceId", "dayOfWeek", "status")
    .scopes(readScope, manageScope);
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
      .property("maxInstances", Edm.int32, "Max. Instances")
      .property("maxBindings", Edm.int32, "Max. Bindings")
      .property("maxUsers", Edm.int32, "Max. Users")
      .property("instanceQuota", Edm.int32, "Instance Quota")
      .property("bindingQuota", Edm.int32, "Binding Quota")
      .property("userQuota", Edm.int32, "User Quota")
      .property("instances", Edm.int32, "Instances")
      .property("bindings", Edm.int32, "Bindings")
      .property("users", Edm.int32, "Users")
      .computed("instanceQuota", "bindingQuota", "userQuota", "instances", "bindings", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "instances", "bindings", "users", "adminUser")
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
  m.action("ActivateInstance", "Instance").parameter("id", Edm.string_, false).parameter("host").labelled("Activate").requires(manageScope);
  m.action("StartInstance", "Instance").parameter("id", Edm.string_, false).labelled("Start").requires(operateScope);
  m.action("StopInstance", "Instance").parameter("id", Edm.string_, false).labelled("Stop").requires(operateScope);
  m.action("RevokeBinding", "Binding").parameter("id", Edm.string_, false).labelled("Revoke").requires(manageScope);
  m.action("RunBackup", "BackupPolicy").parameter("id", Edm.string_, false).parameter("errorMessage").labelled("Record Backup").requires(operateScope);
  m.action("LockDatabaseUser", "DatabaseUser").parameter("id", Edm.string_, false).labelled("Lock").requires(operateScope);
  m.action("UnlockDatabaseUser", "DatabaseUser").parameter("id", Edm.string_, false).labelled("Unlock").requires(operateScope);
  m.action("EnableExtension", "Extension").parameter("id", Edm.string_, false).labelled("Enable").requires(operateScope);
  m.action("DisableExtension", "Extension").parameter("id", Edm.string_, false).labelled("Disable").requires(operateScope);
  m.action("StartMaintenance", "MaintenanceWindow").parameter("id", Edm.string_, false).labelled("Start Maintenance").requires(operateScope);
  m.action("CompleteMaintenance", "MaintenanceWindow").parameter("id", Edm.string_, false).labelled("Complete Maintenance").requires(operateScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(manageScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(manageScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = ["instances", "bindings", "configurations", "backupPolicies", "databaseUsers", "extensions",
  "maintenanceWindows"];
enum string[] housekeepingResultNames = ["logEntries", "expiredBindings", "removedBindings", "movedWindows"];

/// "changesLast24h" → "Changes (24 h)", "activeInstances" → "Active Instances"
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

  auto m = postgresModel();
  m.validate();
  assert(m.has("Instances") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("Instances").propertyOf("provisionedAt").computed && !m.find("Instances").propertyOf("status").computed);
  assert(m.findAction("RevokeBinding").returnEdmType == "uim.postgres.Binding");
  assert(statisticLabel("changesLast24h") == "Changes (24 h)" && statisticLabel("activeInstances") == "Active Instances");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
