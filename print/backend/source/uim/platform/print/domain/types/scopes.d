/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Authorization scopes (XSUAA local scope names; the built-in login maps
/// roles to the same names) and the caller of a use case.
///
///   Read     read queues, printers, documents, print clients, tasks and KPIs
///   Print    upload documents and submit print tasks; cancel or change the
///            own pending tasks and delete the own documents (business users,
///            sending applications)
///   Operate  operate the print service: cancel, retry and set the status of
///            every task, pause and resume queues, set the printer status
///            (implies Print)
///   Manage   maintain queues, printers and print clients, issue client
///            tokens, delete any document, demo content (implies Operate)
///   Admin    administration: users, roles and the audit log
module uim.platform.print.domain.types.scopes;

import uim.platform.print;

mixin(ShowModule!());

@safe:

enum string readScope = "Read";
enum string printScope = "Print";
enum string operateScope = "Operate";
enum string manageScope = "Manage";
enum string adminScope = "Admin";

enum string[] knownScopes = [readScope, printScope, operateScope, manageScope, adminScope];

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
/// Read; Manage → Operate → Print.
string[] normalizeScopes(const string[] scopes) {
  bool[string] wanted;
  foreach (s; scopes) {
    if (s.strip.length == 0)
      continue;
    auto canonical = canonicalScope(s);
    if (canonical.length == 0)
      throw PrtException.invalid("error.unknownScope", s.strip, knownScopes.join(", "));
    wanted[canonical] = true;
  }
  if (wanted.length)
    wanted[readScope] = true;
  if (manageScope in wanted)
    wanted[operateScope] = true;
  if (operateScope in wanted)
    wanted[printScope] = true;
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
/// of a task or document).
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

  /// Scopes are matched exactly or by their local part ("app!t1.Print" → Print).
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
      throw PrtException.forbidden("error.missingScope", scope_);
  }

  /// The owner may act with `own` (e.g. Print); everybody else needs `others` (e.g. Operate).
  void requireOwnerOr(UserId owner, string own, string others) const {
    if (trusted)
      return;
    if (owner == user && has(own))
      return;
    if (!has(others))
      throw PrtException.forbidden(owner == user ? "error.missingScope" : "error.notOwner", owner == user ? own : others);
  }
}

///
unittest {
  assert(normalizeScopes(["manage", " admin "]) == knownScopes);
  assert(normalizeScopes(["operate"]) == ["Read", "Print", "Operate"]);
  assert(normalizeScopes(["Admin"]) == ["Read", "Admin"]);
  assert(normalizeScopes([]).length == 0 && normalizeScopes(["Read"]) == ["Read"]);
  assert(canonicalScope("PRINT") == "Print" && canonicalScope("root") == "");
  assert(failsWith(PrtErrorKind.invalid, () { normalizeScopes(["root"]); }));
  auto c = Caller.withScopes("ada", ["xsapp!t1.Print", "Read"]);
  assert(c.has("Print") && c.has("Read") && !c.has("Operate"));
  c.requireOwnerOr(UserId("ada"), printScope, operateScope);
  assert(failsWith(PrtErrorKind.forbidden, () { c.requireOwnerOr(UserId("bob"), printScope, operateScope); }));
  assert(failsWith(PrtErrorKind.forbidden, () { c.require(manageScope); }));
  assert(Caller.system.has(adminScope));
}
