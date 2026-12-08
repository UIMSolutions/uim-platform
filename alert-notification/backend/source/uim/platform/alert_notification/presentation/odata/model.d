/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API,
/// the CLI and the GtkD GUI.
///
/// Entity set scopes (read / write): plans Read / Configure, instances and
/// access rules Read / Provision, bindings and backups Read / Operate, cache
/// entries Operate / Operate (data is not visible to Read); users, roles and
/// the audit log Admin. Status changes and operations are actions. Statuses,
/// endpoints, names of referenced objects, usage and counts are computed;
/// binding passwords only come from the credential actions. Expiry dates
/// are texts (an ISO date or timestamp); times are Edm.DateTimeOffset. User
/// passwords are write-only.
module uim.platform.alert_notification.presentation.odata.model;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.alertnotification";

/// Audit properties (all computed).
private ODataEntitySetDef audited(ODataEntitySetDef set) {
  return set.property("tenantId", Edm.string_, "Tenant")
    .property("createdAt", Edm.dateTimeOffset, "Created At")
    .property("createdBy", Edm.string_, "Created By")
    .property("updatedAt", Edm.dateTimeOffset, "Changed At")
    .property("updatedBy", Edm.string_, "Changed By")
    .computed("tenantId", "createdAt", "createdBy", "updatedAt", "updatedBy");
}

/// A list valued attribute and its computed text form ("tags" + "tagsText").
private ODataEntitySetDef listed(ODataEntitySetDef set, string name, string label) {
  return set.collection(name, Edm.string_, label).property(name ~ "Text", Edm.string_, label).computed(name ~ "Text");
}

