/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.responsibility.presentation.cli.commands;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-responsibility-cli";

CliApplication buildRspCli(RspContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Responsibility platform administration: workspaces, clusters, SQL warehouses, notebooks, jobs and runs, tables, data products, experiments, models, users, roles and the audit log",
    output);
  app.defaultTenant = config.defaultTenant;
  app.defaultUser = "cli";
  app.globalOption("tenant", "<id>", "tenant to operate on (default: " ~ app.defaultTenant ~ ")");
  app.globalOption("user", "<id>", "user recorded as actor (default: cli)");
  app.globalOption("lang", "en|de", "language of the messages (default: " ~ config.defaultLanguage ~ ")");
  app.globalOption("storage", "memory|file|sqlite|mongodb", "storage backend (default: " ~ config.storage.kind ~ ")");
  app.globalOption("data-file", "<path>", "JSON snapshot shared with server and GUI (implies --storage=file)");
  app.globalOption("database-file", "<path>", "SQLite database shared with server and GUI (implies --storage=sqlite)");
  app.globalOption("mongo-uri", "<uri>", "MongoDB connection (implies --storage=mongodb)");
  app.globalOption("config-dir", "<dir>", "directory with default.json (default: config)");
  registerEntityCommands(app, engine);

  int show(CliContext c, Json row) {
    return c.emit(row, TextTable.keyValue(row, row.get!(Json[string]).keys.sort.array));
  }

  int listOf(CliContext c, string set, string[string] options, string[] columns) {
    auto page = engine.query(c.request, set, options);
    return c.emit(Json(page.rows), TextTable.fromRows(page.rows, columns));
  }

  string eq(string attribute, string value) {
    return attribute ~ " eq '" ~ value.replace("'", "''") ~ "'";
  }

  Json invoke(CliContext c, string action, Json parameters) {
    return translated!Json(() => engine.invoke(c.request, action, parameters));
  }

  /// Filters of the --workspace / --state options.
  string[string] filtered(CliContext c, string[string] options, string[] names...) {
    string[] filters;
    foreach (n; names)
      if (c.args.has(n))
        filters ~= eq(n == "workspace" ? "workspaceId" : n == "job" ? "jobId" : n, c.args.opt(n));
    if (filters.length)
      options["$filter"] = filters.join(" and ");
    return options;
  }

  int clusterDone(CliContext c, Json r) {
    return c.done(r, format("cluster '%s' is %s (%s workers)", r["id"].get!string, r["state"].get!string,
      r["workersText"].get!string));
  }

  int runDone(CliContext c, Json r) {
    return c.done(r, format("run '%s' (#%d of job '%s', attempt %d) is %s", r["id"].get!string, r["runNumber"].get!long,
      r["jobId"].get!string, r["attempt"].get!long, r["state"].get!string));
  }

  app.command("stats", "", "Show the statistics of the tenant", (CliContext c) {
    auto row = engine.read(c.request, "Statistics", "");
    auto set = engine.model.find("Statistics");
    return c.emit(row, TextTable.keyValue(row, set.propertyNames, (string n) => set.labelOf(n)));
  }, []);
  app.command("seed", "", "Create the demo content in an empty tenant", (CliContext c) {
    auto r = invoke(c, "SeedDemoData", Json.emptyObject);
    return c.done(r, format("Seeded tenant '%s': %d workspaces, %d clusters, %d SQL warehouses, %d notebooks, %d jobs, %d runs, %d tables, %d data products, %d models",
      c.request.tenantId, r["workspaces"].get!long, r["clusters"].get!long, r["warehouses"].get!long,
      r["notebooks"].get!long, r["jobs"].get!long, r["runs"].get!long, r["tables"].get!long,
      r["dataProducts"].get!long, r["models"].get!long));
  }, []);
  app.command("workspaces", "[--status=<status>]", "List the workspaces", (CliContext c) =>
    listOf(c, "Workspaces", filtered(c, ["$orderby": "name"], "status"), [
      "id", "name", "status", "cloudProvider", "region", "tier", "runningClusterCount", "jobCount"
    ]), ["status"]);
  app.command("workspace-status", "<workspace> <running|stopped|failed|provisioning>",
    "Set the status of a workspace (stopping terminates its compute)", (CliContext c) {
    auto r = invoke(c, "SetWorkspaceStatus", Json(["id": Json(c.operand(0, "workspace")), "status": Json(c.operand(1, "status"))]));
    return c.done(r, format("workspace '%s' is %s", r["id"].get!string, r["status"].get!string));
  }, []);
  app.command("clusters", "[--workspace=<id>] [--state=<state>]", "List the clusters", (CliContext c) =>
    listOf(c, "Clusters", filtered(c, ["$orderby": "name"], "workspace", "state"), [
      "id", "name", "workspaceId", "state", "clusterType", "workersText", "sparkVersion", "jobCount"
    ]), ["workspace", "state"]);
  foreach (verb, action; ["start": "StartCluster", "terminate": "TerminateCluster", "restart": "RestartCluster"]) {
    auto a = action;
    app.command("cluster-" ~ verb, "<cluster>", a == "StartCluster" ? "Start a terminated cluster"
      : a == "TerminateCluster" ? "Terminate a cluster" : "Restart a running cluster", (CliContext c) =>
      clusterDone(c, invoke(c, a, Json(["id": Json(c.operand(0, "cluster"))]))), []);
  }
  app.command("cluster-resize", "<cluster> <workers>", "Resize a cluster (fixed number of workers)", (CliContext c) @trusted =>
    clusterDone(c, invoke(c, "ResizeCluster", Json(["id": Json(c.operand(0, "cluster")),
      "numWorkers": Json(c.operand(1, "workers").to!long)]))), []);
  app.command("warehouses", "[--workspace=<id>]", "List the SQL warehouses", (CliContext c) =>
    listOf(c, "Warehouses", filtered(c, ["$orderby": "name"], "workspace", "state"), [
      "id", "name", "workspaceId", "state", "warehouseType", "size", "maxClusters", "autoStopMinutes"
    ]), ["workspace", "state"]);
  foreach (verb, action; ["start": "StartWarehouse", "stop": "StopWarehouse"]) {
    auto a = action;
    app.command("warehouse-" ~ verb, "<warehouse>", (a == "StartWarehouse" ? "Start" : "Stop") ~ " a SQL warehouse",
      (CliContext c) {
      auto r = invoke(c, a, Json(["id": Json(c.operand(0, "warehouse"))]));
      return c.done(r, format("SQL warehouse '%s' is %s", r["id"].get!string, r["state"].get!string));
    }, []);
  }
  app.command("notebooks", "[--workspace=<id>]", "List the notebooks", (CliContext c) =>
    listOf(c, "Notebooks", filtered(c, ["$orderby": "path"], "workspace", "language"), [
      "id", "path", "language", "workspaceId", "revision", "sizeBytes", "createdBy"
    ]), ["workspace", "language"]);
  app.command("import-notebook", "<file> <path> --workspace=<id> [--language=<python|scala|r|sql>]",
    "Import a source file as notebook (language from the file extension)", (CliContext c) @trusted {
    import std.file : readText;
    import std.path : extension;

    auto file = c.operand(0, "file");
    auto ext = extension(file).toLower;
    auto language = c.args.opt("language", ext == ".sql" ? "sql" : ext == ".scala" ? "scala" : ext == ".r" ? "r" : "python");
    auto p = Json.emptyObject;
    p["workspaceId"] = c.args.opt("workspace", "");
    p["path"] = c.operand(1, "path");
    p["language"] = language;
    p["content"] = readText(file);
    auto r = translated!Json(() => engine.create(c.request, "Notebooks", p));
    return c.done(r, format("notebook '%s' (%s) imported as '%s'", r["path"].get!string, r["language"].get!string,
      r["id"].get!string));
  }, ["workspace", "language"]);
  app.command("jobs", "[--workspace=<id>] [--status=<active|paused>]", "List the jobs", (CliContext c) =>
    listOf(c, "Jobs", filtered(c, ["$orderby": "name"], "workspace", "status"), [
      "id", "name", "status", "taskType", "schedule", "lastRunState", "activeRunCount", "runCount"
    ]), ["workspace", "status"]);
  app.command("run", "<job> [--parameters=<json>]", "Run a job now", (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "job"))]);
    if (c.args.has("parameters"))
      p["parameters"] = c.args.opt("parameters");
    return runDone(c, invoke(c, "RunJob", p));
  }, ["parameters"]);
  app.command("runs", "[--job=<id>] [--state=<state>] [--top=<n>]", "List job runs (newest first)", (CliContext c) =>
    listOf(c, "Runs", filtered(c, ["$orderby": "createdAt desc", "$top": c.args.opt("top", "50")], "job", "state"), [
      "id", "jobId", "runNumber", "state", "trigger", "attempt", "durationSeconds", "createdBy", "stateMessage"
    ]), ["job", "state", "top"]);
  app.command("cancel", "<run>", "Cancel a queued or running run", (CliContext c) =>
    runDone(c, invoke(c, "CancelRun", Json(["id": Json(c.operand(0, "run"))]))), []);
  app.command("retry", "<run>", "Repair a failed or timed-out run (a new attempt)", (CliContext c) =>
    runDone(c, invoke(c, "RetryRun", Json(["id": Json(c.operand(0, "run"))]))), []);
  app.command("run-state", "<run> <running|succeeded|failed|timedOut|skipped> [--message=<text>]",
    "Report the state of a run (like an executor)", (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "run")), "state": Json(c.operand(1, "state"))]);
    if (c.args.has("message"))
      p["message"] = c.args.opt("message");
    return runDone(c, invoke(c, "SetRunState", p));
  }, ["message"]);
  app.command("tables", "[--workspace=<id>] [--catalog=<name>]", "List the Unity Catalog tables", (CliContext c) {
    auto options = filtered(c, ["$orderby": "fullName"], "workspace");
    if (c.args.has("catalog"))
      options["$filter"] = ("$filter" in options ? options["$filter"] ~ " and " : "") ~ eq("catalogName", c.args.opt("catalog"));
    return listOf(c, "Tables", options, ["id", "fullName", "tableType", "format", "workspaceId", "createdBy"]);
  }, ["workspace", "catalog"]);
  app.command("data-products", "", "List the SAP BDC data products", (CliContext c) =>
    listOf(c, "DataProducts", ["$orderby": "name"], ["id", "name", "provider", "status", "version", "target", "lastSyncAt"]), []);
  app.command("sync", "<data product>", "Synchronize a data product into its target schema", (CliContext c) {
    auto r = invoke(c, "SyncDataProduct", Json(["id": Json(c.operand(0, "data product"))]));
    return c.done(r, format("data product '%s' is %s (%s)", r["id"].get!string, r["status"].get!string,
      r["target"].get!string));
  }, []);
  app.command("models", "[--stage=<stage>]", "List the registered models", (CliContext c) =>
    listOf(c, "Models", filtered(c, ["$orderby": "name"], "stage"), [
      "id", "name", "stage", "latestVersion", "experimentName", "workspaceId", "createdBy"
    ]), ["stage"]);
  app.command("stage", "<model> <none|staging|production|archived>", "Move a model to a stage", (CliContext c) {
    auto r = invoke(c, "TransitionModelStage", Json(["id": Json(c.operand(0, "model")), "stage": Json(c.operand(1, "stage"))]));
    return c.done(r, format("model '%s' version %d is in stage %s", r["id"].get!string, r["latestVersion"].get!long,
      r["stage"].get!string));
  }, []);
  app.command("housekeeping", "", "Purge old log entries and runs, time out runs, stop idle compute", (CliContext c) =>
    show(c, invoke(c, "RunHousekeeping", Json.emptyObject)), []);
  app.command("logs", "[--severity=<info|warning|error>] [--category=<category>] [--top=<n>]",
    "Show the audit log (newest first)", (CliContext c) =>
    listOf(c, "LogEntries", filtered(c, ["$orderby": "createdAt desc", "$top": c.args.opt("top", "30")], "severity",
      "category"), ["createdAt", "severity", "category", "eventType", "actor", "message"]), ["severity", "category", "top"]);
  app.command("purge-logs", "", "Remove audit log entries beyond the retention", (CliContext c) =>
    show(c, invoke(c, "PurgeLogs", Json.emptyObject)), []);
  app.command("capabilities", "", "Show what the service supports", (CliContext c) {
    c.print(capabilitiesJson(config.storage.kind, container.security.mode, config.policy).toPrettyString ~ "\n");
    return 0;
  }, []);
  app.command("token", "<user>", "Issue an access token for a user (authMode jwt, configured jwtSecret)", (CliContext c) {
    auto t = translated!IssuedToken(() => container.ports.users.issueToken(TenantId(c.request.tenantId),
      UserAccountId(c.operand(0, "user"))));
    if (container.security.generatedSecret)
      c.print("warning: no jwtSecret configured — this token is only valid for this process\n");
    auto row = Json(["access_token": Json(t.accessToken), "token_type": Json(t.tokenType), "expires_in": Json(t.expiresIn)]);
    return c.done(row, t.accessToken);
  }, []);
  app.command("passwd", "<user> <new password>", "Set the password of a user (unlocks the account)", (CliContext c) {
    UpdateUserRequest r;
    r.tenantId = TenantId(c.request.tenantId);
    r.actor = UserId("cli");
    r.id = c.operand(0, "user");
    r.password = c.operand(1, "new password");
    auto u = translated!UserAccount(() => container.ports.users.updateUser(r));
    return c.done(Json(["id": Json(u.id.value)]), "Password of '" ~ u.id.value ~ "' changed");
  }, []);
  app.command("unlock", "<user>", "Unlock a user account", (CliContext c) =>
    show(c, invoke(c, "UnlockUser", Json(["id": Json(c.operand(0, "user"))]))), []);
  app.command("config", "", "Show the effective configuration (secrets masked)", (CliContext c) {
    c.print(config.toMaskedJson().toPrettyString ~ "\n");
    return 0;
  }, []);
  return app;
}

/// Configuration overrides from the bootstrap options.
Json[string] cliOverrides(CliArgs a) {
  Json[string] o;
  if (a.has("data-file")) {
    o["storage"] = "file";
    o["dataFile"] = a.opt("data-file");
  }
  if (a.has("database-file")) {
    o["storage"] = "sqlite";
    o["databaseFile"] = a.opt("database-file");
  }
  if (a.has("mongo-uri")) {
    o["storage"] = "mongodb";
    o["mongoUri"] = a.opt("mongo-uri");
  }
  if (a.has("storage"))
    o["storage"] = a.opt("storage");
  if (a.has("lang"))
    o["defaultLanguage"] = normalizeLanguage(a.opt("lang"), "en");
  return o;
}
