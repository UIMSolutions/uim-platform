/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.html_repository.persistence.repositories.repositories;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

mixin(repositoryClass("AppHost", "AppHost", "AppHostId", "hosts"));
mixin(repositoryClass("AppVersion", "AppVersion", "AppVersionId", "versions"));
mixin(repositoryClass("AppRoute", "AppRoute", "AppRouteId", "routes"));
mixin(repositoryClass("Role", "Role", "RoleId", "roles"));
mixin(repositoryClass("UserAccount", "UserAccount", "UserAccountId", "users"));

class HtmlAppRepository : DocumentRepository!(HtmlApp, HtmlAppId), IHtmlAppRepository {
  this(IDocumentStore store) {
    super(store, Collections.apps);
  }

  HtmlApp findByName(TenantId t, string name) {
    auto docs = matching(t, "name", name);
    return docs.length ? recordToEntity!(HtmlApp, HtmlAppId)(docs[0]) : HtmlApp.init;
  }
}

class AppFileRepository : DocumentRepository!(AppFile, AppFileId), IAppFileRepository {
  this(IDocumentStore store) {
    super(store, Collections.files);
  }

  long totalBytes(TenantId t) {
    long n;
    foreach (doc; store.all(collection, t.value))
      n += longField(doc, "size");
    return n;
  }

  long bytesByReference(TenantId t, string attribute, string value) {
    long n;
    foreach (doc; matching(t, attribute, value))
      n += longField(doc, "size");
    return n;
  }

  AppFile findByPath(TenantId t, AppVersionId versionId, string path) {
    foreach (doc; store.all(collection, t.value))
      if (textField(doc, "versionId") == versionId.value && textField(doc, "path") == path)
        return recordToEntity!(AppFile, AppFileId)(doc);
    return AppFile.init;
  }
}

class DeploymentRepository : DocumentRepository!(Deployment, DeploymentId), IDeploymentRepository {
  this(IDocumentStore store) {
    super(store, Collections.deployments);
  }

  size_t removeBefore(TenantId t, long cutoff) {
    return DocumentRepository!(Deployment, DeploymentId).removeBefore(t, "createdAt", cutoff);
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
HtmlRepositoryRepositories createRepositories(IDocumentStore store) {
  HtmlRepositoryRepositories r;
  r.hosts = new AppHostRepository(store);
  r.apps = new HtmlAppRepository(store);
  r.versions = new AppVersionRepository(store);
  r.files = new AppFileRepository(store);
  r.routes = new AppRouteRepository(store);
  r.deployments = new DeploymentRepository(store);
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
  AppHost h;
  h.id = AppHostId("h1");
  h.tenantId = t;
  h.name = "Production";
  h.labels = ["prod"];
  repos.hosts.save(h);
  AppFile f;
  f.id = AppFileId("f1");
  f.tenantId = t;
  f.appHostId = h.id;
  f.versionId = AppVersionId("v1");
  f.path = "index.html";
  f.size = 100;
  repos.files.save(f);
  f.id = AppFileId("f2");
  f.versionId = AppVersionId("v2");
  f.size = 50;
  repos.files.save(f);
  assert(repos.files.findByReference(t, "appHostId", "h1").length == 2 && repos.files.bytesByReference(t, "versionId", "v2") == 50);
  assert(repos.files.totalBytes(t) == 150 && repos.files.findByPath(t, AppVersionId("v2"), "index.html").id.value == "f2");
  assert(repos.files.findByPath(t, AppVersionId("v3"), "index.html").isNull);
  assert(repos.hosts.findById(t, h.id).labels == ["prod"]);
  assert(repos.tenants.purgeTenant(t) == 4 && repos.hosts.countAll(t) == 0 && repos.logs.countAll(t) == 0);
}
