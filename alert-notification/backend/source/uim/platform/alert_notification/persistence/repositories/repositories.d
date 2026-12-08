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

mixin(repositoryClass("ServicePlan", "ServicePlan", "PlanId", "plans"));
mixin(repositoryClass("ServiceInstance", "ServiceInstance", "InstanceId", "instances"));
mixin(repositoryClass("ServiceBinding", "ServiceBinding", "BindingId", "bindings"));
mixin(repositoryClass("AccessRule", "AccessRule", "AccessRuleId", "accessRules"));
mixin(repositoryClass("Backup", "Backup", "BackupId", "backups"));
mixin(repositoryClass("CacheEntry", "CacheEntry", "CacheEntryId", "cacheEntries"));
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
  r.plans = new ServicePlanRepository(store);
  r.instances = new ServiceInstanceRepository(store);
  r.bindings = new ServiceBindingRepository(store);
  r.accessRules = new AccessRuleRepository(store);
  r.backups = new BackupRepository(store);
  r.cacheEntries = new CacheEntryRepository(store);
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
  CacheEntry e;
  e.id = CacheEntryId("e");
  e.tenantId = t;
  e.instanceId = InstanceId("i1");
  e.key = "k";
  e.ttlSeconds = 25;
  repos.cacheEntries.save(e);
  assert(repos.cacheEntries.findByReference(t, "instanceId", "i1")[0].ttlSeconds == 25);
  assert(repos.cacheEntries.removeByReference(t, "instanceId", "i1") == 1 && repos.cacheEntries.countAll(t) == 0);
}
