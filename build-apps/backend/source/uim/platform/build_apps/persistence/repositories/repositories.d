/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.build_apps.persistence.repositories.repositories;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

mixin(repositoryClass("Application", "Application", "ApplicationId", "applications"));
mixin(repositoryClass("Page", "Page", "PageId", "pages"));
mixin(repositoryClass("UIComponent", "UIComponent", "UIComponentId", "components"));
mixin(repositoryClass("DataEntity", "DataEntity", "DataEntityId", "entities"));
mixin(repositoryClass("DataConnection", "DataConnection", "DataConnectionId", "connections"));
mixin(repositoryClass("LogicFlow", "LogicFlow", "LogicFlowId", "flows"));
mixin(repositoryClass("ProjectMember", "ProjectMember", "ProjectMemberId", "members"));
mixin(repositoryClass("Role", "Role", "RoleId", "roles"));
mixin(repositoryClass("UserAccount", "UserAccount", "UserAccountId", "users"));

class AppBuildRepository : DocumentRepository!(AppBuild, AppBuildId), IAppBuildRepository {
  this(IDocumentStore store) {
    super(store, Collections.builds);
  }

  size_t countSince(TenantId t, long since) {
    return store.all(collection, t.value).count!(doc => longField(doc, "startedAt") >= since);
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
BuildAppsRepositories createRepositories(IDocumentStore store) {
  BuildAppsRepositories r;
  r.applications = new ApplicationRepository(store);
  r.pages = new PageRepository(store);
  r.components = new UIComponentRepository(store);
  r.entities = new DataEntityRepository(store);
  r.connections = new DataConnectionRepository(store);
  r.flows = new LogicFlowRepository(store);
  r.builds = new AppBuildRepository(store);
  r.members = new ProjectMemberRepository(store);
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
  Application a;
  a.id = ApplicationId("a1");
  a.tenantId = t;
  a.name = "Shop";
  repos.applications.save(a);
  AppBuild b;
  b.id = AppBuildId("b1");
  b.tenantId = t;
  b.applicationId = a.id;
  b.startedAt = 100;
  b.findings = [Finding(FindingSeverity.warning, "emptyPage", "page", "p", ["Home"])];
  repos.builds.save(b);
  assert(repos.builds.findByReference(t, "applicationId", "a1").length == 1 && repos.builds.countSince(t, 50) == 1);
  assert(repos.builds.findById(t, b.id).findings == b.findings);
  assert(repos.tenants.purgeTenant(t) == 3 && repos.applications.countAll(t) == 0 && repos.logs.countAll(t) == 0);
}
