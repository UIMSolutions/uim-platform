/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity ↔ FHIR R4 JSON, driven by one table per resource type.
///
/// The stored document stays complete: extractAttributes reads the attributes
/// out of it, applyAttributes writes only the attributes that differ from what
/// the document already says. Extensions, further codings, contained resources
/// and every other element without an attribute survive a change in the UI.
module uim.platform.health_fhir.application.services.fhir_mapping;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

enum FhirKind {
  text, /// string, code, uri, date, dateTime
  words, /// list of strings ↔ "Ada Augusta"
  lines, /// list of strings ↔ "Main St 1, Floor 2"
  boolean,
  decimal, /// number ↔ its text
  reference /// "Patient/<id>" ↔ <id> (references to this server only)
}

/// How one attribute is found in the document (see fhir_paths).
struct FhirField {
  string name; /// attribute of the entity
  string path;
  FhirKind kind;
  string target; /// resource type of a reference
  string[] fallbacks; /// read if the path is empty
  string replace; /// element rebuilt from its attributes when one of them changes (coded elements)
  string choice; /// choice element ("onset" → onset[x]): the other variants go when it changes
  string system; /// code system written next to the code
  string[] stale; /// texts that no longer hold when the attribute changes
  string clear; /// element removed when the attribute is cleared (default: the path)
  bool passive; /// part of the rebuilt element, but a change of it alone does not rebuild
}

FhirField[] fhirFields(E : Patient)() {
  return [
    FhirField(name: "active", path: "active", kind: FhirKind.boolean),
    FhirField(name: "identifierSystem", path: "identifier[0].system"),
    FhirField(name: "identifier", path: "identifier[0].value"),
    FhirField(name: "family", path: "name[0].family", stale: ["name[0].text"], fallbacks: ["name[0].text"]),
    FhirField(name: "givenNames", path: "name[0].given", kind: FhirKind.words, stale: ["name[0].text"]),
    FhirField(name: "prefix", path: "name[0].prefix", kind: FhirKind.words, stale: ["name[0].text"]),
    FhirField(name: "gender", path: "gender"),
    FhirField(name: "birthDate", path: "birthDate"),
    FhirField(name: "phone", path: "telecom[system=phone].value", clear: "telecom[system=phone]"),
    FhirField(name: "email", path: "telecom[system=email].value", clear: "telecom[system=email]"),
    FhirField(name: "addressLine", path: "address[0].line", kind: FhirKind.lines, stale: ["address[0].text"], fallbacks: ["address[0].text"]),
    FhirField(name: "city", path: "address[0].city", stale: ["address[0].text"]),
    FhirField(name: "postalCode", path: "address[0].postalCode", stale: ["address[0].text"]),
    FhirField(name: "state", path: "address[0].state", stale: ["address[0].text"]),
    FhirField(name: "country", path: "address[0].country", stale: ["address[0].text"]),
    FhirField(name: "generalPractitionerId", path: "generalPractitioner[~Practitioner/].reference", kind: FhirKind.reference, target: "Practitioner", replace: "generalPractitioner[~Practitioner/]"),
    FhirField(name: "organizationId", path: "managingOrganization.reference", kind: FhirKind.reference, target: "Organization", replace: "managingOrganization")
  ];
}

