/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Login, logout, password change, profile and language:
///
///   GET, POST {base}/login      POST {base}/logout
///   GET, POST {base}/password   forced after a login with an initial password
///   GET, POST {base}/profile    GET {base}/language/:code[?back=]
module uim.platform.kyma.presentation.web.session;

import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, render;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class SessionPages : WebController {
  this(WebContext context) {
    super(context);
  }

  override void registerRoutes(URLRouter router) {
    router.get(base ~ "/language/:code", &switchLanguage);
    if (context.config.authMode != AuthMode.jwt)
      return;
    router.get(base ~ "/login", &loginPage);
    router.post(base ~ "/login", &login);
    router.post(base ~ "/logout", &logout);
    router.get(base ~ "/password", &passwordPage);
    router.post(base ~ "/password", &changePassword);
    router.get(base ~ "/profile", &profilePage);
    router.post(base ~ "/profile", &saveProfile);
  }

  // ── login ─────────────────────────────────────────────────────────────

  void loginPage(HTTPServerRequest req, HTTPServerResponse res) {
    showLogin(res, barePage(req, res), "", context.config.defaultTenant);
  }

  protected void showLogin(HTTPServerResponse res, WebPage page, string user, string tenant) @trusted {
    page.title = page.t("login");
    auto product = context.config.serviceName ~ " " ~ serviceVersion;
    res.render!("login.dt", page, user, tenant, product);
  }

  void login(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = barePage(req, res);
    auto user = posted(req, "username").strip;
    auto tenant = posted(req, "tenant").strip;
    if (tenant.length == 0)
      tenant = context.config.defaultTenant;

    AccessSession session;
    int status;
    auto refused = attempt(page, status, () {
      requireSameOrigin(req);
      session = ports.authentication.login(LoginRequest(TenantId(tenant), user, posted(req, "password")));
    });
    if (refused.length > 0) {
      page.flashKind = "danger";
      page.flash = refused;
      res.statusCode = status;
      return showLogin(res, page, user, tenant);
    }
    context.gate.openSession(req, res, session.user);
    res.redirect(session.user.mustChangePassword ? base ~ "/password" : base);
  }

  void logout(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOfChange(req, res, true);
    if (page is null)
      return;
    context.gate.closeSession(req, res);
    back(req, res, base ~ "/login", "info", page.t("loggedOut"));
  }

  // ── password ──────────────────────────────────────────────────────────

  void passwordPage(HTTPServerRequest req, HTTPServerResponse res) {
    if (auto page = pageOf(req, res, true))
      showPassword(res, page);
  }

  protected void showPassword(HTTPServerResponse res, WebPage page) @trusted {
    page.title = page.t("changePassword");
    auto forced = page.identity.account.mustChangePassword;
    auto minLength = context.config.accessPolicy.minPasswordLength.to!string;
    res.render!("password.dt", page, forced, minLength);
  }

  void changePassword(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOfChange(req, res, true);
    if (page is null)
      return;
    auto wanted = posted(req, "newPassword");
    AccessSession session;
    int status = 400;
    auto refused = wanted != posted(req, "repeatPassword") ? page.t("passwordMismatch") : attempt(page, status, () {
      session = ports.authentication.changePassword(page.identity.tenantId, page.identity.account.id,
        posted(req, "currentPassword"), wanted);
    });
    if (refused.length > 0) {
      page.flashKind = "danger";
      page.flash = refused;
      res.statusCode = status;
      return showPassword(res, page);
    }
    context.gate.openSession(req, res, session.user);
    back(req, res, base, "success", page.t("passwordChanged"));
  }

  // ── profile ───────────────────────────────────────────────────────────

  void profilePage(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    ProfileSpec profile;
    assignMatching(profile, page.identity.account);
    showProfile(res, page, profile);
  }

  protected void showProfile(HTTPServerResponse res, WebPage page, ProfileSpec profile) @trusted {
    page.title = page.t("profile");
    static immutable themeKeys = [
      "sap_horizon": "themeLight", "sap_horizon_dark": "themeDark",
      "sap_horizon_hcb": "themeContrastBlack", "sap_horizon_hcw": "themeContrastWhite"
    ];
    OptionView[] themes;
    foreach (theme; supportedThemes)
      themes ~= OptionView(theme, page.t(themeKeys[theme]), theme == profile.theme);
    res.render!("profile.dt", page, profile, themes);
  }

  void saveProfile(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOfChange(req, res);
    if (page is null)
      return;
    ProfileSpec profile;
    assignMatching(profile, page.identity.account);
    profile.displayName = posted(req, "displayName").strip;
    profile.email = posted(req, "email").strip;
    profile.language = posted(req, "language");
    profile.theme = posted(req, "theme");
    int status;
    auto refused = attempt(page, status, () {
      ports.authentication.updateProfile(page.identity.tenantId, page.identity.account.id, profile);
    });
    if (refused.length > 0) {
      page.flashKind = "danger";
      page.flash = refused;
      res.statusCode = status;
      return showProfile(res, page, profile);
    }
    setCookie(req, res, languageCookie, profile.language, 365 * 86_400); // also for the next login page
    back(req, res, base ~ "/profile", "success", webText(profile.language, "saved"));
  }

  // ── language ──────────────────────────────────────────────────────────

  /// Remembered in the browser and, with the built-in login, in the profile.
  void switchLanguage(HTTPServerRequest req, HTTPServerResponse res) {
    auto code = req.params.get("code", "");
    if (supportedLanguages.canFind(code)) {
      setCookie(req, res, languageCookie, code, 365 * 86_400);
      try {
        auto who = context.gate.authenticate(req);
        if (!who.account.isNull) {
          ProfileSpec profile;
          assignMatching(profile, who.account);
          profile.language = code;
          ports.authentication.updateProfile(who.tenantId, who.account.id, profile);
        }
      } catch (KymaException) { // not logged in: the cookie is enough
      }
    }
    res.redirect(ownPath(req.query.get("back", base)));
  }

  /// Only paths of the console: never redirect to another site.
  protected string ownPath(string target) const {
    auto own = target == base || target.startsWith(base ~ "/") || target.startsWith(base ~ "?");
    return own && !target.canFind("//") && !target.canFind('\\') && !target.any!(c => c < 0x20) ? target : base;
  }
}
