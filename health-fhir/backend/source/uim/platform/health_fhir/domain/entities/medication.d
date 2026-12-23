/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A FHIR R4 Medication: a product that can be prescribed.
module uim.platform.health_fhir.domain.entities.medication;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

struct Medication {
  mixin TenantEntity!MedicationId;
  mixin FhirDocument;

  MedicationStatus status;
  string codeSystem; /// "http://www.whocc.no/atc"
  string code;
  string name;
  string form; /// "Tablet"
  string ingredient;
  OrganizationId manufacturerId;
  string lotNumber;
  string expiresAt;

  /// The text that names the resource in lists, messages and search hits.
  string label() const {
    return name.length ? name : code;
  }

  /// Is the batch out of date at a time?
  bool isExpiredAt(long at) const {
    FhirInterval i;
    return expiresAt.length && parseFhirTime(expiresAt, i) && i.high <= at;
  }

  void validate() const {
    requireFhirId(id.value);
    requireTextLengths(this);
    if (name.length == 0 && code.length == 0)
      throw HealthFhirException.invalid("error.required", "@field.name");
    requireFhirDateTime(expiresAt, "expiresAt");
  }
}
