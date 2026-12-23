/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Authorization scopes (XSUAA local scope names; the built-in login maps
/// roles to the same names) and the caller of a use case.
///
///   Read       read providers, data products, rules, source configurations,
///              mappings, customer profiles, runs, the KPIs and notifications
///   Compose    check the configuration and start composition runs; implies Read
///   Configure  create, change and delete providers, data products, unification
///              rules, source configurations, mappings and source records;
///              ingest records, demo content and housekeeping; implies Compose
///   Admin    administration: users, roles, the audit log and — in the
///            provider tenant — the tenant registry
module uim.platform.datasphere_composer.domain.types.scopes;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

enum string readScope = "Read";
enum string composeScope = "Compose";
enum string configureScope = "Configure";
enum string adminScope = "Admin";

enum string[] knownScopes = [readScope, composeScope, configureScope, adminScope];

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
/// Read; Configure implies Compose.
string[] normalizeScopes(const string[] scopes) {
  bool[string] wanted;
  foreach (s; scopes) {
    if (s.strip.length == 0)
      continue;
    auto canonical = canonicalScope(s);
    if (canonical.length == 0)
      throw ComposerException.invalid("error.unknownScope", s.strip, knownScopes.join(", "));
    wanted[canonical] = true;
  }
  if (wanted.length)
    wanted[readScope] = true;
  if (configureScope in wanted)
    wanted[composeScope] = true;
  string[] result;
  foreach (k; knownScopes)
    if (k in wanted)
      result ~= k;
  return result;
}

/// The scopes after granting one (normalized: the implied ones are added).
string[] grantScope(const string[] scopes, string scope_) {
  return normalizeScopes(scopes ~ scope_);
}

/// The scopes after revoking one. The scopes that imply it go too
/// (Configure ⊃ Compose ⊃ Read; every scope implies Read), else normalizing
/// would grant it again.
string[] revokeScope(const string[] scopes, string scope_) {
  auto s = canonicalScope(scope_);
  if (s.length == 0)
    throw ComposerException.invalid("error.unknownScope", scope_, knownScopes.join(", "));
  string[] drop = [s];
  if (s == readScope)
    drop = knownScopes.dup;
  else if (s == composeScope)
    drop ~= configureScope;
  return normalizeScopes(normalizeScopes(scopes).filter!(x => !drop.canFind(x)).array);
}

/// Who calls a use case. `trusted` callers (CLI, the worker, an HTTP server
/// without authentication) pass every scope check; otherwise the scopes
/// come from the verified token.
struct Caller {
  UserId user;
  string[] scopes;
  bool trusted;

  /// A trusted local caller (CLI, worker, tests).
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

  /// Scopes are matched exactly or by their local part ("app!t1.Configure" → Configure).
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
      throw ComposerException.forbidden("error.missingScope", scope_);
  }
}

///
unittest {
  assert(normalizeScopes(["configure", " admin "]) == ["Read", "Compose", "Configure", "Admin"]);
  assert(normalizeScopes(["compose"]) == ["Read", "Compose"]);
  assert(normalizeScopes([]).length == 0 && normalizeScopes(knownScopes) == knownScopes);
  assert(failsWith(ComposerErrorKind.invalid, () { normalizeScopes(["root"]); }));
  auto c = Caller.withScopes("ada", ["xsapp!t1.Compose", "Read"]);
  assert(c.has("Compose") && !c.has("Configure"));
  assert(failsWith(ComposerErrorKind.forbidden, () { c.require(configureScope); }));
  assert(Caller.system.has(adminScope));
  assert(grantScope(["Read"], "Configure") == ["Read", "Compose", "Configure"]);
  assert(revokeScope(["Read", "Compose", "Configure", "Admin"], "Compose") == ["Read", "Admin"]);
  assert(revokeScope(["Read", "Admin"], "Read").length == 0);
}
