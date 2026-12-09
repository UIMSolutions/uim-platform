/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Built-in roles and the scopes of a user (the union of the scopes of the
/// assigned roles, normalized).
module uim.platform.destination.domain.services.roles;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

enum string administratorRole = "Administrator";
enum string viewerRole = "Viewer";
/// Role of new users without roles.
enum string defaultUserRole = viewerRole;

struct RoleDefinition {
  string id;
  string name;
  string description;
  string[] scopes;
}

/// The built-in roles (also the XSUAA role templates).
RoleDefinition[] builtInRoleDefinitions() {
  return [
    RoleDefinition(viewerRole, "Viewer", "Read destinations, fragments and certificates (without secrets) and the KPIs",
      [readScope]),
    RoleDefinition("Consumer", "Destination Consumer",
      "Find destinations with their credentials, auth tokens and certificates (applications, integrations)",
      [readScope, lookupScope]),
    RoleDefinition("DestinationAdministrator", "Destination Administrator",
      "Maintain destinations, fragments and certificates, check connections, import, demo content",
      [readScope, lookupScope, manageScope]),
    RoleDefinition(administratorRole, "Administrator",
      "Everything, including users, roles, the audit log and the tenants", knownScopes.dup)
  ];
}

bool isBuiltInRole(string id) {
  return builtInRoleDefinitions.any!(r => r.id == id);
}

/// The scopes granted by the role ids (unknown role ids grant nothing).
string[] effectiveScopes(const Role[] roles, const string[] roleIds) {
  string[] scopes;
  foreach (r; roles)
    if (roleIds.canFind(r.id.value))
      scopes ~= r.scopes;
  return normalizeScopes(scopes);
}

///
unittest {
  auto defs = builtInRoleDefinitions();
  assert(defs.length == 4 && defs[$ - 1].scopes == knownScopes && isBuiltInRole("Consumer") && !isBuiltInRole("x"));
  foreach (d; defs)
    assert(normalizeScopes(d.scopes) == d.scopes, d.id);
  Role viewer, mgr;
  viewer.id = RoleId("Viewer");
  viewer.scopes = ["Read"];
  mgr.id = RoleId("mgr");
  mgr.scopes = ["Manage"];
  assert(effectiveScopes([viewer, mgr], ["Viewer", "mgr", "ghost"]) == ["Read", "Lookup", "Manage"]);
  assert(effectiveScopes([viewer], []).length == 0);
}
