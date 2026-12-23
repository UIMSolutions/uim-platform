/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.build_apps.application.dtos.inputs;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

/// The inputs carry the maintainable attributes under the names of the
/// entity (see application.services.mapping). JSON documents are texts.
struct ApplicationInput {
  string name;
  string description;
  string appType;
  string status;
  string version_ = "1.0.0";
  string iconUrl;
  string themeConfig;
  string globalVariables;
  string defaultLanguage = "en";
  string[] supportedLanguages;
  string owner; /// "" = the caller; only at creation
}

struct PageInput {
  string applicationId;
  string name;
  string description;
  string pageType;
  string route; /// "" = from the name
  string layoutConfig;
  string componentTree;
  string styleOverrides;
  string pageVariables;
  int sortOrder;
  bool isStartPage;
}

struct ComponentInput {
  string name;
  string description;
  string category;
  string status;
  string version_ = "1.0.0";
  string properties;
  string styleProperties;
  string eventBindings;
  string dataBindings;
  string childComponents;
  string iconUrl;
  string previewUrl;
}

struct EntityInput {
  string applicationId;
  string name;
  string description;
  string status;
  string fields;
  string primaryKey;
  string indexes;
  string validationRules;
  string defaultValues;
  string relations;
}

/// credentials are write-only: "" keeps the stored ones.
struct ConnectionInput {
  string applicationId;
  string name;
  string description;
  string connectionType;
  string status;
  string authMethod;
  string baseUrl;
  string basePath;
  string credentials;
  string headers;
  string queryParams;
  string responseMapping;
  string destinationName;
}

struct FlowInput {
  string applicationId;
  string pageId;
  string name;
  string description;
  string trigger;
  string status;
  string triggerConfig;
  string nodes;
  string connections;
  string variables;
  string errorHandler;
}

struct MemberInput {
  string applicationId;
  string userId;
  string displayName;
  string email;
  string role;
  string status;
  string[] permissions;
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
  long maxApplications;
  long maxBuildsPerDay;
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
