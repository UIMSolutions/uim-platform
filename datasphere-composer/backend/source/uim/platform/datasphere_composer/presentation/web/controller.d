/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Server rendered web UI (Diet templates in views/, tabler.io, htmx) under /ui:
///
///   GET  /ui                          overview (KPIs, notifications, storage)
///   GET  /ui/login · POST /ui/login   built-in login (authMode "jwt"); POST /ui/logout
///   GET  /ui/lang/{en|de}?back=…      switch the language (cookie; also the user profile)
///   GET  /ui/aside                    default content of the right sidebar (htmx)
///   GET  /ui/files · POST /ui/files   file storage: list / upload (multipart)
///   GET  /ui/files/{id}/panel         details in the right sidebar (htmx)
///   GET  /ui/files/{id}/download      the content
///   POST /ui/files/{id}               rename, move, describe · POST /ui/files/{id}/delete
///   GET  /ui/users · POST /ui/users   users of the built-in login (Admin)
///   GET  /ui/users/{id}/panel         user details and effective rights (htmx)
///   POST /ui/users/{id}/roles|lock|unlock|delete
///   GET  /ui/roles · POST /ui/roles   roles and the rights matrix (Admin)
///   POST /ui/roles/{id}/rights/{scope} switch a right of a role (htmx: answers the row)
///   POST /ui/roles/{id}/delete
///
/// Authentication: jwt mode keeps the token of the built-in login in an
/// HttpOnly, SameSite=Strict cookie (path /ui); xsuaa mode takes the
/// Authorization header of the approuter; open mode trusts the caller.
/// The rights of a jwt session are read from the roles on every request, so
/// changed rights apply at once. Unsafe requests from another origin are
/// refused. The language comes from the cookie, the user profile or
/// Accept-Language (English, German).
module uim.platform.datasphere_composer.presentation.web.controller;

import vibe.http.common : Cookie, HTTPMethod;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, render;
import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

enum string sessionCookie = "dc_session";
enum string languageCookie = "dc_lang";
enum string flashCookie = "dc_flash";

/// Thrown to answer with a redirect (login, after a form post).
private class WebRedirect : Exception {
  string location;

  this(string location) {
    super("redirect");
    this.location = location;
  }
}

/// The settings of the web UI (from the configuration).
struct WebOptions {
  string root = "/ui";
  string defaultLanguage = "en";
  string apiRoot = "/api/v1/datasphere-composer";
  long tokenTtlSeconds = 3600;
  bool fiori; /// the Fiori app is served under /app
  size_t minPasswordLength = 10;
  string serviceVersion;
}

class WebController {
  protected ComposerPorts ports;
  protected SecuritySetup security;
  protected WebOptions options;
  protected string root;

  this(ComposerPorts ports, SecuritySetup security, WebOptions options) {
    this.ports = ports;
    this.security = security;
    this.options = options;
    this.root = "/" ~ options.root.strip("/");
  }

  void registerRoutes(URLRouter router) {
    router.get(root, &dashboard);
    router.get(root ~ "/", &dashboard);
    router.get(root ~ "/login", &loginPage);
    router.post(root ~ "/login", &login);
    router.post(root ~ "/logout", &logout);
    router.get(root ~ "/lang/:code", &switchLanguage);
    router.get(root ~ "/aside", &aside);
    router.get(root ~ "/files", &files);
    router.post(root ~ "/files", &upload);
    router.get(root ~ "/files/:id/panel", &filePanel);
    router.get(root ~ "/files/:id/download", &download);
    router.post(root ~ "/files/:id", &updateFile);
    router.post(root ~ "/files/:id/delete", &deleteFile);
    router.get(root ~ "/users", &users);
    router.post(root ~ "/users", &createUser);
    router.get(root ~ "/users/:id/panel", &userPanel);
    router.post(root ~ "/users/:id/roles", &assignRoles);
    router.post(root ~ "/users/:id/lock", &lockUser);
    router.post(root ~ "/users/:id/unlock", &unlockUser);
    router.post(root ~ "/users/:id/delete", &deleteUser);
    router.get(root ~ "/roles", &roles);
    router.post(root ~ "/roles", &createRole);
    router.post(root ~ "/roles/:id/rights/:scope", &switchRight);
    router.post(root ~ "/roles/:id/delete", &deleteRole);
    router.get(root ~ "/*", &notFound);
  }

