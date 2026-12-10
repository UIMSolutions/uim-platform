/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API,
/// the CLI and the GtkD GUI.
///
/// Entity set scopes (read / write): destinations, fragments and
/// certificates Read / Manage; users, roles, the audit log and the tenants
/// Admin. Connection checks and the import (Manage), the lookup and the
/// export (Lookup) are actions. Secrets (passwords, client secrets,
/// certificate contents) are write-only: rows show only whether one is set.
/// Names of referenced objects, usage counts and certificate states are
/// computed. Times are Edm.DateTimeOffset; lists are string collections.
module uim.platform.destination.presentation.odata.model;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.destination";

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

ODataServiceModel destinationModel() {
  auto m = new ODataServiceModel(odataNamespace, "DestinationService", "Destination");
  // ── destinations ────────────────────────────────────────────────────────
  audited(listed(listed(m.entitySet("Destinations", "Destination")
      .property("id", Edm.string_, "Destination", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("destinationType", Edm.string_, "Type")
      .property("url", Edm.string_, "URL")
      .property("proxyType", Edm.string_, "Proxy Type")
      .property("locationId", Edm.string_, "Location ID")
      .property("authentication", Edm.string_, "Authentication")
      .property("user", Edm.string_, "User")
      .property("password", Edm.string_, "Password")
      .property("hasPassword", Edm.boolean, "Password Set")
      .property("clientId", Edm.string_, "Client ID")
      .property("clientSecret", Edm.string_, "Client Secret")
      .property("hasClientSecret", Edm.boolean, "Client Secret Set")
      .property("tokenServiceUrl", Edm.string_, "Token Service URL")
      .property("tokenServiceUser", Edm.string_, "Token Service User")
      .property("tokenServicePassword", Edm.string_, "Token Service Password")
      .property("hasTokenServicePassword", Edm.boolean, "Token Service Password Set")
      .property("keyStoreId", Edm.string_, "Keystore")
      .property("keyStoreName", Edm.string_, "Keystore Name")
      .property("trustStoreId", Edm.string_, "Truststore")
      .property("trustStoreName", Edm.string_, "Truststore Name")
      .property("level", Edm.string_, "Level")
      .property("serviceInstance", Edm.string_, "Service Instance"), "fragments", "Fragments"), "properties",
      "Additional Properties")
      .property("fragmentNames", Edm.string_, "Fragment Names")
      .property("status", Edm.string_, "Status")
      .property("checkStatus", Edm.string_, "Check")
      .property("checkMessage", Edm.string_, "Check Result")
      .property("checkedAt", Edm.dateTimeOffset, "Checked At")
      .property("lookups", Edm.int32, "Lookups")
      .property("lastLookupAt", Edm.dateTimeOffset, "Last Lookup")
      .computed("hasPassword", "hasClientSecret", "hasTokenServicePassword", "keyStoreName", "trustStoreName",
        "fragmentNames", "checkStatus", "checkMessage", "checkedAt", "lookups", "lastLookupAt"))
    .writable()
    .titled("Destination", "Destinations", "name", "url")
    .columns("name", "destinationType", "url", "authentication", "proxyType", "status", "checkStatus", "lookups")
    .filters("destinationType", "authentication", "proxyType", "level", "status", "checkStatus")
    .scopes(readScope, manageScope);
  audited(listed(m.entitySet("Fragments", "Fragment")
      .property("id", Edm.string_, "Fragment", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("url", Edm.string_, "URL")
      .property("proxyType", Edm.string_, "Proxy Type")
      .property("locationId", Edm.string_, "Location ID")
      .property("authentication", Edm.string_, "Authentication")
      .property("user", Edm.string_, "User")
      .property("password", Edm.string_, "Password")
      .property("hasPassword", Edm.boolean, "Password Set")
      .property("clientId", Edm.string_, "Client ID")
      .property("clientSecret", Edm.string_, "Client Secret")
      .property("hasClientSecret", Edm.boolean, "Client Secret Set")
      .property("tokenServiceUrl", Edm.string_, "Token Service URL")
      .property("tokenServiceUser", Edm.string_, "Token Service User")
      .property("tokenServicePassword", Edm.string_, "Token Service Password")
      .property("keyStoreId", Edm.string_, "Keystore")
      .property("trustStoreId", Edm.string_, "Truststore"), "properties", "Additional Properties")
      .property("overrides", Edm.string_, "Overrides")
      .property("destinationCount", Edm.int32, "Destinations")
      .computed("hasPassword", "hasClientSecret", "overrides", "destinationCount"))
    .writable()
    .titled("Fragment", "Destination Fragments", "name", "overrides")
    .columns("name", "description", "overrides", "destinationCount")
    .filters("authentication", "proxyType")
    .scopes(readScope, manageScope);
  audited(m.entitySet("Certificates", "Certificate")
      .property("id", Edm.string_, "Certificate", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("kind", Edm.string_, "Kind")
      .property("format", Edm.string_, "Format")
      .property("content", Edm.string_, "Content")
      .property("password", Edm.string_, "Password")
      .property("hasPassword", Edm.boolean, "Password Set")
      .property("subject", Edm.string_, "Subject")
      .property("issuer", Edm.string_, "Issuer")
      .property("serialNumber", Edm.string_, "Serial Number")
      .property("fingerprint", Edm.string_, "SHA-256 Fingerprint")
      .property("validFrom", Edm.dateTimeOffset, "Valid From")
      .property("validTo", Edm.dateTimeOffset, "Valid To")
      .property("certificateStatus", Edm.string_, "Validity")
      .property("daysLeft", Edm.int32, "Days Left")
      .property("usage", Edm.int32, "Used By")
      .computed("hasPassword", "fingerprint", "certificateStatus", "daysLeft", "usage"))
    .writable()
    .titled("Certificate", "Certificates", "name", "subject")
    .columns("name", "kind", "format", "subject", "validTo", "certificateStatus", "usage")
    .filters("kind", "format", "certificateStatus")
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
      .property("maxDestinations", Edm.int32, "Max. Destinations")
      .property("maxCertificates", Edm.int32, "Max. Certificates")
      .property("maxFragments", Edm.int32, "Max. Fragments")
      .property("destinationQuota", Edm.int32, "Destination Quota")
      .property("certificateQuota", Edm.int32, "Certificate Quota")
      .property("fragmentQuota", Edm.int32, "Fragment Quota")
      .property("destinations", Edm.int32, "Destinations")
      .property("certificates", Edm.int32, "Certificates")
      .property("users", Edm.int32, "Users")
      .computed("destinationQuota", "certificateQuota", "fragmentQuota", "destinations", "certificates", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "destinations", "certificates", "users", "adminUser")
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
  m.complexType("ImportResult").property("created", Edm.int32, "Created").property("updated", Edm.int32, "Updated")
    .property("skipped", Edm.int32, "Skipped").property("failed", Edm.int32, "Failed")
    .property("errors", Edm.string_, "Errors");
  m.complexType("ExportResult").property("count", Edm.int32, "Destinations").property("content", Edm.string_, "Content");
  m.complexType("LookupResult").property("destinationId", Edm.string_, "Destination")
    .property("owner", Edm.string_, "Owner").property("fragments", Edm.string_, "Fragments")
    .property("configuration", Edm.string_, "Configuration (JSON)")
    .property("authTokens", Edm.string_, "Auth Tokens (JSON)")
    .property("certificates", Edm.string_, "Certificates (JSON)")
    .property("response", Edm.string_, "SAP BTP Response (JSON)");
  // ── actions ─────────────────────────────────────────────────────────────
  m.action("CheckConnection", "Destination").parameter("id", Edm.string_, false).labelled("Check Connection")
    .requires(manageScope);
  m.action("FindDestination", "LookupResult").parameter("name", Edm.string_, false).parameter("serviceInstance")
    .parameter("fragment").parameter("userToken").labelled("Find Destination").requires(lookupScope);
  m.action("ExportDestinations", "ExportResult").labelled("Export").requires(lookupScope);
  m.action("ImportDestinations", "ImportResult").parameter("content", Edm.string_, false)
    .parameter("overwrite", Edm.boolean).labelled("Import").requires(manageScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(manageScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(manageScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = ["certificates", "fragments", "destinations"];
enum string[] housekeepingResultNames = ["logEntries", "expiredCertificates", "expiringCertificates", "checkedDestinations"];
/// "runningJobs" → "Running Jobs", "logEntriesLast24h" → "Log Entries (24 h)",
/// "ratePercent" → "Rate (%)"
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

  auto m = destinationModel();
  m.validate();
  assert(m.has("Certificates") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("Destinations").propertyOf("checkStatus").computed && !m.find("Destinations").propertyOf("password").computed);
  assert(m.find("Certificates").propertyOf("fingerprint").computed && !m.find("Certificates").propertyOf("content").computed);
  assert(m.findAction("CheckConnection").returnEdmType == "uim.destination.Destination");
  assert(statisticLabel("lookupsLast24h") == "Lookups (24 h)" && statisticLabel("failedChecks") == "Failed Checks");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
