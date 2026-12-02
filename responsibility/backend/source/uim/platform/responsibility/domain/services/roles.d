/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Built-in roles and the scopes of a user (the union of the scopes of the
/// assigned roles, normalized).
module uim.platform.responsibility.domain.services.roles;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

enum string administratorRole = "Administrator";
enum string viewerRole = "Viewer";
enum string developerRole = "Developer";

struct RoleDefinition {
  string id;
  string name;
  string description;
  string[] scopes;
}

/// The built-in roles (also the XSUAA role templates).
RoleDefinition[] builtInRoleDefinitions() {
  return [
    RoleDefinition(viewerRole, "Viewer", "Read workspaces, compute, notebooks, jobs, data and models", [readScope]),
    RoleDefinition(developerRole, "Developer", "Data engineering and data science: notebooks, jobs, tables, experiments and models; own clusters and runs",
      [readScope, developScope]),
    RoleDefinition("Operator", "Platform Operator", "Start and stop every cluster and SQL warehouse, run and cancel every job, promote models",
      [readScope, developScope, operateScope]),
    RoleDefinition("PlatformManager", "Platform Manager", "Maintain workspaces, clusters, SQL warehouses and data products",
      [readScope, developScope, operateScope, manageScope]),
    RoleDefinition(administratorRole, "Administrator", "Everything, including users, roles and the audit log",
      knownScopes.dup)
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
  assert(defs.length == 5 && defs[$ - 1].scopes == knownScopes && isBuiltInRole("Operator") && !isBuiltInRole("x"));
  foreach (d; defs)
    assert(normalizeScopes(d.scopes) == d.scopes, d.id);
  Role viewer, op;
  viewer.id = RoleId("Viewer");
  viewer.scopes = ["Read"];
  op.id = RoleId("op");
  op.scopes = ["Operate"];
  assert(effectiveScopes([viewer, op], ["Viewer", "op", "ghost"]) == ["Read", "Develop", "Operate"]);
  assert(effectiveScopes([viewer], []).length == 0);
}
