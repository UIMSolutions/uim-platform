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
  j["eventCategories"] = texts(domainEnumValues!EventCategory);
  j["eventSeverities"] = texts(domainEnumValues!EventSeverity);
  j["eventStatuses"] = texts(domainEnumValues!EventStatus);
  j["propertyKeys"] = texts(domainEnumValues!PropertyKey);
  j["predicates"] = texts(domainEnumValues!Predicate);
  j["actionTypes"] = texts(domainEnumValues!ActionType);
  j["resourceStates"] = texts(domainEnumValues!ResourceState);
  j["deliveryStatuses"] = texts(domainEnumValues!DeliveryStatus);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["eventRetentionDays"] = policy.eventRetentionDays;
  p["maxDeliveryAttempts"] = policy.maxDeliveryAttempts;
  p["retryDelaySeconds"] = policy.retryDelaySeconds;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", AnsPolicy.init);
  assert(j["actionTypes"].length == 8 && j["scopes"].length == 5 && j["languages"].length == 2);
  assert(j["predicates"][1].get!string == "notEquals" && j["eventSeverities"].length == 5);
  assert(j["policy"]["maxDeliveryAttempts"].get!long == 3);
}
