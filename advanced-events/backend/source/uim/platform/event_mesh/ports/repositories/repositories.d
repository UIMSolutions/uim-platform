/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.event_mesh.ports.repositories.repositories;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

interface IBrokerServiceRepository : IEventMeshRepository!(BrokerService, BrokerServiceId) {
}

interface IEventQueueRepository : IEventMeshRepository!(EventQueue, EventQueueId) {
}

interface ITopicRepository : IEventMeshRepository!(Topic, TopicId) {
}

interface IEventSubscriptionRepository : IEventMeshRepository!(EventSubscription, EventSubscriptionId) {
}

interface IEventSchemaRepository : IEventMeshRepository!(EventSchema, EventSchemaId) {
}

interface IEventApplicationRepository : IEventMeshRepository!(EventApplication, EventApplicationId) {
}

interface IMeshBridgeRepository : IEventMeshRepository!(MeshBridge, MeshBridgeId) {
}

/// Messages reference their queue ("queueId") and broker ("brokerServiceId").
interface IEventMessageRepository : IEventMeshRepository!(EventMessage, EventMessageId) {
  /// Publications (not copies) at or after since (std time).
  size_t publicationsSince(TenantId t, long since);
  /// The highest sequence number of a broker.
  long lastSequence(TenantId t, BrokerServiceId broker);
  /// Open messages and their bytes by queue id.
  QueueLoad[string] loads(TenantId t);
  /// Messages that are not open and were last touched before the cut-off
  /// are removed; returns the count.
  size_t removeFinishedBefore(TenantId t, long cutoff);
}

/// What waits in a queue.
struct QueueLoad {
  long depth; /// open messages
  long bytes; /// their payloads
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : IEventMeshRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : IEventMeshRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IEventMeshRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IEventMeshRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// All repositories (passed to the interactors as one bundle).
struct EventMeshRepositories {
  IBrokerServiceRepository brokers;
  IEventQueueRepository queues;
  ITopicRepository topics;
  IEventSubscriptionRepository subscriptions;
  IEventSchemaRepository schemas;
  IEventApplicationRepository applications;
  IMeshBridgeRepository bridges;
  IEventMessageRepository messages;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
