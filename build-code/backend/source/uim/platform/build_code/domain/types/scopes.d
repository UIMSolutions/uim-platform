/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Authorization scopes (XSUAA local scope names; the built-in login maps
/// roles to the same names) and the caller of a use case.
///
///   Read     read projects, templates, dev spaces, pipelines, jobs,
///            deployments, bindings, generations and the KPIs
///   Develop  maintain projects, dev spaces, service bindings and pipelines,
///            run pipelines, report and cancel jobs, Joule generations
///   Deploy   deploy builds to development and test, request production
///            deployments (implies Develop)
///   Release  approve or reject production deployments (four eyes), roll
///            back, archive projects, demo content (implies Deploy)
///   Admin    administration: users, roles, templates, the audit log and —
///            in the provider tenant — the tenant registry
module uim.platform.build_code.domain.types.scopes;

import uim.platform.build_code;

mixin(ShowModule!());

@safe:

enum string readScope = "Read";
enum string developScope = "Develop";
enum string deployScope = "Deploy";
enum string releaseScope = "Release";
enum string adminScope = "Admin";

enum string[] knownScopes = [readScope, developScope, deployScope, releaseScope, adminScope];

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
/// Read; Release implies Deploy, Deploy implies Develop.
string[] normalizeScopes(const string[] scopes) {
  bool[string] wanted;
  foreach (s; scopes) {
    if (s.strip.length == 0)
      continue;
    auto canonical = canonicalScope(s);
    if (canonical.length == 0)
      throw BcdException.invalid("error.unknownScope", s.strip, knownScopes.join(", "));
    wanted[canonical] = true;
  }
  if (wanted.length)
    wanted[readScope] = true;
  if (releaseScope in wanted)
    wanted[deployScope] = true;
  if (deployScope in wanted)
    wanted[developScope] = true;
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

  /// Scopes are matched exactly or by their local part ("app!t1.Deploy" → Deploy).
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
      throw BcdException.forbidden("error.missingScope", scope_);
  }
}

///
unittest {
  assert(normalizeScopes(["release", " admin "]) == ["Read", "Develop", "Deploy", "Release", "Admin"]);
  assert(normalizeScopes(["deploy"]) == ["Read", "Develop", "Deploy"]);
  assert(normalizeScopes(["Develop"]) == ["Read", "Develop"]);
  assert(normalizeScopes(knownScopes) == knownScopes);
  assert(normalizeScopes([]).length == 0 && normalizeScopes(["Read"]) == ["Read"]);
  assert(canonicalScope("RELEASE") == "Release" && canonicalScope("root") == "");
  assert(failsWith(BcdErrorKind.invalid, () { normalizeScopes(["root"]); }));
  auto c = Caller.withScopes("ada", ["xsapp!t1.Deploy", "Read"]);
  assert(c.has("Deploy") && c.has("Read") && !c.has("Release"));
  assert(failsWith(BcdErrorKind.forbidden, () { c.require(releaseScope); }));
  assert(Caller.system.has(adminScope));
}
