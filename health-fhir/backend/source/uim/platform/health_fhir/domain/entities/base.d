/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The audit fields every tenant scoped entity carries.
module uim.platform.health_fhir.domain.entities.base;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

/// tenantId + id + created/updated by/at. An entity is "null" (not found)
/// while its id is not set.
mixin template TenantEntity(TId) {
  TenantId tenantId;
  TId id;
  UserId createdBy;
  SysTime createdAt;
  UserId updatedBy;
  SysTime updatedAt;

  bool isNull() const {
    return id.isNull;
  }
}

/// What every FHIR resource carries besides its attributes: the version and
/// the complete FHIR JSON document. The attributes are the searchable part of
/// the document; elements the service has no attribute for stay in it.
mixin template FhirDocument() {
  int revision = 1; /// meta.versionId
  string content; /// the resource as FHIR JSON (without id and meta.versionId)
}

/// "Lovelace, Ada"
string personName(string family, string givenNames, string fallback) pure {
  if (family.length && givenNames.length)
    return family ~ ", " ~ givenNames;
  return family.length ? family : givenNames.length ? givenNames : fallback;
}
