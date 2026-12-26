/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Users, roles (KymaUserAdmin) and tenants (KymaTenantAdmin, provider tenant):
///
///   GET, POST          /api/v1/admin/users            PATCH, DELETE /api/v1/admin/users/:id
///   POST               /api/v1/admin/users/:id/password   {password?} → {initialPassword}
///   POST               /api/v1/admin/users/:id/unlock
///   GET, POST          /api/v1/admin/roles            PATCH, DELETE /api/v1/admin/roles/:id
///   GET                /api/v1/admin/scopes
///   GET, POST          /api/v1/admin/tenants          PATCH, DELETE /api/v1/admin/tenants/:id
///   POST               /api/v1/admin/tenants/:id/suspend | activate
///
/// Users and roles exist with the built-in login only.
module uim.platform.kyma.presentation.http.controllers.administration;

import vibe.http.router : URLRouter;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class AdministrationController {
  protected SecurityGate gate;
  protected KymaPorts ports;

  this(SecurityGate gate, KymaPorts ports) {
    this.gate = gate;
    this.ports = ports;
  }

  void registerRoutes(URLRouter router, string prefix = "/api/v1") {
    auto base = prefix ~ "/admin";
    if (gate.mode == AuthMode.jwt) {
      registerUsers(router, base ~ "/users");
      registerRoles(router, base);
    }
    registerTenants(router, base ~ "/tenants");
  }

  protected void registerUsers(URLRouter router, string base) {
    router.get(base, (req, res) => respond(res, () {
      writeJson(res, 200, itemsJson(ports.users.list(gate.identify(req).caller).map!(u => userJson(u)).array));
    }));
    router.post(base, (req, res) => respond(res, () {
      auto who = gate.identify(req).caller;
      auto body = jsonBody(req);
      string initial;
      auto user = ports.users.create(who, fieldString(body, "id"), decodeBody!UserSpec(body),
        fieldString(body, "password"), initial);
      writeJson(res, 201, userJson(user).set("initialPassword", initial));
    }));
    router.patch(base ~ "/:id", (req, res) => respond(res, () {
      auto who = gate.identify(req).caller;
      auto id = UserAccountId(req.params["id"]);
      UserSpec current;
      assignMatching(current, ports.users.get(who, id));
      writeJson(res, 200, userJson(ports.users.update(who, id, decodeBody!UserSpec(jsonBody(req), current))));
    }));
    router.delete_(base ~ "/:id", (req, res) => respond(res, () {
      ports.users.remove(gate.identify(req).caller, UserAccountId(req.params["id"]));
      writeNothing(res);
    }));
    router.post(base ~ "/:id/password", (req, res) => respond(res, () {
      auto initial = ports.users.resetPassword(gate.identify(req).caller, UserAccountId(req.params["id"]),
        fieldString(jsonBody(req), "password"));
      writeJson(res, 200, Json.emptyObject.set("initialPassword", initial));
    }));
    router.post(base ~ "/:id/unlock", (req, res) => respond(res, () {
      writeJson(res, 200, userJson(ports.users.unlock(gate.identify(req).caller, UserAccountId(req.params["id"]))));
    }));
  }

  protected void registerRoles(URLRouter router, string base) {
    router.get(base ~ "/scopes", (req, res) => respond(res, () {
      gate.identify(req).require(userAdminScope);
      writeJson(res, 200, itemsJson(knownScopes.map!(s => Json(s)).array));
    }));
    router.get(base ~ "/roles", (req, res) => respond(res, () {
      writeJson(res, 200, itemsJson(ports.roles.list(gate.identify(req).caller).map!(r => encode(r, true)).array));
    }));
    router.post(base ~ "/roles", (req, res) => respond(res, () {
      auto who = gate.identify(req).caller;
      auto body = jsonBody(req);
      writeJson(res, 201, encode(ports.roles.create(who, fieldString(body, "id"), decodeBody!RoleSpec(body)), true));
    }));
    router.patch(base ~ "/roles/:id", (req, res) => respond(res, () {
      auto who = gate.identify(req).caller;
      auto id = RoleId(req.params["id"]);
      RoleSpec current;
      assignMatching(current, ports.roles.get(who, id));
      writeJson(res, 200, encode(ports.roles.update(who, id, decodeBody!RoleSpec(jsonBody(req), current)), true));
    }));
    router.delete_(base ~ "/roles/:id", (req, res) => respond(res, () {
      ports.roles.remove(gate.identify(req).caller, RoleId(req.params["id"]));
      writeNothing(res);
    }));
  }

  protected void registerTenants(URLRouter router, string base) {
    router.get(base, (req, res) => respond(res, () {
      writeJson(res, 200, itemsJson(ports.tenants.list(gate.identify(req).caller).map!(t => tenantJson(t)).array));
    }));
    router.post(base, (req, res) => respond(res, () {
      auto who = gate.identify(req).caller;
      string initial;
      auto entry = ports.tenants.create(who, decodeBody!CreateTenantRequest(jsonBody(req)), initial);
      writeJson(res, 201, tenantJson(entry).set("initialPassword", initial));
    }));
    router.patch(base ~ "/:id", (req, res) => respond(res, () {
      writeJson(res, 200, tenantJson(ports.tenants.rename(gate.identify(req).caller,
          TenantEntryId(req.params["id"]), fieldString(jsonBody(req), "name"))));
    }));
    router.delete_(base ~ "/:id", (req, res) => respond(res, () {
      ports.tenants.remove(gate.identify(req).caller, TenantEntryId(req.params["id"]));
      writeNothing(res);
    }));
    registerStatus(router, base ~ "/:id/suspend", TenantStatus.suspended);
    registerStatus(router, base ~ "/:id/activate", TenantStatus.active);
  }

  protected void registerStatus(URLRouter router, string path, TenantStatus status) {
    router.post(path, (req, res) => respond(res, () {
      writeJson(res, 200, tenantJson(ports.tenants.setStatus(gate.identify(req).caller,
          TenantEntryId(req.params["id"]), status)));
    }));
  }

  protected Json tenantJson(TenantEntry t) {
    return encode(t, true).set("provider", ports.tenantDirectory.isProvider(t.target));
  }
}

/// A user without credentials.
Json userJson(UserAccount u) {
  auto full = encode(u, true);
  auto j = Json.emptyObject;
  foreach (key; ["id", "displayName", "email", "language", "roles", "locked", "mustChangePassword", "lastLoginAt",
      "createdAt", "updatedAt"])
    j[key] = full[key];
  j["temporarilyLocked"] = !u.locked && u.isLockedAt(nowStdTime());
  return j;
}

///
unittest {
  mixin(ShowTest!("userJson"));

  auto u = UserAccount(TenantId("t"), UserAccountId("ada"));
  u.passwordHash = "secret-hash";
  u.securityStamp = "secret-stamp";
  assert(!userJson(u).toString.canFind("secret"));
}
