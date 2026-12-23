/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The view model every Diet template of the web interface receives as
/// `page`: language and texts, the signed-in user and the rights, the
/// navigation state, the CSRF token and a flash message.
module uim.platform.private_link.presentation.web.page;

import std.range : take;
import uim.platform.private_link;

mixin(ShowModule!());

@safe:

/// A navigation entry of the left sidebar.
struct NavItem {
  string id; /// page id ("files")
  string path; /// below the web root ("/files")
  string icon; /// tabler icon name ("files")
  string textKey;
  string scope_; /// right needed to see the entry
}

/// A navigation section of the left sidebar.
struct NavSection {
  string textKey;
  NavItem[] items;
}

/// The navigation of the left sidebar.
NavSection[] navigation() {
  return [
    NavSection("nav.overview", [NavItem("dashboard", "", "layout-dashboard", "nav.dashboard", readScope)]),
    NavSection("nav.connectivity", [
        NavItem("instances", "/instances", "server-2", "nav.instances", readScope),
        NavItem("endpoints", "/endpoints", "plug-connected", "nav.endpoints", readScope),
        NavItem("bindings", "/bindings", "link", "nav.bindings", readScope)
      ]),
    NavSection("nav.storage", [NavItem("files", "/files", "files", "nav.files", readScope)]),
    NavSection("nav.administration", [
        NavItem("users", "/users", "users", "nav.users", adminScope),
        NavItem("roles", "/roles", "shield-lock", "nav.roles", adminScope),
        NavItem("audit", "/audit", "list-details", "nav.audit", adminScope)
      ])
  ];
}

class WebPage {
  string lang = "en";
  string base = "/ui"; /// web root
  string path; /// path of the request
  string active; /// page id of the navigation
  string titleKey;
  string csrf;
  string mode = "open"; /// open | jwt | xsuaa
  bool loginEnabled;
  bool authenticated;
  bool fioriAvailable;
  string tenant;
  string user;
  string displayName;
  string[] roles;
  string[] scopes;
  Caller caller;
  string flash;
  string flashKind = "success"; /// success | danger | warning | info
  Notification[] notifications;
  bool leftCollapsed; /// sidebar states (cookies written by app.js)
  bool rightCollapsed;

  // ── texts ──────────────────────────────────────────────────────────────

  string t(string key) const {
    return uiText(lang, key);
  }

  string tf(string key, const string[] args...) const {
    return uiFormat(lang, key, args);
  }

  string title() const {
    return t(titleKey);
  }

  /// A text of the domain catalog (terms, fields, message keys).
  string term(string key) const {
    return catalogText(lang, key);
  }

  string otherLang() const {
    return lang == "de" ? "en" : "de";
  }

  // ── rights ─────────────────────────────────────────────────────────────

  bool can(string scope_) const {
    return caller.has(scope_);
  }

  bool canSee(const NavItem item) const {
    return can(item.scope_);
  }

  bool sectionVisible(const NavSection s) const {
    return s.items.any!(i => can(i.scope_));
  }

  /// The Administrator role keeps every right (the matrix row is read only).
  bool rightsLocked(const Role role) const {
    return role.builtIn && role.id.value == administratorRole;
  }

  /// May the caller rename, move or delete the file (Manage, or Bind and owner)?
  bool mayChange(const StoredFile f) const {
    return can(manageScope) || (can(bindScope) && f.isOwnedBy(caller.user));
  }

  bool isSelf(string userId) const {
    return userId == user;
  }

  // ── links and classes ──────────────────────────────────────────────────

  NavSection[] nav() const {
    return navigation();
  }

  /// URL-encoded query value.
  string enc(string value) const {
    import std.uri : encodeComponent;

    return encodeComponent(value);
  }

  string num(long n) const {
    return n.to!string;
  }

  string url(string sub = "") const {
    return base ~ sub;
  }

  /// Switch the language and come back to this page.
  string langUrl(string language) const {
    import std.uri : encodeComponent;

    return base ~ "/lang/" ~ language ~ "?back=" ~ encodeComponent(path);
  }

  string navClass(string id) const {
    return active == id ? "nav-link active" : "nav-link";
  }

  string langClass(string language) const {
    return lang == language ? "btn btn-sm btn-primary" : "btn btn-sm btn-outline-secondary";
  }

  /// Badge colour of a state.
  string statusClass(string status) const {
    switch (status) {
    case "ready":
    case "active":
    case "approved":
      return "badge bg-green-lt";
    case "pending":
    case "provisioning":
    case "pendingAcceptance":
      return "badge bg-yellow-lt";
    case "failed":
    case "rejected":
    case "disconnected":
    case "locked":
      return "badge bg-red-lt";
    case "suspended":
    case "revoked":
      return "badge bg-secondary-lt";
    default:
      return "badge bg-blue-lt";
    }
  }

  string statusText(string status) const {
    auto key = "status." ~ status;
    auto text = t(key);
    return text == key ? status : text;
  }

  string severityClass(string severity) const {
    return severity == "error" ? "badge bg-red-lt" : severity == "warning" ? "badge bg-yellow-lt" : "badge bg-blue-lt";
  }

  string priorityClass(string priority) const {
    return priority == "high" ? "status-dot status-red" : priority == "medium" ? "status-dot status-yellow"
      : "status-dot status-blue";
  }

  string bodyClass() const {
    string[] c = ["pl-body"];
    if (leftCollapsed)
      c ~= "pl-left-collapsed";
    if (rightCollapsed)
      c ~= "pl-right-collapsed";
    return c.join(" ");
  }

  string flashClass() const {
    return "alert alert-" ~ flashKind ~ " alert-dismissible";
  }

  // ── formatting ─────────────────────────────────────────────────────────

  string date(SysTime at) const @trusted {
    if (at.stdTime == 0)
      return "–";
    auto d = cast(DateTime) at.toUTC;
    return lang == "de" ? format("%02d.%02d.%04d %02d:%02d", d.day, d.month, d.year, d.hour, d.minute)
      : format("%04d-%02d-%02d %02d:%02d", d.year, d.month, d.day, d.hour, d.minute);
  }

  string dateOf(long stdTime) const {
    return stdTime == 0 ? t("users.never") : date(stdTime.toSysTime);
  }

  string size(long bytes) const {
    auto s = humanSize(bytes);
    return lang == "de" ? s.replace(".", ",") : s;
  }

  string initials() const {
    auto n = displayName.length ? displayName : user;
    string r;
    foreach (part; n.split(" ").filter!(p => p.length > 0).take(2))
      r ~= part[0 .. 1].toUpper;
    return r.length ? r : "?";
  }
}

///
unittest {
  auto p = new WebPage;
  p.caller = Caller.withScopes("ada", ["Read"]);
  p.path = "/ui/files";
  assert(p.can("Read") && !p.can("Admin"));
  auto nav = navigation();
  assert(p.sectionVisible(nav[0]) && !p.sectionVisible(nav[$ - 1]));
  assert(p.langUrl("de") == "/ui/lang/de?back=%2Fui%2Ffiles");
  p.lang = "de";
  assert(p.t("nav.files") == "Dateien" && p.statusText("ready") == "bereit" && p.size(1536) == "1,5 KB");
  assert(p.date(parseIsoTime("2026-06-01").toSysTime) == "01.06.2026 00:00");
}
