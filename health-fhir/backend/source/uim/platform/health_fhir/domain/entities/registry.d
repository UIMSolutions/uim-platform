/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The FHIR resource types of the service. Generic code (use cases, FHIR
/// mapping, repositories, OData model, search) iterates over this list, so a
/// new type needs its entity here, a repository and its mapping table.
module uim.platform.health_fhir.domain.entities.registry;

public import std.meta : AliasSeq, anySatisfy, Filter;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

alias FhirEntities = AliasSeq!(Patient, Practitioner, Organization, Encounter, Condition, Observation, Medication,
  MedicationRequest);

/// The typed id of an entity.
alias IdOf(E) = typeof(E.init.id);

/// Member name of the type in the repositories and ports ("MedicationRequest" → "medicationRequests").
enum string memberOf(E) = lowerFirst(E.stringof) ~ "s";

/// Catalog term and event prefix of the type ("medicationRequest").
enum string termOf(E) = lowerFirst(E.stringof);

/// Resources about one patient; the others are master data (maintained with the scope Manage).
enum bool isClinical(E) = is(E == Patient) || __traits(hasMember, E, "patientId");

string lowerFirst(string name) pure {
  return name.length && name[0] >= 'A' && name[0] <= 'Z' ? cast(char)(name[0] + 32) ~ name[1 .. $] : name;
}

/// "Patient", "Practitioner", …
string[] fhirTypes() {
  string[] names;
  static foreach (E; FhirEntities)
    names ~= E.stringof;
  return names;
}

/// Is M the id of one of the resource types?
enum bool isResourceId(M) = anySatisfy!(IsIdOf!M, FhirEntities);

private template IsIdOf(M) {
  enum bool IsIdOf(E) = is(M == IdOf!E);
}

/// The resource type a typed id refers to (PatientId → Patient).
alias EntityOfId(M) = Filter!(IsIdOf!M, FhirEntities)[0];

///
unittest {
  assert(memberOf!MedicationRequest == "medicationRequests" && termOf!Patient == "patient");
  assert(isClinical!Observation && isClinical!Patient && !isClinical!Medication && fhirTypes.length == 8);
}
