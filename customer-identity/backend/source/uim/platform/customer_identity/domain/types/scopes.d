/// Authorization scopes (XSUAA local scope names; the built-in login and the
/// applications (service accounts) map to the same names) and the caller
/// of a use case.
///
///   Read          customers, their sessions, identities, consents and
///                 activity, the configuration and the KPIs
///   Authenticate  the customer flows of sites and apps: registration,
///                 e-mail verification, login (password and social),
///                 session checks, logout, password reset, the customer's
///                 own password and consents
///   Support       customer care: lock and unlock customers, send password
///                 resets and verification codes, revoke sessions, record
///                 or withdraw consents on behalf of a customer
///   Manage        create, change and erase customers, link and unlink
///                 social identities, export customer data (implies
///                 Support and Authenticate)
///   Configure     identity providers, screen sets, site policies, consent
///                 statements, applications, demo content and housekeeping
///                 (implies Manage)
///   Admin         users, roles, the audit log and — in the provider
///                 tenant — the tenant registry
module uim.platform.customer_identity.domain.types.scopes;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

enum string readScope = "Read";
enum string authenticateScope = "Authenticate";
enum string supportScope = "Support";
enum string manageScope = "Manage";
enum string configureScope = "Configure";
enum string adminScope = "Admin";

enum string[] knownScopes = [readScope, authenticateScope, supportScope, manageScope, configureScope, adminScope];

/// Scopes an application (service account) may hold (never Configure or Admin).
enum string[] accountScopes = [readScope, authenticateScope, supportScope, manageScope];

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
/// Read; Configure implies Manage, Manage implies Support and Authenticate.
string[] normalizeScopes(const string[] scopes) {
  bool[string] wanted;
  foreach (s; scopes) {
    if (s.strip.length == 0)
      continue;
    auto canonical = canonicalScope(s);
    if (canonical.length == 0)
      throw CidException.invalid("error.unknownScope", s.strip, knownScopes.join(", "));
    wanted[canonical] = true;
  }
  if (wanted.length)
    wanted[readScope] = true;
  if (configureScope in wanted)
    wanted[manageScope] = true;
  if (manageScope in wanted) {
    wanted[supportScope] = true;
    wanted[authenticateScope] = true;
  }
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

  /// A caller with the given scopes (token of the built-in login, an application or XSUAA).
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

  /// A mutable copy (commands take a Caller by value).
  Caller copy() const {
    return Caller(user, scopes.dup, trusted);
  }

  void require(string scope_) const {
    if (!has(scope_))
      throw CidException.forbidden("error.missingScope", scope_);
  }

  /// One of the scopes is needed (e.g. Authenticate for a site, Support for care agents).
  void requireAny(string a, string b) const {
    if (!has(a) && !has(b))
      throw CidException.forbidden("error.missingScope", a ~ " | " ~ b);
  }
}

///
unittest {
  assert(normalizeScopes(["configure", " admin "]) == knownScopes);
  assert(normalizeScopes(["manage"]) == ["Read", "Authenticate", "Support", "Manage"]);
  assert(normalizeScopes(["Support"]) == ["Read", "Support"]);
  assert(normalizeScopes(["Authenticate"]) == ["Read", "Authenticate"]);
  assert(normalizeScopes(knownScopes) == knownScopes);
  assert(normalizeScopes([]).length == 0 && normalizeScopes(["Read"]) == ["Read"]);
  assert(canonicalScope("CONFIGURE") == "Configure" && canonicalScope("root") == "");
  assert(failsWith(CidErrorKind.invalid, () { normalizeScopes(["root"]); }));
  auto c = Caller.withScopes("ada", ["xsapp!t1.Support", "Read"]);
  assert(c.has("Support") && c.has("Read") && !c.has("Manage"));
  assert(failsWith(CidErrorKind.forbidden, () { c.require(manageScope); }));
  c.requireAny(authenticateScope, supportScope);
  assert(failsWith(CidErrorKind.forbidden, () { Caller.withScopes("x", ["Read"]).requireAny(authenticateScope, supportScope); }));
  assert(Caller.system.has(adminScope));
}
