/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo data of an empty tenant: invented patients of an invented clinic. The
/// names, numbers and addresses are fictitious (Mustermann & Co., example.org);
/// the codes are real (LOINC, SNOMED CT, ATC). Times are relative to now.
module uim.platform.health_fhir.application.services.demo_data;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(HealthFhirPorts ports, TenantId t, UserId actor, long now) {
  auto me = Caller.system(actor.value);
  static foreach (E; FhirEntities)
    if (__traits(getMember, ports, memberOf!E).list(t, me).length)
      throw HealthFhirException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;

  void add(E)(string id, InputOf!E input) {
    __traits(getMember, ports, memberOf!E).create(createCommand(t, me, id, input));
    static if (is(E == Patient))
      r.patients++;
    else static if (is(E == Practitioner))
      r.practitioners++;
    else static if (is(E == Organization))
      r.organizations++;
    else static if (is(E == Medication))
      r.medications++;
    else
      r.records++;
  }

  string day(int offset) {
    return isoDateText(plusDays(now, offset));
  }

  string time(double offset) {
    return isoTimeText(plusSeconds(now, cast(long)(offset * 86_400)));
  }

  // ── organizations ───────────────────────────────────────────────────────
  void organization(string id, string name, string type, string partOf, string identifier) {
    InputOf!Organization o;
    o.name = name;
    o.organizationType = type;
    o.partOfId = partOf;
    o.identifierSystem = "urn:example:organizations";
    o.identifier = identifier;
    o.addressLine = "Musterallee 1";
    o.city = "Musterstadt";
    o.postalCode = "01234";
    o.country = "DE";
    o.email = id ~ "@example.org";
    add!Organization(id, o);
  }

  organization("clinic", "Musterstadt Clinic", "Hospital", "", "ORG-1");
  organization("cardiology", "Department of Cardiology", "Department", "clinic", "ORG-2");
  organization("internal-medicine", "Department of Internal Medicine", "Department", "clinic", "ORG-3");
  organization("example-pharma", "Example Pharma", "Manufacturer", "", "ORG-4");

  // ── practitioners ───────────────────────────────────────────────────────
  void practitioner(string id, string prefix, string given, string family, string gender, string qualification) {
    InputOf!Practitioner p;
    p.prefix = prefix;
    p.givenNames = given;
    p.family = family;
    p.gender = gender;
    p.qualification = qualification;
    p.identifierSystem = "urn:example:practitioners";
    p.identifier = "LANR-" ~ id.toUpper;
    p.email = id ~ "@example.org";
    add!Practitioner(id, p);
  }

  practitioner("beispiel", "Dr.", "Clara", "Beispiel", "female", "Cardiology");
  practitioner("probe", "Prof. Dr.", "Anton", "Probe", "male", "Internal medicine");
  practitioner("sample", "Dr.", "Sam", "Sample", "", "General practice");

  // ── medications ─────────────────────────────────────────────────────────
  void medication(string id, string atc, string name, string form, string ingredient, string lot, int expiresIn) {
    InputOf!Medication m;
    m.status = "active";
    m.codeSystem = "http://www.whocc.no/atc";
    m.code = atc;
    m.name = name;
    m.form = form;
    m.ingredient = ingredient;
    m.manufacturerId = "example-pharma";
    m.lotNumber = lot;
    m.expiresAt = day(expiresIn);
    add!Medication(id, m);
  }

  medication("ramipril-5", "C09AA05", "Ramipril 5 mg", "Tablet", "Ramipril", "R-1001", 400);
  medication("metformin-850", "A10BA02", "Metformin 850 mg", "Film-coated tablet", "Metformin", "M-2002", 620);
  medication("asa-100", "B01AC06", "Acetylsalicylic acid 100 mg", "Tablet", "Acetylsalicylic acid", "A-3003", 250);
  medication("salbutamol", "R03AC02", "Salbutamol 100 µg", "Inhaler", "Salbutamol", "S-4004", -12);
  medication("furosemide-40", "C03CA01", "Furosemide 40 mg", "Tablet", "Furosemide", "F-5005", 310);

  // ── patients ────────────────────────────────────────────────────────────
  int number = 1000;
  void patient(string id, string given, string family, string gender, string born, string city, bool active = true) {
    InputOf!Patient p;
    p.givenNames = given;
    p.family = family;
    p.gender = gender;
    p.birthDate = born;
    p.active = active;
    p.identifierSystem = "urn:example:mrn";
    p.identifier = "MRN-" ~ (++number).to!string;
    p.addressLine = "Beispielweg " ~ (number - 1000).to!string;
    p.city = city;
    p.postalCode = "01234";
    p.country = "DE";
    p.email = id ~ "@example.org";
    p.generalPractitionerId = "sample";
    p.organizationId = "clinic";
    add!Patient(id, p);
  }

