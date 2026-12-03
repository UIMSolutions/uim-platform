/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.responsibility.application.dtos.inputs;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

struct CategoryInput {
  string name;
  string description;
  string code;
}

struct TeamTypeInput {
  string name;
  string description;
  string code;
  string categoryId;
}

struct TeamInput {
  string name;
  string description;
  string teamTypeId;
  string categoryId; /// "" = the category of the team type
  string parentTeamId;
  string status = "active"; /// on create only (later: SetTeamStatus)
  string scope_ = "global";
  string scopeValue;
  string email;
}

struct MemberInput {
  string teamId;
  string userId;
  string displayName;
  string email;
  string functionId;
  string role = "responsible";
  string validFrom; /// ISO date or timestamp, "" = since ever
  string validTo; /// ISO date (inclusive) or timestamp, "" = open end
}

struct FunctionInput {
  string name;
  string description;
  string code;
  string status = "active";
}

struct ContextInput {
  string name;
  string description;
  string objectType;
  string namespace_;
  string status = "active";
}

struct RuleInput {
  string contextId;
  string name;
  string description;
  string ruleType = "teamBased";
  string status = "active";
  int priority = 100;
  string teamId;
  string[] agents;
  string[] functionIds;
  string[] roles;
  string expression;
  int maxLevels = 3;
}

struct DefinitionInput {
  string contextId;
  string name;
  string description;
  string ruleId;
  string teamId;
  string status = "active";
  string scope_ = "global";
  string scopeValue;
  int priority = 100;
  string validFrom;
  string validTo;
  string[] functionIds;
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
