/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.automation_pilot.presentation.cli.commands;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-automation-pilot-cli";

CliApplication buildAplCli(AplContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Automation Pilot: projects, templates, dev spaces, pipelines, build jobs, deployments, Joule, tenants, users, roles and the audit log",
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

  /// Filters of the --status / --action / --severity / … options.
  enum string[string] filterAttributes = ["project": "projectId", "pipeline": "pipelineId"];
  string[string] filtered(CliContext c, string[string] options, string[] names...) {
    string[] filters;
    foreach (n; names)
      if (c.args.has(n))
        filters ~= ["true", "false"].canFind(c.args.opt(n)) ? filterAttributes.get(n, n) ~ " eq " ~ c.args.opt(n)
          : eq(filterAttributes.get(n, n), c.args.opt(n));
    if (filters.length)
      options["$filter"] = filters.join(" and ");
    return options;
  }

  app.command("stats", "", "Show the statistics of the tenant", (CliContext c) {
    auto row = engine.read(c.request, "Statistics", "");
    auto set = engine.model.find("Statistics");
    return c.emit(row, TextTable.keyValue(row, set.propertyNames, (string n) => set.labelOf(n)));
  }, []);

  app.command("seed", "", "Create the demo content in an empty tenant", (CliContext c) {
    auto r = invoke(c, "SeedDemoData", Json.emptyObject);
    return c.done(r, format("Seeded tenant '%s': %d templates, %d projects, %d pipelines, %d jobs, %d deployments, %d dev spaces",
      c.request.tenantId, r["templates"].get!long, r["projects"].get!long, r["pipelines"].get!long,
      r["jobs"].get!long, r["deployments"].get!long, r["devSpaces"].get!long));
  }, []);

  // ── development ─────────────────────────────────────────────────────────
  app.command("projects", "[--status=<active|archived>] [--techStack=<stack>]", "List the projects",
    (CliContext c) => listOf(c, "Projects", filtered(c, ["$orderby": "name"], "status", "techStack"), [
      "id", "name", "techStack", "version", "owner", "status", "lastJobStatus", "productionVersion"
    ]), ["status", "techStack"]);
  app.command("templates", "", "List the project templates", (CliContext c) => listOf(c, "Templates", [
      "$orderby": "name"
    ], ["id", "name", "projectType", "techStack", "version", "builtIn", "deprecated", "projectCount"]), []);
  app.command("load-catalog", "", "Add the templates of the built-in catalog", (CliContext c) {
    auto r = invoke(c, "LoadTemplateCatalog", Json.emptyObject);
    return c.done(r, format("%d templates added", r["templates"].get!long));
  }, []);
  app.command("devspaces", "[--project=<id>] [--status=<status>]", "List the dev spaces", (CliContext c) =>
    listOf(c, "DevSpaces", filtered(c, ["$orderby": "name"], "project", "status"), [
      "id", "name", "projectName", "owner", "kind", "size", "status", "lastStartedAt"
    ]), ["project", "status"]);

  /// "<command> <dev space>" → StartDevSpace / StopDevSpace.
  void devSpaceCommand(string command, string action, string description) {
    app.command(command, "<dev space>", description, (CliContext c) {
      auto r = invoke(c, action, Json(["id": Json(c.operand(0, "dev space"))]));
      return c.done(r, format("dev space %s is %s", r["name"].get!string, r["status"].get!string));
    }, []);
  }

  devSpaceCommand("start", "StartDevSpace", "Start a dev space");
  devSpaceCommand("stop", "StopDevSpace", "Stop a dev space");

  // ── delivery ────────────────────────────────────────────────────────────
  app.command("pipelines", "[--project=<id>]", "List the CI/CD pipelines", (CliContext c) =>
    listOf(c, "Pipelines", filtered(c, ["$orderby": "projectName,name"], "project"), [
      "id", "projectName", "name", "trigger", "platform", "landscape", "active", "runs", "lastJobStatus"
    ]), ["project"]);
  app.command("run", "<pipeline> [--commit=<sha>]", "Run a pipeline", (CliContext c) {
    auto r = invoke(c, "RunPipeline", Json(["pipelineId": Json(c.operand(0, "pipeline")),
        "commitId": Json(c.args.opt("commit", ""))]));
    return c.done(r, format("%s started (%s)", r["title"].get!string, r["id"].get!string));
  }, ["commit"]);
  app.command("jobs", "[--project=<id>] [--pipeline=<id>] [--status=<status>] [--top=<n>]",
    "Show the build jobs (newest first)", (CliContext c) => listOf(c, "BuildJobs", filtered(c, [
      "$orderby": "startedAt desc", "$top": c.args.opt("top", "20")
    ], "project", "pipeline", "status"), [
      "id", "title", "trigger", "status", "currentStage", "progress", "version", "durationSeconds"
    ]), ["project", "pipeline", "status", "top"]);
  app.command("report", "<job> <passed|failed> [--message=<text>]", "Report the outcome of the current stage",
    (CliContext c) {
    auto r = invoke(c, "ReportStage", Json(["id": Json(c.operand(0, "job")), "outcome": Json(c.operand(1,
      "outcome")), "message": Json(c.args.opt("message", ""))]));
    return c.done(r, format("%s is %s (%s, %d%%)", r["title"].get!string, r["status"].get!string,
      r["currentStage"].get!string, r["progress"].get!long));
  }, ["message"]);
  app.command("cancel", "<job> [--message=<text>]", "Cancel a running build job", (CliContext c) =>
    show(c, invoke(c, "CancelJob", Json(["id": Json(c.operand(0, "job")), "message": Json(c.args.opt("message", ""))]))),
    ["message"]);
  app.command("deploy", "<job> [--platform=<platform>] [--landscape=<landscape>] [--note=<text>]",
    "Deploy a succeeded build (production waits for a second approver)", (CliContext c) {
    auto p = Json(["jobId": Json(c.operand(0, "job")), "note": Json(c.args.opt("note", ""))]);
    foreach (n; ["platform", "landscape"])
      if (c.args.has(n))
        p[n] = c.args.opt(n);
    auto r = invoke(c, "DeployBuild", p);
    return c.done(r, format("%s %s to %s/%s is %s", r["projectName"].get!string, r["version"].get!string,
      r["platform"].get!string, r["landscape"].get!string, r["status"].get!string));
  }, ["platform", "landscape", "note"]);
  app.command("deployments", "[--project=<id>] [--status=<status>]", "List the deployments (newest first)",
    (CliContext c) => listOf(c, "Deployments", filtered(c, ["$orderby": "createdAt desc"], "project", "status"), [
      "id", "projectName", "version", "platform", "landscape", "status", "requestedBy", "decidedBy"
    ]), ["project", "status"]);

  /// "<command> <deployment>" → DecideDeployment with a fixed decision.
  void decisionCommand(string command, string decision, string description) {
    app.command(command, "<deployment> [--note=<text>]", description, (CliContext c) {
      auto r = invoke(c, "DecideDeployment", Json(["id": Json(c.operand(0, "deployment")), "decision": Json(decision),
          "note": Json(c.args.opt("note", ""))]));
      return c.done(r, format("deployment %s of %s %s is %s", r["id"].get!string, r["projectName"].get!string,
        r["version"].get!string, r["status"].get!string));
    }, ["note"]);
  }

  decisionCommand("approve", "approve", "Approve a pending production deployment (four eyes)");
  decisionCommand("reject", "reject", "Reject a pending production deployment");
  app.command("rollback", "<deployment> [--note=<text>]", "Re-activate the previous deployment of the target",
    (CliContext c) => show(c, invoke(c, "RollbackDeployment", Json(["id": Json(c.operand(0, "deployment")),
      "note": Json(c.args.opt("note", ""))]))), ["note"]);

  // ── Joule ───────────────────────────────────────────────────────────────
  app.command("generate", "<project> <data-model|service|ui|test> <prompt>",
    "Let Joule generate a CAP artifact from a prompt", (CliContext c) {
    auto row = translated!Json(() => engine.create(c.request, "Generations", Json(["projectId": Json(c.operand(0, "project")),
        "generationType": Json(c.operand(1, "type")), "prompt": Json(c.operand(2, "prompt"))])));
    if (row["status"].get!string == "failed")
      return c.done(row, row["result"].get!string);
    c.print(row["artifact"].get!string ~ "\n");
    return c.done(row, format("generation %s: %s", row["id"].get!string, row["result"].get!string));
  }, []);

  // ── tenants ─────────────────────────────────────────────────────────────
  app.command("tenants", "", "List the tenants (provider tenant only)", (CliContext c) => listOf(c, "Tenants", [
      "$orderby": "id"
    ], ["id", "name", "plan", "status", "projects", "projectQuota", "devSpaces", "users"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (failed builds, pending releases, idle dev spaces, quotas)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search projects, templates, pipelines, jobs, deployments, dev spaces, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "Time out hung jobs, stop idle dev spaces, run due pipelines, purge old log entries",
    (CliContext c) => show(c, invoke(c, "RunHousekeeping", Json.emptyObject)), []);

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
