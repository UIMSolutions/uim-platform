/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the print and administration commands. Messages in English
/// or German (--lang=de, or LANG=de_DE…).
module uim.platform.print.presentation.cli.commands;

import uim.platform.print;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-print-cli";

CliApplication buildPrtCli(PrtContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Print Service administration: queues, printers, print clients, documents, print tasks, users, roles and the audit log",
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

  int taskDone(CliContext c, Json r) {
    return c.done(r, format("print task '%s' (%s) is %s", r["id"].get!string, r["jobName"].get!string,
      r["status"].get!string));
  }

  app.command("stats", "", "Show the statistics of the tenant", (CliContext c) {
    auto row = engine.read(c.request, "Statistics", "");
    auto set = engine.model.find("Statistics");
    return c.emit(row, TextTable.keyValue(row, set.propertyNames, (string n) => set.labelOf(n)));
  }, []);
  app.command("seed", "", "Create the demo content in an empty tenant", (CliContext c) {
    auto r = invoke(c, "SeedDemoData", Json.emptyObject);
    return c.done(r, format("Seeded tenant '%s': %d queues, %d printers, %d print clients, %d documents, %d tasks",
      c.request.tenantId, r["queues"].get!long, r["printers"].get!long, r["clients"].get!long,
      r["documents"].get!long, r["tasks"].get!long));
  }, []);
  app.command("queues", "[--status=<active|paused|inactive>]", "List the print queues", (CliContext c) {
    string[string] options = ["$orderby": "name"];
    if (c.args.has("status"))
      options["$filter"] = eq("status", c.args.opt("status"));
    return listOf(c, "Queues", options, ["id", "name", "status", "printerName", "isDefault", "pendingTaskCount",
      "openTaskCount"]);
  }, ["status"]);
  app.command("printers", "", "List the printers", (CliContext c) => listOf(c, "Printers", ["$orderby": "name"], [
      "id", "name", "status", "protocol", "uri", "clientName", "queueCount"
    ]), []);
  app.command("clients", "", "List the print clients", (CliContext c) => listOf(c, "Clients", ["$orderby": "name"], [
      "id", "name", "status", "online", "hostName", "lastSeenAt", "hasToken", "printerCount"
    ]), []);
  app.command("tasks", "[--status=<status>] [--queue=<id>] [--top=<n>]", "List print tasks (newest first)",
    (CliContext c) {
    string[string] options = ["$orderby": "createdAt desc", "$top": c.args.opt("top", "50")];
    string[] filters;
    if (c.args.has("status"))
      filters ~= eq("status", c.args.opt("status"));
    if (c.args.has("queue"))
      filters ~= eq("queueId", c.args.opt("queue"));
    if (filters.length)
      options["$filter"] = filters.join(" and ");
    return listOf(c, "Tasks", options, ["id", "jobName", "queueId", "status", "copies", "priority", "createdBy",
      "errorMessage"]);
  }, ["status", "queue", "top"]);
  app.command("print", "<file> [--queue=<id>] [--copies=<n>] [--color] [--duplex] [--priority=<1-9>] [--name=<job>]",
    "Upload a file and submit a print task (default queue if --queue is missing)", (CliContext c) @trusted {
    import std.base64 : Base64;
    import std.file : read;
    import std.path : baseName;

    auto path = c.operand(0, "file");
    auto bytes = cast(ubyte[]) read(path);
    auto p = Json.emptyObject;
    p["fileName"] = baseName(path);
    p["content"] = Base64.encode(bytes).idup;
    p["senderApplication"] = cliProgram;
    if (c.args.has("queue"))
      p["queueId"] = c.args.opt("queue");
    if (c.args.has("name"))
      p["jobName"] = c.args.opt("name");
    p["copies"] = c.args.intOpt("copies", 1);
    p["priority"] = c.args.intOpt("priority", 5);
    p["colorPrint"] = c.args.has("color");
    p["duplexPrint"] = c.args.has("duplex");
    return taskDone(c, invoke(c, "SubmitPrintJob", p));
  }, ["queue", "copies", "color", "duplex", "priority", "name"]);
  app.command("cancel", "<task>", "Cancel a print task", (CliContext c) =>
    taskDone(c, invoke(c, "CancelTask", Json(["id": Json(c.operand(0, "task"))]))), []);
  app.command("retry", "<task>", "Put a failed print task back into its queue", (CliContext c) =>
    taskDone(c, invoke(c, "RetryTask", Json(["id": Json(c.operand(0, "task"))]))), []);
  app.command("set-status", "<task> <status> [--message=<text>]", "Set the status of a print task", (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "task")), "status": Json(c.operand(1, "status"))]);
    if (c.args.has("message"))
      p["errorMessage"] = c.args.opt("message");
    return taskDone(c, invoke(c, "SetTaskStatus", p));
  }, ["message"]);
  foreach (verb, status; ["pause": "paused", "resume": "active", "deactivate": "inactive"]) {
    auto s = status;
    app.command(verb, "<queue>", "Set a print queue " ~ s, (CliContext c) {
      auto r = invoke(c, "SetQueueStatus", Json(["id": Json(c.operand(0, "queue")), "status": Json(s)]));
      return c.done(r, format("print queue '%s' is %s", r["id"].get!string, r["status"].get!string));
    }, []);
  }
  app.command("printer-status", "<printer> <online|offline|error|maintenance|unknown>", "Set the status of a printer",
    (CliContext c) {
    auto r = invoke(c, "SetPrinterStatus", Json(["id": Json(c.operand(0, "printer")), "status": Json(c.operand(1, "status"))]));
    return c.done(r, format("printer '%s' is %s", r["id"].get!string, r["status"].get!string));
  }, []);
  app.command("client-token", "<client>", "Issue a new token for a print client (the old one stops working)",
    (CliContext c) {
    auto r = invoke(c, "IssueClientToken", Json(["id": Json(c.operand(0, "client"))]));
    return c.done(r, r["token"].get!string);
  }, []);
  app.command("agent", "<client> [--fail=<message>] [--max=<n>]",
    "Simulate a print client: fetch its tasks and report them printed (or failed)", (CliContext c) @trusted {
    auto t = TenantId(c.request.tenantId);
    auto clientId = c.operand(0, "client");
    auto ports = container.ports;
    auto client = translated!PrintClient(() => ports.clients.get(t, PrintClientId(clientId), Caller.system("cli")));
    auto jobs = translated!(ClientJob[])(() => ports.clientProtocol.fetch(t, client, cast(size_t) c.args.intOpt("max", 0)));
    auto rows = Json.emptyArray;
    foreach (job; jobs) {
      auto failed = c.args.has("fail");
      translated!PrintTask(() => ports.clientProtocol.report(t, client, job.task.id, failed ? "failed" : "printed",
        failed ? c.args.opt("fail", "simulated failure") : ""));
      rows ~= Json([
        "id": Json(job.task.id.value), "jobName": Json(job.task.jobName), "printer": Json(job.printer.name),
        "status": Json(failed ? "failed" : "printed")
      ]);
    }
    return c.emit(rows, TextTable.fromRows(rows.get!(Json[]), ["id", "jobName", "printer", "status"]));
  }, ["fail", "max"]);
  app.command("housekeeping", "", "Remove old log entries, finished tasks and expired documents", (CliContext c) =>
    show(c, invoke(c, "RunHousekeeping", Json.emptyObject)), []);
  app.command("logs", "[--severity=<info|warning|error>] [--category=<category>] [--top=<n>]",
    "Show the audit log (newest first)", (CliContext c) {
    string[string] options = ["$orderby": "createdAt desc", "$top": c.args.opt("top", "30")];
    string[] filters;
    if (c.args.has("severity"))
      filters ~= eq("severity", c.args.opt("severity"));
    if (c.args.has("category"))
      filters ~= eq("category", c.args.opt("category"));
    if (filters.length)
      options["$filter"] = filters.join(" and ");
    return listOf(c, "LogEntries", options, ["createdAt", "severity", "category", "eventType", "actor", "message"]);
  }, ["severity", "category", "top"]);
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
