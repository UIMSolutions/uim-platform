/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.keystore.presentation.cli.commands;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-keystore-cli";

CliApplication buildKstCli(KstContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Keystore: keystores, key entries, stored passwords, lookups, tenants, users, roles and the audit log",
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
  enum string[string] filterAttributes = ["type": "entryType", "account": "accountId", "application": "applicationId",
    "keystore": "keystoreId"];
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
    return c.done(r, format("Seeded tenant '%s': %d keystores, %d key entries, %d stored passwords", c.request.tenantId,
      r["keystores"].get!long, r["entries"].get!long, r["passwords"].get!long));
  }, []);

  // ── keystores ───────────────────────────────────────────────────────────
  app.command("keystores", "[--format=<jks|jceks|p12|pem>] [--level=<account|application|subscription>] "
    ~ "[--status=<active|disabled>] [--validity=<valid|expiring|expired>] [--account=<id>] [--application=<id>]",
    "List the keystores", (CliContext c) => listOf(c, "Keystores", filtered(c, ["$orderby": "name"], "format",
      "level", "status", "validity", "account", "application"), [
      "id", "name", "format", "level", "owner", "entryCount", "validity", "status", "lookups"
    ]), ["format", "level", "status", "validity", "account", "application"]);
  app.command("entries", "[--keystore=<id>] [--type=<type>] [--validity=<valid|expiring|expired>]",
    "List the key entries (certificates and keys with their validity)", (CliContext c) => listOf(c, "KeyEntries",
      filtered(c, ["$orderby": "validTo"], "keystore", "type", "validity"), [
      "id", "alias", "keystoreName", "entryType", "keyAlgorithm", "subject", "validTo", "validity", "daysLeft"
    ]), ["keystore", "type", "validity"]);
  app.command("passwords", "[--account=<id>] [--application=<id>] [--keystore=<id>]",
    "List the stored passwords (without their values)", (CliContext c) => listOf(c, "Passwords",
      filtered(c, ["$orderby": "alias"], "account", "application", "keystore"), [
      "id", "alias", "owner", "keystoreName", "reads", "lastReadAt"
    ]), ["account", "application", "keystore"]);
  app.command("upload", "<file> [--name=<name>] [--format=<jks|jceks|p12|pem>] [--level=<level>] [--account=<id>] "
    ~ "[--application=<id>] [--subscription=<id>] [--password=<secret>] [--description=<text>]",
    "Upload a keystore file (format from the extension unless given)", (CliContext c) @trusted {
    import std.base64 : Base64;
    import std.file : read;
    import std.path : baseName, extension;

    auto file = c.operand(0, "file");
    ubyte[] bytes;
    try
      bytes = cast(ubyte[]) read(file);
    catch (Exception e) {
      c.print("cannot read " ~ file ~ ": " ~ e.msg ~ "\n");
      return 2;
    }
    auto ext = file.extension.toLower.stripLeft('.');
    auto fmt = c.args.opt("format", ext == "pfx" ? "p12" : ["crt", "cer", "key"].canFind(ext) ? "pem" : ext);
    auto p = Json.emptyObject;
    p["name"] = c.args.opt("name", file.baseName);
    p["format"] = fmt;
    p["content"] = fmt == "pem" ? cast(string) bytes.idup : Base64.encode(bytes).idup;
    foreach (option, member; ["level": "level", "account": "accountId", "application": "applicationId",
        "subscription": "subscriptionId", "password": "password", "description": "description"])
      if (c.args.has(option))
        p[member] = c.args.opt(option);
    if (!c.args.has("level"))
      p["level"] = c.args.has("subscription") ? "subscription" : c.args.has("application") ? "application" : "account";
    auto r = translated!Json(() => engine.create(c.request, "Keystores", p));
    return c.done(r, format("Keystore '%s' (%s, %s) uploaded: %s", r["name"].get!string, r["format"].get!string,
      r["owner"].get!string, r["id"].get!string));
  }, ["name", "format", "level", "account", "application", "subscription", "password", "description"]);
  app.command("resolve", "<name> [--account=<id>] [--application=<id>] [--subscription=<id>]",
    "Look a keystore up like a consuming application (subscription → application → account)", (CliContext c) {
    auto p = Json(["name": Json(c.operand(0, "name"))]);
    foreach (option, parameter; ["account": "accountId", "application": "applicationId", "subscription": "subscriptionId"])
      if (c.args.has(option))
        p[parameter] = c.args.opt(option);
    auto r = invoke(c, "ResolveKeystore", p);
    return c.done(r, format("%s (%s) from %s level %s\nresolution: %s\nentries: %s", r["name"].get!string,
      r["format"].get!string, r["level"].get!string, r["owner"].get!string, r["trace"].get!string,
      r["entries"].get!string));
  }, ["account", "application", "subscription"]);
  app.command("download", "<keystore> [--file=<path>]", "Download a keystore file (stdout without --file)",
    (CliContext c) @trusted {
    import std.file : write;

    auto r = invoke(c, "DownloadKeystore", Json(["id": Json(c.operand(0, "keystore"))]));
    auto binary = isBinary(r["format"].get!string.to!KeystoreFormat);
    auto content = r["content"].get!string;
    if (!c.args.has("file")) {
      c.print(content ~ "\n"); // base64 for binary formats
      return 0;
    }
    if (binary)
      write(c.args.opt("file"), decodeBase64(content));
    else
      write(c.args.opt("file"), content);
    return c.done(Json(["id": r["id"], "file": Json(c.args.opt("file"))]), format("%s written to %s (%d bytes)",
      r["name"].get!string, c.args.opt("file"), r["sizeBytes"].get!long));
  }, ["file"]);
  app.command("password", "<alias> [--account=<id>] [--application=<id>]",
    "Read a stored password (application first, then the account)", (CliContext c) {
    auto p = Json(["alias": Json(c.operand(0, "alias"))]);
    foreach (option, parameter; ["account": "accountId", "application": "applicationId"])
      if (c.args.has(option))
        p[parameter] = c.args.opt(option);
    auto r = invoke(c, "ReadPassword", p);
    return c.done(r, r["password"].get!string);
  }, ["account", "application"]);

  // ── tenants ─────────────────────────────────────────────────────────────
  app.command("tenants", "", "List the tenants (provider tenant only)", (CliContext c) => listOf(c, "Tenants", [
      "$orderby": "id"
    ], ["id", "name", "plan", "status", "keystores", "keystoreQuota", "entries", "users"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (expiring key entries, disabled keystores, quotas, locked users)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search keystores, key entries, stored passwords, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "Count expired and expiring key entries, purge old log entries",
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
