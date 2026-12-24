/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API
/// and the CLI.
///
/// Entity set scopes (read / write): situation templates, actions and rules
/// Read / Manage (activating is an action); situations Read / Process (the
/// processing steps are actions); users, roles, the audit log and the
/// tenants Admin.
/// Passwords are write-only; computed values are marked as such. Times are
/// Edm.DateTimeOffset.
module uim.platform.solution_lifecycle.presentation.odata.model;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.solutionlifecycle";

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

ODataServiceModel solutionLifecycleModel() {
  auto m = new ODataServiceModel(odataNamespace, "SolutionLifecycleService", "Solution Lifecycle");
  // ── automation ──────────────────────────────────────────────────────────
  audited(listed(m.entitySet("SituationTemplates", "SituationTemplate")
      .property("id", Edm.string_, "ID", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("category", Edm.string_, "Category")
      .property("severity", Edm.string_, "Default Severity")
      .property("entityType", Edm.string_, "Business Object Type")
      .property("sourceSystem", Edm.string_, "Source System")
      .property("resolutionHours", Edm.int32, "Target Time (h)"), "labels", "Labels")
      .property("status", Edm.string_, "Status")
      .property("situations", Edm.int32, "Situations")
      .property("openSituations", Edm.int32, "Open Situations")
      .property("rules", Edm.int32, "Rules")
      .property("automationPercent", Edm.int32, "Automation (%)")
      .computed("status", "situations", "openSituations", "rules", "automationPercent"))
    .writable()
    .titled("Situation Template", "Situation Templates", "name", "description")
    .columns("name", "category", "severity", "status", "openSituations", "rules", "automationPercent", "updatedAt")
    .filters("category", "severity", "status")
    .scopes(readScope, manageScope);
  audited(m.entitySet("Situations", "Situation")
      .property("id", Edm.string_, "ID", false)
      .property("situationTemplateId", Edm.string_, "Situation Template")
      .property("name", Edm.string_, "Title")
      .property("description", Edm.string_, "Description")
      .property("entityId", Edm.string_, "Business Object")
      .property("contextData", Edm.string_, "Context Data (JSON)")
      .property("severity", Edm.string_, "Severity")
      .property("assignedTo", Edm.string_, "Processor")
      .property("entityType", Edm.string_, "Business Object Type")
      .property("status", Edm.string_, "Status")
      .property("statusMessage", Edm.string_, "Status Message")
      .property("resolution", Edm.string_, "Resolution")
      .property("actionId", Edm.string_, "Action")
      .property("ruleId", Edm.string_, "Rule")
      .property("resolvedBy", Edm.string_, "Resolved By")
      .property("detectedAt", Edm.dateTimeOffset, "Detected")
      .property("dueAt", Edm.dateTimeOffset, "Due")
      .property("resolvedAt", Edm.dateTimeOffset, "Resolved")
      .property("statusChangedAt", Edm.dateTimeOffset, "Status Changed")
      .property("overdue", Edm.boolean, "Overdue")
      .property("nextStatuses", Edm.string_, "Next States")
      .property("situationTemplateName", Edm.string_, "Template Name")
      .property("actionName", Edm.string_, "Action Name")
      .property("ruleName", Edm.string_, "Rule Name")
      .computed("entityType", "status", "statusMessage", "resolution", "actionId", "ruleId", "resolvedBy", "detectedAt",
        "dueAt", "resolvedAt", "statusChangedAt", "overdue", "nextStatuses", "situationTemplateName", "actionName",
        "ruleName"))
    .writable()
    .titled("Situation", "Situations", "name", "entityId")
    .columns("name", "situationTemplateName", "severity", "status", "assignedTo", "dueAt", "detectedAt")
    .filters("situationTemplateId", "status", "severity", "assignedTo", "resolution")
    .scopes(readScope, deployScope);
  audited(m.entitySet("SituationActions", "SituationAction")
      .property("id", Edm.string_, "ID", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("actionType", Edm.string_, "Type")
      .property("target", Edm.string_, "Target")
      .property("parameters", Edm.string_, "Parameters (JSON)")
      .property("requiresConfirmation", Edm.boolean, "Requires Confirmation")
      .property("status", Edm.string_, "Status")
      .property("rules", Edm.int32, "Rules")
      .property("executions", Edm.int32, "Executions")
      .computed("rules", "executions"))
    .writable()
    .titled("Action", "Actions", "name", "target")
    .columns("name", "actionType", "target", "status", "rules", "executions")
    .filters("actionType", "status")
    .scopes(readScope, manageScope);
  audited(m.entitySet("AutomationRules", "AutomationRule")
      .property("id", Edm.string_, "ID", false)
      .property("situationTemplateId", Edm.string_, "Situation Template")
      .property("actionId", Edm.string_, "Action")
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("conditionField", Edm.string_, "Condition Field")
      .property("conditionOperator", Edm.string_, "Operator")
      .property("conditionValue", Edm.string_, "Condition Value")
      .property("priority", Edm.int32, "Priority")
      .property("autoResolve", Edm.boolean, "Resolve Automatically")
      .property("status", Edm.string_, "Status")
      .property("executions", Edm.int32, "Executions")
      .property("lastExecutedAt", Edm.dateTimeOffset, "Last Execution")
      .property("condition", Edm.string_, "Condition")
      .property("situationTemplateName", Edm.string_, "Template Name")
      .property("actionName", Edm.string_, "Action Name")
      .computed("executions", "lastExecutedAt", "condition", "situationTemplateName", "actionName"))
    .writable()
    .titled("Automation Rule", "Automation Rules", "name", "condition")
    .columns("name", "situationTemplateName", "condition", "actionName", "priority", "autoResolve", "status", "executions")
    .filters("situationTemplateId", "actionId", "status", "autoResolve")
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
      .property("maxSolutions", Edm.int32, "Max. Situation Templates")
      .property("maxSubscriptions", Edm.int32, "Max. Active Rules")
      .property("maxUsers", Edm.int32, "Max. Users")
      .property("solutionQuota", Edm.int32, "Template Quota")
      .property("subscriptionQuota", Edm.int32, "Rule Quota")
      .property("userQuota", Edm.int32, "User Quota")
      .property("templates", Edm.int32, "Situation Templates")
      .property("users", Edm.int32, "Users")
      .computed("solutionQuota", "subscriptionQuota", "userQuota", "templates", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "templates", "users", "adminUser")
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
  m.action("ActivateTemplate", "SituationTemplate").parameter("id", Edm.string_, false).labelled("Activate")
    .requires(manageScope);
  m.action("DeactivateTemplate", "SituationTemplate").parameter("id", Edm.string_, false).labelled("Deactivate")
    .requires(manageScope);
  m.action("AssignSituation", "Situation").parameter("id", Edm.string_, false).parameter("user")
    .labelled("Assign").requires(deployScope);
  m.action("ResolveSituation", "Situation").parameter("id", Edm.string_, false).parameter("actionId")
    .parameter("message").labelled("Resolve").requires(deployScope);
  m.action("DismissSituation", "Situation").parameter("id", Edm.string_, false).parameter("message")
    .labelled("Dismiss").requires(deployScope);
  m.action("EscalateSituation", "Situation").parameter("id", Edm.string_, false).parameter("message")
    .labelled("Escalate").requires(deployScope);
  m.action("SetSituationStatus", "Situation").parameter("id", Edm.string_, false)
    .parameter("status", Edm.string_, false).parameter("message").labelled("Change State").requires(deployScope);
  m.action("ApplyRules", "Situation").parameter("id", Edm.string_, false).labelled("Apply Rules")
    .requires(deployScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(manageScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(manageScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = ["templates", "situations", "actions", "rules"];
enum string[] housekeepingResultNames = ["logEntries", "situations", "escalated"];

/// "situationsLast24h" → "Situations (24 h)", "automationPercent" → "Automation (%)"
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

  auto m = solutionLifecycleModel();
  m.validate();
  assert(m.has("SituationTemplates") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("SituationTemplates").propertyOf("status").computed && !m.find("Situations").propertyOf("assignedTo").computed);
  assert(m.findAction("ResolveSituation").returnEdmType == "uim.solutionlifecycle.Situation");
  assert(statisticLabel("situationsLast24h") == "Situations (24 h)" && statisticLabel("automationPercent") == "Automation (%)");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
