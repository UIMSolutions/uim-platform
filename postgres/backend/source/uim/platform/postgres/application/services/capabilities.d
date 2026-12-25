/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.postgres.application.services.capabilities;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const PostgresPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-postgres";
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
    quotas[plan] = Json(["instances": Json(q.instances), "bindings": Json(q.bindings), "users": Json(q.users)]);
  }
  j["planQuotas"] = quotas;
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["bindingRetentionDays"] = policy.bindingRetentionDays;
  p["providerTenant"] = policy.providerTenant;
  j["policy"] = p;
  return j;
}

/// The allowed values of every enumerated attribute of the Postgres model.
Json valueListsJson() {
  auto j = Json.emptyObject;
  void put(E)(string name) {
    auto a = Json.emptyArray;
    foreach (v; domainEnumValues!E)
      a ~= Json(v);
    j[name] = a;
  }

  put!InstanceStatus("instanceStatus");
  put!PlanTier("planTier");
  put!Hyperscaler("hyperscaler");
  put!PostgresVersion("engineVersion");
  put!BindingStatus("bindingStatus");
  put!SslMode("sslMode");
  put!DatabaseUserStatus("databaseUserStatus");
  put!DatabaseRole("databaseRole");
  put!ExtensionStatus("extensionStatus");
  put!BackupStatus("backupStatus");
  put!MaintenanceStatus("maintenanceStatus");
  put!Weekday("dayOfWeek");
  put!AuditLogLevel("auditLogLevel");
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

  put!InstanceStatus("instance");
  put!BindingStatus("binding");
  put!DatabaseUserStatus("databaseUser");
  put!ExtensionStatus("extension");
  put!BackupStatus("backupPolicy");
  put!MaintenanceStatus("maintenanceWindow");
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", PostgresPolicy.init);
  assert(j["values"]["sslMode"].length == 6 && j["scopes"].length == 4 && j["languages"].length == 2);
  assert(j["planQuotas"]["free"]["instances"].get!long == 2 && j["policy"]["bindingRetentionDays"].get!long == 90);
  assert(j["transitions"]["instance"]["active"].length == 3 && j["transitions"]["binding"]["revoked"].length == 0);
}
