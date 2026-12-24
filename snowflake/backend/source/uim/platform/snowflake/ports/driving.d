/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// All driving ports, wired by the composition root.
module uim.platform.snowflake.ports.driving;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

struct SnowflakePorts {
  // Snowflake accounts and what lives in them
  IManageAccounts accounts;
  IManageConnectors connectors;
  IManageWarehouses warehouses;
  IManageDatabases databases;
  IManageShares shares;
  IManageSnowflakeRoles snowflakeRoles;
  IManageRequests requests;
  IHousekeeping housekeeping;
  // multi tenancy
  IManageTenants tenants;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  // overview and header
  ISnowflakeStatisticsService statistics;
  INotifications notifications;
  ISearch search;
}
