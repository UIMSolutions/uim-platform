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
///   GET  /ui                          dashboard (Read); POST /ui/demo-data (Manage)
///   GET  /ui/login, POST /ui/login    built-in login (jwt mode; token in an HttpOnly cookie)
///   POST /ui/logout
///   GET  /ui/lang/{en|de}             switch the language (cookie; also the own profile)
///   GET  /ui/panel/notifications      htmx partial of the right sidebar
///   GET  /ui/brokers, /ui/topics      brokers; topics and subscriptions (Read)
///   GET  /ui/queues                   queues (Read); POST /ui/queues/{id}/receive (Publish), …/purge (Manage)
///   GET  /ui/messages[?status=&queue=], /ui/messages/{id}   messages (Read)
///   POST /ui/messages/{id}/acknowledge | reject (Publish) | delete (Manage)
///   GET  /ui/publish, POST /ui/publish   publish a message (Publish; htmx result)
///   GET  /ui/files[?folder=…]         file storage (Read); POST upload (Manage)
///   GET  /ui/files/{id}/download, POST /ui/files/{id}/delete
///   GET  /ui/users …, /ui/roles …     identity and access management (Admin)
///   GET  /ui/rights, POST /ui/rights/toggle   rights matrix (htmx)
///   GET  /ui/audit[?category=…]       audit log (Admin)
///
/// Every state-changing request needs the CSRF token (form field _csrf or
/// header X-CSRF-Token, double submit with an HttpOnly SameSite=Strict
/// cookie). With the built-in login the rights are read from the roles on
/// every request, not from the token: a revoked role or a locked user takes
/// effect at once.
module uim.platform.event_mesh.presentation.web.console;

import std.range : take;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, render;
import vibe.http.common : Cookie;
import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

enum string tokenCookie = "evm_token";
enum string csrfCookie = "evm_csrf";
enum string langCookie = "evm_lang";
enum string flashCookie = "evm_flash";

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

/// A queue with its load.
struct QueueRow {
  EventQueue queue;
  string broker;
  long depth;
  long bytes;
  long percent; /// of the spool
}

/// Most entries of a list page.
enum size_t maxListRows = 200;
/// Characters of a payload shown on its page.
enum size_t maxPayloadPreview = 64 * 1024;

/// JSON for an HTTP header: header values are not UTF-8, so other
/// characters than ASCII are escaped.
string asciiJson(Json j) @trusted {
  string r;
  foreach (wchar c; j.toString.to!wstring)
    r ~= c < 0x80 ? [cast(immutable char) c].idup : format("\\u%04x", cast(uint) c);
  return r;
}

class WebConsoleController {
  protected EventMeshPorts ports;
  protected SecuritySetup security;
  protected string base;
  protected string fioriUrl;
  protected string defaultLanguage;

  this(EventMeshPorts ports, SecuritySetup security, string defaultLanguage = "en", string fioriUrl = "", string base = "/ui") {
    this.ports = ports;
    this.security = security;
    this.defaultLanguage = defaultLanguage;
    this.fioriUrl = fioriUrl;
    this.base = "/" ~ base.strip("/");
  }

