/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.postgres.presentation.cli.commands;

import uim.platform.postgres;
import uim.service.presentation.cli;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-postgres-cli";

CliApplication buildPostgresCli(PostgresContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "PostgreSQL Hyperscaler Option: plans, instances, bindings, configurations, backups, database users, extensions, maintenance, tenants, users and the audit log",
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

  /// Filters of the --status / --instance / --severity / … options.
  enum string[string] filterAttributes = ["instance": "instanceId", "plan": "planId"];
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
    return c.done(r, format("Seeded tenant '%s': %s", c.request.tenantId,
      seedResultNames.map!(n => r[n].get!long.to!string ~ " " ~ n).join(", ")));
  }, []);

  // ── PostgreSQL instances ───────────────────────────────────────────────
  app.command("plans", "[--tier=<tier>]", "List the service plans", (CliContext c) => listOf(c, "Plans",
      filtered(c, ["$orderby": "name"], "tier"), ["id", "name", "tier", "memoryGb", "storageGb", "maxConnections", "multiAzSupported", "available", "instances"]), ["tier"]);
  app.command("instances", "[--plan=<id>] [--region=<region>] [--status=<status>]", "List the instances", (CliContext c) => listOf(c, "Instances",
      filtered(c, ["$orderby": "name"], "plan", "region", "status"), ["id", "name", "planName", "hyperscaler", "region", "engineVersion", "memoryGb", "storageGb", "status", "bindings"]), ["plan", "region", "status"]);
  app.command("bindings", "[--instance=<id>] [--status=<status>]", "List the service bindings", (CliContext c) => listOf(c, "Bindings",
      filtered(c, ["$orderby": "name"], "instance", "status"), ["id", "name", "appId", "instanceName", "status", "sslMode", "expiresAt"]), ["instance", "status"]);
  app.command("configurations", "[--instance=<id>]", "List the engine settings", (CliContext c) => listOf(c, "Configurations",
      filtered(c, ["$orderby": "id"], "instance"), ["id", "instanceName", "maxConnections", "workMem", "sharedBuffersMb", "locale", "auditLogLevelsText"]), ["instance"]);
  app.command("backup-policies", "[--instance=<id>] [--status=<status>]", "List the backup policies", (CliContext c) => listOf(c, "BackupPolicies",
      filtered(c, ["$orderby": "id"], "instance", "status"), ["id", "instanceName", "status", "backupWindow", "retentionPeriod", "lastBackupAt", "nextBackupAt", "lastError"]), ["instance", "status"]);
  app.command("db-users", "[--instance=<id>] [--status=<status>]", "List the users inside the instances", (CliContext c) => listOf(c, "DatabaseUsers",
      filtered(c, ["$orderby": "username"], "instance", "status"), ["id", "username", "instanceName", "rolesText", "status"]), ["instance", "status"]);
  app.command("extensions", "[--instance=<id>] [--status=<status>]", "List the extensions", (CliContext c) => listOf(c, "Extensions",
      filtered(c, ["$orderby": "extensionName"], "instance", "status"), ["id", "extensionName", "extensionVersion", "schema", "instanceName", "status"]), ["instance", "status"]);
  app.command("maintenance-windows", "[--instance=<id>] [--status=<status>]", "List the maintenance windows", (CliContext c) => listOf(c, "MaintenanceWindows",
      filtered(c, ["$orderby": "id"], "instance", "status"), ["id", "instanceName", "dayOfWeek", "startHourUtc", "durationHours", "status", "nextMaintenanceAt"]), ["instance", "status"]);

  /// A command that runs an action on one resource: "<title> 'name' is <state>"
  void operation(string name, string what, string help, string action, string title, string label, string option = "",
    string parameter = "", string argument = "") {
    app.command(name, "<" ~ what ~ " id>" ~ (option.length ? " [--" ~ option ~ "=<" ~ argument ~ ">]" : ""), help,
      (CliContext c) {
      auto p = Json(["id": Json(c.operand(0, what ~ " id"))]);
      if (option.length && c.args.has(option))
        p[parameter] = c.args.opt(option);
      auto e = invoke(c, action, p);
      return c.done(e, title ~ " '" ~ e[label].get!string ~ "' is " ~ e["status"].get!string);
    }, option.length ? [option] : []);
  }

  operation("activate", "instance", "Activate an instance with its endpoint", "ActivateInstance", "Instance", "name", "host",
    "host", "host name");
  operation("start", "instance", "Start a stopped instance", "StartInstance", "Instance", "name");
  operation("stop", "instance", "Stop an instance", "StopInstance", "Instance", "name");
  operation("revoke", "binding", "Revoke a binding for good", "RevokeBinding", "Binding", "name");
  operation("backup", "policy", "Record a backup (failed with --error)", "RunBackup", "Backup of", "instanceName", "error",
    "errorMessage", "reason");
  operation("lock-db-user", "database user", "Lock a user inside an instance", "LockDatabaseUser", "Database user", "username");
  operation("unlock-db-user", "database user", "Unlock a user inside an instance", "UnlockDatabaseUser", "Database user",
    "username");
  operation("enable-extension", "extension", "Enable an extension", "EnableExtension", "Extension", "extensionName");
  operation("disable-extension", "extension", "Disable an extension", "DisableExtension", "Extension", "extensionName");
  operation("start-maintenance", "window", "Begin the maintenance of an instance", "StartMaintenance", "Maintenance of",
    "instanceName");
  operation("complete-maintenance", "window", "Complete the maintenance and plan the next one", "CompleteMaintenance",
    "Maintenance of", "instanceName");

  // ── tenants ─────────────────────────────────────────────────────────────
  app.command("tenants", "", "List the tenants (provider tenant only)", (CliContext c) => listOf(c, "Tenants", [
      "$orderby": "id"
    ], ["id", "name", "plan", "status", "instances", "instanceQuota", "bindings", "bindingQuota", "users", "userQuota"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (failures, overdue backups, quotas, locked users)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search plans, instances and everything in them, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "End expired bindings, remove old bindings and audit log entries",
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
