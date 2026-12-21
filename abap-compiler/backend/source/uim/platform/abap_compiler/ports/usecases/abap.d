/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the ABAP development: the program repository, the
/// compiler, compilation jobs, the tenant registry and the housekeeping.
module uim.platform.abap_compiler.ports.usecases.abap;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

/// Programs of the repository (read: Read; write: Develop). Names are
/// unique per tenant; quotas of the tenant's plan. Deleting a program
/// deletes its compilation jobs.
interface IManagePrograms : IManageResource!(AbapProgram, AbapProgramId, ProgramInput) {
}

/// The compiler (Compile). Every run is stored as a compilation job,
/// counted against the daily quota and audited.
interface ICompile {
  CompilationJob compile(CompileRequest r);
}

/// Compilation jobs (read: Read; delete: Develop).
interface IManageJobs {
  CompilationJob get(TenantId t, CompilationJobId id, const Caller caller);
  /// Newest first.
  CompilationJob[] list(TenantId t, const Caller caller);
  void remove(TenantId t, CompilationJobId id, const Caller caller);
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
  /// Purge compilation jobs beyond their retention and the audit log beyond its retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
