/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports: login, own profile, users, roles, tenants. Errors are KymaExceptions.
module uim.platform.kyma.ports.usecases.access;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

interface IAuthenticateUseCase {
  /// Check the credentials (401 with one answer for every reason).
  AccessSession login(LoginRequest request);
  /// Continue a session: the user must exist, be unlocked and still carry the
  /// stamp. Roles are read again, so changes apply immediately.
  AccessSession resume(TenantId tenantId, UserAccountId user, string securityStamp);
  /// Change the own password. All other sessions of the user end.
  AccessSession changePassword(TenantId tenantId, UserAccountId user, string current, string newPassword);
  AccessSession updateProfile(TenantId tenantId, UserAccountId user, ProfileSpec profile);
}

interface IManageUsersUseCase {
  UserAccount[] list(KymaCaller caller);
  UserAccount get(KymaCaller caller, UserAccountId id);
  /// password "" generates one; `initialPassword` receives it.
  UserAccount create(KymaCaller caller, string id, UserSpec spec, string password, out string initialPassword);
  UserAccount update(KymaCaller caller, UserAccountId id, UserSpec spec);
  /// Set an initial password ("" = generate) the user has to change. Returns it.
  string resetPassword(KymaCaller caller, UserAccountId id, string password);
  /// End a temporary or administrative lock.
  UserAccount unlock(KymaCaller caller, UserAccountId id);
  void remove(KymaCaller caller, UserAccountId id);
}

interface IManageRolesUseCase {
  KymaRole[] list(KymaCaller caller);
  KymaRole get(KymaCaller caller, RoleId id);
  KymaRole create(KymaCaller caller, string id, RoleSpec spec);
  KymaRole update(KymaCaller caller, RoleId id, RoleSpec spec);
  void remove(KymaCaller caller, RoleId id);
}

interface IManageTenantsUseCase {
  TenantEntry[] list(KymaCaller caller);
  TenantEntry get(KymaCaller caller, TenantEntryId id);
  /// Onboard a tenant with the delivered roles and an administrator.
  TenantEntry create(KymaCaller caller, CreateTenantRequest request, out string initialPassword);
  TenantEntry rename(KymaCaller caller, TenantEntryId id, string name);
  TenantEntry setStatus(KymaCaller caller, TenantEntryId id, TenantStatus status);
  /// Delete a suspended tenant and all its data.
  void remove(KymaCaller caller, TenantEntryId id);
}

/// What the technical adapters need to know about tenants.
interface ITenantDirectory {
  TenantId provider();
  bool isProvider(TenantId tenantId);
  bool isKnown(TenantId tenantId);
  bool isActive(TenantId tenantId);
  string nameOf(TenantId tenantId);
  TenantId[] activeTenants();
  /// Register a tenant without users (external identity provider, open mode).
  void ensure(TenantId tenantId, string name = "");
  /// Set up the provider tenant and its first administrator. Returns the
  /// generated password, "" if there was nothing to create or one was given.
  string bootstrap(string adminUser, string adminPassword);
}