  patient("erika", "Erika", "Mustermann", "female", "1964-08-12", "Musterstadt");
  patient("max", "Max", "Mustermann", "male", "1961-02-28", "Musterstadt");
  patient("john", "John", "Doe", "male", "1948-11-03", "Beispielhausen");
  patient("lieschen", "Lieschen", "Müller", "female", "1992-05-19", "Musterstadt");
  patient("otto", "Otto", "Normalverbraucher", "male", "1955-01-30", "Beispielhausen");
  patient("jane", "Jane", "Roe", "female", "2015", "Musterstadt");
  patient("archived", "Fritz", "Beispiel", "", "1939", "Beispielhausen", false);

  // ── encounters ──────────────────────────────────────────────────────────
  void encounter(string id, string patient, string status, string class_, string type, string doctor, string ward,
    double from, double to, string reason) {
    InputOf!Encounter e;
    e.patientId = patient;
    e.status = status;
    e.encounterClass = class_;
    e.encounterType = type;
    e.practitionerId = doctor;
    e.organizationId = ward;
    e.startsAt = time(from);
    if (to > -9999)
      e.endsAt = time(to);
    e.reason = reason;
    add!Encounter(id, e);
  }

  enum open = -10_000.0;
  encounter("erika-visit", "erika", "finished", "AMB", "Follow-up", "sample", "clinic", -30, -29.97, "Diabetes check");
  encounter("max-visit", "max", "finished", "AMB", "Cardiology consultation", "beispiel", "cardiology", -14, -13.96, "Palpitations");
  encounter("john-stay", "john", "in-progress", "IMP", "Inpatient stay", "probe", "internal-medicine", -2.2, open,
    "Decompensated heart failure");
  encounter("lieschen-emergency", "lieschen", "arrived", "EMER", "Emergency", "probe", "internal-medicine", -0.1, open,
    "Shortness of breath");
  encounter("otto-planned", "otto", "planned", "AMB", "Check-up", "beispiel", "cardiology", 6, open, "Annual check-up");

  // ── conditions ──────────────────────────────────────────────────────────
  void condition(string id, string patient, string encounter, string snomed, string name, string status, string verification,
    string severity, string onset, string abatement = "") {
    InputOf!Condition c;
    c.patientId = patient;
    c.encounterId = encounter;
    c.codeSystem = "http://snomed.info/sct";
    c.code = snomed;
    c.name = name;
    c.clinicalStatus = status;
    c.verificationStatus = verification;
    c.category = encounter.length ? "encounter-diagnosis" : "problem-list-item";
    c.severity = severity;
    c.onsetAt = onset;
    c.abatementAt = abatement;
    c.recordedAt = day(-2);
    c.practitionerId = "probe";
    add!Condition(id, c);
  }

  condition("erika-diabetes", "erika", "", "44054006", "Type 2 diabetes mellitus", "active", "confirmed", "Moderate", "2011");
  condition("erika-hypertension", "erika", "", "38341003", "Hypertensive disorder", "active", "confirmed", "Mild", "2014-06");
  condition("max-fibrillation", "max", "max-visit", "49436004", "Atrial fibrillation", "active", "provisional", "", day(-14));
  condition("john-heart-failure", "john", "john-stay", "84114007", "Heart failure", "active", "confirmed", "Severe", "2019");
  condition("lieschen-asthma", "lieschen", "lieschen-emergency", "195967001", "Asthma", "recurrence", "confirmed", "Moderate", "2003");
  condition("otto-hypertension", "otto", "", "38341003", "Hypertensive disorder", "resolved", "confirmed", "", "2008",
    "2022-03");

  // ── observations ────────────────────────────────────────────────────────
  int observations;
  void observation(string patient, string encounter, string category, string loinc, string name, string value, string unit,
    string low, string high, string interpretation, double at, string status = "final") {
    InputOf!Observation o;
    o.patientId = patient;
    o.encounterId = encounter;
    o.status = status;
    o.category = category;
    o.codeSystem = "http://loinc.org";
    o.code = loinc;
    o.name = name;
    o.value = value;
    o.unit = unit;
    o.referenceLow = low;
    o.referenceHigh = high;
    o.interpretation = interpretation;
    o.effectiveAt = time(at);
    o.practitionerId = "probe";
    add!Observation(patient ~ "-observation-" ~ (++observations).to!string, o);
  }

  void laboratory(string patient, string encounter, string loinc, string name, string value, string unit, string low, string high,
    string interpretation, double at, string status = "final") {
    observation(patient, encounter, "laboratory", loinc, name, value, unit, low, high, interpretation, at, status);
  }

