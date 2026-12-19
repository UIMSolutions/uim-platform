/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.integration_suite.persistence.repositories.repositories;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

mixin(repositoryClass("IntegrationPackage", "IntegrationPackage", "IntegrationPackageId", "packages"));
mixin(repositoryClass("IntegrationFlow", "IntegrationFlow", "IntegrationFlowId", "flows"));
mixin(repositoryClass("MessageMapping", "MessageMapping", "MessageMappingId", "mappings"));
mixin(repositoryClass("ApiProxy", "ApiProxy", "ApiProxyId", "apiProxies"));
mixin(repositoryClass("ApiProduct", "ApiProduct", "ApiProductId", "apiProducts"));
mixin(repositoryClass("MessageQueue", "MessageQueue", "MessageQueueId", "queues"));
mixin(repositoryClass("TopicSubscription", "TopicSubscription", "TopicSubscriptionId", "subscriptions"));
mixin(repositoryClass("TradingPartner", "TradingPartner", "TradingPartnerId", "partners"));
mixin(repositoryClass("Webhook", "Webhook", "WebhookId", "webhooks"));
mixin(repositoryClass("ServiceAccount", "ServiceAccount", "ServiceAccountId", "accounts"));
mixin(repositoryClass("Role", "Role", "RoleId", "roles"));
mixin(repositoryClass("UserAccount", "UserAccount", "UserAccountId", "users"));

class MessageLogRepository : DocumentRepository!(MessageLog, MessageLogId), IMessageLogRepository {
  this(IDocumentStore store) {
    super(store, Collections.messages);
  }

  size_t countSince(TenantId t, long since) {
    size_t n;
    foreach (doc; store.all(collection, t.value))
      if (longField(doc, "processedAt") >= since)
        n++;
    return n;
  }

  MessageLog[] findSince(TenantId t, long since) {
    Json[] docs;
    foreach (doc; store.all(collection, t.value))
      if (longField(doc, "processedAt") >= since)
        docs ~= doc;
    auto messages = mapped(docs);
    messages.reverse();
    return messages;
  }

  size_t removeBefore(TenantId t, long cutoff) {
    return DocumentRepository!(MessageLog, MessageLogId).removeBefore(t, "processedAt", cutoff);
  }
}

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
IsuRepositories createRepositories(IDocumentStore store) {
  IsuRepositories r;
  r.packages = new IntegrationPackageRepository(store);
  r.flows = new IntegrationFlowRepository(store);
  r.mappings = new MessageMappingRepository(store);
  r.apiProxies = new ApiProxyRepository(store);
  r.apiProducts = new ApiProductRepository(store);
  r.queues = new MessageQueueRepository(store);
  r.subscriptions = new TopicSubscriptionRepository(store);
  r.partners = new TradingPartnerRepository(store);
  r.messages = new MessageLogRepository(store);
  r.webhooks = new WebhookRepository(store);
  r.accounts = new ServiceAccountRepository(store);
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
  MessageLog x;
  x.id = MessageLogId("x");
  x.tenantId = t;
  x.flowId = "replicate-orders";
  x.processedAt = 50;
  x.status = MessageStatus.failed;
  repos.messages.save(x);
  assert(repos.messages.findByReference(t, "flowId", "replicate-orders").length == 1 && repos.messages.countSince(t, 40) == 1);
  assert(repos.messages.findById(t, x.id).status == MessageStatus.failed && repos.messages.countSince(t, 60) == 0);
  IntegrationPackage c;
  c.id = IntegrationPackageId("order-to-cash");
  c.tenantId = t;
  repos.packages.save(c);
  assert(repos.tenants.purgeTenant(t) == 3 && repos.messages.countAll(t) == 0 && repos.logs.countAll(t) == 0);
}
