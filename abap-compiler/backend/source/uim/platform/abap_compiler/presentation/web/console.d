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
///   GET  /ui                          dashboard (Read); POST /ui/demo-data (Develop)
///   GET  /ui/login, POST /ui/login    built-in login (jwt mode; token in an HttpOnly cookie)
///   POST /ui/logout
///   GET  /ui/lang/{en|de}             switch the language (cookie; also the own profile)
///   GET  /ui/panel/notifications      htmx partial of the right sidebar
///   GET  /ui/programs[?state=…&q=…]   program repository (Read); POST create (Develop)
///   GET  /ui/programs/{id}            source editor; POST save, delete (Develop)
///   POST /ui/programs/{id}/check|compile   syntax check / compilation (Compile)
///   GET  /ui/programs/{id}/source     the source as .abap download
///   GET  /ui/compile, POST /ui/compile     ad-hoc compiler (Compile; htmx result)
///   GET  /ui/jobs[?status=…], /ui/jobs/{id}   compilation jobs and diagnostics (Read)
///   GET  /ui/files[?folder=…&program=…]   file storage (Read); POST upload (Develop)
///   GET  /ui/files/{id}/download, POST /ui/files/{id}/delete
///   GET  /ui/users …, /ui/roles …     identity and access management (Admin)
///   GET  /ui/rights, POST /ui/rights/toggle   rights matrix (htmx)
///
/// Every state-changing request needs the CSRF token (form field _csrf or
/// header X-CSRF-Token, double submit with an HttpOnly SameSite=Strict
/// cookie).
module uim.platform.abap_compiler.presentation.web.console;

import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, render;
import vibe.http.common : Cookie;
import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

enum string tokenCookie = "abap_token";
enum string csrfCookie = "abap_csrf";
enum string langCookie = "abap_lang";
enum string flashCookie = "abap_flash";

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

/// Starting point of the ad-hoc compiler.
enum string sampleSource = "REPORT zhello_console.\n\nDATA lv_name TYPE string VALUE 'World'.\n\nWRITE: / 'Hello', lv_name.\n";

class WebConsoleController {
  protected AbapPorts ports;
  protected SecuritySetup security;
  protected string base;
  protected string fioriUrl;
  protected string defaultLanguage;

