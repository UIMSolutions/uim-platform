/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Authorization scopes (XSUAA local scope names; the built-in login maps
/// roles to the same names) and the caller of a use case.
///
///   Read       read the plan catalog, instances, bindings (without
///              credentials), access rules, backups and the KPIs
///   Operate    operate instances: start and stop them, bind applications
///              and read their credentials, read and write cache entries,
///              create and restore backups (developers and operators)
///   Provision  provision and change instances (size, version, settings),
///              maintain access rules, flush and delete instances
///              (implies Operate)
///   Configure  maintain the service plan catalog; housekeeping and demo
///              content (implies Provision)
///   Admin      administration: users, roles and the audit log
module uim.platform.alert_notification.domain.types.scopes;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

enum string readScope = "Read";
enum string operateScope = "Operate";
enum string provisionScope = "Provision";
enum string configureScope = "Configure";
enum string adminScope = "Admin";

enum string[] knownScopes = [readScope, operateScope, provisionScope, configureScope, adminScope];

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
/// Read; Configure implies Provision, Provision implies Operate.
string[] normalizeScopes(const string[] scopes) {
  bool[string] wanted;
  foreach (s; scopes) {
    if (s.strip.length == 0)
      continue;
    auto canonical = canonicalScope(s);
    if (canonical.length == 0)
      throw AnsException.invalid("error.unknownScope", s.strip, knownScopes.join(", "));
    wanted[canonical] = true;
  }
  if (wanted.length)
    wanted[readScope] = true;
  if (configureScope in wanted)
    wanted[provisionScope] = true;
  if (provisionScope in wanted)
    wanted[operateScope] = true;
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

  /// Scopes are matched exactly or by their local part ("app!t1.Provision" → Provision).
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
      throw AnsException.forbidden("error.missingScope", scope_);
  }
}

///
unittest {
  assert(normalizeScopes(["configure", " admin "]) == ["Read", "Operate", "Provision", "Configure", "Admin"]);
  assert(normalizeScopes(["operate"]) == ["Read", "Operate"]);
  assert(normalizeScopes(["Provision"]) == ["Read", "Operate", "Provision"]);
  assert(normalizeScopes(knownScopes) == knownScopes);
  assert(normalizeScopes([]).length == 0 && normalizeScopes(["Read"]) == ["Read"]);
  assert(canonicalScope("PROVISION") == "Provision" && canonicalScope("root") == "");
  assert(failsWith(AnsErrorKind.invalid, () { normalizeScopes(["root"]); }));
  auto c = Caller.withScopes("ada", ["xsapp!t1.Provision", "Read"]);
  assert(c.has("Provision") && c.has("Read") && !c.has("Configure"));
  assert(failsWith(AnsErrorKind.forbidden, () { c.require(configureScope); }));
  assert(Caller.system.has(adminScope));
}
