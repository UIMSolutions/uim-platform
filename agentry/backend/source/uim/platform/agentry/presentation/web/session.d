/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Session handling of the web console: caller, language, CSRF protection,
/// flash messages, login, logout and password change.
///
/// The console keeps the session token in an HttpOnly, SameSite=Strict cookie
/// and has the SecurityGate verify it with every request, so revoked roles,
/// locks and logouts apply at once. Every change needs the CSRF token (form
/// field _csrf or header X-CSRF-Token, compared with a second cookie).
module uim.platform.agentry.presentation.web.session;

import vibe.http.common : Cookie;
import vibe.http.server : render;
import uim.platform.agentry;

mixin(ShowModule!());

@safe:

abstract class WebSessionController {
  protected enum tokenCookie = "agentry_token";
  protected enum csrfCookie = "agentry_csrf";
  protected enum languageCookie = "agentry_language";
  protected enum flashCookie = "agentry_flash";

  protected AgentryPorts ports;
  protected AgentryConfig config;
  protected SecurityGate gate;
  protected WebAssets assets;
  protected string base;
  protected string fioriUrl;

  this(AgentryPorts ports, AgentryConfig config, SecurityGate gate, string fioriUrl) {
    this.ports = ports;
    this.config = config;
    this.gate = gate;
    this.fioriUrl = fioriUrl;
    this.base = config.consolePath;
    this.assets = new WebAssets;
  }

  void registerRoutes(URLRouter router) {
    router.get(base ~ "/assets/:file", &assets.serve);
    router.get(base ~ "/login", &loginPage);
    router.post(base ~ "/login", &login);
    router.post(base ~ "/logout", &logout);
    router.get(base ~ "/language/:code", &switchLanguage);
    router.get(base ~ "/password", &passwordPage);
    router.post(base ~ "/password", &changePassword);
  }

  // ── cookies ───────────────────────────────────────────────────────────

  protected void setCookie(HTTPServerRequest req, HTTPServerResponse res, string name, string value, long maxAge) @trusted {
    auto c = res.setCookie(name, value, base, Cookie.Encoding.raw); // the values are ASCII
    c.httpOnly = true;
    c.sameSite = Cookie.SameSite.strict;
    c.secure = req.tls || req.headers.get("X-Forwarded-Proto", "") == "https";
    if (maxAge > 0)
      c.maxAge = maxAge;
    else // delete the cookie; vibe.d does not write a Max-Age of 0
      c.expires = "Thu, 01 Jan 1970 00:00:00 GMT";
  }

  protected static string cookie(HTTPServerRequest req, string name) @trusted {
    return req.cookies.get(name, "");
  }

  // ── page model ────────────────────────────────────────────────────────

  /// Everything a page needs that does not depend on the caller.
  protected WebPage barePage(HTTPServerRequest req, HTTPServerResponse res, string userLanguage = "") {
    auto page = new WebPage;
    page.base = base;
    page.assets = assets.revision;
    page.path = req.requestURI;
    page.mode = config.authMode;
    page.fioriUrl = fioriUrl;
    auto chosen = cookie(req, languageCookie);
    page.lang = supportedLanguages.canFind(chosen) ? chosen : supportedLanguages.canFind(userLanguage) ? userLanguage
      : preferredLanguage(req.headers.get("Accept-Language", ""));

    page.csrf = cookie(req, csrfCookie);
    if (page.csrf.length < 32) {
      page.csrf = randomToken(32);
      setCookie(req, res, csrfCookie, page.csrf, 7 * 86_400);
    }
    auto flash = cookie(req, flashCookie);
    auto bar = flash.indexOf('|');
    if (bar > 0) {
      page.flashKind = ["success", "danger", "warning", "info"].canFind(flash[0 .. bar]) ? flash[0 .. bar] : "info";
      page.flash = flash[bar + 1 .. $];
      setCookie(req, res, flashCookie, "", 0);
    }

    res.headers["Content-Language"] = page.lang;
    res.headers["Cache-Control"] = "no-store";
    res.headers["X-Content-Type-Options"] = "nosniff";
    res.headers["Referrer-Policy"] = "same-origin";
    res.headers["Content-Security-Policy"] = "default-src 'self'; img-src 'self' data:; object-src 'none'; "
      ~ "base-uri 'none'; form-action 'self'; frame-ancestors 'none'";
    return page;
  }

