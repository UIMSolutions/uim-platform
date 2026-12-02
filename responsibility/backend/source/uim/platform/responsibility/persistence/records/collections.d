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
module uim.platform.responsibility.persistence.records.collections;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

enum Collections : string {
  workspaces = "rsp.workspaces",
  clusters = "rsp.clusters",
  warehouses = "rsp.warehouses",
  notebooks = "rsp.notebooks",
  jobs = "rsp.jobs",
  runs = "rsp.runs",
  tables = "rsp.tables",
  dataProducts = "rsp.dataProducts",
  experiments = "rsp.experiments",
  models = "rsp.models",
  roles = "rsp.roles",
  users = "rsp.users",
  logs = "rsp.logs"
}
