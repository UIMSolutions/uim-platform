/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.responsibility.application.services.capabilities;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const RspPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-responsibility";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["workspaceStatuses"] = texts(domainEnumValues!WorkspaceStatus);
  j["workspaceTiers"] = texts(domainEnumValues!WorkspaceTier);
  j["cloudProviders"] = texts(domainEnumValues!CloudProvider);
  j["clusterStates"] = texts(domainEnumValues!ClusterState);
  j["clusterTypes"] = texts(domainEnumValues!ClusterType);
  j["warehouseTypes"] = texts(domainEnumValues!WarehouseType);
  j["warehouseSizes"] = texts(domainEnumValues!WarehouseSize);
  j["warehouseStates"] = texts(domainEnumValues!WarehouseState);
  j["notebookLanguages"] = texts(domainEnumValues!NotebookLanguage);
  j["notebookFormats"] = texts(domainEnumValues!NotebookFormat);
  j["jobStatuses"] = texts(domainEnumValues!JobStatus);
  j["taskTypes"] = texts(domainEnumValues!JobTaskType);
  j["runStates"] = texts(domainEnumValues!RunState);
  j["runTriggers"] = texts(domainEnumValues!RunTrigger);
  j["tableTypes"] = texts(domainEnumValues!TableType);
  j["tableFormats"] = texts(domainEnumValues!TableFormat);
  j["dataProductStatuses"] = texts(domainEnumValues!DataProductStatus);
  j["shareModes"] = texts(domainEnumValues!ShareMode);
  j["experimentStages"] = texts(domainEnumValues!ExperimentStage);
  j["modelStages"] = texts(domainEnumValues!ModelStage);
  j["sparkVersions"] = texts(knownSparkVersions);
  j["nodeTypes"] = texts(knownNodeTypes);
  j["regions"] = texts(knownRegions);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["maxNotebookBytes"] = policy.maxNotebookBytes;
  p["runRetentionDays"] = policy.runRetentionDays;
  p["logRetentionDays"] = policy.logRetentionDays;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", RspPolicy.init);
  assert(j["runStates"].length == 7 && j["scopes"].length == 5 && j["languages"].length == 2);
  assert(j["warehouseSizes"][0].get!string == "2X-Small");
}
