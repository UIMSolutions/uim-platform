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
///   GET  /ui/archives, /ui/archives/{id}      archives (Read)
///   POST /ui/archives                 register (Deploy; optionally with the .mtar file)
///   POST /ui/archives/{id}/deploy (Deploy) | delete (Manage)
///   GET  /ui/solutions[?status=…], /ui/solutions/{id}   solutions (Read)
///   POST /ui/solutions/{id}/update (Deploy) | undeploy (Manage)
///   GET  /ui/operations[?status=…], /ui/operations/{id}   operations (Read; refreshed while active)
///   POST /ui/operations/{id}/poll | abort (Deploy)
///   GET  /ui/subscriptions            subscriptions and offers of other tenants (Read)
///   POST /ui/subscriptions (Deploy), /ui/subscriptions/{id}/delete (Manage)
///   GET  /ui/files[?folder=…]         file storage (Read); POST upload (Deploy)
///   GET  /ui/files/{id}/download, POST /ui/files/{id}/delete
///   GET  /ui/users …, /ui/roles …     identity and access management (Admin)
///   GET  /ui/rights, POST /ui/rights/toggle   rights matrix (htmx)
///   GET  /ui/audit[?category=…]       audit log (Admin)
module uim.platform.solution_lifecycle.presentation.web.console;

import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, render;
import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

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

/// A solution with the archive that would update it (null: none).
struct SolutionRow {
  Mta solution;
  MtaArchive update;
}

/// Most entries of a list page.
enum size_t maxListRows = 200;
/// Entries of the lists on the dashboard and the detail pages.
enum size_t maxRecentRows = 8;

/// JSON for an HTTP header: header values are not UTF-8, so other
/// characters than ASCII are escaped.
string asciiJson(Json j) @trusted {
  string r;
  foreach (wchar c; j.toString.to!wstring)
    r ~= c < 0x80 ? [cast(immutable char) c].idup : format("\\u%04x", cast(uint) c);
  return r;
}

/// At most n items of a list.
private T[] firstOf(T)(T[] items, size_t n) {
  return items.length > n ? items[0 .. n] : items;
}

class WebConsoleController : WebSessionController {
  protected size_t maxFileBytes;

