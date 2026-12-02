/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The complete set of driving ports — what every adapter (REST, OData,
/// CLI, GUI, the housekeeping worker) may call.
module uim.platform.databricks.ports.driving;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

struct DbxPorts {
  // platform
  IManageWorkspaces workspaces;
  IManageClusters clusters;
  IManageWarehouses warehouses;
  IManageNotebooks notebooks;
  IManageJobs jobs;
  IManageRuns runs;
  IManageTables tables;
  IManageDataProducts dataProducts;
  IManageExperiments experiments;
  IManageModels models;
  IHousekeeping housekeeping;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  IDbxStatisticsService statistics;
}
