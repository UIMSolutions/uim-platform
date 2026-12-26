/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The models of the console pages: the caller with the permissions, the
/// language, and everything the Diet templates (views/) need to format values.
module uim.platform.kyma.presentation.web.page;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

/// One entry of the left sidebar.
struct NavItem {
  string href;
  string icon;
  string label; /// text key
  string key; /// matched against WebPage.active
}

struct NavGroup {
  string label; /// text key
  NavItem[] items;
}

/// A formatted value of a table or a fact list.
struct CellView {
  string kind = "text"; /// text, badge, badges, bool, time, link
  string text;
  string sub;
  string css; /// badge color
  string href;
  string[] texts; /// badges
  bool flag;
}

struct RowView {
  string href;
  CellView[] cells;
  string status; /// raw value for the status filter
}

struct FactView {
  string label;
  CellView value;
}

struct OptionView {
  string value;
  string text;
  bool selected;
}

struct FieldView {
  string name;
  string label;
  string type = "text"; /// text, area, code, number, select, multi, bool, password, email
  string value;
  string hint;
  OptionView[] options;
  bool required;
  bool disabled;
}

/// A button of an object page.
struct ActionView {
  string url;
  string label;
  string icon;
  string confirm;
  string input; /// name of an additional parameter ("" = none)
  string inputLabel;
  bool inputOptional;
  bool secret; /// a password
}

/// Objects below or related to the shown one.
struct RelatedView {
  string title;
  string createUrl; /// "" = not possible
  RowView[] rows;
}

struct ObjectView {
  string kind; /// headline of the form
  string self; /// URL the form is posted to
  string listUrl;
  string listLabel;
  string status;
  string statusText;
  string note; /// why nothing can be changed
  bool creating;
  bool editable;
  FieldView[] fields;
  FieldView[] moreFields;
  FactView[] facts;
  ActionView[] actions;
  string confirmDelete; /// "" = cannot be deleted
  string downloadUrl;
  RelatedView[] related;
  string manifest;
}

struct ListView {
  string self;
  string[] headers;
  RowView[] rows;
  string createLabel; /// "" = nothing can be created
  string[] statuses;
  string query, status, filter;
  size_t total, number, pages;
}

struct KpiView {
  string label;
  string value;
  string sub;
  string icon;
  string href;
  string css;
}

class WebPage {
  string base = "/ui";
  string assets; /// revision of the static files
  string path = "/ui"; /// path and query of the request
  string lang = defaultLanguage;
  string title; /// formatted title
  string active; /// key of the active NavItem
  string help; /// text key of the help in the right sidebar
  AuthMode mode;
  RequestIdentity identity;
  string tenantName;
  string flash;
  string flashKind = "success"; /// success, danger, warning, info
  string secret; /// an initial password: shown once, never stored
  string fioriUrl; /// "" = no Fiori app

  string t(string key, const string[] args...) const {
    return webText(lang, key, args);
  }

  bool can(string scope_) const {
    return identity.has(scope_);
  }

  bool localLogin() const {
    return mode == AuthMode.jwt;
  }

  bool isOpen() const {
    return mode == AuthMode.open;
  }

  /// Logout of the approuter.
  string logoutUrl() const {
    return mode == AuthMode.xsuaa ? "/do/logout" : "";
  }

  /// Users and roles are maintained in SAP BTP unless the built-in login is used.
  bool maintainsUsers() const {
    return localLogin && can(userAdminScope);
  }

  /// The scope is only effective in the provider tenant.
  bool maintainsTenants() const {
    return can(tenantAdminScope);
  }

  bool dark() const {
    return identity.account.theme.endsWith("_dark") || identity.account.theme.endsWith("_hcb");
  }

  string user() const {
    return idText(identity.userId);
  }

  string tenant() const {
    return tenantName.length > 0 ? tenantName : idText(identity.tenantId);
  }

  string displayName() const {
    return identity.userName.length > 0 ? identity.userName : user;
  }

  string initials() const {
    import std.range : take;
    import std.uni : toUpper;

    string r;
    foreach (word; displayName.split(" ").filter!(w => w.length > 0).take(2))
      r ~= word.take(1).to!string;
    return r.length > 0 ? r.toUpper : "?";
  }

  const(string)[] roles() const {
    return identity.account.roles;
  }

  string[] languages() const {
    return supportedLanguages.dup;
  }

  string[] scopes() const {
    return knownScopes.dup;
  }

  /// The sidebar entries the caller may see.
  NavGroup[] navigation() const {
    auto groups = [NavGroup("", [NavItem(base, "layout-dashboard", "tabOverview", "overview")])];
    if (can(viewerScope)) {
      foreach (r; uiResources) {
        if (groups[$ - 1].label != r.group)
          groups ~= NavGroup(r.group);
        groups[$ - 1].items ~= NavItem(listUrl(r.path), r.icon, r.label, r.path);
      }
      groups[$ - 1].items ~= NavItem(listUrl("files"), "folder", "files", "files");
    }
    NavItem[] admin;
    if (maintainsUsers)
      admin ~= [
        NavItem(listUrl("users"), "users", "users", "users"), NavItem(listUrl("roles"), "id-badge-2", "roles", "roles"),
        NavItem(listUrl("rights"), "lock", "rights", "rights")
      ];
    if (maintainsTenants)
      admin ~= [
        NavItem(listUrl("tenants"), "building", "tenants", "tenants"),
        NavItem(listUrl("monitoring"), "activity", "monitoring", "monitoring")
      ];
    if (admin.length > 0)
      groups ~= NavGroup("administration", admin);
    groups ~= NavGroup("groupSupport", [
      NavItem(listUrl("help"), "help-circle", "help", "help"), NavItem(listUrl("info"), "info-circle", "info", "info")
    ]);
    return groups;
  }