ODataServiceModel redisModel() {
  auto m = new ODataServiceModel(odataNamespace, "RedisService", "Redis on SAP BTP, Hyperscaler Option");

  // ── catalog ─────────────────────────────────────────────────────────────
  audited(listed(m.entitySet("ServicePlans", "ServicePlan")
      .property("id", Edm.string_, "Plan", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("code", Edm.string_, "Code", false)
      .property("tier", Edm.string_, "Tier")
      .property("status", Edm.string_, "Status"), "hyperscalers", "Hyperscalers")
      .property("memoryMb", Edm.int32, "Memory (MB)")
      .property("maxConnections", Edm.int32, "Max. Connections")
      .property("maxBindings", Edm.int32, "Max. Bindings")
      .property("haSupported", Edm.boolean, "High Availability")
      .property("persistenceSupported", Edm.boolean, "Persistence")
      .property("backupRetentionDays", Edm.int32, "Backup Retention (days)")
      .property("instanceCount", Edm.int32, "Instances")
      .computed("instanceCount")
      .immutableProps("status"))
    .writable()
    .titled("Service Plan", "Service Plans", "name", "code")
    .columns("name", "code", "tier", "status", "memoryMb", "maxConnections", "hyperscalersText", "instanceCount")
    .filters("tier", "status", "code")
    .scopes(readScope, configureScope);
  // ── instances ───────────────────────────────────────────────────────────
  audited(m.entitySet("ServiceInstances", "ServiceInstance")
      .property("id", Edm.string_, "Instance", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("planId", Edm.string_, "Plan", false)
      .property("planName", Edm.string_, "Plan Name")
      .property("hyperscaler", Edm.string_, "Hyperscaler", false)
      .property("region", Edm.string_, "Region", false)
      .property("redisVersion", Edm.string_, "Redis Version")
      .property("status", Edm.string_, "Status")
      .property("statusMessage", Edm.string_, "Status Message")
      .property("memoryMb", Edm.int32, "Memory (MB)")
      .property("maxConnections", Edm.int32, "Max. Connections")
      .property("haEnabled", Edm.boolean, "High Availability")
      .property("tlsEnabled", Edm.boolean, "TLS")
      .property("persistenceMode", Edm.string_, "Persistence")
      .property("maxMemoryPolicy", Edm.string_, "Eviction Policy")
      .property("timeoutSeconds", Edm.int32, "Idle Timeout (s)")
      .property("notifyKeyspaceEvents", Edm.boolean, "Keyspace Events")
      .property("backupEnabled", Edm.boolean, "Scheduled Backups")
      .property("backupIntervalHours", Edm.int32, "Backup Interval (h)")
      .property("backupRetentionDays", Edm.int32, "Backup Retention (days)")
      .property("host", Edm.string_, "Host")
      .property("port", Edm.int32, "Port")
      .property("provisionedAt", Edm.dateTimeOffset, "Provisioned At")
      .property("lastBackupAt", Edm.dateTimeOffset, "Last Backup")
      .property("keyCount", Edm.int32, "Keys")
      .property("usedMemoryKb", Edm.int32, "Used Memory (KB)")
      .property("memoryUsagePercent", Edm.int32, "Memory Usage (%)")
      .property("hits", Edm.int32, "Hits")
      .property("misses", Edm.int32, "Misses")
      .property("hitRatePercent", Edm.int32, "Hit Rate (%)")
      .property("evictedKeys", Edm.int32, "Evicted Keys")
      .property("expiredKeys", Edm.int32, "Expired Keys")
      .property("bindingCount", Edm.int32, "Active Bindings")
      .property("accessRuleCount", Edm.int32, "Access Rules")
      .property("backupCount", Edm.int32, "Backups")
      .computed("planName", "status", "statusMessage", "host", "port", "provisionedAt", "lastBackupAt", "keyCount",
        "usedMemoryKb", "memoryUsagePercent", "hits", "misses", "hitRatePercent", "evictedKeys", "expiredKeys",
        "bindingCount", "accessRuleCount", "backupCount")
      .immutableProps("name", "hyperscaler", "region"))
    .writable()
    .titled("Service Instance", "Service Instances", "name", "description")
    .columns("name", "status", "planName", "hyperscaler", "region", "redisVersion", "memoryMb", "memoryUsagePercent",
      "bindingCount")
    .filters("status", "planId", "hyperscaler", "region", "redisVersion")
    .scopes(readScope, provisionScope);
  // ── connectivity ────────────────────────────────────────────────────────
  audited(m.entitySet("ServiceBindings", "ServiceBinding")
      .property("id", Edm.string_, "Binding", false)
      .property("instanceId", Edm.string_, "Instance", false)
      .property("instanceName", Edm.string_, "Instance Name")
      .property("name", Edm.string_, "Name", false)
      .property("appName", Edm.string_, "Application", false)
      .property("description", Edm.string_, "Description")
      .property("status", Edm.string_, "Status")
      .property("usable", Edm.boolean, "Usable")
      .property("username", Edm.string_, "User Name")
      .property("expiresAt", Edm.string_, "Expires")
      .property("rotatedAt", Edm.dateTimeOffset, "Rotated At")
      .property("revokedAt", Edm.dateTimeOffset, "Revoked At")
      .computed("instanceName", "status", "usable", "username", "rotatedAt", "revokedAt")
      .immutableProps("instanceId", "name"))
    .writable()
    .titled("Service Binding", "Service Bindings", "name", "appName")
    .columns("name", "appName", "instanceName", "status", "usable", "expiresAt", "rotatedAt")
    .filters("instanceId", "status", "usable", "appName")
    .scopes(readScope, operateScope);
  audited(m.entitySet("AccessRules", "AccessRule")
      .property("id", Edm.string_, "Rule", false)
      .property("instanceId", Edm.string_, "Instance", false)
      .property("instanceName", Edm.string_, "Instance Name")
      .property("cidr", Edm.string_, "CIDR Block", false)
      .property("action", Edm.string_, "Action")
      .property("priority", Edm.int32, "Priority")
      .property("description", Edm.string_, "Description")
      .property("status", Edm.string_, "Status")
      .computed("instanceName")
      .immutableProps("instanceId"))
    .writable()
    .titled("Access Rule", "Access Rules", "cidr", "description")
    .columns("instanceName", "priority", "cidr", "action", "status", "description")
    .filters("instanceId", "action", "status")
    .scopes(readScope, provisionScope);
  // ── data ────────────────────────────────────────────────────────────────
  audited(m.entitySet("Backups", "Backup")
      .property("id", Edm.string_, "Backup", false)
      .property("instanceId", Edm.string_, "Instance", false)
      .property("instanceName", Edm.string_, "Instance Name")
      .property("kind", Edm.string_, "Kind")
      .property("status", Edm.string_, "Status")
      .property("description", Edm.string_, "Description")
      .property("message", Edm.string_, "Message")
      .property("sizeKb", Edm.int32, "Size (KB)")
      .property("keyCount", Edm.int32, "Keys")
      .property("completedAt", Edm.dateTimeOffset, "Completed At")
      .property("expiresAt", Edm.dateTimeOffset, "Expires At")
      .property("restoredAt", Edm.dateTimeOffset, "Restored At")
      .computed("instanceName", "kind", "status", "message", "sizeKb", "keyCount", "completedAt", "expiresAt",
        "restoredAt")
      .immutableProps("instanceId"))
    .writable()
    .titled("Backup", "Backups", "createdAt", "instanceName")
    .columns("createdAt", "instanceName", "kind", "status", "keyCount", "sizeKb", "expiresAt")
    .filters("instanceId", "kind", "status")
    .scopes(readScope, operateScope);
  audited(m.entitySet("CacheEntries", "CacheEntry")
      .property("id", Edm.string_, "Entry", false)
      .property("instanceId", Edm.string_, "Instance", false)
      .property("instanceName", Edm.string_, "Instance Name")
      .property("key", Edm.string_, "Key", false)
      .property("entryType", Edm.string_, "Type")
      .property("value", Edm.string_, "Value")
      .property("ttlSeconds", Edm.int32, "TTL (s)")
      .property("expiresAt", Edm.dateTimeOffset, "Expires At")
      .property("remainingSeconds", Edm.int32, "Remaining (s)")
      .property("sizeBytes", Edm.int32, "Size (bytes)")
      .property("hits", Edm.int32, "Hits")
      .property("lastAccessedAt", Edm.dateTimeOffset, "Last Access")
      .computed("instanceName", "expiresAt", "remainingSeconds", "sizeBytes", "hits", "lastAccessedAt")
      .immutableProps("instanceId", "key"))
    .writable()
    .titled("Cache Entry", "Cache Entries", "key", "entryType")
    .columns("instanceName", "key", "entryType", "remainingSeconds", "sizeBytes", "hits")
    .filters("instanceId", "entryType", "key")
    .scopes(operateScope, operateScope);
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
  stats.titled("Statistics", "Statistics", "tenantId").scopes(readScope, configureScope);

  // ── result types ────────────────────────────────────────────────────────
  m.complexType("PurgeResult").property("entries", Edm.int32, "Entries");
  m.complexType("FlushResult").property("entries", Edm.int32, "Entries");
  auto housekeeping = m.complexType("HousekeepingResult");
  foreach (name; housekeepingResultNames)
    housekeeping.property(name, Edm.int32);
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);
  m.complexType("BindingCredentials")
    .property("bindingId", Edm.string_, "Binding")
    .property("instanceId", Edm.string_, "Instance")
    .property("host", Edm.string_, "Host")
    .property("port", Edm.int32, "Port")
    .property("username", Edm.string_, "User Name")
    .property("password", Edm.string_, "Password")
    .property("tls", Edm.boolean, "TLS")
    .property("uri", Edm.string_, "URI");
  m.complexType("AccessDecision")
    .property("instanceId", Edm.string_, "Instance")
    .property("address", Edm.string_, "Address")
    .property("allowed", Edm.boolean, "Allowed")
    .property("ruleId", Edm.string_, "Rule")
    .property("reason", Edm.string_, "Reason");
  // ── actions ─────────────────────────────────────────────────────────────
  m.action("SetPlanStatus", "ServicePlan").parameter("id", Edm.string_, false).parameter("status", Edm.string_, false)
    .labelled("Set Status").requires(configureScope);
  m.action("SetInstanceStatus", "ServiceInstance").parameter("id", Edm.string_, false)
    .parameter("status", Edm.string_, false).parameter("message").labelled("Set Status").requires(operateScope);
  m.action("FlushInstance", "FlushResult").parameter("id", Edm.string_, false).labelled("Flush")
    .requires(provisionScope);
  m.action("ShowBindingCredentials", "BindingCredentials").parameter("id", Edm.string_, false)
    .labelled("Show Credentials").requires(operateScope);
  m.action("RotateBindingCredentials", "BindingCredentials").parameter("id", Edm.string_, false)
    .labelled("Rotate Credentials").requires(operateScope);
  m.action("RevokeBinding", "ServiceBinding").parameter("id", Edm.string_, false).labelled("Revoke")
    .requires(operateScope);
  m.action("CheckAccess", "AccessDecision").parameter("instanceId", Edm.string_, false)
    .parameter("address", Edm.string_, false).labelled("Check Address").requires(readScope);
  m.action("SetBackupStatus", "Backup").parameter("id", Edm.string_, false).parameter("status", Edm.string_, false)
    .parameter("message").labelled("Set Status").requires(operateScope);
  m.action("RestoreBackup", "Backup").parameter("id", Edm.string_, false).labelled("Restore").requires(operateScope);
  m.action("LookupKey", "CacheEntry").parameter("instanceId", Edm.string_, false).parameter("key", Edm.string_, false)
    .labelled("Get Key").requires(operateScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(configureScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(configureScope);
  return m;
}

/// Members of SeedResult / HousekeepingResult.
enum string[] seedResultNames = ["plans", "instances", "bindings", "accessRules", "backups", "cacheEntries"];
enum string[] housekeepingResultNames = [
    "logEntries", "completedOperations", "backupsTaken", "expiredBackups", "expiredKeys", "removedInstances",
    "removedBindings"
  ];

/// "activeInstances" → "Active Instances", "logEntriesLast24h" → "Log Entries (24 h)",
/// "usedMemoryKb" → "Used Memory (KB)", "hitRatePercent" → "Hit Rate (%)"
string statisticLabel(string name) {
  import std.uni : isUpper, toUpper;

  string suffix;
  foreach (unit, text; ["Last24h": " (24 h)", "Kb": " (KB)", "Mb": " (MB)", "Percent": " (%)"])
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

  auto m = redisModel();
  m.validate();
  assert(m.has("ServiceInstances") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("CacheEntries").propertyOf("key").immutable_ && m.find("ServiceBindings").propertyOf("status").computed);
  assert(!m.find("ServiceBindings").hasProperty("password"), "passwords only come from the credential actions");
  assert(m.findAction("RestoreBackup").returnEdmType == "uim.alertnotification.Backup");
  assert(statisticLabel("logEntriesLast24h") == "Log Entries (24 h)" && statisticLabel("usedMemoryKb") == "Used Memory (KB)");
  assert(statisticLabel("hitRatePercent") == "Hit Rate (%)" && statisticLabel("activeInstances") == "Active Instances");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