  /// The page of an authenticated caller. null: the answer has been written
  /// (login, password change or an error).
  protected WebPage pageOf(HTTPServerRequest req, HTTPServerResponse res, bool allowPendingPassword = false) {
    RequestIdentity identity;
    string code, message;
    if (!gate.authenticate(req, identity, code, message, cookie(req, tokenCookie))) {
      if (config.authMode != "jwt") {
        res.writeBody(message, 401, "text/plain; charset=UTF-8"); // the approuter handles the login
        return null;
      }
      auto page = barePage(req, res);
      if (cookie(req, tokenCookie).length) {
        setCookie(req, res, tokenCookie, "", 0);
        setFlash(req, res, "warning", page.t("error_SessionExpired"));
      }
      goTo(req, res, base ~ "/login");
      return null;
    }
    auto page = barePage(req, res, identity.user.language);
    page.identity = identity;
    page.isProvider = ports.tenants.isProvider(identity.tenantId);
    if (!ports.tenants.isActive(identity.tenantId)) {
      problem(res, page, 403, "error_TenantSuspended");
      return null;
    }
    if (!allowPendingPassword && !identity.user.isNull && identity.user.mustChangePassword) {
      goTo(req, res, base ~ "/password");
      return null;
    }
    return page;
  }

  /// pageOf for a change: also checks the CSRF token and the scope.
  protected WebPage pageOfChange(HTTPServerRequest req, HTTPServerResponse res, string scope_ = "", bool allowPendingPassword = false) {
    auto page = pageOf(req, res, allowPendingPassword);
    if (page is null)
      return null;
    if (!csrfMatches(req)) {
      problem(res, page, 403, "c_csrf");
      return null;
    }
    if (scope_.length && !allowed(res, page, scope_))
      return null;
    return page;
  }

  protected static bool csrfMatches(HTTPServerRequest req) @trusted {
    auto expected = cookie(req, csrfCookie);
    auto sent = req.headers.get("X-CSRF-Token", "");
    if (sent.length == 0 && isReadableForm(req))
      sent = req.form.get("_csrf", "");
    return expected.length >= 32 && sent == expected;
  }

  protected bool allowed(HTTPServerResponse res, WebPage page, string scope_) {
    if (page.can(scope_))
      return true;
    problem(res, page, 403, "error_Forbidden");
    return false;
  }

  /// A page with nothing but a message.
  protected void problem(HTTPServerResponse res, WebPage page, int status, string messageKey) @trusted {
    page.title = page.t("fail_" ~ status.to!string);
    auto message = page.t(messageKey);
    res.statusCode = status;
    res.render!("problem.dt", page, message);
  }

  protected static bool isHtmx(HTTPServerRequest req) {
    return req.headers.get("HX-Request", "") == "true";
  }

  /// Does htmx ask for a part of the page? (Restoring the history needs all of it.)
  protected static bool wantsPart(HTTPServerRequest req) {
    return isHtmx(req) && req.headers.get("HX-History-Restore-Request", "") != "true";
  }

  /// Redirect the whole browser page, also from an htmx request.
  protected static void goTo(HTTPServerRequest req, HTTPServerResponse res, string target) {
    if (isHtmx(req)) {
      res.headers["HX-Redirect"] = target;
      res.writeBody("", 200, "text/html; charset=UTF-8");
    } else
      res.redirect(target);
  }

  /// The message is shown once, on the next page.
  protected void setFlash(HTTPServerRequest req, HTTPServerResponse res, string kind, string message) @trusted {
    import std.range : take;
    import std.uri : encodeComponent;

    setCookie(req, res, flashCookie, kind ~ "|" ~ encodeComponent(message.take(300).to!string), 60);
  }

  protected void back(HTTPServerRequest req, HTTPServerResponse res, string target, string kind, string message) {
    setFlash(req, res, kind, message);
    goTo(req, res, target);
  }

  // ── login ─────────────────────────────────────────────────────────────

