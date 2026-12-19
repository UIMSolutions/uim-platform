/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The web console: server-side rendered pages (Diet templates in views/)
/// styled with tabler.io and made interactive with htmx. A collapsible left
/// sidebar holds the navigation, a collapsible right sidebar the context
/// (the caller, the rights, notifications, help). English and German.
///
///   GET  /ui                          dashboard (Read); POST /ui/demo-data (Configure)
///   GET  /ui/login, POST /ui/login    built-in login (jwt mode; token in an HttpOnly cookie)
///   POST /ui/logout
///   GET  /ui/lang/{en|de}             switch the language (cookie; also the own profile)
///   GET  /ui/panel/notifications      htmx partial of the right sidebar
///   GET  /ui/packages                 integration packages (Read)
///   GET  /ui/flows                    integration flows (Read); POST deploy, undeploy, send (Operate)
///   GET  /ui/messages[?status=…]      message monitor (Read); POST retry, cancel (Operate)
///   GET  /ui/apis                     API proxies and products (Read)
///   GET  /ui/events                   queues and subscriptions (Read); POST publish, purge (Operate)
///   GET  /ui/partners                 trading partners (Read)
///   GET  /ui/files[?folder=…]         file storage (Read); POST upload (Develop)
///   GET  /ui/files/{id}/download, POST /ui/files/{id}/delete
///   GET  /ui/users …, /ui/roles …     identity and access management (Admin)
///   GET  /ui/rights, POST /ui/rights/toggle   rights matrix (htmx)
///
/// Every state-changing request needs the CSRF token (form field _csrf or
/// header X-CSRF-Token, double submit with an HttpOnly SameSite=Strict
/// cookie).
module uim.platform.integration_suite.presentation.web.console;

import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, render;
import vibe.http.common : Cookie;
import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

enum string tokenCookie = "isu_token";
enum string csrfCookie = "isu_csrf";
enum string langCookie = "isu_lang";
enum string flashCookie = "isu_flash";

/// A role with the number of users holding it.
struct RoleRow {
  Role role;
  size_t users;
}

/// A user with the effective rights.
struct UserRow {
  UserAccount user;
  string[] scopes;
}

class WebConsoleController {
  protected IsuPorts ports;
  protected SecuritySetup security;
  protected string base;
  protected string fioriUrl;
  protected string defaultLanguage;

  this(IsuPorts ports, SecuritySetup security, string defaultLanguage = "en", string fioriUrl = "", string base = "/ui") {
    this.ports = ports;
    this.security = security;
    this.defaultLanguage = defaultLanguage;
    this.fioriUrl = fioriUrl;
    this.base = "/" ~ base.strip("/");
  }