FhirField[] fhirFields(E : Practitioner)() {
  return [
    FhirField(name: "active", path: "active", kind: FhirKind.boolean),
    FhirField(name: "identifierSystem", path: "identifier[0].system"),
    FhirField(name: "identifier", path: "identifier[0].value"),
    FhirField(name: "family", path: "name[0].family", stale: ["name[0].text"], fallbacks: ["name[0].text"]),
    FhirField(name: "givenNames", path: "name[0].given", kind: FhirKind.words, stale: ["name[0].text"]),
    FhirField(name: "prefix", path: "name[0].prefix", kind: FhirKind.words, stale: ["name[0].text"]),
    FhirField(name: "gender", path: "gender"),
    FhirField(name: "birthDate", path: "birthDate"),
    FhirField(name: "phone", path: "telecom[system=phone].value", clear: "telecom[system=phone]"),
    FhirField(name: "email", path: "telecom[system=email].value", clear: "telecom[system=email]"),
    FhirField(name: "addressLine", path: "address[0].line", kind: FhirKind.lines, stale: ["address[0].text"], fallbacks: ["address[0].text"]),
    FhirField(name: "city", path: "address[0].city", stale: ["address[0].text"]),
    FhirField(name: "postalCode", path: "address[0].postalCode", stale: ["address[0].text"]),
    FhirField(name: "state", path: "address[0].state", stale: ["address[0].text"]),
    FhirField(name: "country", path: "address[0].country", stale: ["address[0].text"]),
    FhirField(name: "qualification", path: "qualification[0].code.text", replace: "qualification[0].code", fallbacks: ["qualification[0].code.coding[0].display", "qualification[0].code.coding[0].code"])
  ];
}

FhirField[] fhirFields(E : Organization)() {
  return [
    FhirField(name: "active", path: "active", kind: FhirKind.boolean),
    FhirField(name: "identifierSystem", path: "identifier[0].system"),
    FhirField(name: "identifier", path: "identifier[0].value"),
    FhirField(name: "name", path: "name"),
    FhirField(name: "organizationType", path: "type[0].text", replace: "type[0]", fallbacks: ["type[0].coding[0].display", "type[0].coding[0].code"]),
    FhirField(name: "phone", path: "telecom[system=phone].value", clear: "telecom[system=phone]"),
    FhirField(name: "email", path: "telecom[system=email].value", clear: "telecom[system=email]"),
    FhirField(name: "addressLine", path: "address[0].line", kind: FhirKind.lines, stale: ["address[0].text"], fallbacks: ["address[0].text"]),
    FhirField(name: "city", path: "address[0].city", stale: ["address[0].text"]),
    FhirField(name: "postalCode", path: "address[0].postalCode", stale: ["address[0].text"]),
    FhirField(name: "state", path: "address[0].state", stale: ["address[0].text"]),
    FhirField(name: "country", path: "address[0].country", stale: ["address[0].text"]),
    FhirField(name: "partOfId", path: "partOf.reference", kind: FhirKind.reference, target: "Organization", replace: "partOf")
  ];
}

FhirField[] fhirFields(E : Encounter)() {
  return [
    FhirField(name: "status", path: "status"),
    FhirField(name: "encounterClass", path: "class.code", replace: "class", system: "http://terminology.hl7.org/CodeSystem/v3-ActCode"),
    FhirField(name: "encounterType", path: "type[0].text", replace: "type[0]", fallbacks: ["type[0].coding[0].display", "type[0].coding[0].code"]),
    FhirField(name: "patientId", path: "subject.reference", kind: FhirKind.reference, target: "Patient", replace: "subject"),
    FhirField(name: "practitionerId", path: "participant[individual~Practitioner/].individual.reference", kind: FhirKind.reference, target: "Practitioner", replace: "participant[individual~Practitioner/].individual"),
    FhirField(name: "organizationId", path: "serviceProvider.reference", kind: FhirKind.reference, target: "Organization", replace: "serviceProvider"),
    FhirField(name: "startsAt", path: "period.start"),
    FhirField(name: "endsAt", path: "period.end"),
    FhirField(name: "reason", path: "reasonCode[0].text", replace: "reasonCode[0]", fallbacks: ["reasonCode[0].coding[0].display", "reasonCode[0].coding[0].code"])
  ];
}

