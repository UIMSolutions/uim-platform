/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.event_mesh.application.dtos.inputs;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

struct BrokerServiceInput {
  string name;
  string description;
  string status = "provisioning";
  string serviceType = "standard";
  string serviceClass = "standardKilo";
  string cloudProvider = "sap";
  string region;
  string datacenter;
  string version_;
  string msgVpnName;
  long maxConnections = 250;
  long maxQueueDepth;
  long maxMessageSize = 1_048_576;
  string smfUri;
  string mqttUri;
  string amqpUri;
  string restUri;
  string webSocketUri;
  string adminUrl;
}

struct QueueInput {
  string brokerServiceId;
  string name;
  string description;
  string queueType = "durable";
  string accessType = "exclusive";
  string status = "active";
  long maxMsgSpoolUsage = 100;
  long maxBindCount = 1000;
  long maxMsgSize = 1_048_576;
  long maxRedeliveryCount = 5;
  long maxTtl;
  string deadMessageQueue; /// id of a queue of the same broker
  string owner;
  string permission = "noAccess";
  bool ingressEnabled = true;
  bool egressEnabled = true;
}

struct TopicInput {
  string brokerServiceId;
  string schemaId;
  string name;
  string description;
  string status = "active";
  string topicString; /// default: the name
  long maxMessageSize = 1_048_576;
  bool publishEnabled = true;
  bool subscribeEnabled = true;
}

struct SubscriptionInput {
  string brokerServiceId;
  string topicId;
  string queueId;
  string applicationId;
  string name;
  string description;
  string status = "active";
  string subscriptionType; /// default: queueBased with a queue, else direct
  string deliveryMode = "persistent";
  string topicFilter; /// default: the topic string of the topic
  string selector;
  long maxRedeliveryCount = 5;
  long maxTtl;
}

struct SchemaInput {
  string name;
  string description;
  string format = "json";
  string status = "draft";
  string version_ = "1.0.0";
  string schemaContent;
  string applicationDomainId;
  bool shared_;
}

struct ApplicationInput {
  string brokerServiceId;
  string name;
  string description;
  string status = "registered";
  string applicationType = "both";
  string applicationDomainId;
  string clientUsername;
  string clientProfile;
  string aclProfile;
  string version_;
  string protocol = "smf";
  string[] publishTopics;
  string[] subscribeTopics;
  string webhookUrl;
  long maxConnections = 10;
}

struct BridgeInput {
  string sourceServiceId;
  string targetServiceId;
  string name;
  string description;
  string status = "provisioning";
  string bridgeType = "mesh";
  string remoteAddress;
  string remoteVpnName;
  string[] topicSubscriptions;
  string[] queueBindings;
  bool tlsEnabled = true;
  bool compressedDataEnabled;
  long maxTtl;
  long retryCount;
  long retryDelay = 3;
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
  long maxBrokers;
  long maxQueues;
  long maxMessagesPerDay;
  long maxUsers;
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
