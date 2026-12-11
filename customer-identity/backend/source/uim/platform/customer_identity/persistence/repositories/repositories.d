/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.customer_identity.persistence.repositories.repositories;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

mixin(repositoryClass("Catalog", "Catalog", "CatalogId", "catalogs"));
mixin(repositoryClass("Command", "Command", "CommandId", "commands"));
mixin(repositoryClass("InputSet", "InputSet", "InputSetId", "inputSets"));
mixin(repositoryClass("Schedule", "Schedule", "ScheduleId", "schedules"));
mixin(repositoryClass("Trigger", "Trigger", "TriggerId", "triggers"));
mixin(repositoryClass("ServiceAccount", "ServiceAccount", "ServiceAccountId", "accounts"));
mixin(repositoryClass("Role", "Role", "RoleId", "roles"));
mixin(repositoryClass("UserAccount", "UserAccount", "UserAccountId", "users"));

class ExecutionRepository : DocumentRepository!(Execution, ExecutionId), IExecutionRepository {
  this(IDocumentStore store) {
    super(store, Collections.executions);
  }

  size_t countSince(TenantId t, long since) {
    size_t n;
    foreach (doc; store.all(collection, t.value))
      if (longField(doc, "startedAt") >= since)
        n++;
    return n;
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
CidRepositories createRepositories(IDocumentStore store) {
  CidRepositories r;
  r.catalogs = new CatalogRepository(store);
  r.commands = new CommandRepository(store);
  r.inputSets = new InputSetRepository(store);
  r.executions = new ExecutionRepository(store);
  r.schedules = new ScheduleRepository(store);
  r.triggers = new TriggerRepository(store);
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
  Execution x;
  x.id = ExecutionId("x");
  x.tenantId = t;
  x.commandId = CommandId("echo");
  x.startedAt = 50;
  x.input = ["a=1", "b=2"];
  repos.executions.save(x);
  assert(repos.executions.findByReference(t, "commandId", "echo").length == 1 && repos.executions.countSince(t, 40) == 1);
  assert(repos.executions.findById(t, x.id).input == ["a=1", "b=2"] && repos.executions.countSince(t, 60) == 0);
  Catalog c;
  c.id = CatalogId("ops");
  c.tenantId = t;
  repos.catalogs.save(c);
  assert(repos.tenants.purgeTenant(t) == 3 && repos.executions.countAll(t) == 0 && repos.logs.countAll(t) == 0);
}
