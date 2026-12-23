/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.health_fhir.ports.repositories.repositories;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

/// A FHIR resource type; references are filtered by attribute ("patientId").
interface IFhirRepository(E) : IHealthFhirRepository!(E, IdOf!E) {
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : IHealthFhirRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : IHealthFhirRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IHealthFhirRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IHealthFhirRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// All repositories (passed to the interactors as one bundle).
struct HealthFhirRepositories {
  IFhirRepository!Patient patients;
  IFhirRepository!Practitioner practitioners;
  IFhirRepository!Organization organizations;
  IFhirRepository!Encounter encounters;
  IFhirRepository!Condition conditions;
  IFhirRepository!Observation observations;
  IFhirRepository!Medication medications;
  IFhirRepository!MedicationRequest medicationRequests;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
