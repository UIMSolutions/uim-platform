/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API,
/// the CLI and the GtkD GUI.
///
/// Entity set scopes (read / write): projects, dev spaces, pipelines,
/// bindings and generations Read / Develop; templates Read / Admin; build
/// jobs and deployments are read only (actions); users, roles, the audit
/// log and the tenants Admin. Running pipelines and reporting jobs
/// (Develop), deploying (Deploy), release decisions and rollbacks (Release)
/// are actions. Counts, durations, URLs and the names of referenced objects
/// are computed. Times are Edm.DateTimeOffset; lists are string
/// collections. Passwords are write-only.
module uim.platform.automation_pilot.presentation.odata.model;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.automationpilot";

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

ODataServiceModel automationPilotModel() {
  auto m = new ODataServiceModel(odataNamespace, "AutomationPilotService", "Automation Pilot");
  // ── development ─────────────────────────────────────────────────────────
  audited(listed(m.entitySet("Projects", "Project")
      .property("id", Edm.string_, "Project", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("projectType", Edm.string_, "Type")
      .property("techStack", Edm.string_, "Tech Stack")
      .property("templateId", Edm.string_, "Template")
      .property("templateName", Edm.string_, "Template Name")
      .property("repository", Edm.string_, "Repository")
      .property("branch", Edm.string_, "Branch")
      .property("version", Edm.string_, "Version")
      .property("owner", Edm.string_, "Owner")
      .property("status", Edm.string_, "Status"), "labels", "Labels")
      .property("pipelineCount", Edm.int32, "Pipelines")
      .property("bindingCount", Edm.int32, "Services")
      .property("lastJobId", Edm.string_, "Last Build")
      .property("lastJobStatus", Edm.string_, "Build Status")
      .property("lastJobAt", Edm.dateTimeOffset, "Last Build At")
      .property("productionVersion", Edm.string_, "In Production")
      .property("pendingReleases", Edm.int32, "Pending Releases")
      .computed("templateName", "pipelineCount", "bindingCount", "lastJobId", "lastJobStatus", "lastJobAt",
        "productionVersion", "pendingReleases"))
    .writable()
    .titled("Project", "Projects", "name", "techStack")
    .columns("name", "techStack", "version", "owner", "status", "lastJobStatus", "productionVersion")
    .filters("projectType", "techStack", "status", "owner")
    .scopes(readScope, developScope);
  audited(listed(listed(m.entitySet("Templates", "Template")
      .property("id", Edm.string_, "Template", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("projectType", Edm.string_, "Type")
      .property("techStack", Edm.string_, "Tech Stack")
      .property("version", Edm.string_, "Version"), "stages", "Stages"), "services", "Services")
      .property("builtIn", Edm.boolean, "Built-in")
      .property("deprecated", Edm.boolean, "Deprecated")
      .property("projectCount", Edm.int32, "Projects")
      .computed("builtIn", "projectCount"))
    .writable()
    .titled("Template", "Templates", "name", "techStack")
    .columns("name", "projectType", "techStack", "stagesText", "servicesText", "deprecated", "projectCount")
    .filters("projectType", "techStack", "deprecated", "builtIn")
    .scopes(readScope, adminScope);
  audited(listed(m.entitySet("DevSpaces", "DevSpace")
      .property("id", Edm.string_, "Dev Space", false)
      .property("name", Edm.string_, "Name", false)
      .property("projectId", Edm.string_, "Project")
      .property("projectName", Edm.string_, "Project Name")
      .property("owner", Edm.string_, "Owner")
      .property("kind", Edm.string_, "Kind")
      .property("size", Edm.string_, "Size")
      .property("status", Edm.string_, "Status"), "extensions", "Extensions")
      .property("builtInExtensions", Edm.string_, "Built-in Extensions")
      .property("autoStop", Edm.boolean, "Auto-Stop")
      .property("lastStartedAt", Edm.dateTimeOffset, "Started")
      .property("lastStoppedAt", Edm.dateTimeOffset, "Stopped")
      .property("url", Edm.string_, "URL")
      .computed("projectName", "status", "builtInExtensions", "lastStartedAt", "lastStoppedAt", "url"))
    .writable()
    .titled("Dev Space", "Dev Spaces", "name", "owner")
    .columns("name", "owner", "kind", "size", "projectName", "status", "lastStartedAt")
    .filters("owner", "kind", "status", "projectId")
    .scopes(readScope, developScope);
  audited(m.entitySet("Bindings", "Binding")
      .property("id", Edm.string_, "Binding", false)
      .property("projectId", Edm.string_, "Project", false)
      .property("projectName", Edm.string_, "Project Name")
      .property("service", Edm.string_, "Service")
      .property("plan", Edm.string_, "Plan")
      .property("instanceName", Edm.string_, "Instance")
      .property("status", Edm.string_, "Status")
      .property("description", Edm.string_, "Description")
      .computed("projectName"))
    .writable()
    .titled("Service Binding", "Service Bindings", "instanceName", "service")
    .columns("instanceName", "service", "plan", "projectName", "status")
    .filters("projectId", "service", "status")
    .scopes(readScope, developScope);
  audited(m.entitySet("Generations", "Generation")
      .property("id", Edm.string_, "Generation", false)
      .property("projectId", Edm.string_, "Project", false)
      .property("projectName", Edm.string_, "Project Name")
      .property("generationType", Edm.string_, "Type")
      .property("prompt", Edm.string_, "Prompt", false)
      .property("status", Edm.string_, "Status")
      .property("artifact", Edm.string_, "Artifact")
      .property("result", Edm.string_, "Result")
      .property("entities", Edm.string_, "Entities")
      .property("tokens", Edm.int32, "Tokens")
      .property("model", Edm.string_, "Model")
      .computed("projectName", "status", "artifact", "result", "entities", "tokens", "model"))
    .writable(true, false, true)
    .titled("Generation", "Joule Generations", "generationType", "prompt")
    .columns("createdAt", "projectName", "generationType", "entities", "status", "createdBy")
    .filters("projectId", "generationType", "status")
    .scopes(readScope, developScope);
  // ── delivery ────────────────────────────────────────────────────────────
  audited(listed(m.entitySet("Pipelines", "Pipeline")
      .property("id", Edm.string_, "Pipeline", false)
      .property("projectId", Edm.string_, "Project", false)
      .property("projectName", Edm.string_, "Project Name")
      .property("name", Edm.string_, "Name", false)
      .property("branch", Edm.string_, "Branch")
      .property("trigger", Edm.string_, "Trigger")
      .property("intervalHours", Edm.int32, "Interval (h)"), "stages", "Stages")
      .property("platform", Edm.string_, "Platform")
      .property("landscape", Edm.string_, "Landscape")
      .property("active", Edm.boolean, "Active")
      .property("deploys", Edm.boolean, "Deploys")
      .property("runs", Edm.int32, "Runs")
      .property("lastRunAt", Edm.dateTimeOffset, "Last Run")
      .property("lastJobId", Edm.string_, "Last Job")
      .property("lastJobStatus", Edm.string_, "Last Status")
      .property("running", Edm.boolean, "Running")
      .computed("projectName", "deploys", "runs", "lastRunAt", "lastJobId", "lastJobStatus", "running"))
    .writable()
    .titled("Pipeline", "Pipelines", "name", "projectName")
    .columns("name", "projectName", "branch", "trigger", "stagesText", "landscape", "lastJobStatus", "lastRunAt")
    .filters("projectId", "trigger", "landscape", "active")
    .scopes(readScope, developScope);
  audited(listed(listed(m.entitySet("BuildJobs", "BuildJob")
      .property("id", Edm.string_, "Build Job", false)
      .property("pipelineId", Edm.string_, "Pipeline")
      .property("pipelineName", Edm.string_, "Pipeline Name")
      .property("projectId", Edm.string_, "Project")
      .property("projectName", Edm.string_, "Project Name")
      .property("number", Edm.int32, "Number")
      .property("title", Edm.string_, "Build")
      .property("trigger", Edm.string_, "Trigger")
      .property("status", Edm.string_, "Status")
      .property("branch", Edm.string_, "Branch")
      .property("commitId", Edm.string_, "Commit")
      .property("version", Edm.string_, "Version"), "stages", "Stages"), "passedStages", "Passed Stages")
      .property("currentStage", Edm.string_, "Stage")
      .property("progress", Edm.int32, "Progress (%)")
      .property("startedAt", Edm.dateTimeOffset, "Started")
      .property("finishedAt", Edm.dateTimeOffset, "Finished")
      .property("durationSeconds", Edm.int32, "Duration (s)")
      .property("message", Edm.string_, "Message")
      .property("deploymentId", Edm.string_, "Deployment")
      .computed("pipelineName", "projectName", "title", "progress", "durationSeconds"))
    .writable(false, false, false)
    .titled("Build Job", "Build Jobs", "title", "status")
    .columns("startedAt", "title", "pipelineName", "status", "currentStage", "version", "durationSeconds", "createdBy")
    .filters("projectId", "pipelineId", "status", "trigger")
    .scopes(readScope, developScope);
  audited(m.entitySet("Deployments", "Deployment")
      .property("id", Edm.string_, "Deployment", false)
      .property("projectId", Edm.string_, "Project")
      .property("projectName", Edm.string_, "Project Name")
      .property("jobId", Edm.string_, "Build Job")
      .property("jobTitle", Edm.string_, "Build")
      .property("platform", Edm.string_, "Platform")
      .property("landscape", Edm.string_, "Landscape")
      .property("version", Edm.string_, "Version")
      .property("status", Edm.string_, "Status")
      .property("url", Edm.string_, "URL")
      .property("note", Edm.string_, "Note")
      .property("requestedBy", Edm.string_, "Requested By")
      .property("decidedBy", Edm.string_, "Decided By")
      .property("decidedAt", Edm.dateTimeOffset, "Decided At")
      .property("activatedAt", Edm.dateTimeOffset, "Activated At")
      .computed("projectName", "jobTitle", "requestedBy"))
    .writable(false, false, false)
    .titled("Deployment", "Deployments", "projectName", "version")
    .columns("createdAt", "projectName", "version", "landscape", "platform", "status", "requestedBy", "decidedBy")
    .filters("projectId", "landscape", "platform", "status")
    .scopes(readScope, deployScope);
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
      .property("maxProjects", Edm.int32, "Max. Projects")
      .property("maxDevSpaces", Edm.int32, "Max. Dev Spaces")
      .property("maxGenerationsPerDay", Edm.int32, "Max. Generations / Day")
      .property("projectQuota", Edm.int32, "Project Quota")
      .property("devSpaceQuota", Edm.int32, "Dev Space Quota")
      .property("generationQuota", Edm.int32, "Generation Quota")
      .property("projects", Edm.int32, "Projects")
      .property("devSpaces", Edm.int32, "Dev Spaces")
      .property("users", Edm.int32, "Users")
      .computed("projectQuota", "devSpaceQuota", "generationQuota", "projects", "devSpaces", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "projects", "users", "adminUser")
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
  stats.titled("Statistics", "Statistics", "tenantId").scopes(readScope, releaseScope);

  // ── result types ────────────────────────────────────────────────────────
  m.complexType("PurgeResult").property("entries", Edm.int32, "Entries");
  auto housekeeping = m.complexType("HousekeepingResult");
  foreach (name; housekeepingResultNames)
    housekeeping.property(name, Edm.int32);
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);
  m.complexType("CatalogResult").property("templates", Edm.int32, "Templates");
  // ── actions ─────────────────────────────────────────────────────────────
  m.action("RunPipeline", "BuildJob").parameter("pipelineId", Edm.string_, false).parameter("commitId")
    .labelled("Run").requires(developScope);
  m.action("ReportStage", "BuildJob").parameter("id", Edm.string_, false).parameter("outcome", Edm.string_, false)
    .parameter("message").labelled("Report Stage").requires(developScope);
  m.action("CancelJob", "BuildJob").parameter("id", Edm.string_, false).parameter("message").labelled("Cancel")
    .requires(developScope);
  m.action("DeployBuild", "Deployment").parameter("jobId", Edm.string_, false).parameter("platform")
    .parameter("landscape").parameter("note").labelled("Deploy").requires(deployScope);
  m.action("DecideDeployment", "Deployment").parameter("id", Edm.string_, false)
    .parameter("decision", Edm.string_, false).parameter("note").labelled("Approve / Reject").requires(releaseScope);
  m.action("RollbackDeployment", "Deployment").parameter("id", Edm.string_, false).parameter("note")
    .labelled("Roll Back").requires(releaseScope);
  m.action("StartDevSpace", "DevSpace").parameter("id", Edm.string_, false).labelled("Start").requires(developScope);
  m.action("StopDevSpace", "DevSpace").parameter("id", Edm.string_, false).labelled("Stop").requires(developScope);
  m.action("DecideGeneration", "Generation").parameter("id", Edm.string_, false)
    .parameter("decision", Edm.string_, false).labelled("Apply / Discard").requires(developScope);
  m.action("LoadTemplateCatalog", "CatalogResult").labelled("Load Template Catalog").requires(adminScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(releaseScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(releaseScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = [
    "templates", "projects", "pipelines", "jobs", "deployments", "devSpaces", "bindings", "generations"
  ];
enum string[] housekeepingResultNames = ["logEntries", "timedOutJobs", "stoppedDevSpaces", "scheduledRuns"];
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

  auto m = automationPilotModel();
  m.validate();
  assert(m.has("BuildJobs") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("Projects").propertyOf("lastJobStatus").computed && !m.find("Projects").propertyOf("version").computed);
  assert(m.find("Generations").propertyOf("result").computed && !m.find("Generations").propertyOf("prompt").computed);
  assert(m.findAction("RunPipeline").returnEdmType == "uim.automationpilot.BuildJob");
  assert(statisticLabel("jobsLast24h") == "Jobs (24 h)" && statisticLabel("successRatePercent") == "Success Rate (%)");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
