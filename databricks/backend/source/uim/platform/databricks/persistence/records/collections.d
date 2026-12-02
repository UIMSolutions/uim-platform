/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Document collections. A record is a flat JSON object: the audit fields
/// (id, tenantId, createdAt/By, updatedAt/By — std time) plus the entity
/// attributes under their API names (references such as "workspaceId",
/// "clusterId", "jobId" or "experimentId" can therefore be filtered without
/// mapping).
module uim.platform.databricks.persistence.records.collections;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

enum Collections : string {
  workspaces = "dbx.workspaces",
  clusters = "dbx.clusters",
  warehouses = "dbx.warehouses",
  notebooks = "dbx.notebooks",
  jobs = "dbx.jobs",
  runs = "dbx.runs",
  tables = "dbx.tables",
  dataProducts = "dbx.dataProducts",
  experiments = "dbx.experiments",
  models = "dbx.models",
  roles = "dbx.roles",
  users = "dbx.users",
  logs = "dbx.logs"
}