  // ── pages ─────────────────────────────────────────────────────────────────

  void dashboard(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "dashboard", (ref WebSession s, ref WebPage p) @trusted {
      s.require(readScope);
      p.title = p.t("dash.title");
      auto stats = ports.statistics.compute(s.tenant);
      auto usage = ports.files.usage(s.tenant, s.caller);
      res.render!("dashboard.dt", p, stats, usage);
    });
  }

  void files(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "files", (ref WebSession s, ref WebPage p) @trusted {
      p.title = p.t("files.title");
      auto folder = req.query.get("folder", "");
      auto query = req.query.get("q", "");
      auto files = ports.files.list(s.tenant, s.caller, folder, query);
      auto folders = ports.files.folders(s.tenant, s.caller);
      auto usage = ports.files.usage(s.tenant, s.caller);
      auto filtered = folder.length > 0 || query.length > 0;
      res.render!("files.dt", p, files, folders, folder, query, usage, filtered);
    });
  }

  void filePanel(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "files", (ref WebSession s, ref WebPage p) @trusted {
      auto file = ports.files.get(s.tenant, StoredFileId(req.params["id"]), s.caller);
      auto folders = ports.files.folders(s.tenant, s.caller);
      res.render!("_file_panel.dt", p, file, folders);
    });
  }

  void download(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "files", (ref WebSession s, ref WebPage p) @trusted {
      auto d = ports.files.download(s.tenant, StoredFileId(req.params["id"]), s.caller);
      auto inline = req.query.get("inline", "") == "true" && isInlineSafe(d.file.contentType);
      res.headers["Content-Disposition"] = ComposerApiController.contentDisposition(d.file.name, inline);
      res.headers["Cache-Control"] = "private, no-store";
      res.writeBody(d.content, d.file.contentType);
    });
  }

  void upload(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "files", (ref WebSession s, ref WebPage p) @trusted {
      import std.file : read;

      UploadFileRequest r;
      r.tenantId = s.tenant;
      r.caller = s.caller;
      auto part = "file" in req.files;
      if (part is null || part.filename.name.length == 0)
        throw ComposerException.invalid("error.required", "@term.file");
      r.name = part.filename.name;
      auto declared = part.headers.get("Content-Type", "");
      r.contentType = declared == "application/octet-stream" ? "" : declared;
      r.content = cast(const(ubyte)[]) read(part.tempPath.toString);
      r.folder = req.form.get("folder", "");
      r.description = req.form.get("description", "");
      auto f = ports.files.upload(r);
      redirect(res, root ~ "/files" ~ (f.folder.length ? "?folder=" ~ urlEncode(f.folder) : ""), "success",
        p.t("files.uploaded", f.name));
    });
  }

  void updateFile(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "files", (ref WebSession s, ref WebPage p) @trusted {
      UpdateFileRequest r;
      r.tenantId = s.tenant;
      r.caller = s.caller;
      r.id = req.params["id"];
      if (auto v = "name" in req.form)
        r.name = *v;
      if (auto v = "folder" in req.form)
        r.folder = *v;
      if (auto v = "description" in req.form)
        r.description = *v;
      auto f = ports.files.update(r);
      redirect(res, backTo(req, root ~ "/files"), "success", p.t("files.saved", f.name));
    });
  }

  void deleteFile(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "files", (ref WebSession s, ref WebPage p) @trusted {
      auto id = StoredFileId(req.params["id"]);
      auto f = ports.files.get(s.tenant, id, s.caller);
      ports.files.remove(s.tenant, id, s.caller);
      redirect(res, backTo(req, root ~ "/files"), "success", p.t("files.deleted", f.name));
    });
  }

  void users(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "users", (ref WebSession s, ref WebPage p) @trusted {
      s.require(adminScope);
      p.title = p.t("users.title");
      auto users = ports.users.listUsers(s.tenant);
      auto roles = ports.roles.list(s.tenant, s.caller);
      auto minPassword = options.minPasswordLength;
      auto manageable = security.mode == "jwt";
      res.render!("users.dt", p, users, roles, minPassword, manageable);
    });
  }

  void userPanel(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "users", (ref WebSession s, ref WebPage p) @trusted {
      s.require(adminScope);
      auto user = ports.users.getUser(s.tenant, UserAccountId(req.params["id"]));
      auto userScopes = ports.users.scopesOf(s.tenant, user);
      auto roles = ports.roles.list(s.tenant, s.caller);
      res.render!("_user_panel.dt", p, user, userScopes, roles);
    });
  }

  void createUser(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "users", (ref WebSession s, ref WebPage p) @trusted {
      s.require(adminScope);
      CreateUserRequest r;
      r.tenantId = s.tenant;
      r.actor = s.caller.user;
      r.id = req.form.get("id", "").strip;
      r.displayName = req.form.get("displayName", "");
      r.email = req.form.get("email", "");
      r.language = req.form.get("language", p.lang);
      r.password = req.form.get("password", "");
      r.roles = formList(req, "roles");
      auto u = ports.users.createUser(r);
      redirect(res, root ~ "/users", "success", p.t("users.created", u.id.value));
    });
  }

  void assignRoles(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "users", (ref WebSession s, ref WebPage p) @trusted {
      s.require(adminScope);
      UpdateUserRequest r;
      r.tenantId = s.tenant;
      r.actor = s.caller.user;
      r.id = req.params["id"];
      r.roles = formList(req, "roles");
      auto u = ports.users.updateUser(r);
      redirect(res, root ~ "/users", "success", p.t("users.saved", u.id.value));
    });
  }

  void lockUser(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "users", (ref WebSession s, ref WebPage p) @trusted {
      s.require(adminScope);
      UpdateUserRequest r;
      r.tenantId = s.tenant;
      r.actor = s.caller.user;
      r.id = req.params["id"];
      r.locked = true;
      auto u = ports.users.updateUser(r);
      redirect(res, root ~ "/users", "success", p.t("users.lockedMsg", u.id.value));
    });
  }

  void unlockUser(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "users", (ref WebSession s, ref WebPage p) @trusted {
      s.require(adminScope);
      auto u = ports.users.unlockUser(s.tenant, UserAccountId(req.params["id"]), s.caller.user);
      redirect(res, root ~ "/users", "success", p.t("users.unlocked", u.id.value));
    });
  }

  void deleteUser(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "users", (ref WebSession s, ref WebPage p) @trusted {
      s.require(adminScope);
      auto id = req.params["id"];
      ports.users.deleteUser(s.tenant, UserAccountId(id), s.caller.user);
      redirect(res, root ~ "/users", "success", p.t("users.deleted", id));
    });
  }

  void roles(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "roles", (ref WebSession s, ref WebPage p) @trusted {
      s.require(adminScope);
      p.title = p.t("roles.title");
      auto roles = ports.roles.list(s.tenant, s.caller);
      auto rights = rightDefinitions();
      auto usersPerRole = roleUsage(s.tenant);
      res.render!("roles.dt", p, roles, rights, usersPerRole);
    });
  }

  void createRole(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "roles", (ref WebSession s, ref WebPage p) @trusted {
      s.require(adminScope);
      CreateCommand!RoleInput c;
      c.tenantId = s.tenant;
      c.caller = s.caller;
      c.id = req.form.get("id", "").strip;
      c.input.values.name = req.form.get("name", "");
      c.input.values.description = req.form.get("description", "");
      c.input.values.scopes = formList(req, "scopes");
      c.input.set("name").set("description").set("scopes");
      auto role = ports.roles.create(c);
      redirect(res, root ~ "/roles", "success", p.t("roles.created", role.name));
    });
  }

  /// htmx: switch one right of a role; answers the row of the role (also on errors, with a toast).
  void switchRight(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "roles", (ref WebSession s, ref WebPage p) @trusted {
      s.require(adminScope);
      auto id = RoleId(req.params["id"]);
      auto scope_ = canonicalScope(req.params["scope"]);
      if (scope_.length == 0)
        throw ComposerException.invalid("error.unknownScope", req.params["scope"], knownScopes.join(", "));
      auto role = ports.roles.get(s.tenant, id, s.caller);
      auto on = ("on" in req.form) !is null;
      try {
        UpdateCommand!RoleInput c;
        c.tenantId = s.tenant;
        c.caller = s.caller;
        c.id = id.value;
        c.changes.values.scopes = toggleRight(role.scopes, scope_, on);
        c.changes.set("scopes");
        role = ports.roles.update(c);
        toast(res, "success", p.t("roles.saved", role.name));
      } catch (ComposerException e) {
        toast(res, "danger", localizedMessage(e));
      }
      auto rights = rightDefinitions();
      auto userCount = roleUsage(s.tenant).get(role.id.value, 0);
      res.render!("_role_row.dt", p, role, rights, userCount);
    });
  }

  void deleteRole(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "roles", (ref WebSession s, ref WebPage p) @trusted {
      s.require(adminScope);
      auto id = RoleId(req.params["id"]);
      auto role = ports.roles.get(s.tenant, id, s.caller);
      ports.roles.remove(s.tenant, id, s.caller);
      redirect(res, root ~ "/roles", "success", p.t("roles.deleted", role.name));
    });
  }

  void aside(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "", (ref WebSession s, ref WebPage p) @trusted { res.render!("_aside.dt", p); });
  }

  void notFound(HTTPServerRequest req, HTTPServerResponse res) {
    handle(req, res, "", (ref WebSession s, ref WebPage p) @trusted {
      renderError(res, p, 404, p.t("error.notFound"));
    });
  }

  // ── login, logout, language ───────────────────────────────────────────────

  void loginPage(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    if (!security.loginEnabled) {
      res.redirect(root);
      return;
    }
    auto p = basePage(req, res);
    p.title = p.t("action.login");
    auto next = safeBack(req.query.get("next", ""), root);
    auto username = "";
    auto tenant = "";
    auto error = "";
    if (req.query.get("expired", "") == "1")
      p.flashes ~= FlashMessage("warning", p.t("login.expired"));
    if (req.query.get("out", "") == "1")
      p.flashes ~= FlashMessage("success", p.t("login.loggedOut"));
    securityHeaders(res);
    res.render!("login.dt", p, next, username, tenant, error);
  }

  void login(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    if (!security.loginEnabled || !sameOrigin(req)) {
      res.redirect(root);
      return;
    }
    auto p = basePage(req, res);
    p.title = p.t("action.login");
    auto next = safeBack(req.form.get("next", ""), root);
    auto username = req.form.get("username", "").strip;
    auto tenant = req.form.get("tenant", "").strip;
    string error;
    try {
      LoginRequest r;
      r.tenantId = TenantId(tenant.length ? tenant : security.defaultTenant);
      r.username = username;
      r.password = req.form.get("password", "");
      if (r.username.length == 0 || r.password.length == 0)
        throw ComposerException.invalid("auth.missingCredentials");
      auto result = ports.authentication.login(r);
      auto c = res.setCookie(sessionCookie, result.token.accessToken, root);
      hardenCookie(req, c, result.token.expiresIn);
      if (supportedLanguages.canFind(result.user.language)) {
        auto l = res.setCookie(languageCookie, result.user.language, root);
        hardenCookie(req, l, 365L * 86_400);
      }
      res.redirect(next);
      return;
    } catch (ComposerException e) {
      error = localizedMessage(e);
    }
    securityHeaders(res);
    res.statusCode = 401;
    res.render!("login.dt", p, next, username, tenant, error);
  }

  void logout(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    if (sameOrigin(req))
      res.setCookie(sessionCookie, null, root);
    res.redirect(security.loginEnabled ? root ~ "/login?out=1" : root);
  }

  void switchLanguage(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto code = normalizeLanguage(req.params["code"], "");
    if (code.length) {
      auto c = res.setCookie(languageCookie, code, root);
      hardenCookie(req, c, 365L * 86_400);
      // remember it in the profile of a signed in user of the built-in login
      if (security.loginEnabled) {
        auto token = req.cookies.get(sessionCookie, "");
        auto ctx = token.length ? security.resolveToken(req, token, "web") : RequestContext.init;
        if (ctx.authenticated)
          try {
            UpdateProfileRequest r;
            r.tenantId = TenantId(ctx.tenantId);
            r.actor = UserId(ctx.actor);
            r.language = code;
            ports.authentication.updateProfile(r);
          } catch (Exception) {
          }
      }
    }
    res.redirect(safeBack(req.query.get("back", ""), root));
  }

  // ── request handling ──────────────────────────────────────────────────────

  /// Resolve the session, build the page, run the action; errors become
  /// flash messages (form posts) or error pages.
  protected void handle(HTTPServerRequest req, HTTPServerResponse res, string active,
    scope void delegate(ref WebSession, ref WebPage) @safe action) @trusted {
    securityHeaders(res);
    auto p = basePage(req, res);
    p.active = active;
    auto unsafe = req.method != HTTPMethod.GET && req.method != HTTPMethod.HEAD;
    if (unsafe && !sameOrigin(req)) { // cross-site request forgery
      res.writeBody("Cross-origin request refused", 403, "text/plain; charset=UTF-8");
      return;
    }
    try {
      auto s = session(req);
      fillPage(p, s);
      action(s, p);
    } catch (WebRedirect r) {
      if (req.headers.get("HX-Request", "") == "true") {
        res.headers["HX-Redirect"] = r.location; // full page navigation (login)
        res.writeBody("", "text/html; charset=UTF-8");
      } else
        res.redirect(r.location);
    } catch (ComposerException e) {
      auto message = localizedMessage(e);
      if (unsafe && !isHtmx(req))
        redirect(res, backTo(req, root ~ (active.length && active != "dashboard" ? "/" ~ active : "")), "danger", message);
      else if (isHtmx(req) && req.headers.get("HX-Target", "") == "dc-aside-body") {
        toast(res, "danger", message);
        res.statusCode = 204;
        res.writeVoidBody();
      } else
        renderError(res, p, statusOf(e.kind), message);
    } catch (Exception e) {
      logServiceEvent("error", "unhandled web UI error", Json([
          "path": Json(req.requestPath.toString), "error": Json(e.msg)
        ]));
      renderError(res, p, 500, localizedMessage(new Exception("Internal error")));
    }
  }

  /// The caller of the request (throws WebRedirect to the login page).
  protected WebSession session(HTTPServerRequest req) @trusted {
    WebSession s;
    auto token = security.loginEnabled ? req.cookies.get(sessionCookie, "") : "";
    s.ctx = security.resolveToken(req, token, "web");
    if (security.requireAuthentication && !s.ctx.authenticated) {
      if (security.loginEnabled)
        throw new WebRedirect(root ~ "/login?next=" ~ urlEncode(req.requestURI) ~ (token.length ? "&expired=1" : ""));
      throw ComposerException.unauthorized("auth.tokenRequired");
    }
    s.tenant = TenantId(s.ctx.tenantId);
    if (!ports.tenants.isActive(s.tenant))
      throw ComposerException.forbidden("rule.tenantSuspended", s.tenant.value);
    s.user = s.ctx.actor;
    s.displayName = s.ctx.userName.length ? s.ctx.userName : s.ctx.actor;
    if (security.loginEnabled) {
      // the rights of the roles as they are now (not as they were when the token was issued)
      UserAccount u;
      try
        u = ports.users.getUser(s.tenant, UserAccountId(s.ctx.actor));
      catch (ComposerException)
        throw new WebRedirect(root ~ "/login?expired=1");
      if (u.isLockedAt(Clock.currStdTime))
        throw new WebRedirect(root ~ "/login?expired=1");
      s.scopes = ports.users.scopesOf(s.tenant, u);
      s.roles = u.roles.dup;
      if (u.displayName.length)
        s.displayName = u.displayName;
      s.caller = Caller.withScopes(s.user, s.scopes);
    } else if (security.requireAuthentication) {
      s.scopes = s.ctx.scopes.dup;
      s.caller = Caller.withScopes(s.user, s.scopes);
    } else {
      s.scopes = knownScopes.dup;
      s.caller = Caller.system(s.user);
    }
    return s;
  }

  /// Language, path and flash messages (before the session is known).
  protected WebPage basePage(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    WebPage p;
    p.root = root;
    p.mode = security.mode;
    p.loginEnabled = security.loginEnabled;
    p.serviceVersion = options.serviceVersion;
    p.path = req.requestURI;
    auto cookie = req.cookies.get(languageCookie, "");
    p.lang = cookie.length ? normalizeLanguage(cookie, currentLanguage) : currentLanguage;
    setCurrentLanguage(p.lang); // business messages in the same language
    auto flash = decodeFlash(req.cookies.get(flashCookie, ""));
    if (flash.length) {
      auto bar = flash.indexOf('|');
      if (bar > 0 && ["success", "danger", "warning", "info"].canFind(flash[0 .. bar]))
        p.flashes ~= FlashMessage(flash[0 .. bar], flash[bar + 1 .. $]);
      res.setCookie(flashCookie, null, root);
    }
    return p;
  }

  protected void fillPage(ref WebPage p, const WebSession s) {
    p.user = s.user;
    p.displayName = s.displayName;
    p.tenant = s.tenant.value;
    p.roles = s.roles.dup;
    p.scopes = s.scopes.dup;
    p.nav = webNavigation(p, root, options.fiori, options.apiRoot);
    if (s.can(readScope))
      try
        p.notifications = ports.notifications.list(s.tenant, s.caller, p.lang);
      catch (Exception) {
      }
  }

  protected void renderError(HTTPServerResponse res, ref WebPage p, int status, string message) @trusted {
    p.title = p.t("error.title");
    res.statusCode = status;
    res.render!("error.dt", p, status, message);
  }

  /// Redirect with a flash message for the next page.
  protected void redirect(HTTPServerResponse res, string location, string level, string message) @trusted {
    auto c = res.setCookie(flashCookie, encodeFlash(level ~ "|" ~ (message.length > 1500 ? message[0 .. 1500] : message)), root);
    c.httpOnly = true;
    c.sameSite = Cookie.SameSite.strict;
    res.redirect(location);
  }

  /// An htmx toast (HX-Trigger header; the JSON is kept ASCII).
  protected static void toast(HTTPServerResponse res, string level, string message) @trusted {
    auto detail = Json(["level": Json(level), "message": Json(message)]);
    res.headers["HX-Trigger"] = asciiJson(Json(["dc-toast": detail]).toString);
  }

  protected void hardenCookie(HTTPServerRequest req, Cookie c, long maxAgeSeconds) @trusted {
    c.httpOnly = true;
    c.sameSite = Cookie.SameSite.strict;
    c.secure = isHttps(req);
    c.maxAge = maxAgeSeconds;
  }

  protected static void securityHeaders(HTTPServerResponse res) @trusted {
    res.headers["X-Frame-Options"] = "DENY";
    res.headers["X-Content-Type-Options"] = "nosniff";
    res.headers["Referrer-Policy"] = "same-origin";
    if ("Cache-Control" !in res.headers)
      res.headers["Cache-Control"] = "no-store";
  }

  /// Number of users per role id.
  protected size_t[string] roleUsage(TenantId t) {
    size_t[string] counts;
    foreach (u; ports.users.listUsers(t))
      foreach (r; u.roles)
        counts[r]++;
    return counts;
  }

  /// The local page to return to: the Referer if it is a page of the UI.
  protected string backTo(HTTPServerRequest req, string fallback) @trusted {
    auto referer = req.headers.get("Referer", "");
    auto at = referer.indexOf(root);
    auto scheme = referer.indexOf("://");
    if (scheme > 0 && at > scheme) {
      auto hostEnd = referer.indexOf('/', scheme + 3);
      if (hostEnd == at)
        return safeBack(referer[at .. $], fallback);
    }
    return fallback;
  }

  /// A path inside the UI (no open redirects); else the fallback.
  protected string safeBack(string path, string fallback) {
    if (path.length == 0 || !path.startsWith(root) || path.startsWith("//") || path.canFind("\\") || path.canFind("://")
      || path.any!(c => c < 0x20))
      return fallback;
    if (path.length > root.length && path[root.length] != '/' && path[root.length] != '?')
      return fallback;
    return path;
  }

  /// Unsafe requests must come from this origin (Origin or Referer, if sent).
  protected static bool sameOrigin(HTTPServerRequest req) @trusted {
    auto origin = req.headers.get("Origin", "");
    if (origin.length == 0) {
      auto referer = req.headers.get("Referer", "");
      if (referer.length == 0)
        return true; // SameSite=Strict keeps the session cookie away from cross-site requests
      origin = referer;
    }
    if (origin == "null")
      return false;
    auto scheme = origin.indexOf("://");
    if (scheme < 0)
      return false;
    auto rest = origin[scheme + 3 .. $];
    auto slash = rest.indexOf('/');
    auto host = (slash >= 0 ? rest[0 .. slash] : rest).toLower;
    foreach (h; [req.headers.get("X-Forwarded-Host", ""), req.headers.get("Host", "")])
      if (h.length && h.split(",")[0].strip.toLower == host)
        return true;
    return false;
  }

  protected static bool isHtmx(HTTPServerRequest req) @trusted {
    return req.headers.get("HX-Request", "") == "true" && req.headers.get("HX-Boosted", "") != "true";
  }

  protected static bool isHttps(HTTPServerRequest req) @trusted {
    return req.tls || req.headers.get("X-Forwarded-Proto", "").toLower == "https";
  }

  protected static string[] formList(HTTPServerRequest req, string name) @trusted {
    string[] values;
    foreach (v; req.form.getAll(name))
      if (v.strip.length && !values.canFind(v.strip))
        values ~= v.strip;
    return values;
  }

  protected static string urlEncode(string s) @trusted {
    import std.uri : encodeComponent;

    return encodeComponent(s);
  }
}

