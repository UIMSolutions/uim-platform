/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The web console: server-side rendered pages (views/*.dt) with tabler.io and
/// htmx. The left sidebar holds the navigation, the right one the context
/// (caller, rights, notifications, help); both can be collapsed.
///
///   GET  {base}                          overview, POST {base}/seed
///   GET  {base}/o/:key[?q=&status=&page=]  list of a resource (htmx: only the table)
///   GET  {base}/o/:key/new, POST {base}/o/:key
///   GET  {base}/o/:key/:id, POST {base}/o/:key/:id
///   POST {base}/o/:key/:id/delete | {base}/o/:key/:id/action/:index
///   GET  {base}/files[?folder=], POST {base}/files, GET {base}/files/:id/download
///   GET  {base}/rights, POST {base}/rights/toggle, POST {base}/roles/:id/copy
///   GET  {base}/search?q=, {base}/monitoring, {base}/panel/notifications
///   POST {base}/logs/purge
///
/// Reads and changes go through the same ODataEngine as REST and OData:
/// validation, scopes, audit entries and messages are identical.
module uim.platform.service_manager.presentation.web.console;

import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, render;
import uim.platform.service_manager;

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

/// A property as text ("" for null).
private string valueText(Json row, string property) {
  if (property !in row)
    return "";
  auto v = row[property];
  if (v.type == Json.Type.null_ || v.type == Json.Type.undefined)
    return "";
  return v.type == Json.Type.string ? v.get!string : v.toString;
}

class WebConsoleController : WebSessionController {
  protected ODataEngine engine;
  protected RequestMetrics metrics;
  protected RecentLog log;

  this(ODataEngine engine, ServiceManagerPorts ports, ServiceManagerConfig config, SecuritySetup security,
    RequestMetrics metrics, RecentLog log, string fioriUrl) {
    super(ports, config, security, fioriUrl);
    this.engine = engine;
    this.metrics = metrics;
    this.log = log;
  }

  override void registerRoutes(URLRouter router) {
    super.registerRoutes(router);
    router.get(base, &overview);
    router.get(base ~ "/", &overview);
    router.post(base ~ "/seed", &seed);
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
    router.post(base ~ "/logs/purge", &purgeLogs);
    router.get(base ~ "/search", &search);
    router.get(base ~ "/monitoring", &monitoring);
    router.get(base ~ "/panel/notifications", &notifications);
    router.get(base ~ "/*", &unknown);
  }

  void unknown(HTTPServerRequest req, HTTPServerResponse res) {
    if (auto page = pageOf(req, res))
      problem(res, page, 404, "c_noPage");
  }

  /// Run a change. Returns the message for the user if it is refused, else "".
  protected string attempt(WebPage page, ref int status, scope void delegate() @safe action) {
    try {
      action();
      return "";
    } catch (EntitySetException e) {
      status = e.status;
      return e.msg;
    } catch (ServiceManagerException e) {
      status = statusOf(e.kind);
      return localizedMessage(e);
    } catch (Exception e) {
      logServiceEvent("error", "unhandled console error", Json(["error": Json(e.msg)]));
      status = 500;
      return page.t("fail_500");
    }
  }

  /// All rows of an entity set matching the options (every page of the engine).
  protected Json[] rowsOf(WebPage page, string set, string[string] options = null) {
    Json[] rows;
    size_t skip;
    do {
      if (skip > 0)
        options["$skip"] = skip.to!string;
      auto part = engine.query(page.context, set, options);
      rows ~= part.rows;
      skip = part.nextSkip;
    }
    while (skip > 0);
    return rows;
  }

  // ── overview ──────────────────────────────────────────────────────────

  void overview(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res);
    if (page is null || !allowed(res, page, readScope))
      return;
    page.title = page.t("nav_overview");
    page.active = "overview";
    page.help = "chelp_overview";
    auto s = ports.statistics.compute(page.tenantId);
    auto usage = ports.files.usage(page.tenantId, page.caller);

    KpiView total(string key, size_t count, string sub) {
      return KpiView(page.t("nav_" ~ key), count.to!string, sub, uiResource(key).icon, page.listUrl(key), "bg-primary-lt");
    }

    auto totals = [
      total("instances", s.instances, page.t("kpi_ready", s.readyInstances.to!string)),
      total("bindings", s.bindings, ""),
      total("offerings", s.offerings, page.t("kpi_available", s.availableOfferings.to!string)),
      total("brokers", s.brokers, page.t("kpi_active", s.activeBrokers.to!string)),
      total("platforms", s.platforms, page.t("kpi_active", s.activePlatforms.to!string)),
      total("plans", s.plans, ""), total("labels", s.labels, ""),
      total("files", usage.files, page.size(usage.bytes)),
    ];

    KpiView state(string label, size_t count, string key, string status, string css) {
      return KpiView(page.t(label), count.to!string, "", uiResource(key).icon,
        page.listUrl(key) ~ (status.length ? "?status=" ~ status : ""), count ? css : "bg-secondary-lt");
    }

    auto states = [
      state("kpi_pendingInstances", s.pendingInstances, "instances", "", "bg-blue-lt"),
      state("kpi_failedInstances", s.failedInstances, "instances", "failed", "bg-red-lt"),
      state("kpi_runningOperations", s.runningOperations, "operations", "inProgress", "bg-blue-lt"),
      state("kpi_failedOperations", s.failedOperations, "operations", "failed", "bg-red-lt"),
      state("kpi_failedBrokers", s.failedBrokers, "brokers", "registrationFailed", "bg-red-lt"),
    ];

    QuotaView quota(string key, long used, long limit) {
      auto text = key == "files" ? page.size(used) ~ " / " ~ (limit > 0 ? page.size(limit) : "∞")
        : used.to!string ~ " / " ~ (limit > 0 ? limit.to!string : "∞");
      return QuotaView(page.t("nav_" ~ key), text, page.listUrl(key), used, limit);
    }

    auto quotas = [
      quota("instances", s.instances, s.instanceQuota), quota("bindings", s.bindings, s.bindingQuota),
      quota("files", usage.bytes, usage.limitBytes)
    ];
    auto seedable = page.can(adminScope) && s.platforms == 0 && s.brokers == 0;
    res.render!("overview.dt", page, totals, states, quotas, seedable);
  }

  void seed(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOfChange(req, res, adminScope);
    if (page is null)
      return;
    int status;
    auto refused = attempt(page, status, () { engine.invoke(page.context, "SeedDemoData", Json.emptyObject); });
    back(req, res, base, refused.length ? "danger" : "success", refused.length ? refused : page.t("created"));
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
    page.help = "chelp_" ~ r.key;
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
    if (!r.filterValues.canFind(status))
      status = "";
    auto number = max(1, numberOf(req.query.get("page", "1")));

    ODataPage read(size_t wanted) {
      string[string] options = [
        "$orderby": r.order ~ (r.descending ? " desc" : ""), "$top": rowsPerPage.to!string,
        "$skip": ((wanted - 1) * rowsPerPage).to!string
      ];
      if (query.length)
        options["$search"] = query;
      if (status.length)
        options["$filter"] = r.filter ~ " eq '" ~ status ~ "'";
      return engine.query(page.context, r.set, options);
    }

    auto found = read(number);
    auto total = found.total;
    auto pages = max(1, (total + rowsPerPage - 1) / rowsPerPage);
    if (number > pages) {
      number = pages;
      found = read(number);
    }
    auto items = found.rows.map!(row => RowView(page.objectUrl(r.key, valueText(row, "id")), cellsOf(page, r.columns, row))).array;
    auto headers = r.columns.map!(c => page.t(c.label)).array;
    auto self = page.listUrl(r.key);
    auto filter = "?q=" ~ page.url(query) ~ "&status=" ~ page.url(status);
    auto createLabel = r.create.length && page.can(r.writeScope) ? page.t(r.create) : "";
    auto statuses = r.filterValues;
    auto statusLabel = r.filterLabel;
    auto purgeable = r.key == "audit";
    if (wantsPart(req))
      res.render!("list_table.dt", page, headers, items, total, number, pages, self, filter);
    else
      res.render!("list.dt", page, headers, items, total, number, pages, self, filter, query, status, statuses, statusLabel,
        createLabel, purgeable);
  }

  protected static size_t numberOf(string text) {
    try
      return min(text.to!uint, 1_000_000);
    catch (Exception)
      return 1;
  }

  protected CellView[] cellsOf(WebPage page, const UiColumn[] columns, Json row) {
    return columns.map!(c => cellOf(page, c, row)).array;
  }

  protected CellView cellOf(WebPage page, const UiColumn c, Json row) {
    CellView cell;
    auto text = valueText(row, c.name);
    cell.text = text;
    if (c.sub.length)
      cell.sub = valueText(row, c.sub);
    switch (c.type) {
    case "status":
      cell.kind = "badge";
      cell.text = page.enumText(text);
      cell.css = WebPage.statusColor(text);
      break;
    case "enum":
      cell.text = page.enumText(text, c.prefix);
      break;
    case "bool":
      cell.kind = "bool";
      cell.flag = text == "true";
      cell.text = page.t(cell.flag ? "yes" : "no");
      break;
    case "time", "secret":
      cell.kind = c.type;
      break;
    case "link":
      cell.kind = "link";
      if (text.length && page.sees(*uiResource(c.target)))
        cell.href = page.objectUrl(c.target, valueText(row, c.second));
      break;
    case "resource": // labels and operations refer to any resource
      cell.kind = "link";
      auto type = valueText(row, c.second);
      auto target = uiResources.find!(r => r.resourceType == type);
      if (text.length && target.length)
        cell.href = page.objectUrl(target[0].key, text);
      cell.sub = text;
      cell.text = page.enumText(type);
      break;
    case "texts":
      cell.kind = "badges";
      cell.texts = textsOf(row, c.name);
      break;
    case "scopes":
      cell.kind = "badges";
      cell.texts = textsOf(row, c.name).map!(s => page.t("scope_" ~ s)).array;
      break;
    case "of":
      auto limit = valueText(row, c.second);
      cell.text = text ~ " / " ~ (limit.length && limit != "0" ? limit : "∞");
      break;
    case "bytes":
      cell.text = page.size(longField(row, c.name));
      break;
    default:
      break;
    }
    return cell;
  }

  void newObject(HTTPServerRequest req, HTTPServerResponse res) @trusted {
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
      if (f.name in req.query && f.type != "password") // e.g. the instance in links of its page
        values[f.name] = req.query[f.name];
      else if (f.value.length)
        values[f.name] = f.value;
    showObject(res, page, *r, "", values, Json.emptyObject);
  }

  void show(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    auto r = resourceOf(req, res, page);
    if (r is null)
      return;
    auto id = req.params["id"];
    auto row = storedRow(res, page, *r, id);
    if (row.isObject)
      showObject(res, page, *r, id, row, row);
  }

  /// The object, or an answer (404) and Json(null).
  protected Json storedRow(HTTPServerResponse res, WebPage page, const UiResource r, string id) {
    Json row = Json(null);
    int status;
    if (attempt(page, status, () { row = engine.read(page.context, r.set, id); }).length)
      problem(res, page, status == 404 ? 404 : 403, status == 404 ? "objectGone" : "error_Forbidden");
    return row;
  }

  /// The page of a new (id empty) or stored object. values: the entity, after
  /// a refused change overlaid with what the user entered.
  protected void showObject(HTTPServerResponse res, WebPage page, const UiResource r, string id, Json values, Json stored) @trusted {
    auto creating = id.length == 0;
    auto status = valueText(stored, "status");
    auto editable = page.can(r.writeScope) && (creating || !r.noEdit);

    FieldView[] fields;
    foreach (f; r.fields)
      if (creating || !f.createOnly || f.type != "password")
        fields ~= fieldOf(page, f, values, stored, creating, editable);

    FactView[] facts;
    UiAction[] actions;
    int[] actionIndex;
    RelatedView[] related;
    if (!creating) {
      auto columns = r.columns.filter!(c => !r.fields.any!(f => f.name == c.name || f.name == c.second)).array ~ r.facts;
      foreach (c; [
          UiColumn("id", "colId"), UiColumn("createdBy", "colCreatedBy"), UiColumn("createdAt", "colCreated", "time"),
          UiColumn("updatedBy", "colChangedBy"), UiColumn("updatedAt", "colChanged", "time")
        ])
        if (!columns.any!(x => x.name == c.name) && !r.fields.any!(f => f.name == c.name))
          columns ~= c;
      foreach (c; columns) {
        auto cell = cellOf(page, c, stored);
        if (cell.text.length || cell.texts.length)
          facts ~= FactView(page.t(c.label), cell);
      }
      foreach (i, a; r.actions)
        if ((a.when.length == 0 || a.when.canFind(status)) && (a.onlyIf.length == 0 || a.onlyIf.any!(p => boolOf(stored, p)))
          && page.can(engine.model.findAction(a.name).scope_)) {
          actions ~= UiAction(a.name, a.label, a.icon, a.parameter, null, null, a.succeeded, a.confirm, a.asksReason);
          actionIndex ~= cast(int) i;
        }
      foreach (part; r.related)
        related ~= relatedOf(page, r, part, id);
    }

    auto title = valueText(stored, r.title);
    page.title = creating ? page.t(r.create) : title.length ? title : page.t("one_" ~ r.key);
    if (r.key == "operations" && !creating && title.length == 0)
      page.title = page.enumText(valueText(stored, "type"), "op_");
    auto kind = page.t("one_" ~ r.key);
    auto key = r.key;
    auto self = creating ? page.listUrl(r.key) : page.objectUrl(r.key, id);
    auto listUrl = page.listUrl(r.key);
    auto removable = !creating && !r.noDelete && page.can(r.writeScope) && !(r.locked.length && boolOf(stored, r.locked));
    auto removeLabel = page.t(r.remove);
    auto confirmDelete = page.t(r.confirmDelete);
    string[] scopes;
    if (key == "users" && !creating)
      scopes = textsOf(stored, "scopes");
    UserAccount[] members;
    if (key == "roles" && !creating)
      members = ports.users.listUsers(page.tenantId).filter!(u => u.hasRole(id)).array;
    res.render!("object.dt", page, key, id, kind, creating, editable, status, fields, facts, actions, actionIndex, related, self,
      listUrl, removable, removeLabel, confirmDelete, scopes, members);
  }

  /// Objects that refer to the shown one, newest first.
  protected RelatedView relatedOf(WebPage page, const UiResource r, const UiRelated part, string id) {
    auto other = uiResource(part.key);
    RelatedView view;
    view.title = page.t("nav_" ~ part.key);
    foreach (row; rowsOf(page, other.set, [
        "$filter": part.property ~ " eq '" ~ id.replace("'", "''") ~ "'", "$orderby": "createdAt desc"
      ])) {
      auto title = valueText(row, other.title);
      if (part.key == "labels")
        title ~= " = " ~ valueText(row, "value");
      else if (part.key == "operations")
        title = page.enumText(valueText(row, "type"), "op_") ~ (title.length ? " · " ~ title : "");
      else if (part.key == "files")
        title = valueText(row, "path");
      view.rows ~= RelatedRow(page.objectUrl(part.key, valueText(row, "id")), title, valueText(row, "status"));
    }
    if (part.create && page.can(other.writeScope)) {
      auto target = part.key == "files" ? page.listUrl(part.key) : page.listUrl(part.key) ~ "/new";
      view.createUrl = target ~ "?" ~ part.property ~ "=" ~ page.url(id) ~ (part.key == "labels"
          ? "&resourceType=" ~ page.url(r.resourceType) : "");
      view.createLabel = page.t(part.key == "files" ? "c_upload" : other.create);
    }
    return view;
  }

  protected FieldView fieldOf(WebPage page, const UiField f, Json values, Json stored, bool creating, bool editable) {
    FieldView v;
    v.name = f.name;
    v.label = page.t(f.label);
    v.type = f.type == "refs" ? "multi" : f.type == "ref" ? "select" : f.type;
    v.value = f.type == "password" ? "" : valueText(values, f.name);
    v.hint = f.name == "password" && creating ? page.t("passwordRules", config.policy.minPasswordLength.to!string) : page.t(f.hint);
    v.required = f.required && (creating || !f.optionalOnEdit);
    v.disabled = !editable || (f.createOnly && !creating);

    auto chosen = f.name in values && values[f.name].type == Json.Type.array ? textsOf(values, f.name) : [v.value];
    foreach (o; f.options)
      v.options ~= OptionView(o, page.enumText(o, f.prefix), chosen.canFind(o));
    if (f.source.length) {
      if (f.type == "ref" && (!f.required || creating))
        v.options ~= OptionView("", "–", v.value.length == 0);
      foreach (row; rowsOf(page, uiResource(f.source).set, ["$orderby": f.sourceGroup.length ? f.sourceGroup ~ ",name" : "name"])) {
        auto id = valueText(row, "id");
        if (!creating && f.sameAs.length && valueText(row, f.sameAs) != valueText(stored, f.sameAs))
          continue;
        auto name = valueText(row, "name");
        if (f.sourceGroup.length)
          name = valueText(row, f.sourceGroup) ~ " · " ~ name;
        v.options ~= OptionView(id, name.length ? name : id, chosen.canFind(id));
      }
    }
    return v;
  }

  /// The fields of a posted form as payload; stored (null for a new object):
  /// only changed values are sent.
  protected static Json payloadOf(HTTPServerRequest req, const UiResource r, Json stored) @trusted {
    auto creating = !stored.isObject;
    auto body = Json.emptyObject;
    foreach (f; r.fields) {
      if (f.createOnly && !creating)
        continue;
      auto text = req.form.get(f.name, "");
      Json value;
      switch (f.type) {
      case "bool":
        value = Json(text == "on");
        break;
      case "multi", "refs":
        value = textsJson(req.form.getAll(f.name).filter!(v => v.length > 0).array);
        break;
      case "number":
        try
          value = Json(text.strip.length ? text.strip.to!long : 0);
        catch (ConvException)
          value = Json(text); // refused by the engine
        break;
      case "password":
        if (text.length == 0)
          continue;
        value = Json(text);
        break;
      case "area", "code":
        value = Json(text.replace("\r\n", "\n"));
        break;
      default:
        value = Json(text.strip);
        break;
      }
      if (creating ? value.type != Json.Type.string || value.get!string.length > 0
        : f.type == "password" || value.toString != stored[f.name].toString && !(value == Json("") && valueText(stored, f.name).length == 0))
        body[f.name] = value;
    }
    return body;
  }

  void create(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    auto r = resourceOf(req, res, page);
    if (r is null || !allowed(res, page, r.writeScope))
      return;
    if (!csrfMatches(req))
      return problem(res, page, 403, "c_csrf");
    if (r.create.length == 0)
      return problem(res, page, 404, "c_noPage");
    auto body = payloadOf(req, *r, Json(null));
    string id;
    int status;
    auto refused = attempt(page, status, () { id = valueText(engine.create(page.context, r.set, body), "id"); });
    if (refused.length)
      return showRefused(res, page, *r, "", body, Json.emptyObject, status, refused);
    back(req, res, page.objectUrl(r.key, id), "success", page.t("created"));
  }

  /// Show the form again with the entered values.
  protected void showRefused(HTTPServerResponse res, WebPage page, const UiResource r, string id, Json values, Json stored,
    int status, string message) {
    page.flashKind = "danger";
    page.flash = message;
    res.statusCode = status;
    showObject(res, page, r, id, values, stored);
  }

  /// Page, resource and id of a change of an object; false: answered.
  protected bool changeOf(HTTPServerRequest req, HTTPServerResponse res, out WebPage page, out const(UiResource)* r) {
    page = pageOfChange(req, res);
    if (page is null)
      return false;
    r = resourceOf(req, res, page);
    return r !is null;
  }

  void save(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    WebPage page;
    const(UiResource)* r;
    if (!changeOf(req, res, page, r) || !allowed(res, page, r.writeScope))
      return;
    if (r.noEdit)
      return problem(res, page, 404, "c_noPage");
    auto id = req.params["id"];
    auto stored = storedRow(res, page, *r, id);
    if (!stored.isObject)
      return;
    auto body = payloadOf(req, *r, stored);
    int status;
    auto refused = body.length == 0 ? "" : attempt(page, status, () { engine.update(page.context, r.set, id, body); });
    if (refused.length) {
      auto values = stored.clone;
      foreach (string name, value; body)
        values[name] = value;
      return showRefused(res, page, *r, id, values, stored, status, refused);
    }
    back(req, res, page.objectUrl(r.key, id), "success", page.t("saved"));
  }

  void remove(HTTPServerRequest req, HTTPServerResponse res) {
    WebPage page;
    const(UiResource)* r;
    if (!changeOf(req, res, page, r) || !allowed(res, page, r.writeScope))
      return;
    auto id = req.params["id"];
    int status;
    auto refused = attempt(page, status, () { engine.remove(page.context, r.set, id); });
    if (refused.length)
      return back(req, res, page.objectUrl(r.key, id), "danger", refused);
    back(req, res, page.listUrl(r.key), "success", page.t("deleted"));
  }

  void run(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    WebPage page;
    const(UiResource)* r;
    if (!changeOf(req, res, page, r))
      return;
    auto index = numberOf(req.params["index"]);
    if (index >= r.actions.length || req.params["index"] != index.to!string)
      return problem(res, page, 404, "c_noPage");
    auto a = r.actions[index];
    if (!allowed(res, page, engine.model.findAction(a.name).scope_))
      return;
    auto id = req.params["id"];
    auto parameters = Json([a.parameter: Json(id)]);
    if (a.succeeded.length)
      parameters["succeeded"] = a.succeeded == "true";
    if (a.asksReason)
      parameters["errorMessage"] = req.form.get("errorMessage", "").strip;
    int status;
    Json result;
    auto refused = attempt(page, status, () { result = engine.invoke(page.context, a.name, parameters); });
    auto target = page.objectUrl(r.key, id);
    if (refused.length)
      return back(req, res, target, "danger", refused);
    if (a.name == "SyncBrokerCatalog")
      return boolOf(result, "succeeded") ? back(req, res, target, "success", page.t("synced", valueText(result, "offeringsCreated"),
          valueText(result, "offeringsUpdated"), valueText(result, "offeringsRemoved"))) : back(req, res, target, "danger",
        valueText(result, "error"));
    back(req, res, target, "success", page.t("saved"));
  }

  void purgeLogs(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOfChange(req, res, adminScope);
    if (page is null)
      return;
    int status;
    Json result;
    auto refused = attempt(page, status, () { result = engine.invoke(page.context, "PurgeLogs", Json.emptyObject); });
    back(req, res, page.listUrl("audit"), refused.length ? "danger" : "success", refused.length ? refused
        : page.t("purged", valueText(result, "entries")));
  }

  // ── file storage ──────────────────────────────────────────────────────

  void files(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res);
    if (page is null || !allowed(res, page, readScope))
      return;
    page.title = page.t("nav_files");
    page.active = "files";
    page.help = "chelp_files";
    auto folder = normalizeFolder(req.query.get("folder", ""));
    auto instance = req.query.get("instanceId", ""); // chosen in the upload form
    auto all = ports.files.list(page.tenantId, page.caller);
    auto folders = all.map!(f => f.folder).filter!(f => f.length > 0).array.sort.uniq.array;
    // a folder includes its subfolders
    auto items = all.filter!(f => folder.length == 0 || f.folder == folder || f.folder.startsWith(folder ~ "/"))
      .array.sort!((a, b) => a.path.toLower < b.path.toLower).array;
    string[string] names;
    foreach (i; ports.instances.listInstances(page.tenantId))
      names[i.id.value] = i.name;
    auto known = names.keys;
    auto usage = ports.files.usage(page.tenantId, page.caller);
    auto maxBytes = ports.files.maxFileBytes;
    if (wantsPart(req))
      res.render!("files_table.dt", page, items, names, known);
    else
      res.render!("files.dt", page, items, names, known, folders, folder, usage, maxBytes, instance);
  }

  void upload(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOfChange(req, res, writeScope);
    if (page is null)
      return;
    StoredFile f;
    int status;
    auto refused = attempt(page, status, () {
      f = ports.files.upload(readUpload(req, page.tenantId, page.caller, ports.files.maxFileBytes));
    });
    if (refused.length)
      return back(req, res, base ~ "/files", "danger", refused);
    back(req, res, base ~ "/files" ~ (f.folder.length ? "?folder=" ~ page.url(f.folder) : ""), "success", page.t("c_stored", f.name));
  }

  void download(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOf(req, res);
    if (page is null || !allowed(res, page, readScope))
      return;
    auto id = StoredFileId(req.params["id"]);
    immutable(ubyte)[] bytes;
    int status;
    if (attempt(page, status, () { bytes = ports.files.content(page.tenantId, id, page.caller); }).length)
      return problem(res, page, 404, "objectGone");
    writeAttachment(res, ports.files.get(page.tenantId, id, page.caller), bytes);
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
    auto roles = ports.roles.list(page.tenantId, page.caller)
      .sort!((a, b) => a.builtIn != b.builtIn ? a.builtIn : a.name.toLower < b.name.toLower, SwapStrategy.stable).array;
    auto users = ports.users.listUsers(page.tenantId).sort!((a, b) => a.id.value < b.id.value).array;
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
    auto id = RoleId(req.form.get("role", ""));
    auto scope_ = req.form.get("scope", "");
    int status;
    auto refused = attempt(page, status, () {
      auto role = ports.roles.get(page.tenantId, id, page.caller);
      auto scopes = role.grants(scope_) ? role.scopes.filter!(s => s != scope_).array : role.scopes ~ scope_;
      engine.update(page.context, "Roles", id.value, Json(["scopes": textsJson(scopes)]));
    });
    if (refused.length)
      res.headers["HX-Trigger"] = asciiJson(Json(["console-error": Json(refused)]));
    Role role;
    if (attempt(page, status, () { role = ports.roles.get(page.tenantId, id, page.caller); }).length)
      return res.writeBody("", 200, "text/html; charset=UTF-8");
    res.render!("rights_row.dt", page, role);
  }

  /// A new role with the rights of another one.
  void copyRole(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOfChange(req, res, adminScope);
    if (page is null)
      return;
    auto id = req.params["id"];
    auto wanted = req.form.get("id", "").strip;
    int status;
    auto refused = attempt(page, status, () {
      auto source = ports.roles.get(page.tenantId, RoleId(id), page.caller);
      engine.create(page.context, "Roles", Json([
          "id": Json(wanted), "name": Json(wanted), "description": Json(source.description), "scopes": textsJson(source.scopes)
        ]));
    });
    if (refused.length)
      return back(req, res, page.objectUrl("roles", id), "danger", refused);
    back(req, res, page.objectUrl("roles", wanted), "success", page.t("created"));
  }

  // ── search, monitoring, right sidebar ─────────────────────────────────

  void search(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res);
    if (page is null || !allowed(res, page, readScope))
      return;
    auto query = req.query.get("q", "").strip;
    page.title = page.t("search");
    auto hits = ports.search.search(page.tenantId, query, maxSearchHits, page.caller)
      .filter!(h => page.typeUrl(h.type, h.id).length > 0).array;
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

  void notifications(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res);
    if (page is null || !allowed(res, page, readScope))
      return;
    auto all = ports.notifications.list(page.tenantId, page.caller, page.lang);
    auto items = all[0 .. min(12, all.length)];
    res.render!("panel_notifications.dt", page, items);
  }
}

///
unittest {
  auto j = Json(["console-error": Json("Rolle „Prüfer“ 😀 ロール")]);
  auto text = asciiJson(j);
  assert(text.all!(c => c < 0x80) && parseJsonString(text) == j);
}
