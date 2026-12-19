/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.integration_suite.presentation.cli.commands;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-integration-suite-cli";

CliApplication buildIsuCli(IsuContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Integration Suite: packages, flows, mappings, the message monitor, API proxies and products, queues, events, trading partners, webhooks, service accounts, tenants, users, roles and the audit log",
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
  enum string[string] filterAttributes = ["package": "packageId", "flow": "flowId", "queue": "queueId"];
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

  app.command("seed", "", "Create the demo content in a tenant without integration packages", (CliContext c) {
    auto r = invoke(c, "SeedDemoData", Json.emptyObject);
    return c.done(r, format("Seeded tenant '%s': %d packages, %d flows, %d mappings, %d messages, %d API proxies, %d queues, %d partners",
      c.request.tenantId, r["packages"].get!long, r["flows"].get!long, r["mappings"].get!long,
      r["messages"].get!long, r["apiProxies"].get!long, r["queues"].get!long, r["partners"].get!long));
  }, []);

  // ── integration content ─────────────────────────────────────────────────
  app.command("packages", "[--status=<draft|released|deprecated>]", "List the integration packages", (CliContext c) =>
    listOf(c, "IntegrationPackages", filtered(c, ["$orderby": "name"], "status"), [
      "id", "name", "version", "category", "status", "flowCount", "deployedFlowCount"
    ]), ["status"]);
  app.command("flows", "[--package=<id>] [--runtimeStatus=<notDeployed|started|error>]", "List the integration flows",
    (CliContext c) => listOf(c, "IntegrationFlows", filtered(c, ["$orderby": "name"], "package", "runtimeStatus"), [
      "id", "name", "packageId", "version", "senderAdapter", "receiverAdapter", "runtimeStatus", "failedMessageCount"
    ]), ["package", "runtimeStatus"]);
  string flowLine(Json r) {
    auto line = format("flow %s: %s", r["id"].get!string, r["runtimeStatus"].get!string);
    if (r["deployedVersion"].type == Json.Type.string)
      line ~= " (version " ~ r["deployedVersion"].get!string ~ ")";
    if (r["deploymentError"].type == Json.Type.string)
      line ~= "
" ~ r["deploymentError"].get!string;
    return line;
  }

  app.command("deploy", "<flow>", "Deploy and start an integration flow", (CliContext c) {
    auto r = invoke(c, "DeployFlow", Json(["id": Json(c.operand(0, "flow"))]));
    return c.done(r, flowLine(r));
  }, []);
  app.command("undeploy", "<flow>", "Stop an integration flow and remove it from the runtime", (CliContext c) {
    auto r = invoke(c, "UndeployFlow", Json(["id": Json(c.operand(0, "flow"))]));
    return c.done(r, flowLine(r));
  }, []);
  string messageLine(Json r) {
    auto line = format("message %s of %s: %s (%d ms)", r["id"].get!string, r["flowId"].get!string,
      r["status"].get!string, r["durationMs"].get!long);
    if (r["error"].type == Json.Type.string)
      line ~= "
" ~ r["error"].get!string;
    return line;
  }

  app.command("send", "<flow> <payload|@file> [--correlation=<id>] [--sender=<name>]",
    "Send a message through a started flow (simulated runtime)", (CliContext c) @trusted {
    import std.file : readText;

    auto payload = c.operand(1, "payload");
    if (payload.startsWith("@")) {
      try
        payload = readText(payload[1 .. $]);
      catch (Exception e)
        throw IsuException.invalid("error.invalidValue", "file", payload[1 .. $], e.msg);
    }
    auto r = invoke(c, "SendMessage", Json(["flowId": Json(c.operand(0, "flow")), "payload": Json(payload),
        "correlationId": Json(c.args.opt("correlation", "")), "sender": Json(c.args.opt("sender", "")),
        "channel": Json("cli")]));
    return c.done(r, messageLine(r));
  }, ["correlation", "sender"]);
  app.command("messages", "[--status=<completed|failed|retried|cancelled>] [--flow=<id>] [--top=<n>]",
    "Show the message monitor (newest first)", (CliContext c) => listOf(c, "MessageLogs", filtered(c, [
      "$orderby": "processedAt desc", "$top": c.args.opt("top", "30")
    ], "status", "flow"), ["processedAt", "id", "flowId", "status", "correlationId", "durationMs", "error"]),
    ["status", "flow", "top"]);
  app.command("retry", "<message>", "Process a failed message again", (CliContext c) {
    auto r = invoke(c, "RetryMessage", Json(["id": Json(c.operand(0, "message"))]));
    return c.done(r, messageLine(r));
  }, []);
  app.command("cancel", "<message>", "Give up on a failed message", (CliContext c) {
    auto r = invoke(c, "CancelMessage", Json(["id": Json(c.operand(0, "message"))]));
    return c.done(r, messageLine(r));
  }, []);
  app.command("mappings", "[--package=<id>]", "List the message mappings", (CliContext c) => listOf(c,
      "MessageMappings", filtered(c, ["$orderby": "name"], "package"), [
      "id", "name", "packageId", "sourceStandard", "targetStandard", "status", "flowCount"
    ]), ["package"]);

  // ── API management ──────────────────────────────────────────────────────
  app.command("apis", "[--status=<draft|published|deprecated|retired>]", "List the API proxies", (CliContext c) =>
    listOf(c, "ApiProxies", filtered(c, ["$orderby": "name"], "status"), [
      "id", "name", "basePath", "version", "status", "policiesText"
    ]), ["status"]);
  app.command("products", "", "List the API products", (CliContext c) => listOf(c, "ApiProducts", ["$orderby": "name"],
      ["id", "name", "status", "apiProxyIdsText", "quotaPerMinute", "isPublic"]), []);

  // ── event mesh and B2B ──────────────────────────────────────────────────
  app.command("queues", "", "List the queues of the event mesh", (CliContext c) => listOf(c, "MessageQueues", [
      "$orderby": "name"
    ], ["id", "name", "status", "messageCount", "maxMessages", "fillPercent", "deadMessageQueueId"]), []);
  app.command("subscriptions", "[--queue=<id>]", "List the topic subscriptions", (CliContext c) => listOf(c,
      "TopicSubscriptions", filtered(c, ["$orderby": "name"], "queue"), [
      "id", "name", "topicPattern", "queueId", "status", "matchedTotal"
    ]), ["queue"]);
  app.command("publish", "<topic> [<payload>]", "Publish an event to a topic", (CliContext c) {
    auto r = invoke(c, "PublishEvent", Json(["topic": Json(c.operand(0, "topic")),
        "payload": Json(c.operands.length > 1 ? c.operand(1, "payload") : "")]));
    return c.done(r, format("%s: %d subscriptions, %d enqueued, %d dead lettered, %d discarded",
      r["topic"].get!string, r["subscriptions"].get!long, r["enqueued"].get!long, r["deadLettered"].get!long,
      r["discarded"].get!long));
  }, []);
  app.command("purge-queue", "<queue>", "Remove the waiting events of a queue", (CliContext c) =>
    show(c, invoke(c, "PurgeQueue", Json(["id": Json(c.operand(0, "queue"))]))), []);
  app.command("partners", "[--partnerType=<type>]", "List the trading partners", (CliContext c) => listOf(c,
      "TradingPartners", filtered(c, ["$orderby": "name"], "partnerType"), [
      "id", "name", "partnerType", "standard", "identifier", "country", "active"
    ]), ["partnerType"]);

  // ── integration of other systems ────────────────────────────────────────
  app.command("webhooks", "", "List the webhooks", (CliContext c) => listOf(c, "Webhooks", ["$orderby": "name"], [
      "id", "name", "url", "eventsText", "active", "failing", "lastStatus"
    ]), []);
  app.command("test-webhook", "<webhook>", "Send a test event to a webhook", (CliContext c) =>
    show(c, invoke(c, "TestWebhook", Json(["id": Json(c.operand(0, "webhook"))]))), []);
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
    ], ["id", "name", "plan", "status", "flows", "flowQuota", "messages", "users"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (failed messages and deployments, full queues, failing webhooks, quotas)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search packages, flows, mappings, APIs, queues, partners, messages, webhooks, accounts, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "Purge old message logs, expired queue events and log entries",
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
