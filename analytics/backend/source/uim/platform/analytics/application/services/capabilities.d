/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.analytics.application.services.capabilities;

import std.meta : AliasSeq;
import uim.platform.analytics;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const AnalyticsPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-analytics";
  j["enumerations"] = Json.emptyObject;
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  static foreach (E; AliasSeq!(ConnectionType, ConnectionMode, ConnectionStatus, AuthenticationType, AssetKind,
      AssetStatus, AssetVisibility))
    j["enumerations"][E.stringof] = texts(domainEnumValues!E);
  j["maxLabels"] = maxLabels;
  j["assetActions"] = texts(domainEnumValues!AssetAction);
  j["plans"] = texts(domainEnumValues!TenantPlan);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto quotas = Json.emptyObject;
  foreach (plan; domainEnumValues!TenantPlan) {
    auto q = planQuota(cast(TenantPlan) plan);
    quotas[plan] = Json(["connections": Json(q.connections), "assets": Json(q.assets), "users": Json(q.users)]);
  }
  j["planQuotas"] = quotas;
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["connectionCheckSeconds"] = policy.connectionCheckSeconds;
  p["staleDraftDays"] = policy.staleDraftDays;
  p["providerTenant"] = policy.providerTenant;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", AnalyticsPolicy.init);
  assert(j["enumerations"]["AssetKind"].length == 5 && j["scopes"].length == 4 && j["languages"].length == 2);
  assert(j["planQuotas"]["free"]["assets"].get!long == 50 && j["policy"]["staleDraftDays"].get!long == 30);
}
