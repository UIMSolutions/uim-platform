/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.responsibility.application.dtos.inputs;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

struct WorkspaceInput {
  string name;
  string description;
  string region;
  string cloudProvider = "aws";
  string tier = "premium";
  string status = "running"; /// on create only (later: SetWorkspaceStatus)
  string url;
  string storageRoot;
  string credentialId;
}

struct ClusterInput {
  string workspaceId;
  string name;
  string description;
  string clusterType = "interactive";
  string sparkVersion = "16.4.x-scala2.12";
  string nodeType = "i3.xlarge";
  string driverNodeType;
  int numWorkers = 2;
  bool autoscaleEnabled;
  int autoscaleMinWorkers = 1;
  int autoscaleMaxWorkers = 8;
  int autoTerminationMinutes = 120;
  bool photonEnabled;
  string[] tags;
}

struct WarehouseInput {
  string workspaceId;
  string name;
  string description;
  string warehouseType = "pro";
  string size = "Small";
  int minClusters = 1;
  int maxClusters = 1;
  int autoStopMinutes = 45;
  bool photonEnabled = true;
  string[] tags;
}

struct NotebookInput {
  string workspaceId;
  string path;
  string name; /// "" = last segment of the path
  string description;
  string language = "python";
  string format = "source";
  string content;
}

struct JobInput {
  string workspaceId;
  string name;
  string description;
  string status = "active";
  string taskType = "notebook";
  string notebookPath;
  string entryPoint;
  string clusterId;
  string warehouseId;
  string schedule;
  string timezone = "UTC";
  int maxRetries;
  int retryIntervalSeconds = 60;
  int timeoutSeconds;
  int maxConcurrentRuns = 1;
  string parameters;
  string emailOnFailure;
}

struct TableInput {
  string workspaceId;
  string catalogName = "main";
  string schemaName = "default";
  string tableName;
  string tableType = "managed";
  string format = "delta";
  string storageLocation;
  string viewDefinition;
  string[] columns;
  string comment;
}

struct DataProductInput {
  string workspaceId;
  string name;
  string description;
  string provider = "SAP";
  string sourceSystem;
  string version_ = "1.0.0";
  string status = "pending";
  string shareMode = "readOnly";
  string targetCatalog = "sap_bdc";
  string targetSchema;
  string[] tags;
}

struct ExperimentInput {
  string workspaceId;
  string name;
  string description;
  string artifactLocation;
  string lifecycleStage = "active";
  string[] tags;
}

struct ModelInput {
  string workspaceId;
  string name;
  string description;
  string experimentId;
  string source;
  string[] tags;
}

struct RoleInput {
  string name;
  string description;
  string[] scopes;
}

/// Create a resource: an optional id ("" = generated) and the input.
struct CreateCommand(TInput) {
  TenantId tenantId;
  Caller caller;
  string id;
  Changes!TInput input;
}

/// Change a resource (PATCH semantics).
struct UpdateCommand(TInput) {
  TenantId tenantId;
  Caller caller;
  string id;
  Changes!TInput changes;
}

/// A create command with every member of the input set (tests, demo data).
CreateCommand!TInput createCommand(TInput)(TenantId t, Caller caller, string id, TInput input) {
  import std.traits : FieldNameTuple;

  CreateCommand!TInput c;
  c.tenantId = t;
  c.caller = caller;
  c.id = id;
  c.input.values = input;
  static foreach (name; FieldNameTuple!TInput)
    c.input.set(name);
  return c;
}

/// An update command changing the given members only.
UpdateCommand!TInput updateCommand(TInput)(TenantId t, Caller caller, string id, TInput values, string[] fields...) {
  UpdateCommand!TInput c;
  c.tenantId = t;
  c.caller = caller;
  c.id = id;
  c.changes.values = values;
  foreach (f; fields)
    c.changes.set(f);
  return c;
}
