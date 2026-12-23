/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A FHIR R4 Encounter: a visit, stay or consultation of a patient.
module uim.platform.health_fhir.domain.entities.encounter;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

struct Encounter {
  mixin TenantEntity!EncounterId;
  mixin FhirDocument;

  EncounterStatus status;
  string encounterClass; /// AMB, IMP, EMER, …
  string encounterType; /// "Follow-up"
  PatientId patientId;
  PractitionerId practitionerId;
  OrganizationId organizationId; /// service provider
  string startsAt;
  string endsAt;
  string reason;

  /// The text that names the resource in lists, messages and search hits.
  string label() const {
    return (encounterType.length ? encounterType : encounterClass) ~ (startsAt.length ? " " ~ startsAt[0 .. min($, 10)] : "");
  }

  bool isOpen() const {
    return [EncounterStatus.arrived, EncounterStatus.triaged, EncounterStatus.inProgress, EncounterStatus.onleave]
      .canFind(status);
  }

  void validate() const {
    requireFhirId(id.value);
    requireTextLengths(this);
    requireText(cast(string) status, "status");
    requireText(encounterClass, "encounterClass");
    requireText(patientId.value, "patientId");
    requireFhirDateTime(startsAt, "startsAt");
    requireFhirDateTime(endsAt, "endsAt");
    requirePeriod(startsAt, endsAt);
  }
}
