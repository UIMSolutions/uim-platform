/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: a data engineering flow
/// (workspace → cluster → notebook → job → runs), concurrency and retries,
/// compute life cycles, data and ML rules, ownership (Develop / Operate /
/// Manage), the built-in login, the OData engine with scope enforcement,
/// German messages, housekeeping, demo content and every storage backend
/// (MongoDB only with RESPONSIBILITY_TEST_MONGO_URI).
module responsibility_flows;

import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.uuid : randomUUID;
import uim.platform.responsibility;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private RspContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new RspContainer(loadRspConfig(o, "/nonexistent"), storage, clock !is null ? clock : new ManualClock(nowStdTime()));
  c.audit.log = false;
  c.bootstrapTenant("t");
  return c;
}

private TenantId t() {
  return TenantId("t");
}

private Caller as(string user, string[] scopes...) {
  return Caller.withScopes(user, normalizeScopes(scopes));
}

/// Workspace "ws" (running), cluster "etl" (terminated, 2 workers), warehouse
/// "bi" (stopped), notebook "/Repos/etl/ingest".
private void setUp(RspContainer c) {
  auto system = Caller.system;
  WorkspaceInput w;
  w.name = "Workspace";
  w.region = "eu-central-1";
  c.ports.workspaces.create(createCommand(t, system, "ws", w));
  ClusterInput cl;
  cl.workspaceId = "ws";
  cl.name = "ETL";
  cl.autoTerminationMinutes = 30;
  c.ports.clusters.create(createCommand(t, system, "etl", cl));
  WarehouseInput wh;
  wh.workspaceId = "ws";
  wh.name = "BI";
  c.ports.warehouses.create(createCommand(t, system, "bi", wh));
  NotebookInput n;
  n.workspaceId = "ws";
  n.path = "/Repos/etl/ingest";
  n.content = "print(1)";
  c.ports.notebooks.create(createCommand(t, system, "ingest", n));
}

private Job newJob(RspContainer c, Caller caller, string id, string clusterId = "etl", int maxConcurrent = 1,
  int maxRetries = 1) {
  JobInput j;
  j.workspaceId = "ws";
  j.name = id;
  j.notebookPath = "/Repos/etl/ingest";
  j.clusterId = clusterId;
  j.maxConcurrentRuns = maxConcurrent;
  j.maxRetries = maxRetries;
  return c.ports.jobs.create(createCommand(t, caller, id, j));
}

/// The data engineering flow on any storage.
private void platformFlow(RspContainer c) {
  setUp(c);
  auto dev = as("ada", "Develop");
  auto job = newJob(c, dev, "nightly", "etl", 1, 1);
  assert(job.createdBy.value == "ada" && job.taskType == JobTaskType.notebook);

  // running a job starts its terminated cluster
  auto first = c.ports.jobs.run(t, job.id, `{"date": "2026-12-01"}`, dev);
  assert(first.state == RunState.running && first.runNumber == 1 && first.clusterId == "etl");
  assert(c.ports.clusters.get(t, ClusterId("etl"), dev).state == ClusterState.running);
  // one run at a time: the next one waits
  auto second = c.ports.jobs.run(t, job.id, "", dev);
  assert(second.state == RunState.queued && second.runNumber == 2);
  // a finished run frees the slot
  auto system = Caller.system;
  c.ports.runs.setState(t, first.id, "failed", "OutOfMemoryError", system);
  assert(c.ports.runs.get(t, second.id, dev).state == RunState.running);
  c.ports.runs.setState(t, second.id, "succeeded", "", system);
  // repair: a new attempt of the failed run
  auto repair = c.ports.runs.retry(t, first.id, dev);
  assert(repair.attempt == 2 && repair.trigger == RunTrigger.retry && repair.retryOf == first.id.value);
  assert(repair.state == RunState.running && repair.parameters == `{"date": "2026-12-01"}`);
  c.ports.runs.setState(t, repair.id, "failed", "again", system);
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.runs.retry(t, repair.id, dev); }), "retry limit");

  auto s = c.ports.statistics.compute(t);
  assert(s.workspaces == 1 && s.clusters == 1 && s.runningClusters == 1 && s.activeWorkers == 2);
  assert(s.jobs == 1 && s.runs == 3 && s.activeRuns == 0 && s.succeededRunsLast24h == 1 && s.failedRunsLast24h == 2);
  assert(s.notebooks == 1 && s.warehouses == 1 && s.runningWarehouses == 0);
}

