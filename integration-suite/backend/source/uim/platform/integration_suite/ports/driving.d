/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The complete set of driving ports — what every adapter (REST, OData,
/// CLI, GUI, the housekeeping worker) may call.
module uim.platform.integration_suite.ports.driving;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct IsuPorts {
  // integration content (Cloud Integration)
  IManagePackages packages;
  IManageFlows flows;
  IManageMappings mappings;
  IMonitorMessages messages;
  // API management
  IManageApiProxies apiProxies;
  IManageApiProducts apiProducts;
  // event mesh
  IManageQueues queues;
  IManageSubscriptions subscriptions;
  // B2B (trading partner management)
  IManagePartners partners;
  // file storage (integration artifacts)
  IManageFiles files;
  // integration of other systems
  IManageWebhooks webhooks;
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
  IIsuStatisticsService statistics;
  INotifications notifications;
  ISearch search;
}
