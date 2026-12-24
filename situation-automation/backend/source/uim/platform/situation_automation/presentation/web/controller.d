/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The tabler.io web interface (server-side rendered Diet templates from
/// views/, interactive with htmx) under webPath (default /ui):
///
///   GET  /ui                         dashboard (KPIs, file storage, recent activity)
///   GET  /ui/login · POST /ui/login · POST /ui/logout       built-in login (jwt mode)
///   GET  /ui/lang/{en|de}?back=…     switch the language (cookie; profile in jwt mode)
///   GET  /ui/situations | templates | actions | rules       automation (Read)
///   GET  /ui/situations/{id} (panel) · POST /ui/situations                raise (Process)
///   POST /ui/situations/{id}/assign | status | rules (Process) | delete (Manage)
///   GET  /ui/templates|actions|rules/{id} (panel) · POST … · POST …/{id} · POST …/{id}/delete   (Manage)
///   POST /ui/templates/{id}/activate | deactivate                         (Manage)
///   GET  /ui/new/{situation|template|action|rule}                         empty forms (panel)
///   GET  /ui/files[?folder=…] · POST /ui/files              file storage (Read / Process)
///   GET  /ui/files/{id} · POST /ui/files/{id} · POST /ui/files/{id}/delete
///   GET  /ui/files/{id}/download[?inline=true]
///   GET  /ui/roles · POST /ui/roles · GET|POST /ui/roles/{id}             roles and rights (Admin)
///   POST /ui/roles/{id}/rights/{scope} (htmx) · POST /ui/roles/{id}/delete
///   GET  /ui/users · POST /ui/users · GET|POST /ui/users/{id}             users (Admin)
///   POST /ui/users/{id}/unlock | /delete
///   GET  /ui/audit                   audit log (Admin)
///   GET  /ui/profile · POST /ui/profile · POST /ui/profile/password
///
/// Sessions: the access token of the built-in login lives in an HttpOnly,
/// SameSite=Strict cookie; behind the approuter (xsuaa) the Authorization
/// header is used. Every POST carries a CSRF token (double submit: cookie +
/// form field or X-CSRF-Token header of htmx). Details open in the right
/// sidebar (htmx GET into #aside-detail).
module uim.platform.situation_automation.presentation.web.controller;

import std.range : take;
import vibe.http.common : Cookie;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, render;
import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

/// Options of the web interface (from the configuration).
struct WebOptions {
  string base = "/ui";
  bool secureCookies;
  long sessionSeconds = 3600;
  long maxFileBytes;
  bool fioriAvailable;
}

private enum string sessionCookie = "sa_session";
private enum string csrfCookie = "sa_csrf";
private enum string langCookie = "sa_lang";
private enum string flashCookie = "sa_flash";

private enum string contentSecurityPolicy = "default-src 'self'; script-src 'self' https://cdn.jsdelivr.net; "
  ~ "style-src 'self' 'unsafe-inline' https://cdn.jsdelivr.net; font-src 'self' data: https://cdn.jsdelivr.net; "
  ~ "img-src 'self' data:; connect-src 'self'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'";

private enum string appCss = import("assets/app.css");
private enum string appJs = import("assets/app.js");

/// HTML escaping for the few fragments built in code (toasts).
string escapeHtml(string s) pure {
  auto a = appender!string;
  foreach (c; s) {
    switch (c) {
    case '&': a ~= "&amp;"; break;
    case '<': a ~= "&lt;"; break;
    case '>': a ~= "&gt;"; break;
    case '"': a ~= "&quot;"; break;
    case '\'': a ~= "&#39;"; break;
    default: a ~= c;
    }
  }
  return a.data;
}

/// A local path below the web root (no open redirects), else the root.
string safeBack(string back, string base) pure {
  auto b = back.strip;
  if (b.length == 0 || !b.startsWith(base) || b.canFind("//") || b.canFind("\\") || b.canFind("\r") || b.canFind("\n"))
    return base;
  if (b.length > base.length && b[base.length] != '/' && b[base.length] != '?')
    return base;
  return b;
}

/// The list page with the query of the referring page if that was the same
/// list ("https://host/ui/situations?status=open" → "/ui/situations?status=open").
string listPage(string referer, string list) pure {
  auto scheme = referer.indexOf("://");
  if (scheme < 0)
    return list;
  auto slash = referer.indexOf('/', scheme + 3);
  if (slash < 0)
    return list;
  auto path = referer[slash .. $];
  return path.startsWith(list ~ "?") ? safeBack(path, list) : list;
}

class WebController {
  protected SituationAutomationPorts ports;
  protected SecuritySetup security;
  protected WebOptions options;

  this(SituationAutomationPorts ports, SecuritySetup security, WebOptions options) {
    this.ports = ports;
    this.security = security;
    this.options = options;
    this.options.base = "/" ~ options.base.strip("/");
  }

  void registerRoutes(URLRouter router) {
    auto b = options.base;
    router.get(b, &dashboard);
    router.get(b ~ "/", &dashboard);
    router.get(b ~ "/assets/app.css", &css);
    router.get(b ~ "/assets/app.js", &js);
    router.get(b ~ "/login", &loginPage);
    router.post(b ~ "/login", &login);
    router.post(b ~ "/logout", &logout);
    router.get(b ~ "/lang/:code", &language);
    router.get(b ~ "/situations", &situations);
    router.get(b ~ "/templates", &templates);
    router.get(b ~ "/actions", &actions);
    router.get(b ~ "/rules", &rules);
    router.post(b ~ "/situations", &createSituation);
    router.get(b ~ "/situations/:id", &situationDetail);
    router.post(b ~ "/situations/:id/assign", &assignSituation);
    router.post(b ~ "/situations/:id/status", &changeSituationStatus);
    router.post(b ~ "/situations/:id/rules", &applySituationRules);
    router.post(b ~ "/situations/:id/delete", &deleteSituation);
    router.post(b ~ "/templates", &createTemplate);
    router.get(b ~ "/templates/:id", &templateDetail);
    router.post(b ~ "/templates/:id", &updateTemplate);
    router.post(b ~ "/templates/:id/activate", &activateTemplate);
    router.post(b ~ "/templates/:id/deactivate", &deactivateTemplate);
    router.post(b ~ "/templates/:id/delete", &deleteTemplate);
    router.post(b ~ "/actions", &createAction);
    router.get(b ~ "/actions/:id", &actionDetail);
    router.post(b ~ "/actions/:id", &updateAction);
    router.post(b ~ "/actions/:id/delete", &deleteAction);
    router.post(b ~ "/rules", &createRule);
    router.get(b ~ "/rules/:id", &ruleDetail);
    router.post(b ~ "/rules/:id", &updateRule);
    router.post(b ~ "/rules/:id/delete", &deleteRule);
    router.get(b ~ "/new/situation", &newSituation);
    router.get(b ~ "/new/template", &newTemplate);
    router.get(b ~ "/new/action", &newAction);
    router.get(b ~ "/new/rule", &newRule);
    router.get(b ~ "/files", &files);
    router.post(b ~ "/files", &uploadFile);
    router.get(b ~ "/files/:id", &fileDetail);
    router.post(b ~ "/files/:id", &updateFile);
    router.get(b ~ "/files/:id/download", &downloadFile);
    router.post(b ~ "/files/:id/delete", &deleteFile);
    router.get(b ~ "/roles", &roles);
    router.post(b ~ "/roles", &createRole);
    router.get(b ~ "/roles/:id", &roleDetail);
    router.post(b ~ "/roles/:id", &updateRole);
    router.post(b ~ "/roles/:id/rights/:scope", &toggleRight);
    router.post(b ~ "/roles/:id/delete", &deleteRole);
    router.get(b ~ "/users", &users);
    router.post(b ~ "/users", &createUser);
    router.get(b ~ "/users/:id", &userDetail);
    router.post(b ~ "/users/:id", &updateUser);
    router.post(b ~ "/users/:id/unlock", &unlockUser);
    router.post(b ~ "/users/:id/delete", &deleteUser);
    router.get(b ~ "/audit", &audit);
    router.get(b ~ "/profile", &profile);
    router.post(b ~ "/profile", &updateProfile);
    router.post(b ~ "/profile/password", &changePassword);
  }

  // ── assets ─────────────────────────────────────────────────────────────

  void css(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    res.headers["Cache-Control"] = "public, max-age=3600";
    res.writeBody(appCss, "text/css; charset=UTF-8");
  }

  void js(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    res.headers["Cache-Control"] = "public, max-age=3600";
    res.writeBody(appJs, "application/javascript; charset=UTF-8");
  }

  // ── session ────────────────────────────────────────────────────────────

  void loginPage(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = newPage(req, res, "login", "login.title");
    if (!security.loginEnabled || page.authenticated) {
      res.redirect(options.base);
      return;
    }
    string error;
    string username;
    res.render!("login.dt", page, error, username);
  }

  void login(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = newPage(req, res, "login", "login.title");
    if (!security.loginEnabled) {
      res.redirect(options.base);
      return;
    }
    string error;
    auto username = req.form.get("username", "").strip;
    if (!csrfValid(req, page)) {
      error = page.t("error.csrf");
      res.render!("login.dt", page, error, username);
      return;
    }
    try {
      LoginRequest r;
      auto tenant = req.form.get("tenant", "").strip;
      r.tenantId = TenantId(tenant.length ? tenant : security.defaultTenant);
      r.username = username;
      r.password = req.form.get("password", "");
      if (r.username.length == 0 || r.password.length == 0)
        throw SituationAutomationException.invalid("auth.missingCredentials");
      auto result = ports.authentication.login(r);
      setCookie(res, sessionCookie, result.token.accessToken, result.token.expiresIn);
      setCookie(res, langCookie, result.user.language, 365 * 86_400, false);
      res.redirect(options.base);
    } catch (SituationAutomationException e) {
      error = localizedMessage(e);
      res.statusCode = 401;
      res.render!("login.dt", page, error, username);
    }
  }

  void logout(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = newPage(req, res, "login", "login.title");
    if (csrfValid(req, page))
      clearCookie(res, sessionCookie);
    res.redirect(security.loginEnabled ? options.base ~ "/login" : options.base);
  }

  void language(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto code = normalizeLanguage(req.params["code"], "");
    auto back = safeBack(req.query.get("back", ""), options.base);
    if (code.length) {
      setCookie(res, langCookie, code, 365 * 86_400, false);
      auto ctx = resolveContext(req);
      if (security.loginEnabled && ctx.authenticated) {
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
    res.redirect(back);
  }

  // ── pages ──────────────────────────────────────────────────────────────

  void dashboard(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = begin(req, res, "dashboard", "dashboard.title", readScope);
    if (page is null)
      return;
    auto t = TenantId(page.tenant);
    auto stats = ports.statistics.compute(t);
    auto usage = ports.files.usage(t, page.caller);
    LogEntry[] recent;
    if (page.can(adminScope))
      recent = ports.auditLog.list(t).take(8).array;
    res.render!("dashboard.dt", page, stats, usage, recent);
  }

  /// Situations, newest first; ?status=open shows the ones not closed.
  void situations(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = begin(req, res, "situations", "nav.situations", readScope);
    if (page is null)
      return;
    auto t = TenantId(page.tenant);
    auto filter = req.query.get("status", "");
    auto items = ports.situations.list(t, page.caller).filter!(s => filter.length == 0
        || (filter == "open" ? !s.isClosed : cast(string) s.status == filter)).array;
    items.reverse();
    auto names = templateNames(t, page.caller);
    auto now = nowStdTime();
    res.render!("situations.dt", page, items, names, filter, now);
  }

  void templates(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = begin(req, res, "templates", "nav.templates", readScope);
    if (page is null)
      return;
    auto t = TenantId(page.tenant);
    auto items = ports.templates.list(t, page.caller);
    long[string] open;
    foreach (s; ports.situations.list(t, page.caller))
      if (!s.isClosed)
        open[s.situationTemplateId.value]++;
    res.render!("templates.dt", page, items, open);
  }

  void actions(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = begin(req, res, "actions", "nav.actions", readScope);
    if (page is null)
      return;
    auto items = ports.actions.list(TenantId(page.tenant), page.caller);
    res.render!("actions.dt", page, items);
  }

  void rules(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = begin(req, res, "rules", "nav.rules", readScope);
    if (page is null)
      return;
    auto t = TenantId(page.tenant);
    auto items = ports.rules.list(t, page.caller);
    items.sort!((a, b) => a.situationTemplateId.value != b.situationTemplateId.value
        ? a.situationTemplateId.value < b.situationTemplateId.value : a.priority < b.priority);
    auto names = templateNames(t, page.caller);
    string[string] actionNames;
    foreach (a; ports.actions.list(t, page.caller))
      actionNames[a.id.value] = a.name;
    res.render!("rules.dt", page, items, names, actionNames);
  }

  // ── processing situations ──────────────────────────────────────────────

  void newSituation(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    fragment(req, res, "situations", processScope, (WebPage page) {
      auto templates = ports.templates.list(TenantId(page.tenant), page.caller).filter!(e => e.isActive).array;
      res.render!("_situation_new.dt", page, templates);
    });
  }

  void createSituation(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    change(req, res, "situations", (WebPage page) {
      SituationInput i;
      i.situationTemplateId = req.form.get("situationTemplateId", "");
      i.name = req.form.get("name", "");
      i.description = req.form.get("description", "");
      i.entityId = req.form.get("entityId", "");
      i.contextData = req.form.get("contextData", "");
      i.severity = req.form.get("severity", "");
      i.assignedTo = req.form.get("assignedTo", "");
      auto s = ports.situations.create(createCommand(TenantId(page.tenant), page.caller, "", i));
      return page.tf("situations.created", s.name, page.statusText(cast(string) s.status));
    });
  }

  void situationDetail(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    fragment(req, res, "situations", readScope, (WebPage page) {
      auto t = TenantId(page.tenant);
      auto item = ports.situations.get(t, SituationId(req.params["id"]), page.caller);
      auto templateName = templateNames(t, page.caller).get(item.situationTemplateId.value, item.situationTemplateId.value);
      auto actions = ports.actions.list(t, page.caller);
      string ruleName;
      foreach (r; ports.rules.list(t, page.caller))
        if (r.id == item.ruleId)
          ruleName = r.name;
      auto now = nowStdTime();
      res.render!("_situation_detail.dt", page, item, templateName, actions, ruleName, now);
    });
  }

  void assignSituation(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    change(req, res, "situations", (WebPage page) {
      auto s = ports.situations.assign(TenantId(page.tenant), SituationId(req.params["id"]),
        req.form.get("assignedTo", ""), page.caller);
      return s.assignedTo.length ? page.tf("situations.assigned", s.name, s.assignedTo)
        : page.tf("situations.unassigned", s.name);
    });
  }

  /// Every transition of the state machine; "resolved" may run an action.
  void changeSituationStatus(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    change(req, res, "situations", (WebPage page) {
      auto t = TenantId(page.tenant);
      auto id = req.params["id"];
      auto to = req.form.get("status", "");
      auto message = req.form.get("message", "");
      auto s = to == SituationStatus.resolved
        ? ports.situations.resolve(ResolveSituationRequest(t, page.caller, id, req.form.get("actionId", ""), message))
        : ports.situations.changeStatus(t, SituationId(id), to, message, page.caller);
      return page.tf("situations.changed", s.name, page.statusText(cast(string) s.status));
    });
  }

  void applySituationRules(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    change(req, res, "situations", (WebPage page) {
      auto s = ports.situations.applyRules(TenantId(page.tenant), SituationId(req.params["id"]), page.caller);
      return page.tf("situations.changed", s.name, page.statusText(cast(string) s.status));
    });
  }

  void deleteSituation(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    change(req, res, "situations", (WebPage page) => removeFrom(ports.situations, SituationId(req.params["id"]), page));
  }

  // ── maintaining templates, actions and rules ───────────────────────────

  void newTemplate(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    fragment(req, res, "templates", manageScope, (WebPage page) {
      SituationTemplate item;
      res.render!("_template_detail.dt", page, item);
    });
  }

  void templateDetail(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    fragment(req, res, "templates", manageScope, (WebPage page) {
      auto item = ports.templates.get(TenantId(page.tenant), SituationTemplateId(req.params["id"]), page.caller);
      res.render!("_template_detail.dt", page, item);
    });
  }

  void createTemplate(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    change(req, res, "templates", (WebPage page) => page.tf("saved",
        ports.templates.create(createCommand(TenantId(page.tenant), page.caller, "", templateForm(req))).name));
  }

  void updateTemplate(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    change(req, res, "templates", (WebPage page) => page.tf("saved",
        ports.templates.update(updateCommand(TenantId(page.tenant), page.caller, req.params["id"], templateForm(req),
          "name", "description", "category", "severity", "entityType", "sourceSystem", "resolutionHours", "labels")).name));
  }

  void activateTemplate(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    change(req, res, "templates", (WebPage page) => page.tf("templates.activated",
        ports.templates.activate(TenantId(page.tenant), SituationTemplateId(req.params["id"]), page.caller).name));
  }

  void deactivateTemplate(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    change(req, res, "templates", (WebPage page) => page.tf("templates.deactivated",
        ports.templates.deactivate(TenantId(page.tenant), SituationTemplateId(req.params["id"]), page.caller).name));
  }

  void deleteTemplate(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    change(req, res, "templates", (WebPage page) => removeFrom(ports.templates, SituationTemplateId(req.params["id"]), page));
  }

  void newAction(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    fragment(req, res, "actions", manageScope, (WebPage page) {
      SituationAction item;
      res.render!("_action_detail.dt", page, item);
    });
  }

  void actionDetail(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    fragment(req, res, "actions", manageScope, (WebPage page) {
      auto item = ports.actions.get(TenantId(page.tenant), SituationActionId(req.params["id"]), page.caller);
      res.render!("_action_detail.dt", page, item);
    });
  }

  void createAction(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    change(req, res, "actions", (WebPage page) => page.tf("saved",
        ports.actions.create(createCommand(TenantId(page.tenant), page.caller, "", actionForm(req))).name));
  }

  void updateAction(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    change(req, res, "actions", (WebPage page) => page.tf("saved",
        ports.actions.update(updateCommand(TenantId(page.tenant), page.caller, req.params["id"], actionForm(req),
          "name", "description", "actionType", "target", "parameters", "requiresConfirmation", "status")).name));
  }

  void deleteAction(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    change(req, res, "actions", (WebPage page) => removeFrom(ports.actions, SituationActionId(req.params["id"]), page));
  }

  void newRule(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    fragment(req, res, "rules", manageScope, (WebPage page) {
      AutomationRule item;
      renderRule(res, page, item);
    });
  }

  void ruleDetail(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    fragment(req, res, "rules", manageScope, (WebPage page) {
      renderRule(res, page, ports.rules.get(TenantId(page.tenant), AutomationRuleId(req.params["id"]), page.caller));
    });
  }

  void createRule(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    change(req, res, "rules", (WebPage page) => page.tf("saved",
        ports.rules.create(createCommand(TenantId(page.tenant), page.caller, "", ruleForm(req))).name));
  }

  /// The template of a rule is fixed after its creation.
  void updateRule(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    change(req, res, "rules", (WebPage page) => page.tf("saved",
        ports.rules.update(updateCommand(TenantId(page.tenant), page.caller, req.params["id"], ruleForm(req),
          "actionId", "name", "description", "conditionField", "conditionOperator", "conditionValue", "priority",
          "autoResolve", "status")).name));
  }

  void deleteRule(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    change(req, res, "rules", (WebPage page) => removeFrom(ports.rules, AutomationRuleId(req.params["id"]), page));
  }

  protected void renderRule(HTTPServerResponse res, WebPage page, AutomationRule item) @trusted {
    auto t = TenantId(page.tenant);
    auto templates = ports.templates.list(t, page.caller);
    auto actions = ports.actions.list(t, page.caller);
    res.render!("_rule_detail.dt", page, item, templates, actions);
  }

  // ── files ──────────────────────────────────────────────────────────────

  void files(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = begin(req, res, "files", "files.title", readScope);
    if (page is null)
      return;
    auto t = TenantId(page.tenant);
    auto folder = normalizeFolder(req.query.get("folder", ""));
    auto items = ports.files.list(t, page.caller, folder);
    auto usage = ports.files.usage(t, page.caller);
    res.render!("files.dt", page, items, usage, folder);
  }

  void uploadFile(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "files", options.base ~ "/files", (WebPage page) {
      auto u = readUpload(req, cast(size_t) options.maxFileBytes);
      if (!u.present || u.content.length == 0)
        throw SituationAutomationException.invalid("error.fileEmpty");
      UploadFileRequest r;
      r.tenantId = TenantId(page.tenant);
      r.caller = page.caller;
      r.name = u.name;
      r.contentType = u.contentType;
      r.content = u.content;
      r.folder = req.form.get("folder", "");
      r.description = req.form.get("description", "");
      r.labels = req.form.get("labels", "").split(",");
      auto f = ports.files.upload(r);
      return page.tf("files.uploaded", f.name);
    }, (WebPage page) => options.base ~ "/files" ~ (req.form.get("folder", "").strip.length
        ? "?folder=" ~ encodeQuery(normalizeFolder(req.form.get("folder", ""))) : ""));
  }

  void fileDetail(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    fragment(req, res, "files", readScope, (WebPage page) {
      auto file = ports.files.get(TenantId(page.tenant), StoredFileId(req.params["id"]), page.caller);
      auto mayWrite = page.can(manageScope) || (page.can(processScope) && file.isOwnedBy(page.caller.user));
      res.render!("_file_detail.dt", page, file, mayWrite);
    });
  }

  void updateFile(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "files", options.base ~ "/files", (WebPage page) {
      UpdateFileRequest r;
      r.tenantId = TenantId(page.tenant);
      r.caller = page.caller;
      r.id = req.params["id"];
      r.name = req.form.get("name", "");
      r.folder = req.form.get("folder", "");
      r.description = req.form.get("description", "");
      r.labels = req.form.get("labels", "").split(",");
      return page.tf("files.saved", ports.files.update(r).name);
    });
  }

  void downloadFile(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = begin(req, res, "files", "files.title", readScope);
    if (page is null)
      return;
    try {
      auto d = ports.files.download(TenantId(page.tenant), StoredFileId(req.params["id"]), page.caller);
      FilesApiController.writeDownload(res, d, req.query.get("inline", "") == "true");
    } catch (SituationAutomationException e) {
      errorPage(res, page, statusOf(e.kind), localizedMessage(e));
    }
  }

  void deleteFile(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "files", options.base ~ "/files", (WebPage page) {
      auto t = TenantId(page.tenant);
      auto id = StoredFileId(req.params["id"]);
      auto name = ports.files.get(t, id, page.caller).name;
      ports.files.remove(t, id, page.caller);
      return page.tf("files.deleted", name);
    });
  }

  // ── roles and rights ───────────────────────────────────────────────────

  void roles(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = begin(req, res, "roles", "roles.title", adminScope);
    if (page is null)
      return;
    auto t = TenantId(page.tenant);
    auto items = ports.roles.list(t, page.caller);
    auto usersPerRole = roleUsage(t);
    auto allScopes = knownScopes;
    res.render!("roles.dt", page, items, usersPerRole, allScopes);
  }

  void createRole(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "roles", options.base ~ "/roles", (WebPage page) {
      page.caller.require(adminScope);
      auto input = RoleInput(req.form.get("name", ""), req.form.get("description", ""), formAll(req, "scopes"));
      auto role = ports.roles.create(createCommand(TenantId(page.tenant), page.caller, req.form.get("id", "").strip, input));
      return page.tf("roles.created", role.name);
    });
  }

  void roleDetail(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    fragment(req, res, "roles", adminScope, (WebPage page) {
      auto role = ports.roles.get(TenantId(page.tenant), RoleId(req.params["id"]), page.caller);
      auto scopes = knownScopes;
      res.render!("_role_detail.dt", page, role, scopes);
    });
  }

  void updateRole(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "roles", options.base ~ "/roles", (WebPage page) {
      page.caller.require(adminScope);
      auto id = req.params["id"];
      auto input = RoleInput(req.form.get("name", ""), req.form.get("description", ""), formAll(req, "scopes"));
      auto role = ports.roles.update(updateCommand(TenantId(page.tenant), page.caller, id, input, "name", "description", "scopes"));
      return page.tf("roles.saved", role.name);
    });
  }

  /// htmx: grant (checkbox ticked: "grant" is sent) or revoke one right; answers the row.
  void toggleRight(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    fragment(req, res, "roles", adminScope, (WebPage page) {
      if (!csrfValid(req, page))
        throw SituationAutomationException.forbidden("error.missingScope", "CSRF");
      auto t = TenantId(page.tenant);
      auto current = ports.roles.get(t, RoleId(req.params["id"]), page.caller);
      auto scope_ = req.params["scope"];
      auto granted = req.form.get("grant", "").length > 0;
      auto scopes = granted ? grantScope(current.scopes, scope_) : revokeScope(current.scopes, scope_);
      auto role = ports.roles.update(updateCommand(t, page.caller, current.id.value,
        RoleInput(current.name, current.description, scopes), "scopes"));
      auto usersPerRole = roleUsage(t);
      auto allScopes = knownScopes;
      res.render!("_role_row.dt", page, role, usersPerRole, allScopes);
    });
  }

  void deleteRole(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "roles", options.base ~ "/roles", (WebPage page) {
      auto t = TenantId(page.tenant);
      auto role = ports.roles.get(t, RoleId(req.params["id"]), page.caller);
      ports.roles.remove(t, role.id, page.caller);
      return page.tf("roles.deleted", role.name);
    });
  }

  // ── users ──────────────────────────────────────────────────────────────

  void users(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = begin(req, res, "users", "users.title", adminScope);
    if (page is null)
      return;
    auto t = TenantId(page.tenant);
    auto items = ports.users.listUsers(t);
    auto allRoles = ports.roles.list(t, page.caller);
    string[][string] rights;
    foreach (u; items)
      rights[u.id.value] = ports.users.scopesOf(t, u);
    auto now = Clock.currTime.stdTime;
    res.render!("users.dt", page, items, allRoles, rights, now);
  }

  void createUser(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "users", options.base ~ "/users", (WebPage page) {
      page.caller.require(adminScope);
      CreateUserRequest r;
      r.tenantId = TenantId(page.tenant);
      r.actor = page.caller.user;
      r.id = req.form.get("id", "");
      r.displayName = req.form.get("displayName", "");
      r.email = req.form.get("email", "");
      r.language = req.form.get("language", page.lang);
      r.password = req.form.get("password", "");
      r.roles = formAll(req, "roles");
      auto u = ports.users.createUser(r);
      return page.tf("users.created", u.id.value);
    });
  }

  void userDetail(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    fragment(req, res, "users", adminScope, (WebPage page) {
      auto t = TenantId(page.tenant);
      auto account = ports.users.getUser(t, UserAccountId(req.params["id"]));
      auto allRoles = ports.roles.list(t, page.caller);
      auto rights = ports.users.scopesOf(t, account);
      res.render!("_user_detail.dt", page, account, allRoles, rights);
    });
  }

  void updateUser(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "users", options.base ~ "/users", (WebPage page) {
      page.caller.require(adminScope);
      UpdateUserRequest r;
      r.tenantId = TenantId(page.tenant);
      r.actor = page.caller.user;
      r.id = req.params["id"];
      r.displayName = req.form.get("displayName", "");
      r.email = req.form.get("email", "");
      r.language = req.form.get("language", "en");
      auto password = req.form.get("password", "");
      if (password.length)
        r.password = password;
      r.roles = formAll(req, "roles");
      r.locked = req.form.get("locked", "").length > 0;
      return page.tf("users.saved", ports.users.updateUser(r).id.value);
    });
  }

  void unlockUser(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "users", options.base ~ "/users", (WebPage page) {
      page.caller.require(adminScope);
      auto u = ports.users.unlockUser(TenantId(page.tenant), UserAccountId(req.params["id"]), page.caller.user);
      return page.tf("users.unlocked", u.id.value);
    });
  }

  void deleteUser(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "users", options.base ~ "/users", (WebPage page) {
      page.caller.require(adminScope);
      auto id = req.params["id"];
      ports.users.deleteUser(TenantId(page.tenant), UserAccountId(id), page.caller.user);
      return page.tf("users.deleted", id);
    });
  }

  // ── audit log and profile ──────────────────────────────────────────────

  void audit(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = begin(req, res, "audit", "audit.title", adminScope);
    if (page is null)
      return;
    auto entries = ports.auditLog.list(TenantId(page.tenant)).take(200).array;
    res.render!("audit.dt", page, entries);
  }

  void profile(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = begin(req, res, "profile", "profile.title", "");
    if (page is null)
      return;
    UserAccount account;
    if (security.loginEnabled && page.authenticated)
      try
        account = ports.users.getUser(TenantId(page.tenant), UserAccountId(page.user));
      catch (SituationAutomationException) {
      }
    res.render!("profile.dt", page, account);
  }

  void updateProfile(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "profile", options.base ~ "/profile", (WebPage page) {
      UpdateProfileRequest r;
      r.tenantId = TenantId(page.tenant);
      r.actor = page.caller.user;
      r.displayName = req.form.get("displayName", "");
      r.email = req.form.get("email", "");
      r.language = req.form.get("language", page.lang);
      auto u = ports.authentication.updateProfile(r);
      setCookie(res, langCookie, u.language, 365 * 86_400, false);
      return uiText(u.language, "profile.saved");
    });
  }

  void changePassword(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "profile", options.base ~ "/profile", (WebPage page) {
      ChangePasswordRequest r;
      r.tenantId = TenantId(page.tenant);
      r.actor = page.caller.user;
      r.currentPassword = req.form.get("currentPassword", "");
      r.newPassword = req.form.get("newPassword", "");
      ports.authentication.changePassword(r);
      return page.t("profile.passwordChanged");
    });
  }

  // ── plumbing ───────────────────────────────────────────────────────────

  /// The caller: the Authorization header (approuter) or the session cookie.
  protected RequestContext resolveContext(HTTPServerRequest req) @trusted {
    auto authorization = req.headers.get("Authorization", "");
    if (authorization.length == 0) {
      auto token = req.cookies.get(sessionCookie, "");
      if (token.length)
        authorization = "Bearer " ~ token;
    }
    auto ctx = resolveRequestContext(authorization, req.headers.get("X-Tenant-Id", ""),
      req.headers.get("X-User-Id", ""), security.defaultTenant, security.verifier);
    ctx.channel = "web";
    return ctx;
  }

  /// The page model of a request: caller, language, CSRF token, flash.
  protected WebPage newPage(HTTPServerRequest req, HTTPServerResponse res, string active, string titleKey) @trusted {
    auto page = new WebPage;
    page.base = options.base;
    page.path = req.requestURI;
    page.active = active;
    page.titleKey = titleKey;
    page.mode = security.mode;
    page.loginEnabled = security.loginEnabled;
    page.fioriAvailable = options.fioriAvailable;
    page.leftCollapsed = req.cookies.get("sa_left", "") == "1";
    page.rightCollapsed = req.cookies.get("sa_right", "") == "1";

    auto ctx = resolveContext(req);
    page.authenticated = ctx.authenticated;
    page.tenant = ctx.tenantId;
    page.user = ctx.actor;
    page.displayName = ctx.userName.length ? ctx.userName : ctx.actor;
    page.caller = security.callerOf(ctx);
    page.scopes = security.requireAuthentication ? normalizeScopesLenient(ctx.scopes) : knownScopes.dup;

    // language: cookie (switch, login), else the profile, else Accept-Language
    auto lang = normalizeLanguage(req.cookies.get(langCookie, ""), "");
    if (security.loginEnabled && ctx.authenticated) {
      try {
        auto u = ports.users.getUser(TenantId(ctx.tenantId), UserAccountId(ctx.actor));
        page.displayName = u.displayName.length ? u.displayName : u.id.value;
        page.roles = u.roles.dup;
        if (lang.length == 0)
          lang = u.language;
      } catch (Exception) {
      }
    }
    if (lang.length)
      setCurrentLanguage(lang);
    page.lang = currentLanguage;

    // CSRF token (double submit cookie)
    page.csrf = req.cookies.get(csrfCookie, "");
    if (page.csrf.length < 16) {
      page.csrf = randomToken(24);
      setCookie(res, csrfCookie, page.csrf, 0);
    }

    // flash message of the previous POST
    auto flash = req.cookies.get(flashCookie, "");
    if (flash.length) {
      auto bar = flash.indexOf('|');
      if (bar > 0) {
        page.flashKind = ["success", "danger", "warning", "info"].canFind(flash[0 .. bar]) ? flash[0 .. bar] : "info";
        page.flash = flash[bar + 1 .. $];
      }
      clearCookie(res, flashCookie);
    }

    res.headers["Content-Security-Policy"] = contentSecurityPolicy;
    res.headers["X-Frame-Options"] = "DENY";
    res.headers["X-Content-Type-Options"] = "nosniff";
    res.headers["Referrer-Policy"] = "same-origin";
    res.headers["Cache-Control"] = "no-store";
    res.headers["Content-Language"] = page.lang;
    return page;
  }

  /// A page that needs a signed-in caller with the right (scope "" = any
  /// signed-in caller); redirects to the login or renders 403 and returns null.
  protected WebPage begin(HTTPServerRequest req, HTTPServerResponse res, string active, string titleKey,
    string scope_) @trusted {
    auto page = newPage(req, res, active, titleKey);
    if (security.requireAuthentication && !page.authenticated) {
      if (security.loginEnabled) {
        if (req.cookies.get(sessionCookie, "").length) {
          clearCookie(res, sessionCookie);
          flashNext(res, "warning", page.t("login.expired"));
        }
        if (req.headers.get("HX-Request", "") == "true") {
          res.headers["HX-Redirect"] = options.base ~ "/login";
          res.writeBody("", "text/plain");
        } else
          res.redirect(options.base ~ "/login");
      } else
        errorPage(res, page, 401, localizedMessage(new Exception("A valid bearer token is required")));
      return null;
    }
    if (scope_.length && !page.can(scope_)) {
      errorPage(res, page, 403, page.tf("error.forbidden", page.t("right." ~ scope_)));
      return null;
    }
    try
      page.notifications = ports.notifications.list(TenantId(page.tenant), page.caller, page.lang).take(6).array;
    catch (Exception) {
    }
    return page;
  }

  /// A form POST: check the CSRF token, run the action, then redirect
  /// (POST/redirect/GET) with its message as flash — or the error message.
  protected void action(HTTPServerRequest req, HTTPServerResponse res, string active, string back,
    scope string delegate(WebPage) work, scope string delegate(WebPage) target = null) @trusted {
    auto page = begin(req, res, active, "app.name", "");
    if (page is null)
      return;
    auto to = back;
    try {
      if (!csrfValid(req, page))
        throw new CsrfException;
      auto message = work(page);
      if (target !is null)
        to = target(page);
      flashNext(res, "success", message);
    } catch (CsrfException) {
      flashNext(res, "danger", page.t("error.csrf"));
    } catch (SituationAutomationException e) {
      flashNext(res, "danger", localizedMessage(e));
    } catch (EntitySetException e) {
      flashNext(res, "danger", localizedMessage(e));
    }
    if (req.headers.get("HX-Request", "") == "true") {
      res.headers["HX-Redirect"] = to;
      res.writeBody("", "text/plain");
    } else
      res.redirect(to);
  }

  /// A change on a list page: back to the list with the filter it came from.
  protected void change(HTTPServerRequest req, HTTPServerResponse res, string active,
    scope string delegate(WebPage) work) @trusted {
    action(req, res, active, listPage(req.headers.get("Referer", ""), options.base ~ "/" ~ active), work);
  }

  /// Delete an entity of a resource and tell its name.
  protected string removeFrom(TResource, TId)(TResource resource, TId id, WebPage page) @trusted {
    auto t = TenantId(page.tenant);
    auto name = resource.get(t, id, page.caller).name;
    resource.remove(t, id, page.caller);
    return page.tf("deleted", name);
  }

  /// An htmx fragment (right sidebar, matrix rows); errors become toasts.
  protected void fragment(HTTPServerRequest req, HTTPServerResponse res, string active, string scope_,
    scope void delegate(WebPage) work) @trusted {
    auto page = begin(req, res, active, "app.name", scope_);
    if (page is null)
      return;
    try
      work(page);
    catch (SituationAutomationException e)
      toast(res, "danger", localizedMessage(e));
  }

  protected void toast(HTTPServerResponse res, string kind, string message) @trusted {
    res.headers["HX-Retarget"] = "#toasts";
    res.headers["HX-Reswap"] = "beforeend";
    res.writeBody("<div class=\"alert alert-" ~ kind ~ " alert-dismissible shadow-sm\" role=\"alert\">"
        ~ escapeHtml(message) ~ "<a class=\"btn-close\" data-bs-dismiss=\"alert\" aria-label=\"close\"></a></div>",
        "text/html; charset=UTF-8");
  }

  protected void errorPage(HTTPServerResponse res, WebPage page, int status, string message) @trusted {
    res.statusCode = status;
    page.titleKey = "error.title";
    res.render!("error.dt", page, status, message);
  }

  protected bool csrfValid(HTTPServerRequest req, WebPage page) @trusted {
    auto sent = req.headers.get("X-CSRF-Token", "");
    if (sent.length == 0)
      sent = req.form.get("_csrf", "");
    auto expected = req.cookies.get(csrfCookie, "");
    if (expected.length < 16 || sent.length != expected.length)
      return false;
    ubyte diff;
    foreach (i; 0 .. sent.length)
      diff |= sent[i] ^ expected[i];
    return diff == 0;
  }

  protected void flashNext(HTTPServerResponse res, string kind, string message) @trusted {
    setCookie(res, flashCookie, kind ~ "|" ~ message, 60);
  }

  /// HttpOnly cookie below the web root; maxAge 0 = session cookie.
  protected void setCookie(HTTPServerResponse res, string name, string value, long maxAge, bool httpOnly = true) @trusted {
    auto c = res.setCookie(name, value, options.base);
    c.httpOnly = httpOnly;
    c.secure = options.secureCookies;
    c.sameSite = Cookie.SameSite.strict;
    if (maxAge > 0)
      c.maxAge = maxAge;
  }

  protected void clearCookie(HTTPServerResponse res, string name) @trusted {
    auto c = res.setCookie(name, null, options.base);
    c.httpOnly = true;
    c.sameSite = Cookie.SameSite.strict;
  }

  protected string[string] templateNames(TenantId t, const Caller caller) {
    string[string] names;
    foreach (e; ports.templates.list(t, caller))
      names[e.id.value] = e.name;
    return names;
  }

  protected long[string] roleUsage(TenantId t) {
    long[string] n;
    foreach (u; ports.users.listUsers(t))
      foreach (r; u.roles)
        n[r]++;
    return n;
  }
}