FhirField[] fhirFields(E : Condition)() {
  return [
    FhirField(name: "clinicalStatus", path: "clinicalStatus.coding[0].code", replace: "clinicalStatus", system: "http://terminology.hl7.org/CodeSystem/condition-clinical"),
    FhirField(name: "verificationStatus", path: "verificationStatus.coding[0].code", replace: "verificationStatus", system: "http://terminology.hl7.org/CodeSystem/condition-ver-status"),
    FhirField(name: "category", path: "category[0].coding[0].code", replace: "category[0]", system: "http://terminology.hl7.org/CodeSystem/condition-category"),
    FhirField(name: "severity", path: "severity.text", replace: "severity", fallbacks: ["severity.coding[0].display", "severity.coding[0].code"]),
    FhirField(name: "codeSystem", path: "code.coding[0].system", replace: "code"),
    FhirField(name: "code", path: "code.coding[0].code", replace: "code"),
    FhirField(name: "name", path: "code.text", replace: "code", passive: true, fallbacks: ["code.coding[0].display"]),
    FhirField(name: "patientId", path: "subject.reference", kind: FhirKind.reference, target: "Patient", replace: "subject"),
    FhirField(name: "encounterId", path: "encounter.reference", kind: FhirKind.reference, target: "Encounter", replace: "encounter"),
    FhirField(name: "practitionerId", path: "recorder.reference", kind: FhirKind.reference, target: "Practitioner", replace: "recorder"),
    FhirField(name: "onsetAt", path: "onsetDateTime", choice: "onset", fallbacks: ["onsetPeriod.start"]),
    FhirField(name: "abatementAt", path: "abatementDateTime", choice: "abatement", fallbacks: ["abatementPeriod.end"]),
    FhirField(name: "recordedAt", path: "recordedDate"),
    FhirField(name: "note", path: "note[0].text")
  ];
}

FhirField[] fhirFields(E : Observation)() {
  return [
    FhirField(name: "status", path: "status"),
    FhirField(name: "category", path: "category[0].coding[0].code", replace: "category[0]", system: "http://terminology.hl7.org/CodeSystem/observation-category"),
    FhirField(name: "codeSystem", path: "code.coding[0].system", replace: "code"),
    FhirField(name: "code", path: "code.coding[0].code", replace: "code"),
    FhirField(name: "name", path: "code.text", replace: "code", passive: true, fallbacks: ["code.coding[0].display"]),
    FhirField(name: "patientId", path: "subject.reference", kind: FhirKind.reference, target: "Patient", replace: "subject"),
    FhirField(name: "encounterId", path: "encounter.reference", kind: FhirKind.reference, target: "Encounter", replace: "encounter"),
    FhirField(name: "practitionerId", path: "performer[~Practitioner/].reference", kind: FhirKind.reference, target: "Practitioner", replace: "performer[~Practitioner/]"),
    FhirField(name: "effectiveAt", path: "effectiveDateTime", choice: "effective", fallbacks: ["effectiveInstant", "effectivePeriod.start"]),
    FhirField(name: "value", path: "valueQuantity.value", kind: FhirKind.decimal, choice: "value", fallbacks: ["valueInteger"]),
    FhirField(name: "unit", path: "valueQuantity.unit", choice: "value", fallbacks: ["valueQuantity.code"]),
    FhirField(name: "valueText", path: "valueString", choice: "value", fallbacks: ["valueCodeableConcept.text", "valueCodeableConcept.coding[0].display", "valueCodeableConcept.coding[0].code", "valueDateTime", "valueTime", "valueBoolean"]),
    FhirField(name: "interpretation", path: "interpretation[0].coding[0].code", replace: "interpretation[0]", system: "http://terminology.hl7.org/CodeSystem/v3-ObservationInterpretation"),
    FhirField(name: "referenceLow", path: "referenceRange[0].low.value", kind: FhirKind.decimal, stale: ["referenceRange[0].text"]),
    FhirField(name: "referenceHigh", path: "referenceRange[0].high.value", kind: FhirKind.decimal, stale: ["referenceRange[0].text"]),
    FhirField(name: "note", path: "note[0].text")
  ];
}

