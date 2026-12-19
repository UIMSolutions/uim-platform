/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (names of referenced resources, counts, totals) are passed in by the
/// engine, which computes them once per request. Password hashes are never
/// part of a row.
module uim.platform.integration_suite.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

/// ISO 8601 date-time (seconds, UTC) or null for 0.
Json isoTime(long stdTime) {
  auto text = isoTimeText(stdTime);
  return text.length > 0 ? Json(text) : Json(null);
}

Json texts(const string[] values) {
  auto a = Json.emptyArray;
  foreach (v; values)
    a ~= Json(v);
  return a;
}

/// Empty text → null (optional values and references).
Json textOrNull(string value) {
  return value.length > 0 ? Json(value) : Json(null);
}

private Json auditRow(E)(const E e) {
  auto j = Json.emptyObject;
  j["id"] = e.id.value;
  j["tenantId"] = e.tenantId.value;
  j["createdAt"] = isoTime(e.createdAt.toStdTime);
  j["createdBy"] = e.createdBy.value;
  j["updatedAt"] = isoTime(e.updatedAt.toStdTime);
  j["updatedBy"] = e.updatedBy.value;
  return j;
}

private void list(ref Json j, string name, const string[] values, string separator = ", ") {
  j[name] = texts(values);
  j[name ~ "Text"] = values.join(separator);
}

// ── integration content ───────────────────────────────────────────────────

Json packageRow(const IntegrationPackage p, long flows, long deployedFlows, long mappings) {
  auto j = auditRow(p);
  j["name"] = p.name;
  j["shortText"] = p.shortText;
  j["description"] = p.description;
  j["version"] = p.version_;
  j["vendor"] = p.vendor;
  j["category"] = p.category;
  list(j, "tags", p.tags);
  j["status"] = cast(string) p.status;
  j["flowCount"] = flows;
  j["deployedFlowCount"] = deployedFlows;
  j["mappingCount"] = mappings;
  return j;
}

/// Message counts of a flow (rows of the flows).
struct FlowUsage {
  string packageName;
  string mappingName;
  long messages;
  long failedMessages; /// failed, neither retried nor cancelled
  long lastMessageAt;
}

Json flowRow(const IntegrationFlow f, const FlowUsage usage) {
  auto j = auditRow(f);
  j["packageId"] = f.packageId;
  j["packageName"] = textOrNull(usage.packageName);
  j["name"] = f.name;
  j["description"] = f.description;
  j["version"] = f.version_;
  j["direction"] = cast(string) f.direction;
  j["senderAdapter"] = cast(string) f.senderAdapter;
  j["senderEndpoint"] = f.senderEndpoint;
  j["receiverAdapter"] = cast(string) f.receiverAdapter;
  j["receiverEndpoint"] = f.receiverEndpoint;
  j["mappingId"] = textOrNull(f.mappingId);
  j["mappingName"] = textOrNull(usage.mappingName);
  list(j, "steps", f.steps, " → ");
  j["timeoutSeconds"] = f.timeoutSeconds;
  j["runtimeStatus"] = cast(string) f.runtimeStatus;
  j["deployedVersion"] = textOrNull(f.deployedVersion);
  j["deployedAt"] = isoTime(f.deployedAt);
  j["deployedBy"] = textOrNull(f.deployedBy);
  j["deploymentError"] = textOrNull(f.deploymentError);
  j["undeployedChanges"] = f.hasUndeployedChanges;
  j["messageCount"] = usage.messages;
  j["failedMessageCount"] = usage.failedMessages;
  j["lastMessageAt"] = isoTime(usage.lastMessageAt);
  return j;
}

Json mappingRow(const MessageMapping m, string packageName, long flows) {
  auto j = auditRow(m);
  j["packageId"] = m.packageId;
  j["packageName"] = textOrNull(packageName);
  j["name"] = m.name;
  j["description"] = m.description;
  j["version"] = m.version_;
  j["status"] = cast(string) m.status;
  j["sourceStandard"] = cast(string) m.sourceStandard;
  j["targetStandard"] = cast(string) m.targetStandard;
  j["sourceSchema"] = m.sourceSchema;
  j["targetSchema"] = m.targetSchema;
  j["mappingExpression"] = m.mappingExpression;
  j["ruleCount"] = cast(long) m.rules.length;
  j["flowCount"] = flows;
  return j;
}

Json messageRow(const MessageLog m, string flowName, string packageId) {
  auto j = auditRow(m);
  j["flowId"] = m.flowId;
  j["flowName"] = textOrNull(flowName);
  j["packageId"] = textOrNull(packageId);
  j["flowVersion"] = textOrNull(m.flowVersion);
  j["status"] = cast(string) m.status;
  j["sender"] = m.sender;
  j["receiver"] = m.receiver;
  j["correlationId"] = textOrNull(m.correlationId);
  j["sizeBytes"] = m.sizeBytes;
  j["durationMs"] = m.durationMs;
  j["error"] = textOrNull(m.error);
  j["payload"] = textOrNull(m.payload);
  j["retryOf"] = textOrNull(m.retryOf);
  j["retriedBy"] = textOrNull(m.retriedBy);
  j["attempt"] = m.attempt;
  j["channel"] = m.channel;
  j["processedAt"] = isoTime(m.processedAt);
  j["canRetry"] = needsAttention(m.status);
  return j;
}

