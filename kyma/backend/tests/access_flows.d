/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end scenarios of login, users, roles and tenants on the wired container.
module access_flows;

version (unittest):

import uim.platform.kyma;

@safe:

private Container memoryContainer() {
  KymaConfig cfg;
  cfg.storage = "memory";
  cfg.passwordIterations = 1000;
  cfg.accessPolicy.maxFailedLogins = 3;
  return buildContainer(cfg);
}

/// Status of the KymaException thrown by the action, 0 if it succeeds.
private int statusOf(scope void delegate() @safe action) {
  try
    action();
  catch (KymaException e)
    return e.status;
  return 0;
}

private enum provider = TenantId("default");

private AccessSession login(KymaPorts p, string tenant, string user, string password) {
  return p.authentication.login(LoginRequest(idOf!TenantId(tenant), user, password));
}

private KymaCaller callerOf(AccessSession s) {
  return KymaCaller(s.user.tenantId, UserId(s.user.id.value), s.scopes);
}

/// Login, password change and session invalidation.
unittest {
  auto p = memoryContainer().ports;
  auto initial = p.tenantDirectory.bootstrap("admin", "");
  assert(initial.length >= 10 && p.tenantDirectory.bootstrap("admin", "") == "", "only once");

  assert(statusOf(() { login(p, "default", "admin", "wrong password"); }) == 401);
  assert(statusOf(() { login(p, "default", "nobody", initial); }) == 401);
  assert(statusOf(() { login(p, "unknown", "admin", initial); }) == 401);
  assert(statusOf(() { login(p, "", "admin", initial); }) == 401);

  auto s = login(p, "default", " Admin ", initial);
  assert(s.user.mustChangePassword && s.scopes == knownScopes);
  auto id = s.user.id;
  auto stamp = s.user.securityStamp;
  p.authentication.resume(provider, id, stamp);

  assert(statusOf(() { p.authentication.changePassword(provider, id, "nope", "a new long password"); }) == 403);
  assert(statusOf(() { p.authentication.changePassword(provider, id, initial, "short"); }) == 422);
  assert(statusOf(() { p.authentication.changePassword(provider, id, initial, initial); }) == 422);
  auto changed = p.authentication.changePassword(provider, id, initial, "a new long password");
  assert(!changed.user.mustChangePassword);
  assert(statusOf(() { p.authentication.resume(provider, id, stamp); }) == 401, "old sessions end");
  assert(statusOf(() { login(p, "default", "admin", initial); }) == 401);

  // lock after repeated failures, even with the right password
  foreach (_; 0 .. 3)
    assert(statusOf(() { login(p, "default", "admin", "wrong password"); }) == 401);
  assert(statusOf(() { login(p, "default", "admin", "a new long password"); }) == 401);
}

