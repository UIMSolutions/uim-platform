/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A FHIR R4 Patient: the person the clinical resources are about.
module uim.platform.health_fhir.domain.entities.patient;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

struct Patient {
  mixin TenantEntity!PatientId;
  mixin FhirDocument;

  bool active = true;
  string identifierSystem;
  string identifier; /// medical record or insurance number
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
  PractitionerId generalPractitionerId;
  OrganizationId organizationId; /// managing organization

  /// The text that names the resource in lists, messages and search hits.
  string label() const {
    return personName(family, givenNames, id.value);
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

///
unittest {
  Patient p;
  p.id = PatientId("p1");
  p.family = "Lovelace";
  p.givenNames = "Ada";
  p.birthDate = "1815-12-10";
  p.validate();
  assert(p.label == "Lovelace, Ada" && p.active);
  p.birthDate = "10.12.1815";
  assert(failsWith(HealthFhirErrorKind.invalid, () { p.validate(); }));
}
