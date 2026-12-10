/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.destination.ports.repositories.repositories;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

/// Destinations reference their fragments ("fragments") and certificates
/// ("keyStoreId", "trustStoreId").
interface IDestinationRepository : IDstRepository!(Destination, DestinationId) {
}

/// Fragments reference certificates ("keyStoreId", "trustStoreId").
interface IFragmentRepository : IDstRepository!(DestinationFragment, FragmentId) {
}

interface ICertificateRepository : IDstRepository!(Certificate, CertificateId) {
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : IDstRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : IDstRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IDstRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IDstRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// All repositories (passed to the interactors as one bundle).
struct DstRepositories {
  IDestinationRepository destinations;
  IFragmentRepository fragments;
  ICertificateRepository certificates;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
