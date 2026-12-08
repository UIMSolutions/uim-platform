/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.alert_notification.application.dtos.inputs;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

struct PlanInput {
  string name;
  string description;
  string code;
  string tier = "standard";
  string status = "available"; /// on create only (later: SetPlanStatus)
  string[] hyperscalers;
  long memoryMb = 1024;
  long maxConnections = 1000;
  long maxBindings = 20;
  bool haSupported;
  bool persistenceSupported;
  long backupRetentionDays = 7;
}

/// Instances start provisioning; their status changes by the status action
/// and the housekeeping only. memoryMb / maxConnections 0 = the plan's.
struct InstanceInput {
  string name;
  string description;
  string planId;
  string hyperscaler = "aws";
  string region;
  string redisVersion = "7.2";
  long memoryMb;
  long maxConnections;
  bool haEnabled;
  bool tlsEnabled = true;
  string persistenceMode = "none";
  string maxMemoryPolicy = "volatile-lru";
  long timeoutSeconds;
  bool notifyKeyspaceEvents;
  bool backupEnabled;
  long backupIntervalHours = 24;
  long backupRetentionDays = 7;
}

/// The password is generated; expiresAt: ISO date or timestamp, "" = never.
struct BindingInput {
  string instanceId;
  string name;
  string appName;
  string description;
  string expiresAt;
}

struct AccessRuleInput {
  string instanceId;
  string cidr;
  string action = "allow";
  long priority = 100;
  string description;
  string status = "active";
}

/// A manual backup (taken by the housekeeping, or along SetBackupStatus).
struct BackupInput {
  string instanceId;
  string description;
}

/// ttlSeconds: 0 = persistent; a change restarts the time to live.
struct CacheEntryInput {
  string instanceId;
  string key;
  string entryType = "string";
  string value;
  long ttlSeconds;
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
