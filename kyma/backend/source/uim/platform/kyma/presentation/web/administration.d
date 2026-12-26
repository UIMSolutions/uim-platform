/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Users, roles, the matrix of rights, and tenants:
///
///   {base}/users, /roles, /tenants: GET list, GET /new, POST create, GET /:id, POST /:id, POST /:id/delete
///   POST {base}/users/:id/password | unlock      POST {base}/roles/:id/copy
///   GET  {base}/rights, POST {base}/rights/toggle (htmx)
///   POST {base}/tenants/:id/suspend | activate
///
/// The use cases check the permissions; users and roles need the built-in login.
module uim.platform.kyma.presentation.web.administration;

import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerRequestDelegate, HTTPServerResponse, render;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class AdministrationPages : WebController {
  this(WebContext context) {
    super(context);
  }

  override void registerRoutes(URLRouter router) {
    if (context.config.authMode == AuthMode.jwt) {
      registerArea(router, "users", &listUsers, &newUser, &createUser, &showUser, &saveUser, &removeUser);
      router.post(base ~ "/users/:id/password", &resetPassword);
      router.post(base ~ "/users/:id/unlock", &unlockUser);
      registerArea(router, "roles", &listRoles, &newRole, &createRole, &showRole, &saveRole, &removeRole);
      router.post(base ~ "/roles/:id/copy", &copyRole);
      router.get(base ~ "/rights", &rights);
      router.post(base ~ "/rights/toggle", &toggleRight);
    }
    registerArea(router, "tenants", &listTenants, &newTenant, &createTenant, &showTenant, &saveTenant, &removeTenant);
    router.post(base ~ "/tenants/:id/suspend", &suspendTenant);
    router.post(base ~ "/tenants/:id/activate", &activateTenant);
  }

  protected void registerArea(URLRouter router, string area, HTTPServerRequestDelegate list, HTTPServerRequestDelegate blank,
      HTTPServerRequestDelegate create, HTTPServerRequestDelegate show, HTTPServerRequestDelegate save,
      HTTPServerRequestDelegate remove) {
    auto path = base ~ "/" ~ area;
    router.get(path, list);
    router.post(path, create);
    router.get(path ~ "/new", blank);
    router.get(path ~ "/:id", show);
    router.post(path ~ "/:id", save);
    router.post(path ~ "/:id/delete", remove);
  }

  /// The page of an area the caller maintains; null if the answer has been written.
  protected WebPage areaPage(HTTPServerRequest req, HTTPServerResponse res, string area, bool change = false) {
    auto page = change ? pageOfChange(req, res) : pageOf(req, res);
    if (page is null || !allowed(res, page, area == "tenants" ? page.maintainsTenants : page.maintainsUsers))
      return null;
    page.active = area;
    page.help = area == "tenants" ? "help_tenants" : area == "rights" ? "help_rights" : "help_access";
    page.title = page.t(area);
    return page;
  }

  /// Run a change on the object :id and return to its page (or to the list).
  protected void change(HTTPServerRequest req, HTTPServerResponse res, WebPage page, string area, string done,
      scope void delegate() @safe action, bool toList = false) {
    if (page is null)
      return;
    int status;
    auto refused = attempt(page, status, action);
    auto self = page.objectUrl(area, req.params["id"]);
    if (refused.length > 0)
      return back(req, res, status == 404 ? page.listUrl(area) : self, "danger", refused);
    back(req, res, toList ? page.listUrl(area) : self, "success", done);
  }

  protected static void refuse(HTTPServerResponse res, WebPage page, int status, string message) {
    page.flashKind = "danger";
    page.flash = message;
    res.statusCode = status;
  }

  protected static ObjectView objectView(WebPage page, string area, string type, string id) {
    ObjectView view;
    view.kind = page.typeText(type);
    view.creating = id.length == 0;
    view.editable = true;
    view.listUrl = page.listUrl(area);
    view.listLabel = page.t(area);
    view.self = view.creating ? view.listUrl : page.objectUrl(area, id);
    return view;
  }

  protected static CellView scopeBadges(WebPage page, const string[] scopes) {
    return CellView("badges", texts: scopes.map!(s => page.t("scope_" ~ s)).array);
  }

  // ── users ─────────────────────────────────────────────────────────────

  void listUsers(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "users");
    if (page is null)
      return;
    ListView view;
    view.self = page.listUrl("users");
    view.createLabel = page.t("createUser");
    view.headers = ["userName", "email", "roles", "colStatus", "lastLogin"].map!(k => page.t(k)).array;
    foreach (u; ports.users.list(page.identity.caller)) {
      auto status = u.isLockedAt(nowStdTime()) ? "locked" : "active";
      view.rows ~= RowView(page.objectUrl("users", u.id.value), [
        CellView("text", u.id.value, u.displayName), CellView("text", u.email), CellView("badges", texts: u.roles),
        badge(page, status), time(u.lastLoginAt)
      ], status);
    }
    showList(req, res, page, view);
  }

  void newUser(HTTPServerRequest req, HTTPServerResponse res) {
    if (auto page = areaPage(req, res, "users"))
      showUserForm(res, page, UserAccount.init, UserSpec(language: page.lang, roles: ["Viewer"]), "");
  }

  void showUser(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "users");
    if (page is null)
      return;
    auto user = findUser(page, req.params["id"]);
    if (user.isNull)
      return problem(res, page, 404, "objectGone");
    showStored(res, page, user);
  }

  protected UserAccount findUser(WebPage page, string id) {
    UserAccount user;
    int status;
    attempt(page, status, () { user = ports.users.get(page.identity.caller, idOf!UserAccountId(id)); });
    return user;
  }

  protected void showStored(HTTPServerResponse res, WebPage page, UserAccount user) {
    UserSpec spec;
    assignMatching(spec, user);
    showUserForm(res, page, user, spec, idText(user.id));
  }

  /// `user` is null for a new one; `id` is then what was entered.
  protected void showUserForm(HTTPServerResponse res, WebPage page, UserAccount user, UserSpec spec, string id) {
    auto creating = user.isNull;
    auto view = objectView(page, "users", "user", creating ? "" : id);
    auto own = !creating && id == page.user;
    page.title = creating ? page.t("createUser") : user.displayName;
    OptionView[] languages, roles;
    foreach (l; supportedLanguages)
      languages ~= OptionView(l, page.t("language_" ~ l), l == spec.language);
    auto known = ports.roles.list(page.identity.caller);
    foreach (r; known)
      roles ~= OptionView(r.id.value, r.name, spec.roles.canFind(r.id.value));
    view.fields = [
      FieldView("id", page.t("userName"), value: id, hint: page.t("idHint"), required: true, disabled: !creating),
      FieldView("displayName", page.t("displayName"), value: spec.displayName),
      FieldView("email", page.t("email"), "email", value: spec.email),
      FieldView("language", page.t("language"), "select", options: languages),
      FieldView("roles", page.t("roles"), "multi", options: roles, required: true)
    ];
    if (creating)
      view.fields ~= FieldView("password", page.t("initialPassword"), "password", hint: page.t("generatedIfEmpty"));
    else {
      if (!own)
        view.fields ~= FieldView("locked", page.t("locked"), "bool", value: spec.locked.to!string);
      view.status = user.isLockedAt(nowStdTime()) ? "locked" : "active";
      view.statusText = page.enumText(view.status);
      auto scopes = effectiveScopes(known, user.roles, ports.tenantDirectory.isProvider(user.tenantId));
      view.facts = [
        FactView(page.t("effectiveRights"), scopeBadges(page, scopes)),
        FactView(page.t("initialPassword"), yesNo(page, user.mustChangePassword)),
        FactView(page.t("lastLogin"), time(user.lastLoginAt))
      ] ~ history(page, user);
      if (!own) {
        view.actions = [
          ActionView(view.self ~ "/password", page.t("resetPassword"), "key", page.t("confirmReset", user.displayName),
            "password", page.t("generatedIfEmpty"), true, true)
        ];
        if (view.status == "locked")
          view.actions ~= ActionView(view.self ~ "/unlock", page.t("unlock"), "check");
        view.confirmDelete = page.t("confirmDeleteEntry", user.displayName);
      }
    }
    showObject(res, page, view);
  }

  protected static UserSpec postedUser(HTTPServerRequest req, UserSpec spec) {
    spec.displayName = posted(req, "displayName").strip;
    spec.email = posted(req, "email").strip;
    spec.language = posted(req, "language");
    spec.roles = postedAll(req, "roles");
    return spec;
  }

  void createUser(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "users", true);
    if (page is null)
      return;
    auto id = posted(req, "id").strip;
    auto spec = postedUser(req, UserSpec.init);
    UserAccount user;
    string initial;
    int status;
    auto refused = attempt(page, status, () {
      user = ports.users.create(page.identity.caller, id, spec, posted(req, "password"), initial);
    });
    if (refused.length > 0) {
      refuse(res, page, status, refused);
      return showUserForm(res, page, UserAccount.init, spec, id);
    }
    revealPassword(page, user.id.value, initial);
    showStored(res, page, user);
  }

  /// Part of this answer only: neither a cookie nor the log contains it.
  protected static void revealPassword(WebPage page, string user, string password) {
    page.flash = page.t("initialPasswordText", user);
    page.secret = password;
  }

  void saveUser(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "users", true);
    if (page is null)
      return;
    auto user = findUser(page, req.params["id"]);
    if (user.isNull)
      return problem(res, page, 404, "objectGone");
    UserSpec spec;
    assignMatching(spec, user);
    spec = postedUser(req, spec);
    if (idText(user.id) != page.user) // the own page has no such switch
      spec.locked = posted(req, "locked") == "on";
    int status;
    auto refused = attempt(page, status, () { ports.users.update(page.identity.caller, user.id, spec); });
    if (refused.length > 0) {
      refuse(res, page, status, refused);
      return showUserForm(res, page, user, spec, idText(user.id));
    }
    back(req, res, page.objectUrl("users", idText(user.id)), "success", page.t("saved"));
  }

  void resetPassword(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "users", true);
    if (page is null)
      return;
    auto id = idOf!UserAccountId(req.params["id"]);
    string initial;
    int status;
    auto refused = attempt(page, status, () {
      initial = ports.users.resetPassword(page.identity.caller, id, posted(req, "password"));
    });
    if (refused.length > 0)
      return back(req, res, page.objectUrl("users", idText(id)), "danger", refused);
    revealPassword(page, idText(id), initial);
    showStored(res, page, findUser(page, idText(id)));
  }

  void unlockUser(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "users", true);
    change(req, res, page, "users", page is null ? "" : page.t("saved"),
      () { ports.users.unlock(page.identity.caller, idOf!UserAccountId(req.params["id"])); });
  }

  void removeUser(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "users", true);
    change(req, res, page, "users", page is null ? "" : page.t("deleted", req.params["id"]),
      () { ports.users.remove(page.identity.caller, idOf!UserAccountId(req.params["id"])); }, true);
  }

  // ── roles ─────────────────────────────────────────────────────────────

  void listRoles(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "roles");
    if (page is null)
      return;
    ListView view;
    view.self = page.listUrl("roles");
    view.createLabel = page.t("createRole");
    view.headers = ["field_name", "description", "permissions", "deliveredRole"].map!(k => page.t(k)).array;
    foreach (r; ports.roles.list(page.identity.caller))
      view.rows ~= RowView(page.objectUrl("roles", r.id.value), [
        CellView("text", r.name, r.id.value), CellView("text", page.roleText(r)), scopeBadges(page, r.scopes), yesNo(page, r.builtIn)
      ]);
    showList(req, res, page, view);
  }

  void newRole(HTTPServerRequest req, HTTPServerResponse res) {
    if (auto page = areaPage(req, res, "roles"))
      showRoleForm(res, page, KymaRole.init, RoleSpec(scopes: [viewerScope]), "");
  }

  protected KymaRole findRole(WebPage page, string id) {
    KymaRole role;
    int status;
    attempt(page, status, () { role = ports.roles.get(page.identity.caller, idOf!RoleId(id)); });
    return role;
  }

  void showRole(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "roles");
    if (page is null)
      return;
    auto role = findRole(page, req.params["id"]);
    if (role.isNull)
      return problem(res, page, 404, "objectGone");
    RoleSpec spec;
    assignMatching(spec, role);
    showRoleForm(res, page, role, spec, idText(role.id));
  }

  protected void showRoleForm(HTTPServerResponse res, WebPage page, KymaRole role, RoleSpec spec, string id) {
    auto creating = role.isNull;
    auto view = objectView(page, "roles", "role", creating ? "" : id);
    page.title = creating ? page.t("createRole") : role.name;
    view.editable = !role.builtIn;
    auto off = role.builtIn;
    OptionView[] scopes;
    foreach (s; knownScopes)
      scopes ~= OptionView(s, page.t("scope_" ~ s), spec.scopes.canFind(s));
    view.fields = [
      FieldView("id", page.t("roleId"), value: id, hint: page.t("idHint"), required: true, disabled: !creating),
      FieldView("name", page.t("field_name"), value: spec.name, disabled: off),
      FieldView("description", page.t("description"), "area", value: creating ? spec.description : off ? page.roleText(role)
          : spec.description, disabled: off),
      FieldView("scopes", page.t("permissions"), "multi", options: scopes, required: true, disabled: off)
    ];
    if (!creating) {
      if (role.builtIn)
        view.note = page.t("builtInHint");
      else
        view.confirmDelete = page.t("confirmDeleteEntry", role.name);
      view.actions = [ActionView(view.self ~ "/copy", page.t("copyRole"), "copy", "", "id", page.t("roleId"))];
      view.facts = history(page, role);
      RelatedView members;
      members.title = page.t("users");
      foreach (u; ports.users.list(page.identity.caller))
        if (u.roles.canFind(id))
          members.rows ~= RowView(page.objectUrl("users", u.id.value), [CellView("text", u.displayName), CellView("text", u.id.value)]);
      view.related = [members];
    }
    showObject(res, page, view);
  }

  protected static RoleSpec postedRole(HTTPServerRequest req) {
    return RoleSpec(posted(req, "name").strip, posted(req, "description").strip, postedAll(req, "scopes"));
  }

  void createRole(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "roles", true);
    if (page is null)
      return;
    auto id = posted(req, "id").strip;
    auto spec = postedRole(req);
    int status;
    auto refused = attempt(page, status, () { ports.roles.create(page.identity.caller, id, spec); });
    if (refused.length > 0) {
      refuse(res, page, status, refused);
      return showRoleForm(res, page, KymaRole.init, spec, id);
    }
    back(req, res, page.objectUrl("roles", id), "success", page.t("created", id));
  }

  void saveRole(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "roles", true);
    if (page is null)
      return;
    auto role = findRole(page, req.params["id"]);
    if (role.isNull)
      return problem(res, page, 404, "objectGone");
    auto spec = postedRole(req);
    int status;
    auto refused = attempt(page, status, () { ports.roles.update(page.identity.caller, role.id, spec); });
    if (refused.length > 0) {
      refuse(res, page, status, refused);
      return showRoleForm(res, page, role, spec, idText(role.id));
    }
    back(req, res, page.objectUrl("roles", idText(role.id)), "success", page.t("saved"));
  }

  void removeRole(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "roles", true);
    change(req, res, page, "roles", page is null ? "" : page.t("deleted", req.params["id"]),
      () { ports.roles.remove(page.identity.caller, idOf!RoleId(req.params["id"])); }, true);
  }

  /// Delivered roles cannot be changed, but copied.
  void copyRole(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "roles", true);
    if (page is null)
      return;
    auto id = posted(req, "id").strip;
    int status;
    auto refused = attempt(page, status, () {
      auto source = ports.roles.get(page.identity.caller, idOf!RoleId(req.params["id"]));
      ports.roles.create(page.identity.caller, id, RoleSpec(id, page.roleText(source), source.scopes));
    });
    if (refused.length > 0)
      return back(req, res, page.objectUrl("roles", req.params["id"]), "danger", refused);
    back(req, res, page.objectUrl("roles", id), "success", page.t("created", id));
  }

  // ── rights ────────────────────────────────────────────────────────────

  void rights(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = areaPage(req, res, "rights");
    if (page is null)
      return;
    auto roles = ports.roles.list(page.identity.caller).sort!((a, b) => a.builtIn && !b.builtIn).array;
    auto users = ports.users.list(page.identity.caller);
    auto provider = ports.tenantDirectory.isProvider(page.identity.tenantId);
    string[][string] scopesOf;
    foreach (u; users)
      scopesOf[u.id.value] = effectiveScopes(roles, u.roles, provider);
    string[2][] needed; // text key of the area, scope for changes
    foreach (r; uiResources)
      needed ~= [r.label, context.registry.byPath(r.path).writeScope];
    needed ~= [["files", developerScope], ["users", userAdminScope], ["roles", userAdminScope], ["tenants", tenantAdminScope]];
    res.render!("rights.dt", page, roles, users, scopesOf, needed);
  }

  /// htmx: grant or revoke one right of a role; answers with its row of the matrix.
  void toggleRight(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = areaPage(req, res, "rights", true);
    if (page is null)
      return;
    auto id = posted(req, "role"), wanted = posted(req, "scope");
    int status;
    auto refused = attempt(page, status, () {
      auto role = ports.roles.get(page.identity.caller, idOf!RoleId(id));
      RoleSpec spec;
      assignMatching(spec, role);
      spec.scopes = role.scopes.canFind(wanted) ? role.scopes.filter!(s => s != wanted).array : role.scopes ~ wanted;
      ports.roles.update(page.identity.caller, role.id, spec);
    });
    if (refused.length > 0)
      res.headers["HX-Trigger"] = asciiJson(Json.emptyObject.set("kyma-error", refused));
    auto role = findRole(page, id);
    if (role.isNull)
      return res.writeBody("", 200, "text/html; charset=utf-8");
    res.render!("rights_row.dt", page, role);
  }

  // ── tenants ───────────────────────────────────────────────────────────

  void listTenants(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "tenants");
    if (page is null)
      return;
    ListView view;
    view.self = page.listUrl("tenants");
    view.createLabel = page.localLogin ? page.t("createTenant") : ""; // else the SaaS registry subscribes them
    view.headers = ["field_name", "tenantId", "colStatus", "providerTenant", "createdAt"].map!(k => page.t(k)).array;
    foreach (t; ports.tenants.list(page.identity.caller)) {
      auto status = enumText(t.status);
      view.rows ~= RowView(page.objectUrl("tenants", t.id.value), [
        CellView("text", t.name), CellView("text", t.id.value), badge(page, status),
        yesNo(page, ports.tenantDirectory.isProvider(t.target)), time(t.createdAt.stdTime)
      ], status);
    }
    showList(req, res, page, view);
  }

  void newTenant(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "tenants");
    if (page !is null && allowed(res, page, page.localLogin))
      showTenantForm(res, page, TenantEntry.init, CreateTenantRequest.init);
  }

  protected TenantEntry findTenant(WebPage page, string id) {
    TenantEntry entry;
    int status;
    attempt(page, status, () { entry = ports.tenants.get(page.identity.caller, idOf!TenantEntryId(id)); });
    return entry;
  }

  void showTenant(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "tenants");
    if (page is null)
      return;
    auto entry = findTenant(page, req.params["id"]);
    if (entry.isNull)
      return problem(res, page, 404, "objectGone");
    showTenantForm(res, page, entry, CreateTenantRequest(entry.id.value, entry.name));
  }

  protected void showTenantForm(HTTPServerResponse res, WebPage page, TenantEntry entry, CreateTenantRequest values) {
    auto creating = entry.isNull;
    auto view = objectView(page, "tenants", "tenant", creating ? "" : values.id);
    page.title = creating ? page.t("createTenant") : entry.name;
    view.fields = [
      FieldView("id", page.t("tenantId"), value: values.id, hint: page.t("idHint"), required: true, disabled: !creating),
      FieldView("name", page.t("field_name"), value: values.name, required: true)
    ];
    if (creating)
      view.fields ~= [
        FieldView("adminUser", page.t("tenantAdmin"), value: values.adminUser, required: true),
        FieldView("adminPassword", page.t("initialPassword"), "password", hint: page.t("generatedIfEmpty"))
      ];
    else {
      view.status = enumText(entry.status);
      view.statusText = page.enumText(view.status);
      view.facts = history(page, entry);
      if (ports.tenantDirectory.isProvider(entry.target))
        view.note = page.t("providerTenant");
      else if (entry.isActive)
        view.actions = [ActionView(view.self ~ "/suspend", page.t("suspend"), "lock")];
      else {
        view.actions = [ActionView(view.self ~ "/activate", page.t("activate"), "check")];
        view.confirmDelete = page.t("confirmDeleteTenant", entry.name);
      }
    }
    showObject(res, page, view);
  }

  void createTenant(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "tenants", true);
    if (page is null || !allowed(res, page, page.localLogin))
      return;
    auto wanted = CreateTenantRequest(posted(req, "id").strip, posted(req, "name").strip, posted(req, "adminUser").strip,
      posted(req, "adminPassword"));
    TenantEntry entry;
    string initial;
    int status;
    auto refused = attempt(page, status, () { entry = ports.tenants.create(page.identity.caller, wanted, initial); });
    if (refused.length > 0) {
      refuse(res, page, status, refused);
      return showTenantForm(res, page, TenantEntry.init, wanted);
    }
    revealPassword(page, wanted.adminUser, initial);
    showTenantForm(res, page, entry, CreateTenantRequest(entry.id.value, entry.name));
  }

  void saveTenant(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "tenants", true);
    change(req, res, page, "tenants", page is null ? "" : page.t("saved"),
      () { ports.tenants.rename(page.identity.caller, idOf!TenantEntryId(req.params["id"]), posted(req, "name")); });
  }

  void suspendTenant(HTTPServerRequest req, HTTPServerResponse res) {
    setStatus(req, res, TenantStatus.suspended);
  }

  void activateTenant(HTTPServerRequest req, HTTPServerResponse res) {
    setStatus(req, res, TenantStatus.active);
  }

  protected void setStatus(HTTPServerRequest req, HTTPServerResponse res, TenantStatus status) {
    auto page = areaPage(req, res, "tenants", true);
    change(req, res, page, "tenants", page is null ? "" : page.t("saved"),
      () { ports.tenants.setStatus(page.identity.caller, idOf!TenantEntryId(req.params["id"]), status); });
  }

  void removeTenant(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = areaPage(req, res, "tenants", true);
    change(req, res, page, "tenants", page is null ? "" : page.t("deleted", req.params["id"]),
      () { ports.tenants.remove(page.identity.caller, idOf!TenantEntryId(req.params["id"])); }, true);
  }
}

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

///
unittest {
  mixin(ShowTest!("asciiJson"));

  auto j = Json.emptyObject.set("kyma-error", "Rolle „Prüfer“ 😀 ロール");
  auto text = asciiJson(j);
  assert(text.all!(c => c < 0x80) && parseJsonString(text) == j);
}
