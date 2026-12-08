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
    "Redis on SAP BTP: service plans, instances, bindings, access rules, backups, cache entries, users, roles and the audit log",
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

  /// Filters of the --status / --instance / --plan / … options.
  enum string[string] filterAttributes = [
      "instance": "instanceId", "plan": "planId", "type": "entryType", "hyperscaler": "hyperscaler"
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

  /// "<command> <id> <status>" → the status action.
  void statusCommand(string command, string term, string action, string statuses, bool withMessage = false) {
    app.command(command, "<" ~ term ~ "> <" ~ statuses ~ ">" ~ (withMessage ? " [--message=<text>]" : ""),
      "Set the status of a " ~ term, (CliContext c) {
      auto p = Json(["id": Json(c.operand(0, term)), "status": Json(c.operand(1, "status"))]);
      if (withMessage && c.args.has("message"))
        p["message"] = c.args.opt("message");
      auto r = invoke(c, action, p);
      auto label = "name" in r && r["name"].type == Json.Type.string ? r["name"].get!string : r["id"].get!string;
      return c.done(r, format("%s '%s' is %s", term, label, r["status"].get!string));
    }, withMessage ? ["message"] : []);
  }

  /// "<command> <id>" → an action on one resource, shown as key/value.
  void idCommand(string command, string term, string action, string description) {
    app.command(command, "<" ~ term ~ ">", description, (CliContext c) =>
      show(c, invoke(c, action, Json(["id": Json(c.operand(0, term))]))), []);
  }

  app.command("stats", "", "Show the statistics of the tenant", (CliContext c) {
    auto row = engine.read(c.request, "Statistics", "");
    auto set = engine.model.find("Statistics");
    return c.emit(row, TextTable.keyValue(row, set.propertyNames, (string n) => set.labelOf(n)));
  }, []);

  app.command("seed", "", "Create the demo content in an empty tenant", (CliContext c) {
    auto r = invoke(c, "SeedDemoData", Json.emptyObject);
    return c.done(r, format("Seeded tenant '%s': %d plans, %d instances, %d bindings, %d access rules, %d backups, %d keys",
      c.request.tenantId, r["plans"].get!long, r["instances"].get!long, r["bindings"].get!long,
      r["accessRules"].get!long, r["backups"].get!long, r["cacheEntries"].get!long));
  }, []);

  // ── catalog and instances ───────────────────────────────────────────────
  app.command("plans", "[--status=<status>]", "List the service plans", (CliContext c) =>
    listOf(c, "ServicePlans", filtered(c, ["$orderby": "memoryMb"], "status"), [
      "id", "code", "name", "tier", "status", "memoryMb", "maxConnections", "hyperscalersText", "instanceCount"
    ]), ["status"]);
  statusCommand("plan-status", "plan", "SetPlanStatus", "available|deprecated");
  app.command("instances", "[--status=<status>] [--plan=<id>] [--hyperscaler=<aws|azure|gcp|alicloud>]",
    "List the service instances", (CliContext c) =>
    listOf(c, "ServiceInstances", filtered(c, ["$orderby": "name"], "status", "plan", "hyperscaler"), [
      "id", "name", "status", "planName", "hyperscaler", "region", "redisVersion", "memoryMb", "memoryUsagePercent",
      "hitRatePercent", "bindingCount"
    ]), ["status", "plan", "hyperscaler"]);
  statusCommand("instance-status", "instance", "SetInstanceStatus",
    "active|stopped|deleting|failed|provisioning", true);
  idCommand("flush", "instance", "FlushInstance", "Remove every key of a running instance");

  // ── connectivity ────────────────────────────────────────────────────────
  app.command("bindings", "[--instance=<id>] [--status=<active|revoked>]", "List the service bindings",
    (CliContext c) => listOf(c, "ServiceBindings", filtered(c, ["$orderby": "name"], "instance", "status"), [
      "id", "name", "appName", "instanceName", "status", "usable", "expiresAt", "rotatedAt"
    ]), ["instance", "status"]);
  idCommand("credentials", "binding", "ShowBindingCredentials", "Show the credentials of a binding (audited)");
  idCommand("rotate", "binding", "RotateBindingCredentials", "Replace the password of a binding");
  idCommand("revoke", "binding", "RevokeBinding", "Revoke a binding (its credentials stop working)");
  app.command("access-rules", "[--instance=<id>]", "List the access rules", (CliContext c) =>
    listOf(c, "AccessRules", filtered(c, ["$orderby": "priority"], "instance"), [
      "id", "instanceName", "priority", "cidr", "action", "status", "description"
    ]), ["instance"]);
  app.command("check-access", "<instance> <address>", "Would a client from the address reach the instance?",
    (CliContext c) {
    auto r = invoke(c, "CheckAccess", Json(["instanceId": Json(c.operand(0, "instance")),
        "address": Json(c.operand(1, "address"))]));
    immutable reasons = ["open": "no access rules, the instance is open",
      "allowList": "the address matches no allow rule", "noMatch": "no rule matches"];
    auto reason = r["reason"].get!string;
    auto why = r["ruleId"].type == Json.Type.string ? "by rule '" ~ r["ruleId"].get!string ~ "'"
      : reasons.get(reason, reason);
    return c.done(r, format("%s: %s (%s)", r["address"].get!string, r["allowed"].get!bool ? "allowed" : "denied", why));
  }, []);

  // ── data ────────────────────────────────────────────────────────────────
  app.command("keys", "<instance> [--type=<entry type>]", "List the keys of an instance", (CliContext c) {
    auto options = filtered(c, ["$orderby": "key"], "type");
    auto f = eq("instanceId", c.operand(0, "instance"));
    options["$filter"] = "$filter" in options ? options["$filter"] ~ " and " ~ f : f;
    return listOf(c, "CacheEntries", options, ["key", "entryType", "remainingSeconds", "sizeBytes", "hits", "value"]);
  }, ["type"]);
  app.command("get-key", "<instance> <key>", "Read a key (counts a hit or a miss)", (CliContext c) {
    auto r = invoke(c, "LookupKey", Json(["instanceId": Json(c.operand(0, "instance")),
        "key": Json(c.operand(1, "key"))]));
    return c.done(r, r["value"].get!string);
  }, []);
  app.command("set-key", "<instance> <key> <value> [--type=<entry type>] [--ttl=<seconds>]",
    "Create a key (evicts by the policy of the instance when memory is full)", (CliContext c) {
    auto p = Json(["instanceId": Json(c.operand(0, "instance")), "key": Json(c.operand(1, "key")),
        "value": Json(c.operand(2, "value"))]);
    if (c.args.has("type"))
      p["entryType"] = c.args.opt("type");
    if (c.args.has("ttl"))
      p["ttlSeconds"] = c.args.opt("ttl");
    auto r = translated!Json(() => engine.create(c.request, "CacheEntries", p));
    return c.done(r, format("key '%s' set (%s bytes)", r["key"].get!string, r["sizeBytes"].to!string));
  }, ["type", "ttl"]);
  app.command("backups", "[--instance=<id>] [--status=<status>]", "List the backups", (CliContext c) =>
    listOf(c, "Backups", filtered(c, ["$orderby": "createdAt desc"], "instance", "status"), [
      "id", "instanceName", "kind", "status", "keyCount", "sizeKb", "completedAt", "expiresAt"
    ]), ["instance", "status"]);
  app.command("backup", "<instance> [--description=<text>]", "Request a backup (taken by the housekeeping)",
    (CliContext c) {
    auto p = Json(["instanceId": Json(c.operand(0, "instance"))]);
    if (c.args.has("description"))
      p["description"] = c.args.opt("description");
    auto r = translated!Json(() => engine.create(c.request, "Backups", p));
    return c.done(r, format("backup '%s' of '%s' %s", r["id"].get!string, r["instanceName"].get!string,
      r["status"].get!string));
  }, ["description"]);
  idCommand("restore", "backup", "RestoreBackup", "Replace the keys of the instance by those of a completed backup");
  app.command("housekeeping", "", "Finish instance operations, take backups, expire keys and backups, remove deleted instances, purge old log entries", (CliContext c) =>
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
