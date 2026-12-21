/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API
/// and the CLI.
///
/// Entity set scopes (read / write): programs Read / Develop; compilation
/// jobs Read / Develop (created by the Compile action only); users, roles,
/// the audit log and the tenants Admin. Compiling is an action (Compile).
/// Password fields are write-only; computed values (compile state, counts,
/// lines) are marked as such. Times are Edm.DateTimeOffset.
module uim.platform.abap_compiler.presentation.odata.model;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.abap";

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

ODataServiceModel abapModel() {
  auto m = new ODataServiceModel(odataNamespace, "AbapCompilerService", "ABAP Compiler");
  // ── ABAP development ────────────────────────────────────────────────────
  audited(m.entitySet("Programs", "Program")
      .property("id", Edm.string_, "Program", false)
      .property("name", Edm.string_, "Name", false)
      .property("title", Edm.string_, "Title")
      .property("programType", Edm.string_, "Type")
      .property("language", Edm.string_, "Original Language")
      .property("packageName", Edm.string_, "Package")
      .property("sourceCode", Edm.string_, "Source Code")
      .property("sourceLines", Edm.int32, "Lines")
      .property("compileState", Edm.string_, "Compile State")
      .property("lastJobId", Edm.string_, "Last Job")
      .property("lastCompiledAt", Edm.dateTimeOffset, "Last Compiled")
      .property("errors", Edm.int32, "Errors")
      .property("warnings", Edm.int32, "Warnings")
      .property("compilations", Edm.int32, "Compilations")
      .computed("sourceLines", "compileState", "lastJobId", "lastCompiledAt", "errors", "warnings", "compilations"))
    .writable()
    .titled("Program", "Programs", "name", "title")
    .columns("name", "title", "programType", "packageName", "sourceLines", "compileState", "errors", "warnings")
    .filters("programType", "packageName", "language", "compileState")
    .scopes(readScope, developScope);
  audited(m.entitySet("Jobs", "Job")
      .property("id", Edm.string_, "Job", false)
      .property("programId", Edm.string_, "Program")
      .property("programName", Edm.string_, "Program Name")
      .property("programType", Edm.string_, "Type")
      .property("status", Edm.string_, "Status")
      .property("checkOnly", Edm.boolean, "Syntax Check Only")
      .property("adHoc", Edm.boolean, "Ad-hoc Source")
      .property("tokens", Edm.int32, "Tokens")
      .property("statements", Edm.int32, "Statements")
      .property("sourceLines", Edm.int32, "Lines")
      .property("errors", Edm.int32, "Errors")
      .property("warnings", Edm.int32, "Warnings")
      .property("infos", Edm.int32, "Hints")
      .property("durationMicros", Edm.int32, "Duration (µs)")
      .property("startedAt", Edm.dateTimeOffset, "Started")
      .property("finishedAt", Edm.dateTimeOffset, "Finished")
      .property("diagnostics", Edm.string_, "Diagnostics (JSON)")
      .property("generatedCode", Edm.string_, "Intermediate Code")
      .property("sourceCode", Edm.string_, "Source Code"))
    .writable(false, false, true)
    .titled("Compilation Job", "Compilation Jobs", "programName", "status")
    .columns("startedAt", "programName", "status", "errors", "warnings", "statements", "durationMicros", "createdBy")
    .filters("programId", "status", "checkOnly", "adHoc")
    .scopes(readScope, developScope);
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
      .property("maxPrograms", Edm.int32, "Max. Programs")
      .property("maxCompilationsPerDay", Edm.int32, "Max. Compilations per Day")
      .property("maxUsers", Edm.int32, "Max. Users")
      .property("programQuota", Edm.int32, "Program Quota")
      .property("compilationQuota", Edm.int32, "Compilation Quota")
      .property("userQuota", Edm.int32, "User Quota")
      .property("programs", Edm.int32, "Programs")
      .property("users", Edm.int32, "Users")
      .computed("programQuota", "compilationQuota", "userQuota", "programs", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "programs", "users", "adminUser")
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
  stats.titled("Statistics", "Statistics", "tenantId").scopes(readScope, developScope);

  // ── result types ────────────────────────────────────────────────────────
  m.complexType("PurgeResult").property("entries", Edm.int32, "Entries");
  auto housekeeping = m.complexType("HousekeepingResult");
  foreach (name; housekeepingResultNames)
    housekeeping.property(name, Edm.int32);
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);
  // ── actions ─────────────────────────────────────────────────────────────
  m.action("Compile", "Job").parameter("programId").parameter("sourceCode").parameter("programType")
    .parameter("programName").parameter("checkOnly", Edm.boolean).labelled("Compile").requires(compileScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(developScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(developScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = ["programs", "jobs"];
enum string[] housekeepingResultNames = ["logEntries", "jobs"];

/// "jobsLast24h" → "Jobs (24 h)", "successRatePercent" → "Success Rate (%)"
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

  auto m = abapModel();
  m.validate();
  assert(m.has("Programs") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("Programs").propertyOf("compileState").computed && !m.find("Programs").propertyOf("sourceCode").computed);
  assert(m.findAction("Compile").returnEdmType == "uim.abap.Job");
  assert(statisticLabel("jobsLast24h") == "Jobs (24 h)" && statisticLabel("successRatePercent") == "Success Rate (%)");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
