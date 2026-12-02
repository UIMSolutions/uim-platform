/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.responsibility.persistence.repositories.repositories;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

mixin(repositoryClass("Workspace", "Workspace", "WorkspaceId", "workspaces"));
mixin(repositoryClass("Cluster", "Cluster", "ClusterId", "clusters"));
mixin(repositoryClass("SqlWarehouse", "SqlWarehouse", "SqlWarehouseId", "warehouses"));
mixin(repositoryClass("Notebook", "Notebook", "NotebookId", "notebooks"));
mixin(repositoryClass("Job", "Job", "JobId", "jobs"));
mixin(repositoryClass("JobRun", "JobRun", "JobRunId", "runs"));
mixin(repositoryClass("DeltaTable", "DeltaTable", "DeltaTableId", "tables"));
mixin(repositoryClass("DataProduct", "DataProduct", "DataProductId", "dataProducts"));
mixin(repositoryClass("MlExperiment", "MlExperiment", "MlExperimentId", "experiments"));
mixin(repositoryClass("MlModel", "MlModel", "MlModelId", "models"));
mixin(repositoryClass("Role", "Role", "RoleId", "roles"));
mixin(repositoryClass("UserAccount", "UserAccount", "UserAccountId", "users"));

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
}

/// All repositories over one document store.
RspRepositories createRepositories(IDocumentStore store) {
  RspRepositories r;
  r.workspaces = new WorkspaceRepository(store);
  r.clusters = new ClusterRepository(store);
  r.warehouses = new SqlWarehouseRepository(store);
  r.notebooks = new NotebookRepository(store);
  r.jobs = new JobRepository(store);
  r.runs = new JobRunRepository(store);
  r.tables = new DeltaTableRepository(store);
  r.dataProducts = new DataProductRepository(store);
  r.experiments = new MlExperimentRepository(store);
  r.models = new MlModelRepository(store);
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
    e.createdAt = at;
    e.eventType = "x";
    e.severity = i == 2 ? LogSeverity.warning : LogSeverity.info;
    repos.logs.save(e);
  }
  assert(repos.logs.countSince(t, 20) == 2 && repos.logs.countSince(t, 0, true) == 1);
  assert(repos.logs.removeBefore(t, 25) == 2 && repos.logs.countAll(t) == 1);
  JobRun x;
  x.id = JobRunId("x");
  x.tenantId = t;
  x.jobId = JobId("nightly");
  repos.runs.save(x);
  assert(repos.runs.findByReference(t, "jobId", "nightly").length == 1);
  assert(repos.runs.removeByReference(t, "jobId", "nightly") == 1 && repos.runs.countAll(t) == 0);
}
