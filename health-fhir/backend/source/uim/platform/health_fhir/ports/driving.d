/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// All driving ports, wired by the composition root.
module uim.platform.health_fhir.ports.driving;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

struct HealthFhirPorts {
  // clinical data and master data by attributes
  IManageFhir!Patient patients;
  IManageFhir!Practitioner practitioners;
  IManageFhir!Organization organizations;
  IManageFhir!Encounter encounters;
  IManageFhir!Condition conditions;
  IManageFhir!Observation observations;
  IManageFhir!Medication medications;
  IManageFhir!MedicationRequest medicationRequests;
  /// the same resources as FHIR documents, by resource type ("Patient")
  IFhirResource[string] fhir;
  // operation
  IHousekeeping housekeeping;
  // multi tenancy
  IManageTenants tenants;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  // documents of patients and the tenant
  IManageFiles files;
  // overview and header
  IHealthFhirStatisticsService statistics;
  INotifications notifications;
  ISearch search;
}
