/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.event_mesh.application.services.capabilities;

import std.meta : AliasSeq;
import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const EventMeshPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-event-mesh";
  j["enumerations"] = Json.emptyObject;
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  static foreach (E; AliasSeq!(BrokerServiceStatus, BrokerServiceType, BrokerServiceClass, CloudProvider, QueueType,
      QueueAccessType, QueueStatus, QueuePermission, TopicStatus, SubscriptionStatus, SubscriptionType, DeliveryMode,
      MessageStatus, MessagePriority, SchemaFormat, SchemaStatus, EventApplicationStatus, EventApplicationType, ProtocolType,
      BridgeStatus, BridgeType))
    j["enumerations"][E.stringof] = texts(domainEnumValues!E);
  j["maxPayloadBytes"] = maxPayloadBytes;
  j["maxSchemaBytes"] = maxSchemaBytes;
  j["selectorProperties"] = texts(selectorProperties);
  j["plans"] = texts(domainEnumValues!TenantPlan);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto quotas = Json.emptyObject;
  foreach (plan; domainEnumValues!TenantPlan) {
    auto q = planQuota(cast(TenantPlan) plan);
    quotas[plan] = Json(["brokers": Json(q.brokers), "queues": Json(q.queues),
        "messagesPerDay": Json(q.messagesPerDay), "users": Json(q.users)]);
  }
  j["planQuotas"] = quotas;
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["messageRetentionDays"] = policy.messageRetentionDays;
  p["ackTimeoutSeconds"] = policy.ackTimeoutSeconds;
  p["providerTenant"] = policy.providerTenant;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", EventMeshPolicy.init);
  assert(j["enumerations"]["MessageStatus"].length == 6 && j["scopes"].length == 4 && j["languages"].length == 2);
  assert(j["planQuotas"]["free"]["queues"].get!long == 10 && j["policy"]["messageRetentionDays"].get!long == 7);
}
