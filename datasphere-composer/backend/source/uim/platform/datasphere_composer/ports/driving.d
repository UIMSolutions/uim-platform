/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// All driving ports, wired by the composition root.
module uim.platform.datasphere_composer.ports.driving;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

struct ComposerPorts {
  // composition model
  IManageProviders providers;
  IManageProducts products;
  IManageRules rules;
  IManageConfigs configs;
  IManageMappings mappings;
  IManageRecords records;
  // composition and operation
  ICompose compose;
  IProfiles profiles;
  IHousekeeping housekeeping;
  // multi tenancy
  IManageTenants tenants;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  // file storage
  IManageFiles files;
  // overview and header
  IComposerStatisticsService statistics;
  INotifications notifications;
  ISearch search;
}
