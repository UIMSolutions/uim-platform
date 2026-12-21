/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.abap_compiler.persistence.repositories.repositories;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

class AbapProgramRepository : DocumentRepository!(AbapProgram, AbapProgramId), IAbapProgramRepository {
  this(IDocumentStore store) {
    super(store, Collections.programs);
  }

  AbapProgram findByName(TenantId t, string name) {
    import std.uni : icmp;

    foreach (doc; store.all(collection, t.value))
      if (icmp(textField(doc, "name"), name.strip) == 0)
        return recordToEntity!(AbapProgram, AbapProgramId)(doc);
    return AbapProgram.init;
  }
}

class CompilationJobRepository : DocumentRepository!(CompilationJob, CompilationJobId), ICompilationJobRepository {
  this(IDocumentStore store) {
    super(store, Collections.jobs);
  }

  size_t countSince(TenantId t, long since) {
    return store.all(collection, t.value).count!(doc => longField(doc, "startedAt") >= since);
  }

  size_t removeBefore(TenantId t, long cutoff) {
    return DocumentRepository!(CompilationJob, CompilationJobId).removeBefore(t, "startedAt", cutoff);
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
AbapRepositories createRepositories(IDocumentStore store) {
  AbapRepositories r;
  r.programs = new AbapProgramRepository(store);
  r.jobs = new CompilationJobRepository(store);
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
  AbapProgram p;
  p.id = AbapProgramId("p1");
  p.tenantId = t;
  p.name = "ZHELLO";
  repos.programs.save(p);
  CompilationJob j;
  j.id = CompilationJobId("j1");
  j.tenantId = t;
  j.programId = p.id;
  j.startedAt = 100;
  j.diagnostics = [Diagnostic.of(DiagnosticSeverity.warning, "W003", 2, 1, "foo")];
  repos.jobs.save(j);
  assert(repos.programs.findByName(t, "zhello").id == p.id && repos.programs.findByName(t, "zx").isNull);
  assert(repos.jobs.findByReference(t, "programId", "p1").length == 1 && repos.jobs.countSince(t, 50) == 1);
  assert(repos.jobs.findById(t, j.id).diagnostics == j.diagnostics);
  assert(repos.tenants.purgeTenant(t) == 3 && repos.programs.countAll(t) == 0 && repos.logs.countAll(t) == 0);
}
