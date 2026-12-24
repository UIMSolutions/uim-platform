/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.situation_automation.application.services.capabilities;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const SituationAutomationPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-situation-automation";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["maxJsonBytes"] = maxJsonBytes;
  j["values"] = valueListsJson();
  j["situationTransitions"] = situationTransitionsJson();
  j["plans"] = texts(domainEnumValues!TenantPlan);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto quotas = Json.emptyObject;
  foreach (plan; domainEnumValues!TenantPlan) {
    auto q = planQuota(cast(TenantPlan) plan);
    quotas[plan] = Json(["templates": Json(q.templates), "rules": Json(q.rules), "users": Json(q.users)]);
  }
  j["planQuotas"] = quotas;
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["situationRetentionDays"] = policy.situationRetentionDays;
  p["providerTenant"] = policy.providerTenant;
  j["policy"] = p;
  return j;
}

/// The allowed values of every enumerated attribute of the automation model.
Json valueListsJson() {
  auto j = Json.emptyObject;
  void put(E)(string name) {
    auto a = Json.emptyArray;
    foreach (v; domainEnumValues!E)
      a ~= Json(v);
    j[name] = a;
  }

  put!SituationCategory("category");
  put!SituationSeverity("severity");
  put!TemplateStatus("templateStatus");
  put!SituationStatus("situationStatus");
  put!ResolutionType("resolution");
  put!ActionType("actionType");
  put!ActionStatus("actionStatus");
  put!RuleStatus("ruleStatus");
  put!ConditionOperator("conditionOperator");
  return j;
}

/// The state machine of the situations: state → allowed next states.
Json situationTransitionsJson() {
  auto j = Json.emptyObject;
  foreach (from; domainEnumValues!SituationStatus) {
    auto a = Json.emptyArray;
    foreach (to; domainEnumValues!SituationStatus)
      if (canTransition(cast(SituationStatus) from, cast(SituationStatus) to))
        a ~= Json(to);
    j[from] = a;
  }
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", SituationAutomationPolicy.init);
  assert(j["values"]["situationStatus"].length == 5 && j["scopes"].length == 4 && j["languages"].length == 2);
  assert(j["planQuotas"]["free"]["templates"].get!long == 3 && j["policy"]["situationRetentionDays"].get!long == 90);
  assert(j["situationTransitions"]["open"].length == 4 && j["situationTransitions"]["resolved"].length == 1);
}
