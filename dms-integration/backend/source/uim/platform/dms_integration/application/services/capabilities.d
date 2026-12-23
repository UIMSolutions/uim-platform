/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.dms_integration.application.services.capabilities;

import std.meta : AliasSeq;
import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const DmsPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-dms-integration";
  j["enumerations"] = Json.emptyObject;
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  static foreach (E; AliasSeq!(RepositoryType, RepositoryStatus, CmisVersion, FolderType, DocumentStatus, DocumentType,
      Confidentiality, PrincipalType, PermissionLevel))
    j["enumerations"][E.stringof] = texts(domainEnumValues!E);
  j["maxTags"] = maxTags;
  j["maxFolderDepth"] = maxFolderDepth;
  j["documentActions"] = texts(domainEnumValues!DocumentAction);
  j["versioning"] = texts(["checkOut", "cancelCheckOut", "checkIn"]);
  j["plans"] = texts(domainEnumValues!TenantPlan);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto quotas = Json.emptyObject;
  foreach (plan; domainEnumValues!TenantPlan) {
    auto q = planQuota(cast(TenantPlan) plan);
    quotas[plan] = Json(["repositories": Json(q.repositories), "documents": Json(q.documents), "users": Json(q.users)]);
  }
  j["planQuotas"] = quotas;
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["repositoryCheckSeconds"] = policy.repositoryCheckSeconds;
  p["staleCheckoutDays"] = policy.staleCheckoutDays;
  p["expiryWarningDays"] = policy.expiryWarningDays;
  p["providerTenant"] = policy.providerTenant;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", DmsPolicy.init);
  assert(j["enumerations"]["DocumentStatus"].length == 4 && j["scopes"].length == 4 && j["languages"].length == 2);
  assert(j["planQuotas"]["free"]["documents"].get!long == 100 && j["policy"]["staleCheckoutDays"].get!long == 7);
}