unittest {
  platformFlow(newContainer());
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-rsp-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  platformFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  platformFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db")))));
  // a second process (CLI next to the server) sees the data
  auto other = newContainer(createStorage(StorageOptions("database", "", buildPath(dir, "data.db"))));
  assert(other.ports.runs.list(t, Caller.system).length == 3);
  assert(other.ports.notebooks.list(t, Caller.system)[0].content == "print(1)");

  auto mongoUri = () @trusted { return environment.get("RESPONSIBILITY_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_responsibility_test_" ~ randomUUID.toString[0 .. 8];
    platformFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// Compute life cycles and the workspace status.
unittest {
  auto c = newContainer();
  setUp(c);
  auto system = Caller.system;
  auto etl = ClusterId("etl");
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.clusters.restart(t, etl, system); }), "not running");
  c.ports.clusters.start(t, etl, system);
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.clusters.start(t, etl, system); }));
  auto resized = c.ports.clusters.resize(t, etl, 6, system);
  assert(resized.numWorkers == 6 && resized.state == ClusterState.running);
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.clusters.remove(t, etl, system); }), "active");
  c.ports.warehouses.start(t, SqlWarehouseId("bi"), system);
  // autoscaling rules
  ClusterInput bad;
  bad.workspaceId = "ws";
  bad.name = "bad";
  bad.autoscaleEnabled = true;
  bad.autoscaleMinWorkers = 9;
  bad.autoscaleMaxWorkers = 2;
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.clusters.create(createCommand(t, system, "bad", bad)); }));
  // stopping the workspace stops its compute and cancels the runs
  auto job = newJob(c, system, "nightly");
  auto run = c.ports.jobs.run(t, job.id, "", system);
  auto stopped = c.ports.workspaces.setStatus(t, WorkspaceId("ws"), "stopped", system);
  assert(stopped.status == WorkspaceStatus.stopped);
  assert(c.ports.clusters.get(t, etl, system).state == ClusterState.terminated);
  assert(c.ports.warehouses.get(t, SqlWarehouseId("bi"), system).state == WarehouseState.stopped);
  assert(c.ports.runs.get(t, run.id, system).state == RunState.cancelled);
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.clusters.start(t, etl, system); }), "workspace stopped");
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.jobs.run(t, job.id, "", system); }));
  assert(failsWith(RspErrorKind.ruleViolation, () {
      c.ports.workspaces.setStatus(t, WorkspaceId("ws"), "provisioning", system);
    }));
  assert(failsWith(RspErrorKind.invalid, () {
      c.ports.workspaces.update(updateCommand(t, system, "ws", WorkspaceInput("", "", "", "", "", "running"), "status"));
    }), "status only via SetWorkspaceStatus");
  // references block deleting
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.workspaces.remove(t, WorkspaceId("ws"), system); }));
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.clusters.remove(t, etl, system); }), "used by a job");
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.notebooks.remove(t, NotebookId("ingest"), system); }));
  c.ports.jobs.remove(t, job.id, system); // finished runs go with it
  assert(c.ports.runs.list(t, system).length == 0);
  c.ports.clusters.remove(t, etl, system);
}

