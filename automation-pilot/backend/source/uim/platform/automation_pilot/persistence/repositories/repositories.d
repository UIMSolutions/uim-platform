/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.automation_pilot.persistence.repositories.repositories;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

mixin(repositoryClass("Project", "Project", "ProjectId", "projects"));
mixin(repositoryClass("Template", "ProjectTemplate", "TemplateId", "templates"));
mixin(repositoryClass("DevSpace", "DevSpace", "DevSpaceId", "devSpaces"));
mixin(repositoryClass("Pipeline", "Pipeline", "PipelineId", "pipelines"));
mixin(repositoryClass("BuildJob", "BuildJob", "BuildJobId", "jobs"));
mixin(repositoryClass("Deployment", "Deployment", "DeploymentId", "deployments"));
mixin(repositoryClass("Binding", "ServiceBinding", "BindingId", "bindings"));
mixin(repositoryClass("Generation", "Generation", "GenerationId", "generations"));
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
AplRepositories createRepositories(IDocumentStore store) {
  AplRepositories r;
  r.projects = new ProjectRepository(store);
  r.templates = new TemplateRepository(store);
  r.devSpaces = new DevSpaceRepository(store);
  r.pipelines = new PipelineRepository(store);
  r.jobs = new BuildJobRepository(store);
  r.deployments = new DeploymentRepository(store);
  r.bindings = new BindingRepository(store);
  r.generations = new GenerationRepository(store);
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
  BuildJob j;
  j.id = BuildJobId("j");
  j.tenantId = t;
  j.pipelineId = PipelineId("ci");
  j.projectId = ProjectId("shop");
  j.stages = ["build", "test"];
  repos.jobs.save(j);
  assert(repos.jobs.findByReference(t, "pipelineId", "ci").length == 1);
  assert(repos.jobs.findById(t, j.id).stages == ["build", "test"]);
  Project p;
  p.id = ProjectId("shop");
  p.tenantId = t;
  repos.projects.save(p);
  assert(repos.tenants.purgeTenant(t) == 3 && repos.jobs.countAll(t) == 0 && repos.logs.countAll(t) == 0);
}
