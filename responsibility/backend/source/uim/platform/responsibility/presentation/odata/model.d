/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API,
/// the CLI and the GtkD GUI.
///
/// Entity set scopes (read / write): the organization needs Maintain, the
/// responsibilities Configure, the determination log Admin (delete only),
/// users, roles and the audit log Admin. Determining needs Determine, a
/// simulation Read. Timestamps are Edm.DateTimeOffset; validity dates are
/// texts (an ISO date or timestamp); list valued attributes are
/// collections of strings with a computed "…Text" companion for tables.
/// User passwords are write-only.
module uim.platform.responsibility.presentation.odata.model;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.responsibility";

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

ODataServiceModel responsibilityModel() {
  auto m = new ODataServiceModel(odataNamespace, "ResponsibilityService", "Responsibility Management Service");

  // ── organization ────────────────────────────────────────────────────────
  audited(m.entitySet("Categories", "Category")
      .property("id", Edm.string_, "Category", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("code", Edm.string_, "Code")
      .property("teamTypeCount", Edm.int32, "Team Types")
      .property("teamCount", Edm.int32, "Teams")
      .computed("teamTypeCount", "teamCount"))
    .writable()
    .titled("Team Category", "Team Categories", "name", "code")
    .columns("name", "code", "description", "teamTypeCount", "teamCount")
    .filters("code")
    .scopes(readScope, maintainScope);

  audited(m.entitySet("TeamTypes", "TeamType")
      .property("id", Edm.string_, "Team Type", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("code", Edm.string_, "Code")
      .property("categoryId", Edm.string_, "Category", false)
      .property("categoryName", Edm.string_, "Category Name")
      .property("teamCount", Edm.int32, "Teams")
      .computed("categoryName", "teamCount"))
    .writable()
    .titled("Team Type", "Team Types", "name", "code")
    .columns("name", "code", "categoryName", "teamCount")
    .filters("categoryId", "code")
    .scopes(readScope, maintainScope);

  audited(m.entitySet("Teams", "Team")
      .property("id", Edm.string_, "Team", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("teamTypeId", Edm.string_, "Team Type")
      .property("teamTypeName", Edm.string_, "Team Type Name")
      .property("categoryId", Edm.string_, "Category")
      .property("categoryName", Edm.string_, "Category Name")
      .property("parentTeamId", Edm.string_, "Parent Team")
      .property("parentTeamName", Edm.string_, "Parent Team Name")
      .property("path", Edm.string_, "Hierarchy")
      .property("status", Edm.string_, "Status")
      .property("scope", Edm.string_, "Scope")
      .property("scopeValue", Edm.string_, "Region / Site")
      .property("email", Edm.string_, "E-Mail")
      .property("memberCount", Edm.int32, "Members")
      .property("validMemberCount", Edm.int32, "Valid Members")
      .property("childCount", Edm.int32, "Sub-teams")
      .property("usageCount", Edm.int32, "Rules and Definitions")
      .computed("teamTypeName", "categoryName", "parentTeamName", "path", "memberCount", "validMemberCount",
        "childCount", "usageCount"))
    .writable()
    .titled("Team", "Teams", "name", "path")
    .columns("name", "status", "teamTypeName", "parentTeamName", "scope", "validMemberCount")
    .filters("status", "teamTypeId", "categoryId", "parentTeamId", "scope")
    .scopes(readScope, maintainScope);

  audited(m.entitySet("Members", "Member")
      .property("id", Edm.string_, "Member", false)
      .property("teamId", Edm.string_, "Team", false)
      .property("teamName", Edm.string_, "Team Name")
      .property("userId", Edm.string_, "User", false)
      .property("displayName", Edm.string_, "Name")
      .property("email", Edm.string_, "E-Mail")
      .property("functionId", Edm.string_, "Function")
      .property("functionName", Edm.string_, "Function Name")
      .property("role", Edm.string_, "RACI Role")
      .property("validFrom", Edm.string_, "Valid From")
      .property("validTo", Edm.string_, "Valid To")
      .property("valid", Edm.boolean, "Valid Today")
      .computed("teamName", "functionName", "valid")
      .immutableProps("teamId"))
    .writable()
    .titled("Team Member", "Team Members", "displayName", "role")
    .columns("displayName", "userId", "teamName", "role", "functionName", "validTo", "valid")
    .filters("teamId", "role", "functionId", "userId", "valid")
    .scopes(readScope, maintainScope);

  audited(m.entitySet("Functions", "MemberFunction")
      .property("id", Edm.string_, "Function", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("code", Edm.string_, "Code")
      .property("status", Edm.string_, "Status")
      .property("memberCount", Edm.int32, "Members")
      .computed("memberCount"))
    .writable()
    .titled("Member Function", "Member Functions", "name", "code")
    .columns("name", "code", "status", "memberCount")
    .filters("status", "code")
    .scopes(readScope, maintainScope);

  // ── responsibilities ────────────────────────────────────────────────────
  audited(m.entitySet("Contexts", "Context")
      .property("id", Edm.string_, "Context", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("objectType", Edm.string_, "Object Type", false)
      .property("namespace", Edm.string_, "Namespace")
      .property("status", Edm.string_, "Status")
      .property("ruleCount", Edm.int32, "Rules")
      .property("definitionCount", Edm.int32, "Definitions")
      .property("determinationCount", Edm.int32, "Determinations")
      .computed("ruleCount", "definitionCount", "determinationCount"))
    .writable()
    .titled("Responsibility Context", "Responsibility Contexts", "name", "objectType")
    .columns("name", "objectType", "namespace", "status", "ruleCount", "definitionCount")
    .filters("status", "namespace", "objectType")
    .scopes(readScope, configureScope);

  audited(listed(listed(listed(m.entitySet("Rules", "Rule")
      .property("id", Edm.string_, "Rule", false)
      .property("contextId", Edm.string_, "Context", false)
      .property("contextName", Edm.string_, "Context Name")
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("ruleType", Edm.string_, "Rule Type")
      .property("status", Edm.string_, "Status")
      .property("priority", Edm.int32, "Priority")
      .property("teamId", Edm.string_, "Team")
      .property("teamName", Edm.string_, "Team Name"), "agents", "Agents"), "functionIds", "Functions"), "roles",
      "RACI Roles")
      .property("expression", Edm.string_, "Condition")
      .property("maxLevels", Edm.int32, "Escalation Levels")
      .property("definitionCount", Edm.int32, "Definitions")
      .computed("contextName", "teamName", "definitionCount")
      .immutableProps("contextId"))
    .writable()
    .titled("Responsibility Rule", "Responsibility Rules", "name", "ruleType")
    .columns("name", "contextName", "ruleType", "status", "priority", "teamName", "expression")
    .filters("contextId", "ruleType", "status", "teamId")
    .scopes(readScope, configureScope);

  audited(listed(m.entitySet("Definitions", "Definition")
      .property("id", Edm.string_, "Definition", false)
      .property("contextId", Edm.string_, "Context", false)
      .property("contextName", Edm.string_, "Context Name")
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("ruleId", Edm.string_, "Rule")
      .property("ruleName", Edm.string_, "Rule Name")
      .property("teamId", Edm.string_, "Team")
      .property("teamName", Edm.string_, "Team Name")
      .property("status", Edm.string_, "Status")
      .property("scope", Edm.string_, "Scope")
      .property("scopeValue", Edm.string_, "Region / Site")
      .property("priority", Edm.int32, "Priority")
      .property("validFrom", Edm.string_, "Valid From")
      .property("validTo", Edm.string_, "Valid To"), "functionIds", "Functions")
      .property("effective", Edm.boolean, "Effective Today")
      .computed("contextName", "ruleName", "teamName", "effective")
      .immutableProps("contextId"))
    .writable()
    .titled("Responsibility Definition", "Responsibility Definitions", "name", "scopeValue")
    .columns("name", "contextName", "scope", "scopeValue", "ruleName", "teamName", "validFrom", "effective")
    .filters("contextId", "ruleId", "teamId", "status", "scope")
    .scopes(readScope, configureScope);

  audited(listed(listed(m.entitySet("DeterminationLogs", "DeterminationLog")
      .property("id", Edm.string_, "Determination", false)
      .property("contextId", Edm.string_, "Context")
      .property("contextName", Edm.string_, "Context Name")
      .property("objectType", Edm.string_, "Object Type")
      .property("objectId", Edm.string_, "Object")
      .property("callerApp", Edm.string_, "Calling Application")
      .property("attributes", Edm.string_, "Attributes (JSON)")
      .property("status", Edm.string_, "Status"), "agents", "Agents"), "agentDetails", "Agent Details")
      .property("ruleId", Edm.string_, "Rule")
      .property("ruleName", Edm.string_, "Rule Name")
      .property("definitionId", Edm.string_, "Definition")
      .property("definitionName", Edm.string_, "Definition Name")
      .property("teamId", Edm.string_, "Team")
      .property("teamName", Edm.string_, "Team Name")
      .property("evaluatedRules", Edm.int32, "Evaluated Rules")
      .property("message", Edm.string_, "Message")
      .property("durationMicros", Edm.int64, "Duration (µs)")
      .property("simulated", Edm.boolean, "Simulation"))
    .writable(false, false, true)
    .titled("Determination", "Determination Log", "objectId", "status")
    .columns("createdAt", "contextName", "objectId", "status", "agentsText", "ruleName", "callerApp")
    .filters("contextId", "status", "objectType", "callerApp", "ruleId", "teamId", "createdBy")
    .scopes(readScope, adminScope);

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
  auto housekeeping = m.complexType("HousekeepingResult");
  foreach (name; housekeepingResultNames)
    housekeeping.property(name, Edm.int32);
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);

  // ── actions ─────────────────────────────────────────────────────────────
  m.action("SetTeamStatus", "Team").parameter("id", Edm.string_, false).parameter("status", Edm.string_, false)
    .labelled("Set Status").requires(maintainScope);
  m.action("SetRuleStatus", "Rule").parameter("id", Edm.string_, false).parameter("status", Edm.string_, false)
    .labelled("Set Status").requires(configureScope);
  m.action("DetermineAgents", "DeterminationLog").parameter("contextId").parameter("objectType")
    .parameter("objectId").parameter("callerApp").parameter("attributes").parameter("roles")
    .labelled("Determine Agents").requires(determineScope);
  m.action("SimulateDetermination", "DeterminationLog").parameter("contextId").parameter("objectType")
    .parameter("objectId").parameter("attributes").parameter("roles").parameter("at")
    .labelled("Simulate").requires(readScope);
  m.action("PurgeDeterminationLogs", "PurgeResult").labelled("Purge Old Determinations").requires(adminScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Clean Up").requires(configureScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(configureScope);
  return m;
}

/// Members of SeedResult / HousekeepingResult.
enum string[] seedResultNames = [
    "categories", "teamTypes", "teams", "members", "functions", "contexts", "rules", "definitions", "determinations"
  ];
enum string[] housekeepingResultNames = ["logEntries", "determinationLogs", "expiredMembers", "expiredDefinitions"];

/// "activeTeams" → "Active Teams", "failedDeterminationsLast24h" → "Failed Determinations (24 h)"
string statisticLabel(string name) {
  import std.uni : isUpper, toUpper;

  string suffix;
  if (name.endsWith("Last24h")) {
    name = name[0 .. $ - "Last24h".length];
    suffix = " (24 h)";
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

  auto m = responsibilityModel();
  m.validate();
  assert(m.has("Rules") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(!m.find("DeterminationLogs").insertable && m.find("DeterminationLogs").deletable);
  assert(m.find("Members").propertyOf("teamId").immutable_ && m.find("Rules").propertyOf("contextName").computed);
  assert(m.findAction("DetermineAgents").returnEdmType == "uim.responsibility.DeterminationLog");
  assert(statisticLabel("failedDeterminationsLast24h") == "Failed Determinations (24 h)");
  assert(statisticLabel("activeTeams") == "Active Teams");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
