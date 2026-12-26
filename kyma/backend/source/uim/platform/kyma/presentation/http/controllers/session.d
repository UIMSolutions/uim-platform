/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The own session:
///
///   GET   /api/v1/session            public: mode, languages; with a login also user, tenant, scopes
///   POST  /api/v1/session/login      {userName, password, tenant?, token?} → session cookie
///                                    (token: true also returns a bearer token for API clients)
///   POST  /api/v1/session/logout     removes the cookie
///   POST  /api/v1/session/password   {currentPassword, newPassword}; ends all other sessions
///   PATCH /api/v1/session/profile    {displayName, email, language, theme, density}
///
/// Login, password and profile exist in jwt mode only; with XSUAA the identity
/// provider is responsible for them.
module uim.platform.kyma.presentation.http.controllers.session;

import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class SessionController {
  protected SecurityGate gate;
  protected KymaPorts ports;
  protected KymaConfig config;

  this(SecurityGate gate, KymaPorts ports, KymaConfig config) {
    this.gate = gate;
    this.ports = ports;
    this.config = config;
  }

  void registerRoutes(URLRouter router, string prefix = "/api/v1") {
    auto base = prefix ~ "/session";
    router.get(base, &show);
    router.post(base ~ "/login", &login);
    router.post(base ~ "/logout", &logout);
    router.post(base ~ "/password", &password);
    router.patch(base ~ "/profile", &profile);
  }

  void show(HTTPServerRequest req, HTTPServerResponse res) {
    respond(res, () {
      RequestIdentity who;
      try
        who = gate.authenticate(req);
      catch (KymaException e) {
        auto j = describeMode().set("authenticated", false);
        if (e.code != "LoginRequired")
          j["reason"] = errorCode(e);
        return writeJson(res, 200, j);
      }
      writeJson(res, 200, describeSession(who));
    });
  }

  void login(HTTPServerRequest req, HTTPServerResponse res) {
    respond(res, () {
      requireBuiltInLogin();
      requireSameOrigin(req);
      auto body = jsonBody(req);
      LoginRequest r;
      r.tenantId = idOf!TenantId(fieldString(body, "tenant", config.defaultTenant).strip);
      r.userName = fieldString(body, "userName");
      r.password = fieldString(body, "password");
      auto session = ports.authentication.login(r);
      auto token = gate.openSession(req, res, session.user);
      auto j = describeSession(identityOf(session));
      if (fieldBool(body, "token"))
        j["token"] = token;
      writeJson(res, 200, j);
    });
  }

  void logout(HTTPServerRequest req, HTTPServerResponse res) {
    respond(res, () {
      requireSameOrigin(req);
      gate.closeSession(req, res);
      writeNothing(res);
    });
  }

  void password(HTTPServerRequest req, HTTPServerResponse res) {
    respond(res, () {
      requireBuiltInLogin();
      auto who = gate.authenticate(req);
      auto body = jsonBody(req);
      auto session = ports.authentication.changePassword(who.tenantId, who.account.id,
        fieldString(body, "currentPassword"), fieldString(body, "newPassword"));
      gate.openSession(req, res, session.user);
      writeJson(res, 200, describeSession(identityOf(session)));
    });
  }

  void profile(HTTPServerRequest req, HTTPServerResponse res) {
    respond(res, () {
      requireBuiltInLogin();
      auto who = gate.authenticate(req);
      ProfileSpec current;
      assignMatching(current, who.account);
      auto session = ports.authentication.updateProfile(who.tenantId, who.account.id,
        decodeBody!ProfileSpec(jsonBody(req), current));
      writeJson(res, 200, describeSession(identityOf(session)));
    });
  }

  // ── helpers ────────────────────────────────────────────────────────────

  protected void requireBuiltInLogin() {
    if (gate.mode != AuthMode.jwt)
      throw new KymaNotFoundException("The built-in login is not active (authMode " ~ enumText(gate.mode) ~ ")")
        .withCode("LoginDisabled");
  }

  protected static RequestIdentity identityOf(AccessSession session) {
    RequestIdentity who;
    who.tenantId = session.user.tenantId;
    who.userId = UserId(session.user.id.value);
    who.userName = session.user.displayName;
    who.scopes = session.scopes;
    who.account = session.user;
    return who;
  }

  protected Json describeMode() {
    auto languages = Json.emptyArray;
    foreach (l; supportedLanguages)
      languages ~= Json(l);
    return Json.emptyObject
      .set("mode", enumText(gate.mode))
      .set("languages", languages)
      .set("defaultTenant", gate.mode == AuthMode.jwt ? config.defaultTenant : "")
      .set("consolePath", config.consolePath)
      .set("minPasswordLength", config.accessPolicy.minPasswordLength);
  }

  protected Json describeSession(RequestIdentity who) {
    auto directory = ports.tenantDirectory;
    auto scopes = Json.emptyArray;
    foreach (s; who.scopes)
      scopes ~= Json(s);
    auto user = Json.emptyObject.set("id", idText(who.userId)).set("displayName", who.userName);
    if (!who.account.isNull) {
      ProfileSpec settings;
      assignMatching(settings, who.account);
      foreach (key, value; encode(settings).get!(Json[string]))
        user[key] = value;
      auto roles = Json.emptyArray;
      foreach (r; who.account.roles)
        roles ~= Json(r);
      user["roles"] = roles;
      user["mustChangePassword"] = who.account.mustChangePassword;
      user["lastLoginAt"] = isoTime(who.account.lastLoginAt);
    }
    return describeMode()
      .set("authenticated", true)
      .set("tenant", Json.emptyObject
          .set("id", idText(who.tenantId))
          .set("name", directory.nameOf(who.tenantId))
          .set("provider", directory.isProvider(who.tenantId)))
      .set("user", user)
      .set("scopes", scopes);
  }
}