  this(AbapPorts ports, SecuritySetup security, string defaultLanguage = "en", string fioriUrl = "", string base = "/ui") {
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
    router.get(base ~ "/programs", &programs);
    router.post(base ~ "/programs", &programCreate);
    router.get(base ~ "/programs/:id", &programEdit);
    router.post(base ~ "/programs/:id", &programSave);
    router.post(base ~ "/programs/:id/delete", &programDelete);
    router.post(base ~ "/programs/:id/check", &programCheck);
    router.post(base ~ "/programs/:id/compile", &programCompile);
    router.get(base ~ "/programs/:id/source", &programSource);
    router.get(base ~ "/compile", &compilePage);
    router.post(base ~ "/compile", &compileRun);
    router.get(base ~ "/jobs", &jobs);
    router.get(base ~ "/jobs/:id", &job);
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
      back(req, res, target, "danger", localizedMessage(AbapException.forbidden("error.missingScope", scope_)));
      return;
    }
    try {
      auto message = action();
      back(req, res, target, "success", message.length ? message : page.t("common.saved"));
    } catch (AbapException e)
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
        throw AbapException.unauthorized("auth.tenantSuspended", r.tenantId.value);
      r.username = req.form.get("username", "").strip;
      r.password = req.form.get("password", "");
      if (r.username.length == 0 || r.password.length == 0)
        throw AbapException.invalid("auth.missingCredentials");
      auto result = ports.authentication.login(r);
      setCookie(req, res, tokenCookie, result.token.accessToken, result.token.expiresIn);
      if (lang.length == 0 && supportedLanguages.canFind(result.user.language))
        setCookie(req, res, langCookie, result.user.language, 365 * 86_400, false);
      res.redirect(base);
    } catch (AbapException e) {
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
    catch (AbapException) {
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
    auto recent = ports.jobs.list(tenantOf(page), callerOf(page));
    if (recent.length > 8)
      recent = recent[0 .. 8];
    res.render!("dashboard.dt", page, stats, usage, recent);
  }

  /// Demo content for an empty tenant (Develop).
  void demoData(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.dashboard", "dashboard");
    act(req, res, page, developScope, base, () @trusted {
      auto r = seedDemoData(ports, tenantOf(page), UserId(page.user));
      return page.t("dashboard.seeded", r.programs.to!string, r.jobs.to!string);
    });
  }

  // ── programs ──────────────────────────────────────────────────────────────

  void programs(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    import std.uni : toLower;

    auto page = pageOf(req, res, "nav.programs", "programs", "help.programs");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto state = req.query.get("state", "");
    auto query = req.query.get("q", "").strip;
    auto items = ports.programs.list(tenantOf(page), callerOf(page));
    if (state.length)
      items = items.filter!(p => cast(string) p.compileState == state).array;
    if (query.length) {
      auto q = query.toLower;
      items = items.filter!(p => p.name.toLower.canFind(q) || p.title.toLower.canFind(q)
          || p.packageName.toLower.canFind(q)).array;
    }
    items.sort!((a, b) => a.name < b.name);
    res.render!("programs.dt", page, items, state, query);
  }

  protected ProgramInput programInputOf(HTTPServerRequest req) @trusted {
    ProgramInput i;
    i.name = req.form.get("name", "").strip;
    i.title = req.form.get("title", "").strip;
    i.programType = req.form.get("programType", "report");
    i.packageName = req.form.get("packageName", "$TMP").strip;
    i.sourceCode = req.form.get("sourceCode", "").replace("\r\n", "\n");
    return i;
  }

  void programCreate(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.programs", "programs");
    if (page is null || !csrfOk(req, res, page))
      return;
    if (!page.can(developScope)) {
      back(req, res, base ~ "/programs", "danger", localizedMessage(AbapException.forbidden("error.missingScope",
          developScope)));
      return;
    }
    try {
      auto input = programInputOf(req);
      input.language = page.lang.toUpper;
      if (input.sourceCode.length == 0)
        input.sourceCode = defaultSourceOf(input.name, input.programType);
      auto p = ports.programs.create(createCommand(tenantOf(page), callerOf(page), "", input));
      back(req, res, base ~ "/programs/" ~ urlEncode(p.id.value), "success", page.t("programs.created", p.name));
    } catch (AbapException e)
      back(req, res, base ~ "/programs", "danger", localizedMessage(e));
  }

  /// The skeleton of a new program.
  protected static string defaultSourceOf(string name, string type) {
    import std.uni : toLower;

    auto n = name.toLower;
    switch (type) {
    case "include":
      return "*&---------------------------------------------------------------------*\n*& Include " ~ name.toUpper ~ "\n*&---------------------------------------------------------------------*\n";
    case "classPool":
      return "CLASS " ~ n ~ " DEFINITION PUBLIC.\n  PUBLIC SECTION.\nENDCLASS.\n\nCLASS " ~ n ~ " IMPLEMENTATION.\nENDCLASS.\n";
    case "interfacePool":
      return "INTERFACE " ~ n ~ " PUBLIC.\nENDINTERFACE.\n";
    case "functionGroup":
      return "FUNCTION-POOL " ~ n ~ ".\n";
    case "typePool":
      return "TYPE-POOL " ~ n ~ ".\n";
    case "modulePool", "subroutinePool":
      return "PROGRAM " ~ n ~ ".\n";
    default:
      return "REPORT " ~ n ~ ".\n\n";
    }
  }

  void programEdit(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.programs", "programs", "help.program");
    if (page is null || !allowed(res, page, readScope))
      return;
    try {
      auto t = tenantOf(page);
      auto c = callerOf(page);
      auto program = ports.programs.get(t, AbapProgramId(req.params.get("id", "")), c);
      auto jobs = ports.jobs.list(t, c).filter!(j => j.programId == program.id).array;
      CompilationJob last;
      if (program.lastJobId.length)
        foreach (j; jobs)
          if (j.id.value == program.lastJobId) {
            last = j;
            break;
          }
      auto files = ports.files.list(t, c).filter!(f => f.programId == program.id.value).array;
      res.render!("program.dt", page, program, jobs, last, files);
    } catch (AbapException e)
      back(req, res, base ~ "/programs", "danger", localizedMessage(e));
  }

  /// Save the editable attributes of a program (Develop).
  protected AbapProgram saveProgram(HTTPServerRequest req, WebPage page, string id) @trusted {
    auto input = programInputOf(req);
    UpdateCommand!ProgramInput c;
    c.tenantId = tenantOf(page);
    c.caller = callerOf(page);
    c.id = id;
    c.changes.values = input;
    c.changes.set("title").set("programType").set("packageName").set("sourceCode");
    return ports.programs.update(c);
  }

  void programSave(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.programs", "programs");
    auto id = req.params.get("id", "");
    act(req, res, page, developScope, base ~ "/programs/" ~ urlEncode(id), () @trusted {
      saveProgram(req, page, id);
      return "";
    });
  }

  void programDelete(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.programs", "programs");
    auto id = req.params.get("id", "");
    act(req, res, page, developScope, base ~ "/programs", () {
      ports.programs.remove(tenantOf(page), AbapProgramId(id), callerOf(page));
      return page.t("common.deleted");
    });
  }

  void programCheck(HTTPServerRequest req, HTTPServerResponse res) {
    runProgram(req, res, true);
  }

  void programCompile(HTTPServerRequest req, HTTPServerResponse res) {
    runProgram(req, res, false);
  }

  /// Check or compile a program (Compile). From the editor (a source was
  /// posted) a developer's changes are saved first, so the run sees them.
  protected void runProgram(HTTPServerRequest req, HTTPServerResponse res, bool checkOnly) @trusted {
    auto page = pageOf(req, res, "nav.programs", "programs");
    auto id = req.params.get("id", "");
    auto target = req.form.get("sourceCode", null) !is null ? base ~ "/programs/" ~ urlEncode(id)
      : base ~ "/programs";
    act(req, res, page, compileScope, target, () @trusted {
      if (req.form.get("sourceCode", null) !is null && page.can(developScope))
        saveProgram(req, page, id);
      CompileRequest r;
      r.tenantId = tenantOf(page);
      r.caller = callerOf(page);
      r.programId = id;
      r.checkOnly = checkOnly;
      auto j = ports.compiler.compile(r);
      return page.t("programs.checked", j.programName, page.statusText(cast(string) j.status), j.errors.to!string,
        j.warnings.to!string);
    });
  }

  void programSource(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    import std.uni : toLower;

    auto page = pageOf(req, res, "nav.programs", "programs");
    if (page is null || !allowed(res, page, readScope))
      return;
    try {
      auto p = ports.programs.get(tenantOf(page), AbapProgramId(req.params.get("id", "")), callerOf(page));
      StoredFile f;
      f.name = p.name.replace("/", "_").toLower ~ ".abap";
      f.mimeType = "text/plain; charset=UTF-8";
      writeFileDownload(res, f, cast(immutable(ubyte)[]) p.sourceCode.idup);
    } catch (AbapException e)
      back(req, res, base ~ "/programs", "danger", localizedMessage(e));
  }

  // ── ad-hoc compiler ───────────────────────────────────────────────────────

  void compilePage(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.compile", "compile", "help.compile");
    if (page is null || !allowed(res, page, compileScope))
      return;
    auto sample = sampleSource;
    res.render!("compile.dt", page, sample);
  }

  /// htmx: check or compile the posted source; answers the result card.
  void compileRun(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.compile", "compile");
    if (page is null || !csrfOk(req, res, page))
      return;
    try {
      if (!page.can(compileScope))
        throw AbapException.forbidden("error.missingScope", compileScope);
      CompileRequest r;
      r.tenantId = tenantOf(page);
      r.caller = callerOf(page);
      r.sourceCode = req.form.get("sourceCode", "");
      r.programType = req.form.get("programType", "report");
      r.checkOnly = req.form.get("checkOnly", "true") != "false";
      auto job = ports.compiler.compile(r);
      res.render!("compile_result.dt", page, job);
    } catch (AbapException e) {
      import vibe.textfilter.html : htmlEscape;

      res.writeBody(`<div class="card-body"><div class="alert alert-danger m-0" role="alert">` ~ htmlEscape(
          localizedMessage(e)) ~ `</div></div>`, 200, "text/html; charset=UTF-8");
    }
  }

  // ── compilation jobs ──────────────────────────────────────────────────────

  void jobs(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.jobs", "jobs", "help.jobs");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto status = req.query.get("status", "");
    auto items = ports.jobs.list(tenantOf(page), callerOf(page));
    if (status.length)
      items = items.filter!(j => cast(string) j.status == status).array;
    if (items.length > 200)
      items = items[0 .. 200];
    // htmx requests (status filter) get only the table
    if (req.headers.get("HX-Request", "") == "true")
      res.render!("jobs_table.dt", page, items);
    else
      res.render!("jobs.dt", page, items, status);
  }

  void job(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.jobs", "jobs", "help.jobs");
    if (page is null || !allowed(res, page, readScope))
      return;
    try {
      auto job = ports.jobs.get(tenantOf(page), CompilationJobId(req.params.get("id", "")), callerOf(page));
      res.render!("job.dt", page, job);
    } catch (AbapException e)
      back(req, res, base ~ "/jobs", "danger", localizedMessage(e));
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
      throw AbapException.invalid("error.fileEmpty");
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
    auto folder = req.query.get("folder", "");
    auto program = req.query.get("program", "");
    auto items = ports.files.list(tenantOf(page), callerOf(page), "folder" in req.query ? folder : null);
    if (program.length)
      items = items.filter!(f => f.programId == program).array;
    auto folders = ports.files.folders(tenantOf(page), callerOf(page));
    auto usage = ports.files.usage(tenantOf(page), callerOf(page));
    auto programs = ports.programs.list(tenantOf(page), callerOf(page));
    programs.sort!((a, b) => a.name < b.name);
    string[string] programNames;
    foreach (p; programs)
      programNames[p.id.value] = p.name;
    // htmx requests (folder filter) get only the table
    if (req.headers.get("HX-Request", "") == "true")
      res.render!("files_table.dt", page, items, programNames);
    else
      res.render!("files.dt", page, items, folders, folder, usage, programs, program, programNames);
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
      back(req, res, target, "danger", localizedMessage(AbapException.forbidden("error.missingScope", developScope)));
      return;
    }
    try {
      auto upload = uploadedFile(req);
      UploadFileCommand c;
      c.tenantId = tenantOf(page);
      c.caller = callerOf(page);
      c.fileName = upload.name;
      c.folder = folder;
      c.programId = req.form.get("programId", "");
      c.description = req.form.get("description", "");
      c.content = upload.content;
      c.channel = "ui";
      auto f = ports.files.upload(c);
      back(req, res, target, "success", page.t("files.stored", f.path));
    } catch (AbapException e)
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
    } catch (AbapException e)
      back(req, res, base ~ "/files", "danger", localizedMessage(e));
  }

  void fileDelete(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.files", "files");
    act(req, res, page, page !is null && page.can(adminScope) ? adminScope : developScope, base ~ "/files", () {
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
    } catch (AbapException e)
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
        throw AbapException.ruleViolation("auth.loginDisabled");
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
    } catch (AbapException e)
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
        throw AbapException.forbidden("error.missingScope", adminScope);
      role = ports.roles.get(tenantOf(page), RoleId(id), callerOf(page));
      UpdateCommand!RoleInput c;
      c.tenantId = tenantOf(page);
      c.caller = callerOf(page);
      c.id = id;
      c.changes.values.scopes = role.grants(scope_) ? revokeScope(role.scopes, scope_) : grantScope(role.scopes, scope_);
      c.changes.set("scopes");
      role = ports.roles.update(c);
    } catch (AbapException e) {
      error = localizedMessage(e);
      try
        role = ports.roles.get(tenantOf(page), RoleId(id), callerOf(page));
      catch (Exception) {
      }
    }
    if (error.length) {
      Json trigger = Json.emptyObject;
      trigger["abap-error"] = error;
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
