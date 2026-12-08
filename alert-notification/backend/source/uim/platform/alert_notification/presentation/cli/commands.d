/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.alert_notification.presentation.cli.commands;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-alert-notification-cli";

CliApplication buildAnsCli(AnsContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Alert Notification: conditions, actions, subscriptions, events, deliveries, users, roles and the audit log",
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
  enum string[string] filterAttributes = [
      "action": "actionId", "event": "eventId", "subscription": "subscriptionId", "type": "eventType",
      "channel": "actionType"
    ];
  string[string] filtered(CliContext c, string[string] options, string[] names...) {
    string[] filters;
    foreach (n; names)
      if (c.args.has(n))
        filters ~= eq(filterAttributes.get(n, n), c.args.opt(n));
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
    return c.done(r, format("Seeded tenant '%s': %d conditions, %d actions, %d subscriptions, %d events, %d deliveries",
      c.request.tenantId, r["conditions"].get!long, r["actions"].get!long, r["subscriptions"].get!long,
      r["events"].get!long, r["deliveries"].get!long));
  }, []);

  /// "<command> <id> <state>" → the state action of actions / subscriptions.
  void stateCommand(string command, string term, string action) {
    app.command(command, "<" ~ term ~ "> <enabled|disabled>", "Enable or disable a " ~ term, (CliContext c) {
      auto r = invoke(c, action, Json(["id": Json(c.operand(0, term)), "state": Json(c.operand(1, "state"))]));
      return c.done(r, format("%s '%s' is %s", term, r["name"].get!string, r["state"].get!string));
    }, []);
  }

  // ── routing configuration ───────────────────────────────────────────────
  app.command("conditions", "", "List the conditions", (CliContext c) =>
    listOf(c, "Conditions", ["$orderby": "name"], ["id", "name", "expression", "mandatory", "subscriptionCount"]), []);
  app.command("actions", "[--state=<enabled|disabled>]", "List the actions", (CliContext c) =>
    listOf(c, "Actions", filtered(c, ["$orderby": "name"], "state"), [
      "id", "name", "type", "state", "destination", "fallbackActionName", "deliveredCount", "failedCount"
    ]), ["state"]);
  stateCommand("action-state", "action", "SetActionState");
  app.command("test-action", "<action>", "Send a test notification through an action", (CliContext c) {
    auto r = invoke(c, "TestAction", Json(["id": Json(c.operand(0, "action"))]));
    return c.done(r, format("test via '%s': %s (%s)", r["actionName"].get!string, r["status"].get!string,
      r["message"].type == Json.Type.string ? r["message"].get!string : ""));
  }, []);
  app.command("subscriptions", "[--state=<enabled|disabled>]", "List the subscriptions", (CliContext c) =>
    listOf(c, "Subscriptions", filtered(c, ["$orderby": "name"], "state"), [
      "id", "name", "state", "active", "conditionIdsText", "actionIdsText", "snoozedUntil", "matchedCount"
    ]), ["state"]);
  stateCommand("subscription-state", "subscription", "SetSubscriptionState");
  app.command("snooze", "<subscription> <minutes>", "Pause a subscription (0 ends the pause)", (CliContext c) {
    auto r = invoke(c, "SnoozeSubscription", Json(["id": Json(c.operand(0, "subscription")),
        "minutes": Json(c.operand(1, "minutes"))]));
    auto until = r["snoozedUntil"].type == Json.Type.string ? "snoozed until " ~ r["snoozedUntil"].get!string : "active";
    return c.done(r, format("subscription '%s' %s", r["name"].get!string, until));
  }, []);

  // ── events ──────────────────────────────────────────────────────────────
  /// The event of "send" / "preview": operands and options.
  Json eventOf(CliContext c) {
    auto p = Json(["eventType": Json(c.operand(0, "event type")), "subject": Json(c.operand(1, "subject"))]);
    foreach (o, member; ["severity": "severity", "category": "category", "region": "region", "body": "body",
        "resource": "resourceName", "resource-type": "resourceType", "instance": "resourceInstance"])
      if (c.args.has(o))
        p[member] = c.args.opt(o);
    if (c.args.has("tags")) // "k=v,k=v" → ["k=v", "k=v"] (Collection(Edm.String))
      p["tags"] = Json(c.args.opt("tags").splitter(',').map!(t => t.strip).filter!(t => t.length > 0)
          .map!(t => Json(t)).array);
    return p;
  }

  enum string[] eventOptions = ["severity", "category", "region", "body", "resource", "resource-type", "instance", "tags"];
  enum string eventSynopsis = "<event type> <subject> [--severity=<info|notice|warning|error|fatal>] "
    ~ "[--category=<notification|alert|exception>] [--region=<r>] [--resource=<name>] [--tags=k=v,k=v]";
  app.command("send", eventSynopsis, "Send an alert event (routed at once)", (CliContext c) {
    auto r = translated!Json(() => engine.create(c.request, "Events", eventOf(c)));
    return c.done(r, format("event '%s' %s: %d deliveries (%d delivered, %d pending, %d failed)",
      r["id"].get!string, r["status"].get!string, r["deliveryCount"].get!long, r["deliveredCount"].get!long,
      r["pendingCount"].get!long, r["failedCount"].get!long));
  }, eventOptions);
  app.command("preview", eventSynopsis, "Show where an event would go, without sending it", (CliContext c) {
    auto r = invoke(c, "PreviewRouting", eventOf(c));
    auto subs = r["subscriptionsText"].get!string;
    return c.done(r, subs.length ? format("subscriptions: %s\nactions: %s", subs, r["actionsText"].get!string)
      : "no subscription matches");
  }, eventOptions);
  app.command("events", "[--severity=<s>] [--status=<status>] [--type=<event type>] [--top=<n>]",
    "List the events (newest first)", (CliContext c) =>
    listOf(c, "Events", filtered(c, ["$orderby": "createdAt desc", "$top": c.args.opt("top", "30")], "severity",
      "status", "type"), ["id", "createdAt", "severity", "eventType", "subject", "status", "deliveryCount"]),
    ["severity", "status", "type", "top"]);

  // ── deliveries ──────────────────────────────────────────────────────────
  app.command("deliveries", "[--status=<pending|delivered|failed>] [--action=<id>] [--event=<id>] [--channel=<type>]",
    "List the deliveries (newest first)", (CliContext c) =>
    listOf(c, "Deliveries", filtered(c, ["$orderby": "createdAt desc", "$top": c.args.opt("top", "50")], "status",
      "action", "event", "channel"), ["id", "createdAt", "subject", "actionName", "status", "attempts", "message"]),
    ["status", "action", "event", "channel", "top"]);
  app.command("stored-events", "", "The stored events of the consumer API", (CliContext c) =>
    listOf(c, "Deliveries", ["$filter": "stored eq true", "$orderby": "createdAt desc"], [
      "eventId", "deliveredAt", "severity", "eventType", "subject", "subscriptionName"
    ]), []);
  app.command("undelivered", "", "Deliveries that failed for good", (CliContext c) =>
    listOf(c, "Deliveries", ["$filter": "status eq 'failed'", "$orderby": "createdAt desc"], [
      "id", "eventId", "subject", "actionName", "attempts", "message"
    ]), []);
  app.command("retry", "<delivery>", "Attempt a failed delivery again", (CliContext c) {
    auto r = invoke(c, "RetryDelivery", Json(["id": Json(c.operand(0, "delivery"))]));
    return c.done(r, format("delivery '%s' %s (%s)", r["id"].get!string, r["status"].get!string,
      r["message"].type == Json.Type.string ? r["message"].get!string : ""));
  }, []);
  app.command("housekeeping", "", "Retry due deliveries, end snoozes, remove old events, purge old log entries",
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