// ── API management ────────────────────────────────────────────────────────

Json apiProxyRow(const ApiProxy a, long products) {
  auto j = auditRow(a);
  j["name"] = a.name;
  j["title"] = a.title;
  j["description"] = a.description;
  j["version"] = a.version_;
  j["basePath"] = a.basePath;
  j["targetEndpoint"] = a.targetEndpoint;
  list(j, "policies", a.policies);
  list(j, "tags", a.tags);
  j["status"] = cast(string) a.status;
  j["publishedAt"] = isoTime(a.publishedAt);
  j["live"] = a.isLive;
  j["productCount"] = products;
  return j;
}

Json apiProductRow(const ApiProduct p) {
  auto j = auditRow(p);
  j["name"] = p.name;
  j["title"] = p.title;
  j["description"] = p.description;
  list(j, "apiProxyIds", p.apiProxyIds);
  list(j, "environments", p.environments);
  list(j, "oauthScopes", p.oauthScopes);
  j["quotaPerMinute"] = p.quotaPerMinute;
  j["isPublic"] = p.isPublic;
  j["status"] = cast(string) p.status;
  j["apiCount"] = cast(long) p.apiProxyIds.length;
  return j;
}

// ── event mesh and B2B ────────────────────────────────────────────────────

Json queueRow(const MessageQueue q, long subscriptions) {
  auto j = auditRow(q);
  j["name"] = q.name;
  j["description"] = q.description;
  j["status"] = cast(string) q.status;
  j["maxMessages"] = q.maxMessages;
  j["maxMessageSizeKb"] = q.maxMessageSizeKb;
  j["retentionHours"] = q.retentionHours;
  j["deadMessageQueueId"] = textOrNull(q.deadMessageQueueId);
  j["messageCount"] = q.messageCount;
  j["enqueuedTotal"] = q.enqueuedTotal;
  j["discardedTotal"] = q.discardedTotal;
  j["lastEnqueuedAt"] = isoTime(q.lastEnqueuedAt);
  j["fillPercent"] = q.fillPercent;
  j["full"] = q.isFull;
  j["subscriptionCount"] = subscriptions;
  return j;
}

Json subscriptionRow(const TopicSubscription s, string queueName) {
  auto j = auditRow(s);
  j["queueId"] = s.queueId;
  j["queueName"] = textOrNull(queueName);
  j["name"] = s.name;
  j["topicPattern"] = s.topicPattern;
  j["status"] = cast(string) s.status;
  j["matchedTotal"] = s.matchedTotal;
  j["lastMatchedAt"] = isoTime(s.lastMatchedAt);
  return j;
}

Json partnerRow(const TradingPartner p) {
  auto j = auditRow(p);
  j["name"] = p.name;
  j["description"] = p.description;
  j["partnerType"] = cast(string) p.partnerType;
  j["standard"] = cast(string) p.standard;
  j["identifier"] = p.identifier;
  j["identifierScheme"] = p.identifierScheme;
  j["country"] = p.country;
  j["contactName"] = p.contactName;
  j["contactEmail"] = textOrNull(p.contactEmail);
  list(j, "agreements", p.agreements);
  j["active"] = p.active;
  return j;
}

// ── integration of other systems ──────────────────────────────────────────

Json webhookRow(const Webhook w) {
  auto j = auditRow(w);
  j["name"] = w.name;
  j["description"] = w.description;
  j["url"] = w.url;
  list(j, "events", w.events);
  j["active"] = w.active;
  j["deliveries"] = w.deliveries;
  j["failures"] = w.failures;
  j["consecutiveFailures"] = w.consecutiveFailures;
  j["failing"] = w.isFailing;
  j["lastDeliveryAt"] = isoTime(w.lastDeliveryAt);
  j["lastStatus"] = w.lastStatus;
  j["lastError"] = textOrNull(w.lastError);
  return j;
}

/// secret: the plain secret right after its creation ("" otherwise).
Json accountRow(const ServiceAccount a, long now, string secret = "") {
  auto j = auditRow(a);
  j["name"] = a.name;
  j["description"] = a.description;
  list(j, "scopes", a.scopes);
  j["status"] = cast(string) a.status;
  j["expiresAt"] = a.expiresAt > 0 ? Json(validityText(a.expiresAt, true)) : Json(null);
  j["secretHint"] = a.secretHint.length ? Json("…" ~ a.secretHint) : Json(null);
  j["secretCreatedAt"] = isoTime(a.secretCreatedAt);
  j["lastUsedAt"] = isoTime(a.lastUsedAt);
  j["usable"] = a.isUsableAt(now);
  j["secret"] = textOrNull(secret);
  return j;
}

// ── multi tenancy ─────────────────────────────────────────────────────────

/// Usage of a tenant (rows of the registry).
struct TenantUsage {
  long flows;
  long messages; /// in the last 24 hours (the quota is per day)
  long apiProxies;
  long users;
}

