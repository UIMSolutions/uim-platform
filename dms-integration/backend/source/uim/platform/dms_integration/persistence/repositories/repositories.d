/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.dms_integration.persistence.repositories.repositories;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : StoreRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : StoreRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

mixin(repositoryClass("ContentRepository", "ContentRepository", "RepositoryId", "repositories"));
mixin(repositoryClass("Folder", "Folder", "FolderId", "folders"));
mixin(repositoryClass("Document", "Document", "DocumentId", "documents"));
mixin(repositoryClass("DocumentVersion", "DocumentVersion", "DocumentVersionId", "versions"));
mixin(repositoryClass("Permission", "Permission", "PermissionId", "permissions"));

mixin(repositoryClass("Role", "Role", "RoleId", "roles"));
mixin(repositoryClass("UserAccount", "UserAccount", "UserAccountId", "users"));

class TenantEntryRepository : StoreRepository!(TenantEntry, TenantEntryId), ITenantEntryRepository {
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

class LogEntryRepository : StoreRepository!(LogEntry, LogEntryId), ILogEntryRepository {
  this(IDocumentStore store) {
    super(store, Collections.logs);
  }

  size_t removeBefore(TenantId t, long cutoff) {
    return StoreRepository!(LogEntry, LogEntryId).removeBefore(t, "createdAt", cutoff);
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
DmsRepositories createRepositories(IDocumentStore store) {
  DmsRepositories r;
  r.repositories = new ContentRepositoryRepository(store);
  r.folders = new FolderRepository(store);
  r.documents = new DocumentRepository(store);
  r.versions = new DocumentVersionRepository(store);
  r.permissions = new PermissionRepository(store);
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
  ContentRepository r;
  r.id = RepositoryId("r1");
  r.tenantId = t;
  r.name = "Contracts";
  repos.repositories.save(r);
  Document d;
  d.tenantId = t;
  d.repositoryId = r.id;
  foreach (i; 0 .. 2) {
    d.id = DocumentId("d" ~ i.to!string);
    d.name = "Contract " ~ i.to!string;
    repos.documents.save(d);
  }
  assert(repos.documents.countByReference(t, "repositoryId", "r1") == 2);
  assert(repos.documents.findById(t, DocumentId("d1")).repositoryId == r.id);
  assert(repos.tenants.purgeTenant(t) == 4 && repos.documents.countAll(t) == 0 && repos.logs.countAll(t) == 0);
}
