/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.datasphere_composer.presentation.cli.commands;

import uim.platform.datasphere_composer;
import uim.service.presentation.cli;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-datasphere-composer-cli";

CliApplication buildComposerCli(ComposerContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Datasphere Data Composer: providers, data products, unification rules, source configurations, runs, profiles, tenants, users, roles and the audit log",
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
  enum string[string] filterAttributes = ["provider": "providerId", "product": "dataProductId", "config": "configId",
    "type": "systemType", "rank": "qualityRank"];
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
    return c.done(r, format("Seeded tenant '%s': %d providers, %d data products, %d rules, %d records → %d profiles",
      c.request.tenantId, r["providers"].get!long, r["dataProducts"].get!long, r["rules"].get!long, r["records"].get!long,
      r["profiles"].get!long));
  }, []);

  // ── composition model ────────────────────────────────────────────────────
  app.command("providers", "[--type=<systemType>] [--status=<status>]", "List the data providers", (CliContext c) =>
    listOf(c, "Providers", filtered(c, ["$orderby": "name"], "type", "status"), ["id", "name", "systemType", "status",
      "region", "dataProductCount"]), ["type", "status"]);
  app.command("products", "[--provider=<id>] [--status=<status>]", "List the data products", (CliContext c) =>
    listOf(c, "Products", filtered(c, ["$orderby": "name"], "provider", "status"), ["id", "name", "providerName", "status",
      "enabled", "attributeCount", "recordCount"]), ["provider", "status"]);
  app.command("rules", "", "List the unification rules by priority", (CliContext c) =>
    listOf(c, "Rules", ["$orderby": "priority"], ["id", "priority", "name", "model", "identifierAttributesText", "unique",
      "triggerMerge", "preventMerge", "active"]), []);
  app.command("configs", "[--product=<id>] [--rank=<qualityRank>]", "List the source configurations", (CliContext c) =>
    listOf(c, "Configs", filtered(c, ["$orderby": "name"], "product", "rank"), ["id", "name", "dataProductName",
      "qualityRank", "timestampField", "enabled", "mappingCount"]), ["product", "rank"]);
  app.command("mappings", "<config id>", "List the attribute mappings of a source configuration", (CliContext c) =>
    listOf(c, "Mappings", ["$filter": eq("configId", c.operand(0, "config id")), "$orderby": "sortOrder"], ["id", "sortOrder",
      "sourceAttributeName", "targetAttributeName", "transformation", "active"]), []);
  app.command("records", "<data product id> [--top=<n>]", "List the source records of a data product", (CliContext c) =>
    listOf(c, "Records", ["$filter": eq("dataProductId", c.operand(0, "data product id")), "$top": c.args.opt("top", "50")],
      ["id", "externalId", "attributes"]), ["top"]);
  app.command("ingest", "<data product id> <file.json|-> [--key=<attribute>]",
    "Ingest records (a JSON array of objects) into a data product", (CliContext c) @trusted {
    import std.file : readText;
    import std.stdio : stdin;

    auto file = c.operand(1, "file");
    string text;
    if (file == "-")
      foreach (line; stdin.byLineCopy)
        text ~= line ~ "\n";
    else
      text = readText(file);
    auto r = invoke(c, "IngestRecords", Json(["dataProductId": Json(c.operand(0, "data product id")), "records": Json(text),
        "externalIdAttribute": Json(c.args.opt("key", ""))]));
    return c.done(r, format("%d records ingested", r["records"].get!long));
  }, ["key"]);
  app.command("profiles", "[--top=<n>]", "List the customer profiles", (CliContext c) =>
    listOf(c, "Profiles", ["$orderby": "name", "$top": c.args.opt("top", "50")], ["id", "name", "email", "phone", "city",
      "mergedRecords"]), ["top"]);
  app.command("runs", "[--top=<n>]", "List the composition runs (newest first)", (CliContext c) =>
    listOf(c, "Runs", ["$orderby": "startedAt desc", "$top": c.args.opt("top", "30")], ["id", "startedAt", "name", "status",
      "totalInputRecords", "createdProfiles", "mergedProfiles", "errors", "warnings"]), ["top"]);

  /// Print findings in the caller's language; exit code 1 on errors.
  int report(CliContext c, Json row, string head) @trusted {
    auto findings = parseJsonString(row["findings"].get!string);
    auto text = format("%s — %d error(s), %d warning(s)\n", head, row["errors"].get!long, row["warnings"].get!long);
    foreach (f; findings)
      text ~= format("  %-8s %s\n", f["severity"].get!string, f["message"].get!string);
    row["findings"] = findings;
    c.done(row, text.stripRight);
    return row["errors"].get!long == 0 ? 0 : 1;
  }

  app.command("check", "[--products=<id,id>]", "Check the composition configuration (exit code 1 on errors)",
    (CliContext c) => report(c, invoke(c, "CheckComposition", Json(["dataProductIds": Json(c.args.opt("products", ""))])),
      "check"), ["products"]);
  app.command("compose", "[--name=<name>] [--products=<id,id>]",
    "Run the composition: map, match and merge into customer profiles (exit code 1 on errors)", (CliContext c) {
    auto r = invoke(c, "StartRun", Json(["name": Json(c.args.opt("name", "")), "dataProductIds": Json(c.args.opt("products", ""))]));
    return report(c, r, format("run %s %s: %s — %d records → %d profiles (%d merged)", r["id"].get!string,
      r["name"].get!string, r["status"].get!string, r["totalInputRecords"].get!long, r["createdProfiles"].get!long,
      r["mergedProfiles"].get!long));
  }, ["name", "products"]);

  // ── tenants ─────────────────────────────────────────────────────────────
  app.command("tenants", "", "List the tenants (provider tenant only)", (CliContext c) => listOf(c, "Tenants", [
      "$orderby": "id"
    ], ["id", "name", "plan", "status", "dataProducts", "productQuota", "users", "userQuota"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (failed runs, outdated profiles, quotas, locked users)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search providers, data products, rules, configurations, profiles, runs, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "Remove old composition runs and audit log entries",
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
