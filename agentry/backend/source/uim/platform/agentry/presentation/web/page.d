/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The model of a console page: the caller and the rights, the language, the
/// CSRF token, and everything the Diet templates need to format values.
module uim.platform.agentry.presentation.web.page;

import uim.platform.agentry;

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
  string type;
  string value;
  string hint;
  string onlyField;
  string onlyValue;
  OptionView[] options;
  bool required;
  bool disabled;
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
  string mode = "jwt";
  bool isProvider;
  RequestIdentity identity;
  string csrf;
  string flash;
  string flashKind = "success"; /// success, danger, warning, info
  string fioriUrl; /// "" = no Fiori app

  string t(string key, const string[] args...) const {
    return webText(lang, key, args);
  }

  bool can(string scope_) const {
    return identity.has(scope_);
  }

  /// Is the resource available to the caller in this mode?
  bool sees(const UiResource r) const {
    return can(r.readScope) && (!r.localLogin || mode == "jwt") && (!r.providerOnly || isProvider);
  }

  string user() const {
    return identity.userId.idText;
  }

  string tenant() const {
    return identity.tenantId.idText;
  }

  string displayName() const {
    return identity.user.displayName.length ? identity.user.displayName : user;
  }

  string initials() const {
    import std.range : take;
    import std.uni : toUpper;

    string r;
    foreach (word; displayName.split(" ").filter!(w => w.length > 0).take(2))
      r ~= word.take(1).to!string;
    return r.length ? r.toUpper : "?";
  }

  const(string)[] roles() const {
    return identity.user.roles;
  }

  string[] languages() const {
    return supportedLanguages.dup;
  }

  string[] allScopes() const {
    return knownScopes.dup;
  }

  /// The sidebar entries the caller may see.
  NavGroup[] navigation() const {
    auto groups = [NavGroup("", [NavItem(base, "layout-dashboard", "nav_overview", "overview")])];
    foreach (r; uiResources) {
      if (!sees(r))
        continue;
      if (groups[$ - 1].label != "group_" ~ r.group)
        groups ~= NavGroup("group_" ~ r.group);
      groups[$ - 1].items ~= NavItem(listUrl(r.key), r.icon, "nav_" ~ r.key, r.key);
      if (r.key == "roles")
        groups[$ - 1].items ~= NavItem(base ~ "/rights", "key", "c_rights", "rights");
    }
    if (can(adminScope) && isProvider)
      groups[$ - 1].items ~= NavItem(base ~ "/monitoring", "activity", "c_monitoring", "monitoring");
    return groups;
  }

  string listUrl(string key) const {
    return key == "files" ? base ~ "/files" : base ~ "/o/" ~ key;
  }

  string objectUrl(string key, string id) const {
    return base ~ "/o/" ~ key ~ "/" ~ url(id);
  }

  /// Page of a notification target, "" if there is none for the caller.
  string targetUrl(string type, string id) const {
    auto r = uiResource(type);
    return r !is null && id.length && sees(*r) ? objectUrl(type, id) : "";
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

  /// For the templates, which see no Phobos.
  static bool has(const string[] list, string value) {
    return list.canFind(value);
  }

  static string join(const string[] list) {
    import std.array : join;

    return list.join(", ");
  }

  string size(long bytes) const {
    return formatBytes(bytes);
  }

  string number(double value) const {
    return "%.1f".format(value);
  }

  /// stdTime → ISO 8601 for <time>; the browser shows it in the local time zone.
  string iso(long stdTime) const {
    auto j = odataTime(stdTime);
    return j.type == Json.Type.string ? j.get!string : "";
  }

  static string statusColor(string status) {
    switch (status) {
    case "active", "published", "completed", "deployed", "applied", "sent":
      return "bg-green-lt";
    case "failed", "error":
      return "bg-red-lt";
    case "suspended", "deprecated", "withdrawn", "rolledBack":
      return "bg-orange-lt";
    case "inProgress", "deploying", "queued", "testing", "pending", "enrolled":
      return "bg-blue-lt";
    default:
      return "bg-secondary-lt";
    }
  }

  static string scopeColor(string scope_) {
    switch (scope_) {
    case adminScope:
      return "bg-red-lt";
    case manageScope:
      return "bg-orange-lt";
    case operateScope:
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
  p.identity.scopes = [readScope];
  p.identity.user.displayName = "Özge Ünal Kaya";
  assert(p.initials == "ÖÜ");
  bool shows(string key) {
    return p.navigation.any!(g => g.items.any!(i => i.key == key));
  }

  assert(shows("devices") && shows("files") && !shows("users") && !shows("rights") && !shows("monitoring"));
  assert(p.targetUrl("users", "ada") == "" && p.targetUrl("devices", "d 1") == "/ui/o/devices/d%201");
  p.identity.scopes = knownScopes.dup;
  assert(shows("users") && shows("rights") && !shows("tenants") && !shows("monitoring"));
  p.isProvider = true;
  assert(shows("tenants") && shows("monitoring"));
  p.mode = "xsuaa"; // users and roles are maintained in SAP BTP
  assert(!shows("users") && !shows("rights") && shows("audit"));
  p.lang = "tr";
  assert(p.enumText("active") == "Etkin" && p.enumText("galaxy") == "galaxy" && p.iso(0) == "");
}