/// Job, notebook, table, data product and model rules.
unittest {
  auto c = newContainer();
  setUp(c);
  auto system = Caller.system;
  // jobs: task targets, references in the same workspace
  JobInput j;
  j.workspaceId = "ws";
  j.name = "x";
  j.notebookPath = "/Repos/missing";
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.jobs.create(createCommand(t, system, "x", j)); }));
  j.taskType = "sql";
  j.entryPoint = "SELECT 1";
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.jobs.create(createCommand(t, system, "x", j)); }), "warehouse");
  j.warehouseId = "bi";
  j.schedule = "every day";
  assert(failsWith(RspErrorKind.invalid, () { c.ports.jobs.create(createCommand(t, system, "x", j)); }), "cron");
  j.schedule = "0 30 6 * * ?";
  auto sql = c.ports.jobs.create(createCommand(t, system, "sql", j));
  auto run = c.ports.jobs.run(t, sql.id, "", system);
  assert(run.warehouseId == "bi" && c.ports.warehouses.get(t, SqlWarehouseId("bi"), system).state == WarehouseState.running);
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.warehouses.remove(t, SqlWarehouseId("bi"), system); }));
  // paused jobs do not run
  JobInput pause;
  pause.status = "paused";
  c.ports.jobs.update(updateCommand(t, system, "sql", pause, "status"));
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.jobs.run(t, sql.id, "", system); }));
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.jobs.remove(t, sql.id, system); }), "active run");
  // notebooks: unique paths, revisions
  NotebookInput n;
  n.workspaceId = "ws";
  n.path = "/Repos/etl/ingest";
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.notebooks.create(createCommand(t, system, "dup", n)); }));
  NotebookInput source;
  source.content = "print(2)";
  auto changed = c.ports.notebooks.update(updateCommand(t, system, "ingest", source, "content"));
  assert(changed.revision == 2 && changed.name == "ingest");
  // tables: unique three-level names, external locations, immutable names
  TableInput tb;
  tb.workspaceId = "ws";
  tb.schemaName = "sales";
  tb.tableName = "Orders";
  auto orders = c.ports.tables.create(createCommand(t, system, "orders", tb));
  assert(orders.fullName == "main.sales.orders");
  tb.tableName = "orders";
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.tables.create(createCommand(t, system, "orders2", tb)); }));
  tb.tableName = "events";
  tb.tableType = "external";
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.tables.create(createCommand(t, system, "events", tb)); }));
  tb.storageLocation = "s3://lake/events";
  c.ports.tables.create(createCommand(t, system, "events", tb));
  TableInput rename;
  rename.tableName = "renamed";
  assert(failsWith(RspErrorKind.invalid, () {
      c.ports.tables.update(updateCommand(t, system, "orders", rename, "tableName"));
    }));
  // data products: sync needs a running workspace
  DataProductInput d;
  d.workspaceId = "ws";
  d.name = "Sales Orders";
  auto dp = c.ports.dataProducts.create(createCommand(t, system, "sales-orders", d));
  assert(dp.targetSchema == "sales_orders" && dp.status == DataProductStatus.pending);
  auto synced = c.ports.dataProducts.sync(t, dp.id, system);
  assert(synced.status == DataProductStatus.available && synced.syncCount == 1 && synced.lastSyncAt > 0);
  // models: stage order, experiments in use
  ExperimentInput x;
  x.workspaceId = "ws";
  x.name = "/Users/ada/churn";
  c.ports.experiments.create(createCommand(t, system, "churn", x));
  ModelInput m;
  m.workspaceId = "ws";
  m.name = "churn_classifier";
  m.experimentId = "churn";
  auto model = c.ports.models.create(createCommand(t, system, "churn", m));
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.models.transitionStage(t, model.id, "production", system); }));
  c.ports.models.transitionStage(t, model.id, "staging", system);
  c.ports.models.transitionStage(t, model.id, "production", system);
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.models.remove(t, model.id, system); }), "in production");
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.experiments.remove(t, MlExperimentId("churn"), system); }));
  auto v2 = c.ports.models.registerVersion(t, model.id, "runs:/abc/model", system);
  assert(v2.latestVersion == 2 && v2.stage == ModelStage.none_);
  m.name = "churn_classifier";
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.models.create(createCommand(t, system, "dup", m)); }));
}

