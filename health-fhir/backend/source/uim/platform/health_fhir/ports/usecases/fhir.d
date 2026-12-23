/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the clinical data. Every resource type is maintained
/// through two ports of the same use case:
///
///   IManageFhir!E    typed attributes (OData, REST, CLI, Fiori)
///   IFhirResource    complete FHIR R4 documents (the API under /fhir/R4)
///
/// Both validate alike: required attributes, codes, dates, references (they must
/// exist in the tenant), one patient per encounter, quotas of the plan.
///
/// Scopes: Read reads; Write creates and changes patients and their records;
/// Manage maintains master data (practitioners, organizations, medications)
/// and deletes. Resources that are still referenced are not deleted.
module uim.platform.health_fhir.ports.usecases.fhir;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

/// The input that maintains an entity: its attributes as plain values.
alias InputOf(E) = ResourceInput!E;

interface IManageFhir(E) : IManageResource!(E, IdOf!E, InputOf!E) {
}

/// One stored resource as FHIR JSON.
struct FhirRecord {
  string type;
  string id;
  int revision;
  long updatedAt;
  Json resource;
  bool created; /// answer of save: the resource is new
}

/// A search parameter as sent ("name:exact", "Ada").
struct FhirParameter {
  string name;
  string value;
}

struct FhirSearchResult {
  size_t total;
  FhirRecord[] entries; /// the page
  size_t count; /// page size
  size_t offset;
  bool countOnly; /// _summary=count
  FhirParameter[] used; /// the parameters that were applied (self link)
}

interface IFhirResource {
  string resourceType();
  FhirRecord read(TenantId t, string id, const Caller caller);
  FhirSearchResult search(TenantId t, const FhirParameter[] parameters, bool lenient, size_t maxCount, const Caller caller);
  FhirRecord createResource(TenantId t, Json resource, const Caller caller);
  /// Create or replace under a given id. ifMatch: the expected version ("" = any).
  FhirRecord saveResource(TenantId t, string id, Json resource, string ifMatch, const Caller caller);
  void removeResource(TenantId t, string id, string ifMatch, const Caller caller);
  /// The resources about a patient (null for master data).
  FhirRecord[] ofPatient(TenantId t, string patientId, const Caller caller);
}

/// Housekeeping of a tenant (worker, CLI, OData action).
interface IHousekeeping {
  HousekeepingResult run(TenantId t, UserId actor);
}

/// The tenant registry (multi tenancy); see application.usecases.tenants.
interface IManageTenants : IManageResource!(TenantEntry, TenantEntryId, TenantInput) {
  /// The registry entry (TenantEntry.init if not registered).
  TenantEntry entryOf(TenantId t);
  /// False for suspended tenants.
  bool isActive(TenantId t);
  TenantQuota quotaOf(TenantId t);
  /// The active registered tenants (worker).
  string[] activeTenants();
  /// The tenant that holds the registry.
  TenantId provider();
}
