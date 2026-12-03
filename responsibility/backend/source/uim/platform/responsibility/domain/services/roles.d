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
    RoleDefinition(viewerRole, "Viewer", "Read teams, responsibilities and determination logs; simulate determinations",
      [readScope]),
    RoleDefinition("Determiner", "Agent Determination", "Determine responsible agents (applications and technical users)",
      [readScope, determineScope]),
    RoleDefinition("TeamManager", "Team Manager", "Maintain team categories, team types, teams, members and functions",
      [readScope, maintainScope]),
    RoleDefinition("ResponsibilityManager", "Responsibility Manager",
      "Maintain the organization, contexts, rules and definitions; determine agents",
      [readScope, determineScope, maintainScope, configureScope]),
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
  assert(defs.length == 5 && defs[$ - 1].scopes == knownScopes && isBuiltInRole("TeamManager") && !isBuiltInRole("x"));
  foreach (d; defs)
    assert(normalizeScopes(d.scopes) == d.scopes, d.id);
  Role viewer, cfg;
  viewer.id = RoleId("Viewer");
  viewer.scopes = ["Read"];
  cfg.id = RoleId("cfg");
  cfg.scopes = ["Configure"];
  assert(effectiveScopes([viewer, cfg], ["Viewer", "cfg", "ghost"]) == ["Read", "Maintain", "Configure"]);
  assert(effectiveScopes([viewer], []).length == 0);
}