private class CsrfException : Exception {
  this() {
    super("csrf");
  }
}

/// Known scopes of a token in canonical order (foreign scopes are ignored).
string[] normalizeScopesLenient(const string[] scopes) {
  string[] known;
  foreach (s; scopes) {
    auto dot = s.lastIndexOf('.');
    auto c = canonicalScope(dot >= 0 ? s[dot + 1 .. $] : s);
    if (c.length)
      known ~= c;
  }
  return normalizeScopes(known);
}

/// All values of a form field (checkbox groups).
private string[] formAll(HTTPServerRequest req, string name) @trusted {
  string[] values;
  foreach (v; req.form.getAll(name))
    values ~= v;
  return values;
}

/// A whole number of a form field; empty = fallback.
private int formInt(HTTPServerRequest req, string name, int fallback) @trusted {
  auto text = req.form.get(name, "").strip;
  if (text.length == 0)
    return fallback;
  try
    return text.to!int;
  catch (Exception)
    throw SituationAutomationException.invalid("error.invalidValue", "@field." ~ name, text, "0, 1, 2 …");
}

private TemplateInput templateForm(HTTPServerRequest req) @trusted {
  TemplateInput i;
  i.name = req.form.get("name", "");
  i.description = req.form.get("description", "");
  i.category = req.form.get("category", "");
  i.severity = req.form.get("severity", "");
  i.entityType = req.form.get("entityType", "");
  i.sourceSystem = req.form.get("sourceSystem", "");
  i.resolutionHours = formInt(req, "resolutionHours", 0);
  i.labels = req.form.get("labels", "").split(",");
  return i;
}

