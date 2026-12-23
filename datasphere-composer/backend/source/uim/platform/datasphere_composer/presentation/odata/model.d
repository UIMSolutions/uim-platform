/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API
/// and the CLI.
///
/// Entity set scopes (read / write): providers, data products, rules,
/// source configurations, mappings and records Read / Configure; customer
/// profiles and runs Read / Configure (delete only; runs are created by the
/// action StartRun, which needs Compose); users, roles, the audit log and
/// the tenants Admin. Passwords are write-only; computed values are marked
/// as such. JSON documents are texts, times Edm.DateTimeOffset.
module uim.platform.datasphere_composer.presentation.odata.model;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.datasphere.composer";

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

ODataServiceModel composerModel() {
  auto m = new ODataServiceModel(odataNamespace, "ComposerService", "Datasphere Data Composer");
  // ── composition model ───────────────────────────────────────────────────
  audited(m.entitySet("Providers", "Provider")
      .property("id", Edm.string_, "ID", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("status", Edm.string_, "Status")
      .property("systemType", Edm.string_, "System Type")
      .property("connectionUrl", Edm.string_, "Connection URL")
      .property("region", Edm.string_, "Region")
      .property("dataProductCount", Edm.int32, "Data Products")
      .computed("dataProductCount"))
    .writable()
    .titled("Data Provider", "Data Providers", "name", "description")
    .columns("name", "systemType", "status", "region", "dataProductCount")
    .filters("systemType", "status", "region")
    .scopes(readScope, configureScope);
  audited(m.entitySet("Products", "Product")
      .property("id", Edm.string_, "ID", false)
      .property("providerId", Edm.string_, "Data Provider")
      .property("providerName", Edm.string_, "Provider Name")
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("status", Edm.string_, "Status")
      .property("namespace", Edm.string_, "Namespace")
      .property("schemaVersion", Edm.string_, "Schema Version")
      .property("schema", Edm.string_, "Schema (JSON)")
      .property("enabled", Edm.boolean, "Enabled")
      .property("attributeCount", Edm.int32, "Attributes")
      .property("recordCount", Edm.int32, "Records")
      .property("configId", Edm.string_, "Source Configuration")
      .computed("providerName", "attributeCount", "recordCount", "configId"))
    .writable()
    .titled("Data Product", "Data Products", "name", "namespace")
    .columns("name", "providerName", "status", "enabled", "attributeCount", "recordCount")
    .filters("providerId", "status", "enabled")
    .scopes(readScope, configureScope);
  audited(listed(m.entitySet("Rules", "Rule")
      .property("id", Edm.string_, "ID", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("priority", Edm.int32, "Priority")
      .property("model", Edm.string_, "Model"), "identifierAttributes", "Identifier Attributes")
      .property("unique", Edm.boolean, "Unique")
      .property("triggerMerge", Edm.boolean, "Trigger Merge")
      .property("preventMerge", Edm.boolean, "Prevent Merge")
      .property("active", Edm.boolean, "Active")
      .property("matchThreshold", Edm.int32, "Match Threshold (%)"))
    .writable()
    .titled("Unification Rule", "Unification Rules", "name", "description")
    .columns("priority", "name", "model", "identifierAttributesText", "triggerMerge", "preventMerge", "active")
    .filters("model", "active", "triggerMerge", "preventMerge")
    .scopes(readScope, configureScope);
  audited(listed(m.entitySet("Configs", "Config")
      .property("id", Edm.string_, "ID", false)
      .property("name", Edm.string_, "Name")
      .property("dataProductId", Edm.string_, "Data Product")
      .property("dataProductName", Edm.string_, "Data Product Name")
      .property("providerId", Edm.string_, "Data Provider")
      .property("qualityRank", Edm.string_, "Quality Rank")
      .property("timestampFormat", Edm.string_, "Timestamp Format")
      .property("timestampField", Edm.string_, "Timestamp Attribute")
      .property("timestampPattern", Edm.string_, "Timestamp Pattern")
      .property("identifierMappings", Edm.string_, "Identifier Mappings (JSON)")
      .property("enabled", Edm.boolean, "Enabled"), "disabledRuleIds", "Disabled Rules")
      .property("mappingCount", Edm.int32, "Mappings")
      .computed("dataProductName", "providerId", "mappingCount"))
    .writable()
    .titled("Source Configuration", "Source Configurations", "name", "dataProductName")
    .columns("name", "dataProductName", "qualityRank", "timestampField", "enabled", "mappingCount")
    .filters("dataProductId", "providerId", "qualityRank", "enabled")
    .scopes(readScope, configureScope);
  audited(m.entitySet("Mappings", "Mapping")
      .property("id", Edm.string_, "ID", false)
      .property("configId", Edm.string_, "Source Configuration")
      .property("sourceAttributeName", Edm.string_, "Source Attribute")
      .property("sourceDataType", Edm.string_, "Source Data Type")
      .property("targetAttributeName", Edm.string_, "Target Attribute")
      .property("targetDataType", Edm.string_, "Target Data Type")
      .property("transformation", Edm.string_, "Transformation")
      .property("transformationParameter", Edm.string_, "Parameter")
      .property("delimiter", Edm.string_, "Delimiter")
      .property("sortOrder", Edm.int32, "Order")
      .property("active", Edm.boolean, "Active")
      .property("name", Edm.string_, "Mapping")
      .computed("name"))
    .writable()
    .titled("Attribute Mapping", "Attribute Mappings", "name", "transformation")
    .columns("sortOrder", "sourceAttributeName", "targetAttributeName", "transformation", "active")
    .filters("configId", "targetAttributeName", "transformation", "active")
    .scopes(readScope, configureScope);
  audited(m.entitySet("Records", "Record")
      .property("id", Edm.string_, "ID", false)
      .property("dataProductId", Edm.string_, "Data Product")
      .property("externalId", Edm.string_, "External ID")
      .property("attributes", Edm.string_, "Attributes (JSON)"))
    .writable()
    .titled("Source Record", "Source Records", "externalId", "dataProductId")
    .columns("externalId", "dataProductId", "createdAt")
    .filters("dataProductId", "externalId")
    .scopes(readScope, configureScope);
  // ── results ─────────────────────────────────────────────────────────────
  audited(listed(listed(m.entitySet("Profiles", "Profile")
      .property("id", Edm.string_, "ID", false)
      .property("name", Edm.string_, "Name")
      .property("externalId", Edm.string_, "External ID")
      .property("firstName", Edm.string_, "First Name")
      .property("lastName", Edm.string_, "Last Name")
      .property("fullName", Edm.string_, "Full Name")
      .property("email", Edm.string_, "E-Mail")
      .property("phone", Edm.string_, "Phone")
      .property("street", Edm.string_, "Street")
      .property("city", Edm.string_, "City")
      .property("postalCode", Edm.string_, "Postal Code")
      .property("country", Edm.string_, "Country")
      .property("countryCode", Edm.string_, "Country Code")
      .property("birthDate", Edm.string_, "Birth Date")
      .property("company", Edm.string_, "Company"), "sourceProductIds", "Data Products"), "sourceRecordIds", "Records")
      .property("mergedRecords", Edm.int32, "Merged Records")
      .property("runId", Edm.string_, "Run")
      .computed("name"))
    .writable(false, false, true)
    .titled("Customer Profile", "Customer Profiles", "name", "email")
    .columns("name", "email", "phone", "city", "countryCode", "mergedRecords")
    .filters("city", "countryCode", "mergedRecords", "runId")
    .scopes(readScope, configureScope);
  audited(listed(listed(m.entitySet("Runs", "Run")
      .property("id", Edm.string_, "ID", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("status", Edm.string_, "Status")
      .property("startedAt", Edm.dateTimeOffset, "Started")
      .property("finishedAt", Edm.dateTimeOffset, "Finished")
      .property("durationMicros", Edm.int32, "Duration (µs)"), "dataProductIds", "Data Products"), "ruleIds", "Rules")
      .property("totalInputRecords", Edm.int32, "Input Records")
      .property("processedRecords", Edm.int32, "Processed")
      .property("failedRecords", Edm.int32, "Failed")
      .property("createdProfiles", Edm.int32, "Profiles")
      .property("mergedProfiles", Edm.int32, "Merged Profiles")
      .property("matches", Edm.int32, "Matches")
      .property("preventedMerges", Edm.int32, "Prevented Merges")
      .property("mergeRatePercent", Edm.int32, "Merge Rate (%)")
      .property("errors", Edm.int32, "Errors")
      .property("warnings", Edm.int32, "Warnings")
      .property("findings", Edm.string_, "Findings (JSON)")
      .property("runLog", Edm.string_, "Log"))
    .writable(false, false, true)
    .titled("Composition Run", "Composition Runs", "name", "status")
    .columns("startedAt", "name", "status", "totalInputRecords", "createdProfiles", "mergedProfiles", "errors", "warnings")
    .filters("status", "createdBy")
    .scopes(readScope, configureScope);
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
      .property("maxDataProducts", Edm.int32, "Max. Data Products")
      .property("maxRunsPerDay", Edm.int32, "Max. Runs per Day")
      .property("maxUsers", Edm.int32, "Max. Users")
      .property("productQuota", Edm.int32, "Data Product Quota")
      .property("runQuota", Edm.int32, "Run Quota")
      .property("userQuota", Edm.int32, "User Quota")
      .property("dataProducts", Edm.int32, "Data Products")
      .property("users", Edm.int32, "Users")
      .computed("productQuota", "runQuota", "userQuota", "dataProducts", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "dataProducts", "users", "adminUser")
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
  stats.titled("Statistics", "Statistics", "tenantId").scopes(readScope, configureScope);

  // ── result types ────────────────────────────────────────────────────────
  m.complexType("CheckResult").property("valid", Edm.boolean, "Runnable").property("errors", Edm.int32, "Errors")
    .property("warnings", Edm.int32, "Warnings").property("findings", Edm.string_, "Findings (JSON)");
  m.complexType("PurgeResult").property("entries", Edm.int32, "Entries");
  m.complexType("IngestResult").property("records", Edm.int32, "Records");
  auto housekeeping = m.complexType("HousekeepingResult");
  foreach (name; housekeepingResultNames)
    housekeeping.property(name, Edm.int32);
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);
  // ── actions ─────────────────────────────────────────────────────────────
  m.action("CheckComposition", "CheckResult").parameter("dataProductIds").labelled("Check").requires(readScope);
  m.action("StartRun", "Run").parameter("name").parameter("description").parameter("dataProductIds")
    .labelled("Start Run").requires(composeScope);
  m.action("IngestRecords", "IngestResult").parameter("dataProductId", Edm.string_, false).parameter("records", Edm.string_, false)
    .parameter("externalIdAttribute").labelled("Ingest Records").requires(configureScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(configureScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(configureScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = ["providers", "dataProducts", "rules", "records", "profiles"];
enum string[] housekeepingResultNames = ["logEntries", "runs"];

/// "runsLast24h" → "Runs (24 h)", "successRatePercent" → "Success Rate (%)"
string statisticLabel(string name) {
  import std.uni : isUpper, toUpper;

  string suffix;
  foreach (unit, text; ["Last24h": " (24 h)", "Percent": " (%)"])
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

  auto m = composerModel();
  m.validate();
  assert(m.has("Products") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("Products").propertyOf("recordCount").computed && !m.find("Products").propertyOf("schema").computed);
  assert(m.findAction("StartRun").returnEdmType == "uim.datasphere.composer.Run");
  assert(statisticLabel("runsLast24h") == "Runs (24 h)" && statisticLabel("successRatePercent") == "Success Rate (%)");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
