/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// View model shared by every page of the web console: the caller, the
/// language, the CSRF token, the flash message and formatting helpers. The
/// Diet templates only call members of this class and of the domain
/// entities they get, so they need no imports.
module uim.platform.health_fhir.presentation.web.page;

import std.datetime.systime : SysTime;
import uim.platform.health_fhir;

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
  string titleText; /// a title that is no key (the name of a patient)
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
  long maxFileBytes = maxStoredFileBytes;

  /// The console text of a key in the page language.
  string t(string key) const {
    return webText(lang, key);
  }

  string t(string key, const string[] args...) const {
    return webText(lang, key, args);
  }

  /// The heading of the page.
  string heading() const {
    return titleText.length ? titleText : t(title);
  }

  /// Does the caller hold the right?
  bool can(string scope_) const {
    if (trusted || scope_.length == 0)
      return true;
    return Caller.withScopes(user, scopes).has(scope_);
  }

  /// URL encoded (query values, path segments).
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

  string[] genders() const {
    return domainEnumValues!Gender;
  }

  /// The sidebar entries the caller may see.
  NavGroup[] navigation() const {
    auto groups = [
      NavGroup("nav.main", [NavItem(base, "dashboard", "nav.dashboard", "dashboard", readScope)]),
      NavGroup("nav.clinical", [
        NavItem(base ~ "/patients", "users-group", "nav.patients", "patients", readScope),
        NavItem(base ~ "/encounters", "stethoscope", "nav.encounters", "encounters", readScope),
        NavItem(base ~ "/observations", "heart-rate-monitor", "nav.observations", "observations", readScope),
        NavItem(base ~ "/files", "folders", "nav.files", "files", readScope),
      ]),
      NavGroup("nav.masterData", [
        NavItem(base ~ "/practitioners", "user-heart", "nav.practitioners", "practitioners", readScope),
        NavItem(base ~ "/organizations", "building-hospital", "nav.organizations", "organizations", readScope),
        NavItem(base ~ "/medications", "pill", "nav.medications", "medications", readScope),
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

  /// A FHIR date or date time as stored ("2026-03-01T08:15:00Z" → "2026-03-01 08:15").
  string fhirTime(string value) const {
    if (value.length == 0)
      return "–";
    if (value.length >= 16 && value[10] == 'T')
      return value[0 .. 10] ~ " " ~ value[11 .. 16];
    return value;
  }

  /// "2026-03-01 – 2026-03-04" (or the start only).
  string period(string from, string to) const {
    return to.length ? fhirTime(from) ~ " – " ~ fhirTime(to) : fhirTime(from);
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

  /// A FHIR code value in the page language (the value if unknown, "–" if empty).
  string valueText(string value) const {
    if (value.length == 0)
      return "–";
    auto key = "value." ~ value;
    auto text = t(key);
    return text == key ? value : text;
  }

  /// tabler badge colors of the status values.
  string statusBadge(string status) const {
    switch (status) {
    case "active", "in-progress", "arrived", "triaged", "confirmed", "final", "recurrence", "relapse":
      return "bg-green-lt";
    case "entered-in-error", "cancelled", "refuted", "stopped", "suspended":
      return "bg-red-lt";
    case "on-hold", "onleave", "provisional", "preliminary", "unconfirmed", "differential", "amended", "corrected":
      return "bg-orange-lt";
    case "planned", "registered", "draft":
      return "bg-blue-lt";
    default:
      return "bg-secondary-lt";
    }
  }

  string priorityBadge(string priority) const {
    switch (priority) {
    case "stat", "high":
      return "bg-red-lt";
    case "asap", "urgent", "medium":
      return "bg-orange-lt";
    default:
      return "bg-secondary-lt";
    }
  }

  string severityBadge(string severity) const {
    return severity == "error" ? "bg-red-lt" : severity == "warning" ? "bg-orange-lt" : "bg-azure-lt";
  }

  /// Badge of an observation: critical, abnormal or none.
  string resultBadge(const Observation o) const {
    return o.isCritical ? "bg-red text-white" : o.isAbnormal ? "bg-orange-lt" : "";
  }

  string resultFlag(const Observation o) const {
    return o.isCritical ? t("records.critical") : o.isAbnormal ? t("records.abnormal") : "";
  }

  /// "3.5 – 5.1" (or "–").
  string referenceRange(const Observation o) const {
    if (o.referenceLow.length == 0 && o.referenceHigh.length == 0)
      return "–";
    return (o.referenceLow.length ? o.referenceLow : "…") ~ " – " ~ (o.referenceHigh.length ? o.referenceHigh : "…");
  }

  /// Bar color of a fill level.
  string fillColor(long percent) const {
    return percent >= 90 ? "bg-red" : percent >= 70 ? "bg-orange" : "bg-green";
  }

  /// "a, b, c" (or "–").
  string joined(const string[] values) const {
    auto filled = values.filter!(v => v.length > 0).array;
    return filled.length ? filled.join(", ") : "–";
  }

  /// "Street 1, 12345 City, DE" (or "–").
  string address(string line, string postalCode, string city, string country) const {
    return joined([line, (postalCode ~ " " ~ city).strip, country]);
  }

  /// Is the account locked right now (by an administrator or temporarily)?
  bool isLocked(const UserAccount u) const @trusted {
    return u.isLockedAt(Clock.currStdTime);
  }

  /// Is the medication batch out of date?
  bool isExpired(const Medication m) const @trusted {
    return m.isExpiredAt(Clock.currStdTime);
  }

  string fileIcon(string mimeType) const {
    return fileIconOf(mimeType);
  }

  /// The tabler icon of a search hit or notification target.
  string typeIcon(string type) const {
    switch (type) {
    case "patient":
      return "user";
    case "encounter":
      return "stethoscope";
    case "condition":
      return "virus";
    case "observation":
      return "heart-rate-monitor";
    case "medicationRequest":
      return "prescription";
    case "practitioner":
      return "user-heart";
    case "organization":
      return "building-hospital";
    case "medication":
      return "pill";
    case "user":
      return "users";
    case "role":
      return "id-badge-2";
    default:
      return "point";
    }
  }

  /// The console page of a search hit or notification target ("" if none).
  string targetHref(string type, string id, string patientId) const {
    if (patientId.length)
      return base ~ "/patients/" ~ url(patientId);
    switch (type) {
    case "patient":
      return base ~ "/patients/" ~ url(id);
    case "practitioner":
      return base ~ "/practitioners";
    case "organization":
      return base ~ "/organizations";
    case "medication":
      return base ~ "/medications";
    case "user":
      return can(adminScope) ? base ~ "/users/" ~ url(id) : "";
    case "role":
      return can(adminScope) ? base ~ "/roles/" ~ url(id) : "";
    default:
      return "";
    }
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
}

///
unittest {
  auto p = new WebPage;
  p.scopes = ["Read"];
  assert(p.can("Read") && !p.can("Write") && !p.can("Admin"));
  assert(p.navigation.length == 3, "no access management without Admin");
  p.trusted = true;
  assert(p.navigation.length == 4);
  assert(p.statusBadge("in-progress") == "bg-green-lt" && p.valueText("in-progress") == "In progress");
  p.displayName = "Ada Lovelace";
  assert(p.initials == "AL");
  assert(p.size(512) == "512 B" && p.size(2048) == "2.0 KB");
  assert(p.fhirTime("2026-03-01T08:15:00Z") == "2026-03-01 08:15" && p.fhirTime("1815-12-10") == "1815-12-10");
  assert(p.targetHref("observation", "o1", "p1") == "/ui/patients/p1");
  p.lang = "de";
  assert(p.t("nav.users") == "Benutzer" && p.otherLanguage == "en" && p.valueText("female") == "Weiblich");
  assert(p.valueText("") == "–" && p.valueText("xyz") == "xyz");
}
