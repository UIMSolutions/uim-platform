/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.html_repository.application.services.capabilities;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const HtmlRepositoryPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-html-repository";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["fileStores"] = texts(["memory", "filesystem", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["maxJsonBytes"] = maxJsonBytes;
  j["values"] = valueListsJson();
  j["versionTransitions"] = versionTransitionsJson();
  j["plans"] = texts(domainEnumValues!TenantPlan);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto quotas = Json.emptyObject;
  foreach (plan; domainEnumValues!TenantPlan) {
    auto q = planQuota(cast(TenantPlan) plan);
    quotas[plan] = Json(["appHosts": Json(q.appHosts), "apps": Json(q.apps), "users": Json(q.users)]);
  }
  j["planQuotas"] = quotas;
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["versionRetentionDays"] = policy.versionRetentionDays;
  p["deploymentRetentionDays"] = policy.deploymentRetentionDays;
  p["maxFileBytes"] = policy.maxFileBytes;
  p["maxArchiveBytes"] = policy.maxArchiveBytes;
  p["maxTenantFileBytes"] = policy.maxTenantFileBytes;
  p["providerTenant"] = policy.providerTenant;
  j["policy"] = p;
  return j;
}

/// The allowed values of every enumerated attribute of the repository model.
Json valueListsJson() {
  auto j = Json.emptyObject;
  void put(E)(string name) {
    auto a = Json.emptyArray;
    foreach (v; domainEnumValues!E)
      a ~= Json(v);
    j[name] = a;
  }

  put!AppHostPlan("appHostPlan");
  put!AppHostStatus("appHostStatus");
  put!AppVisibility("visibility");
  put!AppStatus("appStatus");
  put!VersionStatus("versionStatus");
  put!DeploymentOperation("deploymentOperation");
  put!DeploymentStatus("deploymentStatus");
  put!RouteAuthentication("authenticationType");
  return j;
}

/// The state machine of the versions: state → allowed next states.
Json versionTransitionsJson() {
  auto j = Json.emptyObject;
  foreach (from; domainEnumValues!VersionStatus) {
    auto a = Json.emptyArray;
    foreach (to; domainEnumValues!VersionStatus)
      if (canTransition(cast(VersionStatus) from, cast(VersionStatus) to))
        a ~= Json(to);
    j[from] = a;
  }
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", HtmlRepositoryPolicy.init);
  assert(j["values"]["versionStatus"].length == 4 && j["scopes"].length == 4 && j["languages"].length == 2);
  assert(j["planQuotas"]["free"]["apps"].get!long == 5 && j["policy"]["versionRetentionDays"].get!long == 30);
  assert(j["versionTransitions"]["draft"].length == 2 && j["values"]["visibility"][1].get!string == "public");
}
