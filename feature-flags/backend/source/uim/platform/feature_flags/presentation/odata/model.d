/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API,
/// the CLI and the GtkD GUI.
///
/// Entity set scopes (read / write): instances, flags and rules Read /
/// Configure; users, roles and the audit log Admin. Switching flags
/// (SetFlagState: Toggle), copying them (CopyFlag: Configure) and
/// evaluating them (EvaluateFlag: Evaluate) are actions. States, counters
/// and the names of referenced objects are computed. Times are
/// Edm.DateTimeOffset; variations, identifiers and values are string
/// collections. User passwords are write-only.
module uim.platform.feature_flags.presentation.odata.model;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.featureflags";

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

ODataServiceModel featureFlagsModel() {
  auto m = new ODataServiceModel(odataNamespace, "FeatureFlagsService", "Feature Flags");
  // ── flag management ─────────────────────────────────────────────────────
  audited(listed(m.entitySet("Instances", "Instance")
      .property("id", Edm.string_, "Service Instance", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("environment", Edm.string_, "Environment"), "labels", "Labels")
      .property("flagCount", Edm.int32, "Flags")
      .property("enabledFlagCount", Edm.int32, "Enabled Flags")
      .computed("flagCount", "enabledFlagCount"))
    .writable()
    .titled("Service Instance", "Service Instances", "name", "environment")
    .columns("name", "environment", "flagCount", "enabledFlagCount", "description")
    .filters("environment")
    .scopes(readScope, configureScope);
  audited(listed(listed(m.entitySet("Flags", "Flag")
      .property("id", Edm.string_, "Flag", false)
      .property("instanceId", Edm.string_, "Service Instance", false)
      .property("instanceName", Edm.string_, "Instance")
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("type", Edm.string_, "Type")
      .property("state", Edm.string_, "State")
      .property("enabled", Edm.boolean, "Enabled"), "variations", "Variations")
      .property("defaultVariation", Edm.string_, "Default Variation")
      .property("offVariation", Edm.string_, "Off Variation")
      .property("expiresAt", Edm.dateTimeOffset, "Expires On")
      .property("temporary", Edm.boolean, "Temporary")
      .property("expired", Edm.boolean, "Expired")
      .property("owner", Edm.string_, "Owner"), "labels", "Labels")
      .property("ruleCount", Edm.int32, "Rules")
      .property("evaluationCount", Edm.int32, "Evaluations")
      .property("lastEvaluatedAt", Edm.dateTimeOffset, "Last Evaluation")
      .computed("instanceName", "enabled", "temporary", "expired", "ruleCount", "evaluationCount", "lastEvaluatedAt"))
    .writable()
    .titled("Flag", "Flags", "name", "instanceName")
    .columns("name", "instanceName", "type", "state", "defaultVariation", "ruleCount", "evaluationCount", "expiresAt")
    .filters("instanceId", "type", "state", "temporary", "expired", "owner")
    .scopes(readScope, configureScope);
  audited(listed(listed(m.entitySet("Rules", "Rule")
      .property("id", Edm.string_, "Rule", false)
      .property("flagId", Edm.string_, "Flag", false)
      .property("flagName", Edm.string_, "Flag Name")
      .property("instanceId", Edm.string_, "Service Instance")
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("ruleType", Edm.string_, "Rule Type")
      .property("priority", Edm.int32, "Priority")
      .property("enabled", Edm.boolean, "Enabled")
      .property("variation", Edm.string_, "Variation", false), "identifiers", "Identifiers")
      .property("percentage", Edm.int32, "Percentage")
      .property("attribute", Edm.string_, "Attribute")
      .property("operator", Edm.string_, "Operator"), "values", "Values")
      .property("summary", Edm.string_, "Condition")
      .property("matchedCount", Edm.int32, "Matches")
      .property("lastMatchedAt", Edm.dateTimeOffset, "Last Match")
      .computed("flagName", "instanceId", "summary", "matchedCount", "lastMatchedAt"))
    .writable()
    .titled("Rule", "Rules", "name", "summary")
    .columns("priority", "name", "ruleType", "summary", "variation", "enabled", "matchedCount")
    .filters("flagId", "instanceId", "ruleType", "enabled")
    .scopes(readScope, configureScope);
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
  auto evaluation = m.complexType("EvaluationResult");
  foreach (name; evaluationResultNames)
    evaluation.property(name, Edm.string_);
  // ── actions ─────────────────────────────────────────────────────────────
  m.action("SetFlagState", "Flag").parameter("id", Edm.string_, false).parameter("state", Edm.string_, false)
    .labelled("Enable / Disable / Archive").requires(toggleScope);
  m.action("CopyFlag", "Flag").parameter("id", Edm.string_, false).parameter("instanceId", Edm.string_, false)
    .labelled("Copy to Instance").requires(configureScope);
  auto evaluate = m.action("EvaluateFlag", "EvaluationResult").parameter("instanceId", Edm.string_, false)
    .parameter("flagName", Edm.string_, false).parameter("identifier").parameter("attributes")
    .labelled("Evaluate").requires(evaluateScope);
  evaluate.parameters[$ - 1].collection = true; // attributes: Collection(Edm.String) of "name=value"
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(configureScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(configureScope);
  return m;
}

/// Members of SeedResult / HousekeepingResult / EvaluationResult (API names).
enum string[] seedResultNames = ["instances", "flags", "rules", "evaluations"];
enum string[] housekeepingResultNames = ["logEntries", "flushedFlags", "flushedEvaluations", "expiredFlags"];
enum string[] evaluationResultNames = [
    "flagId", "flagName", "instanceId", "type", "variation", "reason", "ruleId", "ruleName", "identifier"
  ];
/// "enabledFlags" → "Enabled Flags", "logEntriesLast24h" → "Log Entries (24 h)",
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

  auto m = featureFlagsModel();
  m.validate();
  assert(m.has("Flags") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("Flags").propertyOf("expired").computed && m.find("Rules").propertyOf("summary").computed);
  assert(m.findAction("SetFlagState").returnEdmType == "uim.featureflags.Flag");
  assert(m.findAction("EvaluateFlag").parameters[$ - 1].edmType == "Collection(Edm.String)", "attributes are a list");
  assert(statisticLabel("logEntriesLast24h") == "Log Entries (24 h)");
  assert(statisticLabel("enabledFlags") == "Enabled Flags");
  string[] seed, housekeeping, evaluation;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  static foreach (name; FieldNameTuple!EvaluationResult)
    evaluation ~= apiName(name);
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames && evaluation == evaluationResultNames);
}