FhirField[] fhirFields(E : Medication)() {
  return [
    FhirField(name: "status", path: "status"),
    FhirField(name: "codeSystem", path: "code.coding[0].system", replace: "code"),
    FhirField(name: "code", path: "code.coding[0].code", replace: "code"),
    FhirField(name: "name", path: "code.text", replace: "code", passive: true, fallbacks: ["code.coding[0].display"]),
    FhirField(name: "form", path: "form.text", replace: "form", fallbacks: ["form.coding[0].display", "form.coding[0].code"]),
    FhirField(name: "ingredient", path: "ingredient[0].itemCodeableConcept.text", replace: "ingredient[0].itemCodeableConcept", fallbacks: ["ingredient[0].itemCodeableConcept.coding[0].display", "ingredient[0].itemCodeableConcept.coding[0].code"]),
    FhirField(name: "manufacturerId", path: "manufacturer.reference", kind: FhirKind.reference, target: "Organization", replace: "manufacturer"),
    FhirField(name: "lotNumber", path: "batch.lotNumber"),
    FhirField(name: "expiresAt", path: "batch.expirationDate")
  ];
}

FhirField[] fhirFields(E : MedicationRequest)() {
  return [
    FhirField(name: "status", path: "status"),
    FhirField(name: "intent", path: "intent"),
    FhirField(name: "priority", path: "priority"),
    FhirField(name: "doNotPerform", path: "doNotPerform", kind: FhirKind.boolean),
    FhirField(name: "medicationId", path: "medicationReference.reference", kind: FhirKind.reference, target: "Medication", choice: "medication"),
    FhirField(name: "medicationText", path: "medicationCodeableConcept.text", choice: "medication", fallbacks: ["medicationCodeableConcept.coding[0].display", "medicationCodeableConcept.coding[0].code", "medicationReference.display"]),
    FhirField(name: "patientId", path: "subject.reference", kind: FhirKind.reference, target: "Patient", replace: "subject"),
    FhirField(name: "encounterId", path: "encounter.reference", kind: FhirKind.reference, target: "Encounter", replace: "encounter"),
    FhirField(name: "practitionerId", path: "requester.reference", kind: FhirKind.reference, target: "Practitioner", replace: "requester"),
    FhirField(name: "authoredAt", path: "authoredOn"),
    FhirField(name: "reason", path: "reasonCode[0].text", replace: "reasonCode[0]", fallbacks: ["reasonCode[0].coding[0].display", "reasonCode[0].coding[0].code"]),
    FhirField(name: "dosage", path: "dosageInstruction[0].text"),
    FhirField(name: "note", path: "note[0].text")
  ];
}

/// Elements every resource may have.
private enum string[] commonElements = [
    "resourceType", "id", "meta", "implicitRules", "language", "text", "contained", "extension", "modifierExtension"
  ];

/// The top level elements of the types in FHIR R4 (a misspelled element is refused, not silently kept).
private enum string[string] resourceElements = [
  "Patient":
    "identifier active name telecom gender birthDate deceasedBoolean deceasedDateTime address maritalStatus " ~
    "multipleBirthBoolean multipleBirthInteger photo contact communication generalPractitioner " ~
    "managingOrganization link",
  "Practitioner":
    "identifier active name telecom address gender birthDate photo qualification communication",
  "Organization":
    "identifier active type name alias telecom address partOf contact endpoint",
  "Encounter":
    "identifier status statusHistory class classHistory type serviceType priority subject episodeOfCare " ~
    "basedOn participant appointment period length reasonCode reasonReference diagnosis account " ~
    "hospitalization location serviceProvider partOf",
  "Condition":
    "identifier clinicalStatus verificationStatus category severity code bodySite subject encounter " ~
    "onsetDateTime onsetAge onsetPeriod onsetRange onsetString abatementDateTime abatementAge abatementPeriod " ~
    "abatementRange abatementString recordedDate recorder asserter stage evidence note",
  "Observation":
    "identifier basedOn partOf status category code subject focus encounter effectiveDateTime effectivePeriod " ~
    "effectiveTiming effectiveInstant issued performer valueQuantity valueCodeableConcept valueString " ~
    "valueBoolean valueInteger valueRange valueRatio valueSampledData valueTime valueDateTime valuePeriod " ~
    "dataAbsentReason interpretation note bodySite method specimen device referenceRange hasMember " ~
    "derivedFrom component",
  "Medication":
    "identifier code status manufacturer form amount ingredient batch",
  "MedicationRequest":
    "identifier status statusReason intent category priority doNotPerform reportedBoolean reportedReference " ~
    "medicationCodeableConcept medicationReference subject encounter supportingInformation authoredOn " ~
    "requester performer performerType recorder reasonCode reasonReference instantiatesCanonical " ~
    "instantiatesUri basedOn groupIdentifier courseOfTherapyType insurance note dosageInstruction " ~
    "dispenseRequest substitution priorPrescription detectedIssue eventHistory",
];

