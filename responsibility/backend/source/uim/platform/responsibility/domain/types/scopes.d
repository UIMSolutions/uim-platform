/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Authorization scopes (XSUAA local scope names; the built-in login maps
/// roles to the same names) and the caller of a use case.
///
///   Read     read every object of the tenant and the KPIs
///   Develop  data engineering and data science: create notebooks, jobs,
///            tables, experiments and models; change and delete the own ones;
///            start the own clusters and run the own jobs
///   Operate  operate the platform: start and stop every cluster and SQL
///            warehouse, run and cancel every job, report run states, sync
///            data products, promote models to production (implies Develop)
///   Manage   maintain workspaces, clusters, SQL warehouses and data
///            products; change or delete any object; housekeeping and demo
///            content (implies Operate)
///   Admin    administration: users, roles and the audit log
module uim.platform.responsibility.domain.types.scopes;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

enum string readScope = "Read";
enum string developScope = "Develop";
enum string operateScope = "Operate";
enum string manageScope = "Manage";
enum string adminScope = "Admin";

enum string[] knownScopes = [readScope, developScope, operateScope, manageScope, adminScope];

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
/// Read; Manage → Operate → Develop.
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
  if (manageScope in wanted)
    wanted[operateScope] = true;
  if (operateScope in wanted)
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
/// the entity set; the use cases check what depends on the data (the owner
/// of a notebook, job, table, experiment or model).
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

  /// Scopes are matched exactly or by their local part ("app!t1.Develop" → Develop).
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

  /// The owner may act with `own` (e.g. Develop); everybody else needs `others` (e.g. Manage).
  void requireOwnerOr(UserId owner, string own, string others) const {
    if (trusted)
      return;
    if (owner == user && has(own))
      return;
    if (!has(others))
      throw RspException.forbidden(owner == user ? "error.missingScope" : "error.notOwner", owner == user ? own : others);
  }
}

///
unittest {
  assert(normalizeScopes(["manage", " admin "]) == knownScopes);
  assert(normalizeScopes(["operate"]) == ["Read", "Develop", "Operate"]);
  assert(normalizeScopes(["Admin"]) == ["Read", "Admin"]);
  assert(normalizeScopes([]).length == 0 && normalizeScopes(["Read"]) == ["Read"]);
  assert(canonicalScope("DEVELOP") == "Develop" && canonicalScope("root") == "");
  assert(failsWith(RspErrorKind.invalid, () { normalizeScopes(["root"]); }));
  auto c = Caller.withScopes("ada", ["xsapp!t1.Develop", "Read"]);
  assert(c.has("Develop") && c.has("Read") && !c.has("Operate"));
  c.requireOwnerOr(UserId("ada"), developScope, manageScope);
  assert(failsWith(RspErrorKind.forbidden, () { c.requireOwnerOr(UserId("bob"), developScope, manageScope); }));
  assert(failsWith(RspErrorKind.forbidden, () { c.require(manageScope); }));
  assert(Caller.system.has(adminScope));
}