  void registerRoutes(URLRouter router) {
    import offline_web_assets : registerOfflineWebAssets;
    registerOfflineWebAssets(router, base ~ "/assets");
    router.get(base, &dashboard);
    router.get(base ~ "/", &dashboard);
    router.get(base ~ "/login", &loginPage);
    router.post(base ~ "/login", &login);
    router.post(base ~ "/logout", &logout);
    router.get(base ~ "/lang/:code", &language);
    router.get(base ~ "/panel/notifications", &notifications);
    router.post(base ~ "/demo-data", &demoData);
    router.get(base ~ "/packages", &packages);
    router.get(base ~ "/flows", &flows);
    router.post(base ~ "/flows/send", &flowSend);
    router.post(base ~ "/flows/:id/deploy", &flowDeploy);
    router.post(base ~ "/flows/:id/undeploy", &flowUndeploy);
    router.get(base ~ "/messages", &messages);
    router.post(base ~ "/messages/:id/retry", &messageRetry);
    router.post(base ~ "/messages/:id/cancel", &messageCancel);
    router.get(base ~ "/apis", &apis);
    router.get(base ~ "/events", &events);
    router.post(base ~ "/events/publish", &eventPublish);
    router.post(base ~ "/queues/:id/purge", &queuePurge);
    router.get(base ~ "/partners", &partners);
    router.get(base ~ "/files", &files);
    router.post(base ~ "/files", &fileUpload);
    router.get(base ~ "/files/:id/download", &fileDownload);
    router.post(base ~ "/files/:id/delete", &fileDelete);
    router.get(base ~ "/users", &users);
    router.post(base ~ "/users", &userCreate);
    router.get(base ~ "/users/:id", &userEdit);
    router.post(base ~ "/users/:id", &userSave);
    router.post(base ~ "/users/:id/unlock", &userUnlock);
    router.post(base ~ "/users/:id/delete", &userDelete);
    router.get(base ~ "/roles", &roles);
    router.post(base ~ "/roles", &roleCreate);
    router.get(base ~ "/roles/:id", &roleEdit);
    router.post(base ~ "/roles/:id", &roleSave);
    router.post(base ~ "/roles/:id/delete", &roleDelete);
    router.get(base ~ "/rights", &rights);
    router.post(base ~ "/rights/toggle", &rightsToggle);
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

  /// The page model of a request (null: the caller must sign in first —
  /// the answer is already a redirect).
  protected WebPage pageOf(HTTPServerRequest req, HTTPServerResponse res, string title, string active,
    string help = "") @trusted {
    auto lang = req.cookies.get(langCookie, "");
    lang = supportedLanguages.canFind(lang) ? lang : currentLanguage;
    setCurrentLanguage(lang);

    auto ctx = contextOf(req);
    if (security.requireAuthentication && !ctx.authenticated) {
      res.redirect(security.loginEnabled ? base ~ "/login" : "/");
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
      try {
        auto u = ports.users.getUser(TenantId(ctx.tenantId), UserAccountId(ctx.actor));
        page.displayName = u.displayName.length ? u.displayName : u.id.value;
        page.roles = u.roles.dup;
      } catch (Exception) {
      }
    }
    // CSRF (double submit)
    page.csrf = req.cookies.get(csrfCookie, "");
    if (page.csrf.length < 32) {
      page.csrf = randomToken(32);
      setCookie(req, res, csrfCookie, page.csrf, 12 * 3600);
    }
    // flash of the previous POST
    auto flash = req.cookies.get(flashCookie, "");
    if (flash.length) {
      // CookieValueMap.get has percent-decoded the value already
      auto bar = flash.indexOf('|');
      if (bar > 0) {
        auto kind = flash[0 .. bar];
        page.flashKind = ["success", "danger", "warning", "info"].canFind(kind) ? kind : "info";
        page.flash = flash[bar + 1 .. $];
      }
      setCookie(req, res, flashCookie, "", 0);
    }
    res.headers["Cache-Control"] = "no-store";
    res.headers["X-Frame-Options"] = "DENY";
    res.headers["X-Content-Type-Options"] = "nosniff";
    res.headers["Referrer-Policy"] = "same-origin";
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
    if (page is null || !csrfOk(req, res, page))
      return;
    if (!page.can(scope_)) {
      back(req, res, target, "danger", localizedMessage(IsuException.forbidden("error.missingScope", scope_)));
      return;
    }
    try {
      auto message = action();
      back(req, res, target, "success", message.length ? message : page.t("common.saved"));
    } catch (IntegrationSuiteException e)
      back(req, res, target, "danger", localizedMessage(e));
    catch (EntitySetException e)
      back(req, res, target, "danger", localizedMessage(e));
  }

  protected TenantId tenantOf(const WebPage page) const {
    return TenantId(page.tenant);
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
    page.csrf = req.cookies.get(csrfCookie, "");
    if (page.csrf.length < 32) {
      page.csrf = randomToken(32);
      setCookie(req, res, csrfCookie, page.csrf, 12 * 3600);
    }
    auto flash = req.cookies.get(flashCookie, "");
    if (flash.length) {
      // CookieValueMap.get has percent-decoded the value already
      auto bar = flash.indexOf('|');
      if (bar > 0) {
        auto kind = flash[0 .. bar];
        page.flashKind = ["success", "danger", "warning", "info"].canFind(kind) ? kind : "info";
        page.flash = flash[bar + 1 .. $];
      }
      setCookie(req, res, flashCookie, "", 0);
    }
    res.headers["Cache-Control"] = "no-store";
    res.headers["X-Frame-Options"] = "DENY";
    res.render!("login.dt", page);
  }

  void login(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    if (!security.loginEnabled) {
      res.redirect(base);
      return;
    }
    auto csrf = req.cookies.get(csrfCookie, "");
    if (csrf.length < 32 || req.form.get("_csrf", "") != csrf) {
      res.writeBody("CSRF token missing or wrong", 403, "text/plain; charset=UTF-8");
      return;
    }
    auto lang = req.cookies.get(langCookie, "");
    setCurrentLanguage(supportedLanguages.canFind(lang) ? lang : currentLanguage);
    try {
      LoginRequest r;
      auto tenant = req.form.get("tenant", "").strip;
      r.tenantId = TenantId(tenant.length ? tenant : security.defaultTenant);
      if (!ports.tenants.isActive(r.tenantId))
        throw IsuException.unauthorized("auth.tenantSuspended", r.tenantId.value);
      r.username = req.form.get("username", "").strip;
      r.password = req.form.get("password", "");
      if (r.username.length == 0 || r.password.length == 0)
        throw IsuException.invalid("auth.missingCredentials");
      auto result = ports.authentication.login(r);
      setCookie(req, res, tokenCookie, result.token.accessToken, result.token.expiresIn);
      if (lang.length == 0 && supportedLanguages.canFind(result.user.language))
        setCookie(req, res, langCookie, result.user.language, 365 * 86_400, false);
      res.redirect(base);
    } catch (IntegrationSuiteException e) {
      back(req, res, base ~ "/login", "danger", localizedMessage(e));
    }
  }

  void logout(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto csrf = req.cookies.get(csrfCookie, "");
    if (csrf.length < 32 || req.form.get("_csrf", "") != csrf) {
      res.writeBody("CSRF token missing or wrong", 403, "text/plain; charset=UTF-8");
      return;
    }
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
    catch (IntegrationSuiteException) {
    }
    if (items.length > 8)
      items = items[0 .. 8];
    res.render!("panel_notifications.dt", page, items);
  }

  // ── dashboard ─────────────────────────────────────────────────────────────

  void dashboard(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.dashboard", "dashboard", "help.dashboard");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto stats = ports.statistics.compute(tenantOf(page));
    auto usage = ports.files.usage(tenantOf(page), callerOf(page));
    auto recent = ports.messages.list(tenantOf(page), callerOf(page));
    if (recent.length > 8)
      recent = recent[0 .. 8];
    auto flowNames = flowNameMap(page);
    res.render!("dashboard.dt", page, stats, usage, recent, flowNames);
  }

  /// Demo content for an empty tenant (Configure).
  void demoData(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.dashboard", "dashboard");
    act(req, res, page, configureScope, base, () @trusted {
      seedDemoData(ports, tenantOf(page), UserId(page.user));
      return page.t("dashboard.seeded");
    });
  }

  /// Flow id → name (tables of messages).
  protected string[string] flowNameMap(WebPage page) @trusted {
    string[string] names;
    foreach (f; ports.flows.list(tenantOf(page), callerOf(page)))
      names[f.id.value] = f.name;
    return names;
  }

  // ── integration content ───────────────────────────────────────────────────

  void packages(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.packages", "packages", "help.packages");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto items = ports.packages.list(tenantOf(page), callerOf(page));
    items.sort!((a, b) => a.name < b.name);
    size_t[string] flowCount;
    foreach (f; ports.flows.list(tenantOf(page), callerOf(page)))
      flowCount[f.packageId]++;
    size_t[string] fileCount;
    foreach (f; ports.files.list(tenantOf(page), callerOf(page)))
      if (f.packageId.length)
        fileCount[f.packageId]++;
    res.render!("packages.dt", page, items, flowCount, fileCount);
  }

  void flows(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.flows", "flows", "help.flows");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto items = ports.flows.list(tenantOf(page), callerOf(page));
    auto wanted = req.query.get("package", "");
    if (wanted.length)
      items = items.filter!(f => f.packageId == wanted).array;
    items.sort!((a, b) => a.packageId != b.packageId ? a.packageId < b.packageId : a.name < b.name);
    res.render!("flows.dt", page, items, wanted);
  }

  void flowDeploy(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.flows", "flows");
    auto id = req.params.get("id", "");
    act(req, res, page, operateScope, base ~ "/flows", () @trusted {
      auto f = ports.flows.deploy(tenantOf(page), IntegrationFlowId(id), callerOf(page));
      if (f.runtimeStatus == RuntimeStatus.error_)
        throw IsuException.ruleViolation("rule.deploymentFailed", f.name, f.deploymentError);
      return page.t("flows.deployed", f.name);
    });
  }

  void flowUndeploy(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.flows", "flows");
    auto id = req.params.get("id", "");
    act(req, res, page, operateScope, base ~ "/flows", () @trusted {
      auto f = ports.flows.undeploy(tenantOf(page), IntegrationFlowId(id), callerOf(page));
      return page.t("flows.undeployed", f.name);
    });
  }

  /// Send a test message through a started flow (Operate).
  void flowSend(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.flows", "flows");
    act(req, res, page, operateScope, base ~ "/messages", () @trusted {
      SendMessageCommand c;
      c.tenantId = tenantOf(page);
      c.caller = callerOf(page);
      c.flowId = req.form.get("flowId", "").strip;
      c.payload = req.form.get("payload", "");
      c.correlationId = req.form.get("correlationId", "").strip;
      c.sender = page.user;
      c.channel = "ui";
      auto m = ports.flows.send(c);
      return page.t("flows.sent", page.statusText(cast(string) m.status), m.durationMs.to!string);
    });
  }

  // ── message monitor ───────────────────────────────────────────────────────

  void messages(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.messages", "messages", "help.messages");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto status = req.query.get("status", "");
    auto items = ports.messages.list(tenantOf(page), callerOf(page));
    if (status.length)
      items = items.filter!(m => cast(string) m.status == status).array;
    if (items.length > 200)
      items = items[0 .. 200];
    auto flowNames = flowNameMap(page);
    auto started = ports.flows.list(tenantOf(page), callerOf(page)).filter!(f => f.isStarted).array;
    // htmx requests (status filter) get only the table
    if (req.headers.get("HX-Request", "") == "true")
      res.render!("messages_table.dt", page, items, flowNames);
    else
      res.render!("messages.dt", page, items, flowNames, status, started);
  }

  void messageRetry(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.messages", "messages");
    auto id = req.params.get("id", "");
    act(req, res, page, operateScope, base ~ "/messages", () @trusted {
      auto m = ports.messages.retry(tenantOf(page), MessageLogId(id), callerOf(page));
      return page.t("messages.retried", page.statusText(cast(string) m.status));
    });
  }

  void messageCancel(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.messages", "messages");
    auto id = req.params.get("id", "");
    act(req, res, page, operateScope, base ~ "/messages", () @trusted {
      ports.messages.cancel(tenantOf(page), MessageLogId(id), callerOf(page));
      return page.t("messages.cancelled");
    });
  }

  // ── API management, event mesh, partners ──────────────────────────────────

  void apis(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.apis", "apis", "help.apis");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto proxies = ports.apiProxies.list(tenantOf(page), callerOf(page));
    proxies.sort!((a, b) => a.name < b.name);
    auto products = ports.apiProducts.list(tenantOf(page), callerOf(page));
    products.sort!((a, b) => a.name < b.name);
    res.render!("apis.dt", page, proxies, products);
  }

  void events(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.events", "events", "help.events");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto queues = ports.queues.list(tenantOf(page), callerOf(page));
    queues.sort!((a, b) => a.name < b.name);
    auto subscriptions = ports.subscriptions.list(tenantOf(page), callerOf(page));
    subscriptions.sort!((a, b) => a.queueId != b.queueId ? a.queueId < b.queueId : a.name < b.name);
    res.render!("events.dt", page, queues, subscriptions);
  }

  void eventPublish(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.events", "events");
    act(req, res, page, operateScope, base ~ "/events", () @trusted {
      PublishEventCommand c;
      c.tenantId = tenantOf(page);
      c.caller = callerOf(page);
      c.topic = req.form.get("topic", "").strip;
      c.payload = req.form.get("payload", "");
      auto r = ports.queues.publish(c);
      return page.t("events.published", r.topic, r.enqueued.to!string, r.subscriptions.to!string);
    });
  }

  void queuePurge(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.events", "events");
    auto id = req.params.get("id", "");
    act(req, res, page, operateScope, base ~ "/events", () @trusted {
      auto q = ports.queues.purge(tenantOf(page), MessageQueueId(id), callerOf(page));
      return page.t("events.purged", q.name);
    });
  }

  void partners(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.partners", "partners", "help.partners");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto items = ports.partners.list(tenantOf(page), callerOf(page));
    items.sort!((a, b) => a.name < b.name);
    res.render!("partners.dt", page, items);
  }

  // ── file storage ──────────────────────────────────────────────────────────

  struct Upload {
    string name;
    immutable(ubyte)[] content;
  }

  /// The file of a multipart form (field "file").
  protected static Upload uploadedFile(HTTPServerRequest req) @trusted {
    import std.file : read;

    auto part = "file" in req.files;
    if (part is null)
      throw IsuException.invalid("error.fileEmpty");
    Upload u;
    u.name = baseFileName(part.filename.name);
    u.content = cast(immutable(ubyte)[]) read(part.tempPath.toNativeString);
    if (u.name.length == 0)
      u.name = "upload.bin";
    return u;
  }

  void files(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.files", "files", "help.files");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto folder = req.query.get("folder", "");
    auto items = ports.files.list(tenantOf(page), callerOf(page), "folder" in req.query ? folder : null);
    auto folders = ports.files.folders(tenantOf(page), callerOf(page));
    auto usage = ports.files.usage(tenantOf(page), callerOf(page));
    auto packages = ports.packages.list(tenantOf(page), callerOf(page));
    packages.sort!((a, b) => a.name < b.name);
    // htmx requests (folder filter) get only the table
    if (req.headers.get("HX-Request", "") == "true")
      res.render!("files_table.dt", page, items);
    else
      res.render!("files.dt", page, items, folders, folder, usage, packages);
  }

  void fileUpload(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.files", "files");
    if (page is null)
      return;
    auto folder = normalizeFolder(req.form.get("folder", ""));
    auto target = base ~ "/files" ~ (folder.length ? "?folder=" ~ urlEncode(folder) : "");
    if (!csrfOk(req, res, page))
      return;
    if (!page.can(developScope)) {
      back(req, res, target, "danger", localizedMessage(IsuException.forbidden("error.missingScope", developScope)));
      return;
    }
    try {
      auto upload = uploadedFile(req);
      UploadFileCommand c;
      c.tenantId = tenantOf(page);
      c.caller = callerOf(page);
      c.fileName = upload.name;
      c.folder = folder;
      c.packageId = req.form.get("packageId", "");
      c.description = req.form.get("description", "");
      c.content = upload.content;
      c.channel = "ui";
      auto f = ports.files.upload(c);
      back(req, res, target, "success", page.t("files.stored", f.path));
    } catch (IntegrationSuiteException e)
      back(req, res, target, "danger", localizedMessage(e));
  }

  void fileDownload(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.files", "files");
    if (page is null || !allowed(res, page, readScope))
      return;
    try {
      auto id = StoredFileId(req.params.get("id", ""));
      auto f = ports.files.get(tenantOf(page), id, callerOf(page));
      writeFileDownload(res, f, ports.files.content(tenantOf(page), id, callerOf(page)));
    } catch (IntegrationSuiteException e)
      back(req, res, base ~ "/files", "danger", localizedMessage(e));
  }

  void fileDelete(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.files", "files");
    act(req, res, page, developScope, base ~ "/files", () {
      ports.files.remove(tenantOf(page), StoredFileId(req.params.get("id", "")), callerOf(page));
      return page.t("common.deleted");
    });
  }

  // ── users ─────────────────────────────────────────────────────────────────

  protected UserRow[] userRows(WebPage page) @trusted {
    auto t = tenantOf(page);
    auto list = ports.users.listUsers(t);
    list.sort!((a, b) => a.id.value < b.id.value);
    return list.map!(u => UserRow(u, ports.users.scopesOf(t, u))).array;
  }

  protected Role[] roleList(WebPage page) @trusted {
    auto list = ports.roles.list(tenantOf(page), callerOf(page));
    list.sort!((a, b) => a.builtIn != b.builtIn ? a.builtIn : a.id.value < b.id.value);
    return list;
  }

  void users(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.users", "users", "help.users");
    if (page is null || !allowed(res, page, adminScope))
      return;
    auto rows = userRows(page);
    auto roles = roleList(page);
    res.render!("users.dt", page, rows, roles);
  }

  void userEdit(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "users.edit", "users", "help.users");
    if (page is null || !allowed(res, page, adminScope))
      return;
    try {
      auto u = ports.users.getUser(tenantOf(page), UserAccountId(req.params.get("id", "")));
      auto row = UserRow(u, ports.users.scopesOf(tenantOf(page), u));
      auto roles = roleList(page);
      res.render!("user.dt", page, row, roles);
    } catch (IntegrationSuiteException e)
      back(req, res, base ~ "/users", "danger", localizedMessage(e));
  }

