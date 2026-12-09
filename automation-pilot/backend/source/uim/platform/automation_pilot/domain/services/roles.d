/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Built-in roles and the scopes of a user (the union of the scopes of the
/// assigned roles, normalized).
module uim.platform.automation_pilot.domain.services.roles;

import uim.platform.automation_pilot;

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
    RoleDefinition(viewerRole, "Viewer", "Read projects, pipelines, builds, deployments and the KPIs", [readScope]),
    RoleDefinition("Developer", "Developer",
      "Maintain projects, dev spaces, bindings and pipelines, run builds and use Joule", [readScope, developScope]),
    RoleDefinition("DevOpsEngineer", "DevOps Engineer",
      "Deploy builds to development and test, request production releases",
      [readScope, developScope, deployScope]),
    RoleDefinition("ReleaseManager", "Release Manager",
      "Approve or reject production releases, roll back, archive projects, demo content",
      [readScope, developScope, deployScope, releaseScope]),
    RoleDefinition(administratorRole, "Administrator",
      "Everything, including users, roles, templates, the audit log and the tenants", knownScopes.dup)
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
  assert(defs.length == 5 && defs[$ - 1].scopes == knownScopes && isBuiltInRole("Developer") && !isBuiltInRole("x"));
  foreach (d; defs)
    assert(normalizeScopes(d.scopes) == d.scopes, d.id);
  Role viewer, rel;
  viewer.id = RoleId("Viewer");
  viewer.scopes = ["Read"];
  rel.id = RoleId("rel");
  rel.scopes = ["Release"];
  assert(effectiveScopes([viewer, rel], ["Viewer", "rel", "ghost"]) == ["Read", "Develop", "Deploy", "Release"]);
  assert(effectiveScopes([viewer], []).length == 0);
}
