/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.customer_identity.application.services.capabilities;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const CidPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  Json quota(TenantPlan plan) {
    auto q = planQuota(plan);
    return Json([
      "commands": Json(q.commands), "executionsPerDay": Json(q.executionsPerDay), "schedules": Json(q.schedules)
    ]);
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-customer-identity";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["stepKinds"] = texts(domainEnumValues!StepKind);
  j["parameterTypes"] = texts(domainEnumValues!ParameterType);
  j["errorPolicies"] = texts(domainEnumValues!ErrorPolicy);
  j["executionStatuses"] = texts(domainEnumValues!ExecutionStatus);
  j["stepStatuses"] = texts(domainEnumValues!StepStatus);
  j["executionTriggers"] = texts(domainEnumValues!ExecutionTrigger);
  j["scheduleKinds"] = texts(domainEnumValues!ScheduleKind);
  j["httpMethods"] = texts(httpMethods);
  j["accountScopes"] = texts(accountScopes);
  j["maxCallDepth"] = maxCallDepth;
  j["plans"] = texts(domainEnumValues!TenantPlan);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  j["builtInCatalogs"] = builtInCatalogs.length;
  j["builtInCommands"] = builtInCatalogs.map!(c => c.commands.length).sum;
  auto quotas = Json.emptyObject;
  foreach (plan; domainEnumValues!TenantPlan)
    quotas[plan] = quota(cast(TenantPlan) plan);
  j["planQuotas"] = quotas;
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["executionRetentionDays"] = policy.executionRetentionDays;
  p["accountExpiryWarningDays"] = policy.accountExpiryWarningDays;
  p["providerTenant"] = policy.providerTenant;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", CidPolicy.init);
  assert(j["stepKinds"].length == 6 && j["scopes"].length == 5 && j["languages"].length == 2);
  assert(j["planQuotas"]["free"]["commands"].get!long == 10 && j["accountScopes"].length == 4);
  assert(j["policy"]["executionRetentionDays"].get!long == 90 && j["builtInCommands"].get!long == 8);
}