/// Refuse what is no resource of the type: wrong resourceType, unknown or null elements.
void requireResource(Json resource, string type) @trusted {
  if (!resource.isObject)
    throw HealthFhirException.invalid("error.requestObject");
  auto given = "resourceType" in resource && resource["resourceType"].type == Json.Type.string
    ? resource["resourceType"].get!string : "";
  if (given != type)
    throw HealthFhirException.invalid("error.resourceType", type, given);
  auto known = resourceElements[type].split;
  foreach (string key, value; resource) {
    auto name = key.startsWith("_") ? key[1 .. $] : key;
    if (!known.canFind(name) && !commonElements.canFind(name))
      throw HealthFhirException.invalid("error.unknownElement", type, key);
    if (value.type == Json.Type.null_)
      throw HealthFhirException.invalid("error.fhirType", key);
  }
}

// ── attributes by name ────────────────────────────────────────────────────

private enum bool isIdType(M) = is(M == struct) && __traits(hasMember, M, "value");

/// Does an entity attribute come from the document?
enum bool isMapped(E, string name) = fhirFields!E.any!(f => f.name == name);

/// The attribute as text ("" = not set).
string attributeText(E)(const E e, string name) {
  import std.traits : FieldNameTuple;

  switch (name) {
    static foreach (member; FieldNameTuple!E)
      static if (isMapped!(E, member)) {
  case member:
        alias M = typeof(__traits(getMember, E.init, member));
        static if (isIdType!M)
          return __traits(getMember, e, member).value;
        else static if (is(M == bool))
          return __traits(getMember, e, member) ? "true" : "false";
        else
          return cast(string) __traits(getMember, e, member);
      }
  default:
    assert(false, E.stringof ~ "." ~ name);
  }
}

private void setAttribute(E)(ref E e, string name, string text) {
  import std.traits : FieldNameTuple;

  switch (name) {
    static foreach (member; FieldNameTuple!E)
      static if (isMapped!(E, member)) {
  case member:
        alias M = typeof(__traits(getMember, E.init, member));
        static if (isIdType!M)
          __traits(getMember, e, member) = M(text);
        else static if (is(M == bool))
          __traits(getMember, e, member) = text.length ? text == "true" : __traits(getMember, E.init, member);
        else static if (is(M == enum)) {
          if (text.length && !domainEnumValues!M.canFind(text)) // codes are case sensitive
            throw HealthFhirException.invalid("error.invalidValue", "@field." ~ name, text, domainEnumValues!M.join(", "));
          __traits(getMember, e, member) = cast(M) text;
        } else
          __traits(getMember, e, member) = text;
        return;
      }
  default:
    assert(false, E.stringof ~ "." ~ name);
  }
}

// ── reading ───────────────────────────────────────────────────────────────

/// A JSON number as decimal text without an exponent.
string decimalText(Json j) @trusted {
  if (j.type == Json.Type.int_ || j.type == Json.Type.bigInt)
    return j.toString;
  auto text = format("%.15g", j.get!double);
  if (!text.canFind('e'))
    return text;
  text = format("%.18f", j.get!double).stripRight("0");
  return text.endsWith(".") ? text[0 .. $ - 1] : text;
}

