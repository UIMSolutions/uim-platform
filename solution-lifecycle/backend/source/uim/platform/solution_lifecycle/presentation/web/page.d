/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// View model shared by every page of the web console: the caller, the
/// language, the CSRF token, the flash message and formatting helpers. The
/// Diet templates only call members of this class and of the domain
/// entities they get, so they need no imports.
module uim.platform.solution_lifecycle.presentation.web.page;

import std.datetime.systime : SysTime;
import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

/// One entry of the left sidebar.
struct NavItem {
  string href;
  string icon; /// tabler icon name ("dashboard" → "ti ti-dashboard")
  string label; /// text key
  string key; /// matched against WebPage.active
  string scope_; /// needed right ("" = everyone)
}

/// A group of entries of the left sidebar.
struct NavGroup {
  string label; /// text key
  NavItem[] items;
}

class WebPage {
  string base = "/ui";
  string path = "/ui"; /// path and query of the request (language switch returns here)
  string lang = "en";
  string title; /// text key
  string active; /// key of the active NavItem
  string help; /// text key of the help in the right sidebar
  string user = "anonymous";
  string displayName;
  string tenant = "default";
  string mode = "open"; /// open | jwt | xsuaa
  string[] scopes;
  string[] roles;
  bool trusted; /// open mode: every right
  bool loginEnabled;
  string csrf;
  string flash;
  string flashKind = "success"; /// success | danger | warning | info
  string fioriUrl; /// "" = no Fiori app

  /// The console text of a key in the page language.
  string t(string key) const {
    return webText(lang, key);
  }

  string t(string key, const string[] args...) const {
    return webText(lang, key, args);
  }

  /// Does the caller hold the right?
  bool can(string scope_) const {
    if (trusted || scope_.length == 0)
      return true;
    return Caller.withScopes(user, scopes).has(scope_);
  }

  /// URL encoded (query values).
  string url(string value) const @trusted {
    import std.uri : encodeComponent;

    return encodeComponent(value);
  }

  string otherLanguage() const {
    return lang == "de" ? "en" : "de";
  }

  string[] languages() const {
    return supportedLanguages.dup;
  }

  string[] allScopes() const {
    return knownScopes.dup;
  }

  /// The sidebar entries the caller may see.
  NavGroup[] navigation() const {
    auto groups = [
      NavGroup("nav.main", [NavItem(base, "dashboard", "nav.dashboard", "dashboard", readScope)]),
      NavGroup("nav.lifecycle", [
        NavItem(base ~ "/solutions", "apps", "nav.solutions", "solutions", readScope),
        NavItem(base ~ "/archives", "package", "nav.archives", "archives", readScope),
        NavItem(base ~ "/operations", "activity", "nav.operations", "operations", readScope),
        NavItem(base ~ "/subscriptions", "plug-connected", "nav.subscriptions", "subscriptions", readScope),
        NavItem(base ~ "/files", "folders", "nav.files", "files", readScope),
      ]),
      NavGroup("nav.access", [
        NavItem(base ~ "/users", "users", "nav.users", "users", adminScope),
        NavItem(base ~ "/roles", "id-badge-2", "nav.roles", "roles", adminScope),
        NavItem(base ~ "/rights", "table-options", "nav.rights", "rights", adminScope),
        NavItem(base ~ "/audit", "history", "nav.audit", "audit", adminScope),
      ]),
    ];
    NavGroup[] visible;
    foreach (g; groups) {
      NavGroup v = NavGroup(g.label);
      foreach (i; g.items)
        if (can(i.scope_))
          v.items ~= i;
      if (v.items.length)
        visible ~= v;
    }
    return visible;
  }

  /// Initials for the avatar.
  string initials() const {
    import std.range : take;
    import std.uni : toUpper;

    auto n = (displayName.length ? displayName : user).strip;
    string r;
    foreach (w; n.split(" ").filter!(w => w.length > 0).take(2))
      r ~= w[0 .. 1];
    return r.length ? r.toUpper : "?";
  }

