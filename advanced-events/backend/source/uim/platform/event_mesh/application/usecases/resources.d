/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The resources of the mesh: broker services, queues, topics,
/// subscriptions, event schemas, applications and bridges (write: Manage).
///
/// References are checked (they exist and belong to the same broker), names
/// are unique per broker, plan quotas limit brokers and queues, and what is
/// still in use cannot be deleted. A resource stays with its broker.
module uim.platform.event_mesh.application.usecases.resources;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

/// What the interactors of the mesh share: input mapping, scope, references.
abstract class MeshInteractor(TEntity, TId, TInput) : ResourceInteractor!(TEntity, TId, TInput) {
  this(EventMeshRepositories repos, IClock clock, IAuditTrail audit, IEventMeshUnitOfWork unitOfWork, EventMeshPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override string eventPrefix() {
    return term;
  }

  protected override string writeScope() {
    return manageScope;
  }

  protected override TInput toInput(const TEntity e) {
    return inputOf!TInput(e);
  }

  protected override void fromInput(TenantId t, ref TEntity e, TInput i, bool creating, const Caller caller) {
    caller.require(writeScope);
    copyInput(i, e);
  }

  /// The broker of a resource (required).
  protected BrokerService brokerOf(TenantId t, BrokerServiceId id, string field = "brokerServiceId") {
    requireText(id.value, field);
    return required(repos.brokers.findById(t, id), "broker", id.value);
  }

  /// An optional reference within the broker ("" → init).
  protected E sameBroker(E, I)(IEventMeshRepository!(E, I) others, TenantId t, I id, BrokerServiceId broker, string term) {
    if (id.isNull)
      return E.init;
    auto e = required(others.findById(t, id), term, id.value);
    if (e.brokerServiceId != broker)
      throw EventMeshException.ruleViolation("rule.otherBroker", "@term." ~ term, e.name);
    return e;
  }

  protected void refuseIfUsed(size_t uses, string name) {
    if (uses > 0)
      throw EventMeshException.ruleViolation("rule.inUse", "@term." ~ term, name, uses.to!string);
  }

  /// The name of a deleted resource, for the audit log and the notifications.
  protected static Json nameData(const TEntity e) {
    return Json(["name": Json(e.name)]);
  }
}

class ManageBrokersUseCase : MeshInteractor!(BrokerService, BrokerServiceId, BrokerServiceInput), IManageBrokers {
  this(EventMeshRepositories repos, IClock clock, IAuditTrail audit, IEventMeshUnitOfWork unitOfWork, EventMeshPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IEventMeshRepository!(BrokerService, BrokerServiceId) store() {
    return repos.brokers;
  }

  protected override string term() {
    return "broker";
  }

  protected override void beforeSave(TenantId t, ref BrokerService e, bool creating, const string[] changed, const Caller caller) {
    auto others = repos.brokers.findAll(t);
    requireUniqueName(others, e, term);
    auto quota = tenantQuotaOf(t);
    if (creating && TenantQuota.exceeded(quota.brokers, others.length))
      throw EventMeshException.ruleViolation("rule.quotaBrokers", t.value, quota.brokers.to!string);
  }

  /// Only empty brokers can be deleted; their remaining messages go too.
  protected override Json beforeRemove(TenantId t, const BrokerService e, const Caller caller) {
    auto id = e.id.value;
    enum reference = "brokerServiceId";
    auto parts = repos.queues.countByReference(t, reference, id) + repos.topics.countByReference(t, reference, id)
      + repos.subscriptions.countByReference(t, reference, id) + repos.applications.countByReference(t, reference, id)
      + repos.bridges.countByReference(t, "sourceServiceId", id) + repos.bridges.countByReference(t, "targetServiceId", id);
    if (parts > 0)
      throw EventMeshException.ruleViolation("rule.brokerNotEmpty", e.name, parts.to!string);
    repos.messages.removeByReference(t, reference, id);
    return nameData(e);
  }
}

class ManageQueuesUseCase : MeshInteractor!(EventQueue, EventQueueId, QueueInput), IManageQueues {
  this(EventMeshRepositories repos, IClock clock, IAuditTrail audit, IEventMeshUnitOfWork unitOfWork, EventMeshPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IEventMeshRepository!(EventQueue, EventQueueId) store() {
    return repos.queues;
  }

  protected override string term() {
    return "queue";
  }

  protected override string[] immutableAttributes() {
    return ["brokerServiceId"];
  }

  protected override void beforeSave(TenantId t, ref EventQueue e, bool creating, const string[] changed, const Caller caller) {
    brokerOf(t, e.brokerServiceId);
    requireUniqueName(repos.queues.findByReference(t, "brokerServiceId", e.brokerServiceId.value), e, term);
    // dead message queues must not lead back to the queue
    auto next = sameBroker!(EventQueue, EventQueueId)(repos.queues, t, e.deadMessageQueue, e.brokerServiceId, "queue");
    foreach (_; 0 .. 100) {
      if (next.isNull || next.deadMessageQueue.isNull)
        break;
      if (next.deadMessageQueue == e.id)
        throw EventMeshException.ruleViolation("rule.ownDeadMessageQueue", e.name);
      next = repos.queues.findById(t, next.deadMessageQueue);
    }
    auto quota = tenantQuotaOf(t);
    if (creating && TenantQuota.exceeded(quota.queues, repos.queues.countAll(t)))
      throw EventMeshException.ruleViolation("rule.quotaQueues", t.value, quota.queues.to!string);
  }

  protected override Json beforeRemove(TenantId t, const EventQueue e, const Caller caller) {
    refuseIfUsed(repos.subscriptions.countByReference(t, "queueId", e.id.value)
        + repos.queues.countByReference(t, "deadMessageQueue", e.id.value), e.name);
    auto messages = repos.messages.removeByReference(t, "queueId", e.id.value);
    auto data = nameData(e);
    data["messages"] = messages;
    return data;
  }

  QueueLoad[string] loads(TenantId t) {
    return repos.messages.loads(t);
  }

  PurgeQueueResult purge(TenantId t, EventQueueId id, const Caller caller) {
    caller.require(manageScope);
    auto queue = get(t, id, caller);
    auto r = PurgeQueueResult(id.value);
    batch(() {
      foreach (m; repos.messages.findByReference(t, "queueId", id.value))
        if (m.isOpen && repos.messages.removeById(t, m.id))
          r.messages++;
    });
    emit("queue.purged", t, caller.user, id.value, Json(["name": Json(queue.name), "messages": Json(r.messages)]));
    return r;
  }
}

class ManageTopicsUseCase : MeshInteractor!(Topic, TopicId, TopicInput), IManageTopics {
  this(EventMeshRepositories repos, IClock clock, IAuditTrail audit, IEventMeshUnitOfWork unitOfWork, EventMeshPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IEventMeshRepository!(Topic, TopicId) store() {
    return repos.topics;
  }

  protected override string term() {
    return "topic";
  }

  /// Subscriptions and applications refer to the topic string.
  protected override string[] immutableAttributes() {
    return ["brokerServiceId", "topicString"];
  }

  protected override void fromInput(TenantId t, ref Topic e, TopicInput i, bool creating, const Caller caller) {
    super.fromInput(t, e, i, creating, caller);
    if (e.topicString.length == 0)
      e.topicString = e.name;
  }

  protected override void beforeSave(TenantId t, ref Topic e, bool creating, const string[] changed, const Caller caller) {
    brokerOf(t, e.brokerServiceId);
    auto others = repos.topics.findByReference(t, "brokerServiceId", e.brokerServiceId.value);
    requireUniqueName(others, e, term);
    if (others.any!(o => o.id != e.id && o.topicString == e.topicString))
      throw EventMeshException.conflict("rule.topicStringExists", e.topicString);
    if (!e.schemaId.isNull && (creating || changed.canFind("schemaId"))) {
      auto schema = required(repos.schemas.findById(t, e.schemaId), "schema", e.schemaId.value);
      if (!schema.isUsable)
        throw EventMeshException.ruleViolation("rule.schemaNotUsable", schema.name);
    }
  }

  protected override Json beforeRemove(TenantId t, const Topic e, const Caller caller) {
    refuseIfUsed(repos.subscriptions.countByReference(t, "topicId", e.id.value), e.name);
    return nameData(e);
  }
}

class ManageSubscriptionsUseCase : MeshInteractor!(EventSubscription, EventSubscriptionId, SubscriptionInput),
  IManageSubscriptions {
  this(EventMeshRepositories repos, IClock clock, IAuditTrail audit, IEventMeshUnitOfWork unitOfWork, EventMeshPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IEventMeshRepository!(EventSubscription, EventSubscriptionId) store() {
    return repos.subscriptions;
  }

  protected override string term() {
    return "subscription";
  }

  protected override string[] immutableAttributes() {
    return ["brokerServiceId"];
  }

  protected override void fromInput(TenantId t, ref EventSubscription e, SubscriptionInput i, bool creating,
    const Caller caller) {
    if (i.subscriptionType.strip.length == 0)
      i.subscriptionType = i.queueId.strip.length ? "queueBased" : "direct";
    super.fromInput(t, e, i, creating, caller);
    if (e.topicFilter.length == 0 && !e.topicId.isNull)
      e.topicFilter = required(repos.topics.findById(t, e.topicId), "topic", e.topicId.value).topicString;
  }

  protected override void beforeSave(TenantId t, ref EventSubscription e, bool creating, const string[] changed,
    const Caller caller) {
    auto broker = brokerOf(t, e.brokerServiceId).id;
    requireUniqueName(repos.subscriptions.findByReference(t, "brokerServiceId", broker.value), e, term);
    auto topic = sameBroker!(Topic, TopicId)(repos.topics, t, e.topicId, broker, "topic");
    if (!topic.isNull && !topic.subscribeEnabled && (creating || changed.canFind("topicId")))
      throw EventMeshException.ruleViolation("rule.topicNotSubscribable", topic.name);
    sameBroker!(EventQueue, EventQueueId)(repos.queues, t, e.queueId, broker, "queue");
    auto app = sameBroker!(EventApplication, EventApplicationId)(repos.applications, t, e.applicationId, broker, "application");
    if (!app.isNull && (creating || changed.canFind("applicationId") || changed.canFind("topicFilter"))
      && !app.maySubscribeTo(e.topicFilter))
      throw EventMeshException.ruleViolation("rule.mayNotSubscribe", app.name, e.topicFilter);
  }

  /// The messages kept for a queueless subscription go with it.
  protected override Json beforeRemove(TenantId t, const EventSubscription e, const Caller caller) {
    foreach (m; repos.messages.findByReference(t, "subscriptionId", e.id.value))
      if (m.queueId.isNull)
        repos.messages.removeById(t, m.id);
    return nameData(e);
  }
}

class ManageSchemasUseCase : MeshInteractor!(EventSchema, EventSchemaId, SchemaInput), IManageSchemas {
  this(EventMeshRepositories repos, IClock clock, IAuditTrail audit, IEventMeshUnitOfWork unitOfWork, EventMeshPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IEventMeshRepository!(EventSchema, EventSchemaId) store() {
    return repos.schemas;
  }

  protected override string term() {
    return "schema";
  }

  /// Contents are fixed once the draft is over; the lifecycle runs forward.
  protected override void beforeSave(TenantId t, ref EventSchema e, bool creating, const string[] changed, const Caller caller) {
    if (repos.schemas.findAll(t).any!(o => o.id != e.id && sameName(o.name, e.name) && o.version_ == e.version_))
      throw EventMeshException.conflict("rule.schemaVersionExists", e.name, e.version_);
    if (creating)
      return;
    auto stored = repos.schemas.findById(t, e.id);
    if (stored.status != SchemaStatus.draft && ["schemaContent", "format", "version_", "name"].any!(f => changed.canFind(f)))
      throw EventMeshException.ruleViolation("rule.schemaFixed", stored.name);
    if (!canBecome(stored.status, e.status))
      throw EventMeshException.ruleViolation("rule.schemaBackwards", stored.name, "@enum." ~ cast(string) stored.status,
        "@enum." ~ cast(string) e.status);
  }

  protected override Json beforeRemove(TenantId t, const EventSchema e, const Caller caller) {
    refuseIfUsed(repos.topics.countByReference(t, "schemaId", e.id.value), e.name);
    return nameData(e);
  }
}

class ManageApplicationsUseCase : MeshInteractor!(EventApplication, EventApplicationId, ApplicationInput),
  IManageApplications {
  this(EventMeshRepositories repos, IClock clock, IAuditTrail audit, IEventMeshUnitOfWork unitOfWork, EventMeshPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IEventMeshRepository!(EventApplication, EventApplicationId) store() {
    return repos.applications;
  }

  protected override string term() {
    return "application";
  }

  protected override string[] immutableAttributes() {
    return ["brokerServiceId"];
  }

  protected override void beforeSave(TenantId t, ref EventApplication e, bool creating, const string[] changed,
    const Caller caller) {
    brokerOf(t, e.brokerServiceId);
    requireUniqueName(repos.applications.findByReference(t, "brokerServiceId", e.brokerServiceId.value), e, term);
  }

  protected override Json beforeRemove(TenantId t, const EventApplication e, const Caller caller) {
    refuseIfUsed(repos.subscriptions.countByReference(t, "applicationId", e.id.value), e.name);
    return nameData(e);
  }
}

class ManageBridgesUseCase : MeshInteractor!(MeshBridge, MeshBridgeId, BridgeInput), IManageBridges {
  this(EventMeshRepositories repos, IClock clock, IAuditTrail audit, IEventMeshUnitOfWork unitOfWork, EventMeshPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IEventMeshRepository!(MeshBridge, MeshBridgeId) store() {
    return repos.bridges;
  }

  protected override string term() {
    return "bridge";
  }

  protected override string[] immutableAttributes() {
    return ["sourceServiceId", "targetServiceId"];
  }

  protected override void beforeSave(TenantId t, ref MeshBridge e, bool creating, const string[] changed, const Caller caller) {
    brokerOf(t, e.sourceServiceId, "sourceServiceId");
    brokerOf(t, e.targetServiceId, "targetServiceId");
    auto others = repos.bridges.findAll(t);
    requireUniqueName(others, e, term);
    foreach (o; others)
      if (o.id != e.id && o.sourceServiceId == e.sourceServiceId && o.targetServiceId == e.targetServiceId)
        throw EventMeshException.conflict("rule.bridgeExists", o.name);
  }

  protected override Json beforeRemove(TenantId t, const MeshBridge e, const Caller caller) {
    return nameData(e);
  }
}
