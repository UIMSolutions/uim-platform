/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.responsibility.ports.repositories.repositories;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

interface IWorkspaceRepository : IRspRepository!(Workspace, WorkspaceId) {
}

interface IClusterRepository : IRspRepository!(Cluster, ClusterId) {
}

interface ISqlWarehouseRepository : IRspRepository!(SqlWarehouse, SqlWarehouseId) {
}

interface INotebookRepository : IRspRepository!(Notebook, NotebookId) {
}

interface IJobRepository : IRspRepository!(Job, JobId) {
}

interface IJobRunRepository : IRspRepository!(JobRun, JobRunId) {
}

interface IDeltaTableRepository : IRspRepository!(DeltaTable, DeltaTableId) {
}

interface IDataProductRepository : IRspRepository!(DataProduct, DataProductId) {
}

interface IMlExperimentRepository : IRspRepository!(MlExperiment, MlExperimentId) {
}

interface IMlModelRepository : IRspRepository!(MlModel, MlModelId) {
}

interface IRoleRepository : IRspRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IRspRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IRspRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
}

/// All repositories (passed to the interactors as one bundle).
struct RspRepositories {
  IWorkspaceRepository workspaces;
  IClusterRepository clusters;
  ISqlWarehouseRepository warehouses;
  INotebookRepository notebooks;
  IJobRepository jobs;
  IJobRunRepository runs;
  IDeltaTableRepository tables;
  IDataProductRepository dataProducts;
  IMlExperimentRepository experiments;
  IMlModelRepository models;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
