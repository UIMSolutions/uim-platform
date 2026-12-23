/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.private_link.ports.repositories.repositories;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

/// Endpoints and bindings reference their instance ("serviceInstanceId").
interface IServiceInstanceRepository : IPrivateLinkRepository!(ServiceInstance, ServiceInstanceId) {
}

interface IPrivateEndpointRepository : IPrivateLinkRepository!(PrivateEndpoint, PrivateEndpointId) {
}

interface IServiceBindingRepository : IPrivateLinkRepository!(ServiceBinding, ServiceBindingId) {
  /// Number of active bindings of the tenant (quota).
  size_t countActive(TenantId t);
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : IPrivateLinkRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : IPrivateLinkRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IPrivateLinkRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IPrivateLinkRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// Metadata of the stored files.
interface IStoredFileRepository : IPrivateLinkRepository!(StoredFile, StoredFileId) {
  /// Sum of the sizes of the tenant's files (quota).
  long totalBytes(TenantId t);
}

/// All repositories (passed to the interactors as one bundle).
struct PrivateLinkRepositories {
  IServiceInstanceRepository instances;
  IPrivateEndpointRepository endpoints;
  IServiceBindingRepository bindings;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
  IStoredFileRepository files;
}
