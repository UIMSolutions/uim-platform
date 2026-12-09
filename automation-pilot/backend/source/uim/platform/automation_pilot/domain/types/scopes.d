/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Authorization scopes (XSUAA local scope names; the built-in login and the
/// service accounts map to the same names) and the caller of a use case.
///
///   Read       catalogs, commands, input sets, executions, schedules,
///              triggers, service accounts, connectors, backups, the KPIs
///   Execute    run commands, approve / reject waiting steps (four eyes),
///              cancel and retry executions, publish events, pause and
///              resume schedules
///   Design     maintain catalogs, commands, input sets, schedules and
///              triggers; export content (implies Execute)
///   Configure  service accounts and their secrets, content connectors,
///              backups and restores, the built-in catalog, demo content,
///              housekeeping (implies Design)
///   Admin      users, roles, the audit log and — in the provider tenant —
///              the tenant registry
module uim.platform.automation_pilot.domain.types.scopes;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

enum string readScope = "Read";
enum string executeScope = "Execute";
enum string designScope = "Design";
enum string configureScope = "Configure";
enum string adminScope = "Admin";

enum string[] knownScopes = [readScope, executeScope, designScope, configureScope, adminScope];

/// Scopes a service account may hold (never Admin).
enum string[] accountScopes = [readScope, executeScope, designScope, configureScope];

/// The canonical name of a scope ("" if unknown; case insensitive).
string canonicalScope(string name) {
  import std.uni : icmp;

  auto t = name.strip;
  foreach (k; knownScopes)
    if (icmp(k, t) == 0)
      return k;
  return "";
}

/// Validated, de-duplicated scopes in canonical order. Every scope implies
/// Read; Configure implies Design, Design implies Execute.
string[] normalizeScopes(const string[] scopes) {
  bool[string] wanted;
  foreach (s; scopes) {
    if (s.strip.length == 0)
      continue;
    auto canonical = canonicalScope(s);
    if (canonical.length == 0)
      throw AplException.invalid("error.unknownScope", s.strip, knownScopes.join(", "));
    wanted[canonical] = true;
  }
  if (wanted.length)
    wanted[readScope] = true;
  if (configureScope in wanted)
    wanted[designScope] = true;
  if (designScope in wanted)
    wanted[executeScope] = true;
  string[] result;
  foreach (k; knownScopes)
    if (k in wanted)
      result ~= k;
  return result;
}

/// Who calls a use case. `trusted` callers (CLI, GUI, the worker, an HTTP
/// server without authentication) pass every scope check; otherwise the
/// scopes come from the verified token. The OData engine checks the scope of
/// the entity set and of the actions; the use cases check again (CLI, GUI
/// and tests call them directly).
struct Caller {
  UserId user;
  string[] scopes;
  bool trusted;

  /// A trusted local caller (CLI, GUI, worker, tests).
  static Caller system(string user = "system") {
    Caller c;
    c.user = UserId(user);
    c.trusted = true;
    return c;
  }

  /// A caller with the given scopes (token of the built-in login, a service account or XSUAA).
  static Caller withScopes(string user, const string[] scopes) {
    Caller c;
    c.user = UserId(user);
    c.scopes = scopes.dup;
    return c;
  }

  /// Scopes are matched exactly or by their local part ("app!t1.Execute" → Execute).
  bool has(string scope_) const {
    if (trusted)
      return true;
    foreach (s; scopes) {
      if (s == scope_)
        return true;
      auto dot = s.lastIndexOf('.');
      if (dot >= 0 && s[dot + 1 .. $] == scope_)
        return true;
    }
    return false;
  }

  /// A mutable copy (commands take a Caller by value).
  Caller copy() const {
    return Caller(user, scopes.dup, trusted);
  }

  void require(string scope_) const {
    if (!has(scope_))
      throw AplException.forbidden("error.missingScope", scope_);
  }
}

///
unittest {
  assert(normalizeScopes(["configure", " admin "]) == ["Read", "Execute", "Design", "Configure", "Admin"]);
  assert(normalizeScopes(["design"]) == ["Read", "Execute", "Design"]);
  assert(normalizeScopes(["Execute"]) == ["Read", "Execute"]);
  assert(normalizeScopes(knownScopes) == knownScopes);
  assert(normalizeScopes([]).length == 0 && normalizeScopes(["Read"]) == ["Read"]);
  assert(canonicalScope("CONFIGURE") == "Configure" && canonicalScope("root") == "");
  assert(failsWith(AplErrorKind.invalid, () { normalizeScopes(["root"]); }));
  auto c = Caller.withScopes("ada", ["xsapp!t1.Design", "Read"]);
  assert(c.has("Design") && c.has("Read") && !c.has("Configure"));
  assert(failsWith(AplErrorKind.forbidden, () { c.require(configureScope); }));
  assert(Caller.system.has(adminScope));
}
