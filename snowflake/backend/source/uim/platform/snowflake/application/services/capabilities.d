/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.snowflake.application.services.capabilities;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const SnowflakePolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-snowflake";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["maxJsonBytes"] = maxJsonBytes;
  j["values"] = valueListsJson();
  j["transitions"] = transitionsJson();
  j["plans"] = texts(domainEnumValues!TenantPlan);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto quotas = Json.emptyObject;
  foreach (plan; domainEnumValues!TenantPlan) {
    auto q = planQuota(cast(TenantPlan) plan);
    quotas[plan] = Json(["accounts": Json(q.accounts), "warehouses": Json(q.warehouses), "users": Json(q.users)]);
  }
  j["planQuotas"] = quotas;
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["requestRetentionDays"] = policy.requestRetentionDays;
  p["providerTenant"] = policy.providerTenant;
  j["policy"] = p;
  return j;
}

/// The allowed values of every enumerated attribute of the Snowflake model.
Json valueListsJson() {
  auto j = Json.emptyObject;
  void put(E)(string name) {
    auto a = Json.emptyArray;
    foreach (v; domainEnumValues!E)
      a ~= Json(v);
    j[name] = a;
  }

  put!AccountStatus("accountStatus");
  put!ConnectorStatus("connectorStatus");
  put!WarehouseSize("warehouseSize");
  put!WarehouseStatus("warehouseStatus");
  put!DatabaseStatus("databaseStatus");
  put!ShareStatus("shareStatus");
  put!ProvisioningStatus("requestStatus");
  put!PrivilegeType("privilege");
  return j;
}

/// The state machines: resource → state → allowed next states.
Json transitionsJson() {
  auto j = Json.emptyObject;
  void put(E)(string name) {
    auto states = Json.emptyObject;
    foreach (from; domainEnumValues!E) {
      auto a = Json.emptyArray;
      foreach (to; nextStates(cast(E) from))
        a ~= Json(cast(string) to);
      states[from] = a;
    }
    j[name] = states;
  }

  put!AccountStatus("account");
  put!ConnectorStatus("connector");
  put!WarehouseStatus("warehouse");
  put!DatabaseStatus("database");
  put!ShareStatus("share");
  put!ProvisioningStatus("request");
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", SnowflakePolicy.init);
  assert(j["values"]["warehouseSize"].length == 10 && j["scopes"].length == 4 && j["languages"].length == 2);
  assert(j["planQuotas"]["free"]["accounts"].get!long == 2 && j["policy"]["requestRetentionDays"].get!long == 90);
  assert(j["transitions"]["account"]["pending"].length == 3 && j["transitions"]["request"]["completed"].length == 0);
}
