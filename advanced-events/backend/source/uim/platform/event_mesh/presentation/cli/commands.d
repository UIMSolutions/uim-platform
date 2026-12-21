/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.event_mesh.presentation.cli.commands;

import uim.platform.event_mesh;
import uim.service.presentation.cli;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-event-mesh-cli";

CliApplication buildEventMeshCli(EventMeshContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Event mesh: brokers, queues, topics, subscriptions, messages, tenants, users, roles and the audit log",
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

  /// Filters of the --status / --action / --severity / … options.
  enum string[string] filterAttributes = ["broker": "brokerServiceId", "queue": "queueId"];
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
    return c.done(r, format("Seeded tenant '%s': %d brokers, %d queues, %d topics, %d subscriptions, %d messages",
      c.request.tenantId, r["brokers"].get!long, r["queues"].get!long, r["topics"].get!long,
      r["subscriptions"].get!long, r["messages"].get!long));
  }, []);

  // ── the mesh ─────────────────────────────────────────────────────────────
  app.command("brokers", "[--status=<status>]", "List the broker services", (CliContext c) => listOf(c, "BrokerServices",
      filtered(c, ["$orderby": "name"], "status"), ["id", "name", "status", "region", "queues", "topics", "subscriptions",
      "openMessages"]), ["status"]);
  app.command("queues", "[--broker=<id>] [--status=<status>]", "List the queues", (CliContext c) => listOf(c, "Queues",
      filtered(c, ["$orderby": "name"], "broker", "status"), ["id", "name", "brokerName", "status", "openMessages",
      "spoolPercent", "subscriptions"]), ["broker", "status"]);
  app.command("topics", "[--broker=<id>]", "List the topics", (CliContext c) => listOf(c, "Topics",
      filtered(c, ["$orderby": "topicString"], "broker"), ["id", "topicString", "brokerName", "status", "schemaName",
      "subscriptions"]), ["broker"]);
  app.command("subscriptions", "[--broker=<id>] [--queue=<id>]", "List the subscriptions", (CliContext c) =>
    listOf(c, "Subscriptions", filtered(c, ["$orderby": "name"], "broker", "queue"), ["id", "name", "topicFilter",
      "brokerName", "queueName", "status", "messageCount"]), ["broker", "queue"]);
  app.command("messages", "[--queue=<id>] [--status=<status>] [--top=<n>]", "List the messages (newest first)",
    (CliContext c) => listOf(c, "EventMessages", filtered(c, [
      "$orderby": "publishedAt desc", "$top": c.args.opt("top", "30")
    ], "queue", "status"), ["id", "publishedAt", "topicString", "queueName", "status", "priority", "payloadBytes",
      "statusReason"]), ["queue", "status", "top"]);

  // ── messaging ────────────────────────────────────────────────────────────
  app.command("publish", "<topic> <payload> --broker=<id> [--priority=<priority>] [--ttl=<seconds>]",
    "Publish a message to a topic (exit code 1 if nobody gets it)", (CliContext c) {
    auto p = Json(["topicString": Json(c.operand(0, "topic")), "payload": Json(c.operand(1, "payload")),
      "brokerServiceId": Json(c.args.opt("broker"))]);
    if (c.args.has("priority"))
      p["priority"] = c.args.opt("priority");
    if (c.args.has("ttl"))
      p["timeToLive"] = longOf(Json(["ttl": Json(c.args.opt("ttl"))]), "ttl", -1);
    auto r = invoke(c, "PublishMessage", p);
    c.done(r, format("Published %s: %d delivered, %d rejected, %d broker(s)", r["publicationId"].get!string,
      r["delivered"].get!long, r["rejected"].get!long, r["brokers"].get!long));
    return r["delivered"].get!long > 0 ? 0 : 1;
  }, ["broker", "priority", "ttl"]);
  app.command("receive", "<queue> [--ack]", "Receive the next message of a queue (--ack: and acknowledge it)",
    (CliContext c) {
    auto m = invoke(c, "ReceiveMessage", Json(["queueId": Json(c.operand(0, "queue"))]));
    if (c.args.has("ack"))
      m = invoke(c, "AcknowledgeMessage", Json(["id": m["id"]]));
    return show(c, m);
  }, ["ack"]);
  app.command("ack", "<message>", "Acknowledge a received message", (CliContext c) =>
    show(c, invoke(c, "AcknowledgeMessage", Json(["id": Json(c.operand(0, "message"))]))), []);
  app.command("reject", "<message>", "Return a received message to its queue", (CliContext c) =>
    show(c, invoke(c, "RejectMessage", Json(["id": Json(c.operand(0, "message"))]))), []);
  app.command("purge-queue", "<queue>", "Remove the open messages of a queue", (CliContext c) =>
    show(c, invoke(c, "PurgeQueue", Json(["id": Json(c.operand(0, "queue"))]))), []);

  // ── tenants ─────────────────────────────────────────────────────────────
  app.command("tenants", "", "List the tenants (provider tenant only)", (CliContext c) => listOf(c, "Tenants", [
      "$orderby": "id"
    ], ["id", "name", "plan", "status", "brokers", "brokerQuota", "queues", "queueQuota", "users", "userQuota"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (brokers, queues, quotas, locked users)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search the mesh, its messages, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "Expire and redeliver messages, purge old messages and audit log entries",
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
