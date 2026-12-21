/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.abap_compiler.ports.repositories.repositories;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

interface IAbapProgramRepository : IAbapRepository!(AbapProgram, AbapProgramId) {
  /// The program of a name (case insensitive), or AbapProgram.init.
  AbapProgram findByName(TenantId t, string name);
}

/// Compilation jobs reference their program ("programId").
interface ICompilationJobRepository : IAbapRepository!(CompilationJob, CompilationJobId) {
  /// Jobs started at or after since (std time).
  size_t countSince(TenantId t, long since);
  /// Jobs started before the cut-off are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : IAbapRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : IAbapRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IAbapRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IAbapRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// All repositories (passed to the interactors as one bundle).
struct AbapRepositories {
  IAbapProgramRepository programs;
  ICompilationJobRepository jobs;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
