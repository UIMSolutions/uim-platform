/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API,
/// the CLI and the GtkD GUI.
///
/// Entity set scopes (read / write): keystores, key entries and stored
/// passwords Read / Manage; users, roles, the audit log and the tenants
/// Admin. The lookup by name, the download and reading a stored password
/// are actions (Lookup). Secrets (keystore files and passwords, entry
/// contents, password values) are write-only: rows show only whether one
/// is set. Owners, names of referenced objects, counts and validity states
/// are computed. Times are Edm.DateTimeOffset; lists are string collections.
module uim.platform.keystore.presentation.odata.model;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.keystore";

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

ODataServiceModel keystoreModel() {
  auto m = new ODataServiceModel(odataNamespace, "KeystoreService", "Keystore");
  // ── keystores ───────────────────────────────────────────────────────────
  audited(m.entitySet("Keystores", "Keystore")
      .property("id", Edm.string_, "Keystore", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("format", Edm.string_, "Format")
      .property("level", Edm.string_, "Level")
      .property("accountId", Edm.string_, "Account")
      .property("applicationId", Edm.string_, "Application")
      .property("subscriptionId", Edm.string_, "Subscription")
      .property("owner", Edm.string_, "Owner")
      .property("content", Edm.string_, "File")
      .property("password", Edm.string_, "Password")
      .property("hasPassword", Edm.boolean, "Password Set")
      .property("fingerprint", Edm.string_, "SHA-256 Fingerprint")
      .property("sizeBytes", Edm.int32, "Size (Bytes)")
      .property("fileEntries", Edm.int32, "Entries in File")
      .property("status", Edm.string_, "Status")
      .property("entryCount", Edm.int32, "Key Entries")
      .property("validity", Edm.string_, "Validity")
      .property("expiresAt", Edm.dateTimeOffset, "Expires")
      .property("lookups", Edm.int32, "Lookups")
      .property("lastLookupAt", Edm.dateTimeOffset, "Last Lookup")
      .computed("owner", "hasPassword", "fingerprint", "sizeBytes", "fileEntries", "entryCount", "validity",
        "expiresAt", "lookups", "lastLookupAt"))
    .writable()
    .titled("Keystore", "Keystores", "name", "owner")
    .columns("name", "format", "level", "owner", "entryCount", "validity", "status", "lookups")
    .filters("format", "level", "status", "validity", "accountId", "applicationId")
    .scopes(readScope, manageScope);
  audited(m.entitySet("KeyEntries", "KeyEntry")
      .property("id", Edm.string_, "Key Entry", false)
      .property("keystoreId", Edm.string_, "Keystore")
      .property("keystoreName", Edm.string_, "Keystore Name")
      .property("alias", Edm.string_, "Alias", false)
      .property("description", Edm.string_, "Description")
      .property("entryType", Edm.string_, "Type")
      .property("format", Edm.string_, "Format")
      .property("content", Edm.string_, "Content")
      .property("keyAlgorithm", Edm.string_, "Algorithm")
      .property("subject", Edm.string_, "Subject")
      .property("issuer", Edm.string_, "Issuer")
      .property("serialNumber", Edm.string_, "Serial Number")
      .property("fingerprint", Edm.string_, "SHA-256 Fingerprint")
      .property("chainLength", Edm.int32, "Chain Length")
      .property("validFrom", Edm.dateTimeOffset, "Valid From")
      .property("validTo", Edm.dateTimeOffset, "Valid To")
      .property("validity", Edm.string_, "Validity")
      .property("daysLeft", Edm.int32, "Days Left")
      .computed("keystoreName", "subject", "issuer", "serialNumber", "fingerprint", "chainLength", "validity",
        "daysLeft"))
    .writable()
    .titled("Key Entry", "Key Entries", "alias", "subject")
    .columns("alias", "keystoreName", "entryType", "keyAlgorithm", "subject", "validTo", "validity")
    .filters("keystoreId", "entryType", "validity", "keyAlgorithm")
    .scopes(readScope, manageScope);
  audited(m.entitySet("Passwords", "Password")
      .property("id", Edm.string_, "Stored Password", false)
      .property("alias", Edm.string_, "Alias", false)
      .property("description", Edm.string_, "Description")
      .property("accountId", Edm.string_, "Account")
      .property("applicationId", Edm.string_, "Application")
      .property("owner", Edm.string_, "Owner")
      .property("keystoreId", Edm.string_, "Keystore")
      .property("keystoreName", Edm.string_, "Keystore Name")
      .property("value", Edm.string_, "Value")
      .property("reads", Edm.int32, "Reads")
      .property("lastReadAt", Edm.dateTimeOffset, "Last Read")
      .computed("owner", "keystoreName", "reads", "lastReadAt"))
    .writable()
    .titled("Stored Password", "Stored Passwords", "alias", "owner")
    .columns("alias", "owner", "keystoreName", "description", "reads", "lastReadAt")
    .filters("accountId", "applicationId", "keystoreId")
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
      .property("maxKeystores", Edm.int32, "Max. Keystores")
      .property("maxEntries", Edm.int32, "Max. Key Entries")
      .property("maxPasswords", Edm.int32, "Max. Stored Passwords")
      .property("keystoreQuota", Edm.int32, "Keystore Quota")
      .property("entryQuota", Edm.int32, "Key Entry Quota")
      .property("passwordQuota", Edm.int32, "Password Quota")
      .property("keystores", Edm.int32, "Keystores")
      .property("entries", Edm.int32, "Key Entries")
      .property("users", Edm.int32, "Users")
      .computed("keystoreQuota", "entryQuota", "passwordQuota", "keystores", "entries", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "keystores", "entries", "users", "adminUser")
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
  m.complexType("LookupResult").property("id", Edm.string_, "Keystore").property("name", Edm.string_, "Name")
    .property("format", Edm.string_, "Format").property("level", Edm.string_, "Level")
    .property("owner", Edm.string_, "Owner").property("content", Edm.string_, "File")
    .property("password", Edm.string_, "Password").property("fingerprint", Edm.string_, "SHA-256 Fingerprint")
    .property("sizeBytes", Edm.int32, "Size (Bytes)")
    .property("entries", Edm.string_, "Entries (JSON)")
    .property("resolution", Edm.string_, "Resolution (JSON)")
    .property("trace", Edm.string_, "Resolution");
  m.complexType("PasswordResult").property("id", Edm.string_, "Stored Password").property("alias", Edm.string_, "Alias")
    .property("accountId", Edm.string_, "Account").property("applicationId", Edm.string_, "Application")
    .property("keystoreId", Edm.string_, "Keystore").property("password", Edm.string_, "Password");
  // ── actions ─────────────────────────────────────────────────────────────
  m.action("ResolveKeystore", "LookupResult").parameter("name", Edm.string_, false).parameter("accountId")
    .parameter("applicationId").parameter("subscriptionId").labelled("Look Up Keystore").requires(lookupScope);
  m.action("DownloadKeystore", "LookupResult").parameter("id", Edm.string_, false).labelled("Download")
    .requires(lookupScope);
  m.action("ReadPassword", "PasswordResult").parameter("alias", Edm.string_, false).parameter("accountId")
    .parameter("applicationId").labelled("Read Password").requires(lookupScope);
  m.action("RevealPassword", "PasswordResult").parameter("id", Edm.string_, false).labelled("Show Password")
    .requires(lookupScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(manageScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(manageScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = ["keystores", "entries", "passwords"];
enum string[] housekeepingResultNames = ["logEntries", "expiredEntries", "expiringEntries"];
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

  auto m = keystoreModel();
  m.validate();
  assert(m.has("KeyEntries") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("Keystores").propertyOf("owner").computed && !m.find("Keystores").propertyOf("password").computed);
  assert(m.find("KeyEntries").propertyOf("fingerprint").computed && !m.find("KeyEntries").propertyOf("content").computed);
  assert(m.findAction("ResolveKeystore").returnEdmType == "uim.keystore.LookupResult");
  assert(statisticLabel("lookupsLast24h") == "Lookups (24 h)" && statisticLabel("expiredEntries") == "Expired Entries");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