private string textAt(Json document, const FhirField f, string path, bool fallback) @trusted {
  auto j = elementAt(document, path);
  if (j.type == Json.Type.undefined)
    return "";
  Exception wrong() {
    return HealthFhirException.invalid("error.fhirType", path);
  }

  final switch (f.kind) {
  case FhirKind.text:
    if (j.type == Json.Type.string)
      return j.get!string.strip;
    if (fallback && j.type == Json.Type.bool_)
      return j.get!bool ? "true" : "false";
    throw wrong();
  case FhirKind.words:
  case FhirKind.lines:
    if (fallback && j.type == Json.Type.string)
      return j.get!string.strip;
    if (j.type != Json.Type.array || !j.get!(Json[]).all!(i => i.type == Json.Type.string || i.type == Json.Type.null_))
      throw wrong();
    return j.get!(Json[]).filter!(i => i.type == Json.Type.string).map!(i => i.get!string.strip)
      .join(f.kind == FhirKind.words ? " " : ", ");
  case FhirKind.boolean:
    if (j.type != Json.Type.bool_)
      throw wrong();
    return j.get!bool ? "true" : "false";
  case FhirKind.decimal:
    if (j.type != Json.Type.int_ && j.type != Json.Type.float_ && j.type != Json.Type.bigInt)
      throw wrong();
    return decimalText(j);
  case FhirKind.reference:
    if (j.type != Json.Type.string)
      throw wrong();
    auto prefix = f.target ~ "/";
    auto text = j.get!string;
    return text.startsWith(prefix) && isValidFhirId(text[prefix.length .. $]) ? text[prefix.length .. $] : "";
  }
}

private string fieldText(Json document, const FhirField f) {
  auto text = textAt(document, f, f.path, false);
  foreach (path; f.fallbacks)
    if (text.length == 0)
      text = textAt(document, f, path, true);
  return text;
}

/// Set the attributes from the document (all of them: what the document does not say is cleared).
void extractAttributes(E)(ref E e, Json document) {
  foreach (f; fhirFields!E)
    setAttribute(e, f.name, fieldText(document, f));
  static if (is(E == Observation)) {
    // "<5 mg/L" is not the number 5
    auto comparator = elementAt(document, "valueQuantity.comparator");
    if (comparator.type == Json.Type.string) {
      e.valueText = comparator.get!string ~ e.value ~ (e.unit.length ? " " ~ e.unit : "");
      e.value = "";
      e.unit = "";
    }
    if (e.value.length == 0) // the quantity or its number is missing
      e.unit = "";
  }
  static if (is(E == MedicationRequest))
    if (!e.medicationId.isNull) // the display of the reference is no second medication
      e.medicationText = "";
}

// ── writing ───────────────────────────────────────────────────────────────

private Json withText(Json document, const FhirField f, string text) {
  Json value;
  final switch (f.kind) {
  case FhirKind.text:
    value = Json(text);
    break;
  case FhirKind.words:
    value = Json(text.split.map!(w => Json(w)).array);
    break;
  case FhirKind.lines:
    value = Json(text.split(",").map!(w => w.strip).filter!(w => w.length > 0).map!(w => Json(w)).array);
    break;
  case FhirKind.boolean:
    value = Json(text == "true");
    break;
  case FhirKind.decimal:
    value = text.canFind('.') ? Json(text.to!double) : Json(text.to!long);
    break;
  case FhirKind.reference:
    value = Json(f.target ~ "/" ~ text);
    break;
  }
  document = withElement(document, f.path, value);
  if (f.system.length)
    document = withElement(document, f.path[0 .. $ - "code".length] ~ "system", Json(f.system));
  return document;
}

