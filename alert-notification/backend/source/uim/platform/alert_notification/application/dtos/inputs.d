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

struct ConditionInput {
  string name;
  string description;
  string propertyKey = "eventType";
  string tagKey;
  string predicate = "equals";
  string propertyValue;
  bool mandatory;
  string[] labels;
}

/// destination: e-mail recipients or an http(s) URL ("" for store).
struct ActionInput {
  string name;
  string description;
  string type_ = "store";
  string state = "enabled";
  string destination;
  string fallbackActionId;
  string[] labels;
}

struct SubscriptionInput {
  string name;
  string description;
  string[] conditionIds;
  string[] actionIds;
  string state = "enabled";
  string[] labels;
}

/// An event of a producer. tags: "key=value"; eventTimestamp: ISO
/// timestamp, "" = now.
struct EventInput {
  string eventType;
  string category = "notification";
  string severity = "info";
  string subject;
  string body;
  string region;
  string resourceName;
  string resourceType;
  string resourceInstance;
  string[] tags;
  string eventTimestamp;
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
