/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What every page of the console knows: caller, rights, language, CSRF
/// token, and everything the Diet templates need to format values.
module uim.platform.service_manager.presentation.web.page;

import uim.platform.service_manager;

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
  string kind = "text"; /// text, badge, badges, bool, time, link, secret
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

struct QuotaView {
  string label;
  string text;
  string href;
  long used;
  long limit; /// 0 = unlimited
}

struct RelatedRow {
  string href;
  string title;
  string status;
}

struct RelatedView {
  string title;
  string createUrl;
  string createLabel;
  RelatedRow[] rows;
}

class WebPage {
  string base = "/ui";
  string assets; /// revision of the static files
  string path = "/ui"; /// path and query of the request
  string lang = fallbackLanguage;
  string title; /// formatted title
  string active; /// key of the active NavItem
  string help; /// text key of the help in the right sidebar
  string mode = "jwt";
  bool isProvider;
  bool enforced = true; /// false in open mode: every right
  RequestContext context;
  UserAccount account; /// built-in login only
  string csrf;
  string flash;
  string flashKind = "success"; /// success, danger, warning, info
  string fioriUrl; /// "" = no Fiori app

  string t(string key, const string[] args...) const {
    return webText(lang, key, args);
  }

  bool can(string scope_) const {
    return !enforced || context.hasScope(scope_);
  }

  Caller caller() const {
    return enforced ? Caller.withScopes(context.actor, context.scopes) : Caller.system(context.actor);
  }

  TenantId tenantId() const {
    return TenantId(context.tenantId);
  }

  /// Is the resource available to the caller in this mode?
  bool sees(const UiResource r) const {
    return can(r.readScope) && (!r.localLogin || mode != "xsuaa") && (!r.providerOnly || isProvider);
  }

  string user() const {
    return context.actor;
  }

  string tenant() const {
    return context.tenantId;
  }

  string displayName() const {
    return account.displayName.length ? account.displayName : context.userName.length ? context.userName : user;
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
    return account.roles;
  }

  string[] languages() const {
    return supportedLanguages.dup;
  }

  string[] allScopes() const {
    return knownScopes.dup;
  }

  /// The rights of the built-in administrator role never change.
  bool isFixed(const Role r) const {
    return r.id.value == administratorRole;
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
        groups[$ - 1].items ~= NavItem(base ~ "/rights", "lock", "c_rights", "rights");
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

  /// Page of a search hit or notification target ("instance"), the list
  /// without an id, "" if there is none for the caller.
  string typeUrl(string type, string id) const {
    auto r = uiResourceOfType(type);
    return r is null || !sees(*r) ? "" : id.length ? objectUrl(r.key, id) : listUrl(r.key);
  }

  string typeText(string type) const {
    auto r = uiResourceOfType(type);
    return r is null ? type : t("one_" ~ r.key);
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
  string enumText(string value, string prefix = "enum_") const {
    return hasWebText(lang, prefix ~ value) ? t(prefix ~ value) : value;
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

  /// std time → ISO 8601 for <time>; the browser shows it in the local time zone.
  string iso(long stdTime) const {
    return isoTimeText(stdTime);
  }

  static string statusColor(string status) {
    switch (status) {
    case "active", "created", "succeeded", "available":
      return "bg-green-lt";
    case "failed", "error", "registrationFailed", "orphaned":
      return "bg-red-lt";
    case "suspended", "deprecated", "removed", "warning":
      return "bg-orange-lt";
    case "creating", "updating", "deleting", "pending", "inProgress":
      return "bg-blue-lt";
    default:
      return "bg-secondary-lt";
    }
  }

  static string scopeColor(string scope_) {
    switch (scope_) {
    case adminScope:
      return "bg-red-lt";
    case writeScope:
      return "bg-blue-lt";
    default:
      return "bg-green-lt";
    }
  }
}

///
unittest {
  auto p = new WebPage;
  p.context.scopes = [readScope];
  p.account.displayName = "Özge Ünal Kaya";
  assert(p.initials == "ÖÜ");
  bool shows(string key) {
    return p.navigation.any!(g => g.items.any!(i => i.key == key));
  }

  assert(shows("instances") && shows("files") && !shows("users") && !shows("rights") && !shows("monitoring"));
  assert(p.typeUrl("user", "ada") == "" && p.typeUrl("instance", "d 1") == "/ui/o/instances/d%201");
  assert(p.typeUrl("operation", "") == "/ui/o/operations" && p.typeUrl("file", "") == "/ui/files" && p.typeUrl("", "") == "");
  p.context.scopes = knownScopes.dup;
  assert(shows("users") && shows("rights") && !shows("tenants") && !shows("monitoring"));
  p.isProvider = true;
  assert(shows("tenants") && shows("monitoring"));
  p.mode = "xsuaa"; // users and roles are maintained in SAP BTP
  assert(!shows("users") && !shows("rights") && shows("audit"));
  p.lang = "tr";
  assert(p.enumText("active") == "Etkin" && p.enumText("galaxy") == "galaxy" && p.iso(0) == "");
}
