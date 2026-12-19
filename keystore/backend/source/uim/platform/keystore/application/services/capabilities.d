/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.keystore.application.services.capabilities;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const KstPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  Json quota(TenantPlan plan) {
    auto q = planQuota(plan);
    return Json(["keystores": Json(q.keystores), "entries": Json(q.entries), "passwords": Json(q.passwords)]);
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-keystore";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["keystoreFormats"] = texts(domainEnumValues!KeystoreFormat);
  j["keystoreLevels"] = texts(domainEnumValues!KeystoreLevel);
  j["keystoreStatuses"] = texts(domainEnumValues!KeystoreStatus);
  j["entryTypes"] = texts(domainEnumValues!KeyEntryType);
  j["entryFormats"] = texts(domainEnumValues!EntryFormat);
  j["validityStatuses"] = texts(domainEnumValues!ValidityStatus);
  j["lookupOrder"] = texts(lookupOrder("application", "subscription").map!(l => cast(string) l).array);
  j["maxKeystoreBytes"] = maxKeystoreBytes;
  j["maxEntryBytes"] = maxEntryBytes;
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
  p["providerTenant"] = policy.providerTenant;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", KstPolicy.init);
  assert(j["keystoreFormats"].length == 4 && j["scopes"].length == 4 && j["languages"].length == 2);
  assert(j["lookupOrder"][0].get!string == "subscription" && j["entryTypes"].length == 4);
  assert(j["planQuotas"]["free"]["keystores"].get!long == 10 && j["policy"]["certificateWarningDays"].get!long == 30);
}
