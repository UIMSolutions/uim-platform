/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.abap_compiler.application.services.capabilities;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const AbapPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-abap-compiler";
  j["abapRelease"] = "7.51 (subset)";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["programTypes"] = texts(domainEnumValues!ProgramType);
  j["programLanguages"] = texts(programLanguages);
  j["compileStates"] = texts(domainEnumValues!CompileState);
  j["jobStatuses"] = texts(domainEnumValues!CompilationStatus);
  j["severities"] = texts(domainEnumValues!DiagnosticSeverity);
  j["keywords"] = abapKeywords.length;
  j["maxSourceBytes"] = maxSourceBytes;
  j["plans"] = texts(domainEnumValues!TenantPlan);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto quotas = Json.emptyObject;
  foreach (plan; domainEnumValues!TenantPlan) {
    auto q = planQuota(cast(TenantPlan) plan);
    quotas[plan] = Json(["programs": Json(q.programs), "compilationsPerDay": Json(q.compilationsPerDay), "users": Json(q.users)]);
  }
  j["planQuotas"] = quotas;
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["jobRetentionDays"] = policy.jobRetentionDays;
  p["providerTenant"] = policy.providerTenant;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", AbapPolicy.init);
  assert(j["programTypes"].length == 8 && j["scopes"].length == 4 && j["languages"].length == 2);
  assert(j["planQuotas"]["free"]["programs"].get!long == 25 && j["policy"]["jobRetentionDays"].get!long == 14);
}
