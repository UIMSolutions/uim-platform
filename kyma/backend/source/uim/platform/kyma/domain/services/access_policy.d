/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Authorization model: scopes, delivered roles, password and naming rules.
///
///   KymaViewer       read everything of the tenant
///   KymaDeveloper    namespaces, functions, API rules, services, subscriptions
///   KymaAdmin        runtimes, modules, applications
///   KymaUserAdmin    users and roles
///   KymaTenantAdmin  the tenant registry (effective in the provider tenant only)
module uim.platform.kyma.domain.services.access_policy;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

enum viewerScope = "KymaViewer";
enum developerScope = "KymaDeveloper";
enum adminScope = "KymaAdmin";
enum userAdminScope = "KymaUserAdmin";
enum tenantAdminScope = "KymaTenantAdmin";
/// Granted to the SaaS registry of SAP BTP only; not assignable to roles.
enum callbackScope = "Callback";

immutable string[] knownScopes = [viewerScope, developerScope, adminScope, userAdminScope, tenantAdminScope];

enum administratorRole = "Administrator";

/// UI preferences.
enum defaultTheme = "sap_horizon";
immutable string[] supportedThemes = ["sap_horizon", "sap_horizon_dark", "sap_horizon_hcb", "sap_horizon_hcw"];
immutable string[] supportedDensities = ["auto", "compact", "cozy"];

struct RoleDefinition {
  string id;
  string description;
  string[] scopes;
}

/// The roles every tenant starts with.
RoleDefinition[] builtInRoles() {
  return [
    RoleDefinition(administratorRole, "Full access including users and roles", knownScopes.dup),
    RoleDefinition("Operator", "Runtimes, modules, applications and all workloads",
      [viewerScope, developerScope, adminScope]),
    RoleDefinition("Developer", "Namespaces and workloads", [viewerScope, developerScope]),
    RoleDefinition("Viewer", "Read only", [viewerScope])
  ];
}

/// The union of the scopes of the assigned roles. Only the provider tenant may
/// administer tenants, whatever its roles say.
string[] effectiveScopes(const KymaRole[] roles, const string[] assigned, bool providerTenant) {
  string[] granted;
  foreach (s; knownScopes) {
    if (s == tenantAdminScope && !providerTenant)
      continue;
    if (roles.any!(r => assigned.canFind(r.id.value) && r.scopes.canFind(s)))
      granted ~= s;
  }
  return granted;
}

enum size_t maxPasswordLength = 256;

void validatePassword(string password, size_t minLength, string userName) {
  import std.utf : count;

  void check(bool ok, string message) {
    if (!ok)
      throw new KymaValidationException(message).withCode("PasswordPolicy");
  }

  check(password.length <= maxPasswordLength, "The password is too long");
  check(password.count >= minLength, "The password needs at least " ~ minLength.to!string ~ " characters");
  check(!password.all!(c => c == password[0]), "The password must not repeat a single character");
  check(password.toLower != userName.toLower, "The password must differ from the user name");
}

private bool isIdChar(dchar c) pure nothrow {
  return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')
    || c == '.' || c == '_' || c == '-' || c == '@';
}

/// User names, role ids and tenant ids: letters, digits and ". _ - @".
bool isValidAccessId(string id) pure {
  return id.length > 0 && id.length <= 64 && id.all!(c => isIdChar(c));
}

void validateAccessId(string what, string id) {
  validate(isValidAccessId(id), what ~ " must have 1 to 64 letters, digits or . _ - @");
}

void validateProfile(const ref UserAccount u) {
  validate(u.displayName.length <= 128, "The display name is too long");
  validate(u.email.length == 0 || (u.email.length <= 254 && u.email.count('@') == 1
      && u.email[0] != '@' && u.email[$ - 1] != '@' && !u.email.canFind(' ')), "The e-mail address is invalid");
  validate(supportedLanguages.canFind(u.language), "Unsupported language '" ~ u.language ~ "'");
  validate(supportedThemes.canFind(u.theme), "Unsupported theme '" ~ u.theme ~ "'");
  validate(supportedDensities.canFind(u.density), "Unsupported density '" ~ u.density ~ "'");
}

///
unittest {
  import std.exception : assertThrown;

  mixin(ShowTest!("access policy"));

  KymaRole admin;
  admin.id = RoleId("Administrator");
  admin.scopes = knownScopes.dup;
  assert(effectiveScopes([admin], ["Administrator"], true) == knownScopes);
  assert(!effectiveScopes([admin], ["Administrator"], false).canFind(tenantAdminScope));
  assert(effectiveScopes([admin], ["Other"], true).length == 0);

  validatePassword("correct horse", 10, "ada");
  assertThrown!KymaValidationException(validatePassword("short", 10, "ada"));
  assertThrown!KymaValidationException(validatePassword("aaaaaaaaaaaa", 10, "ada"));
  assertThrown!KymaValidationException(validatePassword("Administrator", 10, "administrator"));
  assert(isValidAccessId("ada@example.com") && !isValidAccessId("a b") && !isValidAccessId("../x"));

  UserAccount u;
  validateProfile(u);
  u.language = "it";
  assertThrown!KymaValidationException(validateProfile(u));
}
