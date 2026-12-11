/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.customer_identity.presentation.cli.commands;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-customer-identity-cli";

CliApplication buildCidCli(CidContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Customer Identity: catalogs, commands, executions, schedules, triggers, service accounts, tenants, users, roles and the audit log",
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
  enum string[string] filterAttributes = ["catalog": "catalogId", "command": "commandId"];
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

  app.command("seed", "", "Create the demo content in a tenant without custom commands", (CliContext c) {
    auto r = invoke(c, "SeedDemoData", Json.emptyObject);
    return c.done(r, format("Seeded tenant '%s': %d catalogs, %d commands, %d input sets, %d executions, %d schedules, %d triggers",
      c.request.tenantId, r["catalogs"].get!long, r["commands"].get!long, r["inputSets"].get!long,
      r["executions"].get!long, r["schedules"].get!long, r["triggers"].get!long));
  }, []);

  // ── content ─────────────────────────────────────────────────────────────
  app.command("catalogs", "", "List the catalogs", (CliContext c) => listOf(c, "Catalogs", ["$orderby": "name"], [
      "id", "name", "version", "builtIn", "commandCount"
    ]), []);
  app.command("load-catalog", "", "Add the missing built-in catalogs and commands", (CliContext c) {
    auto r = invoke(c, "LoadBuiltInCatalog", Json.emptyObject);
    return c.done(r, format("%d commands added", r["commands"].get!long));
  }, []);
  app.command("export", "<catalog>", "Print a catalog with its commands as a content document", (CliContext c) {
    auto r = invoke(c, "ExportCatalog", Json(["id": Json(c.operand(0, "catalog"))]));
    c.print(r["content"].get!string ~ "\n");
    return 0;
  }, []);
  app.command("import", "<file>", "Create or replace a catalog from a content document", (CliContext c) @trusted {
    import std.file : readText;

    string text;
    try
      text = readText(c.operand(0, "file"));
    catch (Exception e)
      throw CidException.invalid("error.invalidValue", "file", c.operand(0, "file"), e.msg);
    auto r = invoke(c, "ImportCatalog", Json(["content": Json(text)]));
    return c.done(r, format("catalog %s imported", r["id"].get!string));
  }, []);
  app.command("commands", "[--catalog=<id>] [--builtIn=<true|false>]", "List the commands", (CliContext c) =>
    listOf(c, "Commands", filtered(c, ["$orderby": "name"], "catalog", "builtIn"), [
      "id", "name", "catalogId", "version", "stepsText", "hasApproval", "lastExecutionStatus"
    ]), ["catalog", "builtIn"]);
  app.command("copy", "<command> [--id=<new id>] [--catalog=<id>]", "Copy a command (also a built-in one)",
    (CliContext c) => show(c, invoke(c, "CopyCommand", Json(["id": Json(c.operand(0, "command")),
      "newId": Json(c.args.opt("id", "")), "catalogId": Json(c.args.opt("catalog", ""))]))), ["id", "catalog"]);
  app.command("inputsets", "[--command=<id>]", "List the input sets (sensitive values masked)", (CliContext c) =>
    listOf(c, "InputSets", filtered(c, ["$orderby": "name"], "command"), [
      "id", "name", "commandId", "valuesText"
    ]), ["command"]);

  // ── operation ───────────────────────────────────────────────────────────
  string executionLine(Json r) {
    auto line = format("execution %s of %s: %s", r["id"].get!string, r["commandId"].get!string, r["status"].get!string);
    if (r["message"].type == Json.Type.string)
      line ~= " (" ~ r["message"].get!string ~ ")";
    if (r["outputsText"].get!string.length)
      line ~= "\n" ~ r["outputsText"].get!string;
    return line;
  }

  app.command("execute", "<command> [key=value …] [--inputs=<input set>] [--note=<text>]",
    "Execute a command with input values", (CliContext c) {
    string[] lines;
    foreach (i; 1 .. c.operands.length)
      lines ~= c.operands[i];
    auto r = invoke(c, "ExecuteCommand", Json(["commandId": Json(c.operand(0, "command")),
        "inputSetId": Json(c.args.opt("inputs", "")), "input": Json(lines.join("\n")),
        "note": Json(c.args.opt("note", ""))]));
    return c.done(r, executionLine(r));
  }, ["inputs", "note"]);
  app.command("executions", "[--command=<id>] [--status=<status>] [--top=<n>]", "Show the executions (newest first)",
    (CliContext c) => listOf(c, "Executions", filtered(c, [
      "$orderby": "startedAt desc", "$top": c.args.opt("top", "30")
    ], "command", "status"), ["startedAt", "id", "commandId", "status", "trigger", "startedBy", "durationMs"]),
    ["command", "status", "top"]);
  app.command("steps", "<execution>", "Show the steps of an execution", (CliContext c) @trusted {
    auto r = translated!Json(() => engine.read(c.request, "Executions", c.operand(0, "execution")));
    Json[] rows;
    foreach (run; parseJsonString(r["stepRuns"].get!string))
      rows ~= Json(["name": run["name"], "kind": run["kind"], "status": run["status"], "attempts": run["attempts"],
          "message": run["message"]]);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["name", "kind", "status", "attempts", "message"]));
  }, []);

  /// "<command> <execution>" → DecideExecution with a fixed decision.
  void decisionCommand(string command, string decision, string description) {
    app.command(command, "<execution> [--note=<text>]", description, (CliContext c) {
      auto r = invoke(c, "DecideExecution", Json(["id": Json(c.operand(0, "execution")), "decision": Json(decision),
          "note": Json(c.args.opt("note", ""))]));
      return c.done(r, executionLine(r));
    }, ["note"]);
  }

  decisionCommand("approve", "approve", "Approve the waiting step of an execution (four eyes)");
  decisionCommand("reject", "reject", "Reject the waiting step of an execution");
  app.command("cancel", "<execution> [--note=<text>]", "Cancel a waiting execution", (CliContext c) {
    auto r = invoke(c, "CancelExecution", Json(["id": Json(c.operand(0, "execution")),
        "note": Json(c.args.opt("note", ""))]));
    return c.done(r, executionLine(r));
  }, ["note"]);
  app.command("retry", "<execution>", "Retry a failed, cancelled or timed out execution", (CliContext c) {
    auto r = invoke(c, "RetryExecution", Json(["id": Json(c.operand(0, "execution"))]));
    return c.done(r, executionLine(r));
  }, []);
  app.command("publish", "<event type> [key=value …] [--source=<source>]",
    "Publish an event: matching triggers execute their commands", (CliContext c) {
    auto data = Json.emptyObject;
    foreach (k, v; parseKeyValues(c.operands.length > 1 ? c.operands[1 .. $] : null, "data"))
      data[k] = v;
    auto r = invoke(c, "PublishEvent", Json(["eventType": Json(c.operand(0, "event type")),
        "source": Json(c.args.opt("source", "cli")), "data": Json(data.toString)]));
    return c.done(r, format("%d executions started %s", r["executions"].get!long, r["executionIds"].get!string));
  }, ["source"]);
  app.command("schedules", "", "List the schedules", (CliContext c) => listOf(c, "Schedules", ["$orderby": "name"], [
      "id", "name", "commandId", "kind", "cron", "status", "nextRunAt", "lastStatus"
    ]), []);
  app.command("pause", "<schedule>", "Pause a schedule", (CliContext c) =>
    show(c, invoke(c, "PauseSchedule", Json(["id": Json(c.operand(0, "schedule"))]))), []);
  app.command("resume", "<schedule>", "Resume a schedule", (CliContext c) =>
    show(c, invoke(c, "ResumeSchedule", Json(["id": Json(c.operand(0, "schedule"))]))), []);
  app.command("triggers", "", "List the triggers", (CliContext c) => listOf(c, "Triggers", ["$orderby": "name"], [
      "id", "name", "eventType", "commandId", "active", "fired", "lastFiredAt"
    ]), []);
  app.command("accounts", "", "List the service accounts", (CliContext c) => listOf(c, "ServiceAccounts", [
      "$orderby": "id"
    ], ["id", "name", "scopesText", "status", "expiresAt", "lastUsedAt"]), []);
  app.command("secret", "<account>", "Create a new secret for a service account (shown once)", (CliContext c) {
    auto r = invoke(c, "RotateSecret", Json(["id": Json(c.operand(0, "account"))]));
    return c.done(r, r["secret"].get!string);
  }, []);

  // ── tenants ─────────────────────────────────────────────────────────────
  app.command("tenants", "", "List the tenants (provider tenant only)", (CliContext c) => listOf(c, "Tenants", [
      "$orderby": "id"
    ], ["id", "name", "plan", "status", "commands", "commandQuota", "executions", "users"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (failed executions, approvals, failed schedules, quotas)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search catalogs, commands, executions, schedules, triggers, accounts, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "Time out executions, run due schedules, purge old executions and log entries",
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
