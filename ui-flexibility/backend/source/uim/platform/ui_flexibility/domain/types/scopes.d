/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Authorization scopes (XSUAA local scope names; the built-in login maps
/// roles to the same names) and the caller of a use case.
///
///   Read         read applications, changes, variants, versions and the flex data
///   Personalize  maintain the own personalization: USER layer changes and
///                variants, personalization settings (end user)
///   Adapt        key user adaptation: CUSTOMER layer changes and variants in
///                the draft (implies Personalize)
///   Publish      activate and discard drafts, reactivate and delete versions
///                (implies Adapt)
///   Manage       register and maintain applications, VENDOR / PARTNER /
///                CUSTOMER_BASE layer content (implies Publish)
///   Admin        administration: users, roles, the audit log, the
///                personalization of other users
module uim.platform.ui_flexibility.domain.types.scopes;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

enum string readScope = "Read";
enum string personalizeScope = "Personalize";
enum string adaptScope = "Adapt";
enum string publishScope = "Publish";
enum string manageScope = "Manage";
enum string adminScope = "Admin";

enum string[] knownScopes = [readScope, personalizeScope, adaptScope, publishScope, manageScope, adminScope];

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
/// Read; Manage → Publish → Adapt → Personalize.
string[] normalizeScopes(const string[] scopes) {
  bool[string] wanted;
  foreach (s; scopes) {
    if (s.strip.length == 0)
      continue;
    auto canonical = canonicalScope(s);
    if (canonical.length == 0)
      throw FlxException.invalid("error.unknownScope", s.strip, knownScopes.join(", "));
    wanted[canonical] = true;
  }
  if (wanted.length)
    wanted[readScope] = true;
  if (manageScope in wanted)
    wanted[publishScope] = true;
  if (publishScope in wanted)
    wanted[adaptScope] = true;
  if (adaptScope in wanted)
    wanted[personalizeScope] = true;
  string[] result;
  foreach (k; knownScopes)
    if (k in wanted)
      result ~= k;
  return result;
}

/// Who calls a use case. `trusted` callers (CLI, GUI, the worker, an HTTP
/// server without authentication) pass every scope check; otherwise the
/// scopes come from the verified token. The use cases check the scopes that
/// depend on the data (the layer of a change, the owner of a personalization);
/// the OData engine checks the scope of the entity set.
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

  /// Scopes are matched exactly or by their local part ("app!t1.Adapt" → Adapt).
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
      throw FlxException.forbidden("error.missingScope", scope_);
  }

  /// True if the caller is the user or may act for other users (Admin).
  bool isOwnerOrAdmin(string userId) const {
    return trusted || user.value == userId || has(adminScope);
  }
}

///
unittest {
  assert(normalizeScopes(["manage", " admin "]) == knownScopes);
  assert(normalizeScopes(["adapt"]) == ["Read", "Personalize", "Adapt"]);
  assert(normalizeScopes(["Admin"]) == ["Read", "Admin"]);
  assert(normalizeScopes([]).length == 0 && normalizeScopes(["Read"]) == ["Read"]);
  assert(canonicalScope("PUBLISH") == "Publish" && canonicalScope("root") == "");
  assert(failsWith(FlxErrorKind.invalid, () { normalizeScopes(["root"]); }));
  auto c = Caller.withScopes("ada", ["xsapp!t1.Adapt", "Read"]);
  assert(c.has("Adapt") && c.has("Read") && !c.has("Publish") && c.isOwnerOrAdmin("ada") && !c.isOwnerOrAdmin("bob"));
  assert(failsWith(FlxErrorKind.forbidden, () { c.require(publishScope); }));
  assert(Caller.system.has(adminScope));
}
