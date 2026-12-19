/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.integration_suite.application.dtos.inputs;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct PackageInput {
  string name;
  string shortText;
  string description;
  string version_ = "1.0.0";
  string vendor;
  string category;
  string[] tags;
  string status = "draft";
}

struct FlowInput {
  string packageId;
  string name;
  string description;
  string version_ = "1.0.0";
  string direction = "outbound";
  string senderAdapter = "http";
  string senderEndpoint;
  string receiverAdapter = "http";
  string receiverEndpoint;
  string mappingId;
  string[] steps;
  long timeoutSeconds = 60;
}

struct MappingInput {
  string packageId;
  string name;
  string description;
  string version_ = "1.0.0";
  string status = "draft";
  string sourceStandard = "XML";
  string targetStandard = "JSON";
  string sourceSchema;
  string targetSchema;
  string mappingExpression;
}

struct ApiProxyInput {
  string name;
  string title;
  string description;
  string version_ = "1.0.0";
  string basePath;
  string targetEndpoint;
  string[] policies;
  string[] tags;
  string status = "draft";
}

struct ApiProductInput {
  string name;
  string title;
  string description;
  string[] apiProxyIds;
  string[] environments;
  string[] oauthScopes;
  long quotaPerMinute;
  bool isPublic;
  string status = "draft";
}

struct QueueInput {
  string name;
  string description;
  string status = "active";
  long maxMessages = 10_000;
  long maxMessageSizeKb = 1024;
  long retentionHours = 168;
  string deadMessageQueueId;
}

struct SubscriptionInput {
  string queueId;
  string name;
  string topicPattern;
  string status = "active";
}

struct PartnerInput {
  string name;
  string description;
  string partnerType = "customer";
  string standard = "EDIFACT";
  string identifier;
  string identifierScheme = "GLN";
  string country;
  string contactName;
  string contactEmail;
  string[] agreements;
  bool active = true;
}

struct WebhookInput {
  string name;
  string description;
  string url;
  string[] events;
  bool active = true;
}

/// expiresAt: ISO date or timestamp ("" = never).
struct AccountInput {
  string name;
  string description;
  string[] scopes;
  string status = "active";
  string expiresAt;
}

/// Onboarding: adminPassword is the initial password of the tenant's
/// administrator (write-only, only at creation).
struct TenantInput {
  string name;
  string description;
  string plan = "standard";
  string status = "active";
  string adminUser = "admin";
  string adminPassword;
  string contactEmail;
  long maxFlows;
  long maxMessagesPerDay;
  long maxApiProxies;
}

/// Process one message with a started flow; channel: ui, api, event, retry or demo.
struct SendMessageCommand {
  TenantId tenantId;
  Caller caller;
  string flowId;
  string payload;
  string sender;
  string correlationId;
  string channel = "api";
}

/// Publish an event to a topic of the event mesh.
struct PublishEventCommand {
  TenantId tenantId;
  Caller caller;
  string topic;
  string payload;
}

struct RoleInput {
  string name;
  string description;
  string[] scopes;
}

/// Create a resource: an optional id ("" = generated) and the input.
struct CreateCommand(TInput) {
  TenantId tenantId;
  Caller caller;
  string id;
  Changes!TInput input;
}

/// Change a resource (PATCH semantics).
struct UpdateCommand(TInput) {
  TenantId tenantId;
  Caller caller;
  string id;
  Changes!TInput changes;
}

/// A create command with every member of the input set (tests, demo data).
CreateCommand!TInput createCommand(TInput)(TenantId t, Caller caller, string id, TInput input) {
  import std.traits : FieldNameTuple;

  CreateCommand!TInput c;
  c.tenantId = t;
  c.caller = caller;
  c.id = id;
  c.input.values = input;
  static foreach (name; FieldNameTuple!TInput)
    c.input.set(name);
  return c;
}

/// An update command changing the given members only.
UpdateCommand!TInput updateCommand(TInput)(TenantId t, Caller caller, string id, TInput values, string[] fields...) {
  UpdateCommand!TInput c;
  c.tenantId = t;
  c.caller = caller;
  c.id = id;
  c.changes.values = values;
  foreach (f; fields)
    c.changes.set(f);
  return c;
}
