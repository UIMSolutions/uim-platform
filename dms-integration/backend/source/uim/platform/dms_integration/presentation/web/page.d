/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// View model shared by every page of the web console: the caller, the
/// language, the CSRF token, the flash message and formatting helpers. The
/// Diet templates only call members of this class and of the domain
/// entities they get, so they need no imports.
module uim.platform.dms_integration.presentation.web.page;

import std.datetime.systime : SysTime;
import uim.platform.dms_integration;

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

  /// "kind.contract" → "Contract"
  string kindText(string kind) const {
    return t("kind." ~ kind);
  }

  /// The sidebar entries the caller may see.
  NavGroup[] navigation() const {
    auto groups = [
      NavGroup("nav.main", [NavItem(base, "dashboard", "nav.dashboard", "dashboard", readScope)]),
      NavGroup("nav.content", [
        NavItem(base ~ "/repositories", "building-warehouse", "nav.repositories", "repositories", readScope),
        NavItem(base ~ "/documents", "files", "nav.documents", "documents", readScope),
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

  /// A status value in the page language (domain catalog; the value if unknown).
  string statusText(string status) const {
    auto key = "enum." ~ status;
    auto text = catalogText(lang, key);
    return text == key ? status : text;
  }

  /// A stored message (key and arguments, e.g. the reason of a status).
  string reason(string stored) const {
    return decodeMessage(lang, stored);
  }

  /// Is the account locked right now (by an administrator or temporarily)?
  bool isLocked(const UserAccount u) const @trusted {
    return u.isLockedAt(Clock.currStdTime);
  }

  /// tabler badge colors of the status values.
  string statusBadge(string status) const {
    switch (status) {
    case "active":
      return "bg-green-lt";
    case "error", "suspended":
      return "bg-red-lt";
    case "inactive", "archived", "maintenance", "obsolete":
      return "bg-orange-lt";
    case "draft":
      return "bg-blue-lt";
    default:
      return "bg-secondary-lt";
    }
  }

  string priorityBadge(string priority) const {
    return priority == "urgent" ? "bg-red-lt" : priority == "high" ? "bg-orange-lt" : "bg-secondary-lt";
  }

  string severityBadge(string severity) const {
    return severity == "error" ? "bg-red-lt" : severity == "warning" ? "bg-orange-lt" : "bg-azure-lt";
  }

  /// Bar color of a fill level.
  string fillColor(long percent) const {
    return percent >= 90 ? "bg-red" : percent >= 70 ? "bg-orange" : "bg-green";
  }

  /// The parts of a query string.
  string query(const string[] parts) const {
    return parts.join("&");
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
    case "Write":
      return "bg-blue-lt";
    default:
      return "bg-green-lt";
    }
  }

  /// The description of a role in the page language: a built-in role whose
  /// description is still the shipped default gets the translated text, an
  /// edited description is shown as written.
  string roleDescription(const Role r) const @trusted {
    if (r.builtIn)
      foreach (d; builtInRoleDefinitions())
        if (d.id == r.id.value && d.description == r.description) {
          auto key = "role." ~ d.id ~ ".description";
          auto text = t(key);
          return text == key ? r.description : text;
        }
    return r.description;
  }

  /// The message of an audit entry in the page language, built from its event
  /// type ("file.uploaded" → object "file", action "uploaded"), its subject
  /// and its details. Unknown objects or actions keep the stored message.
  string auditText(const LogEntry e) const @trusted {
    import std.json : JSONType, parseJSON;
    import std.string : indexOf;

    auto dot = e.eventType.indexOf('.');
    if (dot <= 0)
      return e.message;
    auto objectKey = "audit.object." ~ e.eventType[0 .. dot];
    auto actionKey = "audit.action." ~ e.eventType[dot + 1 .. $];
    auto what = t(objectKey), action = t(actionKey);
    if (what == objectKey || action == actionKey)
      return e.message;
    auto text = t("audit.pattern", what, e.subject.length ? t("audit.subject", e.subject) : "", action);
    try {
      auto details = e.details.length ? parseJSON(e.details) : parseJSON("{}");
      if (details.type == JSONType.object)
        foreach (key; ["reason", "message", "summary", "fields"])
          if (auto v = key in details.object)
            if (v.type == JSONType.string && v.str.length) {
              text ~= " (" ~ (key == "fields" ? t("audit.changed", v.str) : v.str) ~ ")";
              break;
            }
    } catch (Exception) {
    }
    import std.array : replace;

    return text.replace("  ", " ");
  }
}

///
unittest {
  auto p = new WebPage;
  p.scopes = ["Read"];
  assert(p.can("Read") && !p.can("Write") && !p.can("Admin"));
  assert(p.navigation.length == 2, "no access management without Admin");
  assert(p.navigation[1].items.any!(i => i.key == "documents"));
  p.trusted = true;
  assert(p.navigation.length == 3);
  assert(p.statusBadge("active") == "bg-green-lt" && p.statusText("draft") == "draft");
  p.displayName = "Ada Lovelace";
  assert(p.initials == "AL");
  assert(p.size(512) == "512 B" && p.size(2048) == "2.0 KB");
  p.lang = "de";
  assert(p.t("nav.users") == "Benutzer" && p.otherLanguage == "en" && p.statusText("draft") == "Entwurf");
}

///
unittest {
  auto p = new WebPage;
  Role viewer;
  viewer.id = RoleId("Viewer");
  viewer.builtIn = true;
  viewer.description = builtInRoleDefinitions()[0].description;
  assert(p.roleDescription(viewer) == viewer.description);
  p.lang = "de";
  assert(p.roleDescription(viewer) == "Repositorys, Ordner, Dokumente und ihre Versionen lesen");
  viewer.description = "edited";
  assert(p.roleDescription(viewer) == "edited", "an edited description is shown as written");

  LogEntry e;
  e.eventType = "file.uploaded";
  e.subject = "f1";
  e.message = "File 'f1' uploaded";
  assert(p.auditText(e) == "Datei „f1“ hochgeladen");
  e.eventType = "role.updated";
  e.details = `{"fields":"scopes"}`;
  assert(p.auditText(e) == "Rolle „f1“ aktualisiert (geändert: scopes)");
  e.eventType = "repository.check.failed";
  e.details = "";
  assert(p.auditText(e) == "Repository „f1“ Prüfung fehlgeschlagen");
  e.eventType = "document.checkedIn";
  assert(p.auditText(e) == "Dokument „f1“ eingecheckt");
  e.eventType = "unknown.thing";
  assert(p.auditText(e) == e.message, "unknown events keep the stored message");
  p.lang = "en";
  e.eventType = "login.failed";
  e.subject = "ada";
  e.details = `{"reason":"password"}`;
  assert(p.auditText(e) == "Login 'ada' failed (password)");
}