  string listUrl(string area) const {
    return base ~ "/" ~ (uiResource(area) is null ? "" : "o/") ~ area;
  }

  string objectUrl(string area, string id) const {
    return listUrl(area) ~ "/" ~ url(id);
  }

  /// Page of a search hit or notification target, "" if there is none for the caller.
  string targetUrl(string type, string id) const {
    if (id.length == 0)
      return "";
    if (auto r = uiResource(type))
      return objectUrl(r.path, id);
    switch (type) {
    case "file":
      return objectUrl("files", id);
    case "user", "role":
      return maintainsUsers ? objectUrl(type ~ "s", id) : "";
    case "tenant":
      return maintainsTenants ? objectUrl("tenants", id) : "";
    default:
      return "";
    }
  }

  /// URL encoded path segment or query value.
  string url(string value) const @trusted {
    import std.uri : encodeComponent;

    return encodeComponent(value);
  }

  /// URL of a static file.
  string asset(string file) const {
    return base ~ "/assets/" ~ file ~ "?v=" ~ assets;
  }

  /// Markup of an icon of the sprite. Only for constant names.
  string icon(string name, string css = "") const {
    return `<svg class="icon ` ~ css ~ `" aria-hidden="true"><use href="` ~ asset("icons.svg") ~ `#` ~ name ~ `"/></svg>`;
  }

  /// The translated value of an enumeration, or the value.
  string enumText(string value) const {
    return hasWebText(lang, "enum_" ~ value) ? t("enum_" ~ value) : value;
  }

  string typeText(string type) const {
    return hasWebText(lang, "type_" ~ type) ? t("type_" ~ type) : type;
  }

  /// "Region (empty = default of the plan)" → "Region"; the hint is the rest.
  string fieldLabel(string key) const {
    return splitLabel(t(key))[0];
  }

  string fieldHint(string key) const {
    return splitLabel(t(key))[1];
  }

  protected static string[2] splitLabel(string text) {
    auto open = text.indexOf(" (");
    if (open <= 0 || text[$ - 1] != ')')
      return [text, ""];
    return [text[0 .. open], text[open + 2 .. $ - 1]];
  }

  string roleText(const KymaRole role) const {
    return role.builtIn && hasWebText(lang, "role_" ~ role.id.value) ? t("role_" ~ role.id.value) : role.description;
  }

  string notificationText(const NotificationView n) const {
    auto a = n.arguments.dup ~ ["", "", ""];
    return t("notification_" ~ n.kind, typeText(a[0]), a[1], n.kind == "settled" ? enumText(a[2]) : a[2]);
  }

  /// For the templates, which see no Phobos.
  static bool has(const string[] list, string value) {
    return list.canFind(value);
  }

  static string join(const string[] list) {
    import std.array : join;

    return list.join(", ");
  }

  static string size(long bytes) {
    static immutable units = ["B", "KB", "MB", "GB", "TB"];
    double value = bytes;
    size_t unit;
    while (value >= 1024 && unit + 1 < units.length) {
      value /= 1024;
      unit++;
    }
    return (unit == 0 ? "%.0f %s" : "%.1f %s").format(value, units[unit]);
  }

  static string number(double value) {
    return "%.1f".format(value);
  }

  /// std time → ISO 8601 for <time>; the browser shows it in the local time zone.
  static string iso(long stdTime) {
    return isoText(stdTime);
  }

  static string statusColor(string status) {
    switch (status) {
    case "running", "active", "ok", "ready", "enabled", "connected":
      return "bg-green-lt";
    case "error", "failed":
      return "bg-red-lt";
    case "suspended", "paused", "stopped", "locked", "terminating":
      return "bg-orange-lt";
    case "disabled", "disconnected":
      return "bg-secondary-lt";
    default: // on the way
      return "bg-blue-lt";
    }
  }

  static string scopeColor(string scope_) {
    switch (scope_) {
    case tenantAdminScope, userAdminScope:
      return "bg-red-lt";
    case adminScope:
      return "bg-orange-lt";
    case developerScope:
      return "bg-blue-lt";
    default:
      return "bg-green-lt";
    }
  }
}

///
unittest {
  mixin(ShowTest!("WebPage"));

  auto p = new WebPage;
  p.identity.scopes = [viewerScope];
  p.identity.userName = "Özge Ünal Kaya";
  assert(p.initials == "ÖÜ");
  bool shows(string key) {
    return p.navigation.any!(g => g.items.any!(i => i.key == key));
  }

  assert(shows("functions") && shows("files") && shows("help") && !shows("users") && !shows("tenants"));
  assert(p.targetUrl("user", "ada") == "" && p.targetUrl("function", "f 1") == "/ui/o/functions/f%201");
  p.identity.scopes = [viewerScope, userAdminScope];
  assert(shows("users") && shows("rights") && !shows("tenants") && !shows("monitoring"));
  p.identity.scopes = knownScopes.dup;
  assert(shows("tenants") && shows("monitoring"));
  p.mode = AuthMode.xsuaa; // users and roles are maintained in SAP BTP
  assert(!shows("users") && !shows("rights") && shows("tenants"));

  assert(p.fieldLabel("field_region") == "Region" && p.fieldHint("field_region").length > 0);
  assert(p.fieldHint("field_name") == "");
  assert(WebPage.size(0) == "0 B" && WebPage.size(1536) == "1.5 KB" && WebPage.iso(0) == "");
  p.lang = "tr";
  assert(p.enumText("active") == "Etkin" && p.enumText("galaxy") == "galaxy");
  NotificationView n;
  n.kind = "settled";
  n.arguments = ["namespace", "<b>", "running"];
  assert(p.notificationText(n).canFind("<b>")); // escaped by the template
}
