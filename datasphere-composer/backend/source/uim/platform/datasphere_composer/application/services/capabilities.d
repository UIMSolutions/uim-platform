/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.datasphere_composer.application.services.capabilities;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const ComposerPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-datasphere-composer";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["profileAttributes"] = texts(profileAttributes);
  j["maxJsonBytes"] = maxJsonBytes;
  j["values"] = valueListsJson();
  j["plans"] = texts(domainEnumValues!TenantPlan);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto quotas = Json.emptyObject;
  foreach (plan; domainEnumValues!TenantPlan) {
    auto q = planQuota(cast(TenantPlan) plan);
    quotas[plan] = Json(["dataProducts": Json(q.dataProducts), "runsPerDay": Json(q.runsPerDay), "users": Json(q.users)]);
  }
  j["planQuotas"] = quotas;
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["runRetentionDays"] = policy.runRetentionDays;
  p["providerTenant"] = policy.providerTenant;
  j["policy"] = p;
  return j;
}

/// The allowed values of every enumerated attribute of the composition model.
Json valueListsJson() {
  auto j = Json.emptyObject;
  void put(E)(string name) {
    auto a = Json.emptyArray;
    foreach (v; domainEnumValues!E)
      a ~= Json(v);
    j[name] = a;
  }

  put!ProviderStatus("providerStatus");
  put!SystemType("systemType");
  put!ProductStatus("productStatus");
  put!UnificationModel("unificationModel");
  put!QualityRank("qualityRank");
  put!TimestampFormat("timestampFormat");
  put!TransformationType("transformation");
  put!AttributeDataType("dataType");
  put!RunStatus("runStatus");
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", ComposerPolicy.init);
  assert(j["values"]["qualityRank"].length == 5 && j["scopes"].length == 4 && j["languages"].length == 2);
  assert(j["planQuotas"]["free"]["dataProducts"].get!long == 5 && j["policy"]["runRetentionDays"].get!long == 90);
}