Json tenantRow(const TenantEntry e, const TenantUsage usage) {
  auto j = auditRow(e);
  auto q = e.quota;
  j["name"] = e.name;
  j["description"] = e.description;
  j["plan"] = cast(string) e.plan;
  j["status"] = cast(string) e.status;
  j["adminUser"] = e.adminUser;
  j["adminPassword"] = Json(null); // write-only
  j["contactEmail"] = textOrNull(e.contactEmail);
  j["maxFlows"] = e.maxFlows;
  j["maxMessagesPerDay"] = e.maxMessagesPerDay;
  j["maxApiProxies"] = e.maxApiProxies;
  j["flowQuota"] = q.flows;
  j["messageQuota"] = q.messagesPerDay;
  j["apiProxyQuota"] = q.apiProxies;
  j["flows"] = usage.flows;
  j["messages"] = usage.messages;
  j["apiProxies"] = usage.apiProxies;
  j["users"] = usage.users;
  return j;
}

Json notificationRow(const Notification n) {
  auto j = Json.emptyObject;
  j["id"] = n.id;
  j["kind"] = n.kind;
  j["priority"] = cast(string) n.priority;
  j["title"] = n.title;
  j["description"] = n.description;
  j["createdAt"] = isoTime(n.createdAt);
  j["targetType"] = textOrNull(n.targetType);
  j["targetId"] = textOrNull(n.targetId);
  j["parentId"] = textOrNull(n.parentId);
  return j;
}

Json searchHitRow(const SearchHit h) {
  auto j = Json.emptyObject;
  j["type"] = h.type;
  j["id"] = h.id;
  j["title"] = h.title;
  j["description"] = h.description;
  j["parentId"] = textOrNull(h.parentId);
  j["score"] = h.score;
  return j;
}

// ── identity and access management ────────────────────────────────────────

Json userRow(const UserAccount u, const string[] scopes, long now) {
  auto j = auditRow(u);
  j["displayName"] = u.displayName;
  j["email"] = u.email;
  j["language"] = u.language;
  j["password"] = Json(null); // write-only
  list(j, "roles", u.roles);
  list(j, "scopes", scopes);
  j["locked"] = u.locked;
  j["temporarilyLocked"] = !u.locked && u.isLockedAt(now);
  j["failedLogins"] = u.failedLogins;
  j["lastLoginAt"] = isoTime(u.lastLoginAt);
  return j;
}

Json roleRow(const Role r, long users) {
  auto j = auditRow(r);
  j["name"] = r.name;
  j["description"] = r.description;
  list(j, "scopes", r.scopes);
  j["builtIn"] = r.builtIn;
  j["userCount"] = users;
  return j;
}

Json logEntryRow(const LogEntry e) {
  auto j = auditRow(e);
  j["category"] = cast(string) e.category;
  j["severity"] = cast(string) e.severity;
  j["eventType"] = e.eventType;
  j["subject"] = e.subject;
  j["actor"] = e.createdBy.value;
  j["message"] = e.message;
  j["details"] = e.details;
  return j;
}

Json statisticsRow(const IsuStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!IsuStatistics) {
    static if (name == "tenantId")
      j[name] = s.tenantId.value;
    else
      j[name] = __traits(getMember, s, name);
  }
  return j;
}

///
unittest {
  UserAccount u;
  u.passwordHash = "pbkdf2-sha256$1$x$y";
  u.roles = ["Viewer"];
  auto ur = userRow(u, ["Read"], 0);
  assert(!ur.toString.canFind("pbkdf2") && ur["rolesText"].get!string == "Viewer" && ur["scopes"].length == 1);
  IntegrationFlow f;
  f.runtimeStatus = RuntimeStatus.started;
  f.deployedVersion = "1.0.0";
  f.version_ = "1.0.1";
  f.steps = ["Content Modifier", "Request Reply"];
  auto fr = flowRow(f, FlowUsage("Order to Cash", "", 3, 1, 0));
  assert(fr["undeployedChanges"].get!bool && fr["stepsText"].get!string == "Content Modifier → Request Reply");
  assert(fr["mappingName"].type == Json.Type.null_ && fr["failedMessageCount"].get!long == 1);
  MessageLog m;
  m.status = MessageStatus.failed;
  assert(messageRow(m, "Flow", "pkg")["canRetry"].get!bool);
  MessageQueue q;
  q.maxMessages = 4;
  q.messageCount = 4;
  assert(queueRow(q, 1)["full"].get!bool && queueRow(q, 1)["fillPercent"].get!long == 100);
  Webhook w;
  w.consecutiveFailures = 3;
  assert(webhookRow(w)["failing"].get!bool);
  ServiceAccount a;
  a.secretHash = "pbkdf2$secret";
  a.secretHint = "abcd";
  auto ar = accountRow(a, 0, "the-secret");
  assert(!ar.toString.canFind("pbkdf2") && ar["secretHint"].get!string == "…abcd" && ar["secret"].get!string == "the-secret");
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(2, 1, 0, 3));
  assert(tr["flowQuota"].get!long == 10 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
  assert(resultJson(SeedResult(1, 2, 3, 4))["apiProxies"].get!long == 4);
}