  this(SolutionLifecyclePorts ports, SecuritySetup security, string defaultLanguage = "en", string fioriUrl = "",
    size_t maxFileBytes = 32 * 1024 * 1024, string base = "/ui") {
    super(ports, security, defaultLanguage, fioriUrl, base);
    this.maxFileBytes = maxFileBytes;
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
    router.get(base ~ "/archives", &archives);
    router.post(base ~ "/archives", &archiveCreate);
    router.get(base ~ "/archives/:id", &archive);
    router.post(base ~ "/archives/:id/deploy", &archiveDeploy);
    router.post(base ~ "/archives/:id/delete", &archiveDelete);
    router.get(base ~ "/solutions", &solutions);
    router.get(base ~ "/solutions/:id", &solution);
    router.post(base ~ "/solutions/:id/update", &solutionUpdate);
    router.post(base ~ "/solutions/:id/undeploy", &solutionUndeploy);
    router.get(base ~ "/operations", &operations);
    router.get(base ~ "/operations/:id", &operation);
    router.post(base ~ "/operations/:id/poll", &operationPoll);
    router.post(base ~ "/operations/:id/abort", &operationAbort);
    router.get(base ~ "/subscriptions", &subscriptions);
    router.post(base ~ "/subscriptions", &subscribe);
    router.post(base ~ "/subscriptions/:id/delete", &unsubscribe);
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

  // ── dashboard ─────────────────────────────────────────────────────────────

  void dashboard(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.dashboard", "dashboard", "help.dashboard");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto stats = ports.statistics.compute(tenantOf(page));
    auto usage = ports.files.usage(tenantOf(page), callerOf(page));
    auto items = ports.operations.list(tenantOf(page), callerOf(page)).firstOf(maxRecentRows);
    auto updates = solutionRows(page).filter!(r => !r.update.isNull).array.firstOf(maxRecentRows);
    res.render!("dashboard.dt", page, stats, usage, items, updates);
  }

  /// Demo content for an empty tenant (Manage).
  void demoData(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.dashboard", "dashboard");
    act(req, res, page, manageScope, base, () @trusted {
      auto r = seedDemoData(ports, tenantOf(page), UserId(page.user));
      return page.t("dashboard.seeded", r.archives.to!string, r.solutions.to!string, r.operations.to!string);
    });
  }

  // ── archives ──────────────────────────────────────────────────────────────

  void archives(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.archives", "archives", "help.archives");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto items = ports.archives.list(tenantOf(page), callerOf(page));
    bool[string] stored; // archives with their .mtar in the file storage
    foreach (f; ports.files.list(tenantOf(page), callerOf(page)))
      if (f.archiveId.length)
        stored[f.archiveId] = true;
    auto maxBytes = maxFileBytes;
    res.render!("archives.dt", page, items, stored, maxBytes);
  }

  /// Register an archive (Deploy). With its .mtar the name, size and
  /// checksum come from the file, which goes to the file storage.
  void archiveCreate(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.archives", "archives");
    if (page is null)
      return;
    actTo(req, res, page, deployScope, base ~ "/archives", (ref string next) @trusted {
      ArchiveInput i;
      i.fileName = req.form.get("fileName", "");
      i.mtaId = req.form.get("mtaId", "");
      i.mtaVersion = req.form.get("mtaVersion", "");
      i.description = req.form.get("description", "");
      i.namespace_ = req.form.get("namespace", "");
      i.checksum = req.form.get("checksum", "").strip;
      i.descriptor = req.form.get("descriptor", "").strip;
      i.targetPlatforms = req.form.get("targetPlatforms", "").split(",");
      UploadFileCommand upload;
      if (hasUpload(req)) {
        upload = uploadOf(req, page);
        auto f = ports.files.check(upload); // nothing is registered if the file is refused
        if (i.checksum.length == 64 && !sameName(i.checksum, f.sha256))
          throw SolutionLifecycleException.ruleViolation("rule.fileChecksum", f.name, i.mtaId.length ? i.mtaId : f.name);
        if (i.fileName.strip.length == 0)
          i.fileName = f.name;
        i.fileSizeBytes = f.sizeBytes;
        i.checksum = f.sha256;
      }
      auto a = ports.archives.create(createCommand(tenantOf(page), callerOf(page), "", i));
      if (upload.content.length) {
        upload.folder = "archives";
        upload.archiveId = a.id.value;
        ports.files.upload(upload);
      }
      next = base ~ "/archives/" ~ urlEncode(a.id.value);
      return page.t("common.saved") ~ ": " ~ a.mtaId ~ " " ~ a.mtaVersion;
    });
  }

  void archive(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "archives.details", "archives", "help.archive");
    if (page is null || !allowed(res, page, readScope))
      return;
    try {
      auto t = tenantOf(page);
      auto c = callerOf(page);
      auto a = ports.archives.get(t, MtaArchiveId(req.params.get("id", "")), c);
      auto users = ports.solutions.listSolutions(t, c).filter!(m => m.archiveId == a.id).array;
      auto items = ports.files.list(t, c).filter!(f => f.archiveId == a.id.value).array;
      string[string] archiveNames;
      archiveNames[a.id.value] = a.mtaId ~ " " ~ a.mtaVersion;
      auto maxBytes = maxFileBytes;
      res.render!("archive.dt", page, a, users, items, archiveNames, maxBytes);
    } catch (SolutionLifecycleException e)
      back(req, res, base ~ "/archives", "danger", localizedMessage(e));
  }

