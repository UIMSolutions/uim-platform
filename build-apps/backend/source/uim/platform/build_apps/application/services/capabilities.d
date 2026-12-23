/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.build_apps.application.services.capabilities;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const BuildAppsPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-build-apps";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["bundleFormat"] = bundleFormat;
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
    quotas[plan] = Json(["applications": Json(q.applications), "buildsPerDay": Json(q.buildsPerDay), "users": Json(q.users)]);
  }
  j["planQuotas"] = quotas;
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["buildRetentionDays"] = policy.buildRetentionDays;
  p["providerTenant"] = policy.providerTenant;
  j["policy"] = p;
  return j;
}

/// The allowed values of every enumerated attribute of the design model.
Json valueListsJson() {
  auto j = Json.emptyObject;
  void put(E)(string name) {
    auto a = Json.emptyArray;
    foreach (v; domainEnumValues!E)
      a ~= Json(v);
    j[name] = a;
  }

  put!AppType("appType");
  put!AppStatus("appStatus");
  put!BuildState("buildState");
  put!PageType("pageType");
  put!ComponentCategory("componentCategory");
  put!ComponentStatus("componentStatus");
  put!EntityStatus("entityStatus");
  put!FieldType("fieldType");
  put!ConnectionType("connectionType");
  put!ConnectionStatus("connectionStatus");
  put!AuthMethod("authMethod");
  put!FlowTrigger("flowTrigger");
  put!FlowStatus("flowStatus");
  put!BuildTarget("buildTarget");
  put!BuildStatus("buildStatus");
  put!DeployStatus("deployStatus");
  put!ProjectRole("projectRole");
  put!MemberStatus("memberStatus");
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", BuildAppsPolicy.init);
  assert(j["values"]["pageType"].length == 8 && j["scopes"].length == 4 && j["languages"].length == 2);
  assert(j["planQuotas"]["free"]["applications"].get!long == 5 && j["policy"]["buildRetentionDays"].get!long == 90);
}
