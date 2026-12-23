/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A FHIR R4 Observation: a measurement, laboratory result or finding.
module uim.platform.health_fhir.domain.entities.observation;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

struct Observation {
  mixin TenantEntity!ObservationId;
  mixin FhirDocument;

  ObservationStatus status;
  string category; /// vital-signs, laboratory, …
  string codeSystem; /// "http://loinc.org"
  string code;
  string name;
  PatientId patientId;
  EncounterId encounterId;
  PractitionerId practitionerId; /// performer
  string effectiveAt;
  string value; /// decimal, as given
  string unit;
  string valueText; /// a result that is no number
  string interpretation; /// N, H, L, HH, LL, …
  string referenceLow;
  string referenceHigh;
  string note;

  /// The text that names the resource in lists, messages and search hits.
  string label() const {
    return name.length ? name : code;
  }

  /// Does the result count (not cancelled, not entered in error)?
  bool isValid() const {
    return status != ObservationStatus.cancelled && status != ObservationStatus.enteredInError;
  }

  /// Marked as critical by the laboratory or device.
  bool isCritical() const {
    return isValid && criticalInterpretations.canFind(interpretation);
  }

  /// Marked as abnormal, or — without an interpretation — outside the reference range.
  bool isAbnormal() const {
    if (!isValid)
      return false;
    if (interpretation.length)
      return abnormalInterpretations.canFind(interpretation);
    if (value.length == 0)
      return false;
    auto v = value.to!double;
    return (referenceLow.length && v < referenceLow.to!double) || (referenceHigh.length && v > referenceHigh.to!double);
  }

  /// "7.4 mmol/L" or the text result.
  string resultText() const {
    return value.length ? value ~ (unit.length ? " " ~ unit : "") : valueText;
  }

  void validate() const {
    requireFhirId(id.value);
    requireTextLengths(this);
    requireText(cast(string) status, "status");
    if (name.length == 0 && code.length == 0)
      throw HealthFhirException.invalid("error.required", "@field.name");
    requireText(patientId.value, "patientId");
    requireFhirDateTime(effectiveAt, "effectiveAt");
    requireDecimal(value, "value");
    requireDecimal(referenceLow, "referenceLow");
    requireDecimal(referenceHigh, "referenceHigh");
    if (value.length && valueText.length)
      throw HealthFhirException.invalid("error.oneValue");
    if (unit.length && value.length == 0)
      throw HealthFhirException.invalid("error.unitWithoutValue");
  }
}

///
unittest {
  Observation o;
  o.id = ObservationId("o1");
  o.status = ObservationStatus.final_;
  o.name = "Potassium";
  o.patientId = PatientId("p1");
  o.value = "6.8";
  o.unit = "mmol/L";
  o.referenceLow = "3.5";
  o.referenceHigh = "5.1";
  o.validate();
  assert(o.isAbnormal && !o.isCritical && o.resultText == "6.8 mmol/L");
  o.interpretation = "HH";
  assert(o.isCritical);
  o.status = ObservationStatus.enteredInError;
  assert(!o.isCritical && !o.isAbnormal);
  o.valueText = "high";
  assert(failsWith(HealthFhirErrorKind.invalid, () { o.validate(); }));
}
