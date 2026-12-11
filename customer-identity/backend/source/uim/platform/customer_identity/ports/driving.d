/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The complete set of driving ports — what every adapter (REST, OData,
/// CLI, GUI, the housekeeping worker) may call.
module uim.platform.customer_identity.ports.driving;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct CidPorts {
  // automation
  IManageCatalogs catalogs;
  IManageCommands commands;
  IManageInputSets inputSets;
  IManageExecutions executions;
  IManageSchedules schedules;
  IManageTriggers triggers;
  IManageAccounts accounts;
  IHousekeeping housekeeping;
  // multi tenancy
  IManageTenants tenants;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  // overview and header
  ICidStatisticsService statistics;
  INotifications notifications;
  ISearch search;
}
