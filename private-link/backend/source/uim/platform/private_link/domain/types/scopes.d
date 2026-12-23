/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Authorization scopes (XSUAA local scope names; the built-in login maps
/// roles to the same names) and the caller of a use case.
///
///   Read     read service instances, endpoints, bindings, the KPIs and notifications
///   Bind     bind applications to ready instances and revoke bindings; implies Read
///   Manage   create, change and delete service instances and private endpoints,
///            approve, reject and switch endpoints, suspend instances, demo
///            content and housekeeping; implies Bind
///   Admin    administration: users, roles, the audit log and — in the
///            provider tenant — the tenant registry
module uim.platform.private_link.domain.types.scopes;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

enum string readScope = "Read";
enum string bindScope = "Bind";
enum string manageScope = "Manage";
enum string adminScope = "Admin";

enum string[] knownScopes = [readScope, bindScope, manageScope, adminScope];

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
/// Read; Manage implies Bind.
string[] normalizeScopes(const string[] scopes) {
  bool[string] wanted;
  foreach (s; scopes) {
    if (s.strip.length == 0)
      continue;
    auto canonical = canonicalScope(s);
    if (canonical.length == 0)
      throw PrivateLinkException.invalid("error.unknownScope", s.strip, knownScopes.join(", "));
    wanted[canonical] = true;
  }
  if (wanted.length)
    wanted[readScope] = true;
  if (manageScope in wanted)
    wanted[bindScope] = true;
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
/// (Manage ⊃ Bind ⊃ Read; every scope implies Read), else normalizing
/// would grant it again.
string[] revokeScope(const string[] scopes, string scope_) {
  auto s = canonicalScope(scope_);
  if (s.length == 0)
    throw PrivateLinkException.invalid("error.unknownScope", scope_, knownScopes.join(", "));
  string[] drop = [s];
  if (s == readScope)
    drop = knownScopes.dup;
  else if (s == bindScope)
    drop ~= manageScope;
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

  /// Scopes are matched exactly or by their local part ("app!t1.Manage" → Manage).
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
      throw PrivateLinkException.forbidden("error.missingScope", scope_);
  }
}

///
unittest {
  assert(normalizeScopes(["manage", " admin "]) == ["Read", "Bind", "Manage", "Admin"]);
  assert(normalizeScopes(["bind"]) == ["Read", "Bind"]);
  assert(normalizeScopes([]).length == 0 && normalizeScopes(knownScopes) == knownScopes);
  assert(failsWith(PrivateLinkErrorKind.invalid, () { normalizeScopes(["root"]); }));
  auto c = Caller.withScopes("ada", ["xsapp!t1.Bind", "Read"]);
  assert(c.has("Bind") && !c.has("Manage"));
  assert(failsWith(PrivateLinkErrorKind.forbidden, () { c.require(manageScope); }));
  assert(Caller.system.has(adminScope));
  assert(grantScope(["Read"], "Manage") == ["Read", "Bind", "Manage"]);
  assert(revokeScope(["Read", "Bind", "Manage", "Admin"], "Bind") == ["Read", "Admin"]);
  assert(revokeScope(["Read", "Admin"], "Read").length == 0);
}
