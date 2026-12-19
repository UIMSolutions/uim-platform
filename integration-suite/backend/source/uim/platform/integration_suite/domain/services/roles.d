/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Built-in roles and the scopes of a user (the union of the scopes of the
/// assigned roles, normalized).
module uim.platform.integration_suite.domain.services.roles;

import uim.platform.integration_suite;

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
    RoleDefinition(viewerRole, "Viewer",
      "Read the integration content, APIs, queues, trading partners, the message monitor and the KPIs", [readScope]),
    RoleDefinition("Operator", "Integration Operator",
      "Deploy and undeploy flows, send test messages, retry failed messages, publish events, purge queues",
      [readScope, operateScope]),
    RoleDefinition("IntegrationDeveloper", "Integration Developer",
      "Maintain packages, flows, message mappings, API proxies and products, queues, subscriptions and partners",
      [readScope, operateScope, developScope]),
    RoleDefinition("IntegrationManager", "Integration Manager",
      "Webhooks, service accounts, deleting message logs, demo content and housekeeping",
      [readScope, operateScope, developScope, configureScope]),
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
  assert(defs.length == 5 && defs[$ - 1].scopes == knownScopes && isBuiltInRole("IntegrationDeveloper") && !isBuiltInRole("x"));
  foreach (d; defs)
    assert(normalizeScopes(d.scopes) == d.scopes, d.id);
  Role viewer, rel;
  viewer.id = RoleId("Viewer");
  viewer.scopes = ["Read"];
  rel.id = RoleId("cfg");
  rel.scopes = ["Configure"];
  assert(effectiveScopes([viewer, rel], ["Viewer", "cfg", "ghost"]) == ["Read", "Operate", "Develop", "Configure"]);
  assert(effectiveScopes([viewer], []).length == 0);
}
