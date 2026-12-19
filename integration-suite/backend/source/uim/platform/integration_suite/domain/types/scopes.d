/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Authorization scopes (XSUAA local scope names; the built-in login and the
/// service accounts map to the same names) and the caller of a use case.
///
///   Read       integration packages, flows, mappings, API proxies and
///              products, queues, subscriptions, trading partners, the
///              message monitor, webhooks, service accounts, the KPIs
///   Operate    deploy and undeploy integration flows, send test messages,
///              retry failed messages, publish events, purge queues
///              (people and integrating systems)
///   Develop    maintain the integration content: packages, flows, message
///              mappings, API proxies and products, queues, topic
///              subscriptions and trading partners (implies Operate)
///   Configure  webhooks, service accounts and their secrets, deleting
///              message logs, demo content, housekeeping (implies Develop)
///   Admin      users, roles, the audit log and — in the provider tenant —
///              the tenant registry
module uim.platform.integration_suite.domain.types.scopes;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

enum string readScope = "Read";
enum string operateScope = "Operate";
enum string developScope = "Develop";
enum string configureScope = "Configure";
enum string adminScope = "Admin";

enum string[] knownScopes = [readScope, operateScope, developScope, configureScope, adminScope];

/// Scopes a service account may hold (never Admin).
enum string[] accountScopes = [readScope, operateScope, developScope, configureScope];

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
/// Read; Configure implies Develop, Develop implies Operate.
string[] normalizeScopes(const string[] scopes) {
  bool[string] wanted;
  foreach (s; scopes) {
    if (s.strip.length == 0)
      continue;
    auto canonical = canonicalScope(s);
    if (canonical.length == 0)
      throw IsuException.invalid("error.unknownScope", s.strip, knownScopes.join(", "));
    wanted[canonical] = true;
  }
  if (wanted.length)
    wanted[readScope] = true;
  if (configureScope in wanted)
    wanted[developScope] = true;
  if (developScope in wanted)
    wanted[operateScope] = true;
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
/// (Configure ⊃ Develop ⊃ Operate ⊃ Read; every scope implies Read), else
/// normalizing would grant it again.
string[] revokeScope(const string[] scopes, string scope_) {
  auto s = canonicalScope(scope_);
  if (s.length == 0)
    throw IsuException.invalid("error.unknownScope", scope_, knownScopes.join(", "));
  string[] drop = [s];
  if (s == readScope)
    drop = knownScopes.dup;
  else if (s == operateScope)
    drop ~= [developScope, configureScope];
  else if (s == developScope)
    drop ~= configureScope;
  return normalizeScopes(normalizeScopes(scopes).filter!(x => !drop.canFind(x)).array);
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

  /// Scopes are matched exactly or by their local part ("app!t1.Operate" → Operate).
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
      throw IsuException.forbidden("error.missingScope", scope_);
  }
}

///
unittest {
  assert(normalizeScopes(["configure", " admin "]) == ["Read", "Operate", "Develop", "Configure", "Admin"]);
  assert(normalizeScopes(["develop"]) == ["Read", "Operate", "Develop"]);
  assert(normalizeScopes(["Operate"]) == ["Read", "Operate"]);
  assert(normalizeScopes(knownScopes) == knownScopes);
  assert(normalizeScopes([]).length == 0 && normalizeScopes(["Read"]) == ["Read"]);
  assert(canonicalScope("CONFIGURE") == "Configure" && canonicalScope("root") == "");
  assert(failsWith(IsuErrorKind.invalid, () { normalizeScopes(["root"]); }));
  auto c = Caller.withScopes("ada", ["xsapp!t1.Develop", "Read"]);
  assert(c.has("Develop") && c.has("Read") && !c.has("Configure"));
  assert(failsWith(IsuErrorKind.forbidden, () { c.require(configureScope); }));
  assert(Caller.system.has(adminScope));
  assert(grantScope(["Read"], "Develop") == ["Read", "Operate", "Develop"]);
  assert(revokeScope(["Read", "Operate", "Develop", "Configure"], "Operate") == ["Read"]);
  assert(revokeScope(["Read", "Operate", "Develop", "Configure", "Admin"], "Develop") == ["Read", "Operate", "Admin"]);
  assert(revokeScope(["Read", "Admin"], "Read").length == 0);
}
