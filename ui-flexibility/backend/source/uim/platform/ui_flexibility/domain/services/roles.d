/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Built-in roles and the scopes of a user (the union of the scopes of the
/// assigned roles, normalized).
module uim.platform.ui_flexibility.domain.services.roles;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

enum string administratorRole = "Administrator";
enum string viewerRole = "Viewer";
enum string endUserRole = "EndUser";

struct RoleDefinition {
  string id;
  string name;
  string description;
  string[] scopes;
}

/// The built-in roles (also the XSUAA role templates).
RoleDefinition[] builtInRoleDefinitions() {
  return [
    RoleDefinition(viewerRole, "Viewer", "Read applications, adaptations, variants and versions", [readScope]),
    RoleDefinition(endUserRole, "End User", "Personalize apps: own views, columns and settings",
      [readScope, personalizeScope]),
    RoleDefinition("KeyUser", "Key User", "Adapt apps for all users in the draft (CUSTOMER layer); personalize",
      [readScope, personalizeScope, adaptScope]),
    RoleDefinition("Publisher", "Adaptation Publisher", "Activate and discard drafts, reactivate versions; adapt",
      [readScope, personalizeScope, adaptScope, publishScope]),
    RoleDefinition("Manager", "Flexibility Manager",
      "Register applications and maintain delivered content; publish and adapt",
      [readScope, personalizeScope, adaptScope, publishScope, manageScope]),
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
  assert(defs.length == 6 && defs[$ - 1].scopes == knownScopes && isBuiltInRole("KeyUser") && !isBuiltInRole("x"));
  foreach (d; defs)
    assert(normalizeScopes(d.scopes) == d.scopes, d.id);
  Role viewer, keyUser;
  viewer.id = RoleId("Viewer");
  viewer.scopes = ["Read"];
  keyUser.id = RoleId("ku");
  keyUser.scopes = ["Adapt"];
  assert(effectiveScopes([viewer, keyUser], ["Viewer", "ku", "ghost"]) == ["Read", "Personalize", "Adapt"]);
  assert(effectiveScopes([viewer], []).length == 0);
}
