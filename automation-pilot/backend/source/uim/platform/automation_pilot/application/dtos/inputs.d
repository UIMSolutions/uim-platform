/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.automation_pilot.application.dtos.inputs;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

/// templateId: create the project from a template (type, tech stack,
/// default pipeline and service bindings come from it).
struct ProjectInput {
  string name;
  string description;
  string projectType;
  string techStack;
  string templateId;
  string repository;
  string branch = "main";
  string version_ = "1.0.0";
  string owner;
  string status = "active";
  string[] labels;
}

struct TemplateInput {
  string name;
  string description;
  string projectType = "cap";
  string techStack = "cap-nodejs";
  string version_ = "1.0.0";
  string[] stages;
  string[] services;
  bool deprecated_;
}

/// owner: "" = the caller.
struct DevSpaceInput {
  string name;
  string projectId;
  string owner;
  string kind = "fullStack";
  string size = "medium";
  string[] extensions;
  bool autoStop = true;
}

/// plan: "" = the usual plan of the service; instanceName: "" = <project>-<service>.
struct BindingInput {
  string projectId;
  string service = "hana";
  string plan;
  string instanceName;
  string status = "active";
  string description;
}

struct GenerationInput {
  string projectId;
  string generationType = "dataModel";
  string prompt;
}

struct PipelineInput {
  string projectId;
  string name;
  string branch;
  string trigger = "manual";
  long intervalHours;
  string[] stages;
  string platform = "cloud-foundry";
  string landscape = "development";
  bool active = true;
}

/// Onboarding: adminPassword is the initial password of the tenant's
/// administrator (write-only, only at creation).
struct TenantInput {
  string name;
  string description;
  string plan = "standard";
  string status = "active";
  string adminUser = "admin";
  string adminPassword;
  string contactEmail;
  long maxProjects;
  long maxDevSpaces;
  long maxGenerationsPerDay;
}

/// Deploy a succeeded build job; platform and landscape default to the
/// pipeline's target.
struct DeployCommand {
  TenantId tenantId;
  Caller caller;
  string jobId;
  string platform;
  string landscape;
  string note;
}

struct RoleInput {
  string name;
  string description;
  string[] scopes;
}

/// Create a resource: an optional id ("" = generated) and the input.
struct CreateCommand(TInput) {
  TenantId tenantId;
  Caller caller;
  string id;
  Changes!TInput input;
}

/// Change a resource (PATCH semantics).
struct UpdateCommand(TInput) {
  TenantId tenantId;
  Caller caller;
  string id;
  Changes!TInput changes;
}

/// A create command with every member of the input set (tests, demo data).
CreateCommand!TInput createCommand(TInput)(TenantId t, Caller caller, string id, TInput input) {
  import std.traits : FieldNameTuple;

  CreateCommand!TInput c;
  c.tenantId = t;
  c.caller = caller;
  c.id = id;
  c.input.values = input;
  static foreach (name; FieldNameTuple!TInput)
    c.input.set(name);
  return c;
}

/// An update command changing the given members only.
UpdateCommand!TInput updateCommand(TInput)(TenantId t, Caller caller, string id, TInput values, string[] fields...) {
  UpdateCommand!TInput c;
  c.tenantId = t;
  c.caller = caller;
  c.id = id;
  c.changes.values = values;
  foreach (f; fields)
    c.changes.set(f);
  return c;
}
