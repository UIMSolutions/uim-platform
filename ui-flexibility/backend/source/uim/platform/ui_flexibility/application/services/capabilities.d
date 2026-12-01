/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.ui_flexibility.application.services.capabilities;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const FlxPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-ui-flexibility";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["layers"] = texts(domainEnumValues!FlexLayer);
  j["changeTypes"] = texts(knownChangeTypes);
  j["variantTypes"] = texts(domainEnumValues!FlexVariantType);
  j["visibilities"] = texts(domainEnumValues!FlexVisibility);
  j["versionStatuses"] = texts(domainEnumValues!FlexVersionStatus);
  j["personalizationScopes"] = texts(domainEnumValues!FlexPersonalizationScope);
  j["aspects"] = texts(knownAspects);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["maxContentBytes"] = policy.maxContentBytes;
  p["maxChangesPerApplication"] = policy.maxChangesPerApplication;
  p["keepInactiveVersions"] = policy.keepInactiveVersions;
  p["logRetentionDays"] = policy.logRetentionDays;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", FlxPolicy.init);
  assert(j["layers"].length == 5 && j["scopes"].length == 6 && j["languages"].length == 2);
}
