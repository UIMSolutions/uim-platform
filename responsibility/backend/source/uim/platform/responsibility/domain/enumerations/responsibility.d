/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business enumerations. String valued: the value is the API and storage
/// representation (parse with parseDomainEnum, case and "-"/"_" insensitive).
module uim.platform.responsibility.domain.enumerations.responsibility;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

/// Operational state of a workspace. Only running workspaces start compute
/// (clusters, SQL warehouses) and run jobs.
enum WorkspaceStatus : string {
  provisioning = "provisioning",
  running = "running",
  stopped = "stopped",
  failed = "failed"
}

enum WorkspaceTier : string {
  standard = "standard",
  premium = "premium",
  enterprise = "enterprise"
}

enum CloudProvider : string {
  aws = "aws",
  azure = "azure",
  gcp = "gcp"
}

/// Life cycle of a cluster (see domain.services.compute):
///   terminated → pending → running ⇄ restarting | resizing; → terminating → terminated; any → error
enum ClusterState : string {
  pending = "pending",
  running = "running",
  restarting = "restarting",
  resizing = "resizing",
  terminating = "terminating",
  terminated = "terminated",
  error_ = "error"
}

/// all-purpose (interactive), job or pipeline (Delta Live Tables) compute.
enum ClusterType : string {
  interactive = "interactive",
  job = "job",
  pipeline = "pipeline"
}

enum NotebookLanguage : string {
  python = "python",
  scala = "scala",
  r = "r",
  sql = "sql"
}

/// Export / storage format of a notebook.
enum NotebookFormat : string {
  source = "source",
  jupyter = "jupyter",
  html = "html",
  dbc = "dbc"
}

/// A paused job keeps its schedule but cannot be run.
enum JobStatus : string {
  active = "active",
  paused = "paused"
}

/// What a job runs.
enum JobTaskType : string {
  notebook = "notebook", /// a workspace notebook (notebookPath)
  sparkJar = "spark-jar", /// main class of a JAR (entryPoint)
  sparkPython = "spark-python", /// a Python file (entryPoint)
  pipeline = "pipeline", /// a Delta Live Tables pipeline (entryPoint = pipeline id)
  sql = "sql" /// a SQL query on a SQL warehouse (warehouseId, entryPoint = query)
}

/// Life cycle of a job run (see domain.services.runs):
///   queued → running → succeeded | failed | timedOut;  queued | running → cancelled;  queued → skipped
enum RunState : string {
  queued = "queued", /// waiting for a free slot (maxConcurrentRuns)
  running = "running",
  succeeded = "succeeded",
  failed = "failed",
  timedOut = "timedOut",
  cancelled = "cancelled",
  skipped = "skipped"
}

enum RunTrigger : string {
  manual = "manual", /// started by a user (RunJob)
  periodic = "periodic", /// started by the schedule
  retry = "retry" /// a repair of a failed or timed-out run
}

enum TableType : string {
  managed = "managed", /// storage managed by Unity Catalog
  external = "external", /// data in an external location (storageLocation)
  view = "view" /// a query over other tables (viewDefinition)
}

enum TableFormat : string {
  delta = "delta",
  parquet = "parquet",
  csv = "csv",
  json = "json",
  orc = "orc",
  avro = "avro",
  text = "text"
}

/// Availability of an SAP BDC data product in the workspace.
enum DataProductStatus : string {
  pending = "pending", /// shared, not yet synchronized
  available = "available",
  unavailable = "unavailable"
}

enum ShareMode : string {
  readOnly = "readOnly",
  readWrite = "readWrite"
}

enum ExperimentStage : string {
  active = "active",
  archived = "archived"
}

/// Stage of the latest version of a registered model (see domain.services.models).
enum ModelStage : string {
  none_ = "none",
  staging = "staging",
  production = "production",
  archived = "archived"
}

enum WarehouseType : string {
  classic = "classic",
  pro = "pro",
  serverless = "serverless"
}

/// T-shirt sizes of SQL warehouses (cluster size of one warehouse cluster).
enum WarehouseSize : string {
  xxSmall = "2X-Small",
  xSmall = "X-Small",
  small = "Small",
  medium = "Medium",
  large = "Large",
  xLarge = "X-Large",
  xxLarge = "2X-Large",
  xxxLarge = "3X-Large",
  xxxxLarge = "4X-Large"
}

enum WarehouseState : string {
  starting = "starting",
  running = "running",
  stopping = "stopping",
  stopped = "stopped"
}

enum LogSeverity : string {
  info = "info",
  warning = "warning",
  error = "error"
}

/// Area of an audit log entry (derived from the event type).
enum LogCategory : string {
  security = "security", /// login, password, tokens
  administration = "administration", /// users, roles, log purge
  configuration = "configuration", /// workspaces, clusters, SQL warehouses
  development = "development", /// notebooks, jobs, experiments, models
  operations = "operations", /// job runs, starting and stopping compute
  data = "data", /// tables and data products
  system = "system" /// start, demo content, housekeeping
}

/// Spark runtime versions offered by the UI (others may be used).
enum string[] knownSparkVersions = ["15.4.x-scala2.12", "16.4.x-scala2.12", "17.3.x-scala2.13", "17.3.x-photon-scala2.13"];

/// Node types offered by the UI (others may be used).
enum string[] knownNodeTypes = ["i3.xlarge", "i3.2xlarge", "m5d.xlarge", "r5d.2xlarge", "Standard_DS3_v2",
    "Standard_E8ds_v5", "n2-highmem-4"];

/// Regions offered by the UI (others may be used).
enum string[] knownRegions = ["eu-central-1", "eu-west-1", "us-east-1", "westeurope", "germanywestcentral",
    "europe-west3"];
