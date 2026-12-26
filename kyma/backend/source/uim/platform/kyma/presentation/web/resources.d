/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Lists, forms and actions of all resources of the ResourceRegistry:
///
///   GET  {base}/o/:path[?q=&status=&page=]   list (htmx: only the table)
///   GET  {base}/o/:path/new[?<parent>=id]    POST {base}/o/:path
///   GET  {base}/o/:path/:id                  POST {base}/o/:path/:id
///   POST {base}/o/:path/:id/delete           POST {base}/o/:path/:id/action/:name
module uim.platform.kyma.presentation.web.resources;

import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class ResourcePages : WebController {
  this(WebContext context) {
    super(context);
  }

  override void registerRoutes(URLRouter router) {
    auto path = base ~ "/o/:path";
    router.get(path, &list);
    router.post(path, &create);
    router.get(path ~ "/new", &newObject);
    router.get(path ~ "/:id", &show);
    router.post(path ~ "/:id", &save);
    router.post(path ~ "/:id/delete", &remove);
    router.post(path ~ "/:id/action/:name", &invoke);
  }

  /// The adapter of the path; null if unknown, then the answer is written.
  protected IResourceAdapter adapterOf(HTTPServerRequest req, HTTPServerResponse res, WebPage page) {
    auto ui = uiResource(req.params["path"]);
    auto adapter = ui is null ? null : context.registry.byPath(ui.path);
    if (adapter is null) {
      problem(res, page, 404, "noPage");
      return null;
    }
    page.active = ui.path;
    page.help = "help_" ~ ui.group;
    return adapter;
  }

  // ── lists ─────────────────────────────────────────────────────────────

  void list(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    auto adapter = adapterOf(req, res, page);
    if (adapter is null)
      return;
    auto ui = uiResource(adapter.path);
    page.title = page.t(ui.label);
    auto columns = adapter.columns.map!(c => c.field).filter!(f => f != "id").array;

    ListView view;
    view.self = page.listUrl(adapter.path);
    view.headers = columns.map!(c => page.fieldLabel(c == "name" ? "field_name" : fieldKey(ui.path, c))).array;
    auto names = parentNames(page);
    foreach (row; adapter.list(page.identity.tenantId))
      view.rows ~= RowView(page.objectUrl(ui.path, fieldString(row, "id")),
        columns.map!(c => cellOf(page, adapter, row, c, names)).array, fieldString(row, "status"));
    if (page.can(adapter.writeScope))
      view.createLabel = page.t("createTitle", page.typeText(ui.type));
    showList(req, res, page, view);
  }

  /// Ids of environments and namespaces → names, for reference columns.
  protected string[string] parentNames(WebPage page) {
    string[string] names;
    foreach (path; ["environments", "namespaces"])
      foreach (row; context.registry.byPath(path).list(page.identity.tenantId))
        names[fieldString(row, "id")] = fieldString(row, "name");
    return names;
  }

  protected CellView cellOf(WebPage page, IResourceAdapter adapter, Json row, string field, string[string] names) {
    auto value = member(row, field);
    auto text = jsonText(value);
    if (field == "status")
      return badge(page, text);
    if (auto parent = context.registry.byParentField(field))
      return text.length == 0 ? CellView() : CellView("link", names.get(text, text), href: page.objectUrl(parent.path, text));
    foreach (f; adapter.fields)
      if (f.name == field)
        switch (f.kind) {
        case ValueKind.boolean:
          return yesNo(page, jsonBool(value));
        case ValueKind.dateTime:
          return CellView("time", text);
        case ValueKind.enumeration:
          return CellView("text", page.enumText(text));
        case ValueKind.textList:
          return CellView("badges", texts: jsonStrings(value));
        default:
          break;
        }
    return CellView("text", text);
  }

  // ── object page ───────────────────────────────────────────────────────

  void newObject(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    auto adapter = adapterOf(req, res, page);
    if (adapter is null || !allowed(res, page, page.can(adapter.writeScope)))
      return;
    auto values = adapter.defaults;
    foreach (field, sample; uiResource(adapter.path).samples)
      values[field] = sample;
    if (adapter.parentField.length > 0) // from the page of the parent
      values[adapter.parentField] = req.query.get(adapter.parentField, "");
    showResource(res, page, adapter, "", values);
  }

  void show(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    auto adapter = adapterOf(req, res, page);
    if (adapter is null)
      return;
    auto id = req.params["id"];
    auto row = adapter.get(page.identity.tenantId, id);
    if (row.type == Json.Type.null_)
      return problem(res, page, 404, "objectGone");
    showResource(res, page, adapter, id, row);
  }

  /// A new (id empty) or stored resource. values: the entity, after a refused
  /// change overlaid with what the user entered.
  protected void showResource(HTTPServerResponse res, WebPage page, IResourceAdapter adapter, string id, Json values) {
    auto ui = uiResource(adapter.path);
    auto tenant = page.identity.tenantId;
    ObjectView view;
    view.creating = id.length == 0;
    view.kind = page.typeText(ui.type);
    view.listUrl = page.listUrl(ui.path);
    view.listLabel = page.t(ui.label);
    view.self = view.creating ? view.listUrl : page.objectUrl(ui.path, id);
    view.editable = page.can(adapter.writeScope);
    foreach (f; adapter.inputFields) {
      auto field = fieldOf(page, adapter, f, values, view.creating, view.editable);
      if (ui.main.canFind(f.name) || (field.required && field.value.length == 0))
        view.fields ~= field;
      else
        view.moreFields ~= field;
    }
    view.fields.sort!((a, b) => ui.main.countUntil(a.name) < ui.main.countUntil(b.name));

    page.title = page.t("createTitle", view.kind);
    if (!view.creating) {
      auto stored = adapter.get(tenant, id);
      page.title = fieldString(stored, "name");
      view.status = fieldString(stored, "status");
      view.statusText = page.enumText(view.status);
      view.facts = factsOf(page, adapter, stored);
      if (view.editable) {
        view.actions = actionsOf(page, adapter, id, view.status);
        view.confirmDelete = page.t("confirmDelete", view.kind, page.title);
      }
      view.related = relatedTo(page, adapter, id);
      auto manifest = adapter.manifest(tenant, id);
      if (manifest.type == Json.Type.object)
        view.manifest = manifest.toPrettyString;
    }
    showObject(res, page, view);
  }

  /// Everything that is not in the form.
  protected FactView[] factsOf(WebPage page, IResourceAdapter adapter, Json row) {
    FactView[] facts;
    auto names = parentNames(page);
    auto inputs = adapter.inputFields.map!(f => f.name).array ~ [
      "tenantId", "status", "createdBy", "createdAt", "updatedBy", "updatedAt"
    ];
    foreach (f; adapter.fields) {
      if (inputs.canFind(f.name))
        continue;
      auto cell = cellOf(page, adapter, row, f.name, names);
      if (cell.text.length > 0 || cell.texts.length > 0)
        facts ~= FactView(page.fieldLabel(fieldKey(adapter.path, f.name)), cell);
    }
    foreach (when; ["created", "updated"])
      facts ~= FactView(page.t("field_" ~ when ~ "At"),
        CellView("time", fieldString(row, when ~ "At"), fieldString(row, when ~ "By")));
    return facts;
  }

  protected ActionView[] actionsOf(WebPage page, IResourceAdapter adapter, string id, string status) {
    ActionView[] views;
    foreach (a; adapter.actions) {
      auto when = statusesOf(a.name);
      if (when.length > 0 && !when.canFind(status))
        continue;
      ActionView v;
      v.url = page.objectUrl(adapter.path, id) ~ "/action/" ~ a.name;
      v.label = page.t(actionLabel(a.name));
      v.icon = actionIcon(a.name);
      if (a.parameters.length > 0) {
        v.input = a.parameters[0];
        v.inputLabel = page.t("type_" ~ v.input);
      }
      views ~= v;
    }
    return views;
  }

  /// The resources that have this one as parent.
  protected RelatedView[] relatedTo(WebPage page, IResourceAdapter parent, string id) {
    RelatedView[] views;
    foreach (ui; uiResources) {
      auto child = context.registry.byPath(ui.path);
      if (context.registry.byParentField(child.parentField) !is parent)
        continue;
      RelatedView v;
      v.title = page.t(ui.label);
      if (page.can(child.writeScope))
        v.createUrl = page.listUrl(ui.path) ~ "/new?" ~ child.parentField ~ "=" ~ page.url(id);
      foreach (row; child.list(page.identity.tenantId, [child.parentField: id]))
        v.rows ~= RowView(page.objectUrl(ui.path, fieldString(row, "id")),
          [CellView("text", fieldString(row, "name")), badge(page, fieldString(row, "status"))]);
      views ~= v;
    }
    return views;
  }

  // ── form fields ───────────────────────────────────────────────────────

  protected FieldView fieldOf(WebPage page, IResourceAdapter adapter, FieldInfo f, Json values, bool creating, bool editable) {
    auto ui = uiResource(adapter.path);
    FieldView v;
    v.name = f.name;
    v.label = page.fieldLabel(fieldKey(ui.path, f.name));
    v.hint = page.fieldHint(fieldKey(ui.path, f.name));
    v.type = formType(f);
    v.value = formText(f, member(values, f.name));
    v.required = ui.required.canFind(f.name);
    v.disabled = !editable || (!creating && (f.name == adapter.parentField || ui.fixed.canFind(f.name)));
    foreach (o; f.options)
      v.options ~= OptionView(o, page.enumText(o), o == v.value);

    if (f.name == adapter.parentField) {
      v.type = "select";
      v.options = [OptionView("", "–", v.value.length == 0)];
      auto names = parentNames(page);
      foreach (row; context.registry.byParentField(f.name).list(page.identity.tenantId)) {
        auto id = fieldString(row, "id");
        auto within = names.get(fieldString(row, "namespaceId", fieldString(row, "environmentId")), "");
        v.options ~= OptionView(id, fieldString(row, "name") ~ (within.length > 0 ? " · " ~ within : ""), id == v.value);
      }
    }
    return v;
  }

  protected static string formType(FieldInfo f) {
    final switch (f.kind) {
    case ValueKind.boolean:
      return "bool";
    case ValueKind.integer:
      return "number";
    case ValueKind.enumeration:
      return "select";
    case ValueKind.records:
      return f.recordType == "KeyValue" ? "area" : "code";
    case ValueKind.textList, ValueKind.enumList, ValueKind.dateTime:
      return "text";
    case ValueKind.text:
      return f.name == "description" ? "area"
        : f.name.endsWith("Json") || f.name == "sourceCode" || f.name == "dependencies" ? "code" : "text";
    }
  }

  /// The value as the form shows it: labels as lines "key=value", other records as JSON.
  protected static string formText(FieldInfo f, Json value) {
    if (value.type != Json.Type.array)
      return jsonText(value);
    if (f.kind != ValueKind.records)
      return jsonStrings(value).join(", ");
    if (f.recordType == "KeyValue")
      return value.get!(Json[]).map!(p => fieldString(p, "key") ~ "=" ~ fieldString(p, "value")).join("\n");
    return value.length == 0 ? "" : value.toPrettyString;
  }

  /// The posted fields as request payload. Fixed fields are not sent for a change.
  protected static Json payloadOf(HTTPServerRequest req, IResourceAdapter adapter, bool creating) @trusted {
    auto ui = uiResource(adapter.path);
    auto payload = Json.emptyObject;
    foreach (f; adapter.inputFields) {
      if (!creating && (f.name == adapter.parentField || ui.fixed.canFind(f.name)))
        continue;
      if (f.kind == ValueKind.boolean) { // browsers do not send unchecked boxes
        payload[f.name] = posted(req, f.name) == "on";
        continue;
      }
      if (f.name !in req.form)
        continue;
      auto text = posted(req, f.name).replace("\r\n", "\n");
      if (f.kind == ValueKind.records && f.recordType == "KeyValue")
        payload[f.name] = pairsOf(text);
      else if (f.kind == ValueKind.textList)
        payload[f.name] = text.replace("\n", ",");
      else
        payload[f.name] = formType(f) == "code" || formType(f) == "area" ? text : text.strip;
    }
    return payload;
  }

  /// Lines "key=value" → [{key, value}]; the value may contain "=" and ",".
  protected static Json pairsOf(string text) {
    auto pairs = Json.emptyArray;
    foreach (line; text.split("\n")) {
      auto equals = line.indexOf('=');
      auto key = (equals < 0 ? line : line[0 .. equals]).strip;
      if (key.length > 0)
        pairs ~= Json.emptyObject.set("key", key).set("value", equals < 0 ? "" : line[equals + 1 .. $].strip);
    }
    return pairs;
  }

  // ── changes ───────────────────────────────────────────────────────────

  /// Page and adapter of a change; false if the answer has been written.
  protected bool prepare(HTTPServerRequest req, HTTPServerResponse res, out WebPage page, out IResourceAdapter adapter) {
    page = pageOfChange(req, res);
    if (page !is null)
      adapter = adapterOf(req, res, page);
    return adapter !is null && allowed(res, page, page.can(adapter.writeScope));
  }

  void create(HTTPServerRequest req, HTTPServerResponse res) {
    WebPage page;
    IResourceAdapter adapter;
    if (!prepare(req, res, page, adapter))
      return;
    auto payload = payloadOf(req, adapter, true);
    Json made;
    int status;
    auto refused = attempt(page, status, () { made = adapter.create(page.identity, payload); });
    if (refused.length > 0)
      return showRefused(res, page, adapter, "", payload, status, refused);
    back(req, res, page.objectUrl(adapter.path, fieldString(made, "id")), "success",
      page.t("created", fieldString(made, "name")));
  }

  void save(HTTPServerRequest req, HTTPServerResponse res) {
    WebPage page;
    IResourceAdapter adapter;
    if (!prepare(req, res, page, adapter))
      return;
    auto id = req.params["id"];
    auto payload = payloadOf(req, adapter, false);
    int status;
    auto refused = attempt(page, status, () { adapter.update(page.identity, id, payload); });
    if (refused.length > 0) {
      auto stored = adapter.get(page.identity.tenantId, id);
      if (stored.type == Json.Type.null_)
        return problem(res, page, 404, "objectGone");
      return showRefused(res, page, adapter, id, uim.platform.kyma.helpers.json.mergeJson(stored, payload), status, refused);
    }
    back(req, res, page.objectUrl(adapter.path, id), "success", page.t("saved"));
  }

  /// Show the form again with the entered values.
  protected void showRefused(HTTPServerResponse res, WebPage page, IResourceAdapter adapter, string id, Json values,
      int status, string message) {
    page.flashKind = "danger";
    page.flash = message;
    res.statusCode = status;
    showResource(res, page, adapter, id, values);
  }

  void remove(HTTPServerRequest req, HTTPServerResponse res) {
    WebPage page;
    IResourceAdapter adapter;
    if (!prepare(req, res, page, adapter))
      return;
    auto id = req.params["id"];
    auto name = fieldString(adapter.get(page.identity.tenantId, id), "name");
    int status;
    auto refused = attempt(page, status, () { adapter.remove(page.identity, id); });
    if (refused.length > 0)
      return back(req, res, page.objectUrl(adapter.path, id), "danger", refused);
    back(req, res, page.listUrl(adapter.path), "success", page.t("deleted", name));
  }

  void invoke(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    WebPage page;
    IResourceAdapter adapter;
    if (!prepare(req, res, page, adapter))
      return;
    auto id = req.params["id"], name = req.params["name"];
    auto parameters = Json.emptyObject;
    foreach (key, value; req.form.byKeyValue)
      parameters[key] = value.strip;
    Json row;
    int status;
    auto refused = attempt(page, status, () { row = adapter.invoke(page.identity, id, name, parameters); });
    if (refused.length > 0)
      return back(req, res, page.objectUrl(adapter.path, id), "danger", refused);
    back(req, res, page.objectUrl(adapter.path, id), "success",
      page.t("actionDone", fieldString(row, "name"), page.enumText(fieldString(row, "status"))));
  }
}

///
unittest {
  mixin(ShowTest!("ResourcePages forms"));

  auto labels = FieldInfo("labels", ValueKind.records, "", "KeyValue");
  auto pairs = ResourcePages.pairsOf("a=1,2\n\n b = x=y \nflag");
  assert(pairs.length == 3 && pairs[1]["value"].get!string == "x=y");
  assert(ResourcePages.formText(labels, pairs) == "a=1,2\nb=x=y\nflag=");
  auto types = FieldInfo("eventTypes", ValueKind.textList);
  assert(ResourcePages.formText(types, parseJsonString(`["a", "b"]`)) == "a, b");
  assert(ResourcePages.formType(FieldInfo("parametersJson", ValueKind.text)) == "code");
}
