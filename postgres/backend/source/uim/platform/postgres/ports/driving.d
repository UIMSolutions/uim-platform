/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// All driving ports, wired by the composition root.
module uim.platform.postgres.ports.driving;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

struct PostgresPorts {
  // PostgreSQL instances and what belongs to them
  IManagePlans plans;
  IManageInstances instances;
  IManageBindings bindings;
  IManageConfigurations configurations;
  IManageBackupPolicies backupPolicies;
  IManageDatabaseUsers databaseUsers;
  IManageExtensions extensions;
  IManageMaintenanceWindows maintenanceWindows;
  IHousekeeping housekeeping;
  // multi tenancy
  IManageTenants tenants;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  // overview and header
  IPostgresStatisticsService statistics;
  INotifications notifications;
  ISearch search;
}