  void vital(string patient, string encounter, string loinc, string name, string value, string unit, string interpretation, double at) {
    observation(patient, encounter, "vital-signs", loinc, name, value, unit, "", "", interpretation, at);
  }

  laboratory("erika", "erika-visit", "4548-4", "Hemoglobin A1c", "7.9", "%", "4", "6", "H", -30);
  laboratory("erika", "", "4548-4", "Hemoglobin A1c", "7.2", "%", "4", "6", "H", -3);
  laboratory("erika", "", "2345-7", "Glucose", "148", "mg/dL", "70", "99", "H", -3);
  vital("max", "max-visit", "8867-4", "Heart rate", "118", "/min", "H", -14);
  laboratory("john", "john-stay", "2823-3", "Potassium", "4.4", "mmol/L", "3.5", "5.1", "N", -2);
  laboratory("john", "john-stay", "2823-3", "Potassium", "6.7", "mmol/L", "3.5", "5.1", "HH", -0.2);
  laboratory("john", "john-stay", "2160-0", "Creatinine", "1.9", "mg/dL", "0.7", "1.3", "H", -0.2);
  vital("john", "john-stay", "29463-7", "Body weight", "92.4", "kg", "", -2);
  vital("john", "john-stay", "29463-7", "Body weight", "90.1", "kg", "", -0.3);
  vital("lieschen", "lieschen-emergency", "59408-5", "Oxygen saturation", "91", "%", "L", -0.09);
  vital("lieschen", "lieschen-emergency", "8310-5", "Body temperature", "37.2", "Cel", "N", -0.09);
  laboratory("lieschen", "lieschen-emergency", "718-7", "Hemoglobin", "", "", "12", "16", "", -0.05, "registered");

  /// Blood pressure is a panel: one observation with two components (a FHIR document).
  void bloodPressure(string id, string patient, string encounter, int systolic, int diastolic, double at) {
    auto document = parseJsonString(`{"resourceType":"Observation","status":"final","category":[{"coding":[{"system":
      "http://terminology.hl7.org/CodeSystem/observation-category","code":"vital-signs"}]}],"code":{"coding":[{"system":
      "http://loinc.org","code":"85354-9","display":"Blood pressure panel"}],"text":"Blood pressure"},"component":[
      {"code":{"coding":[{"system":"http://loinc.org","code":"8480-6"}],"text":"Systolic"},"valueQuantity":{"value":`
        ~ systolic.to!string ~ `,"unit":"mmHg","system":"http://unitsofmeasure.org","code":"mm[Hg]"}},
      {"code":{"coding":[{"system":"http://loinc.org","code":"8462-4"}],"text":"Diastolic"},"valueQuantity":{"value":`
        ~ diastolic.to!string ~ `,"unit":"mmHg","system":"http://unitsofmeasure.org","code":"mm[Hg]"}}]}`);
    document["id"] = id;
    document["subject"] = Json(["reference": Json("Patient/" ~ patient)]);
    if (encounter.length)
      document["encounter"] = Json(["reference": Json("Encounter/" ~ encounter)]);
    document["effectiveDateTime"] = time(at);
    ports.fhir["Observation"].saveResource(t, id, document, "", me);
    r.records++;
  }

  bloodPressure("erika-pressure", "erika", "erika-visit", 142, 88, -30);
  bloodPressure("john-pressure", "john", "john-stay", 104, 62, -0.3);

  // ── medication requests ─────────────────────────────────────────────────
  void request(string id, string patient, string encounter, string medication, string text, string status, string dosage,
    string reason, double at, bool stop = false) {
    InputOf!MedicationRequest m;
    m.patientId = patient;
    m.encounterId = encounter;
    m.medicationId = medication;
    m.medicationText = text;
    m.status = status;
    m.intent = "order";
    m.priority = "routine";
    m.doNotPerform = stop;
    m.dosage = dosage;
    m.reason = reason;
    m.authoredAt = time(at);
    m.practitionerId = "probe";
    add!MedicationRequest(id, m);
  }

  request("erika-metformin", "erika", "erika-visit", "metformin-850", "", "active", "1-0-1 with meals", "Type 2 diabetes mellitus", -30);
  request("erika-ramipril", "erika", "", "ramipril-5", "", "active", "1-0-0", "Hypertensive disorder", -200);
  request("max-asa", "max", "max-visit", "asa-100", "", "draft", "1-0-0", "", -14);
  request("john-furosemide", "john", "john-stay", "furosemide-40", "", "active", "1-1-0", "Heart failure", -2);
  request("john-potassium", "john", "john-stay", "", "Potassium supplements", "active", "", "Hyperkalemia", -0.15, true);
  request("lieschen-salbutamol", "lieschen", "lieschen-emergency", "salbutamol", "", "active", "2 puffs as needed", "Asthma", -0.08);
  return r;
}
