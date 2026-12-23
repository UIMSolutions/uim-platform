/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.health_fhir.ports.services.statistics;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

struct HealthFhirStatistics {
  TenantId tenantId;
  long patients;
  long activePatients;
  long practitioners;
  long organizations;
  long medications;
  long expiredMedications;
  long encounters;
  long openEncounters;
  long conditions;
  long activeConditions;
  long observations;
  long observationsLast24h;
  long abnormalObservationsLast7d;
  long criticalObservationsLast7d;
  long medicationRequests;
  long activeMedicationRequests;
  long records; /// encounters, conditions, observations, medication requests
  long patientQuota; /// 0 = unlimited
  long recordQuota;
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// clinical and master data entries of the audit log
  long logEntriesLast24h;
  long logWarningsLast24h;
}

interface IHealthFhirStatisticsService {
  HealthFhirStatistics compute(TenantId t);
}
