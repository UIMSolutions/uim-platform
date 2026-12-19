/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the keystores, key entries and stored passwords, of
/// the lookup (what consuming applications call), of the tenant registry
/// and of the housekeeping.
module uim.platform.keystore.ports.usecases.keystore;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

/// Keystores (read: Read — never their content or password; write:
/// Manage). Names are unique per level and owner; the file must match its
/// format; quotas of the tenant's plan. Deleting a keystore deletes its
/// entries.
interface IManageKeystores : IManageResource!(Keystore, KeystoreId, KeystoreInput) {
}

/// Key entries of a keystore (read: Read — never their content; write:
/// Manage). Aliases are unique per keystore; certificates and keys are
/// read on import.
interface IManageKeyEntries : IManageResource!(KeyEntry, KeyEntryId, KeyEntryInput) {
}

/// Stored passwords (read: Read — never their value; write: Manage).
/// Aliases are unique per account and application.
interface IManageKeyPasswords : IManageResource!(KeyPassword, KeyPasswordId, KeyPasswordInput) {
}

/// What consuming applications call (Lookup). Every call is counted and audited.
interface ILookupKeystores {
  /// A keystore by name in the SAP lookup order (subscription → application
  /// → account) with its file, password and entries.
  LookupResult resolve(LookupRequest r);
  /// A keystore by id with its file, password and entries.
  LookupResult download(TenantId t, KeystoreId id, const Caller caller);
  /// A stored password by alias, account and application.
  PasswordResult readPassword(PasswordRequest r);
  /// A stored password by id.
  PasswordResult readPasswordById(TenantId t, KeyPasswordId id, const Caller caller);
}

/// The tenant registry (Admin of the provider tenant). Creating an entry
/// onboards the tenant (built-in roles, its administrator); deleting one
/// offboards it (all its data is removed).
interface IManageTenants : IManageResource!(TenantEntry, TenantEntryId, TenantInput) {
  /// The entry of a tenant (TenantEntry.init if it is not registered).
  TenantEntry entryOf(TenantId t);
  /// Is the tenant usable (not suspended)?
  bool isActive(TenantId t);
  /// The quotas of a tenant (unregistered: unlimited).
  TenantQuota quotaOf(TenantId t);
  /// Active registered tenants (worker).
  string[] activeTenants();
  /// The provider tenant.
  TenantId provider();
}

/// Periodic work of a tenant.
interface IHousekeeping {
  /// Count expired and expiring key entries and purge the audit log beyond
  /// its retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
