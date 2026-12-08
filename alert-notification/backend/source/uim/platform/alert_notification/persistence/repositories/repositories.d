/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.alert_notification.persistence.repositories.repositories;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

mixin(repositoryClass("Condition", "Condition", "ConditionId", "conditions"));
mixin(repositoryClass("Action", "Action", "ActionId", "actions"));
mixin(repositoryClass("Subscription", "Subscription", "SubscriptionId", "subscriptions"));

class AlertEventRepository : DocumentRepository!(AlertEvent, AlertEventId), IAlertEventRepository {
  this(IDocumentStore store) {
    super(store, Collections.events);
  }

  AlertEvent[] findBefore(TenantId t, long cutoff) {
    Json[] docs;
    foreach (doc; store.all(collection, t.value))
      if (longField(doc, "createdAt") < cutoff)
        docs ~= doc;
    return mapped(docs);
  }

  size_t countSince(TenantId t, long since, bool criticalOnly = false) {
    size_t n;
    foreach (doc; store.all(collection, t.value))
      if (longField(doc, "createdAt") >= since && (!criticalOnly
          || isCritical(domainEnumOr!EventSeverity(textField(doc, "severity"), EventSeverity.info))))
        n++;
    return n;
  }
}

class DeliveryRepository : DocumentRepository!(Delivery, DeliveryId), IDeliveryRepository {
  this(IDocumentStore store) {
    super(store, Collections.deliveries);
  }

  /// Filters the records before mapping (the worker runs often).
  Delivery[] findDue(TenantId t, long now) {
    Json[] docs;
    foreach (doc; store.all(collection, t.value))
      if (textField(doc, "status") == cast(string) DeliveryStatus.pending && longField(doc, "nextAttemptAt") <= now)
        docs ~= doc;
    return mapped(docs);
  }
}

mixin(repositoryClass("Role", "Role", "RoleId", "roles"));
mixin(repositoryClass("UserAccount", "UserAccount", "UserAccountId", "users"));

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
}

/// All repositories over one document store.
AnsRepositories createRepositories(IDocumentStore store) {
  AnsRepositories r;
  r.conditions = new ConditionRepository(store);
  r.actions = new ActionRepository(store);
  r.subscriptions = new SubscriptionRepository(store);
  r.events = new AlertEventRepository(store);
  r.deliveries = new DeliveryRepository(store);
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
    e.createdAt = at;
    e.eventType = "x";
    e.severity = i == 2 ? LogSeverity.warning : LogSeverity.info;
    repos.logs.save(e);
  }
  assert(repos.logs.countSince(t, 20) == 2 && repos.logs.countSince(t, 0, true) == 1);
  assert(repos.logs.removeBefore(t, 25) == 2 && repos.logs.countAll(t) == 1);
  Delivery d;
  d.id = DeliveryId("d");
  d.tenantId = t;
  d.eventId = AlertEventId("e1");
  d.actionId = ActionId("a");
  d.nextAttemptAt = 25;
  repos.deliveries.save(d);
  d.id = DeliveryId("done");
  d.status = DeliveryStatus.delivered;
  repos.deliveries.save(d);
  assert(repos.deliveries.findDue(t, 24).length == 0 && repos.deliveries.findDue(t, 25).length == 1);
  assert(repos.deliveries.findByReference(t, "eventId", "e1").length == 2);
  assert(repos.deliveries.removeByReference(t, "eventId", "e1") == 2 && repos.deliveries.countAll(t) == 0);
  AlertEvent e;
  e.id = AlertEventId("old");
  e.tenantId = t;
  e.createdAt = 5;
  e.severity = EventSeverity.fatal;
  repos.events.save(e);
  assert(repos.events.findBefore(t, 6).length == 1 && repos.events.countSince(t, 0, true) == 1);
}
