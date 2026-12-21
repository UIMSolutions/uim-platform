/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Messaging: publish, receive, acknowledge and reject.
///
/// Publishing checks the broker, the topic, its schema, the size, the
/// permission of the publishing application and the daily quota. Then every
/// active subscription whose filter and selector match gets a copy: in its
/// queue (once per queue, however many subscriptions lead there) or, without
/// a queue, kept for the subscription. Active bridges carry the message to
/// their target broker, where the same happens; every broker is visited once,
/// so rings of bridges are safe. A message nobody wants, and a copy a queue
/// refuses, is kept as "rejected" with its reason.
///
/// Consumers pull: receive hands out the next message, acknowledge finishes
/// it, reject returns it to the queue until its redeliveries are used up.
/// Dead and expired persistent messages move to the dead message queue.
///
/// The audit log has the refused, dead-lettered and deleted messages; the
/// messages themselves record who published them.
module uim.platform.event_mesh.application.usecases.messaging;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

class MessagingUseCase : EventMeshInteractor, IMessaging {
  this(EventMeshRepositories repos, IClock clock, IAuditTrail audit, IEventMeshUnitOfWork unitOfWork, EventMeshPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  // ── publish ──────────────────────────────────────────────────────────────

  PublishResult publish(PublishRequest r) {
    r.caller.require(publishScope);
    auto t = r.tenantId;
    EventMessage m;
    stampCreated!(EventMessage, EventMessageId)(m, t, r.caller.user, newResourceId(), nextTime);
    m.publishedAt = m.createdAt.toStdTime;
    m.publicationId = newResourceId();
    m.payload = r.payload;
    m.payloadBytes = r.payload.length;
    m.contentType = r.contentType.strip.length ? r.contentType.strip : "application/json";
    m.correlationId = r.correlationId.strip;
    m.replyTo = r.replyTo.strip;
    m.timeToLive = r.timeToLive;
    m.deliveryMode = parseDomainEnumOr!DeliveryMode(r.deliveryMode, DeliveryMode.persistent, "deliveryMode");
    m.priority = parseDomainEnumOr!MessagePriority(r.priority, MessagePriority.normal, "priority");
    m.validate();

    // the destination
    auto toQueue = r.queueId.strip.length > 0;
    auto toTopic = r.topicId.strip.length > 0 || r.topicString.strip.length > 0;
    if (toQueue && toTopic)
      throw EventMeshException.invalid("error.twoDestinations");
    if (!toQueue && !toTopic)
      throw EventMeshException.invalid("error.noDestination");
    EventQueue queue;
    Topic topic;
    if (toQueue) {
      queue = required(repos.queues.findById(t, EventQueueId(r.queueId.strip)), "queue", r.queueId);
      m.brokerServiceId = queue.brokerServiceId;
    } else if (r.topicId.strip.length) {
      topic = required(repos.topics.findById(t, TopicId(r.topicId.strip)), "topic", r.topicId);
      m.brokerServiceId = topic.brokerServiceId;
      m.topicString = topic.topicString;
      if (r.topicString.strip.length && r.topicString.strip != topic.topicString)
        throw EventMeshException.invalid("error.twoDestinations");
    } else {
      m.topicString = r.topicString.strip;
      requireTopicString(m.topicString);
      requireText(r.brokerServiceId, "brokerServiceId");
      m.brokerServiceId = BrokerServiceId(r.brokerServiceId.strip);
      topic = topicOf(t, m.brokerServiceId, m.topicString);
    }
    auto broker = required(repos.brokers.findById(t, m.brokerServiceId), "broker", m.brokerServiceId.value);
    if (r.brokerServiceId.strip.length && r.brokerServiceId.strip != broker.id.value)
      throw EventMeshException.ruleViolation("rule.otherBroker", toQueue ? "@term.queue" : "@term.topic",
        toQueue ? queue.name : topic.name);

    // may it be published?
    requireOperational(broker);
    requireSize(m, broker.name, broker.maxMessageSize);
    if (!topic.isNull) {
      if (topic.status != TopicStatus.active || !topic.publishEnabled)
        throw EventMeshException.ruleViolation("rule.topicClosed", topic.name);
      requireSize(m, topic.name, topic.maxMessageSize);
      auto schema = repos.schemas.findById(t, topic.schemaId);
      if (!schema.isNull)
        requirePayloadFits(schema, m.payload);
    }
    if (r.publisherId.strip.length) {
      auto app = required(repos.applications.findById(t, EventApplicationId(r.publisherId.strip)), "application",
        r.publisherId);
      auto allowed = app.brokerServiceId == broker.id && (toQueue ? app.isUsable
          && app.applicationType != EventApplicationType.subscriber : app.mayPublishTo(m.topicString));
      if (!allowed)
        throw EventMeshException.ruleViolation("rule.mayNotPublish", app.name, toQueue ? queue.name : m.topicString);
      m.publisherId = app.id;
    }
    auto quota = tenantQuotaOf(t);
    if (quota.messagesPerDay > 0 && TenantQuota.exceeded(quota.messagesPerDay,
        repos.messages.publicationsSince(t, plusDays(now, -1))))
      throw EventMeshException.ruleViolation("rule.quotaMessages", t.value, quota.messagesPerDay.to!string);

    PublishResult result;
    result.publicationId = m.publicationId;
    string[] ids;
    string lastReason;
    batch(() {
      auto loads = repos.messages.loads(t);
      long[string] sequences;
      void keep(EventMessage copy) {
        auto b = copy.brokerServiceId;
        if (b.value !in sequences)
          sequences[b.value] = repos.messages.lastSequence(t, b);
        copy.sequenceNumber = ++sequences[b.value];
        copy.id = EventMessageId(newResourceId());
        repos.messages.save(copy);
        ids ~= copy.id.value;
        if (copy.status == MessageStatus.rejected) {
          result.rejected++;
          lastReason = copy.statusReason;
        } else
          result.delivered++;
      }

      if (toQueue) {
        result.brokers = 1;
        keep(enqueued(m, broker, queue, 0, loads));
      } else
        route(t, m, broker, loads, result, &keep);
      if (ids.length == 0) {
        m.status = MessageStatus.rejected;
        m.statusReason = encodeMessage("reason.noSubscription");
        m.topicId = topic.id;
        keep(m);
      }
    });
    result.messageIds = ids.join(",");
    if (result.rejected > 0)
      emit("message.rejected", t, r.caller.user, m.publicationId, Json([
          "destination": Json(toQueue ? queue.name : m.topicString), "delivered": Json(result.delivered),
          "rejected": Json(result.rejected), "reason": Json(decodeMessage("en", lastReason))
        ]));
    return result;
  }

  /// Copies for the subscriptions of the broker and of every broker that
  /// active bridges reach from it.
  protected void route(TenantId t, EventMessage m, BrokerService origin, ref QueueLoad[string] loads,
    ref PublishResult result, scope void delegate(EventMessage) @safe keep) {
    struct Hop {
      BrokerService broker;
      size_t hops;
    }

    bool[string] visited = [origin.id.value: true];
    Hop[] open = [Hop(origin, 0)];
    while (open.length) {
      auto hop = open[0];
      open = open[1 .. $];
      result.brokers++;
      auto broker = hop.broker;
      auto local = m;
      local.brokerServiceId = broker.id;
      local.topicId = topicOf(t, broker.id, m.topicString).id;
      if (broker.id != origin.id)
        local.publisherId = EventApplicationId.init; // applications belong to one broker
      bool[string] queues;
      foreach (s; repos.subscriptions.findByReference(t, "brokerServiceId", broker.id.value)) {
        if (s.status != SubscriptionStatus.active || !topicMatches(s.topicFilter, m.topicString) || !selects(s.selector, m))
          continue;
        if (!s.applicationId.isNull && !repos.applications.findById(t, s.applicationId).isUsable)
          continue;
        auto copy = local;
        copy.subscriptionId = s.id;
        if (s.queueId.isNull) {
          copy.expiresAt = expiry(m, s.maxTtl);
          keep(copy);
        } else {
          if (s.queueId.value in queues)
            continue; // one copy per queue
          queues[s.queueId.value] = true;
          keep(enqueued(copy, broker, repos.queues.findById(t, s.queueId), s.maxTtl, loads));
        }
        s.messageCount++;
        s.lastMessageAt = m.publishedAt;
        repos.subscriptions.save(s);
      }
      foreach (b; repos.bridges.findByReference(t, "sourceServiceId", broker.id.value)) {
        if (b.targetServiceId.value in visited || !b.forwards(m.topicString) || (b.maxTtl > 0 && hop.hops >= b.maxTtl))
          continue;
        auto target = repos.brokers.findById(t, b.targetServiceId);
        if (target.isNull || !isOperational(target.status) || m.payloadBytes > target.maxMessageSize)
          continue;
        visited[target.id.value] = true;
        open ~= Hop(target, hop.hops + 1);
      }
    }
  }

  /// The copy as the queue takes it: pending, or rejected with the reason.
  protected EventMessage enqueued(EventMessage m, const BrokerService broker, const EventQueue q, long ttl,
    ref QueueLoad[string] loads) {
    m.queueId = q.id;
    m.expiresAt = expiry(m, shorterTtl(ttl, q.maxTtl));
    auto load = q.id.value in loads ? loads[q.id.value] : QueueLoad.init;
    string reason;
    if (!q.accepts)
      reason = "reason.queueClosed";
    else if (m.payloadBytes > q.maxMsgSize)
      reason = "reason.tooLarge";
    else if (load.bytes + m.payloadBytes > q.spoolBytes)
      reason = "reason.spoolFull";
    else if (broker.maxQueueDepth > 0 && load.depth >= broker.maxQueueDepth)
      reason = "reason.queueFull";
    if (reason.length) {
      m.status = MessageStatus.rejected;
      m.statusReason = encodeMessage(reason, q.name);
      return m;
    }
    m.status = MessageStatus.pending;
    load.depth++;
    load.bytes += m.payloadBytes;
    loads[q.id.value] = load;
    return m;
  }

  protected static long expiry(const EventMessage m, long ttl) {
    auto seconds = shorterTtl(m.timeToLive, ttl);
    return seconds > 0 ? plusSeconds(m.publishedAt, seconds) : 0;
  }

  protected Topic topicOf(TenantId t, BrokerServiceId broker, string topicString) {
    foreach (topic; repos.topics.findByReference(t, "topicString", topicString))
      if (topic.brokerServiceId == broker)
        return topic;
    return Topic.init;
  }

  protected static void requireOperational(const BrokerService broker) {
    if (!isOperational(broker.status))
      throw EventMeshException.ruleViolation("rule.brokerNotRunning", broker.name, "@enum." ~ cast(string) broker.status);
  }

  protected static void requireSize(const EventMessage m, string name, long limit) {
    if (m.payloadBytes > limit)
      throw EventMeshException.ruleViolation("rule.messageTooLarge", m.payloadBytes.to!string, name, limit.to!string);
  }

  // ── consume ──────────────────────────────────────────────────────────────

  EventMessage receive(ReceiveRequest r) {
    r.caller.require(publishScope);
    auto t = r.tenantId;
    auto fromQueue = r.queueId.strip.length > 0;
    if (fromQueue == (r.subscriptionId.strip.length > 0))
      throw EventMeshException.invalid("error.receiveSource");
    EventMessage[] waiting;
    BrokerServiceId brokerId;
    if (fromQueue) {
      auto q = required(repos.queues.findById(t, EventQueueId(r.queueId.strip)), "queue", r.queueId);
      if (!q.delivers)
        throw EventMeshException.ruleViolation("rule.queueClosed", q.name);
      brokerId = q.brokerServiceId;
      waiting = repos.messages.findByReference(t, "queueId", q.id.value);
    } else {
      auto s = required(repos.subscriptions.findById(t, EventSubscriptionId(r.subscriptionId.strip)), "subscription",
        r.subscriptionId);
      if (!s.queueId.isNull)
        throw EventMeshException.invalid("error.receiveSource");
      if (s.status != SubscriptionStatus.active)
        throw EventMeshException.ruleViolation("rule.subscriptionClosed", s.name);
      brokerId = s.brokerServiceId;
      waiting = repos.messages.findByReference(t, "subscriptionId", s.id.value).filter!(m => m.queueId.isNull).array;
    }
    requireOperational(required(repos.brokers.findById(t, brokerId), "broker", brokerId.value));
    auto at = now;
    // expired messages are left to the housekeeping
    waiting = waiting.filter!(m => m.status == MessageStatus.pending && !m.isExpiredAt(at)).array;
    if (waiting.length == 0)
      return EventMessage.init;
    waiting.sort!((a, b) => deliveryRank(a.priority) != deliveryRank(b.priority)
        ? deliveryRank(a.priority) < deliveryRank(b.priority) : a.sequenceNumber < b.sequenceNumber);
    auto next = waiting[0];
    next.deliver(at);
    stampUpdated(next, r.caller.user, at);
    repos.messages.save(next);
    return next;
  }

  EventMessage acknowledge(TenantId t, EventMessageId id, const Caller caller) {
    caller.require(publishScope);
    auto m = required(repos.messages.findById(t, id), "message", id.value);
    auto at = now;
    m.acknowledge(at);
    stampUpdated(m, caller.user, at);
    repos.messages.save(m);
    return m;
  }

  EventMessage reject(TenantId t, EventMessageId id, const Caller caller) {
    caller.require(publishScope);
    auto m = required(repos.messages.findById(t, id), "message", id.value);
    batch(() { takeBack(m, encodeMessage("reason.rejected"), caller.user); });
    return m;
  }

  /// Back to pending or dead-lettered (then a copy goes to the dead message
  /// queue); returns true if dead.
  protected bool takeBack(ref EventMessage m, string reason, UserId actor) {
    auto queue = repos.queues.findById(m.tenantId, m.queueId);
    auto limit = queue.isNull ? repos.subscriptions.findById(m.tenantId, m.subscriptionId).maxRedeliveryCount
      : queue.maxRedeliveryCount;
    auto dead = m.returnToQueue(limit, reason);
    stampUpdated(m, actor, now);
    repos.messages.save(m);
    if (dead) {
      bury(m, queue, actor);
      emit("message.deadLettered", m.tenantId, actor, m.id.value, Json(["queue": Json(queue.name),
          "redeliveries": Json(m.redeliveryCount)]));
    }
    return dead;
  }

  /// A persistent message that could not be delivered goes to the dead
  /// message queue of its queue (if there is one that takes it).
  protected void bury(const EventMessage m, const EventQueue queue, UserId actor) {
    if (m.deliveryMode != DeliveryMode.persistent || queue.isNull || queue.deadMessageQueue.isNull)
      return;
    auto grave = repos.queues.findById(m.tenantId, queue.deadMessageQueue);
    if (grave.isNull)
      return;
    EventMessage copy = m;
    stampCreated!(EventMessage, EventMessageId)(copy, m.tenantId, actor, newResourceId(), nextTime);
    copy.subscriptionId = EventSubscriptionId.init;
    copy.timeToLive = 0;
    copy.redeliveryCount = 0;
    copy.deliveredAt = 0;
    copy.sequenceNumber = repos.messages.lastSequence(m.tenantId, m.brokerServiceId) + 1;
    auto loads = repos.messages.loads(m.tenantId);
    copy = enqueued(copy, repos.brokers.findById(m.tenantId, m.brokerServiceId), grave, 0, loads);
    copy.expiresAt = grave.maxTtl > 0 ? plusSeconds(now, grave.maxTtl) : 0;
    if (copy.status == MessageStatus.pending)
      copy.statusReason = encodeMessage("reason.deadFrom", queue.name);
    repos.messages.save(copy);
  }

  // ── browse and maintain ──────────────────────────────────────────────────

  EventMessage get(TenantId t, EventMessageId id, const Caller caller) {
    caller.require(readScope);
    return required(repos.messages.findById(t, id), "message", id.value);
  }

  EventMessage[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    auto messages = repos.messages.findAll(t);
    messages.reverse();
    return messages;
  }

  void remove(TenantId t, EventMessageId id, const Caller caller) {
    caller.require(manageScope);
    auto m = required(repos.messages.findById(t, id), "message", id.value);
    repos.messages.removeById(t, id);
    emit("message.deleted", t, caller.user, id.value, Json(["status": Json(cast(string) m.status)]));
  }

  MessageUpkeep upkeep(TenantId t) {
    MessageUpkeep r;
    auto at = now;
    auto system = UserId(systemActor);
    batch(() {
      foreach (m; repos.messages.findAll(t)) {
        if (m.isExpiredAt(at)) {
          m.expire();
          stampUpdated(m, system, at);
          repos.messages.save(m);
          bury(m, repos.queues.findById(t, m.queueId), system);
          r.expired++;
        } else if (m.status == MessageStatus.delivered && plusSeconds(m.deliveredAt, policy.ackTimeoutSeconds) <= at) {
          if (takeBack(m, encodeMessage("reason.ackTimeout"), system))
            r.deadLettered++;
          else
            r.redelivered++;
        }
      }
    });
    return r;
  }
}
