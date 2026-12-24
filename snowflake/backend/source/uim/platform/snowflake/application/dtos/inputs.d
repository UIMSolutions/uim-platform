/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.snowflake.application.dtos.inputs;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

/// The inputs carry the maintainable attributes under the names of the
/// entity (see application.services.mapping). The status may be changed by an
/// update along the state machine of the resource; new resources start in
/// their initial state. Computed attributes (times, results) are not part of
/// them.
struct AccountInput {
  string name;
  string region;
  string adminEmail;
  string adminFirstName;
  string adminLastName;
  string organizationUrl;
  string activationUrl;
  string entitlementSystemId;
  string metadata;
  string status;
}

struct ConnectorInput {
  string accountId;
  string name;
  string description;
  string invitationLink;
  string bdcTenantId;
  string metadata;
  string status;
}

struct WarehouseInput {
  string accountId;
  string name;
  string comment;
  string size;
  int autoSuspend = 300;
  bool autoResume = true;
  string metadata;
  string status;
}

struct DatabaseInput {
  string accountId;
  string name;
  string comment;
  int retentionDays = 1;
  string metadata;
  string status;
}

struct ShareInput {
  string accountId;
  string connectorId;
  string dataProductId;
  string shareName;
  string comment;
  int tableCount;
  string metadata;
  string status;
}

struct SnowflakeRoleInput {
  string accountId;
  string name;
  string description;
  string[] privileges;
  bool active = true;
  string metadata;
}

/// A request for a new account (not changed after its creation).
struct RequestInput {
  string accountName;
  string region;
  string adminEmail;
  string adminFirstName;
  string adminLastName;
  string metadata;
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
  long maxAccounts;
  long maxWarehouses;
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
