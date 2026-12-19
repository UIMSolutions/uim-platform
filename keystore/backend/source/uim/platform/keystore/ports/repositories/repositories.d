/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.keystore.ports.repositories.repositories;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

interface IKeystoreRepository : IKstRepository!(Keystore, KeystoreId) {
}

/// Key entries reference their keystore ("keystoreId").
interface IKeyEntryRepository : IKstRepository!(KeyEntry, KeyEntryId) {
}

/// Stored passwords may reference a keystore ("keystoreId").
interface IKeyPasswordRepository : IKstRepository!(KeyPassword, KeyPasswordId) {
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : IKstRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : IKstRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IKstRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IKstRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// All repositories (passed to the interactors as one bundle).
struct KstRepositories {
  IKeystoreRepository keystores;
  IKeyEntryRepository entries;
  IKeyPasswordRepository passwords;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