/// Users and roles: no escalation, always an administrator.
unittest {
  auto p = memoryContainer().ports;
  p.tenantDirectory.bootstrap("admin", "a very long password");
  auto admin = callerOf(login(p, "default", "admin", "a very long password"));
  string initial;

  UserSpec spec;
  spec.roles = ["Developer"];
  p.users.create(admin, "dev", spec, "", initial);
  auto dev = callerOf(login(p, "default", "dev", initial));
  assert(dev.scopes == [viewerScope, developerScope]);
  assert(statusOf(() { p.users.list(dev); }) == 403);
  assert(statusOf(() { p.users.create(admin, "DEV", spec, "", initial); }) == 409);

  // a pure user administrator cannot obtain more than it has
  RoleSpec helpdesk;
  helpdesk.scopes = [viewerScope, userAdminScope];
  p.roles.create(admin, "Helpdesk", helpdesk);
  spec.roles = ["Helpdesk"];
  p.users.create(admin, "help", spec, "", initial);
  auto help = callerOf(login(p, "default", "help", initial));
  string ignored;
  spec.roles = ["Administrator"];
  assert(statusOf(() { p.users.create(help, "evil", spec, "", ignored); }) == 403);
  assert(statusOf(() { p.users.update(help, UserAccountId("help"), spec); }) == 403);
  assert(statusOf(() { p.users.resetPassword(help, UserAccountId("admin"), ""); }) == 403);
  assert(statusOf(() { p.users.remove(help, UserAccountId("admin")); }) == 403);
  helpdesk.scopes = knownScopes.dup;
  assert(statusOf(() { p.roles.update(help, RoleId("Helpdesk"), helpdesk); }) == 403);

  // roles
  assert(statusOf(() { p.roles.remove(admin, RoleId("Viewer")); }) == 409, "delivered");
  assert(statusOf(() { p.roles.remove(admin, RoleId("Helpdesk")); }) == 409, "in use");
  spec.roles = ["Nope"];
  assert(statusOf(() { p.users.create(admin, "x", spec, "", ignored); }) == 422);

  // role changes and locks apply to running sessions
  auto running = login(p, "default", "help", initial).user;
  helpdesk.scopes = [viewerScope];
  p.roles.update(admin, RoleId("Helpdesk"), helpdesk);
  assert(p.authentication.resume(provider, running.id, running.securityStamp).scopes == [viewerScope]);
  spec.roles = ["Helpdesk"];
  spec.locked = true;
  p.users.update(admin, running.id, spec);
  p.users.unlock(admin, running.id);
  assert(statusOf(() { p.authentication.resume(provider, running.id, running.securityStamp); }) == 401);

  // the last administrator stays
  assert(statusOf(() { p.users.remove(admin, UserAccountId("admin")); }) == 409);
  spec.locked = false;
  assert(statusOf(() { p.users.update(admin, UserAccountId("admin"), spec); }) == 409);
}

/// Tenants are isolated and only the provider maintains them.
unittest {
  auto p = memoryContainer().ports;
  p.tenantDirectory.bootstrap("admin", "a very long password");
  auto admin = callerOf(login(p, "default", "admin", "a very long password"));

  string initial;
  p.tenants.create(admin, CreateTenantRequest("acme", "ACME"), initial);
  auto acme = callerOf(login(p, "acme", "admin", initial));
  assert(acme.tenantId.value == "acme" && !acme.has(tenantAdminScope));
  assert(statusOf(() { p.tenants.list(acme); }) == 403);
  assert(statusOf(() { login(p, "default", "admin", initial); }) == 401, "accounts belong to a tenant");

  CreateEnvironmentRequest env;
  env.tenantId = acme.tenantId;
  env.actor = acme.userId;
  env.spec.name = "secret-runtime";
  env.spec.plan = KymaPlan.azure;
  auto created = p.environments.create(env);
  assert(created.isSuccess, created.message);
  assert(p.search.search(acme, "SECRET-run").length == 1);
  assert(p.search.search(admin, "secret-run").length == 0);
  assert(p.environments.get(provider, KymaEnvironmentId(created.id)).isNull);
  p.reconciler.reconcile(acme.tenantId);
  assert(p.notifications.list(acme).any!(n => n.kind == "settled" && n.arguments[1] == "secret-runtime"));
  assert(!p.notifications.list(admin).any!(n => n.arguments.canFind("secret-runtime")));

  // suspend → no login, no reconciliation; delete → no data
  auto id = TenantEntryId("acme");
  assert(statusOf(() { p.tenants.remove(admin, id); }) == 409);
  p.tenants.setStatus(admin, id, TenantStatus.suspended);
  assert(statusOf(() { login(p, "acme", "admin", initial); }) == 403);
  assert(p.tenantDirectory.activeTenants == [provider]);
  p.tenants.remove(admin, id);
  assert(p.environments.list(TenantId("acme")).length == 0);
  assert(statusOf(() { login(p, "acme", "admin", initial); }) == 401);
  assert(statusOf(() { p.tenants.setStatus(admin, TenantEntryId("default"), TenantStatus.suspended); }) == 409);
}
