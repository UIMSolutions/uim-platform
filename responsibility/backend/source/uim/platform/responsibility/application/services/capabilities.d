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
  j["ruleTypes"] = texts(domainEnumValues!RuleType);
  j["ruleStatuses"] = texts(domainEnumValues!RuleStatus);
  j["teamStatuses"] = texts(domainEnumValues!TeamStatus);
  j["memberRoles"] = texts(domainEnumValues!MemberRole);
  j["functionStatuses"] = texts(domainEnumValues!FunctionStatus);
  j["contextStatuses"] = texts(domainEnumValues!ContextStatus);
  j["definitionStatuses"] = texts(domainEnumValues!DefinitionStatus);
  j["assignmentScopes"] = texts(domainEnumValues!AssignmentScope);
  j["determinationStatuses"] = texts(domainEnumValues!DeterminationStatus);
  j["expressionOperators"] = texts(["==", "!=", "<", "<=", ">", ">=", "in", "contains", "startsWith"]);
  j["scopeAttributes"] = texts([regionAttribute, siteAttribute]);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["determinationRetentionDays"] = policy.determinationRetentionDays;
  p["memberRetentionDays"] = policy.memberRetentionDays;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", RspPolicy.init);
  assert(j["ruleTypes"].length == 4 && j["scopes"].length == 5 && j["languages"].length == 2);
  assert(j["assignmentScopes"][0].get!string == "global");
}
