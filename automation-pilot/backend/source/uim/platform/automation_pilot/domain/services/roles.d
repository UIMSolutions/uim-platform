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
    RoleDefinition(viewerRole, "Viewer", "Read catalogs, commands, executions, schedules, triggers and the KPIs", [readScope]),
    RoleDefinition("Operator", "Operator",
      "Execute commands, approve or reject waiting steps, cancel and retry executions, publish events",
      [readScope, executeScope]),
    RoleDefinition("Developer", "Developer",
      "Design catalogs, commands, input sets, schedules and triggers", [readScope, executeScope, designScope]),
    RoleDefinition("AutomationManager", "Automation Manager",
      "Service accounts and their secrets, the built-in catalog, deleting executions, demo content and housekeeping",
      [readScope, executeScope, designScope, configureScope]),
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
  assert(defs.length == 5 && defs[$ - 1].scopes == knownScopes && isBuiltInRole("Operator") && !isBuiltInRole("x"));
  foreach (d; defs)
    assert(normalizeScopes(d.scopes) == d.scopes, d.id);
  Role viewer, rel;
  viewer.id = RoleId("Viewer");
  viewer.scopes = ["Read"];
  rel.id = RoleId("cfg");
  rel.scopes = ["Configure"];
  assert(effectiveScopes([viewer, rel], ["Viewer", "cfg", "ghost"]) == ["Read", "Execute", "Design", "Configure"]);
  assert(effectiveScopes([viewer], []).length == 0);
}
