/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.datasphere_composer.application.dtos.inputs;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// The inputs carry the maintainable attributes under the names of the
/// entity (see application.services.mapping). JSON documents are texts.
struct ProviderInput {
  string name;
  string description;
  string status;
  string systemType;
  string connectionUrl;
  string region;
}

struct ProductInput {
  string providerId;
  string name;
  string description;
  string status;
  string namespace;
  string schemaVersion = "1.0.0";
  string schema;
  bool enabled = true;
}

struct RuleInput {
  string name;
  string description;
  int priority = 100;
  string model;
  string[] identifierAttributes;
  bool unique_;
  bool triggerMerge = true;
  bool preventMerge;
  bool active = true;
  int matchThreshold = 90;
}

/// The provider follows from the data product.
struct ConfigInput {
  string name; /// "" = the name of the data product
  string dataProductId;
  string qualityRank;
  string timestampFormat;
  string timestampField;
  string timestampPattern;
  string identifierMappings;
  bool enabled = true;
  string[] disabledRuleIds;
}

struct MappingInput {
  string configId;
  string sourceAttributeName;
  string sourceDataType;
  string targetAttributeName;
  string targetDataType;
  string transformation;
  string transformationParameter;
  string delimiter = " ";
  int sortOrder;
  bool active = true;
}

struct RecordInput {
  string dataProductId;
  string externalId;
  string attributes; /// JSON object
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
  long maxDataProducts;
  long maxRunsPerDay;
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
