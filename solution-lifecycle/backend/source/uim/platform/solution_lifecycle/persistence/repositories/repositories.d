/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.solution_lifecycle.persistence.repositories.repositories;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

mixin(repositoryClass("MtaArchive", "MtaArchive", "MtaArchiveId", "archives"));
mixin(repositoryClass("Mta", "Mta", "MtaId", "solutions"));
mixin(repositoryClass("MtaSubscription", "MtaSubscription", "MtaSubscriptionId", "subscriptions"));
mixin(repositoryClass("Role", "Role", "RoleId", "roles"));
mixin(repositoryClass("UserAccount", "UserAccount", "UserAccountId", "users"));

class MtaOperationRepository : DocumentRepository!(MtaOperation, MtaOperationId), IMtaOperationRepository {
  this(IDocumentStore store) {
    super(store, Collections.operations);
  }

  MtaOperation[] findActive(TenantId t) {
    Json[] docs;
    foreach (doc; store.all(collection, t.value))
      if (isActive(domainEnumOr!OperationStatus(textField(doc, "status"), OperationStatus.failed)))
        docs ~= doc;
    return mapped(docs);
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
SolutionLifecycleRepositories createRepositories(IDocumentStore store) {
  SolutionLifecycleRepositories r;
  r.archives = new MtaArchiveRepository(store);
  r.solutions = new MtaRepository(store);
  r.operations = new MtaOperationRepository(store);
  r.subscriptions = new MtaSubscriptionRepository(store);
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
  MtaArchive a;
  a.id = MtaArchiveId("a1");
  a.tenantId = t;
  a.mtaId = "shop";
  a.targetPlatforms = ["CF"];
  repos.archives.save(a);
  Mta m;
  m.id = MtaId("m1");
  m.tenantId = t;
  m.mtaId = "shop";
  m.archiveId = a.id;
  repos.solutions.save(m);
  MtaOperation o;
  o.id = MtaOperationId("o1");
  o.tenantId = t;
  o.solutionId = m.id;
  repos.operations.save(o);
  o.id = MtaOperationId("o2");
  o.status = OperationStatus.finished;
  repos.operations.save(o);
  assert(repos.solutions.countByReference(t, "archiveId", "a1") == 1 && repos.archives.findByReference(t, "mtaId", "shop").length == 1);
  assert(repos.operations.findActive(t).map!(x => x.id.value).array == ["o1"]);
  assert(repos.archives.findById(t, a.id).targetPlatforms == ["CF"]);
  assert(repos.tenants.purgeTenant(t) == 5 && repos.archives.countAll(t) == 0 && repos.logs.countAll(t) == 0);
}
