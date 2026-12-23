/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.build_apps.presentation.cli.commands;

import uim.platform.build_apps;
import uim.service.presentation.cli;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-build-apps-cli";

CliApplication buildBuildAppsCli(BuildAppsContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Build Apps: applications, their content, UI components, builds, tenants, users, roles and the audit log",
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
  enum string[string] filterAttributes = ["type": "appType", "state": "buildState", "app": "applicationId",
    "target": "buildTarget"];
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
    return c.done(r, format("Seeded tenant '%s': %d applications, %d UI components, %d builds", c.request.tenantId,
      r["applications"].get!long, r["components"].get!long, r["builds"].get!long));
  }, []);

  // ── applications and builds ──────────────────────────────────────────────
  app.command("apps", "[--type=<type>] [--status=<status>] [--state=<notBuilt|succeeded|failed>]", "List the applications",
    (CliContext c) => listOf(c, "Applications", filtered(c, ["$orderby": "name"], "type", "status", "state"), ["id", "name",
      "appType", "status", "version", "pages", "buildState", "errors", "warnings"]), ["type", "status", "state"]);
  foreach (set, columns; [
      "pages": ["id", "sortOrder", "name", "route", "pageType", "isStartPage", "componentCount"],
      "entities": ["id", "name", "status", "primaryKey", "fieldCount"],
      "connections": ["id", "name", "connectionType", "status", "authMethod", "baseUrl", "complete"],
      "flows": ["id", "name", "trigger", "status", "pageId", "nodeCount"],
      "members": ["id", "userId", "displayName", "role", "status"]
    ])
    contentCommand(app, set, columns, (CliContext c, string entitySet, string[] shown) => listOf(c, entitySet, [
        "$filter": eq("applicationId", c.operand(0, "application id"))
      ], shown));
  app.command("components", "[--category=<category>] [--status=<status>]", "List the UI components", (CliContext c) =>
    listOf(c, "Components", filtered(c, ["$orderby": "name"], "category", "status"), ["id", "name", "category", "status",
      "version", "usedBy"]), ["category", "status"]);
  app.command("builds", "[--app=<id>] [--target=<target>] [--top=<n>]", "List the builds (newest first)", (CliContext c) =>
    listOf(c, "Builds", filtered(c, ["$orderby": "startedAt desc", "$top": c.args.opt("top", "30")], "app", "target"),
      ["id", "startedAt", "applicationName", "version", "buildTarget", "buildStatus", "deployStatus", "errors", "warnings"]),
    ["app", "target", "top"]);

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

  app.command("check", "<application id>", "Check an application (exit code 1 on errors)", (CliContext c) {
    auto id = c.operand(0, "application id");
    return report(c, invoke(c, "CheckApplication", Json(["id": Json(id)])), id);
  }, []);
  app.command("build", "<application id> [--target=<web|ios|android|webAndMobile>] [--version=<version>]",
    "Check and bundle an application (exit code 1 on errors)", (CliContext c) {
    auto p = Json(["applicationId": Json(c.operand(0, "application id"))]);
    if (c.args.has("target"))
      p["buildTarget"] = c.args.opt("target");
    if (c.args.has("version"))
      p["version"] = c.args.opt("version");
    auto b = invoke(c, "StartBuild", p);
    return report(c, b, format("build %s %s: %s", b["id"].get!string, b["name"].get!string, b["buildStatus"].get!string));
  }, ["target", "version"]);
  app.command("deploy", "<build id> [--url=<address>]", "Release a build", (CliContext c) {
    auto b = invoke(c, "DeployBuild", Json(["id": Json(c.operand(0, "build id")), "deployUrl": Json(c.args.opt("url", ""))]));
    return c.done(b, "Build '" ~ b["name"].get!string ~ "' deployed");
  }, ["url"]);
  app.command("withdraw", "<build id>", "Withdraw a released build", (CliContext c) {
    auto b = invoke(c, "WithdrawBuild", Json(["id": Json(c.operand(0, "build id"))]));
    return c.done(b, "Build '" ~ b["name"].get!string ~ "' withdrawn");
  }, []);
  app.command("bundle", "<build id>", "Print the bundle of a build", (CliContext c) {
    auto b = translated!AppBuild(() => container.ports.builds.get(TenantId(c.request.tenantId), AppBuildId(c.operand(0,
        "build id")), Caller.system(c.request.actor)));
    if (b.artifact.length == 0)
      translated!void(() { throw BuildAppsException.ruleViolation("rule.noArtifact", b.name); });
    c.print(parseJsonString(b.artifact).toPrettyString ~ "\n");
    return 0;
  }, []);

  // ── tenants ─────────────────────────────────────────────────────────────
  app.command("tenants", "", "List the tenants (provider tenant only)", (CliContext c) => listOf(c, "Tenants", [
      "$orderby": "id"
    ], ["id", "name", "plan", "status", "applications", "applicationQuota", "users", "userQuota"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (failed builds, quotas, locked users)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search applications, their content, UI components, builds, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "Remove old builds and audit log entries",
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

/// "pages <application id>" … — a command per kind of content.
private void contentCommand(CliApplication app, string name, string[] columns,
  int delegate(CliContext, string, string[]) @safe show) {
  enum string[string] sets = ["pages": "Pages", "entities": "DataEntities", "connections": "Connections", "flows": "Flows",
    "members": "Members"];
  auto set = sets[name];
  app.command(name, "<application id>", "List the " ~ name ~ " of an application", (CliContext c) => show(c, set, columns), []);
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
