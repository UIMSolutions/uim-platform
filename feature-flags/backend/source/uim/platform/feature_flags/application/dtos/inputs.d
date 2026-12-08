/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.feature_flags.application.dtos.inputs;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

struct InstanceInput {
  string name;
  string description;
  string environment = "development";
  string[] labels;
}

/// variations: the values ("" for the defaults of the type); expiresAt: ISO
/// date or timestamp ("" = permanent).
struct FlagInput {
  string instanceId;
  string name;
  string description;
  string type_ = "boolean";
  string state = "disabled";
  string[] variations;
  string defaultVariation;
  string offVariation;
  string expiresAt;
  string owner;
  string[] labels;
}

struct RuleInput {
  string flagId;
  string name;
  string description;
  string ruleType = "identifiers";
  int priority = 100;
  bool enabled = true;
  string variation;
  string[] identifiers;
  int percentage;
  string attribute;
  string operator_ = "equals";
  string[] values;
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
