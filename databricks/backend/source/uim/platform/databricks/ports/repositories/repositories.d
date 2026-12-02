/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.databricks.ports.repositories.repositories;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

interface IWorkspaceRepository : IDbxRepository!(Workspace, WorkspaceId) {
}

interface IClusterRepository : IDbxRepository!(Cluster, ClusterId) {
}

interface ISqlWarehouseRepository : IDbxRepository!(SqlWarehouse, SqlWarehouseId) {
}

interface INotebookRepository : IDbxRepository!(Notebook, NotebookId) {
}

interface IJobRepository : IDbxRepository!(Job, JobId) {
}

interface IJobRunRepository : IDbxRepository!(JobRun, JobRunId) {
}

interface IDeltaTableRepository : IDbxRepository!(DeltaTable, DeltaTableId) {
}

interface IDataProductRepository : IDbxRepository!(DataProduct, DataProductId) {
}

interface IMlExperimentRepository : IDbxRepository!(MlExperiment, MlExperimentId) {
}

interface IMlModelRepository : IDbxRepository!(MlModel, MlModelId) {
}

interface IRoleRepository : IDbxRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IDbxRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IDbxRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
}

/// All repositories (passed to the interactors as one bundle).
struct DbxRepositories {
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
