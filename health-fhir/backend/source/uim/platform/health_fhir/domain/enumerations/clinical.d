/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Codes of the FHIR R4 resources (value sets with a required binding). The
/// values are the FHIR codes; `none` means "not given" and is never listed.
module uim.platform.health_fhir.domain.enumerations.clinical;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

/// Patient.gender, Practitioner.gender (administrative-gender)
enum Gender : string {
  none = "",
  male = "male",
  female = "female",
  other = "other",
  unknown = "unknown"
}

/// Encounter.status
enum EncounterStatus : string {
  none = "",
  planned = "planned",
  arrived = "arrived",
  triaged = "triaged",
  inProgress = "in-progress",
  onleave = "onleave",
  finished = "finished",
  cancelled = "cancelled",
  enteredInError = "entered-in-error",
  unknown = "unknown"
}

/// Condition.clinicalStatus
enum ClinicalStatus : string {
  none = "",
  active = "active",
  recurrence = "recurrence",
  relapse = "relapse",
  inactive = "inactive",
  remission = "remission",
  resolved = "resolved"
}

/// Condition.verificationStatus
enum VerificationStatus : string {
  none = "",
  unconfirmed = "unconfirmed",
  provisional = "provisional",
  differential = "differential",
  confirmed = "confirmed",
  refuted = "refuted",
  enteredInError = "entered-in-error"
}

/// Observation.status
enum ObservationStatus : string {
  none = "",
  registered = "registered",
  preliminary = "preliminary",
  final_ = "final",
  amended = "amended",
  corrected = "corrected",
  cancelled = "cancelled",
  enteredInError = "entered-in-error",
  unknown = "unknown"
}

/// Medication.status
enum MedicationStatus : string {
  none = "",
  active = "active",
  inactive = "inactive",
  enteredInError = "entered-in-error"
}

/// MedicationRequest.status
enum MedicationRequestStatus : string {
  none = "",
  active = "active",
  onHold = "on-hold",
  cancelled = "cancelled",
  completed = "completed",
  enteredInError = "entered-in-error",
  stopped = "stopped",
  draft = "draft",
  unknown = "unknown"
}

/// MedicationRequest.intent
enum RequestIntent : string {
  none = "",
  proposal = "proposal",
  plan = "plan",
  order = "order",
  originalOrder = "original-order",
  reflexOrder = "reflex-order",
  fillerOrder = "filler-order",
  instanceOrder = "instance-order",
  option = "option"
}

/// MedicationRequest.priority
enum RequestPriority : string {
  none = "",
  routine = "routine",
  urgent = "urgent",
  asap = "asap",
  stat = "stat"
}

/// Usual codes of elements with an extensible binding (value helps of the UI;
/// other codes are accepted).
enum string[] encounterClasses = ["AMB", "EMER", "FLD", "HH", "IMP", "ACUTE", "NONAC", "OBSENC", "PRENC", "SS", "VR"];
enum string[] conditionCategories = ["problem-list-item", "encounter-diagnosis"];
enum string[] observationCategories = [
    "vital-signs", "laboratory", "imaging", "procedure", "survey", "exam", "therapy", "activity", "social-history"
  ];
enum string[] interpretations = ["N", "L", "H", "LL", "HH", "A", "AA", "POS", "NEG", "R", "S"];

/// Interpretations that need immediate attention.
enum string[] criticalInterpretations = ["LL", "HH", "AA"];
/// Interpretations of values outside the expected range (including the critical ones).
enum string[] abnormalInterpretations = ["L", "H", "A", "LL", "HH", "AA", "<", ">", "LU", "HU"];