  void registerRoutes(URLRouter router) {
    router.get(base, &dashboard);
    router.get(base ~ "/", &dashboard);
    router.get(base ~ "/login", &loginPage);
    router.post(base ~ "/login", &login);
    router.post(base ~ "/logout", &logout);
    router.get(base ~ "/lang/:code", &language);
    router.get(base ~ "/panel/notifications", &notifications);
    router.post(base ~ "/demo-data", &demoData);
    router.get(base ~ "/brokers", &brokers);
    router.get(base ~ "/queues", &queues);
    router.post(base ~ "/queues/:id/receive", &queueReceive);
    router.post(base ~ "/queues/:id/purge", &queuePurge);
    router.get(base ~ "/topics", &topics);
    router.get(base ~ "/messages", &messages);
    router.get(base ~ "/messages/:id", &message);
    router.post(base ~ "/messages/:id/acknowledge", &messageAcknowledge);
    router.post(base ~ "/messages/:id/reject", &messageReject);
    router.post(base ~ "/messages/:id/delete", &messageDelete);
    router.get(base ~ "/publish", &publishPage);
    router.post(base ~ "/publish", &publish);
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
    router.get(base ~ "/audit", &audit);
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
      catch (EventMeshException) {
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
    if (page is null || !csrfOk(req, res, page))
      return;
    if (!page.can(scope_)) {
      back(req, res, target, "danger", localizedMessage(EventMeshException.forbidden("error.missingScope", scope_)));
      return;
    }
    try {
      auto message = action();
      back(req, res, target, "success", message.length ? message : page.t("common.saved"));
    } catch (EventMeshException e)
      back(req, res, target, "danger", localizedMessage(e));
    catch (EntitySetException e)
      back(req, res, target, "danger", localizedMessage(e));
    catch (Exception e) {
      logServiceEvent("error", "web console action failed", Json(["target": Json(target), "error": Json(e.msg)]));
      back(req, res, target, "danger", localizedMessage(new Exception("Internal error")));
    }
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
        throw EventMeshException.unauthorized("auth.tenantSuspended", r.tenantId.value);
      r.username = req.form.get("username", "").strip;
      r.password = req.form.get("password", "");
      if (r.username.length == 0 || r.password.length == 0)
        throw EventMeshException.invalid("auth.missingCredentials");
      auto result = ports.authentication.login(r);
      setCookie(req, res, tokenCookie, result.token.accessToken, result.token.expiresIn);
      if (lang.length == 0 && supportedLanguages.canFind(result.user.language))
        setCookie(req, res, langCookie, result.user.language, 365 * 86_400, false);
      res.redirect(base);
    } catch (EventMeshException e) {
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
    catch (EventMeshException) {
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
    auto items = ports.messages.list(tenantOf(page), callerOf(page));
    if (items.length > 8)
      items = items[0 .. 8];
    auto targets = targetNames(page);
    res.render!("dashboard.dt", page, stats, usage, items, targets);
  }

  /// Demo content for an empty tenant (Manage).
  void demoData(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.dashboard", "dashboard");
    act(req, res, page, manageScope, base, () @trusted {
      auto r = seedDemoData(ports, tenantOf(page), UserId(page.user));
      return page.t("dashboard.seeded", r.brokers.to!string, r.queues.to!string, r.messages.to!string);
    });
  }

  // ── event mesh ────────────────────────────────────────────────────────────

  /// Broker id → name.
  protected string[string] brokerNames(WebPage page) @trusted {
    string[string] names;
    foreach (b; ports.brokers.list(tenantOf(page), callerOf(page)))
      names[b.id.value] = b.name;
    return names;
  }

  /// "queue:<id>" and "subscription:<id>" → name (tables of messages).
  protected string[string] targetNames(WebPage page) @trusted {
    string[string] names;
    foreach (q; ports.queues.list(tenantOf(page), callerOf(page)))
      names["queue:" ~ q.id.value] = q.name;
    foreach (s; ports.subscriptions.list(tenantOf(page), callerOf(page)))
      names["subscription:" ~ s.id.value] = s.name;
    return names;
  }

  void brokers(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.brokers", "brokers", "help.brokers");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto t = tenantOf(page);
    auto c = callerOf(page);
    auto items = ports.brokers.list(t, c);
    items.sort!((a, b) => a.name < b.name);
    long[string] queueCount, topicCount, subscriptionCount;
    foreach (q; ports.queues.list(t, c))
      queueCount[q.brokerServiceId.value]++;
    foreach (x; ports.topics.list(t, c))
      topicCount[x.brokerServiceId.value]++;
    foreach (s; ports.subscriptions.list(t, c))
      subscriptionCount[s.brokerServiceId.value]++;
    res.render!("brokers.dt", page, items, queueCount, topicCount, subscriptionCount);
  }

  void queues(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.queues", "queues", "help.queues");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto names = brokerNames(page);
    auto loads = ports.queues.loads(tenantOf(page));
    QueueRow[] rows;
    string[string] queueNames;
    foreach (q; ports.queues.list(tenantOf(page), callerOf(page))) {
      queueNames[q.id.value] = q.name;
      auto load = loads.get(q.id.value, QueueLoad.init);
      QueueRow r;
      r.queue = q;
      r.broker = names.get(q.brokerServiceId.value, q.brokerServiceId.value);
      r.depth = load.depth;
      r.bytes = load.bytes;
      r.percent = q.spoolBytes > 0 ? min(100L, load.bytes * 100 / q.spoolBytes) : 0;
      rows ~= r;
    }
    rows.sort!((a, b) => a.broker != b.broker ? a.broker < b.broker : a.queue.name < b.queue.name);
    res.render!("queues.dt", page, rows, queueNames);
  }

  /// Take the next message of a queue and show it (Publish).
  void queueReceive(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.queues", "queues");
    auto target = base ~ "/queues";
    if (page is null || !csrfOk(req, res, page))
      return;
    try {
      ReceiveRequest r;
      r.tenantId = tenantOf(page);
      r.caller = callerOf(page);
      r.queueId = req.params.get("id", "");
      auto m = ports.messages.receive(r);
      if (m.isNull)
        back(req, res, target, "info", page.t("queues.empty"));
      else
        res.redirect(base ~ "/messages/" ~ urlEncode(m.id.value));
    } catch (EventMeshException e)
      back(req, res, target, "danger", localizedMessage(e));
  }

  void queuePurge(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.queues", "queues");
    auto id = req.params.get("id", "");
    act(req, res, page, manageScope, base ~ "/queues", () {
      auto r = ports.queues.purge(tenantOf(page), EventQueueId(id), callerOf(page));
      return page.t("queues.purged", r.messages.to!string);
    });
  }

  void topics(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.topics", "topics", "help.topics");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto t = tenantOf(page);
    auto c = callerOf(page);
    auto items = ports.topics.list(t, c);
    items.sort!((a, b) => a.topicString < b.topicString);
    auto subscriptions = ports.subscriptions.list(t, c);
    subscriptions.sort!((a, b) => a.name < b.name);
    auto brokers = brokerNames(page);
    auto targets = targetNames(page);
    string[string] schemas;
    foreach (s; ports.schemas.list(t, c))
      schemas[s.id.value] = s.name ~ " " ~ s.version_;
    res.render!("topics.dt", page, items, subscriptions, brokers, targets, schemas);
  }

  void messages(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.messages", "messages", "help.messages");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto status = req.query.get("status", "");
    auto queue = req.query.get("queue", "");
    auto items = ports.messages.list(tenantOf(page), callerOf(page));
    if (status.length)
      items = items.filter!(m => cast(string) m.status == status).array;
    if (queue.length)
      items = items.filter!(m => m.queueId.value == queue).array;
    auto total = items.length;
    if (items.length > maxListRows)
      items = items[0 .. maxListRows];
    auto targets = targetNames(page);
    if (wantsPartial(req)) {
      res.render!("messages_table.dt", page, items, targets, total);
      return;
    }
    string[] statuses = "" ~ domainEnumValues!MessageStatus;
    res.render!("messages.dt", page, items, targets, total, statuses, status, queue);
  }

  void message(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "messages.details", "messages", "help.message");
    if (page is null || !allowed(res, page, readScope))
      return;
    try {
      auto m = ports.messages.get(tenantOf(page), EventMessageId(req.params.get("id", "")), callerOf(page));
      auto truncated = m.payload.length > maxPayloadPreview;
      // cut between characters, never inside one
      auto payload = truncated ? m.payload.take(maxPayloadPreview).to!string : m.payload;
      auto targets = targetNames(page);
      auto brokers = brokerNames(page);
      res.render!("message.dt", page, m, payload, truncated, targets, brokers);
    } catch (EventMeshException e)
      back(req, res, base ~ "/messages", "danger", localizedMessage(e));
  }

  void messageAcknowledge(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "messages.details", "messages");
    auto id = req.params.get("id", "");
    act(req, res, page, publishScope, base ~ "/messages/" ~ urlEncode(id), () {
      auto m = ports.messages.acknowledge(tenantOf(page), EventMessageId(id), callerOf(page));
      return page.t("common.status") ~ ": " ~ page.statusText(cast(string) m.status);
    });
  }

