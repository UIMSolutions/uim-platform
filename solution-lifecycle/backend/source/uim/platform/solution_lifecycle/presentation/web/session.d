/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What every page of the web console needs: the caller (Authorization
/// header or token cookie), the language, the CSRF protection, flash
/// messages, the guard of the rights and the login.
///
/// Every state-changing request needs the CSRF token (form field _csrf or
/// header X-CSRF-Token, double submit with an HttpOnly SameSite=Strict
/// cookie). With the built-in login the rights are read from the roles on
/// every request, not from the token: a revoked role or a locked user takes
/// effect at once.
module uim.platform.solution_lifecycle.presentation.web.session;

import vibe.http.common : Cookie;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, render;
import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

enum string tokenCookie = "slm_token";
enum string csrfCookie = "slm_csrf";
enum string langCookie = "slm_lang";
enum string flashCookie = "slm_flash";

abstract class WebSessionController {
  protected SolutionLifecyclePorts ports;
  protected SecuritySetup security;
  protected string base;
  protected string fioriUrl;
  protected string defaultLanguage;

  this(SolutionLifecyclePorts ports, SecuritySetup security, string defaultLanguage, string fioriUrl, string base) {
    this.ports = ports;
    this.security = security;
    this.defaultLanguage = defaultLanguage;
    this.fioriUrl = fioriUrl;
    this.base = "/" ~ base.strip("/");
  }

  // ── session ───────────────────────────────────────────────────────────────

  /// The caller of a console request: the Authorization header (approuter)
  /// or the token cookie of the console login.
  protected RequestContext contextOf(HTTPServerRequest req) @trusted {
    auto auth = req.headers.get("Authorization", "");
    if (auth.length == 0) {
      auto token = req.cookies.get(tokenCookie, "");
      if (token.length)
        auth = "Bearer " ~ token;
    }
    auto ctx = resolveRequestContext(auth, req.headers.get("X-Tenant-Id", ""), req.headers.get("X-User-Id", ""),
      security.defaultTenant, security.verifier);
    ctx.channel = "ui";
    return ctx;
  }

  protected static bool secureRequest(HTTPServerRequest req) @trusted {
    return req.tls || req.headers.get("X-Forwarded-Proto", "") == "https";
  }

  protected void setCookie(HTTPServerRequest req, HTTPServerResponse res, string name, string value, long maxAge,
    bool httpOnly = true) @trusted {
    // raw: values are ASCII already (tokens, codes, the percent-encoded flash)
    auto c = res.setCookie(name, value, base, Cookie.Encoding.raw);
    c.httpOnly = httpOnly;
    c.sameSite = Cookie.SameSite.strict;
    c.secure = secureRequest(req);
    c.maxAge = maxAge;
  }

  protected static void secureHeaders(HTTPServerResponse res) @trusted {
    res.headers["Cache-Control"] = "no-store";
    res.headers["X-Frame-Options"] = "DENY";
    res.headers["X-Content-Type-Options"] = "nosniff";
    res.headers["Referrer-Policy"] = "same-origin";
  }

  /// The CSRF token of the browser (double submit cookie), a new one if missing.
  protected void ensureCsrf(HTTPServerRequest req, HTTPServerResponse res, WebPage page) @trusted {
    page.csrf = req.cookies.get(csrfCookie, "");
    if (page.csrf.length < 32) {
      page.csrf = randomToken(32);
      setCookie(req, res, csrfCookie, page.csrf, 12 * 3600);
    }
  }

  /// The flash message of the previous POST, shown once.
  protected void takeFlash(HTTPServerRequest req, HTTPServerResponse res, WebPage page) @trusted {
    auto flash = req.cookies.get(flashCookie, "");
    if (flash.length == 0)
      return;
    // CookieValueMap.get has percent-decoded the value already
    auto bar = flash.indexOf('|');
    if (bar > 0) {
      auto kind = flash[0 .. bar];
      page.flashKind = ["success", "danger", "warning", "info"].canFind(kind) ? kind : "info";
      page.flash = flash[bar + 1 .. $];
    }
    setCookie(req, res, flashCookie, "", 0);
  }

  protected static bool isHtmx(HTTPServerRequest req) @trusted {
    return req.headers.get("HX-Request", "") == "true";
  }

  /// Does htmx want only the table? (Not when it restores a page of the
  /// history: that needs the whole page.)
  protected static bool wantsPartial(HTTPServerRequest req) @trusted {
    return isHtmx(req) && req.headers.get("HX-History-Restore-Request", "") != "true";
  }

  /// Send the browser to the login. htmx requests get HX-Redirect: a plain
  /// redirect would put the login page into the requested part of the page.
  protected void signIn(HTTPServerRequest req, HTTPServerResponse res, string message) @trusted {
    auto target = security.loginEnabled ? base ~ "/login" : "/";
    if (security.loginEnabled && req.cookies.get(tokenCookie, "").length)
      setCookie(req, res, tokenCookie, "", 0);
    if (isHtmx(req)) {
      res.headers["HX-Redirect"] = target;
      res.writeBody("", 401, "text/plain; charset=UTF-8");
    } else if (message.length)
      back(req, res, target, "warning", message);
    else
      res.redirect(target);
  }

  /// The page model of a request (null: the caller must sign in first —
  /// the answer is already a redirect).
  protected WebPage pageOf(HTTPServerRequest req, HTTPServerResponse res, string title, string active,
    string help = "") @trusted {
    auto lang = req.cookies.get(langCookie, "");
    lang = supportedLanguages.canFind(lang) ? lang : currentLanguage;
    setCurrentLanguage(lang);

    auto ctx = contextOf(req);
    res.headers["Content-Language"] = lang;
    if (security.requireAuthentication && !ctx.authenticated) {
      signIn(req, res, "");
      return null;
    }
    // the tenant guard reads the Authorization header only, not the cookie
    if (security.loginEnabled && !ports.tenants.isActive(TenantId(ctx.tenantId))) {
      signIn(req, res, renderMessage(lang, "auth.tenantSuspended", [ctx.tenantId]));
      return null;
    }
    auto page = new WebPage;
    page.base = base;
    page.path = req.requestURI;
    page.lang = lang;
    page.title = title;
    page.active = active;
    page.help = help;
    page.mode = security.mode;
    page.loginEnabled = security.loginEnabled;
    page.trusted = !security.requireAuthentication;
    page.user = ctx.actor;
    page.displayName = ctx.userName.length ? ctx.userName : ctx.actor;
    page.tenant = ctx.tenantId;
    page.scopes = page.trusted ? knownScopes.dup : ctx.scopes.dup;
    page.fioriUrl = fioriUrl;
    if (security.loginEnabled) {
      // the roles of now, not those of the time the token was issued
      auto t = TenantId(ctx.tenantId);
      UserAccount u;
      try
        u = ports.users.getUser(t, UserAccountId(ctx.actor));
      catch (SolutionLifecycleException) {
      }
      if (u.isNull || u.locked) {
        signIn(req, res, webText(lang, "session.ended"));
        return null;
      }
      page.displayName = u.displayName.length ? u.displayName : u.id.value;
      page.roles = u.roles.dup;
      page.scopes = ports.users.scopesOf(t, u);
    }
    ensureCsrf(req, res, page);
    takeFlash(req, res, page);
    secureHeaders(res);
    return page;
  }

  protected Caller callerOf(const WebPage page) const {
    return page.trusted ? Caller.system(page.user) : Caller.withScopes(page.user, page.scopes);
  }

  /// Refuse a state-changing request without the CSRF token.
  protected bool csrfOk(HTTPServerRequest req, HTTPServerResponse res, WebPage page) @trusted {
    auto sent = req.headers.get("X-CSRF-Token", "");
    if (sent.length == 0)
      sent = req.form.get("_csrf", "");
    if (sent.length && sent == page.csrf)
      return true;
    res.writeBody("CSRF token missing or wrong", 403, "text/plain; charset=UTF-8");
    return false;
  }

  /// Post/Redirect/Get with a flash message.
  protected void back(HTTPServerRequest req, HTTPServerResponse res, string target, string kind, string message) @trusted {
    import std.uri : encodeComponent;

    setCookie(req, res, flashCookie, kind ~ "|" ~ encodeComponent(message), 60);
    res.redirect(target);
  }

  /// The page needs a right: render a "forbidden" notice instead.
  protected bool allowed(HTTPServerResponse res, WebPage page, string scope_) @trusted {
    if (page.can(scope_))
      return true;
    res.statusCode = 403;
    res.render!("forbidden.dt", page);
    return false;
  }

  /// Run an action of a POST: errors become a flash message.
  protected void act(HTTPServerRequest req, HTTPServerResponse res, WebPage page, string scope_, string target,
    scope string delegate() @safe action) @trusted {
    actTo(req, res, page, scope_, target, (ref string next) => action());
  }

  /// Like act, but the action may choose another page to go to after success
  /// (next is the target unless it is changed).
  protected void actTo(HTTPServerRequest req, HTTPServerResponse res, WebPage page, string scope_, string target,
    scope string delegate(ref string next) @safe action) @trusted {
    if (page is null || !csrfOk(req, res, page))
      return;
    try {
      callerOf(page).require(scope_);
      auto next = target;
      auto message = action(next);
      back(req, res, next, "success", message.length ? message : page.t("common.saved"));
    } catch (SolutionLifecycleException e)
      back(req, res, target, "danger", localizedMessage(e));
    catch (EntitySetException e)
      back(req, res, target, "danger", localizedMessage(e));
    catch (Exception e) {
      logServiceEvent("error", "web console action failed", Json(["target": Json(target), "error": Json(e.msg)]));
      back(req, res, target, "danger", localizedMessage(new Exception("Internal error")));
    }
  }

  /// The forms before the login are small: refuse to read more from strangers.
  protected static bool smallForm(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto length = req.headers.get("Content-Length", "");
    try
      if (length.length && length.to!ulong <= 16 * 1024)
        return true;
    catch (ConvException) {
    }
    res.writeBody("Content-Length missing or too large", 413, "text/plain; charset=UTF-8");
    return false;
  }

  protected TenantId tenantOf(const WebPage page) const {
    return TenantId(page.tenant);
  }

  /// The CSRF check of the forms without a session (sign in, sign out).
  protected static bool preLoginCsrfOk(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto csrf = req.cookies.get(csrfCookie, "");
    if (csrf.length >= 32 && req.form.get("_csrf", "") == csrf)
      return true;
    res.writeBody("CSRF token missing or wrong", 403, "text/plain; charset=UTF-8");
    return false;
  }

  // ── login, language, panel ────────────────────────────────────────────────

  void loginPage(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    if (!security.loginEnabled) {
      res.redirect(base);
      return;
    }
    auto lang = req.cookies.get(langCookie, "");
    auto page = new WebPage;
    page.base = base;
    page.lang = supportedLanguages.canFind(lang) ? lang : currentLanguage;
    page.title = "login.title";
    page.tenant = security.defaultTenant;
    ensureCsrf(req, res, page);
    takeFlash(req, res, page);
    secureHeaders(res);
    res.render!("login.dt", page);
  }

  void login(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    if (!security.loginEnabled) {
      res.redirect(base);
      return;
    }
    if (!smallForm(req, res) || !preLoginCsrfOk(req, res))
      return;
    auto lang = req.cookies.get(langCookie, "");
    setCurrentLanguage(supportedLanguages.canFind(lang) ? lang : currentLanguage);
    try {
      LoginRequest r;
      auto tenant = req.form.get("tenant", "").strip;
      r.tenantId = TenantId(tenant.length ? tenant : security.defaultTenant);
      if (!ports.tenants.isActive(r.tenantId))
        throw SolutionLifecycleException.unauthorized("auth.tenantSuspended", r.tenantId.value);
      r.username = req.form.get("username", "").strip;
      r.password = req.form.get("password", "");
      if (r.username.length == 0 || r.password.length == 0)
        throw SolutionLifecycleException.invalid("auth.missingCredentials");
      auto result = ports.authentication.login(r);
      setCookie(req, res, tokenCookie, result.token.accessToken, result.token.expiresIn);
      if (lang.length == 0 && supportedLanguages.canFind(result.user.language))
        setCookie(req, res, langCookie, result.user.language, 365 * 86_400, false);
      res.redirect(base);
    } catch (SolutionLifecycleException e) {
      back(req, res, base ~ "/login", "danger", localizedMessage(e));
    }
  }

  void logout(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    if (!smallForm(req, res) || !preLoginCsrfOk(req, res))
      return;
    setCookie(req, res, tokenCookie, "", 0);
    if (security.loginEnabled) {
      auto lang = req.cookies.get(langCookie, "");
      back(req, res, base ~ "/login", "info", webText(supportedLanguages.canFind(lang) ? lang : currentLanguage,
          "login.loggedOut"));
    } else
      res.redirect(base);
  }

  /// Switch the language; also stored in the own profile (built-in login).
  void language(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto code = req.params.get("code", "");
    if (!supportedLanguages.canFind(code))
      code = defaultLanguage;
    setCookie(req, res, langCookie, code, 365 * 86_400, false);
    if (security.loginEnabled) {
      auto ctx = contextOf(req);
      if (ctx.authenticated) {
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
    auto target = req.query.get("back", base);
    if (!target.startsWith(base) || target.canFind("//") || target.canFind("\\"))
      target = base;
    res.redirect(target);
  }

  /// htmx partial of the right sidebar.
  void notifications(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "panel.notifications", "");
    if (page is null)
      return;
    Notification[] items;
    try
      items = ports.notifications.list(tenantOf(page), callerOf(page), page.lang);
    catch (SolutionLifecycleException) {
    }
    if (items.length > 8)
      items = items[0 .. 8];
    res.render!("panel_notifications.dt", page, items);
  }

  protected static string urlEncode(string s) @trusted {
    import std.uri : encodeComponent;

    return encodeComponent(s);
  }
}
