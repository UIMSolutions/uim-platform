/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.integration_suite.application.services.capabilities;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const IsuPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  Json quota(TenantPlan plan) {
    auto q = planQuota(plan);
    return Json([
      "flows": Json(q.flows), "messagesPerDay": Json(q.messagesPerDay), "apiProxies": Json(q.apiProxies)
    ]);
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-integration-suite";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["packageStatuses"] = texts(domainEnumValues!PackageStatus);
  j["runtimeStatuses"] = texts(domainEnumValues!RuntimeStatus);
  j["directions"] = texts(domainEnumValues!FlowDirection);
  j["adapters"] = texts(domainEnumValues!AdapterType);
  j["mappingStatuses"] = texts(domainEnumValues!MappingStatus);
  j["standards"] = texts(domainEnumValues!B2bStandard);
  j["apiStatuses"] = texts(domainEnumValues!ApiStatus);
  j["policies"] = texts(domainEnumValues!PolicyType);
  j["queueStatuses"] = texts(domainEnumValues!QueueStatus);
  j["partnerTypes"] = texts(domainEnumValues!PartnerType);
  j["messageStatuses"] = texts(domainEnumValues!MessageStatus);
  j["simulation"] = Json(["errorMarker": Json(errorMarker), "timeoutMarker": Json(timeoutMarker)]);
  j["webhookEvents"] = texts(webhookEvents);
  j["accountScopes"] = texts(accountScopes);
  j["plans"] = texts(domainEnumValues!TenantPlan);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto quotas = Json.emptyObject;
  foreach (plan; domainEnumValues!TenantPlan)
    quotas[plan] = quota(cast(TenantPlan) plan);
  j["planQuotas"] = quotas;
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["messageRetentionDays"] = policy.messageRetentionDays;
  p["accountExpiryWarningDays"] = policy.accountExpiryWarningDays;
  p["providerTenant"] = policy.providerTenant;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", IsuPolicy.init);
  assert(j["runtimeStatuses"].length == 3 && j["scopes"].length == 5 && j["languages"].length == 2);
  assert(j["planQuotas"]["free"]["flows"].get!long == 10 && j["accountScopes"].length == 4);
  assert(j["policy"]["messageRetentionDays"].get!long == 30 && j["webhookEvents"].length == 9);
}