  string time(long stdTime) const {
    if (stdTime <= 0)
      return "–";
    auto iso = isoTimeText(stdTime);
    return iso.length >= 16 ? iso[0 .. 10] ~ " " ~ iso[11 .. 16] : iso;
  }

  string time(const SysTime t) const @trusted {
    return t == SysTime.init ? "–" : time(t.stdTime);
  }

  string size(long bytes) const {
    import std.format : format;

    if (bytes < 1024)
      return bytes.to!string ~ " B";
    if (bytes < 1024 * 1024)
      return format("%.1f KB", bytes / 1024.0);
    if (bytes < 1024L * 1024 * 1024)
      return format("%.1f MB", bytes / (1024.0 * 1024));
    return format("%.2f GB", bytes / (1024.0 * 1024 * 1024));
  }

  /// The console page of a notification target ("" = none).
  string targetUrl(string type, string id) const {
    if (id.length == 0)
      return type == "log" && can(adminScope) ? base ~ "/audit" : "";
    switch (type) {
    case "archive", "solution", "operation":
      return base ~ "/" ~ type ~ "s/" ~ url(id);
    case "subscription":
      return base ~ "/subscriptions";
    case "file":
      return base ~ "/files";
    case "user":
      return can(adminScope) ? base ~ "/users/" ~ url(id) : "";
    default:
      return "";
    }
  }

  /// A status value in the page language (the value if unknown).
  string statusText(string status) const {
    auto key = "status." ~ status;
    auto text = webText(lang, key);
    return text == key ? status : text;
  }

  /// "deploy" → "Deployment" (the domain catalog).
  string operationText(string type) const {
    return catalogText(lang, "operationType." ~ type);
  }

  /// Is the account locked right now (by an administrator or temporarily)?
  bool isLocked(const UserAccount u) const @trusted {
    return u.isLockedAt(Clock.currStdTime);
  }

  /// tabler badge colors of the status values.
  string statusBadge(string status) const {
    switch (status) {
    case "deployed", "finished", "subscribed", "started":
      return "bg-green-lt";
    case "failed":
      return "bg-red-lt";
    case "aborted", "stopped", "stopping":
      return "bg-orange-lt";
    case "deploying", "updating", "deleting", "queued", "running", "subscribing", "unsubscribing", "starting":
      return "bg-blue-lt";
    default:
      return "bg-secondary-lt";
    }
  }

  string severityBadge(string severity) const {
    return severity == "error" ? "bg-red-lt" : severity == "warning" ? "bg-orange-lt" : "bg-azure-lt";
  }

  /// Bar color of a fill level.
  string fillColor(long percent) const {
    return percent >= 90 ? "bg-red" : percent >= 70 ? "bg-orange" : "bg-green";
  }

  /// "a, b, c" (or "–").
  string joined(const string[] values) const {
    return values.length ? values.join(", ") : "–";
  }

  string scopeBadge(string scope_) const {
    switch (scope_) {
    case "Admin":
      return "bg-red-lt";
    case "Manage":
      return "bg-orange-lt";
    case "Deploy":
      return "bg-blue-lt";
    default:
      return "bg-green-lt";
    }
  }
}

///
unittest {
  auto p = new WebPage;
  p.scopes = ["Read"];
  assert(p.can("Read") && !p.can("Deploy") && !p.can("Admin"));
  assert(p.navigation.length == 2, "no access management without Admin");
  assert(p.targetUrl("operation", "o1") == "/ui/operations/o1" && p.targetUrl("user", "ada") == "");
  p.trusted = true;
  assert(p.navigation.length == 3);
  assert(p.statusBadge("deployed") == "bg-green-lt" && p.statusText("galaxy") == "galaxy");
  p.displayName = "Ada Lovelace";
  assert(p.initials == "AL");
  assert(p.size(512) == "512 B" && p.size(2048) == "2.0 KB");
  p.lang = "de";
  assert(p.t("nav.users") == "Benutzer" && p.otherLanguage == "en" && p.statusText("queued") == "wartend");
}
