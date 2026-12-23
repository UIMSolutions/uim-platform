/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.health_fhir.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

/// The numeric members of HealthFhirStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!HealthFhirStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class HealthFhirStatisticsService : IHealthFhirStatisticsService {
  protected HealthFhirRepositories repos;
  protected IClock clock;
  protected HealthFhirPolicy policy;

  this(HealthFhirRepositories repos, IClock clock, HealthFhirPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  HealthFhirStatistics compute(TenantId t) {
    HealthFhirStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    auto week = plusDays(now, -7);
    foreach (p; repos.patients.findAll(t)) {
      s.patients++;
      s.activePatients += p.active;
    }
    s.practitioners = repos.practitioners.countAll(t);
    s.organizations = repos.organizations.countAll(t);
    foreach (m; repos.medications.findAll(t)) {
      s.medications++;
      s.expiredMedications += m.status != MedicationStatus.enteredInError && m.isExpiredAt(now);
    }
    foreach (e; repos.encounters.findAll(t)) {
      s.encounters++;
      s.openEncounters += e.isOpen;
    }
    foreach (c; repos.conditions.findAll(t)) {
      s.conditions++;
      s.activeConditions += c.isActive;
    }
    foreach (o; repos.observations.findAll(t)) {
      s.observations++;
      auto at = observedAt(o);
      s.observationsLast24h += at >= since && o.isValid;
      s.abnormalObservationsLast7d += at >= week && o.isAbnormal;
      s.criticalObservationsLast7d += at >= week && o.isCritical;
    }
    foreach (r; repos.medicationRequests.findAll(t)) {
      s.medicationRequests++;
      s.activeMedicationRequests += r.status == MedicationRequestStatus.active;
    }
    s.records = s.encounters + s.conditions + s.observations + s.medicationRequests;
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        s.patientQuota = entry.quota.patients;
        s.recordQuota = entry.quota.records;
      }
    } else
      foreach (e; repos.tenants.findAll(provider)) {
        s.tenants++;
        if (!e.isActive)
          s.suspendedTenants++;
      }
    auto users = repos.users.findAll(t);
    s.users = users.length;
    s.lockedUsers = users.count!(u => u.isLockedAt(now));
    s.roles = repos.roles.countAll(t);
    foreach (e; repos.logs.findSince(t, since))
      if (e.category == LogCategory.clinical || e.category == LogCategory.masterData)
        s.changesLast24h++;
    s.logEntriesLast24h = repos.logs.countSince(t, since);
    s.logWarningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames[0] == "patients" && statisticNames.canFind("recordQuota") && !statisticNames.canFind("tenantId"));
}
