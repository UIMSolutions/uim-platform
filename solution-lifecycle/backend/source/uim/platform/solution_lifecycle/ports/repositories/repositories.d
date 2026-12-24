/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.solution_lifecycle.ports.repositories.repositories;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

/// Archives and solutions are found by their "mtaId".
interface IMtaArchiveRepository : ISolutionLifecycleRepository!(MtaArchive, MtaArchiveId) {
}

/// Solutions reference their "archiveId".
interface IMtaRepository : ISolutionLifecycleRepository!(Mta, MtaId) {
}

/// Operations reference "solutionId", "subscriptionId" and "archiveId".
interface IMtaOperationRepository : ISolutionLifecycleRepository!(MtaOperation, MtaOperationId) {
  /// The queued and running operations, oldest first.
  MtaOperation[] findActive(TenantId t);
}

/// Subscriptions reference their "providerTenantId".
interface IMtaSubscriptionRepository : ISolutionLifecycleRepository!(MtaSubscription, MtaSubscriptionId) {
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : ISolutionLifecycleRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : ISolutionLifecycleRepository!(Role, RoleId) {
}

interface IUserAccountRepository : ISolutionLifecycleRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : ISolutionLifecycleRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// All repositories (passed to the interactors as one bundle).
struct SolutionLifecycleRepositories {
  IMtaArchiveRepository archives;
  IMtaRepository solutions;
  IMtaOperationRepository operations;
  IMtaSubscriptionRepository subscriptions;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
