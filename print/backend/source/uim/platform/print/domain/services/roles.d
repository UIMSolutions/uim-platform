/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Built-in roles and the scopes of a user (the union of the scopes of the
/// assigned roles, normalized).
module uim.platform.print.domain.services.roles;

import uim.platform.print;

mixin(ShowModule!());

@safe:

enum string administratorRole = "Administrator";
enum string viewerRole = "Viewer";
enum string printUserRole = "PrintUser";

struct RoleDefinition {
  string id;
  string name;
  string description;
  string[] scopes;
}

/// The built-in roles (also the XSUAA role templates).
RoleDefinition[] builtInRoleDefinitions() {
  return [
    RoleDefinition(viewerRole, "Viewer", "Read queues, printers, documents and print tasks", [readScope]),
    RoleDefinition(printUserRole, "Print User", "Upload documents and submit print tasks; manage the own tasks",
      [readScope, printScope]),
    RoleDefinition("Operator", "Print Operator", "Operate queues and print tasks of all users; set printer states",
      [readScope, printScope, operateScope]),
    RoleDefinition("PrintManager", "Print Manager", "Maintain queues, printers and print clients; issue client tokens",
      [readScope, printScope, operateScope, manageScope]),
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
  assert(effectiveScopes([viewer, op], ["Viewer", "op", "ghost"]) == ["Read", "Print", "Operate"]);
  assert(effectiveScopes([viewer], []).length == 0);
}
