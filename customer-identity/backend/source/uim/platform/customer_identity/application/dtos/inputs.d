/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.customer_identity.application.dtos.inputs;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct CatalogInput {
  string name;
  string description;
  string version_ = "1.0.0";
  string[] labels;
}

/// parameters, steps, outputs: the JSON texts of the definition (see
/// domain.services.definitions).
struct CommandInput {
  string catalogId;
  string name;
  string description;
  string version_ = "1.0.0";
  string parameters = "[]";
  string steps = "[]";
  string outputs = "[]";
  long timeoutSeconds = 600;
  string[] labels;
  bool deprecated_;
}

/// values: "key=value" lines; a masked value keeps the stored one.
struct InputSetInput {
  string name;
  string description;
  string commandId;
  string[] values;
  string[] sensitiveKeys;
}

/// runAt: ISO timestamp of a once schedule.
struct ScheduleInput {
  string name;
  string description;
  string commandId;
  string inputSetId;
  string[] input;
  string kind = "recurring";
  string cron = "0 6 * * *";
  string runAt;
}

struct TriggerInput {
  string name;
  string description;
  string eventType;
  string source;
  string condition;
  string commandId;
  string inputSetId;
  string[] inputMapping;
  bool active = true;
}

/// expiresAt: ISO date or timestamp ("" = never).
struct AccountInput {
  string name;
  string description;
  string[] scopes;
  string status = "active";
  string expiresAt;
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
  long maxCommands;
  long maxExecutionsPerDay;
  long maxSchedules;
}

/// Execute a command: input values ("key=value") over those of the input
/// set; trigger, scheduleId, triggerId are set by the worker and triggers.
struct ExecuteCommand {
  TenantId tenantId;
  Caller caller;
  string commandId;
  string inputSetId;
  string[] input;
  string note;
  ExecutionTrigger trigger = ExecutionTrigger.manual;
  string scheduleId;
  string triggerId;
  string retryOf;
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
