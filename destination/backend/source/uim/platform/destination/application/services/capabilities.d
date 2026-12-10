/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.destination.application.services.capabilities;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const DstPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  Json quota(TenantPlan plan) {
    auto q = planQuota(plan);
    return Json([
      "destinations": Json(q.destinations), "certificates": Json(q.certificates), "fragments": Json(q.fragments)
    ]);
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-destination";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["destinationTypes"] = texts(domainEnumValues!DestinationType);
  j["proxyTypes"] = texts(domainEnumValues!ProxyType);
  j["authentications"] = texts(domainEnumValues!AuthenticationType);
  auto byType = Json.emptyObject;
  foreach (t; domainEnumValues!DestinationType)
    byType[t] = texts(allowedAuthentications(cast(DestinationType) t).map!(a => cast(string) a).array);
  j["authenticationsByType"] = byType;
  auto needs = Json.emptyObject;
  foreach (a; domainEnumValues!AuthenticationType)
    needs[a] = texts(requiredAttributes(cast(AuthenticationType) a));
  j["requiredAttributes"] = needs;
  j["levels"] = texts(domainEnumValues!DestinationLevel);
  j["connectionStatuses"] = texts(domainEnumValues!ConnectionStatus);
  j["certificateKinds"] = texts(domainEnumValues!CertificateKind);
  j["certificateFormats"] = texts(domainEnumValues!CertificateFormat);
  j["certificateStatuses"] = texts(domainEnumValues!CertificateStatus);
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
  p["certificateWarningDays"] = policy.certificateWarningDays;
  p["allowOutbound"] = policy.allowOutbound;
  p["connectionTimeoutMs"] = policy.connectionTimeoutMs;
  p["recheckHours"] = policy.recheckHours;
  p["tokenCacheSeconds"] = policy.tokenCacheSeconds;
  p["providerTenant"] = policy.providerTenant;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", DstPolicy.init);
  assert(j["destinationTypes"].length == 5 && j["scopes"].length == 4 && j["languages"].length == 2);
  assert(j["authenticationsByType"]["TCP"].length == 1 && j["requiredAttributes"]["BasicAuthentication"].length == 2);
  assert(j["planQuotas"]["free"]["destinations"].get!long == 10 && j["policy"]["certificateWarningDays"].get!long == 30);
}
