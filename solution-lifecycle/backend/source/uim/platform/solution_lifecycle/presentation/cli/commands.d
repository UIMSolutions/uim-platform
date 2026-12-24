/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.solution_lifecycle.presentation.cli.commands;

import uim.platform.solution_lifecycle;
import uim.service.presentation.cli;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-solution-lifecycle-cli";

CliApplication buildSolutionLifecycleCli(SolutionLifecycleContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Solution Lifecycle: archives, solutions, operations, subscriptions, tenants, users, roles and the audit log",
    output);
  app.defaultTenant = config.defaultTenant;
  app.defaultUser = "cli";
  app.globalOption("tenant", "<id>", "tenant to operate on (default: " ~ app.defaultTenant ~ ")");
  app.globalOption("user", "<id>", "user recorded as actor (default: cli)");
  app.globalOption("lang", "en|de", "language of the messages (default: " ~ config.defaultLanguage ~ ")");
  app.globalOption("storage", "memory|file|sqlite|mongodb", "storage backend (default: " ~ config.storage.kind ~ ")");
  app.globalOption("data-file", "<path>", "JSON snapshot shared with the server (implies --storage=file)");
  app.globalOption("database-file", "<path>", "SQLite database shared with the server (implies --storage=sqlite)");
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

  /// Filters of the --status / --mta / --type / … options.
  enum string[string] filterAttributes = ["mta": "mtaId", "space": "spaceId", "user": "createdBy",
    "provider": "providerTenantId"];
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
    return c.done(r, format("Seeded tenant '%s': %d archives, %d solutions, %d operations",
      c.request.tenantId, r["archives"].get!long, r["solutions"].get!long, r["operations"].get!long));
  }, []);

  // ── solution lifecycle ──────────────────────────────────────────────────
  app.command("archives", "[--mta=<mta id>]", "List the MTA archives",
    (CliContext c) => listOf(c, "MtaArchives", filtered(c, ["$orderby": "mtaId,createdAt"], "mta"), ["id", "mtaId",
      "mtaVersion", "fileName", "moduleCount", "solutions", "createdBy"]), ["mta"]);
  app.command("solutions", "[--mta=<mta id>] [--status=<status>] [--space=<space>]", "List the solutions",
    (CliContext c) => listOf(c, "Mtas", filtered(c, ["$orderby": "mtaId"], "mta", "status", "space"), ["id", "mtaId",
      "mtaVersion", "solutionType", "spaceId", "status", "moduleCount", "updateVersion"]), ["mta", "status", "space"]);
  app.command("operations", "[--mta=<mta id>] [--status=<status>]", "List the operations (newest first)",
    (CliContext c) => listOf(c, "MtaOperations", filtered(c, ["$orderby": "startedAt desc"], "mta", "status"), ["id",
      "operationType", "mtaId", "mtaVersion", "status", "progressPercent", "progressMessage", "createdBy"]),
    ["mta", "status"]);
  app.command("subscriptions", "[--mta=<mta id>] [--status=<status>] [--provider=<tenant>]", "List the subscriptions",
    (CliContext c) => listOf(c, "MtaSubscriptions", filtered(c, ["$orderby": "mtaId"], "mta", "status", "provider"), ["id",
      "mtaId", "mtaVersion", "providerTenantId", "status", "subscribedAt"]), ["mta", "status", "provider"]);
  app.command("provided", "", "List the solutions other tenants provide", (CliContext c) => listOf(c, "ProvidedSolutions", [
      "$orderby": "mtaId"
    ], ["mtaId", "mtaVersion", "providerTenantId", "providerSpaceId", "subscribed"]), []);

  /// Report a started operation; with --wait advance it to its end first.
  int follow(CliContext c, Json o) {
    if (c.args.has("wait"))
      while (o["active"].get!bool)
        o = invoke(c, "PollOperation", Json(["id": o["id"]]));
    auto text = format("%s of %s %s: %s (operation %s)", o["operationType"].get!string, o["mtaId"].get!string,
      o["mtaVersion"].get!string, o["status"].get!string, o["id"].get!string);
    auto failed = o["status"].get!string == "failed";
    if (failed)
      text ~= " - " ~ o["errorMessage"].get!string;
    auto code = c.done(o, text);
    return failed ? 1 : code;
  }

  Json withOptions(CliContext c, Json p, string[string] members) {
    foreach (option, member; members)
      if (c.args.has(option))
        p[member] = c.args.opt(option);
    return p;
  }

  app.command("register", "<descriptor file> [--file-name=<name>] [--size=<bytes>] [--checksum=<hex>]",
    "Register an archive by its deployment descriptor (mtad as JSON)", (CliContext c) @trusted {
    import std.file : readText;

    auto p = withOptions(c, Json(["descriptor": Json(readText(c.operand(0, "descriptor file")))]),
      ["file-name": "fileName", "checksum": "checksum"]);
    if (c.args.has("size"))
      p["fileSizeBytes"] = c.args.opt("size").to!long;
    auto e = translated!Json(() => engine.create(c.request, "MtaArchives", p));
    return c.done(e, "Archive '" ~ e["id"].get!string ~ "': " ~ e["mtaId"].get!string ~ " " ~ e["mtaVersion"].get!string);
  }, ["file-name", "size", "checksum"]);
  app.command("deploy", "<archive id> [--type=<standard|provided>] [--space=<space>] [--extension=<json>] [--wait]",
    "Deploy an archive", (CliContext c) => follow(c, invoke(c, "DeployMta", withOptions(c, Json([
      "archiveId": Json(c.operand(0, "archive id"))
    ]), ["type": "solutionType", "space": "spaceId", "extension": "extensionDescriptor"]))),
    ["type", "space", "extension", "wait"]);
  app.command("upgrade", "<solution id> <archive id> [--extension=<json>] [--wait]", "Update a solution with another archive",
    (CliContext c) => follow(c, invoke(c, "UpdateMta", withOptions(c, Json([
      "id": Json(c.operand(0, "solution id")), "archiveId": Json(c.operand(1, "archive id"))
    ]), ["extension": "extensionDescriptor"]))), ["extension", "wait"]);
  app.command("undeploy", "<solution id> [--wait]", "Undeploy a solution",
    (CliContext c) => follow(c, invoke(c, "UndeployMta", Json(["id": Json(c.operand(0, "solution id"))]))), ["wait"]);
  app.command("subscribe", "<provider tenant> <mta id> [--space=<space>] [--extension=<json>] [--wait]",
    "Subscribe to a provided solution", (CliContext c) => follow(c, invoke(c, "SubscribeMta", withOptions(c, Json([
      "providerTenantId": Json(c.operand(0, "provider tenant")), "providerMtaId": Json(c.operand(1, "mta id"))
    ]), ["space": "providerSpaceId", "extension": "extensionDescriptor"]))), ["space", "extension", "wait"]);
  app.command("unsubscribe", "<subscription id> [--wait]", "End a subscription",
    (CliContext c) => follow(c, invoke(c, "UnsubscribeMta", Json(["id": Json(c.operand(0, "subscription id"))]))), ["wait"]);
  app.command("poll", "<operation id> [--wait]", "Advance an operation by one step (--wait: to its end)",
    (CliContext c) => follow(c, invoke(c, "PollOperation", Json(["id": Json(c.operand(0, "operation id"))]))), ["wait"]);
  app.command("abort", "<operation id>", "Abort an active operation", (CliContext c) {
    auto o = invoke(c, "AbortOperation", Json(["id": Json(c.operand(0, "operation id"))]));
    return c.done(o, "Operation '" ~ o["id"].get!string ~ "' is " ~ o["status"].get!string);
  }, []);
  app.command("operation-log", "<operation id>", "Show the log of an operation", (CliContext c) {
    auto o = engine.read(c.request, "MtaOperations", c.operand(0, "operation id"));
    return c.done(o, o["logText"].get!string);
  }, []);

  // ── tenants ─────────────────────────────────────────────────────────────
  app.command("tenants", "", "List the tenants (provider tenant only)", (CliContext c) => listOf(c, "Tenants", [
      "$orderby": "id"
    ], ["id", "name", "plan", "status", "solutions", "solutionQuota", "subscriptions", "subscriptionQuota", "users", "userQuota"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (failed operations, available updates, quotas, locked users)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search solutions, archives, operations, subscriptions, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "Remove old ended operations and audit log entries",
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
