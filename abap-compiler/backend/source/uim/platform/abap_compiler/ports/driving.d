/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The complete set of driving ports — what every adapter (REST, OData,
/// CLI, the housekeeping worker) may call.
module uim.platform.abap_compiler.ports.driving;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

struct AbapPorts {
  // ABAP development
  IManagePrograms programs;
  ICompile compiler;
  IManageJobs jobs;
  IHousekeeping housekeeping;
  // multi tenancy
  IManageTenants tenants;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  // overview and header
  IAbapStatisticsService statistics;
  INotifications notifications;
  ISearch search;
  // file storage (sources, transports, documents)
  IManageFiles files;
}
