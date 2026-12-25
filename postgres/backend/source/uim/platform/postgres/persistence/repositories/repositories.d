/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.postgres.persistence.repositories.repositories;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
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
PostgresRepositories createRepositories(IDocumentStore store) {
  PostgresRepositories r;
  r.plans = new DocumentRepository!(ServicePlan, ServicePlanId)(store, Collections.plans);
  r.instances = new DocumentRepository!(ServiceInstance, ServiceInstanceId)(store, Collections.instances);
  r.bindings = new DocumentRepository!(ServiceBinding, ServiceBindingId)(store, Collections.bindings);
  r.configurations = new DocumentRepository!(Configuration, ConfigurationId)(store, Collections.configurations);
  r.backupPolicies = new DocumentRepository!(BackupPolicy, BackupPolicyId)(store, Collections.backupPolicies);
  r.databaseUsers = new DocumentRepository!(DatabaseUser, DatabaseUserId)(store, Collections.databaseUsers);
  r.extensions = new DocumentRepository!(DatabaseExtension, DatabaseExtensionId)(store, Collections.extensions);
  r.maintenanceWindows = new DocumentRepository!(MaintenanceWindow, MaintenanceWindowId)(store, Collections.maintenanceWindows);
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
  ServiceInstance i;
  i.id = ServiceInstanceId("orders");
  i.tenantId = t;
  i.name = "Orders";
  repos.instances.save(i);
  DatabaseUser u;
  u.tenantId = t;
  u.instanceId = i.id;
  u.roles = ["readwrite"];
  foreach (id; ["u1", "u2"]) {
    u.id = DatabaseUserId(id);
    repos.databaseUsers.save(u);
  }
  assert(repos.databaseUsers.findByReference(t, "instanceId", "orders").length == 2);
  assert(repos.databaseUsers.findById(t, u.id).roles == ["readwrite"]);
  assert(repos.databaseUsers.countAll(TenantId("other")) == 0, "tenants are isolated");
  assert(repos.databaseUsers.removeByReference(t, "instanceId", "orders") == 2 && repos.databaseUsers.countAll(t) == 0);
  assert(repos.tenants.purgeTenant(t) == 2 && repos.instances.countAll(t) == 0 && repos.logs.countAll(t) == 0);
}