/// Cookie safe flash text (base64url; RFC 6265 allows no spaces or quotes).
string encodeFlash(string text) @trusted {
  import std.base64 : Base64URLNoPadding;

  return Base64URLNoPadding.encode(cast(const(ubyte)[]) text).idup;
}

/// The flash text of the cookie ("" if it is not valid).
string decodeFlash(string cookie) @trusted {
  import std.base64 : Base64URLNoPadding;
  import std.utf : validate;

  if (cookie.length == 0 || cookie.length > 4096)
    return "";
  try {
    auto text = cast(string) Base64URLNoPadding.decode(cookie).idup;
    validate(text);
    return text;
  } catch (Exception)
    return "";
}

/// JSON text with every non-ASCII character escaped (HTTP header values).
string asciiJson(string json) @trusted {
  import std.format : format;
  import std.utf : byDchar;

  string result;
  foreach (dchar c; json.byDchar) {
    if (c < 0x80)
      result ~= cast(char) c;
    else if (c < 0x10000)
      result ~= format("\\u%04x", cast(uint) c);
    else {
      auto v = c - 0x10000;
      result ~= format("\\u%04x\\u%04x", 0xD800 + (v >> 10), 0xDC00 + (v & 0x3FF));
    }
  }
  return result;
}

///
unittest {
  assert(asciiJson(`{"m":"Größe"}`) == `{"m":"Gr\u00f6\u00dfe"}`);
  assert(decodeFlash(encodeFlash("success|Datei 'ä' hochgeladen.")) == "success|Datei 'ä' hochgeladen.");
  assert(decodeFlash("%%%") == "" && !encodeFlash("a b'c").canFind(' '));
}
