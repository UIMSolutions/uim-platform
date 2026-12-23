/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A FHIR R4 Organization: hospital, department, practice, insurer or manufacturer.
module uim.platform.health_fhir.domain.entities.organization;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

struct Organization {
  mixin TenantEntity!OrganizationId;
  mixin FhirDocument;

  bool active = true;
  string identifierSystem;
  string identifier;
  string name;
  string organizationType; /// "Hospital"
  string phone;
  string email;
  string addressLine;
  string city;
  string postalCode;
  string state;
  string country;
  OrganizationId partOfId;

  /// The text that names the resource in lists, messages and search hits.
  string label() const {
    return name.length ? name : id.value;
  }

  void validate() const {
    requireFhirId(id.value);
    requireTextLengths(this);
    if (name.length == 0 && identifier.length == 0) // org-1
      throw HealthFhirException.invalid("error.required", "@field.name");
    requireEmail(email);
    if (partOfId == id)
      throw HealthFhirException.invalid("error.selfReference");
  }
}
