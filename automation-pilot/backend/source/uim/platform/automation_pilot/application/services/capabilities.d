/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.automation_pilot.application.services.capabilities;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const AplPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  Json quota(TenantPlan plan) {
    auto q = planQuota(plan);
    return Json([
      "projects": Json(q.projects), "devSpaces": Json(q.devSpaces), "generationsPerDay": Json(q.generationsPerDay)
    ]);
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-automation-pilot";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["projectTypes"] = texts(domainEnumValues!ProjectType);
  j["techStacks"] = texts(domainEnumValues!TechStack);
  j["devSpaceKinds"] = texts(domainEnumValues!DevSpaceKind);
  j["devSpaceSizes"] = texts(domainEnumValues!DevSpaceSize);
  j["stages"] = texts(domainEnumValues!PipelineStage);
  j["triggers"] = texts(domainEnumValues!PipelineTrigger);
  j["jobStatuses"] = texts(domainEnumValues!JobStatus);
  j["platforms"] = texts(domainEnumValues!Platform);
  j["landscapes"] = texts(domainEnumValues!Landscape);
  j["deploymentStatuses"] = texts(domainEnumValues!DeploymentStatus);
  j["services"] = texts(domainEnumValues!ServiceKind);
  j["generationTypes"] = texts(domainEnumValues!GenerationType);
  j["plans"] = texts(domainEnumValues!TenantPlan);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  j["catalogTemplates"] = templateCatalog.length;
  auto quotas = Json.emptyObject;
  foreach (plan; domainEnumValues!TenantPlan)
    quotas[plan] = quota(cast(TenantPlan) plan);
  j["planQuotas"] = quotas;
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["jobTimeoutMinutes"] = policy.jobTimeoutMinutes;
  p["longJobMinutes"] = policy.longJobMinutes;
  p["devSpaceAutoStopHours"] = policy.devSpaceAutoStopHours;
  p["maxRunningDevSpaces"] = policy.maxRunningDevSpaces;
  p["providerTenant"] = policy.providerTenant;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", AplPolicy.init);
  assert(j["landscapes"].length == 3 && j["scopes"].length == 5 && j["languages"].length == 2);
  assert(j["techStacks"][0].get!string == "cap-nodejs" && j["planQuotas"]["free"]["projects"].get!long == 3);
  assert(j["policy"]["jobTimeoutMinutes"].get!long == 60 && j["catalogTemplates"].get!long >= 6);
}
