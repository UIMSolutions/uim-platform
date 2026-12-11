/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.customer_identity.ports.repositories.repositories;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

interface ICatalogRepository : ICidRepository!(Catalog, CatalogId) {
}

/// Commands reference their catalog ("catalogId").
interface ICommandRepository : ICidRepository!(Command, CommandId) {
}

/// Input sets, schedules, triggers and executions reference their command ("commandId").
interface IInputSetRepository : ICidRepository!(InputSet, InputSetId) {
}

interface IExecutionRepository : ICidRepository!(Execution, ExecutionId) {
  /// Executions started at or after since (std time).
  size_t countSince(TenantId t, long since);
}

interface IScheduleRepository : ICidRepository!(Schedule, ScheduleId) {
}

interface ITriggerRepository : ICidRepository!(Trigger, TriggerId) {
}

interface IServiceAccountRepository : ICidRepository!(ServiceAccount, ServiceAccountId) {
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : ICidRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : ICidRepository!(Role, RoleId) {
}

interface IUserAccountRepository : ICidRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : ICidRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// All repositories (passed to the interactors as one bundle).
struct CidRepositories {
  ICatalogRepository catalogs;
  ICommandRepository commands;
  IInputSetRepository inputSets;
  IExecutionRepository executions;
  IScheduleRepository schedules;
  ITriggerRepository triggers;
  IServiceAccountRepository accounts;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
