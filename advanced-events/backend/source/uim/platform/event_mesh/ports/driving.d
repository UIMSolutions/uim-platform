/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The complete set of driving ports — what every adapter (REST, OData,
/// CLI, the housekeeping worker) may call.
module uim.platform.event_mesh.ports.driving;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

struct EventMeshPorts {
  // the event mesh
  IManageBrokers brokers;
  IManageQueues queues;
  IManageTopics topics;
  IManageSubscriptions subscriptions;
  IManageSchemas schemas;
  IManageApplications applications;
  IManageBridges bridges;
  IMessaging messages;
  IHousekeeping housekeeping;
  IManageFiles files; /// file storage
  // multi tenancy
  IManageTenants tenants;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  // overview and header
  IEventMeshStatisticsService statistics;
  INotifications notifications;
  ISearch search;
}
