/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.alert_notification.application.services.capabilities;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const AnsPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-alert-notification";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["planTiers"] = texts(domainEnumValues!PlanTier);
  j["planStatuses"] = texts(domainEnumValues!PlanStatus);
  j["hyperscalers"] = texts(domainEnumValues!Hyperscaler);
  j["redisVersions"] = texts(domainEnumValues!RedisVersion);
  j["instanceStatuses"] = texts(domainEnumValues!InstanceStatus);
  j["maxMemoryPolicies"] = texts(domainEnumValues!MaxMemoryPolicy);
  j["persistenceModes"] = texts(domainEnumValues!PersistenceMode);
  j["bindingStatuses"] = texts(domainEnumValues!BindingStatus);
  j["accessActions"] = texts(domainEnumValues!AccessAction);
  j["backupStatuses"] = texts(domainEnumValues!BackupStatus);
  j["entryTypes"] = texts(domainEnumValues!CacheEntryType);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["deletedRetentionDays"] = policy.deletedRetentionDays;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", AnsPolicy.init);
  assert(j["hyperscalers"].length == 4 && j["scopes"].length == 5 && j["languages"].length == 2);
  assert(j["maxMemoryPolicies"][1].get!string == "allkeys-lru" && j["entryTypes"].length == 6);
}
