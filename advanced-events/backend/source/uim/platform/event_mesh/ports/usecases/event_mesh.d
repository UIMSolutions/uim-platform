/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the event mesh: its resources, messaging, the tenant
/// registry and the housekeeping.
module uim.platform.event_mesh.ports.usecases.event_mesh;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

// Resources (read: Read; write: Manage). Names are unique per broker (brokers,
// schemas with their version: per tenant). What is still in use cannot be
// deleted.
interface IManageBrokers : IManageResource!(BrokerService, BrokerServiceId, BrokerServiceInput) {
}

/// Deleting a queue deletes its messages.
interface IManageQueues : IManageResource!(EventQueue, EventQueueId, QueueInput) {
  /// Depth and spool of all queues of the tenant, by queue id.
  QueueLoad[string] loads(TenantId t);
  /// Remove the open messages of a queue (Manage).
  PurgeQueueResult purge(TenantId t, EventQueueId id, const Caller caller);
}

interface IManageTopics : IManageResource!(Topic, TopicId, TopicInput) {
}

interface IManageSubscriptions : IManageResource!(EventSubscription, EventSubscriptionId, SubscriptionInput) {
}

interface IManageSchemas : IManageResource!(EventSchema, EventSchemaId, SchemaInput) {
}

interface IManageApplications : IManageResource!(EventApplication, EventApplicationId, ApplicationInput) {
}

interface IManageBridges : IManageResource!(MeshBridge, MeshBridgeId, BridgeInput) {
}

/// Messages: publish, receive, acknowledge and reject (Publish); read and
/// browse (Read); delete (Manage).
interface IMessaging {
  /// Publish to a topic (one copy per interested queue or queueless
  /// subscription, also on brokers reached by active bridges) or to a queue.
  /// The daily quota counts publications.
  PublishResult publish(PublishRequest r);
  /// The next pending message of a queue or queueless subscription (urgent
  /// first, then the oldest); it is with the consumer afterwards.
  /// EventMessage.init if there is none.
  EventMessage receive(ReceiveRequest r);
  /// Processed: delivered → acknowledged.
  EventMessage acknowledge(TenantId t, EventMessageId id, const Caller caller);
  /// Not processed: back to its queue, or dead-lettered.
  EventMessage reject(TenantId t, EventMessageId id, const Caller caller);
  EventMessage get(TenantId t, EventMessageId id, const Caller caller);
  /// Newest first.
  EventMessage[] list(TenantId t, const Caller caller);
  void remove(TenantId t, EventMessageId id, const Caller caller);
  /// Expire messages and take back the ones not acknowledged in time (housekeeping).
  MessageUpkeep upkeep(TenantId t);
}

/// The tenant registry (Admin of the provider tenant). Creating an entry
/// onboards the tenant (built-in roles, its administrator); deleting one
/// offboards it (all its data is removed).
interface IManageTenants : IManageResource!(TenantEntry, TenantEntryId, TenantInput) {
  /// The entry of a tenant (TenantEntry.init if it is not registered).
  TenantEntry entryOf(TenantId t);
  /// Is the tenant usable (not suspended)?
  bool isActive(TenantId t);
  /// The quotas of a tenant (unregistered: unlimited).
  TenantQuota quotaOf(TenantId t);
  /// Active registered tenants (worker).
  string[] activeTenants();
  /// The provider tenant.
  TenantId provider();
}

/// Periodic work of a tenant.
interface IHousekeeping {
  /// Expire messages, take back unacknowledged ones, purge finished
  /// messages and the audit log beyond their retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
