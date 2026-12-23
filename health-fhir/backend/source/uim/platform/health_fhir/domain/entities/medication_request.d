/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A FHIR R4 MedicationRequest: a prescription or order for a patient.
module uim.platform.health_fhir.domain.entities.medication_request;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

struct MedicationRequest {
  mixin TenantEntity!MedicationRequestId;
  mixin FhirDocument;

  MedicationRequestStatus status;
  RequestIntent intent;
  RequestPriority priority;
  bool doNotPerform; /// the medication must NOT be given
  MedicationId medicationId; /// a maintained medication …
  string medicationText; /// … or its name only
  PatientId patientId;
  EncounterId encounterId;
  PractitionerId practitionerId; /// requester
  string authoredAt;
  string reason;
  string dosage;
  string note;

  /// The text that names the resource in lists, messages and search hits.
  string label() const {
    return medicationText.length ? medicationText : medicationId.value; // with the catalog: medicationNameOf
  }

  void validate() const {
    requireFhirId(id.value);
    requireTextLengths(this);
    requireText(cast(string) status, "status");
    requireText(cast(string) intent, "intent");
    requireText(patientId.value, "patientId");
    if (medicationId.isNull == (medicationText.length == 0))
      throw HealthFhirException.invalid("error.oneMedication");
    requireFhirDateTime(authoredAt, "authoredAt");
  }
}