/// The document (of the entity before the change; empty for a new one) with
/// the attributes of the entity written into it.
Json applyAttributes(E)(const E e, Json document, bool creating) {
  E before;
  extractAttributes(before, document);
  enum fields = fhirFields!E;
  bool changed(const FhirField f) {
    return attributeText(e, f.name) != attributeText(before, f.name);
  }

  if (!fields.any!(f => changed(f)) && !creating)
    return document;
  auto original = document;
  // rebuild coded and choice elements as a whole
  bool[string] rebuilt;
  foreach (f; fields) {
    auto group = f.choice.length ? f.choice ~ "[x]" : f.replace;
    if (group.length == 0 || f.passive || group in rebuilt || !changed(f))
      continue;
    rebuilt[group] = true;
    document = f.choice.length ? withoutChoice(document, f.choice) : withoutElement(document, f.replace);
  }
  foreach (f; fields) {
    auto group = f.choice.length ? f.choice ~ "[x]" : f.replace;
    auto text = attributeText(e, f.name);
    auto again = group.length && group in rebuilt;
    if (f.kind == FhirKind.boolean) {
      if (changed(f) || (creating && text == "true"))
        document = withText(document, f, text);
      continue;
    }
    if (!again && !changed(f))
      continue;
    foreach (path; f.stale)
      document = withoutElement(document, path);
    if (text.length)
      document = withText(document, f, text);
    else if (!again)
      document = withoutElement(document, f.clear.length ? f.clear : f.path);
  }
  static if (is(E == Observation)) {
    if ("value[x]" in rebuilt) {
      if (e.value.length && e.unit == before.unit) // the coded unit still holds
        foreach (member; ["system", "code"]) {
          auto kept = elementAt(original, "valueQuantity." ~ member);
          if (kept.type == Json.Type.string)
            document = withElement(document, "valueQuantity." ~ member, kept);
        }
      if (e.value.length || e.valueText.length) // obs-6
        document = withoutElement(document, "dataAbsentReason");
    }
  }
  // a generated narrative repeats the old values
  if (memberIs(elementAt(document, "text"), "status", "generated"))
    document = withoutElement(document, "text");
  return document;
}

private bool memberIs(Json j, string key, string value) {
  return j.isObject && key in j && j[key].type == Json.Type.string && j[key].get!string == value;
}

/// What is stored of a resource: without type, id and the version (they come from the entity).
Json storedDocument(Json resource) @trusted {
  auto j = Json.emptyObject;
  foreach (string key, value; resource)
    if (key != "resourceType" && key != "id")
      j[key] = value;
  j = withoutElement(j, "meta.versionId");
  return withoutElement(j, "meta.lastUpdated");
}

Json documentOf(E)(const E e) {
  auto j = jsonOrUndefined(e.content);
  return j.isObject ? j : Json.emptyObject;
}

/// The complete FHIR resource of an entity.
Json fhirResource(E)(const E e) @trusted {
  auto j = documentOf(e);
  j["resourceType"] = E.stringof;
  j["id"] = e.id.value;
  if ("meta" !in j || !j["meta"].isObject)
    j["meta"] = Json.emptyObject;
  j["meta"]["versionId"] = e.revision.to!string;
  j["meta"]["lastUpdated"] = isoTimeText(e.updatedAt.toStdTime);
  return j;
}

/// The result of an observation, including the ones with components (blood pressure).
string observationResult(const Observation o) {
  if (o.resultText.length)
    return o.resultText;
  auto components = objectsOf(documentOf(o), "component");
  string[] parts;
  foreach (c; components) {
    Observation part;
    c["code"] = "code" in c ? c["code"] : Json.emptyObject;
    try
      extractAttributes(part, c);
    catch (HealthFhirException)
      continue;
    if (part.resultText.length)
      parts ~= (part.label.length ? part.label ~ " " : "") ~ part.resultText;
  }
  return parts.join(", ");
}

private Json[] objectsOf(Json document, string key) @trusted {
  Json[] items;
  if (key in document && document[key].type == Json.Type.array)
    foreach (c; document[key].get!(Json[]))
      if (c.isObject)
        items ~= c;
  return items;
}

