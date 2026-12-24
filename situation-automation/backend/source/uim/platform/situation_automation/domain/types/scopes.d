/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Authorization scopes (XSUAA local scope names; the built-in login maps
/// roles to the same names) and the caller of a use case.
///
///   Read     read templates, situations, actions, rules, the KPIs and notifications
///   Process  report and process situations: assign, start, escalate, resolve
///            (optionally running an action), dismiss and reopen; implies Read
///   Manage   create, change and delete templates, actions and rules,
///            activate templates, delete situations, demo content and
///            housekeeping; implies Process
///   Admin    administration: users, roles, the audit log and — in the
///            provider tenant — the tenant registry
module uim.platform.situation_automation.domain.types.scopes;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

enum string readScope = "Read";
enum string processScope = "Process";
enum string manageScope = "Manage";
enum string adminScope = "Admin";

enum string[] knownScopes = [readScope, processScope, manageScope, adminScope];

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
/// Read; Manage implies Process.
string[] normalizeScopes(const string[] scopes) {
  bool[string] wanted;
  foreach (s; scopes) {
    if (s.strip.length == 0)
      continue;
    auto canonical = canonicalScope(s);
    if (canonical.length == 0)
      throw SituationAutomationException.invalid("error.unknownScope", s.strip, knownScopes.join(", "));
    wanted[canonical] = true;
  }
  if (wanted.length)
    wanted[readScope] = true;
  if (manageScope in wanted)
    wanted[processScope] = true;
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
/// (Manage ⊃ Process ⊃ Read; every scope implies Read), else normalizing
/// would grant it again.
string[] revokeScope(const string[] scopes, string scope_) {
  auto s = canonicalScope(scope_);
  if (s.length == 0)
    throw SituationAutomationException.invalid("error.unknownScope", scope_, knownScopes.join(", "));
  string[] drop = [s];
  if (s == readScope)
    drop = knownScopes.dup;
  else if (s == processScope)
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
      throw SituationAutomationException.forbidden("error.missingScope", scope_);
  }
}

///
unittest {
  assert(normalizeScopes(["manage", " admin "]) == ["Read", "Process", "Manage", "Admin"]);
  assert(normalizeScopes(["process"]) == ["Read", "Process"]);
  assert(normalizeScopes([]).length == 0 && normalizeScopes(knownScopes) == knownScopes);
  assert(failsWith(SituationAutomationErrorKind.invalid, () { normalizeScopes(["root"]); }));
  auto c = Caller.withScopes("ada", ["xsapp!t1.Process", "Read"]);
  assert(c.has("Process") && !c.has("Manage"));
  assert(failsWith(SituationAutomationErrorKind.forbidden, () { c.require(manageScope); }));
  assert(Caller.system.has(adminScope));
  assert(grantScope(["Read"], "Manage") == ["Read", "Process", "Manage"]);
  assert(revokeScope(["Read", "Process", "Manage", "Admin"], "Process") == ["Read", "Admin"]);
  assert(revokeScope(["Read", "Admin"], "Read").length == 0);
}