private ActionInput actionForm(HTTPServerRequest req) @trusted {
  ActionInput i;
  i.name = req.form.get("name", "");
  i.description = req.form.get("description", "");
  i.actionType = req.form.get("actionType", "");
  i.target = req.form.get("target", "");
  i.parameters = req.form.get("parameters", "");
  i.requiresConfirmation = req.form.get("requiresConfirmation", "").length > 0;
  i.status = req.form.get("status", "");
  return i;
}

private RuleInput ruleForm(HTTPServerRequest req) @trusted {
  RuleInput i;
  i.situationTemplateId = req.form.get("situationTemplateId", "");
  i.actionId = req.form.get("actionId", "");
  i.name = req.form.get("name", "");
  i.description = req.form.get("description", "");
  i.conditionField = req.form.get("conditionField", "");
  i.conditionOperator = req.form.get("conditionOperator", "");
  i.conditionValue = req.form.get("conditionValue", "");
  i.priority = formInt(req, "priority", 100);
  i.autoResolve = req.form.get("autoResolve", "").length > 0;
  i.status = req.form.get("status", "");
  return i;
}

private string encodeQuery(string value) {
  import std.uri : encodeComponent;

  return encodeComponent(value);
}

///
unittest {
  assert(escapeHtml("<a href=\"x\">'&'</a>") == "&lt;a href=&quot;x&quot;&gt;&#39;&amp;&#39;&lt;/a&gt;");
  assert(safeBack("/ui/files?folder=a", "/ui") == "/ui/files?folder=a");
  assert(safeBack("//evil.example", "/ui") == "/ui" && safeBack("https://x", "/ui") == "/ui");
  assert(safeBack("/uix", "/ui") == "/ui" && safeBack("/ui/a\\b", "/ui") == "/ui");
  assert(listPage("https://h/ui/situations?status=open", "/ui/situations") == "/ui/situations?status=open");
  assert(listPage("https://h/ui/files?x=1", "/ui/rules") == "/ui/rules" && listPage("", "/ui/rules") == "/ui/rules");
  assert(normalizeScopesLenient(["xsapp!t1.Manage", "openid"]) == ["Read", "Process", "Manage"]);
}
