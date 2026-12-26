/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Login and own account:
///   GET   /auth/config    {mode, loginRequired, languages …}                        public
///   POST  /auth/login     {username, password, tenant?} → {access_token, expires_in, user}  public
///   GET   /auth/me        the caller
///   PATCH /auth/me        {displayName?, email?, language?}
///   POST  /auth/password  {currentPassword, newPassword} → new session
///   POST  /auth/logout
module uim.platform.agentry.presentation.http.controllers.session;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class SessionController {
  protected AgentryPorts ports;
  protected AgentryConfig config;

  this(AgentryPorts ports, AgentryConfig config) {
    this.ports = ports;
    this.config = config;
  }

  /// Reachable without a session.
  void registerPublicRoutes(URLRouter router) {
    router.get("/auth/config", &settings);
    router.post("/auth/login", &login);
  }

  /// Behind the SecurityGate.
  void registerRoutes(URLRouter router) {
    router.get("/auth/me", &me);
    router.patch("/auth/me", &changeProfile);
    router.post("/auth/password", &changePassword);
    router.post("/auth/logout", &logout);
  }

  void settings(HTTPServerRequest req, HTTPServerResponse res) {
    send(res, 200, Json.emptyObject.set("mode", config.authMode).set("loginRequired", config.authMode == "jwt")
        .set("defaultTenant", config.defaultTenant).set("minPasswordLength", config.minPasswordLength)
        .set("languages", textsToJson(supportedLanguages)));
  }

  void login(HTTPServerRequest req, HTTPServerResponse res) {
    if (config.authMode != "jwt")
      return writeErrorBody(res, 404, "LoginDisabled", "The built-in login is not active");
    auto body = bodyOf(req);
    auto tenant = body.fieldString("tenant").strip;
    auto result = ports.access.login(LoginRequest(tenantIdOf(tenant.length ? tenant : config.defaultTenant),
        body.fieldString("username"), body.fieldString("password")));
    if (!result.success)
      return writeErrorBody(res, 401, result.errorCode, result.message);
    send(res, 200, sessionJson(result));
  }

  void me(HTTPServerRequest req, HTTPServerResponse res) {
    send(res, 200, callerJson(identityOf(req)));
  }

  void changeProfile(HTTPServerRequest req, HTTPServerResponse res) {
    auto caller = identityOf(req);
    if (caller.user.isNull)
      return notLocal(res);
    auto body = bodyOf(req);
    auto u = caller.user;
    auto r = ports.access.updateProfile(caller.tenantId, u.id.value, body.fieldString("displayName", u.displayName),
      body.fieldString("email", u.email), body.fieldString("language", u.language));
    if (!r.isSuccess)
      return writeErrorBody(res, httpStatusOf(r), "InvalidProfile", r.message);
    caller.user = ports.users.get(caller.tenantId, u.id.value);
    send(res, 200, callerJson(caller));
  }

  void changePassword(HTTPServerRequest req, HTTPServerResponse res) {
    auto caller = identityOf(req);
    if (caller.user.isNull)
      return notLocal(res);
    auto body = bodyOf(req);
    auto r = ports.access.changePassword(caller.tenantId, caller.user.id.value, body.fieldString("currentPassword"),
      body.fieldString("newPassword"));
    if (!r.success)
      return writeErrorBody(res, 400, r.errorCode, r.message);
    send(res, 200, sessionJson(r));
  }

  void logout(HTTPServerRequest req, HTTPServerResponse res) {
    auto caller = identityOf(req);
    if (!caller.user.isNull)
      ports.access.logout(caller.claims);
    send(res, 200, Json.emptyObject.set("success", true));
  }

  protected void notLocal(HTTPServerResponse res) {
    writeErrorBody(res, 404, "NotLocal", "The user is not managed by this service");
  }

  protected Json sessionJson(SessionResult r) {
    RequestIdentity i;
    i.tenantId = r.user.tenantId;
    i.userId = UserId(r.user.id.value);
    i.user = r.user;
    i.scopes = r.scopes;
    return Json.emptyObject.set("access_token", r.token).set("token_type", "bearer").set("expires_in", r.expiresIn)
      .set("user", callerJson(i));
  }

  protected Json callerJson(RequestIdentity i) {
    return Json.emptyObject.set("id", i.userId.idText)
      .set("displayName", i.user.displayName.length ? i.user.displayName : i.userId.idText)
      .set("email", i.user.email).set("language", i.user.isNull ? "" : i.user.language)
      .set("tenant", i.tenantId.idText).set("isProvider", ports.tenants.isProvider(i.tenantId))
      .set("roles", textsToJson(i.user.roles)).set("scopes", textsToJson(i.scopes))
      .set("mustChangePassword", !i.user.isNull && i.user.mustChangePassword);
  }

  /// The JSON object of the request, empty if there is none.
  protected static Json bodyOf(HTTPServerRequest req) {
    try {
      auto j = req.json;
      return j.type == Json.Type.object ? j : Json.emptyObject;
    } catch (Exception)
      return Json.emptyObject;
  }

  protected static void send(HTTPServerResponse res, int status, Json body) {
    res.headers["Cache-Control"] = "no-store";
    res.writeJsonBody(body, status);
  }
}
