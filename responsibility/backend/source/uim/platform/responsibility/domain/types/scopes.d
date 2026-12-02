/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Authorization scopes (XSUAA local scope names; the built-in login maps
/// roles to the same names) and the caller of a use case.
///
///   Read       read teams, members, functions, contexts, rules, definitions,
///              determination logs and the KPIs; simulate a determination
///   Determine  determine the responsible agents of a business object (the
///              scope of applications and technical users; every call is logged)
///   Maintain   maintain team categories, team types, teams, team members and
///              member functions (the organization)
///   Configure  maintain responsibility contexts, rules and definitions;
///              housekeeping and demo content (implies Maintain)
///   Admin      administration: users, roles, the audit log and purging
///              determination logs
module uim.platform.responsibility.domain.types.scopes;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

enum string readScope = "Read";
enum string determineScope = "Determine";
enum string maintainScope = "Maintain";
enum string configureScope = "Configure";
enum string adminScope = "Admin";

enum string[] knownScopes = [readScope, determineScope, maintainScope, configureScope, adminScope];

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
/// Read; Configure implies Maintain.
string[] normalizeScopes(const string[] scopes) {
  bool[string] wanted;
  foreach (s; scopes) {
    if (s.strip.length == 0)
      continue;
    auto canonical = canonicalScope(s);
    if (canonical.length == 0)
      throw RspException.invalid("error.unknownScope", s.strip, knownScopes.join(", "));
    wanted[canonical] = true;
  }
  if (wanted.length)
    wanted[readScope] = true;
  if (configureScope in wanted)
    wanted[maintainScope] = true;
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

  /// A caller with the given scopes (token of the built-in login or XSUAA).
  static Caller withScopes(string user, const string[] scopes) {
    Caller c;
    c.user = UserId(user);
    c.scopes = scopes.dup;
    return c;
  }

  /// Scopes are matched exactly or by their local part ("app!t1.Maintain" → Maintain).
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

  void require(string scope_) const {
    if (!has(scope_))
      throw RspException.forbidden("error.missingScope", scope_);
  }
}

///
unittest {
  assert(normalizeScopes(["configure", " admin "]) == ["Read", "Maintain", "Configure", "Admin"]);
  assert(normalizeScopes(["determine"]) == ["Read", "Determine"]);
  assert(normalizeScopes(knownScopes) == knownScopes);
  assert(normalizeScopes([]).length == 0 && normalizeScopes(["Read"]) == ["Read"]);
  assert(canonicalScope("MAINTAIN") == "Maintain" && canonicalScope("root") == "");
  assert(failsWith(RspErrorKind.invalid, () { normalizeScopes(["root"]); }));
  auto c = Caller.withScopes("ada", ["xsapp!t1.Maintain", "Read"]);
  assert(c.has("Maintain") && c.has("Read") && !c.has("Configure"));
  assert(failsWith(RspErrorKind.forbidden, () { c.require(configureScope); }));
  assert(Caller.system.has(adminScope));
}
