/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.event_mesh.persistence.repositories.repositories;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

mixin(repositoryClass("BrokerService", "BrokerService", "BrokerServiceId", "brokers"));
mixin(repositoryClass("EventQueue", "EventQueue", "EventQueueId", "queues"));
mixin(repositoryClass("Topic", "Topic", "TopicId", "topics"));
mixin(repositoryClass("EventSubscription", "EventSubscription", "EventSubscriptionId", "subscriptions"));
mixin(repositoryClass("EventSchema", "EventSchema", "EventSchemaId", "schemas"));
mixin(repositoryClass("EventApplication", "EventApplication", "EventApplicationId", "applications"));
mixin(repositoryClass("MeshBridge", "MeshBridge", "MeshBridgeId", "bridges"));

class EventMessageRepository : DocumentRepository!(EventMessage, EventMessageId), IEventMessageRepository {
  this(IDocumentStore store) {
    super(store, Collections.messages);
  }

  size_t publicationsSince(TenantId t, long since) {
    bool[string] publications;
    foreach (doc; store.all(collection, t.value))
      if (longField(doc, "publishedAt") >= since)
        publications[textField(doc, "publicationId")] = true;
    return publications.length;
  }

  long lastSequence(TenantId t, BrokerServiceId broker) {
    long last;
    foreach (doc; matching(t, "brokerServiceId", broker.value))
      last = max(last, longField(doc, "sequenceNumber"));
    return last;
  }

  QueueLoad[string] loads(TenantId t) {
    QueueLoad[string] result;
    foreach (doc; store.all(collection, t.value)) {
      auto queue = textField(doc, "queueId");
      auto status = textField(doc, "status");
      if (queue.length == 0 || !(status == MessageStatus.pending || status == MessageStatus.delivered))
        continue;
      auto load = queue in result ? result[queue] : QueueLoad.init;
      load.depth++;
      load.bytes += longField(doc, "payloadBytes");
      result[queue] = load;
    }
    return result;
  }

  size_t removeFinishedBefore(TenantId t, long cutoff) {
    size_t n;
    foreach (doc; store.all(collection, t.value)) {
      auto status = textField(doc, "status");
      if (status == MessageStatus.pending || status == MessageStatus.delivered || longField(doc, "updatedAt") >= cutoff)
        continue;
      if (store.remove(collection, t.value, textField(doc, "id")))
        n++;
    }
    return n;
  }
}

mixin(repositoryClass("Role", "Role", "RoleId", "roles"));
mixin(repositoryClass("UserAccount", "UserAccount", "UserAccountId", "users"));

class TenantEntryRepository : DocumentRepository!(TenantEntry, TenantEntryId), ITenantEntryRepository {
  this(IDocumentStore store) {
    super(store, Collections.tenants);
  }

  size_t purgeTenant(TenantId t) {
    size_t n;
    foreach (c; allCollections)
      foreach (doc; store.all(c, t.value))
        if (store.remove(c, t.value, textField(doc, "id")))
          n++;
    return n;
  }
}

class LogEntryRepository : DocumentRepository!(LogEntry, LogEntryId), ILogEntryRepository {
  this(IDocumentStore store) {
    super(store, Collections.logs);
  }

  size_t removeBefore(TenantId t, long cutoff) {
    return DocumentRepository!(LogEntry, LogEntryId).removeBefore(t, "createdAt", cutoff);
  }

  size_t countSince(TenantId t, long since, bool warningsOnly = false) {
    size_t n;
    foreach (doc; store.all(collection, t.value))
      if (longField(doc, "createdAt") >= since && (!warningsOnly || textField(doc, "severity") != cast(string) LogSeverity.info))
        n++;
    return n;
  }

  LogEntry[] findSince(TenantId t, long since) {
    Json[] docs;
    foreach (doc; store.all(collection, t.value))
      if (longField(doc, "createdAt") >= since)
        docs ~= doc;
    auto entries = mapped(docs);
    entries.reverse();
    return entries;
  }
}

/// All repositories over one document store.
EventMeshRepositories createRepositories(IDocumentStore store) {
  EventMeshRepositories r;
  r.brokers = new BrokerServiceRepository(store);
  r.queues = new EventQueueRepository(store);
  r.topics = new TopicRepository(store);
  r.subscriptions = new EventSubscriptionRepository(store);
  r.schemas = new EventSchemaRepository(store);
  r.applications = new EventApplicationRepository(store);
  r.bridges = new MeshBridgeRepository(store);
  r.messages = new EventMessageRepository(store);
  r.tenants = new TenantEntryRepository(store);
  r.roles = new RoleRepository(store);
  r.users = new UserAccountRepository(store);
  r.logs = new LogEntryRepository(store);
  return r;
}

///
unittest {
  auto repos = createRepositories(new MemoryDocumentStore);
  auto t = TenantId("t");
  foreach (i, at; [10L, 20L, 30L]) {
    LogEntry e;
    e.id = LogEntryId("e" ~ i.to!string);
    e.tenantId = t;
    e.createdAt = at.toSysTime;
    e.eventType = "x";
    e.severity = i == 2 ? LogSeverity.warning : LogSeverity.info;
    repos.logs.save(e);
  }
  assert(repos.logs.countSince(t, 20) == 2 && repos.logs.countSince(t, 0, true) == 1);
  assert(repos.logs.findSince(t, 20).map!(e => e.id.value).array == ["e2", "e1"], "newest first");
  assert(repos.logs.removeBefore(t, 25) == 2 && repos.logs.countAll(t) == 1);
  EventQueue q;
  q.id = EventQueueId("q1");
  q.tenantId = t;
  q.name = "orders";
  repos.queues.save(q);
  EventMessage m;
  m.tenantId = t;
  m.queueId = q.id;
  m.brokerServiceId = BrokerServiceId("b");
  m.publicationId = "p";
  m.payloadBytes = 7;
  foreach (i, status; [MessageStatus.pending, MessageStatus.delivered, MessageStatus.acknowledged]) {
    m.id = EventMessageId("m" ~ i.to!string);
    m.status = status;
    m.sequenceNumber = i + 1;
    m.publishedAt = 100;
    m.updatedAt = 100L.toSysTime;
    repos.messages.save(m);
  }
  assert(repos.messages.loads(t) == ["q1": QueueLoad(2, 14)] && repos.messages.lastSequence(t, m.brokerServiceId) == 3);
  assert(repos.messages.publicationsSince(t, 50) == 1, "copies of one publication count once");
  assert(repos.messages.removeFinishedBefore(t, 200) == 1 && repos.messages.countByReference(t, "queueId", "q1") == 2);
  assert(repos.tenants.purgeTenant(t) == 4 && repos.queues.countAll(t) == 0 && repos.logs.countAll(t) == 0);
}
