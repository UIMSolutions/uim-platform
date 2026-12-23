/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.dms_integration.application.dtos.inputs;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

/// Connected types need externalUrl, cmisVersion and technicalUser; the
/// check of the repository tells what is missing.
struct RepositoryInput {
  string name;
  string description;
  string repositoryType = "managed";
  string status = "active";
  string cmisVersion = "none";
  string externalUrl;
  string externalRepositoryId;
  string technicalUser;
  bool versioningEnabled = true;
  bool encryptionEnabled;
  bool fullTextSearchEnabled;
  bool isDefault;
  long capacityLimitBytes;
  string[] allowedMimeTypes;
}

/// parentFolderId "" = the root of the repository; path and depth are derived.
struct FolderInput {
  string repositoryId;
  string parentFolderId;
  string name;
  string description;
  string folderType = "standard";
  bool inheritPermissions = true;
  bool isReadOnly;
}

/// status is not editable (activate, obsolete, archive, restore change it);
/// the content comes by upload and the version by check-in.
struct DocumentInput {
  string repositoryId; /// "" = the default repository
  string folderId;
  string name;
  string description;
  string documentType = "generic";
  string confidentiality = "internal";
  string language;
  string[] tags;
  string externalId;
  string validFrom;
  string validTo;
}

/// One target: documentId, folderId or (both empty) the repository.
struct PermissionInput {
  string repositoryId;
  string folderId;
  string documentId;
  string principalType = "user";
  string principalId;
  string level = "read";
  string validTo;
  string description;
}

/// A check-in: major (2.0) or minor (1.1) version and a comment.
struct CheckInInput {
  bool major;
  string comment;
}

/// New content of a document (upload).
struct ContentInput {
  string fileName;
  immutable(ubyte)[] content;
  string channel = "ui";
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
  long maxRepositories;
  long maxDocuments;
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
