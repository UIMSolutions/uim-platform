/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A FHIR R4 Condition: a diagnosis or problem of a patient.
module uim.platform.health_fhir.domain.entities.condition;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

struct Condition {
  mixin TenantEntity!ConditionId;
  mixin FhirDocument;

  ClinicalStatus clinicalStatus;
  VerificationStatus verificationStatus;
  string category; /// problem-list-item | encounter-diagnosis
  string severity;
  string codeSystem; /// "http://snomed.info/sct"
  string code;
  string name;
  PatientId patientId;
  EncounterId encounterId;
  PractitionerId practitionerId; /// recorder
  string onsetAt;
  string abatementAt;
  string recordedAt;
  string note;

  /// The text that names the resource in lists, messages and search hits.
  string label() const {
    return name.length ? name : code;
  }

  bool isActive() const {
    return verificationStatus != VerificationStatus.enteredInError && verificationStatus != VerificationStatus.refuted
      && [ClinicalStatus.active, ClinicalStatus.recurrence, ClinicalStatus.relapse].canFind(clinicalStatus);
  }

  void validate() const {
    requireFhirId(id.value);
    requireTextLengths(this);
    if (name.length == 0 && code.length == 0)
      throw HealthFhirException.invalid("error.required", "@field.name");
    requireText(patientId.value, "patientId");
    requireFhirDateTime(onsetAt, "onsetAt");
    requireFhirDateTime(abatementAt, "abatementAt");
    requireFhirDateTime(recordedAt, "recordedAt");
    requirePeriod(onsetAt, abatementAt);
    // con-5, con-4 of FHIR R4
    if (verificationStatus == VerificationStatus.enteredInError && clinicalStatus != ClinicalStatus.none)
      throw HealthFhirException.invalid("error.clinicalStatusError");
    if (abatementAt.length && ![ClinicalStatus.none, ClinicalStatus.inactive, ClinicalStatus.remission,
        ClinicalStatus.resolved].canFind(clinicalStatus))
      throw HealthFhirException.invalid("error.abatement");
  }
}