/// Ownership: Develop acts on the own objects, Operate / Manage on all.
unittest {
  auto c = newContainer();
  setUp(c);
  auto ada = as("ada", "Develop");
  auto bob = as("bob", "Develop");
  auto op = as("olga", "Operate");
  auto mgr = as("max", "Manage");
  auto viewer = as("vic", "Read");
  auto job = newJob(c, ada, "ada-job");
  assert(failsWith(RspErrorKind.forbidden, () { newJob(c, viewer, "vic-job"); }));
  assert(failsWith(RspErrorKind.forbidden, () { c.ports.jobs.run(t, job.id, "", bob); }));
  assert(failsWith(RspErrorKind.forbidden, () { c.ports.jobs.remove(t, job.id, bob); }));
  auto run = c.ports.jobs.run(t, job.id, "", op); // Operate runs every job
  assert(failsWith(RspErrorKind.forbidden, () { c.ports.runs.cancel(t, run.id, bob); }));
  assert(failsWith(RspErrorKind.forbidden, () { c.ports.runs.setState(t, run.id, "succeeded", "", ada); }));
  c.ports.runs.setState(t, run.id, "succeeded", "", op);
  assert(failsWith(RspErrorKind.forbidden, () { c.ports.runs.remove(t, run.id, op); }), "Manage");
  c.ports.runs.remove(t, run.id, mgr);
  // clusters: maintained by Manage, started by their owner or Operate
  assert(failsWith(RspErrorKind.forbidden, () { c.ports.clusters.terminate(t, ClusterId("etl"), ada); }), "not the owner");
  c.ports.clusters.restart(t, ClusterId("etl"), op); // the job run started it
  ClusterInput cl;
  cl.workspaceId = "ws";
  cl.name = "mine";
  assert(failsWith(RspErrorKind.forbidden, () { c.ports.clusters.create(createCommand(t, op, "mine", cl)); }));
  assert(failsWith(RspErrorKind.forbidden, () { c.ports.warehouses.start(t, SqlWarehouseId("bi"), ada); }));
  // models: production needs Operate
  ModelInput m;
  m.workspaceId = "ws";
  m.name = "m";
  auto model = c.ports.models.create(createCommand(t, ada, "m", m));
  c.ports.models.transitionStage(t, model.id, "staging", ada);
  assert(failsWith(RspErrorKind.forbidden, () { c.ports.models.transitionStage(t, model.id, "production", ada); }));
  c.ports.models.transitionStage(t, model.id, "production", op);
  // Manage changes everybody's objects
  JobInput rename;
  rename.name = "renamed";
  assert(c.ports.jobs.update(updateCommand(t, mgr, "ada-job", rename, "name")).name == "renamed");
}

/// The built-in login: users, roles, tokens, locks and the last administrator.
unittest {
  auto c = newContainer();
  assert(c.ports.users.ensureAdministrator(t, "admin", "admin password 1"));
  assert(!c.ports.users.ensureAdministrator(t, "admin2", "admin password 2"), "only once");
  CreateUserRequest r;
  r.tenantId = t;
  r.actor = UserId("admin");
  r.id = "olga";
  r.password = "operator password";
  r.roles = ["Operator"];
  c.ports.users.createUser(r);
  r.id = "dev";
  r.password = "developer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Developer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(RspErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "olga";
  login.password = "operator password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Develop", "Operate"]);
  Json claims;
  assert((cast(Hs256TokenVerifier) c.security.verifier).verify(ok.token.accessToken, claims));
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "olga" && ctx.hasScope("Operate"));

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(RspErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "operator password";
  assert(failsWith(RspErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  c.ports.users.unlockUser(t, UserAccountId("olga"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("olga");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("Operator"), Caller.system); }));
  assert(c.audit.types.canFind("login.locked") && c.audit.types.canFind("user.unlocked"));
}