  void archiveDeploy(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto id = req.params.get("id", "");
    start(req, res, "archives", deployScope, base ~ "/archives/" ~ urlEncode(id), (WebPage page) @trusted =>
      ports.solutions.deploy(DeployRequest(tenantOf(page), callerOf(page), id, req.form.get("solutionType", ""),
        req.form.get("spaceId", ""), req.form.get("extensionDescriptor", ""))));
  }

  void archiveDelete(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.archives", "archives");
    auto id = req.params.get("id", "");
    act(req, res, page, manageScope, base ~ "/archives", () {
      ports.archives.remove(tenantOf(page), MtaArchiveId(id), callerOf(page));
      return page.t("common.deleted");
    });
  }

  // ── solutions ─────────────────────────────────────────────────────────────

  protected SolutionRow[] solutionRows(WebPage page) @trusted {
    auto archives = ports.archives.list(tenantOf(page), callerOf(page));
    auto rows = ports.solutions.listSolutions(tenantOf(page), callerOf(page))
      .map!(m => SolutionRow(m, m.isRunning && !m.isBusy ? updateFor(m, archives) : MtaArchive.init)).array;
    rows.sort!((a, b) => a.solution.mtaId != b.solution.mtaId ? a.solution.mtaId < b.solution.mtaId
        : a.solution.spaceId < b.solution.spaceId);
    return rows;
  }

  void solutions(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.solutions", "solutions", "help.solutions");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto status = req.query.get("status", "");
    auto items = solutionRows(page).filter!(r => status.length == 0 || cast(string) r.solution.status == status).array;
    if (wantsPartial(req)) {
      res.render!("solutions_table.dt", page, items);
      return;
    }
    string[] statuses = "" ~ domainEnumValues!MtaStatus;
    res.render!("solutions.dt", page, items, statuses, status);
  }

