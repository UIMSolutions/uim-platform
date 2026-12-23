/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.health_fhir.application.services.capabilities;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

enum string fhirVersion = "4.0.1";

Json capabilitiesJson(string storage, string securityMode, const HealthFhirPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-health-fhir";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["fhirVersion"] = fhirVersion;
  j["resourceTypes"] = texts(fhirTypes);
  j["maxResourceBytes"] = maxJsonBytes;
  j["values"] = valueListsJson();
  j["plans"] = texts(domainEnumValues!TenantPlan);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto quotas = Json.emptyObject;
  foreach (plan; domainEnumValues!TenantPlan) {
    auto q = planQuota(cast(TenantPlan) plan);
    quotas[plan] = Json(["patients": Json(q.patients), "records": Json(q.records), "users": Json(q.users)]);
  }
  j["planQuotas"] = quotas;
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["providerTenant"] = policy.providerTenant;
  j["policy"] = p;
  return j;
}

/// The allowed values of every enumerated attribute, and the usual codes of the
/// extensible ones.
Json valueListsJson() {
  auto j = Json.emptyObject;
  void put(E)(string name) {
    auto a = Json.emptyArray;
    foreach (v; domainEnumValues!E)
      a ~= Json(v);
    j[name] = a;
  }

  void usual(string name, const string[] codes) {
    auto a = Json.emptyArray;
    foreach (c; codes)
      a ~= Json(c);
    j[name] = a;
  }

  put!Gender("gender");
  put!EncounterStatus("encounterStatus");
  put!ClinicalStatus("clinicalStatus");
  put!VerificationStatus("verificationStatus");
  put!ObservationStatus("observationStatus");
  put!MedicationStatus("medicationStatus");
  put!MedicationRequestStatus("medicationRequestStatus");
  put!RequestIntent("intent");
  put!RequestPriority("priority");
  usual("encounterClass", encounterClasses);
  usual("conditionCategory", conditionCategories);
  usual("observationCategory", observationCategories);
  usual("interpretation", interpretations);
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", HealthFhirPolicy.init);
  assert(j["values"]["gender"].length == 4 && j["scopes"].length == 4 && j["languages"].length == 2);
  assert(j["planQuotas"]["free"]["patients"].get!long == 100 && j["resourceTypes"].length == 8);
}