/// The OData engine with scope enforcement and German messages.
unittest {
  auto c = newContainer();
  c.engine.enforceScopes = true;
  setUp(c);
  RequestContext viewer;
  viewer.tenantId = "t";
  viewer.userId = "vic";
  viewer.scopes = ["Read"];
  viewer.authenticated = true;

  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  auto jobPayload = Json(["id": Json("j1"), "workspaceId": Json("ws"), "name": Json("J1"),
      "notebookPath": Json("/Repos/etl/ingest"), "clusterId": Json("etl")]);
  assert(status(() { c.engine.create(viewer, "Jobs", jobPayload); }) == 403);
  RequestContext dev = viewer;
  dev.userId = "ada";
  dev.scopes = ["Read", "Develop"];
  auto row = c.engine.create(dev, "Jobs", jobPayload);
  assert(row["clusterName"].get!string == "ETL" && row["workspaceName"].get!string == "Workspace");
  auto run = c.engine.invoke(dev, "RunJob", Json(["id": Json("j1")]));
  assert(run["state"].get!string == "running" && run["jobName"].get!string == "J1" && run["active"].get!bool);
  auto jobs = c.engine.query(viewer, "Jobs", ["$filter": "taskType eq 'notebook'"]);
  assert(jobs.total == 1 && jobs.rows[0]["activeRunCount"].get!long == 1 && jobs.rows[0]["lastRunState"].get!string == "running");
  assert(status(() { c.engine.create(dev, "Clusters", Json(["workspaceId": Json("ws"), "name": Json("C")])); }) == 403);
  assert(status(() { c.engine.invoke(dev, "StartWarehouse", Json(["id": Json("bi")])); }) == 403);
  assert(status(() { c.engine.query(dev, "Users", null); }) == 403);
  // immutable properties are ignored on PATCH (OData engine), the rest applies
  auto patched = c.engine.update(dev, "Jobs", "j1", Json(["workspaceId": Json("other"), "maxRetries": Json(2)]));
  assert(patched["workspaceId"].get!string == "ws" && patched["maxRetries"].get!long == 2);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["runningClusters"].get!long == 1 && stats["activeRuns"].get!long == 1);

  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(viewer, "Jobs", jobPayload);
    assert(false);
  } catch (EntitySetException e)
    assert(e.msg == "Fehlende Berechtigung (Scope) 'Develop'", e.msg);
  try {
    c.engine.read(viewer, "Clusters", "nope");
    assert(false);
  } catch (EntitySetException e)
    assert(e.status == 404 && e.msg == "Cluster 'nope' wurde nicht gefunden", e.msg);
  try {
    c.engine.invoke(dev, "RetryRun", Json(["id": run["id"]]));
    assert(false);
  } catch (EntitySetException e)
    assert(e.status == 422 && e.msg.startsWith("Nur fehlgeschlagene oder abgelaufene Läufe"), e.msg);
}

/// Housekeeping: run timeouts and retention, idle clusters and SQL warehouses.
unittest {
  auto clock = new ManualClock(nowStdTime());
  auto c = newContainer(StorageSetup.init, clock);
  setUp(c);
  auto system = Caller.system;
  JobInput j;
  j.workspaceId = "ws";
  j.name = "slow";
  j.notebookPath = "/Repos/etl/ingest";
  j.timeoutSeconds = 60;
  auto slow = c.ports.jobs.create(createCommand(t, system, "slow", j));
  auto running = c.ports.jobs.run(t, slow.id, "", system);
  auto queued = c.ports.jobs.run(t, slow.id, "", system);
  assert(queued.state == RunState.queued);
  c.ports.clusters.start(t, ClusterId("etl"), system); // autoTermination 30 min
  c.ports.warehouses.start(t, SqlWarehouseId("bi"), system); // autoStop 45 min

  clock.advance(120);
  auto r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.timedOutRuns == 1 && r.terminatedClusters == 0 && r.stoppedWarehouses == 0, resultRow(r).toString);
  assert(c.ports.runs.get(t, running.id, system).state == RunState.timedOut);
  assert(c.ports.runs.get(t, queued.id, system).state == RunState.running, "the queued run got the slot");

  clock.advance(60 * 60);
  r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.timedOutRuns == 1 && r.terminatedClusters == 1 && r.stoppedWarehouses == 1, resultRow(r).toString);
  assert(c.ports.clusters.get(t, ClusterId("etl"), system).state == ClusterState.terminated);

  clock.advance(31 * 86_400);
  r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.runs == 2 && c.ports.runs.list(t, system).length == 0, resultRow(r).toString);
}

/// Demo content and the capabilities.
unittest {
  auto c = newContainer();
  auto r = seedDemoData(c.ports, t, UserId("admin"));
  assert(r.workspaces == 2 && r.clusters == 4 && r.warehouses == 2 && r.notebooks == 3 && r.jobs == 3);
  assert(r.tables == 4 && r.dataProducts == 3 && r.experiments == 1 && r.models == 2);
  assert(failsWith(RspErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("admin")); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.runningWorkspaces == 1 && s.runningClusters == 2 && s.runningWarehouses == 1 && s.productionModels == 1, statisticsRow(s).toString);
  assert(s.activeRuns == 2 && s.succeededRunsLast24h == 2 && s.failedRunsLast24h == 1 && s.pausedJobs == 1);
  assert(s.availableDataProducts == 2 && s.tables == 4, statisticsRow(s).toString);
  auto caps = capabilitiesJson("memory", "jwt", RspPolicy.init);
  assert(caps["taskTypes"].length == 5 && caps["builtInRoles"].length == 5);
}
