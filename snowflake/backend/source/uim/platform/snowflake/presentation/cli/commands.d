/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.snowflake.presentation.cli.commands;

import uim.platform.snowflake;
import uim.service.presentation.cli;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-snowflake-cli";

CliApplication buildSnowflakeCli(SnowflakeContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Snowflake Connect: accounts, connectors, warehouses, databases, shares, roles, provisioning requests, tenants, users and the audit log",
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

  /// Filters of the --status / --account / --severity / … options.
  enum string[string] filterAttributes = ["account": "accountId", "connector": "connectorId"];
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

  // ── Snowflake accounts ──────────────────────────────────────────────────
  app.command("accounts", "[--region=<region>] [--status=<status>]", "List the Snowflake accounts", (CliContext c) => listOf(c, "Accounts",
      filtered(c, ["$orderby": "name"], "region", "status"), ["id", "name", "region", "status", "warehouses", "creditsPerHour", "databases", "shares"]), ["region", "status"]);
  app.command("connectors", "[--account=<id>] [--status=<status>]", "List the zero-copy connectors", (CliContext c) => listOf(c, "Connectors",
      filtered(c, ["$orderby": "name"], "account", "status"), ["id", "name", "accountName", "status", "bdcTenantId", "shares"]), ["account", "status"]);
  app.command("warehouses", "[--account=<id>] [--size=<size>] [--status=<status>]", "List the warehouses", (CliContext c) => listOf(c, "Warehouses",
      filtered(c, ["$orderby": "name"], "account", "size", "status"), ["id", "name", "accountName", "size", "status", "creditsPerHour", "autoSuspend"]), ["account", "size", "status"]);
  app.command("databases", "[--account=<id>] [--status=<status>]", "List the databases", (CliContext c) => listOf(c, "Databases",
      filtered(c, ["$orderby": "name"], "account", "status"), ["id", "name", "accountName", "status", "retentionDays", "restorableUntil"]), ["account", "status"]);
  app.command("shares", "[--account=<id>] [--connector=<id>] [--status=<status>]", "List the data product shares", (CliContext c) => listOf(c, "Shares",
      filtered(c, ["$orderby": "shareName"], "account", "connector", "status"), ["id", "shareName", "dataProductId", "accountName", "connectorName", "status", "tableCount", "lastSyncAt"]), ["account", "connector", "status"]);
  app.command("snowflake-roles", "[--account=<id>] [--active=<true|false>]", "List the roles inside the accounts", (CliContext c) => listOf(c, "SnowflakeRoles",
      filtered(c, ["$orderby": "name"], "account", "active"), ["id", "name", "accountName", "privilegesText", "active"]), ["account", "active"]);
  app.command("requests", "[--status=<status>]", "List the provisioning requests (newest first)", (CliContext c) => listOf(c, "ProvisioningRequests",
      filtered(c, ["$orderby": "createdAt desc"], "status"), ["id", "accountName", "region", "status", "requestedBy", "resultAccountName", "errorMessage"]), ["status"]);
  app.command("activate", "<account id> [--organization-url=<url>] [--activation-url=<url>]", "Activate an account", (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "account id"))]);
    if (c.args.has("organization-url"))
      p["organizationUrl"] = c.args.opt("organization-url");
    if (c.args.has("activation-url"))
      p["activationUrl"] = c.args.opt("activation-url");
    auto e = invoke(c, "ActivateAccount", p);
    return c.done(e, "Account '" ~ e["name"].get!string ~ "' is " ~ e["status"].get!string);
  }, ["organization-url", "activation-url"]);
  app.command("suspend", "<account id>", "Suspend an account and its warehouses", (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "account id"))]);
    auto e = invoke(c, "SuspendAccount", p);
    return c.done(e, "Account '" ~ e["name"].get!string ~ "' is " ~ e["status"].get!string);
  }, []);
  app.command("enroll", "<connector id> [--bdc-tenant=<id>]", "Enroll a zero-copy connector", (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "connector id"))]);
    if (c.args.has("bdc-tenant"))
      p["bdcTenantId"] = c.args.opt("bdc-tenant");
    auto e = invoke(c, "EnrollConnector", p);
    return c.done(e, "Connector '" ~ e["name"].get!string ~ "' is " ~ e["status"].get!string);
  }, ["bdc-tenant"]);
  app.command("start-warehouse", "<warehouse id>", "Start a warehouse", (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "warehouse id"))]);
    auto e = invoke(c, "StartWarehouse", p);
    return c.done(e, "Warehouse '" ~ e["name"].get!string ~ "' is " ~ e["status"].get!string);
  }, []);
  app.command("suspend-warehouse", "<warehouse id>", "Suspend a warehouse", (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "warehouse id"))]);
    auto e = invoke(c, "SuspendWarehouse", p);
    return c.done(e, "Warehouse '" ~ e["name"].get!string ~ "' is " ~ e["status"].get!string);
  }, []);
  app.command("drop-database", "<database id>", "Drop a database (restorable within its retention)", (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "database id"))]);
    auto e = invoke(c, "DropDatabase", p);
    return c.done(e, "Database '" ~ e["name"].get!string ~ "' is " ~ e["status"].get!string);
  }, []);
  app.command("restore-database", "<database id>", "Restore a dropped database", (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "database id"))]);
    auto e = invoke(c, "RestoreDatabase", p);
    return c.done(e, "Database '" ~ e["name"].get!string ~ "' is " ~ e["status"].get!string);
  }, []);
  app.command("sync", "<share id>", "Record a synchronization of a data product share", (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "share id"))]);
    auto e = invoke(c, "SyncShare", p);
    return c.done(e, "Share '" ~ e["shareName"].get!string ~ "' is " ~ e["status"].get!string);
  }, []);
  app.command("process", "<request id>", "Start processing a provisioning request", (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "request id"))]);
    auto e = invoke(c, "ProcessRequest", p);
    return c.done(e, "Request '" ~ e["accountName"].get!string ~ "' is " ~ e["status"].get!string);
  }, []);
  app.command("complete", "<request id> [--account=<id>]", "Complete a request (creates the account unless one is given)", (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "request id"))]);
    if (c.args.has("account"))
      p["resultAccountId"] = c.args.opt("account");
    auto e = invoke(c, "CompleteRequest", p);
    return c.done(e, "Request '" ~ e["accountName"].get!string ~ "' is " ~ e["status"].get!string);
  }, ["account"]);
  app.command("fail", "<request id> [--reason=<text>]", "Reject a provisioning request", (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "request id"))]);
    if (c.args.has("reason"))
      p["errorMessage"] = c.args.opt("reason");
    auto e = invoke(c, "FailRequest", p);
    return c.done(e, "Request '" ~ e["accountName"].get!string ~ "' is " ~ e["status"].get!string);
  }, ["reason"]);

  // ── tenants ─────────────────────────────────────────────────────────────
  app.command("tenants", "", "List the tenants (provider tenant only)", (CliContext c) => listOf(c, "Tenants", [
      "$orderby": "id"
    ], ["id", "name", "plan", "status", "accounts", "accountQuota", "warehouses", "warehouseQuota", "users", "userQuota"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (errors, waiting requests, quotas, locked users)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search accounts and everything in them, requests, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "Remove expired databases, old finished requests and audit log entries",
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
