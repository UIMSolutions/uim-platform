/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.postgres.application.dtos.inputs;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

/// The inputs carry the maintainable attributes under the names of the
/// entity (see application.services.mapping). The status may be changed by an
/// update along the state machine of the resource; new resources start in
/// their initial state. Computed attributes (times, results) are not part of
/// them.
struct PlanInput {
  string name;
  string description;
  string tier = "standard";
  int memoryGb = 64;
  int storageGb = 4096;
  int maxConnections = 500;
  bool multiAzSupported = true;
  bool available = true;
  string pricingUnit;
}

struct InstanceInput {
  string name;
  string description;
  string planId = "standard";
  string hyperscaler = "aws";
  string region;
  string engineVersion = "16";
  int memoryGb = 4;
  int storageGb = 20;
  string host;
  int port = 5432;
  string dbName = "postgres";
  bool sslEnabled = true;
  bool multiAz;
  string status;
}

struct BindingInput {
  string instanceId;
  string appId;
  string name;
  string sslMode = "require";
  string expiresAt; /// ISO 8601; "" = never
  string status;
}

struct ConfigurationInput {
  string instanceId;
  string[] auditLogLevels;
  string locale = "en_US";
  int maxConnections = 100;
  int workMem = 4096;
  int sharedBuffersMb = 128;
}

struct BackupPolicyInput {
  string instanceId;
  int retentionPeriod = 7;
  string backupWindow;
  string backupLocation;
  string status;
}

struct DatabaseUserInput {
  string instanceId;
  string username;
  string[] roles = ["readonly"];
  string status;
}

struct ExtensionInput {
  string instanceId;
  string extensionName;
  string extensionVersion;
  string schema_ = "public";
  string status;
}

struct MaintenanceWindowInput {
  string instanceId;
  string dayOfWeek = "Sunday";
  int startHourUtc = 2;
  int durationHours = 1;
  bool autoMinorVersionUpgrade = true;
  string status;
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
  long maxInstances;
  long maxBindings;
  long maxUsers;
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
