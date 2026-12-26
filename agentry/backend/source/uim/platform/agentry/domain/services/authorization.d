/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Authorization model: four scopes, which roles bundle, and the scope each
/// resource needs. Used by every HTTP adapter, so REST and OData can never
/// disagree. Unknown resources need the Admin scope (deny by default).
module uim.platform.agentry.domain.services.authorization;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

enum string readScope = "Read"; /// see applications, devices, syncs …
enum string operateScope = "Operate"; /// daily operation: syncs, transactions, push messages
enum string manageScope = "Manage"; /// maintain applications, metadata, connections, deployments
enum string adminScope = "Admin"; /// users, roles, audit log, tenants

enum string[] knownScopes = [readScope, operateScope, manageScope, adminScope];

/// Built-in roles of every tenant.
struct BuiltInRole {
  string id;
  string name;
  string description;
  string[] scopes;
}

enum string administratorRole = "administrator";

BuiltInRole[] builtInRoles() {
  return [
    BuiltInRole("viewer", "Viewer", "Read everything except the administration", [readScope]),
    BuiltInRole("operator", "Operator", "Run syncs, process transactions, send push messages", [readScope, operateScope]),
    BuiltInRole("developer", "Developer", "Maintain applications, metadata, connections and deployments",
      [readScope, operateScope, manageScope]),
    BuiltInRole(administratorRole, "Administrator", "Everything including users and roles", knownScopes.dup),
  ];
}

/// Scopes needed to read / change a resource.
struct ResourceAccess {
  string read = adminScope;
  string write = adminScope;
  string remove = adminScope;

  this(string read, string write, string remove = "") {
    this.read = read;
    this.write = write;
    this.remove = remove.length ? remove : write;
  }
}

/// Resources are named by OData entity set or REST segment ("SyncSessions" = "sync-sessions").
ResourceAccess accessTo(string resource) {
  switch (resource.replace("-", "").toLower) {
  case "mobileapplications", "appdefinitions", "appversions", "devices", "backendconnections", "deployments",
      "metadataobjects", "datatables", "transmitconfigurations":
    return ResourceAccess(readScope, manageScope);
  case "syncsessions", "clienttransactions", "pushmessages":
    return ResourceAccess(readScope, operateScope);
  case "files": // operators store files, only developers may delete them
    return ResourceAccess(readScope, operateScope, manageScope);
  case "statistics", "search", "notifications", "client":
    return ResourceAccess(readScope, readScope);
  default:
    return ResourceAccess.init;
  }
}

/// Scope needed to invoke an OData action.
string scopeOfAction(string action) {
  switch (action) {
  case "StartSyncSession", "CompleteSyncSession", "FailSyncSession", "CancelSyncSession", "TestBackendConnection",
      "ApplyTransaction", "FailTransaction", "RetryTransaction", "DiscardTransaction", "SendPushMessage":
    return operateScope;
  case "SetMobileApplicationStatus", "ValidateAppDefinition", "PublishAppDefinition", "ArchiveAppDefinition",
      "GenerateAppDefinition", "PublishAppVersion", "WithdrawAppVersion", "SetDeviceStatus", "StartDeployment",
      "CompleteDeployment", "RollbackDeployment":
    return manageScope;
  default:
    return adminScope;
  }
}

/// Union of the scopes of the named roles, in canonical order.
string[] effectiveScopes(const Role[] roles, const string[] roleIds) {
  return knownScopes.filter!(s => roles.any!(r => roleIds.canFind(r.id.value) && r.scopes.canFind(s))).array;
}

///
unittest {
  mixin(ShowTest!("authorization"));

  assert(accessTo("SyncSessions") == accessTo("sync-sessions"));
  assert(accessTo("Devices").write == manageScope && accessTo("Users").read == adminScope);
  assert(accessTo("files").write == operateScope && accessTo("files").remove == manageScope);
  assert(accessTo("Devices").remove == manageScope && accessTo("Users").remove == adminScope);
  assert(accessTo("somethingNew").read == adminScope); // deny by default
  assert(scopeOfAction("SendPushMessage") == operateScope && scopeOfAction("Unknown") == adminScope);

  Role a, b;
  a.id = RoleId("a");
  a.scopes = [manageScope, readScope];
  b.id = RoleId("b");
  b.scopes = [adminScope];
  assert(effectiveScopes([a, b], ["a"]) == [readScope, manageScope]);
  assert(effectiveScopes([a, b], []) == []);
}
