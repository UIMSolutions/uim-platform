/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// View models of the web UI: the session of a request and the page model
/// every Diet template receives as `p` (language, texts, navigation, the
/// caller and its rights, flash messages, notifications).
module uim.platform.datasphere_composer.presentation.web.pages;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// The caller of a web request.
struct WebSession {
  RequestContext ctx;
  Caller caller;
  TenantId tenant;
  string user;
  string displayName;
  string[] roles;
  string[] scopes;

  bool can(string scope_) const {
    return caller.has(scope_);
  }

  void require(string scope_) const {
    caller.require(scope_);
  }
}

struct NavItem {
  string key; /// "files"
  string href;
  string icon; /// tabler icon name
  string section; /// UI text key of the section
  bool active;
  bool external; /// leaves the web UI (no htmx boost)
}

struct FlashMessage {
  string level; /// success | danger | warning | info
  string text;
}

struct WebPage {
  string lang = "en";
  string title;
  string active; /// key of the active navigation item
  string path; /// path of the page (language switch returns here)
  string root = "/ui";
  string mode = "open"; /// open | jwt | xsuaa
  bool loginEnabled;
  string user;
  string displayName;
  string tenant;
  string[] roles;
  string[] scopes;
  NavItem[] nav;
  FlashMessage[] flashes;
  Notification[] notifications;
  string serviceVersion;

  /// A UI text in the language of the page.
  string t(string key, const string[] args...) const {
    return uiText(lang, key, args);
  }

  /// A text of the business message catalog (terms, fields, rights).
  string msg(string key, const string[] args...) const {
    return renderMessage(lang, key, args);
  }

  string rightLabel(string scope_) const {
    return .rightLabel(lang, scope_);
  }

  string rightText(string scope_) const {
    return rightDescription(lang, scope_);
  }

  bool can(string scope_) const {
    return mode == "open" || scopes.canFind(scope_);
  }

  string otherLang() const {
    return lang == "de" ? "en" : "de";
  }

  /// URL of the language switch that returns to this page.
  string langUrl(string language) const @trusted {
    import std.uri : encodeComponent;

    return root ~ "/lang/" ~ language ~ "?back=" ~ encodeComponent(path.length ? path : root);
  }

  /// "2026-12-23 14:05" (en) or "23.12.2026 14:05" (de), UTC.
  string dateTime(SysTime at) const @trusted {
    import std.format : format;

    if (at.toStdTime == 0)
      return "–";
    auto u = at.toUTC;
    return lang == "de" ? format("%02d.%02d.%04d %02d:%02d", u.day, cast(int) u.month, u.year, u.hour, u.minute)
      : format("%04d-%02d-%02d %02d:%02d", u.year, cast(int) u.month, u.day, u.hour, u.minute);
  }

  string dateTime(long stdTime) const {
    return dateTime(stdTime.toSysTime);
  }

  string size(long bytes) const {
    auto s = formatFileSize(bytes);
    return lang == "de" ? s.replace(".", ",") : s;
  }

  /// URL query value.
  static string enc(string value) @trusted {
    import std.uri : encodeComponent;

    return encodeComponent(value);
  }

  /// Can the browser show the content type inline (no HTML, no SVG)?
  static bool inlineSafe(string contentType) {
    return isInlineSafe(contentType);
  }

  /// "granted", "implied" or "none": how scopes hold a right (rights matrix).
  static string rightState(const string[] scopes, string scope_) {
    auto states = rightStates(scopes);
    if (auto s = scope_ in states)
      return (*s) == RightState.granted ? "granted" : (*s) == RightState.implied ? "implied" : "none";
    return "none";
  }

  /// Is the account locked now (by an administrator or after failed logins)?
  static bool locked(const UserAccount u) @trusted {
    return u.isLockedAt(Clock.currStdTime);
  }

  /// Tabler badge colour of a notification priority.
  static string priorityColor(NotificationPriority priority) {
    switch (cast(string) priority) {
    case "high":
      return "red";
    case "medium":
      return "orange";
    default:
      return "azure";
    }
  }

  /// Tabler icon of a file by its content type.
  static string fileIcon(string contentType) {
    auto t = contentType.toLower;
    if (t.startsWith("image/"))
      return "photo";
    if (t.canFind("pdf"))
      return "file-type-pdf";
    if (t.canFind("csv") || t.canFind("spreadsheet") || t.canFind("tab-separated"))
      return "file-spreadsheet";
    if (t.canFind("json") || t.canFind("xml") || t.canFind("yaml"))
      return "file-code";
    if (t.canFind("zip") || t.canFind("gzip"))
      return "file-zip";
    if (t.startsWith("text/"))
      return "file-text";
    return "file";
  }
}

/// The navigation of the caller (items without the needed right are left out).
NavItem[] webNavigation(const WebPage p, string root, bool fiori, string apiRoot) {
  NavItem[] items;
  void add(string key, string href, string icon, string section, string scope_, bool external = false) {
    if (scope_.length == 0 || p.can(scope_))
      items ~= NavItem(key, href, icon, section, p.active == key, external);
  }

  add("dashboard", root, "layout-dashboard", "nav.workspace", readScope);
  add("files", root ~ "/files", "folders", "nav.workspace", readScope);
  if (fiori)
    add("fiori", "/app/index.html", "apps", "nav.workspace", "", true);
  add("api", apiRoot ~ "/meta", "api", "nav.workspace", "", true);
  add("users", root ~ "/users", "users", "nav.administration", adminScope);
  add("roles", root ~ "/roles", "shield-check", "nav.administration", adminScope);
  return items;
}

///
unittest {
  WebPage p;
  p.lang = "de";
  p.path = "/ui/files?folder=a";
  assert(p.t("nav.files") == "Dateiablage" && p.rightLabel("Read") == "Lesen");
  assert(p.langUrl("en") == "/ui/lang/en?back=%2Fui%2Ffiles%3Ffolder%3Da");
  assert(p.dateTime(parseIsoTime("2026-12-23T14:05:00Z")) == "23.12.2026 14:05" && p.size(1536) == "1,5 KB");
  p.mode = "jwt";
  p.scopes = ["Read"];
  p.active = "files";
  auto nav = webNavigation(p, "/ui", false, "/api/v1/datasphere-composer");
  assert(nav.map!(n => n.key).array == ["dashboard", "files", "api"] && nav[1].active);
  p.scopes = knownScopes.dup;
  assert(webNavigation(p, "/ui", true, "/api").map!(n => n.key).array == ["dashboard", "files", "fiori", "api", "users", "roles"]);
  assert(WebPage.fileIcon("text/csv; charset=utf-8") == "file-spreadsheet" && WebPage.fileIcon("x/y") == "file");
}
