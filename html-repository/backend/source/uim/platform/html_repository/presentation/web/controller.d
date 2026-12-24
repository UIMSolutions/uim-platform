/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The tabler.io web interface (server-side rendered Diet templates from
/// views/, interactive with htmx) under webPath (default /ui):
///
///   GET  /ui                         dashboard (KPIs, content storage, recent activity)
///   GET  /ui/login · POST /ui/login · POST /ui/logout       built-in login (jwt mode)
///   GET  /ui/lang/{en|de}?back=…     switch the language (cookie; profile in jwt mode)
///   GET  /ui/hosts · POST /ui/hosts/{id}/suspend | /resume  app hosts (Read / Manage)
///   GET  /ui/apps · GET /ui/apps/{id} (htmx detail: versions, deployments)
///   POST /ui/apps/{id}/deploy | /undeploy · POST /ui/versions/{id}/upload (file or ZIP)   (Deploy)
///   GET  /ui/routes[?path=…]         routes and the route tester (Read)
///   GET  /ui/deployments             deployment history (Read)
///   POST /ui/hosts · /ui/hosts/{id}/delete (Manage) · POST /ui/apps · /ui/apps/{id}/delete (Deploy)
///   GET  /ui/files[?app=&version=&q=] file storage: the files of a version (Read)
///   GET  /ui/files/{id} (htmx detail) · GET /ui/files/{id}/download                   (Read)
///   POST /ui/files/{id} (move, replace) · /ui/files/{id}/delete                       (Deploy)
///   POST /ui/apps/{id}/versions (new draft or copy) · /ui/versions/{id}/archive | /delete (Deploy)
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
module uim.platform.html_repository.presentation.web.controller;

import std.range : take;
import vibe.http.common : Cookie;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, render;
import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

/// Options of the web interface (from the configuration).
struct WebOptions {
  string base = "/ui";
  bool secureCookies;
  long sessionSeconds = 3600;
  long maxFileBytes;
  long maxArchiveBytes;
  string apiRoot = "/api/v1"; /// links to the content delivery
  bool fioriAvailable;
}

private enum string sessionCookie = "hr_session";
private enum string csrfCookie = "hr_csrf";
private enum string langCookie = "hr_lang";
private enum string flashCookie = "hr_flash";

private enum string contentSecurityPolicy = "default-src 'self'; script-src 'self' https://cdn.jsdelivr.net; "
  ~ "style-src 'self' 'unsafe-inline' https://cdn.jsdelivr.net; font-src 'self' data: https://cdn.jsdelivr.net; "
  ~ "img-src 'self' data:; connect-src 'self'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'";

private enum string appCss = import("assets/app.css");
private enum string appJs = import("assets/app.js");

/// Changes with the content of the assets.
private string assetVersion() {
  static string cached;
  if (cached.length == 0)
    cached = sha256Hex(cast(const(ubyte)[]) (appCss ~ appJs))[0 .. 12];
  return cached;
}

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

class WebController {
  protected HtmlRepositoryPorts ports;
  protected SecuritySetup security;
  protected WebOptions options;

  this(HtmlRepositoryPorts ports, SecuritySetup security, WebOptions options) {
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
    router.get(b ~ "/hosts", &hosts);
    router.post(b ~ "/hosts", &createHost);
    router.post(b ~ "/hosts/:id/delete", &deleteHost);
    router.post(b ~ "/hosts/:id/suspend", &suspendHost);
    router.post(b ~ "/hosts/:id/resume", &resumeHost);
    router.get(b ~ "/apps", &apps);
    router.post(b ~ "/apps", &createApp);
    router.get(b ~ "/apps/:id", &appDetail);
    router.post(b ~ "/apps/:id/delete", &deleteApp);
    router.post(b ~ "/apps/:id/versions", &createVersion);
    router.post(b ~ "/apps/:id/deploy", &deployApp);
    router.post(b ~ "/apps/:id/undeploy", &undeployApp);
    router.post(b ~ "/versions/:id/upload", &uploadToVersion);
    router.post(b ~ "/versions/:id/archive", &archiveVersion);
    router.post(b ~ "/versions/:id/delete", &deleteVersion);
    router.get(b ~ "/routes", &routes);
    router.get(b ~ "/deployments", &deployments);
    router.get(b ~ "/files", &files);
    router.get(b ~ "/files/:id", &fileDetail);
    router.post(b ~ "/files/:id", &updateFile);
    router.post(b ~ "/files/:id/delete", &deleteFile);
    router.get(b ~ "/files/:id/download", &downloadFile);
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
    res.headers["Cache-Control"] = "public, max-age=31536000, immutable";
    res.writeBody(appCss, "text/css; charset=UTF-8");
  }

  void js(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    res.headers["Cache-Control"] = "public, max-age=31536000, immutable";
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
        throw HtmlRepositoryException.invalid("auth.missingCredentials");
      auto result = ports.authentication.login(r);
      setCookie(res, sessionCookie, result.token.accessToken, result.token.expiresIn);
      setCookie(res, langCookie, result.user.language, 365 * 86_400, false);
      res.redirect(options.base);
    } catch (HtmlRepositoryException e) {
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
    auto cache = ports.content.cacheStats(t, page.caller);
    LogEntry[] recent;
    if (page.can(adminScope))
      recent = ports.auditLog.list(t).take(8).array;
    res.render!("dashboard.dt", page, stats, usage, cache, recent);
  }

  // ── repository ─────────────────────────────────────────────────────────

  void hosts(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = begin(req, res, "hosts", "nav.hosts", readScope);
    if (page is null)
      return;
    auto t = TenantId(page.tenant);
    auto items = ports.hosts.list(t, page.caller);
    long[string] apps, used;
    foreach (a; ports.apps.list(t, page.caller))
      apps[a.appHostId.value]++;
    foreach (h; items)
      used[h.id.value] = ports.hosts.usedBytes(t, h.id, page.caller);
    res.render!("hosts.dt", page, items, apps, used);
  }

  void createHost(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "hosts", options.base ~ "/hosts", (WebPage page) {
      AppHostInput i;
      i.name = req.form.get("name", "").strip;
      i.description = req.form.get("description", "").strip;
      i.plan = req.form.get("plan", cast(string) AppHostPlan.appHost);
      i.sizeLimitMb = formNumber(req, "sizeLimitMb", defaultHostSizeLimitMb);
      return page.tf("hosts.created", ports.hosts.create(createCommand(TenantId(page.tenant), page.caller, "", i)).name);
    });
  }

  void deleteHost(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "hosts", options.base ~ "/hosts", (WebPage page) {
      auto t = TenantId(page.tenant);
      auto h = ports.hosts.get(t, AppHostId(req.params["id"]), page.caller);
      ports.hosts.remove(t, h.id, page.caller);
      return page.tf("hosts.deleted", h.name);
    });
  }

  void suspendHost(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "hosts", options.base ~ "/hosts", (WebPage page) {
      auto h = ports.hosts.suspend(TenantId(page.tenant), AppHostId(req.params["id"]), req.form.get("reason", ""),
        page.caller);
      return page.tf("hosts.suspended", h.name);
    });
  }

  void resumeHost(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "hosts", options.base ~ "/hosts", (WebPage page) {
      auto h = ports.hosts.resume(TenantId(page.tenant), AppHostId(req.params["id"]), page.caller);
      return page.tf("hosts.resumed", h.name);
    });
  }

  void apps(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = begin(req, res, "apps", "nav.apps", readScope);
    if (page is null)
      return;
    auto t = TenantId(page.tenant);
    auto items = ports.apps.list(t, page.caller);
    string[string] names;
    AppHost[] owners; // hosts a new application may live on
    foreach (h; ports.hosts.list(t, page.caller)) {
      names[h.id.value] = h.name;
      if (h.ownsApps && h.isActive)
        owners ~= h;
    }
    res.render!("apps.dt", page, items, names, owners);
  }

  void createApp(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    string created;
    action(req, res, "apps", options.base ~ "/apps", (WebPage page) {
      AppInput i;
      i.name = req.form.get("name", "").strip;
      i.title = req.form.get("title", "").strip;
      i.appHostId = req.form.get("appHostId", "");
      i.visibility = req.form.get("visibility", cast(string) AppVisibility.private_);
      auto a = ports.apps.create(createCommand(TenantId(page.tenant), page.caller, "", i));
      created = a.id.value;
      return page.tf("apps.created", a.name);
    }, (WebPage page) => filesUrl(created)); // next step: a draft version
  }

  void deleteApp(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "apps", options.base ~ "/apps", (WebPage page) {
      auto t = TenantId(page.tenant);
      auto a = ports.apps.get(t, HtmlAppId(req.params["id"]), page.caller);
      ports.apps.remove(t, a.id, page.caller);
      return page.tf("apps.deleted", a.name);
    });
  }

  void appDetail(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    fragment(req, res, "apps", readScope, (WebPage page) {
      auto t = TenantId(page.tenant);
      auto app = ports.apps.get(t, HtmlAppId(req.params["id"]), page.caller);
      auto versions = versionsOf(t, app.id, page.caller);
      AppFile[] files;
      foreach (v; versions)
        if (v.isActive || (files.length == 0 && v.isEditable))
          files = ports.files.list(t, page.caller, v.id.value);
      auto history = ports.deployments.list(t, page.caller, app.id.value).take(8).array;
      auto mayDeploy = page.can(deployScope);
      // a plain link carries no bearer token and the session cookie ends at the
      // web root: with the built-in login only public applications open this way
      string contentUrl;
      if (app.isPublic || security.mode != "jwt")
        contentUrl = options.apiRoot ~ "/html-repository" ~ (page.tenant != security.defaultTenant
            ? "/tenants/" ~ page.tenant : "") ~ "/content/" ~ app.name ~ "/";
      res.render!("_app_detail.dt", page, app, versions, files, history, mayDeploy, contentUrl);
    });
  }

  void deployApp(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "apps", options.base ~ "/apps", (WebPage page) {
      auto d = ports.apps.deploy(DeployRequest(TenantId(page.tenant), page.caller, req.params["id"],
        req.form.get("versionId", ""), req.form.get("message", "")));
      return page.tf("apps.deployed", d.appName, d.versionCode);
    });
  }

  void undeployApp(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "apps", options.base ~ "/apps", (WebPage page) {
      auto d = ports.apps.undeploy(TenantId(page.tenant), HtmlAppId(req.params["id"]), req.form.get("message", ""),
        page.caller);
      return page.tf("apps.undeployed", d.appName);
    });
  }

  /// One or more files; ZIP archives are extracted unless "keepArchive" is ticked.
  void uploadToVersion(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "apps", backOf(req, "/apps"), (WebPage page) {
      auto uploads = readUploads(req, cast(size_t) max(options.maxFileBytes, options.maxArchiveBytes));
      if (uploads.length == 0)
        throw HtmlRepositoryException.invalid("error.required", "@field.file");
      auto t = TenantId(page.tenant);
      auto versionId = req.params["id"];
      auto path = req.form.get("path", "").strip; // of a single file
      auto folder = normalizeFilePath(req.form.get("folder", ""));
      auto extract = req.form.get("keepArchive", "").length == 0 && path.length == 0;
      long files, bytes;
      string message;
      foreach (u; uploads) {
        if (extract && u.name.toLower.endsWith(".zip")) {
          UploadArchiveRequest r;
          r.tenantId = t;
          r.caller = page.caller;
          r.versionId = versionId;
          r.content = u.content;
          auto result = ports.files.uploadArchive(r);
          files += result.files;
          bytes += result.bytes;
          message = page.tf("apps.archiveUploaded", page.num(result.files), page.size(result.bytes));
          continue;
        }
        UploadFileRequest r;
        r.tenantId = t;
        r.caller = page.caller;
        r.versionId = versionId;
        r.path = path.length && uploads.length == 1 ? path : (folder.length ? folder ~ "/" : "") ~ u.name;
        r.contentType = u.contentType;
        r.content = u.content;
        auto f = ports.files.upload(r);
        files++;
        bytes += f.size;
        message = page.tf("apps.fileUploaded", f.path);
      }
      return uploads.length == 1 ? message : page.tf("files.uploaded", page.num(files), page.size(bytes));
    });
  }

  // ── file storage ───────────────────────────────────────────────────────

  /// The files of one version: ?app, ?version (default: the draft, else the
  /// active, else the newest version) and ?q (part of the path).
  void files(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = begin(req, res, "files", "nav.files", readScope);
    if (page is null)
      return;
    auto t = TenantId(page.tenant);
    auto apps = ports.apps.list(t, page.caller);
    apps.sort!((a, b) => a.name < b.name);
    HtmlApp app;
    if (apps.length) {
      auto wanted = apps.find!(a => a.id.value == req.query.get("app", ""));
      app = wanted.length ? wanted[0] : apps[0];
    }
    auto versions = app.isNull ? null : versionsOf(t, app.id, page.caller);
    AppVersion ver;
    foreach (candidates; [
        versions.find!(v => v.id.value == req.query.get("version", "")), versions.find!(v => v.isEditable),
        versions.find!(v => v.isActive), versions
      ])
      if (candidates.length) {
        ver = candidates[0];
        break;
      }
    auto filter = req.query.get("q", "").strip;
    auto needle = filter.toLower;
    AppFile[] items;
    if (!ver.isNull)
      items = ports.files.list(t, page.caller, ver.id.value).filter!(f => needle.length == 0
          || f.path.toLower.canFind(needle)).array;
    auto usage = ports.files.usage(t, page.caller);
    res.render!("files.dt", page, apps, app, versions, ver, items, filter, usage);
  }

  void fileDetail(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    fragment(req, res, "files", readScope, (WebPage page) {
      auto t = TenantId(page.tenant);
      auto file = ports.files.get(t, AppFileId(req.params["id"]), page.caller);
      auto ver = ports.versions.get(t, file.versionId, page.caller);
      auto editable = page.can(deployScope) && ver.isEditable;
      auto preview = file.contentType.startsWith("image/") && isInlineSafe(file.contentType);
      auto back = filesUrl(file.appId.value, file.versionId.value);
      res.render!("_file_detail.dt", page, file, editable, preview, back);
    });
  }

  /// Move the file and / or replace its content.
  void updateFile(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "files", backOf(req, "/files"), (WebPage page) {
      UpdateFileRequest r;
      r.tenantId = TenantId(page.tenant);
      r.caller = page.caller;
      r.id = req.params["id"];
      r.path = req.form.get("path", "");
      auto uploads = readUploads(req, cast(size_t) options.maxFileBytes);
      if (uploads.length)
        r.content = cast(const(ubyte)[]) uploads[0].content;
      return page.tf("files.saved", ports.files.update(r).path);
    });
  }

  void deleteFile(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "files", backOf(req, "/files"), (WebPage page) {
      auto t = TenantId(page.tenant);
      auto f = ports.files.get(t, AppFileId(req.params["id"]), page.caller);
      ports.files.remove(t, f.id, page.caller);
      return page.tf("files.deleted", f.path);
    });
  }

  /// A new draft: empty, or with the files of another version of the application.
  void createVersion(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    string created;
    auto appId = req.params["id"];
    action(req, res, "files", backOf(req, "/files"), (WebPage page) {
      auto t = TenantId(page.tenant);
      auto code = req.form.get("versionCode", "").strip;
      auto source = req.form.get("sourceId", "");
      AppVersion v;
      if (source.length) {
        if (ports.versions.get(t, AppVersionId(source), page.caller).appId.value != appId)
          throw HtmlRepositoryException.notFound("version", source);
        v = ports.versions.copy(t, AppVersionId(source), code, page.caller);
      } else {
        VersionInput i;
        i.appId = appId;
        i.versionCode = code;
        v = ports.versions.create(createCommand(t, page.caller, "", i));
      }
      created = v.id.value;
      return page.tf("versions.created", v.versionCode);
    }, (WebPage page) => filesUrl(appId, created));
  }

  void archiveVersion(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "files", backOf(req, "/files"), (WebPage page) {
      auto v = ports.versions.archive(TenantId(page.tenant), AppVersionId(req.params["id"]), page.caller);
      return page.tf("versions.archived", v.versionCode);
    });
  }

  void deleteVersion(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    action(req, res, "files", backOf(req, "/files"), (WebPage page) {
      auto t = TenantId(page.tenant);
      auto v = ports.versions.get(t, AppVersionId(req.params["id"]), page.caller);
      ports.versions.remove(t, v.id, page.caller);
      return page.tf("versions.deleted", v.versionCode);
    });
  }

  void routes(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = begin(req, res, "routes", "nav.routes", readScope);
    if (page is null)
      return;
    auto t = TenantId(page.tenant);
    auto items = ports.routes.list(t, page.caller);
    items.sort!((a, b) => a.source < b.source);
    string[string] names;
    bool[string] deployed;
    foreach (a; ports.apps.list(t, page.caller)) {
      names[a.id.value] = a.name;
      if (a.isDeployed)
        deployed[a.id.value] = true;
    }
    auto testPath = req.query.get("path", "");
    RouteResolution resolution;
    if (testPath.length)
      resolution = ports.routes.resolve(t, testPath, page.caller);
    res.render!("routes.dt", page, items, names, deployed, testPath, resolution);
  }

  void deployments(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = begin(req, res, "deployments", "nav.deployments", readScope);
    if (page is null)
      return;
    auto items = ports.deployments.list(TenantId(page.tenant), page.caller).take(100).array;
    res.render!("deployments.dt", page, items);
  }

  void downloadFile(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = begin(req, res, "apps", "nav.apps", readScope);
    if (page is null)
      return;
    try {
      auto d = ports.files.download(TenantId(page.tenant), AppFileId(req.params["id"]), page.caller);
      FilesApiController.writeDownload(res, d, req.query.get("inline", "") == "true");
    } catch (HtmlRepositoryException e)
      errorPage(res, page, statusOf(e.kind), localizedMessage(e));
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
        throw HtmlRepositoryException.forbidden("error.missingScope", "CSRF");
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
      catch (HtmlRepositoryException) {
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
    page.assetVersion = assetVersion;
    page.path = req.requestURI;
    page.active = active;
    page.titleKey = titleKey;
    page.mode = security.mode;
    page.loginEnabled = security.loginEnabled;
    page.fioriAvailable = options.fioriAvailable;
    page.leftCollapsed = req.cookies.get("pl_left", "") == "1";
    page.rightCollapsed = req.cookies.get("pl_right", "") == "1";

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
    } catch (HtmlRepositoryException e) {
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

  /// An htmx fragment (right sidebar, matrix rows); errors become toasts.
  protected void fragment(HTTPServerRequest req, HTTPServerResponse res, string active, string scope_,
    scope void delegate(WebPage) work) @trusted {
    auto page = begin(req, res, active, "app.name", scope_);
    if (page is null)
      return;
    try
      work(page);
    catch (HtmlRepositoryException e)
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

  /// The versions of an application, newest version code first.
  protected AppVersion[] versionsOf(TenantId t, HtmlAppId appId, const Caller caller) {
    auto versions = ports.versions.list(t, caller).filter!(v => v.appId == appId).array;
    versions.sort!((a, b) => compareVersionCodes(a.versionCode, b.versionCode) > 0);
    return versions;
  }

  /// The file storage page of an application (and version).
  protected string filesUrl(string appId, string versionId = "") {
    return options.base ~ "/files?app=" ~ encodeQuery(appId)
      ~ (versionId.length ? "&version=" ~ encodeQuery(versionId) : "");
  }

  /// The local page a form names in "back", else the default page.
  protected string backOf(HTTPServerRequest req, string fallback) @trusted {
    auto back = req.form.get("back", "");
    return back.length ? safeBack(back, options.base) : options.base ~ fallback;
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

/// A whole number of a form ("" = fallback); anything else is refused.
private long formNumber(HTTPServerRequest req, string name, long fallback) @trusted {
  auto text = req.form.get(name, "").strip;
  if (text.length == 0)
    return fallback;
  try
    return text.to!long;
  catch (Exception)
    throw HtmlRepositoryException.invalid("error.range", "@field." ~ name, "1", "102400");
}

/// All values of a form field (checkbox groups).
private string[] formAll(HTTPServerRequest req, string name) @trusted {
  string[] values;
  foreach (v; req.form.getAll(name))
    values ~= v;
  return values;
}

private string encodeQuery(string value) {
  import std.uri : encodeComponent;

  return encodeComponent(value);
}

///
unittest {
  assert(escapeHtml("<a href=\"x\">'&'</a>") == "&lt;a href=&quot;x&quot;&gt;&#39;&amp;&#39;&lt;/a&gt;");
  assert(safeBack("/ui/apps?host=a", "/ui") == "/ui/apps?host=a");
  assert(safeBack("//evil.example", "/ui") == "/ui" && safeBack("https://x", "/ui") == "/ui");
  assert(safeBack("/uix", "/ui") == "/ui" && safeBack("/ui/a\\b", "/ui") == "/ui");
  assert(normalizeScopesLenient(["xsapp!t1.Manage", "openid"]) == ["Read", "Deploy", "Manage"]);
}
