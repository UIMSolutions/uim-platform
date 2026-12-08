/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.feature_flags.application.services.capabilities;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const FflPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-feature-flags";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["flagTypes"] = texts(domainEnumValues!FlagType);
  j["flagStates"] = texts(domainEnumValues!FlagState);
  j["environments"] = texts(domainEnumValues!InstanceEnvironment);
  j["ruleTypes"] = texts(domainEnumValues!RuleType);
  j["ruleOperators"] = texts(domainEnumValues!RuleOperator);
  j["evaluationReasons"] = texts(domainEnumValues!EvaluationReason);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  j["maxVariations"] = maxVariations;
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["expiryWarningDays"] = policy.expiryWarningDays;
  p["unusedFlagDays"] = policy.unusedFlagDays;
  p["maxEvaluationBatch"] = policy.maxEvaluationBatch;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", FflPolicy.init);
  assert(j["flagTypes"].length == 4 && j["scopes"].length == 5 && j["languages"].length == 2);
  assert(j["ruleOperators"][2].get!string == "in" && j["ruleTypes"].length == 3);
  assert(j["policy"]["unusedFlagDays"].get!long == 30);
}