  void solution(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "solutions.details", "solutions", "help.solution");
    if (page is null || !allowed(res, page, readScope))
      return;
    try {
      auto t = tenantOf(page);
      auto c = callerOf(page);
      auto m = ports.solutions.getSolution(t, MtaId(req.params.get("id", "")), c);
      auto candidates = ports.archives.list(t, c)
        .filter!(a => a.mtaId == m.mtaId && a.namespace_ == m.namespace_ && (a.id != m.archiveId || !m.isRunning)).array;
      candidates.sort!((a, b) => compareVersions(a.mtaVersion, b.mtaVersion) > 0);
      auto items = ports.operations.list(t, c).filter!(o => o.solutionId == m.id).array.firstOf(maxRecentRows);
      auto subscribers = ports.solutions.countSubscribers(t, m.id);
      res.render!("solution.dt", page, m, candidates, items, subscribers);
    } catch (SolutionLifecycleException e)
      back(req, res, base ~ "/solutions", "danger", localizedMessage(e));
  }

  void solutionUpdate(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto id = req.params.get("id", "");
    start(req, res, "solutions", deployScope, base ~ "/solutions/" ~ urlEncode(id), (WebPage page) @trusted =>
      ports.solutions.update(UpdateMtaRequest(tenantOf(page), callerOf(page), id, req.form.get("archiveId", ""),
        req.form.get("extensionDescriptor", ""))));
  }

  void solutionUndeploy(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto id = req.params.get("id", "");
    start(req, res, "solutions", manageScope, base ~ "/solutions/" ~ urlEncode(id), (WebPage page) =>
      ports.solutions.undeploy(tenantOf(page), MtaId(id), callerOf(page)));
  }

  // ── operations ────────────────────────────────────────────────────────────

  /// A POST that starts an operation: on success its page follows it.
  protected void start(HTTPServerRequest req, HTTPServerResponse res, string active, string scope_, string target,
    scope MtaOperation delegate(WebPage) @safe action) @trusted {
    auto page = pageOf(req, res, "nav." ~ active, active);
    actTo(req, res, page, scope_, target, (ref string next) {
      auto o = action(page);
      next = base ~ "/operations/" ~ urlEncode(o.id.value);
      return page.t("operations.started", page.operationText(cast(string) o.operationType), o.mtaId);
    });
  }

  void operations(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.operations", "operations", "help.operations");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto status = req.query.get("status", "");
    auto all = ports.operations.list(tenantOf(page), callerOf(page))
      .filter!(o => status.length == 0 || cast(string) o.status == status).array;
    auto total = all.length;
    auto items = all.firstOf(maxListRows);
    auto refresh = items.any!(o => o.isActive);
    if (wantsPartial(req)) {
      res.render!("operations_table.dt", page, items, total, refresh);
      return;
    }
    string[] statuses = "" ~ domainEnumValues!OperationStatus;
    res.render!("operations.dt", page, items, total, refresh, statuses, status);
  }

  /// An operation; htmx refreshes only its state while it is active.
  void operation(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "operations.details", "operations", "help.operation");
    if (page is null || !allowed(res, page, readScope))
      return;
    try {
      auto o = ports.operations.get(tenantOf(page), MtaOperationId(req.params.get("id", "")), callerOf(page));
      auto seconds = o.durationSeconds(nowStdTime);
      if (wantsPartial(req))
        res.render!("operation_status.dt", page, o, seconds);
      else
        res.render!("operation.dt", page, o, seconds);
    } catch (SolutionLifecycleException e) {
      if (isHtmx(req)) {
        res.headers["HX-Redirect"] = base ~ "/operations";
        res.writeBody("", 404, "text/plain; charset=UTF-8");
      } else
        back(req, res, base ~ "/operations", "danger", localizedMessage(e));
    }
  }

  void operationPoll(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "operations.details", "operations");
    auto id = req.params.get("id", "");
    act(req, res, page, deployScope, base ~ "/operations/" ~ urlEncode(id), () {
      auto o = ports.operations.poll(tenantOf(page), MtaOperationId(id), callerOf(page));
      return page.t("common.status") ~ ": " ~ page.statusText(cast(string) o.status) ~ " · " ~ o.progressPercent.to!string ~ " %";
    });
  }

  void operationAbort(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "operations.details", "operations");
    auto id = req.params.get("id", "");
    act(req, res, page, deployScope, base ~ "/operations/" ~ urlEncode(id), () {
      ports.operations.abort(tenantOf(page), MtaOperationId(id), callerOf(page));
      return page.t("operations.aborted");
    });
  }

  // ── subscriptions ─────────────────────────────────────────────────────────

  void subscriptions(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.subscriptions", "subscriptions", "help.subscriptions");
    if (page is null || !allowed(res, page, readScope))
      return;
    auto items = ports.solutions.listSubscriptions(tenantOf(page), callerOf(page));
    items.sort!((a, b) => a.mtaId < b.mtaId);
    auto offers = ports.solutions.listProvided(tenantOf(page), callerOf(page))
      .filter!(m => !items.any!(s => s.isInUse && s.providerTenantId == m.tenantId && s.providerSolutionId == m.id)).array;
    res.render!("subscriptions.dt", page, items, offers);
  }

  void subscribe(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    start(req, res, "subscriptions", deployScope, base ~ "/subscriptions", (WebPage page) @trusted =>
      ports.solutions.subscribe(SubscribeRequest(tenantOf(page), callerOf(page), req.form.get("providerTenantId", ""),
        req.form.get("providerMtaId", ""), req.form.get("providerSpaceId", ""))));
  }

  void unsubscribe(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto id = req.params.get("id", "");
    start(req, res, "subscriptions", manageScope, base ~ "/subscriptions", (WebPage page) =>
      ports.solutions.unsubscribe(tenantOf(page), MtaSubscriptionId(id), callerOf(page)));
  }

  // ── file storage ──────────────────────────────────────────────────────────

  /// Was a file chosen in the field "file" of a multipart form?
  protected static bool hasUpload(HTTPServerRequest req) @trusted {
    auto part = "file" in req.files;
    return part !is null && part.filename.name.length > 0;
  }

  /// The upload of a multipart form (fields file, folder, archiveId, description).
  protected UploadFileCommand uploadOf(HTTPServerRequest req, WebPage page) @trusted {
    import std.file : getSize, read;

    if (!hasUpload(req))
      throw SolutionLifecycleException.invalid("error.fileEmpty");
    auto part = "file" in req.files;
    auto path = part.tempPath.toString;
    if (getSize(path) > maxFileBytes)
      throw SolutionLifecycleException.invalid("error.fileTooLarge", getSize(path).to!string, maxFileBytes.to!string);
    UploadFileCommand c;
    c.tenantId = tenantOf(page);
    c.caller = callerOf(page);
    c.fileName = baseFileName(part.filename.name);
    c.folder = req.form.get("folder", "");
    c.archiveId = req.form.get("archiveId", "");
    c.description = req.form.get("description", "");
    c.content = cast(immutable(ubyte)[]) read(path);
    c.channel = "ui";
    return c;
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
    string[string] archiveNames;
    foreach (a; ports.archives.list(tenantOf(page), callerOf(page)))
      archiveNames[a.id.value] = a.mtaId ~ " " ~ a.mtaVersion;
    auto maxBytes = maxFileBytes;
    if (wantsPartial(req))
      res.render!("files_table.dt", page, items, archiveNames);
    else
      res.render!("files.dt", page, items, folders, folder, usage, archiveNames, maxBytes);
  }

  void fileUpload(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.files", "files");
    if (page is null)
      return;
    // the form of an archive page returns there, also after an error
    auto archiveId = req.form.get("back", "") == "archive" ? req.form.get("archiveId", "") : "";
    auto target = archiveId.length ? base ~ "/archives/" ~ urlEncode(archiveId) : base ~ "/files";
    actTo(req, res, page, deployScope, target, (ref string next) @trusted {
      auto f = ports.files.upload(uploadOf(req, page));
      if (archiveId.length == 0 && f.folder.length)
        next = base ~ "/files?folder=" ~ urlEncode(f.folder);
      return page.t("files.stored", f.path);
    });
  }

  void fileDownload(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.files", "files");
    if (page is null || !allowed(res, page, readScope))
      return;
    try {
      auto id = StoredFileId(req.params.get("id", ""));
      auto f = ports.files.get(tenantOf(page), id, callerOf(page));
      writeFileDownload(res, f, ports.files.content(tenantOf(page), id, callerOf(page)));
    } catch (SolutionLifecycleException e)
      back(req, res, base ~ "/files", "danger", localizedMessage(e));
  }

  void fileDelete(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res, "nav.files", "files");
    act(req, res, page, deployScope, base ~ "/files", () @trusted {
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
    } catch (SolutionLifecycleException e)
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
        throw SolutionLifecycleException.ruleViolation("auth.loginDisabled");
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
    } catch (SolutionLifecycleException e)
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
        throw SolutionLifecycleException.forbidden("error.missingScope", adminScope);
      role = ports.roles.get(tenantOf(page), RoleId(id), callerOf(page));
      UpdateCommand!RoleInput c;
      c.tenantId = tenantOf(page);
      c.caller = callerOf(page);
      c.id = id;
      c.changes.values.scopes = role.grants(scope_) ? revokeScope(role.scopes, scope_) : grantScope(role.scopes, scope_);
      c.changes.set("scopes");
      role = ports.roles.update(c);
    } catch (SolutionLifecycleException e) {
      error = localizedMessage(e);
      try
        role = ports.roles.get(tenantOf(page), RoleId(id), callerOf(page));
      catch (Exception) {
      }
    }
    if (error.length) {
      Json trigger = Json.emptyObject;
      trigger["slm-error"] = error;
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
}

///
unittest {
  auto j = Json(["slm-error": Json("Rolle „Prüfer“ 😀")]);
  auto text = asciiJson(j);
  assert(text.all!(c => c < 0x80));
  assert(parseJsonString(text) == j, "browsers read back the original text");
}
