/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.private_link.application.services.capabilities;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const PrivateLinkPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-private-link";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["maxJsonBytes"] = maxJsonBytes;
  j["values"] = valueListsJson();
  j["endpointTransitions"] = endpointTransitionsJson();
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

/// The allowed values of every enumerated attribute of the connectivity model.
Json valueListsJson() {
  auto j = Json.emptyObject;
  void put(E)(string name) {
    auto a = Json.emptyArray;
    foreach (v; domainEnumValues!E)
      a ~= Json(v);
    j[name] = a;
  }

  put!IaasProvider("iaasProvider");
  put!ServicePlan("servicePlan");
  put!InstanceStatus("instanceStatus");
  put!EndpointStatus("endpointStatus");
  put!BindingStatus("bindingStatus");
  return j;
}

/// The state machine of the private endpoints: state → allowed next states.
Json endpointTransitionsJson() {
  auto j = Json.emptyObject;
  foreach (from; domainEnumValues!EndpointStatus) {
    auto a = Json.emptyArray;
    foreach (to; domainEnumValues!EndpointStatus)
      if (canTransition(cast(EndpointStatus) from, cast(EndpointStatus) to))
        a ~= Json(to);
    j[from] = a;
  }
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", PrivateLinkPolicy.init);
  assert(j["values"]["endpointStatus"].length == 6 && j["scopes"].length == 4 && j["languages"].length == 2);
  assert(j["planQuotas"]["free"]["instances"].get!long == 3 && j["policy"]["bindingRetentionDays"].get!long == 30);
  assert(j["endpointTransitions"]["pendingAcceptance"].length == 3);
}