/// Every attribute of every type is mapped, except revision and content.
unittest {
  import std.traits : FieldNameTuple;

  static foreach (E; FhirEntities)
    static foreach (name; FieldNameTuple!E)
      static if (!["tenantId", "id", "createdBy", "createdAt", "updatedBy", "updatedAt", "revision", "content"].canFind(name))
        static assert(isMapped!(E, name), E.stringof ~ "." ~ name);
}

/// Elements without an attribute survive; coded elements never mix old and new codes.
unittest {
  auto j = parseJsonString(`{"status":"final","code":{"coding":[{"system":"http://loinc.org","code":"2823-3","display":"Potassium"},
    {"system":"urn:local","code":"K"}]},"subject":{"reference":"Patient/p1","display":"Ada"},"valueQuantity":{"value":6.8,
    "unit":"mmol/L","system":"http://unitsofmeasure.org","code":"mmol/L"},"extension":[{"url":"urn:x","valueString":"kept"}],
    "text":{"status":"generated","div":"<div>6.8</div>"}}`);
  Observation o;
  o.id = ObservationId("o1");
  extractAttributes(o, j);
  assert(o.name == "Potassium" && o.code == "2823-3" && o.value == "6.8" && o.patientId.value == "p1");
  assert(applyAttributes(o, j, false) == j, "nothing changed");
  o.value = "4.1";
  auto k = applyAttributes(o, j, false);
  assert(k["valueQuantity"]["value"].get!double == 4.1 && k["valueQuantity"]["code"].get!string == "mmol/L");
  assert(k["code"]["coding"].length == 2 && k["extension"].length == 1 && "text" !in k);
  o.code = "2951-2";
  o.name = "Sodium";
  k = applyAttributes(o, k, false);
  assert(k["code"]["coding"].length == 1 && k["code"]["text"].get!string == "Sodium", k.toString);
  assert("display" !in k["code"]["coding"][0] && k["code"]["coding"][0]["system"].get!string == "http://loinc.org");
  o.value = "";
  o.unit = "";
  o.valueText = "hemolytic";
  k = applyAttributes(o, k, false);
  assert("valueQuantity" !in k && k["valueString"].get!string == "hemolytic");
}

///
unittest {
  Observation o;
  extractAttributes(o, parseJsonString(`{"status":"final","valueQuantity":{"value":5,"comparator":"<","unit":"mg/L"}}`));
  assert(o.value == "" && o.valueText == "<5 mg/L");
  o.content = `{"component":[{"code":{"text":"Systolic"},"valueQuantity":{"value":120,"unit":"mmHg"}},
    {"code":{"text":"Diastolic"},"valueQuantity":{"value":80,"unit":"mmHg"}}]}`;
  o.valueText = "";
  assert(observationResult(o) == "Systolic 120 mmHg, Diastolic 80 mmHg");
  MedicationRequest m;
  extractAttributes(m, parseJsonString(`{"medicationReference":{"reference":"Medication/m1","display":"Aspirin"}}`));
  assert(m.medicationId.value == "m1" && m.medicationText == "");
  extractAttributes(m, parseJsonString(`{"medicationReference":{"reference":"https://other/Medication/m1","display":"Aspirin"}}`));
  assert(m.medicationId.isNull && m.medicationText == "Aspirin");
  Patient p;
  assert(failsWith(HealthFhirErrorKind.invalid, () { extractAttributes(p, parseJsonString(`{"gender":"Male"}`)); }));
  assert(failsWith(HealthFhirErrorKind.invalid, () { extractAttributes(p, parseJsonString(`{"birthDate":1984}`)); }));
  assert(failsWith(HealthFhirErrorKind.invalid, () {
      requireResource(parseJsonString(`{"resourceType":"Patient","birthdate":"1984"}`), "Patient");
    }));
  assert(decimalText(Json(0.00001)) == "0.00001" && decimalText(Json(140)) == "140" && decimalText(Json(7.4)) == "7.4");
}