  void loginPage(HTTPServerRequest req, HTTPServerResponse res) {
    if (config.authMode != "jwt")
      return res.redirect(base);
    showLogin(req, res, barePage(req, res), "", config.defaultTenant);
  }

  protected void showLogin(HTTPServerRequest req, HTTPServerResponse res, WebPage page, string user, string tenant) @trusted {
    page.title = page.t("loginTitle");
    res.render!("login.dt", page, user, tenant);
  }

  void login(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    if (config.authMode != "jwt")
      return res.redirect(base);
    auto page = barePage(req, res);
    auto user = req.form.get("username", "").strip;
    auto tenant = req.form.get("tenant", "").strip;
    if (tenant.length == 0)
      tenant = config.defaultTenant;

    void refuse(int status, string messageKey) {
      page.flashKind = "danger";
      page.flash = page.t(messageKey);
      res.statusCode = status;
      showLogin(req, res, page, user, tenant);
    }

    if (!csrfMatches(req))
      return refuse(403, "c_csrf");
    auto result = ports.access.login(LoginRequest(tenantIdOf(tenant), user, req.form.get("password", "")));
    if (!result.success)
      return refuse(401, "error_" ~ result.errorCode);
    setCookie(req, res, tokenCookie, result.token, result.expiresIn);
    setCookie(req, res, csrfCookie, randomToken(32), 7 * 86_400);
    res.redirect(result.user.mustChangePassword ? base ~ "/password" : base);
  }

  void logout(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOfChange(req, res, "", true);
    if (page is null)
      return;
    if (!page.identity.user.isNull)
      ports.access.logout(page.identity.claims);
    setCookie(req, res, tokenCookie, "", 0);
    back(req, res, base ~ "/login", "info", page.t("c_loggedOut"));
  }

  /// Also stored in the profile of the built-in login.
  void switchLanguage(HTTPServerRequest req, HTTPServerResponse res) {
    auto code = req.params.get("code", "");
    if (supportedLanguages.canFind(code)) {
      setCookie(req, res, languageCookie, code, 365 * 86_400);
      RequestIdentity identity;
      string ignored, message;
      if (gate.authenticate(req, identity, ignored, message, cookie(req, tokenCookie)) && !identity.user.isNull)
        ports.access.updateProfile(identity.tenantId, identity.user.id.value, identity.user.displayName, identity.user.email, code);
    }
    res.redirect(ownPath(req.query.get("back", base)));
  }

  /// Only paths of the console: never redirect to another site.
  protected string ownPath(string target) const {
    auto own = target == base || target.startsWith(base ~ "/") || target.startsWith(base ~ "?");
    return own && !target.canFind("//") && !target.canFind('\\') && !target.any!(c => c < 0x20) ? target : base;
  }

  // ── password ──────────────────────────────────────────────────────────

  void passwordPage(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, true);
    if (page is null)
      return;
    if (page.identity.user.isNull)
      return problem(res, page, 404, "objectGone");
    showPassword(res, page);
  }

  protected void showPassword(HTTPServerResponse res, WebPage page) @trusted {
    page.title = page.t("changePassword");
    auto forced = page.identity.user.mustChangePassword;
    auto minLength = config.minPasswordLength.to!string;
    res.render!("password.dt", page, forced, minLength);
  }

  void changePassword(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOfChange(req, res, "", true);
    if (page is null)
      return;
    if (page.identity.user.isNull)
      return problem(res, page, 404, "objectGone");

    void refuse(string message) {
      page.flashKind = "danger";
      page.flash = message;
      res.statusCode = 400;
      showPassword(res, page);
    }

    auto wanted = req.form.get("newPassword", "");
    if (wanted != req.form.get("repeatPassword", ""))
      return refuse(page.t("passwordsDiffer"));
    auto r = ports.access.changePassword(page.identity.tenantId, page.identity.user.id.value,
      req.form.get("currentPassword", ""), wanted);
    if (!r.success)
      return refuse(page.t("error_" ~ r.errorCode, config.minPasswordLength.to!string));
    setCookie(req, res, tokenCookie, r.token, r.expiresIn);
    back(req, res, base, "success", page.t("passwordChanged"));
  }
}
