/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Built-in roles and the scopes of a user (the union of the scopes of the
/// assigned roles, normalized).
module uim.platform.alert_notification.domain.services.roles;

import uim.platform.alert_notification;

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
      "Read conditions, actions, subscriptions, events, deliveries and the KPIs", [readScope]),
    RoleDefinition("EventProducer", "Event Producer", "Send alert events (applications, pipelines)",
      [readScope, produceScope]),
    RoleDefinition("AlertOperator", "Alert Operator",
      "Enable, disable and snooze subscriptions and actions, send test notifications, retry deliveries",
      [readScope, produceScope, operateScope]),
    RoleDefinition("AlertManager", "Alert Manager",
      "Maintain conditions, actions and subscriptions, remove events, housekeeping and demo content",
      [readScope, produceScope, operateScope, configureScope]),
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
  assert(defs.length == 5 && defs[$ - 1].scopes == knownScopes && isBuiltInRole("AlertOperator") && !isBuiltInRole("x"));
  foreach (d; defs)
    assert(normalizeScopes(d.scopes) == d.scopes, d.id);
  Role viewer, cfg;
  viewer.id = RoleId("Viewer");
  viewer.scopes = ["Read"];
  cfg.id = RoleId("cfg");
  cfg.scopes = ["Configure"];
  assert(effectiveScopes([viewer, cfg], ["Viewer", "cfg", "ghost"]) == ["Read", "Produce", "Operate", "Configure"]);
  assert(effectiveScopes([viewer], []).length == 0);
}
