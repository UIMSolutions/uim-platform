/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Built-in roles and the scopes of a user (the union of the scopes of the
/// assigned roles, normalized).
module uim.platform.customer_identity.domain.services.roles;

import uim.platform.customer_identity;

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
    RoleDefinition(viewerRole, "Viewer", "Read customers, their consents and activity, the configuration and the KPIs",
      [readScope]),
    RoleDefinition("SupportAgent", "Support Agent",
      "Customer care: lock and unlock customers, send password resets, revoke sessions, record consents",
      [readScope, supportScope]),
    RoleDefinition("CustomerManager", "Customer Manager",
      "Create, change and erase customers, link identities, export customer data",
      [readScope, authenticateScope, supportScope, manageScope]),
    RoleDefinition("IdentityArchitect", "Identity Architect",
      "Identity providers, screen sets, site policies, consent statements, applications and housekeeping",
      [readScope, authenticateScope, supportScope, manageScope, configureScope]),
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
  assert(defs.length == 5 && defs[$ - 1].scopes == knownScopes && isBuiltInRole("SupportAgent") && !isBuiltInRole("x"));
  foreach (d; defs)
    assert(normalizeScopes(d.scopes) == d.scopes, d.id);
  Role viewer, rel;
  viewer.id = RoleId("Viewer");
  viewer.scopes = ["Read"];
  rel.id = RoleId("cfg");
  rel.scopes = ["Configure"];
  assert(effectiveScopes([viewer, rel], ["Viewer", "cfg", "ghost"]) == ["Read", "Authenticate", "Support", "Manage", "Configure"]);
  assert(effectiveScopes([viewer], []).length == 0);
}