  void messageReject(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "messages.details", "messages");
    auto id = req.params.get("id", "");
    act(req, res, page, publishScope, base ~ "/messages/" ~ urlEncode(id), () {
      auto m = ports.messages.reject(tenantOf(page), EventMessageId(id), callerOf(page));
      return page.t("common.status") ~ ": " ~ page.statusText(cast(string) m.status);
    });
  }

  void messageDelete(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "messages.details", "messages");
    auto id = req.params.get("id", "");
    act(req, res, page, manageScope, base ~ "/messages", () {
      ports.messages.remove(tenantOf(page), EventMessageId(id), callerOf(page));
      return page.t("common.deleted");
    });
  }

  void publishPage(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.publish", "publish", "help.publish");
    if (page is null || !allowed(res, page, publishScope))
      return;
    auto t = tenantOf(page);
    auto c = callerOf(page);
    auto brokers = ports.brokers.list(t, c);
    // brokers that accept messages first: the first one is preselected
    brokers.sort!((a, b) => a.status.isOperational != b.status.isOperational ? a.status.isOperational : a.name < b.name);
    auto queues = ports.queues.list(t, c);
    queues.sort!((a, b) => a.name < b.name);
    auto topics = ports.topics.list(t, c).map!(x => x.topicString).array.sort.uniq.array;
    res.render!("publish.dt", page, brokers, queues, topics);
  }

  /// Publish a message (Publish). htmx gets the outcome as an alert (the
  /// form keeps its values); without JavaScript it is a flash message.
  void publish(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.publish", "publish");
    if (page is null || !csrfOk(req, res, page))
      return;
    string kind = "success", text;
    try {
      PublishRequest r;
      r.tenantId = tenantOf(page);
      r.caller = callerOf(page);
      r.queueId = req.form.get("queueId", "");
      if (r.queueId.length == 0) {
        r.brokerServiceId = req.form.get("brokerServiceId", "");
        r.topicString = req.form.get("topicString", "").strip;
      }
      r.contentType = req.form.get("contentType", "application/json").strip;
      r.priority = req.form.get("priority", "normal");
      r.correlationId = req.form.get("correlationId", "").strip;
      r.payload = req.form.get("payload", "");
      auto ttl = req.form.get("timeToLive", "").strip;
      if (ttl.length) {
        try
          r.timeToLive = ttl.to!long;
        catch (ConvException) {
          kind = "danger";
          text = page.t("publish.noTtl");
        }
      }
      if (text.length == 0) {
        auto p = ports.messages.publish(r);
        text = page.t("publish.done", p.delivered.to!string, p.rejected.to!string, p.brokers.to!string);
        if (p.rejected > 0)
          kind = "warning";
      }
    } catch (EventMeshException e) {
      kind = "danger";
      text = localizedMessage(e);
    }
    if (isHtmx(req)) {
      import vibe.textfilter.html : htmlEscape;

      res.writeBody(`<div class="alert alert-` ~ kind ~ `" role="alert">` ~ htmlEscape(text) ~ `</div>`, 200,
        "text/html; charset=UTF-8");
    } else
      back(req, res, base ~ "/publish", kind, text);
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
      throw EventMeshException.invalid("error.fileEmpty");
    Upload u;
    u.name = baseFileName(part.filename.name);
    u.content = cast(immutable(ubyte)[]) read(part.tempPath.toString);
    if (u.name.length == 0)
      u.name = "upload.bin";
    return u;
  }

  void files(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.files", "files", "help.files");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto folder = normalizeFolder(req.query.get("folder", ""));
    // one pass over the storage: folders and usage come from the same list
    auto all = ports.files.list(tenantOf(page), callerOf(page));
    auto folders = all.map!(f => f.folder).filter!(f => f.length > 0).array.sort.uniq.array;
    long[2] usage = [cast(long) all.length, all.map!(f => f.sizeBytes).sum(0L)];
    auto items = folder.length ? all.filter!(f => f.folder == folder).array : all;
    auto brokers = brokerNames(page);
    if (wantsPartial(req))
      res.render!("files_table.dt", page, items, brokers);
    else
      res.render!("files.dt", page, items, folders, folder, usage, brokers);
  }

  void fileUpload(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.files", "files");
    if (page is null)
      return;
    auto folder = normalizeFolder(req.form.get("folder", ""));
    auto target = base ~ "/files" ~ (folder.length ? "?folder=" ~ urlEncode(folder) : "");
    if (!csrfOk(req, res, page))
      return;
    if (!page.can(manageScope)) {
      back(req, res, target, "danger", localizedMessage(EventMeshException.forbidden("error.missingScope", manageScope)));
      return;
    }
    try {
      auto upload = uploadedFile(req);
      UploadFileCommand c;
      c.tenantId = tenantOf(page);
      c.caller = callerOf(page);
      c.fileName = upload.name;
      c.folder = folder;
      c.brokerServiceId = req.form.get("brokerServiceId", "");
      c.description = req.form.get("description", "");
      c.content = upload.content;
      c.channel = "ui";
      auto f = ports.files.upload(c);
      back(req, res, target, "success", page.t("files.stored", f.path));
    } catch (EventMeshException e)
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
    } catch (EventMeshException e)
      back(req, res, base ~ "/files", "danger", localizedMessage(e));
  }

  void fileDelete(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.files", "files");
    act(req, res, page, page !is null && page.can(adminScope) ? adminScope : manageScope, base ~ "/files", () {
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
    } catch (EventMeshException e)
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
        throw EventMeshException.ruleViolation("auth.loginDisabled");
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
    } catch (EventMeshException e)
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
        throw EventMeshException.forbidden("error.missingScope", adminScope);
      role = ports.roles.get(tenantOf(page), RoleId(id), callerOf(page));
      UpdateCommand!RoleInput c;
      c.tenantId = tenantOf(page);
      c.caller = callerOf(page);
      c.id = id;
      c.changes.values.scopes = role.grants(scope_) ? revokeScope(role.scopes, scope_) : grantScope(role.scopes, scope_);
      c.changes.set("scopes");
      role = ports.roles.update(c);
    } catch (EventMeshException e) {
      error = localizedMessage(e);
      try
        role = ports.roles.get(tenantOf(page), RoleId(id), callerOf(page));
      catch (Exception) {
      }
    }
    if (error.length) {
      Json trigger = Json.emptyObject;
      trigger["evm-error"] = error;
      res.headers["HX-Trigger"] = asciiJson(trigger);
    }
    if (role.isNull) {
      res.writeBody("", 200, "text/html; charset=UTF-8");
      return;
    }
    res.render!("rights_row.dt", page, role);
  }

  // ── audit log ─────────────────────────────────────────────────────────────

  void audit(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.audit", "audit", "help.audit");
    if (page is null || !allowed(res, page, adminScope))
      return;
    auto category = req.query.get("category", "");
    auto items = ports.auditLog.list(tenantOf(page));
    if (category.length)
      items = items.filter!(e => cast(string) e.category == category).array;
    auto total = items.length;
    if (items.length > maxListRows)
      items = items[0 .. maxListRows];
    if (wantsPartial(req)) {
      res.render!("audit_table.dt", page, items, total);
      return;
    }
    string[] categories = "" ~ domainEnumValues!LogCategory;
    res.render!("audit.dt", page, items, total, categories, category);
  }

  protected static string urlEncode(string s) @trusted {
    import std.uri : encodeComponent;

    return encodeComponent(s);
  }
}

///
unittest {
  auto j = Json(["evm-error": Json("Rolle „Prüfer“ 😀")]);
  auto text = asciiJson(j);
  assert(text.all!(c => c < 0x80));
  assert(parseJsonString(text) == j, "browsers read back the original text");
}
