/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.private_link.persistence.repositories.repositories;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

mixin(repositoryClass("ServiceInstance", "ServiceInstance", "ServiceInstanceId", "instances"));
mixin(repositoryClass("PrivateEndpoint", "PrivateEndpoint", "PrivateEndpointId", "endpoints"));
mixin(repositoryClass("Role", "Role", "RoleId", "roles"));
mixin(repositoryClass("UserAccount", "UserAccount", "UserAccountId", "users"));

class ServiceBindingRepository : DocumentRepository!(ServiceBinding, ServiceBindingId), IServiceBindingRepository {
  this(IDocumentStore store) {
    super(store, Collections.bindings);
  }

  size_t countActive(TenantId t) {
    return store.all(collection, t.value).count!(doc => textField(doc, "status") == cast(string) BindingStatus.active);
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

class StoredFileRepository : DocumentRepository!(StoredFile, StoredFileId), IStoredFileRepository {
  this(IDocumentStore store) {
    super(store, Collections.files);
  }

  long totalBytes(TenantId t) {
    long n;
    foreach (doc; store.all(collection, t.value))
      n += longField(doc, "size");
    return n;
  }
}

/// All repositories over one document store.
PrivateLinkRepositories createRepositories(IDocumentStore store) {
  PrivateLinkRepositories r;
  r.instances = new ServiceInstanceRepository(store);
  r.endpoints = new PrivateEndpointRepository(store);
  r.bindings = new ServiceBindingRepository(store);
  r.tenants = new TenantEntryRepository(store);
  r.roles = new RoleRepository(store);
  r.users = new UserAccountRepository(store);
  r.logs = new LogEntryRepository(store);
  r.files = new StoredFileRepository(store);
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
  i.id = ServiceInstanceId("i1");
  i.tenantId = t;
  i.name = "Orders DB";
  i.labels = ["prod"];
  repos.instances.save(i);
  ServiceBinding b;
  b.id = ServiceBindingId("b1");
  b.tenantId = t;
  b.serviceInstanceId = i.id;
  b.port = 1433;
  repos.bindings.save(b);
  b.id = ServiceBindingId("b2");
  b.status = BindingStatus.revoked;
  repos.bindings.save(b);
  assert(repos.bindings.findByReference(t, "serviceInstanceId", "i1").length == 2 && repos.bindings.countActive(t) == 1);
  assert(repos.instances.findById(t, i.id).labels == ["prod"] && repos.bindings.findById(t, b.id).port == 1433);
  assert(repos.tenants.purgeTenant(t) == 4 && repos.instances.countAll(t) == 0 && repos.logs.countAll(t) == 0);
}
