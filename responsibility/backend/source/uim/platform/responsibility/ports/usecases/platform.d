/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the platform: workspaces, compute (clusters, SQL
/// warehouses), notebooks, jobs and runs, data (tables, data products),
/// machine learning (experiments, models) and the housekeeping.
module uim.platform.responsibility.ports.usecases.platform;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

interface IManageWorkspaces : IManageResource!(Workspace, WorkspaceId, WorkspaceInput) {
  /// running ⇄ stopped, failed → provisioning … (Manage). Stopping a
  /// workspace terminates its clusters and stops its SQL warehouses.
  Workspace setStatus(TenantId t, WorkspaceId id, string status, const Caller caller);
}

interface IManageClusters : IManageResource!(Cluster, ClusterId, ClusterInput) {
  /// Start a terminated cluster (owner with Develop, others need Operate).
  Cluster start(TenantId t, ClusterId id, const Caller caller);
  Cluster terminate(TenantId t, ClusterId id, const Caller caller);
  Cluster restart(TenantId t, ClusterId id, const Caller caller);
  Cluster resize(TenantId t, ClusterId id, int numWorkers, const Caller caller);
}

interface IManageWarehouses : IManageResource!(SqlWarehouse, SqlWarehouseId, WarehouseInput) {
  /// Start / stop a SQL warehouse (Operate).
  SqlWarehouse start(TenantId t, SqlWarehouseId id, const Caller caller);
  SqlWarehouse stop(TenantId t, SqlWarehouseId id, const Caller caller);
}

interface IManageNotebooks : IManageResource!(Notebook, NotebookId, NotebookInput) {
}

interface IManageJobs : IManageResource!(Job, JobId, JobInput) {
  /// Trigger a run (owner with Develop, others need Operate). The run starts
  /// at once or waits (queued) while maxConcurrentRuns runs are running.
  JobRun run(TenantId t, JobId id, string parameters, const Caller caller);
}

/// Job runs are created by IManageJobs.run and IManageRuns.retry only.
interface IManageRuns {
  JobRun get(TenantId t, JobRunId id, const Caller caller);
  JobRun[] list(TenantId t, const Caller caller);
  /// Withdraw a queued or running run (owner with Develop, others need Operate).
  JobRun cancel(TenantId t, JobRunId id, const Caller caller);
  /// A new attempt of a failed or timed-out run (owner with Develop, others need Operate).
  JobRun retry(TenantId t, JobRunId id, const Caller caller);
  /// Report a state like an executor: running, succeeded, failed, timedOut, skipped (Operate).
  JobRun setState(TenantId t, JobRunId id, string state, string message, const Caller caller);
  /// Remove a finished run (Manage).
  void remove(TenantId t, JobRunId id, const Caller caller);
}

interface IManageTables : IManageResource!(DeltaTable, DeltaTableId, TableInput) {
}

interface IManageDataProducts : IManageResource!(DataProduct, DataProductId, DataProductInput) {
  /// Synchronize the share into the target schema (Operate): available, lastSyncAt.
  DataProduct sync(TenantId t, DataProductId id, const Caller caller);
}

interface IManageExperiments : IManageResource!(MlExperiment, MlExperimentId, ExperimentInput) {
}

interface IManageModels : IManageResource!(MlModel, MlModelId, ModelInput) {
  /// Move the latest version to a stage (production / archived need Operate).
  MlModel transitionStage(TenantId t, MlModelId id, string stage, const Caller caller);
  /// Register a new version from an artifact (owner with Develop, others need Operate).
  MlModel registerVersion(TenantId t, MlModelId id, string source, const Caller caller);
}

/// Periodic clean-up of a tenant.
interface IHousekeeping {
  /// Purge the audit log and finished runs beyond their retention, time out
  /// overdue runs, terminate idle clusters and stop idle SQL warehouses.
  HousekeepingResult run(TenantId t, UserId actor);
}
