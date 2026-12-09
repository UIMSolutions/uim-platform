/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The complete set of driving ports — what every adapter (REST, OData,
/// CLI, GUI, the housekeeping worker) may call.
module uim.platform.destination.ports.driving;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

struct DstPorts {
  // development
  IManageProjects projects;
  IManageTemplates templates;
  IManageDevSpaces devSpaces;
  IManageBindings bindings;
  IManageGenerations generations;
  // delivery
  IManagePipelines pipelines;
  IManageJobs jobs;
  IManageDeployments deployments;
  IHousekeeping housekeeping;
  // multi tenancy
  IManageTenants tenants;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  // overview and header
  IDstStatisticsService statistics;
  INotifications notifications;
  ISearch search;
}