  /// Checked boxes of a multi-value form field.
  protected static string[] formValues(HTTPServerRequest req, string name) @trusted {
    return req.form.getAll(name).map!(v => v.strip).filter!(v => v.length > 0).array;
  }

  void userCreate(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.users", "users");
    act(req, res, page, adminScope, base ~ "/users", () @trusted {
      if (!security.loginEnabled)
        throw IsuException.ruleViolation("auth.loginDisabled");
      CreateUserRequest r;
      r.tenantId = tenantOf(page);
      r.actor = UserId(page.user);
      r.id = req.form.get("id", "").strip;
      r.displayName = req.form.get("displayName", "").strip;
      r.email = req.form.get("email", "").strip;
      r.language = req.form.get("language", page.lang);
      r.password = req.form.get("password", "");
      r.roles = formValues(req, "roles");
      ports.users.createUser(r);
      return page.t("common.saved") ~ ": " ~ r.id;
    });
  }

  void userSave(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "users.edit", "users");
    auto id = req.params.get("id", "");
    act(req, res, page, adminScope, base ~ "/users/" ~ urlEncode(id), () @trusted {
      UpdateUserRequest r;
      r.tenantId = tenantOf(page);
      r.actor = UserId(page.user);
      r.id = id;
      r.displayName = req.form.get("displayName", "").strip;
      r.email = req.form.get("email", "").strip;
      r.language = req.form.get("language", "en");
      r.roles = formValues(req, "roles");
      r.locked = req.form.get("locked", "") == "on";
      auto password = req.form.get("password", "");
      if (password.length)
        r.password = password;
      ports.users.updateUser(r);
      return "";
    });
  }

  void userUnlock(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "users.edit", "users");
    auto id = req.params.get("id", "");
    act(req, res, page, adminScope, base ~ "/users", () {
      ports.users.unlockUser(tenantOf(page), UserAccountId(id), UserId(page.user));
      return "";
    });
  }

  void userDelete(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.users", "users");
    auto id = req.params.get("id", "");
    act(req, res, page, adminScope, base ~ "/users", () {
      ports.users.deleteUser(tenantOf(page), UserAccountId(id), UserId(page.user));
      return page.t("common.deleted");
    });
  }

  // ── roles and rights ──────────────────────────────────────────────────────

  void roles(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.roles", "roles", "help.roles");
    if (page is null || !allowed(res, page, adminScope))
      return;
    auto users = ports.users.listUsers(tenantOf(page));
    auto rows = roleList(page).map!(r => RoleRow(r, users.count!(u => u.hasRole(r.id.value)))).array;
    res.render!("roles.dt", page, rows);
  }

  void roleEdit(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "roles.edit", "roles", "help.roles");
    if (page is null || !allowed(res, page, adminScope))
      return;
    try {
      auto role = ports.roles.get(tenantOf(page), RoleId(req.params.get("id", "")), callerOf(page));
      auto members = ports.users.listUsers(tenantOf(page)).filter!(u => u.hasRole(role.id.value)).array;
      res.render!("role.dt", page, role, members);
    } catch (IntegrationSuiteException e)
      back(req, res, base ~ "/roles", "danger", localizedMessage(e));
  }

  void roleCreate(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.roles", "roles");
    act(req, res, page, adminScope, base ~ "/roles", () @trusted {
      auto input = RoleInput(req.form.get("name", ""), req.form.get("description", ""), formValues(req, "scopes"));
      auto r = ports.roles.create(createCommand(tenantOf(page), callerOf(page), req.form.get("id", "").strip, input));
      return page.t("common.saved") ~ ": " ~ r.name;
    });
  }

  void roleSave(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "roles.edit", "roles");
    auto id = req.params.get("id", "");
    act(req, res, page, adminScope, base ~ "/roles/" ~ urlEncode(id), () @trusted {
      UpdateCommand!RoleInput c;
      c.tenantId = tenantOf(page);
      c.caller = callerOf(page);
      c.id = id;
      c.changes.values = RoleInput(req.form.get("name", ""), req.form.get("description", ""), formValues(req, "scopes"));
      c.changes.set("name").set("description").set("scopes");
      ports.roles.update(c);
      return "";
    });
  }

  void roleDelete(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.roles", "roles");
    auto id = req.params.get("id", "");
    act(req, res, page, adminScope, base ~ "/roles", () {
      ports.roles.remove(tenantOf(page), RoleId(id), callerOf(page));
      return page.t("common.deleted");
    });
  }

  void rights(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.rights", "rights", "help.rights");
    if (page is null || !allowed(res, page, adminScope))
      return;
    auto roles = roleList(page);
    res.render!("rights.dt", page, roles);
  }

  /// htmx: grant or revoke one right of a role; answers the matrix row.
  void rightsToggle(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.rights", "rights");
    if (page is null || !csrfOk(req, res, page))
      return;
    auto id = req.form.get("role", "");
    auto scope_ = req.form.get("scope", "");
    string error;
    Role role;
    try {
      if (!page.can(adminScope))
        throw IsuException.forbidden("error.missingScope", adminScope);
      role = ports.roles.get(tenantOf(page), RoleId(id), callerOf(page));
      UpdateCommand!RoleInput c;
      c.tenantId = tenantOf(page);
      c.caller = callerOf(page);
      c.id = id;
      c.changes.values.scopes = role.grants(scope_) ? revokeScope(role.scopes, scope_) : grantScope(role.scopes, scope_);
      c.changes.set("scopes");
      role = ports.roles.update(c);
    } catch (IntegrationSuiteException e) {
      error = localizedMessage(e);
      try
        role = ports.roles.get(tenantOf(page), RoleId(id), callerOf(page));
      catch (Exception) {
      }
    }
    if (error.length) {
      Json trigger = Json.emptyObject;
      trigger["isu-error"] = error;
      res.headers["HX-Trigger"] = trigger.toString;
    }
    if (role.isNull) {
      res.writeBody("", 200, "text/html; charset=UTF-8");
      return;
    }
    res.render!("rights_row.dt", page, role);
  }

  protected static string urlEncode(string s) @trusted {
    import std.uri : encodeComponent;

    return encodeComponent(s);
  }
}
