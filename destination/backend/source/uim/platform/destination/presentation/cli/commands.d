/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.destination.presentation.cli.commands;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-destination-cli";

CliApplication buildDstCli(DstContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Destination: destinations, fragments, certificates, lookups, import/export, tenants, users, roles and the audit log",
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
  enum string[string] filterAttributes = ["type": "destinationType", "check": "checkStatus"];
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
    return c.done(r, format("Seeded tenant '%s': %d certificates, %d fragments, %d destinations", c.request.tenantId,
      r["certificates"].get!long, r["fragments"].get!long, r["destinations"].get!long));
  }, []);

  // ── destinations ────────────────────────────────────────────────────────
  app.command("destinations", "[--type=<HTTP|RFC|MAIL|LDAP|TCP>] [--status=<active|inactive>] [--check=<status>]",
    "List the destinations", (CliContext c) => listOf(c, "Destinations", filtered(c, ["$orderby": "name"], "type",
      "status", "check"), [
      "id", "name", "destinationType", "url", "authentication", "proxyType", "status", "checkStatus", "lookups"
    ]), ["type", "status", "check"]);
  app.command("fragments", "", "List the destination fragments", (CliContext c) => listOf(c, "Fragments", [
      "$orderby": "name"
    ], ["id", "name", "overrides", "destinationCount"]), []);
  app.command("certificates", "[--kind=<keystore|truststore>]", "List the certificates (validity, usage)",
    (CliContext c) => listOf(c, "Certificates", filtered(c, ["$orderby": "name"], "kind"), [
      "id", "name", "kind", "format", "subject", "validTo", "certificateStatus", "daysLeft", "usage"
    ]), ["kind"]);
  app.command("check", "<destination>", "Check the configuration and the connection of a destination",
    (CliContext c) {
    auto r = invoke(c, "CheckConnection", Json(["id": Json(c.operand(0, "destination"))]));
    return c.done(r, format("%s: %s — %s", r["name"].get!string, r["checkStatus"].get!string,
      r["checkMessage"].type == Json.Type.string ? r["checkMessage"].get!string : ""));
  }, []);
  app.command("find", "<name> [--instance=<id>] [--fragment=<name>] [--user-token=<jwt>]",
    "Look a destination up like a consuming application (credentials, auth tokens, certificates)", (CliContext c) {
    auto p = Json(["name": Json(c.operand(0, "name"))]);
    foreach (option, parameter; ["instance": "serviceInstance", "fragment": "fragment", "user-token": "userToken"])
      if (c.args.has(option))
        p[parameter] = c.args.opt(option);
    auto r = invoke(c, "FindDestination", p);
    c.print(r["response"].get!string ~ "\n");
    return 0;
  }, ["instance", "fragment", "user-token"]);
  app.command("export", "[--file=<path>]", "Export the destinations (SAP BTP format, without secrets)",
    (CliContext c) @trusted {
    import std.file : write;

    auto r = invoke(c, "ExportDestinations", Json.emptyObject);
    if (!c.args.has("file")) {
      c.print(r["content"].get!string ~ "\n");
      return 0;
    }
    write(c.args.opt("file"), r["content"].get!string ~ "\n");
    return c.done(Json(["count": r["count"], "file": Json(c.args.opt("file"))]), format("%d destinations exported to %s",
      r["count"].get!long, c.args.opt("file")));
  }, ["file"]);
  app.command("import", "<file> [--overwrite]", "Import destinations of the SAP BTP format", (CliContext c) @trusted {
    import std.file : readText;

    auto file = c.operand(0, "file");
    string content;
    try
      content = readText(file);
    catch (Exception e) {
      c.print("cannot read " ~ file ~ ": " ~ e.msg ~ "\n");
      return 2;
    }
    auto r = invoke(c, "ImportDestinations", Json(["content": Json(content), "overwrite": Json(c.args.has("overwrite"))]));
    if (r["errors"].get!string.length)
      c.print(r["errors"].get!string ~ "\n");
    return c.done(r, format("%d created, %d updated, %d skipped, %d failed", r["created"].get!long,
      r["updated"].get!long, r["skipped"].get!long, r["failed"].get!long));
  }, ["overwrite"]);

  // ── tenants ─────────────────────────────────────────────────────────────
  app.command("tenants", "", "List the tenants (provider tenant only)", (CliContext c) => listOf(c, "Tenants", [
      "$orderby": "id"
    ], ["id", "name", "plan", "status", "destinations", "destinationQuota", "certificates", "users"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (expiring certificates, failed checks, quotas, locked users)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search destinations, fragments, certificates, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "Count expiring certificates, re-check due destinations, purge old log entries",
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
