/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The web console: server-side rendered pages (views/*.dt) with tabler.io and
/// htmx. The left sidebar holds the navigation, the right one the context
/// (caller, rights, notifications, help); both can be collapsed.
///
///   GET  {base}                          overview
///   GET  {base}/o/:key[?q=&status=&page=]  list of a resource (htmx: only the table)
///   GET  {base}/o/:key/new, POST {base}/o/:key
///   GET  {base}/o/:key/:id, POST {base}/o/:key/:id
///   POST {base}/o/:key/:id/delete | {base}/o/:key/:id/action/:index
///   GET  {base}/files[?folder=&q=], POST {base}/files, GET {base}/files/:id/download
///   GET  {base}/rights, POST {base}/rights/toggle, POST {base}/roles/:id/copy
///   GET  {base}/profile, POST {base}/profile
///   GET  {base}/search?q=, {base}/monitoring
///   GET  {base}/panel/notifications, POST {base}/panel/notifications/read
module uim.platform.agentry.presentation.web.console;

import vibe.http.server : render;
import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Rows of a page of a list.
enum size_t rowsPerPage = 50;

/// JSON for an HTTP header: other characters than ASCII are escaped.
string asciiJson(Json j) {
  string r;
  foreach (wchar c; j.toString.to!wstring)
    if (c < 0x80)
      r ~= cast(char) c;
    else
      r ~= "\\u%04x".format(cast(uint) c);
  return r;
}

class WebConsoleController : WebSessionController {
  protected EntityOperations operations;
  protected RequestMetrics metrics;
  protected RecentLog log;

  this(AgentryPorts ports, AgentryConfig config, SecurityGate gate, RequestMetrics metrics, RecentLog log, string fioriUrl) {
    super(ports, config, gate, fioriUrl);
    this.operations = new EntityOperations(ports);
    this.metrics = metrics;
    this.log = log;
  }

  override void registerRoutes(URLRouter router) {
    super.registerRoutes(router);
    router.get(base, &overview);
    router.get(base ~ "/", &overview);
    router.get(base ~ "/o/:key", &list);
    router.post(base ~ "/o/:key", &create);
    router.get(base ~ "/o/:key/new", &newObject);
    router.get(base ~ "/o/:key/:id", &show);
    router.post(base ~ "/o/:key/:id", &save);
    router.post(base ~ "/o/:key/:id/delete", &remove);
    router.post(base ~ "/o/:key/:id/action/:index", &run);
    router.get(base ~ "/files", &files);
    router.post(base ~ "/files", &upload);
    router.get(base ~ "/files/:id/download", &download);
    router.get(base ~ "/rights", &rights);
    router.post(base ~ "/rights/toggle", &toggleRight);
    router.post(base ~ "/roles/:id/copy", &copyRole);
    router.get(base ~ "/profile", &profile);
    router.post(base ~ "/profile", &saveProfile);
    router.get(base ~ "/search", &search);
    router.get(base ~ "/monitoring", &monitoring);
    router.get(base ~ "/panel/notifications", &notifications);
    router.post(base ~ "/panel/notifications/read", &readNotifications);
    router.get(base ~ "/*", &unknown);
  }

  void unknown(HTTPServerRequest req, HTTPServerResponse res) {
    if (auto page = pageOf(req, res))
      problem(res, page, 404, "c_noPage");
  }

  // ── overview ──────────────────────────────────────────────────────────

  void overview(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res);
    if (page is null || !allowed(res, page, readScope))
      return;
    page.title = page.t("nav_overview");
    page.active = "overview";
    page.help = "chelp_overview";
    auto t = page.identity.tenantId;
    auto s = ports.statistics.statistics(t);
    auto usage = ports.files.usage(t);

    KpiView part(string key, long total, long some, string someLabel) {
      return KpiView(page.t("nav_" ~ key), total.to!string, some.to!string ~ " " ~ page.t(someLabel), uiResource(key).icon,
        page.listUrl(key), "bg-primary-lt");
    }

    auto totals = [
      part("apps", s.mobileApplications, s.activeApplications, "kpiActive"),
      part("definitions", s.appDefinitions, s.publishedDefinitions, "kpiPublished"),
      part("versions", s.appVersions, s.publishedVersions, "kpiPublished"),
      part("devices", s.devices, s.activeDevices, "kpiActive"),
    ];

    KpiView state(string label, long count, string key, string status, string css) {
      return KpiView(page.t(label), count.to!string, "", uiResource(key).icon, page.listUrl(key) ~ "?status=" ~ status,
        count ? css : "bg-secondary-lt");
    }

    auto states = [
      state("kpiRunningSyncs", s.runningSyncs, "syncs", "inProgress", "bg-blue-lt"),
      state("kpiFailedSyncs", s.failedSyncs, "syncs", "failed", "bg-red-lt"),
      state("kpiQueued", s.queuedTransactions, "transactions", "queued", "bg-blue-lt"),
      state("kpiFailedTransactions", s.failedTransactions, "transactions", "failed", "bg-red-lt"),
      state("kpiRunningDeployments", s.runningDeployments, "deployments", "deploying", "bg-blue-lt"),
      state("kpiConnectionErrors", s.connectionErrors, "connections", "error", "bg-red-lt"),
      state("kpiSuspended", s.suspendedDevices, "devices", "suspended", "bg-orange-lt"),
    ];
    KpiView[] platforms;
    foreach (p; enumValues!AppPlatform)
      platforms ~= KpiView(page.enumText(p), s.devicesByPlatform.get(p, 0).to!string);
    auto devices = max(1, s.devices);
    auto transferred = page.size(s.bytesTransferred);
    auto lastSync = page.iso(s.lastSyncAt);
    res.render!("overview.dt", page, totals, states, platforms, devices, usage, transferred, lastSync);
  }

  // ── generic lists and objects ─────────────────────────────────────────

  /// The resource of the path if the caller may see it; else null and an answer.
  protected const(UiResource)* resourceOf(HTTPServerRequest req, HTTPServerResponse res, WebPage page) {
    auto r = uiResource(req.params.get("key", ""));
    if (r is null) {
      problem(res, page, 404, "c_noPage");
      return null;
    }
    if (!page.sees(*r)) {
      problem(res, page, 403, "error_Forbidden");
      return null;
    }
    page.active = r.key;
    page.help = r.key == "files" ? "chelp_files" : r.key == "users" || r.key == "roles" ? "chelp_access"
      : r.key == "tenants" || r.key == "audit" ? "chelp_" ~ r.key : "chelp_" ~ r.group;
    return r;
  }

  void list(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    auto r = resourceOf(req, res, page);
    if (r is null)
      return;
    if (r.key == "files")
      return res.redirect(page.listUrl(r.key));
    page.title = page.t("nav_" ~ r.key);

    auto query = req.query.get("q", "").strip;
    auto status = req.query.get("status", "");
    auto rows = operations.rowsOf(operations.setOf(r.set), page.identity.tenantId);
    auto statuses = rows.map!(e => e.fieldString("status")).filter!(s => s.length > 0).array.sort.uniq.array;
    if (status.length)
      rows = rows.filter!(e => e.fieldString("status") == status).array;
    auto names = namesOf(page, r.columns);
    auto found = rows.map!(e => tuple(e, cellsOf(page, *r, e, names))).filter!(e => matches(e[1], query)).array;
    auto order = r.order;
    auto descending = r.descending;
    found.sort!((a, b) => descending ? sortKey(a[0], order) > sortKey(b[0], order) : sortKey(a[0], order) < sortKey(b[0], order));

    auto total = found.length;
    auto pages = max(1, (total + rowsPerPage - 1) / rowsPerPage);
    auto number = clamp(numberOf(req.query.get("page", "1")), 1, pages);
    auto first = (number - 1) * rowsPerPage;
    auto items = found[first .. min(total, first + rowsPerPage)]
      .map!(e => RowView(page.objectUrl(r.key, e[0].fieldString("id")), e[1])).array;
    auto headers = r.columns.map!(c => page.t(c.label)).array;
    auto self = page.listUrl(r.key);
    auto filter = "?q=" ~ page.url(query) ~ "&status=" ~ page.url(status);
    auto createLabel = r.create.length && page.can(r.writeScope) ? page.t(r.create) : "";
    if (wantsPart(req))
      res.render!("list_table.dt", page, headers, items, total, number, pages, self, filter);
    else
      res.render!("list.dt", page, headers, items, total, number, pages, self, filter, query, status, statuses, createLabel);
  }

  protected static size_t numberOf(string text) {
    try
      return text.to!uint;
    catch (Exception)
      return 1;
  }

  protected static string sortKey(Json row, string property) {
    return textOf(row, property).toLower;
  }

  protected static bool matches(const CellView[] cells, string query) {
    if (query.length == 0)
      return true;
    auto needle = query.toLower;
    return cells.any!(c => c.kind != "time" && (c.text.toLower.canFind(needle) || c.sub.toLower.canFind(needle)
        || c.texts.any!(x => x.toLower.canFind(needle))));
  }

  protected static string textOf(Json row, string property) {
    auto v = property in row;
    if (v is null || v.type == Json.Type.null_ || v.type == Json.Type.undefined)
      return "";
    return v.type == Json.Type.string ? v.get!string : v.toString;
  }

  /// Names of the referenced objects: entity set → id → name.
  protected string[string][string] namesOf(WebPage page, const UiColumn[] columns) {
    string[string][string] names;
    foreach (c; columns)
      if (c.type == "ref")
        foreach (row; operations.rowsOf(operations.setOf(c.set), page.identity.tenantId))
          names[c.set][row.fieldString("id")] = textOf(row, c.display);
    return names;
  }

  protected CellView[] cellsOf(WebPage page, const UiResource r, Json row, string[string][string] names) {
    return r.columns.map!(c => cellOf(page, c, row, names)).array;
  }

  protected CellView cellOf(WebPage page, const UiColumn c, Json row, string[string][string] names) {
    CellView cell;
    auto text = textOf(row, c.name);
    cell.text = text;
    if (c.sub.length)
      cell.sub = textOf(row, c.sub);
    switch (c.type) {
    case "status":
      cell.kind = "badge";
      cell.text = page.enumText(text);
      cell.css = WebPage.statusColor(text);
      break;
    case "enum":
      cell.text = page.enumText(text);
      break;
    case "bool":
      cell.kind = "bool";
      cell.flag = text == "true";
      cell.text = page.t(cell.flag ? "yes" : "no");
      break;
    case "time":
      cell.kind = "time";
      break;
    case "ref":
      cell.kind = "link";
      if (text.length)
        cell.text = names.get(c.set, null).get(text, text);
      foreach (target; uiResources)
        if (target.set == c.set)
          cell.href = page.targetUrl(target.key, text);
      break;
    case "texts":
      cell.kind = "badges";
      cell.texts = row.fieldStrings(c.name);
      break;
    case "scopes":
      cell.kind = "badges";
      cell.texts = row.fieldStrings(c.name).map!(s => page.t("scope_" ~ s)).array;
      break;
    case "sum":
      cell.text = (row.fieldLong(c.name) + row.fieldLong(c.second)).to!string;
      break;
    case "of":
      cell.text = text ~ " / " ~ textOf(row, c.second);
      break;
    case "bytes":
      cell.text = page.size(row.fieldLong(c.name) + (c.second.length ? row.fieldLong(c.second) : 0));
      break;
    default:
      break;
    }
    return cell;
  }

  void newObject(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    auto r = resourceOf(req, res, page);
    if (r is null || !allowed(res, page, r.writeScope))
      return;
    if (r.create.length == 0)
      return problem(res, page, 404, "c_noPage");
    auto values = Json.emptyObject;
    foreach (f; r.fields)
      if (f.name in req.query) // e.g. the application in links of its page
        values[f.name] = req.query[f.name];
      else if (f.value.length)
        values[f.name] = f.value;
    showObject(res, page, *r, "", values);
  }

  void show(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    auto r = resourceOf(req, res, page);
    if (r is null)
      return;
    auto id = req.params["id"];
    auto row = operations.entityOf(operations.setOf(r.set), page.identity.tenantId, id);
    if (row.type == Json.Type.null_)
      return problem(res, page, 404, "objectGone");
    showObject(res, page, *r, id, row);
  }

  /// The page of a new (id empty) or stored object. values: the entity, after
  /// a refused change overlaid with what the user entered.
  protected void showObject(HTTPServerResponse res, WebPage page, const UiResource r, string id, Json values) @trusted {
    auto t = page.identity.tenantId;
    auto creating = id.length == 0;
    auto stored = creating ? Json.emptyObject : operations.entityOf(operations.setOf(r.set), t, id);
    auto status = stored.fieldString("status");
    auto isLocked = r.locked.length && textOf(stored, r.locked) == "true";
    auto editable = page.can(r.writeScope) && (creating || (!r.noEdit && !isLocked
        && (r.editWhen.length == 0 || r.editWhen.canFind(status))));

    FieldView[] fields;
    foreach (f; r.fields)
      if ((creating || !f.createOnly || f.type != "password") && (!f.localLogin || (creating && page.mode == "jwt")))
        fields ~= fieldOf(page, f, values, creating, editable);

    FactView[] facts;
    UiAction[] actions;
    int[] actionIndex;
    if (!creating) {
      auto columns = r.columns.filter!(c => !r.fields.any!(f => f.name == c.name)).array ~ r.facts ~ [
        UiColumn("createdBy", "colCreatedBy"), UiColumn("createdAt", "colCreated", "time"),
        UiColumn("updatedBy", "colChangedBy"), UiColumn("updatedAt", "colChanged", "time")
      ];
      if (r.key != "audit" && r.key != "users" && r.key != "roles" && r.key != "tenants")
        columns = UiColumn("id", "colId") ~ columns;
      auto names = namesOf(page, columns);
      foreach (i, c; columns) {
        auto cell = cellOf(page, c, stored, names);
        if (columns[0 .. i].any!(x => x.name == c.name)) // e.g. updatedAt is also a column of lists
          continue;
        if (cell.text.length || cell.texts.length)
          facts ~= FactView(page.t(c.label), cell);
      }
      foreach (i, a; r.actions)
        if ((a.when.length == 0 || a.when.canFind(status)) && page.can(scopeOfAction(a.name))) {
          actions ~= UiAction(a.name, a.label, a.icon, a.when.dup, a.status, a.confirm, a.asksReason);
          actionIndex ~= cast(int) i;
        }
    }

    page.title = creating ? page.t(r.create) : r.title == "id" || textOf(stored, r.title).length == 0
      ? page.t("one_" ~ r.key) : textOf(stored, r.title);
    auto kind = page.t("one_" ~ r.key);
    auto key = r.key;
    auto self = creating ? page.listUrl(r.key) : page.objectUrl(r.key, id);
    auto listUrl = page.listUrl(r.key);
    auto removable = !creating && !isLocked && r.key != "audit" && page.can(r.removeScope);
    auto confirmDelete = page.t(r.confirmDelete);

    // what belongs to the object
    StoredFile[] attachments;
    if (key == "apps" && !creating)
      attachments = ports.files.list(t).filter!(f => f.applicationId.idText == id).array;
    string[] scopes;
    if (key == "users" && !creating)
      scopes = effectiveScopes(ports.roles.list(t), stored.fieldStrings("roles"));
    UserAccount[] members;
    if (key == "roles" && !creating)
      members = ports.users.list(t).filter!(u => u.roles.canFind(id)).array;
    string clientConfiguration;
    if (key == "devices" && !creating) {
      auto c = ports.clientConfiguration.configurationOf(t, DeviceId(id));
      if (c.isSuccess)
        clientConfiguration = c.data.toPrettyString;
    }
    res.render!("object.dt", page, key, id, kind, creating, editable, isLocked, status, fields, facts, actions, actionIndex, self,
      listUrl, removable, confirmDelete, attachments, scopes, members, clientConfiguration);
  }

  protected FieldView fieldOf(WebPage page, const UiField f, Json values, bool creating, bool editable) {
    FieldView v;
    v.name = f.name;
    v.label = page.t(f.label);
    v.type = f.type == "refs" ? "multi" : f.type == "ref" ? "select" : f.type;
    v.value = f.type == "password" ? "" : textOf(values, f.name);
    v.hint = page.t(f.hint);
    v.onlyField = f.onlyField;
    v.onlyValue = f.onlyValue;
    v.required = f.required && (creating || !f.optionalOnEdit);
    v.disabled = !editable || (f.createOnly && !creating);

    string[] chosen;
    if (auto stored = f.name in values)
      chosen = stored.type == Json.Type.array ? values.fieldStrings(f.name) : [v.value];
    foreach (o; f.options)
      v.options ~= OptionView(o, page.t(f.prefix ~ o), chosen.canFind(o));
    if (f.set.length) {
      if (f.type == "ref" && (!f.required || creating))
        v.options ~= OptionView("", "–", v.value.length == 0);
      foreach (row; operations.rowsOf(operations.setOf(f.set), page.identity.tenantId)) {
        auto id = row.fieldString("id");
        auto name = textOf(row, f.display);
        v.options ~= OptionView(id, name.length ? name : id, chosen.canFind(id));
      }
    }
    return v;
  }

  /// The fields of a posted form as request payload.
  protected static Json payloadOf(HTTPServerRequest req, const UiResource r, bool creating) @trusted {
    auto body = Json.emptyObject;
    foreach (f; r.fields) {
      if (f.createOnly && !creating)
        continue;
      auto text = req.form.get(f.name, "");
      switch (f.type) {
      case "bool":
        body[f.name] = text == "on";
        break;
      case "multi", "refs":
        body[f.name] = textsToJson(req.form.getAll(f.name).filter!(v => v.length > 0).array);
        break;
      case "number":
        if (text.strip.length)
          body[f.name] = text.strip;
        break;
      case "password":
        if (text.length)
          body[f.name] = text;
        break;
      case "area", "code":
        body[f.name] = text.replace("\r\n", "\n");
        break;
      default:
        if (!creating || text.strip.length)
          body[f.name] = f.onlyField.length && req.form.get(f.onlyField, "") != f.onlyValue ? "" : text.strip;
        break;
      }
    }
    return body;
  }

  /// Run a change. Returns the message for the user if it is refused, else "".
  protected string attempt(WebPage page, ref int status, scope void delegate() @safe action) {
    string detail;
    try {
      action();
      return "";
    } catch (OperationError e) {
      status = e.status;
      detail = e.msg;
    } catch (PayloadException e) {
      status = 400;
      detail = e.msg;
    } catch (AgentryException e) {
      status = cast(AccessDeniedException) e ? 403 : 422;
      detail = e.msg;
    } catch (Exception e) {
      logError("agentry console: %s", e.msg);
      status = 500;
    }
    auto known = hasWebText(page.lang, "fail_" ~ status.to!string) ? status : 400;
    return page.t("fail_" ~ known.to!string) ~ (detail.length ? ": " ~ detail : "");
  }

  /// REST and OData write the audit log in the SecurityGate; the console does it here.
  protected void recorded(WebPage page, string event, string subject) {
    ports.audit.record(page.identity.tenantId, page.user, event, subject, "console");
  }

  void create(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOfChange(req, res);
    if (page is null)
      return;
    auto r = resourceOf(req, res, page);
    if (r is null || !allowed(res, page, r.writeScope))
      return;
    if (r.create.length == 0)
      return problem(res, page, 404, "c_noPage");
    auto body = payloadOf(req, *r, true);
    string id;
    int status;
    auto refused = attempt(page, status, () {
      id = operations.createEntity(operations.setOf(r.set), page.identity, body).fieldString("id");
    });
    if (refused.length)
      return showRefused(res, page, *r, "", body, status, refused);
    recorded(page, "POST", r.set ~ " " ~ id);
    back(req, res, page.objectUrl(r.key, id), "success", page.t("created"));
  }

  /// Show the form again with the entered values.
  protected void showRefused(HTTPServerResponse res, WebPage page, const UiResource r, string id, Json values, int status,
    string message) {
    page.flashKind = "danger";
    page.flash = message;
    res.statusCode = status;
    showObject(res, page, r, id, values);
  }

  void save(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOfChange(req, res);
    if (page is null)
      return;
    auto r = resourceOf(req, res, page);
    if (r is null || !allowed(res, page, r.writeScope))
      return;
    if (r.noEdit)
      return problem(res, page, 404, "c_noPage");
    auto id = req.params["id"];
    auto stored = operations.entityOf(operations.setOf(r.set), page.identity.tenantId, id);
    if (stored.type == Json.Type.null_)
      return problem(res, page, 404, "objectGone");
    auto body = payloadOf(req, *r, false);
    int status;
    auto refused = attempt(page, status, () { operations.updateEntity(operations.setOf(r.set), page.identity, id, body); });
    if (refused.length) {
      foreach (name, value; body.byKeyValue)
        stored[name] = value;
      return showRefused(res, page, *r, id, stored, status, refused);
    }
    recorded(page, "PATCH", r.set ~ " " ~ id);
    back(req, res, page.objectUrl(r.key, id), "success", page.t("saved"));
  }

  void remove(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOfChange(req, res);
    if (page is null)
      return;
    auto r = resourceOf(req, res, page);
    if (r is null || !allowed(res, page, r.removeScope))
      return;
    auto id = req.params["id"];
    int status;
    auto refused = attempt(page, status, () { operations.deleteEntity(operations.setOf(r.set), page.identity, id); });
    if (refused.length)
      return back(req, res, page.objectUrl(r.key, id), "danger", refused);
    recorded(page, "DELETE", r.set ~ " " ~ id);
    back(req, res, page.listUrl(r.key), "success", page.t("deleted"));
  }

  void run(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOfChange(req, res);
    if (page is null)
      return;
    auto r = resourceOf(req, res, page);
    if (r is null)
      return;
    size_t index = size_t.max;
    try
      index = req.params["index"].to!size_t;
    catch (Exception) {
    }
    if (index >= r.actions.length)
      return problem(res, page, 404, "c_noPage");
    auto a = r.actions[index];
    if (!allowed(res, page, scopeOfAction(a.name)))
      return;
    auto id = req.params["id"];
    auto body = Json.emptyObject.set("id", id);
    if (a.status.length)
      body["status"] = a.status;
    if (a.asksReason)
      body["errorMessage"] = req.form.get("errorMessage", "").strip;
    int status;
    Json result;
    auto refused = attempt(page, status, () {
      if (a.name == "CompleteDeployment") // the console reports the roll-out as successful on all devices
        body["devicesSucceeded"] = operations.requireEntity(operations.setOf(r.set), page.identity.tenantId, id)["devicesTotal"];
      result = operations.invokeAction(a.name, page.identity, body);
    });
    if (refused.length)
      return back(req, res, page.objectUrl(r.key, id), "danger", refused);
    recorded(page, "POST", a.name ~ " " ~ id);
    auto next = result.fieldString("status");
    auto failed = next == "error" || next == "failed";
    back(req, res, page.objectUrl(r.key, id), failed && !a.asksReason ? "warning" : "success",
      page.t("actionDone", page.enumText(next)));
  }

  // ── file storage ──────────────────────────────────────────────────────

  void files(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOf(req, res);
    if (page is null || !allowed(res, page, accessTo("files").read))
      return;
    showFiles(req, res, page, normalizeFolder(req.query.get("folder", "")), req.query.get("app", ""));
  }

  protected void showFiles(HTTPServerRequest req, HTTPServerResponse res, WebPage page, string folder, string app) @trusted {
    page.title = page.t("nav_files");
    page.active = "files";
    page.help = "chelp_files";
    auto t = page.identity.tenantId;
    auto all = ports.files.list(t);
    auto folders = all.map!(f => f.folder).filter!(f => f.length > 0).array.sort.uniq.array;
    // a folder includes its subfolders
    auto items = all.filter!(f => folder.length == 0 || f.folder == folder || f.folder.startsWith(folder ~ "/"))
      .array.sort!((a, b) => a.path.toLower < b.path.toLower).array;
    string[string] names;
    foreach (a; ports.mobileApplications.listMobileApplications(t))
      names[a.id.value] = a.name;
    auto usage = ports.files.usage(t);
    auto maxBytes = ports.files.maxFileBytes;
    if (wantsPart(req))
      res.render!("files_table.dt", page, items, names);
    else
      res.render!("files.dt", page, items, names, folders, folder, usage, maxBytes, app);
  }

  void upload(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOfChange(req, res, accessTo("files").write);
    if (page is null)
      return;
    FileUpload u;
    int status = 400;
    string refused;
    if (readUpload(req, ports.files.maxFileBytes, u)) {
      u.tenantId = page.identity.tenantId;
      refused = attempt(page, status, () {
        auto r = ports.files.upload(u, page.identity.userId);
        if (!r.isSuccess)
          throw new OperationError(httpStatusOf(r), "Rejected", r.message);
        recorded(page, "POST", "Files " ~ r.id);
      });
    } else
      refused = page.t("fail_400") ~ ": " ~ page.t("required");
    auto folder = normalizeFolder(u.folder);
    auto target = base ~ "/files" ~ (folder.length ? "?folder=" ~ page.url(folder) : "");
    if (refused.length)
      back(req, res, base ~ "/files", "danger", refused);
    else
      back(req, res, target, "success", page.t("c_stored", baseFileName(u.name)));
  }

  void download(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOf(req, res);
    if (page is null || !allowed(res, page, accessTo("files").read))
      return;
    auto id = req.params["id"];
    auto content = ports.files.content(page.identity.tenantId, id);
    if (content is null)
      return problem(res, page, 404, "objectGone");
    writeAttachment(res, ports.files.get(page.identity.tenantId, id), content);
  }

  // ── roles and rights ──────────────────────────────────────────────────

  void rights(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res);
    if (page is null || !allowed(res, page, adminScope))
      return;
    if (!page.sees(*uiResource("roles")))
      return problem(res, page, 404, "c_noPage");
    page.title = page.t("c_rights");
    page.active = "rights";
    page.help = "chelp_rights";
    auto t = page.identity.tenantId;
    auto roles = ports.roles.list(t).sort!((a, b) => a.builtIn != b.builtIn ? a.builtIn : a.name.toLower < b.name.toLower).array;
    auto users = ports.users.list(t).sort!((a, b) => a.id.value < b.id.value).array;
    string[][string] scopesOf;
    foreach (u; users)
      scopesOf[u.id.value] = effectiveScopes(roles, u.roles);
    auto resources = uiResources;
    res.render!("rights.dt", page, roles, users, scopesOf, resources);
  }

  /// htmx: grant or revoke one right of a role; answers with the row of the matrix.
  void toggleRight(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOfChange(req, res, adminScope);
    if (page is null)
      return;
    auto t = page.identity.tenantId;
    auto id = req.form.get("role", "");
    auto scope_ = req.form.get("scope", "");
    int status;
    auto refused = attempt(page, status, () {
      auto role = ports.roles.get(t, id);
      if (role.isNull)
        throw new OperationError(404, "NotFound", id);
      role.scopes = role.scopes.canFind(scope_) ? role.scopes.filter!(s => s != scope_).array : role.scopes ~ scope_;
      auto r = ports.roles.update(role, page.identity.userId);
      if (!r.isSuccess)
        throw new OperationError(httpStatusOf(r), "Rejected", r.message);
      recorded(page, "PATCH", "Roles " ~ id ~ " " ~ scope_);
    });
    if (refused.length)
      res.headers["HX-Trigger"] = asciiJson(Json.emptyObject.set("agentry-error", refused));
    auto role = ports.roles.get(t, id);
    if (role.isNull)
      return res.writeBody("", 200, "text/html; charset=UTF-8");
    res.render!("rights_row.dt", page, role);
  }

  /// Built-in roles cannot be changed, but copied.
  void copyRole(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOfChange(req, res, adminScope);
    if (page is null)
      return;
    auto id = req.params["id"];
    auto wanted = req.form.get("id", "").strip;
    int status;
    auto refused = attempt(page, status, () {
      auto source = ports.roles.get(page.identity.tenantId, id);
      if (source.isNull)
        throw new OperationError(404, "NotFound", id);
      Role copy;
      copy.tenantId = page.identity.tenantId;
      if (wanted.length)
        copy.id = RoleId(wanted);
      copy.name = wanted;
      copy.description = source.description;
      copy.scopes = source.scopes.dup;
      auto r = ports.roles.create(copy, page.identity.userId);
      if (!r.isSuccess)
        throw new OperationError(httpStatusOf(r), "Rejected", r.message);
      recorded(page, "POST", "Roles " ~ wanted);
    });
    if (refused.length)
      return back(req, res, page.objectUrl("roles", id), "danger", refused);
    back(req, res, page.objectUrl("roles", wanted), "success", page.t("created"));
  }

  // ── profile, search, monitoring ───────────────────────────────────────

  void profile(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    if (page.identity.user.isNull)
      return problem(res, page, 404, "objectGone");
    showProfile(res, page, page.identity.user.displayName, page.identity.user.email, page.identity.user.language);
  }

  protected void showProfile(HTTPServerResponse res, WebPage page, string name, string email, string language) @trusted {
    page.title = page.t("profile");
    res.render!("profile.dt", page, name, email, language);
  }

  void saveProfile(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOfChange(req, res);
    if (page is null)
      return;
    if (page.identity.user.isNull)
      return problem(res, page, 404, "objectGone");
    auto name = req.form.get("displayName", "").strip;
    auto email = req.form.get("email", "").strip;
    auto language = req.form.get("language", page.lang);
    auto r = ports.access.updateProfile(page.identity.tenantId, page.identity.user.id.value, name, email, language);
    if (!r.isSuccess) {
      page.flashKind = "danger";
      page.flash = page.t("fail_400") ~ ": " ~ r.message;
      res.statusCode = httpStatusOf(r);
      return showProfile(res, page, name, email, language);
    }
    setCookie(req, res, languageCookie, language, 365 * 86_400);
    back(req, res, base ~ "/profile", "success", webText(language, "saved"));
  }

  void search(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    auto query = req.query.get("q", "").strip;
    page.title = page.t("search");
    auto hits = ports.search.search(page.identity.tenantId, query, 100, page.identity.scopes)
      .filter!(h => page.targetUrl(h.type, h.id).length > 0).array;
    res.render!("search.dt", page, query, hits);
  }

  void monitoring(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res);
    if (page is null || !allowed(res, page, adminScope))
      return;
    if (!page.isProvider) // the log spans all tenants
      return problem(res, page, 403, "error_Forbidden");
    page.title = page.t("c_monitoring");
    page.active = "monitoring";
    page.help = "chelp_monitoring";
    auto areas = metrics.areas;
    auto started = page.iso(metrics.startedAt);
    auto entries = log.recent;
    res.render!("monitoring.dt", page, areas, started, entries);
  }

  // ── right sidebar ─────────────────────────────────────────────────────

  void notifications(HTTPServerRequest req, HTTPServerResponse res) {
    if (auto page = pageOf(req, res))
      showNotifications(res, page);
  }

  void readNotifications(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOfChange(req, res);
    if (page is null)
      return;
    ports.notifications.markRead(page.identity.tenantId, page.user, page.identity.scopes, null);
    showNotifications(res, page);
  }

  protected void showNotifications(HTTPServerResponse res, WebPage page) @trusted {
    auto all = ports.notifications.list(page.identity.tenantId, page.user, page.identity.scopes);
    auto user = page.user;
    auto unread = all.count!(n => !n.readBy.canFind(user));
    auto items = all[0 .. min(8, all.length)];
    res.render!("panel_notifications.dt", page, items, unread);
  }
}

///
unittest {
  mixin(ShowTest!("asciiJson"));

  auto j = Json.emptyObject.set("agentry-error", "Rolle „Prüfer“ 😀 ロール");
  auto text = asciiJson(j);
  assert(text.all!(c => c < 0x80) && parseJsonString(text) == j);
}
