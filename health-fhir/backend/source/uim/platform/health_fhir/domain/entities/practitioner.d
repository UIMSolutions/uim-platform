/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A FHIR R4 Practitioner: a person who provides care.
module uim.platform.health_fhir.domain.entities.practitioner;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

struct Practitioner {
  mixin TenantEntity!PractitionerId;
  mixin FhirDocument;

  bool active = true;
  string identifierSystem;
  string identifier; /// physician number
  string family;
  string givenNames; /// separated by blanks
  string prefix; /// "Dr."
  Gender gender;
  string birthDate;
  string phone;
  string email;
  string addressLine;
  string city;
  string postalCode;
  string state;
  string country;
  string qualification; /// "Cardiology"

  /// The text that names the resource in lists, messages and search hits.
  string label() const {
    return (prefix.length ? prefix ~ " " : "") ~ personName(family, givenNames, id.value);
  }

  void validate() const {
    requireFhirId(id.value);
    requireTextLengths(this);
    if (family.length == 0 && givenNames.length == 0)
      throw HealthFhirException.invalid("error.required", "@field.family");
    requireFhirDate(birthDate, "birthDate");
    requireEmail(email);
  }
}
