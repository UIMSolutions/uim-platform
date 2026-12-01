/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T). Members
/// ending in "_" are sent under their API name ("scope_" → "scope").
/// JSON contents are texts (canonicalized by the use cases).
module uim.platform.ui_flexibility.application.dtos.inputs;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

struct ApplicationInput {
  string name;
  string description;
  string namespace;
  string appVersion;
  string owner;
  string status = "active";
  bool adaptationEnabled = true;
  bool personalizationEnabled = true;
  string validFrom; /// ISO date / date-time, "" = always
  string validTo; /// ISO date / date-time, "" = unlimited
}

struct ChangeInput {
  string applicationId;
  string layer = "CUSTOMER";
  string changeType;
  string selector;
  string controlType;
  string content;
  string[] dependentSelectors;
  string userId; /// USER layer: "" = the caller (others: Admin)
}

struct VariantInput {
  string applicationId;
  string persistencyKey;
  string variantType = "filterBar";
  string name;
  string content;
  string layer = "USER";
  string visibility; /// "" = public in the CUSTOMER layer, private in the USER layer
  bool isDefault;
  bool executeOnSelect;
  string userId; /// USER layer: "" = the caller (others: Admin)
}

struct VersionInput {
  string applicationId;
  string title;
  string description;
}

struct PersonalizationInput {
  string applicationId;
  string userId; /// "" = the caller (others: Admin)
  string controlId;
  string scope_ = "control";
  string aspect = "columns";
  string content;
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
