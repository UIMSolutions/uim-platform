/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Collections of the document store. Every record carries its id, tenant and
/// audit attributes; references are plain ids (they can therefore be filtered
/// without mapping). A FHIR resource also carries its complete document
/// ("content").
module uim.platform.health_fhir.persistence.records.collections;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

enum Collections : string {
  patients = "hf.patients",
  practitioners = "hf.practitioners",
  organizations = "hf.organizations",
  encounters = "hf.encounters",
  conditions = "hf.conditions",
  observations = "hf.observations",
  medications = "hf.medications",
  medicationRequests = "hf.medicationRequests",
  tenants = "hf.tenants",
  roles = "hf.roles",
  users = "hf.users",
  logs = "hf.logs"
}

/// Every collection (offboarding a tenant removes its records in all).
string[] allCollections() {
  import std.traits : EnumMembers;

  string[] names;
  static foreach (m; EnumMembers!Collections)
    names ~= cast(string) m;
  return names;
}
