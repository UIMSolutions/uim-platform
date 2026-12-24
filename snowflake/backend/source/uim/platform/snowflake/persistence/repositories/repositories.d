/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.snowflake.persistence.repositories.repositories;

import uim.platform.snowflake;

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
SnowflakeRepositories createRepositories(IDocumentStore store) {
  SnowflakeRepositories r;
  r.accounts = new DocumentRepository!(SnowflakeAccount, SnowflakeAccountId)(store, Collections.accounts);
  r.connectors = new DocumentRepository!(ZerocopyConnector, ZerocopyConnectorId)(store, Collections.connectors);
  r.warehouses = new DocumentRepository!(SnowflakeWarehouse, SnowflakeWarehouseId)(store, Collections.warehouses);
  r.databases = new DocumentRepository!(SnowflakeDatabase, SnowflakeDatabaseId)(store, Collections.databases);
  r.shares = new DocumentRepository!(DataProductShare, DataProductShareId)(store, Collections.shares);
  r.snowflakeRoles = new DocumentRepository!(SnowflakeRole, SnowflakeRoleId)(store, Collections.snowflakeRoles);
  r.requests = new DocumentRepository!(ProvisioningRequest, ProvisioningRequestId)(store, Collections.requests);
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
  SnowflakeAccount a;
  a.id = SnowflakeAccountId("analytics");
  a.tenantId = t;
  a.name = "Analytics";
  repos.accounts.save(a);
  SnowflakeWarehouse w;
  w.tenantId = t;
  w.accountId = a.id;
  w.size = WarehouseSize.large;
  foreach (id; ["w1", "w2"]) {
    w.id = SnowflakeWarehouseId(id);
    repos.warehouses.save(w);
  }
  assert(repos.warehouses.findByReference(t, "accountId", "analytics").length == 2);
  assert(repos.warehouses.findById(t, w.id).size == WarehouseSize.large);
  assert(repos.warehouses.countAll(TenantId("other")) == 0, "tenants are isolated");
  assert(repos.warehouses.removeByReference(t, "accountId", "analytics") == 2 && repos.warehouses.countAll(t) == 0);
  assert(repos.tenants.purgeTenant(t) == 2 && repos.accounts.countAll(t) == 0 && repos.logs.countAll(t) == 0);
}
