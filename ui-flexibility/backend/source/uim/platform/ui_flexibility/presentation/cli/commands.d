/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the flexibility and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.ui_flexibility.presentation.cli.commands;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-ui-flexibility-cli";

CliApplication buildFlxCli(FlxContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "UI Flexibility administration: applications, changes, variants, drafts and versions, personalization, "
    ~ "flex data, users, roles and the audit log", output);
  app.defaultTenant = config.defaultTenant;
  app.defaultUser = "cli";
  app.globalOption("tenant", "<id>", "tenant to operate on (default: " ~ app.defaultTenant ~ ")");
  app.globalOption("user", "<id>", "user for personalization commands (default: cli)");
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

  app.command("stats", "", "Show the statistics of the tenant", (CliContext c) {
    auto row = engine.read(c.request, "Statistics", "");
    auto set = engine.model.find("Statistics");
    return c.emit(row, TextTable.keyValue(row, set.propertyNames, (string n) => set.labelOf(n)));
  }, []);
  app.command("seed", "", "Create the demo content in an empty tenant", (CliContext c) {
    auto r = invoke(c, "SeedDemoData", Json.emptyObject);
    return c.done(r, format("Seeded tenant '%s': %d applications, %d changes, %d variants, %d versions, %d personalizations",
      c.request.tenantId, r["applications"].get!long, r["changes"].get!long, r["variants"].get!long,
      r["versions"].get!long, r["personalizations"].get!long));
  }, []);
  app.command("apps", "[--status=<active|inactive>]", "List the registered applications", (CliContext c) {
    string[string] options = ["$orderby": "name"];
    if (c.args.has("status"))
      options["$filter"] = eq("status", c.args.opt("status"));
    return listOf(c, "Applications", options, ["id", "name", "status", "activeVersionNumber", "hasDraft",
      "changeCount", "variantCount"]);
  }, ["status"]);
  app.command("versions", "<application>", "List the versions of an application (newest first)", (CliContext c) =>
    listOf(c, "Versions", [
      "$filter": eq("applicationId", c.operand(0, "application")), "$orderby": "versionNumber desc"
    ], ["id", "versionNumber", "title", "status", "changeCount", "variantCount", "activatedAt", "activatedBy"]), []);
  app.command("changes", "<application> [--layer=<layer>]", "List the changes of an application", (CliContext c) {
    auto filter = eq("applicationId", c.operand(0, "application"));
    if (c.args.has("layer"))
      filter ~= " and " ~ eq("layer", c.args.opt("layer").toUpper);
    return listOf(c, "Changes", ["$filter": filter, "$orderby": "createdAt"], ["id", "layer", "changeType", "selector",
      "versionStatus", "userId"]);
  }, ["layer"]);
  app.command("open-draft", "<application>", "Open the draft of an application (a copy of the active version)",
    (CliContext c) {
    auto r = invoke(c, "OpenDraft", Json(["applicationId": Json(c.operand(0, "application"))]));
    return c.done(r, format("draft '%s' of '%s' (%d changes, %d variants)", r["id"].get!string,
      r["applicationId"].get!string, r["changeCount"].get!long, r["variantCount"].get!long));
  }, []);
  app.command("activate", "<version | application> [--title=<text>]",
    "Activate a draft (by version id or application) or reactivate an inactive version", (CliContext c) @trusted {
    auto target = c.operand(0, "version or application");
    auto id = target;
    if (engine.query(c.request, "Applications", ["$filter": eq("id", target)]).total > 0) {
      auto drafts = engine.query(c.request, "Versions", [
        "$filter": eq("applicationId", target) ~ " and " ~ eq("status", "draft")
      ]);
      if (drafts.total == 0)
        throw FlxException.notFound("draft", target);
      id = drafts.rows[0]["id"].get!string;
    }
    auto p = Json(["id": Json(id)]);
    if (c.args.has("title"))
      p["title"] = c.args.opt("title");
    auto r = invoke(c, "ActivateVersion", p);
    return c.done(r, format("version %d of '%s' is active (%s)", r["versionNumber"].get!long,
      r["applicationId"].get!string, r["id"].get!string));
  }, ["title"]);
  app.command("discard", "<application>", "Discard the draft of an application", (CliContext c) {
    auto r = invoke(c, "DiscardDraft", Json(["applicationId": Json(c.operand(0, "application"))]));
    return c.done(r, format("draft '%s' discarded (%d changes, %d variants)", r["versionId"].get!string,
      r["changes"].get!long, r["variants"].get!long));
  }, []);
  app.command("flex-data", "<application> [--draft]", "Print the flex data of an application for --user",
    (CliContext c) @trusted {
    auto p = Json(["applicationId": Json(c.operand(0, "application"))]);
    if (c.args.has("draft"))
      p["draft"] = true;
    auto r = invoke(c, "LoadFlexData", p);
    c.print(r["payload"].get!string ~ "\n");
    return 0;
  }, ["draft"]);
  app.command("reset", "<application> [--for=<user>]", "Reset the personalization of a user for an application",
    (CliContext c) @trusted {
    auto p = Json(["applicationId": Json(c.operand(0, "application"))]);
    if (c.args.has("for"))
      p["userId"] = c.args.opt("for");
    auto r = invoke(c, "ResetPersonalization", p);
    return c.done(r, format("personalization of '%s' for '%s' reset: %d settings, %d changes, %d variants",
      r["userId"].get!string, r["applicationId"].get!string, r["personalizations"].get!long, r["changes"].get!long,
      r["variants"].get!long));
  }, ["for"]);
  app.command("logs", "[--severity=<info|warning|error>] [--category=<category>] [--top=<n>]",
    "Show the audit log (newest first)", (CliContext c) {
    string[string] options = ["$orderby": "createdAt desc", "$top": c.args.opt("top", "30")];
    string[] filters;
    if (c.args.has("severity"))
      filters ~= eq("severity", c.args.opt("severity"));
    if (c.args.has("category"))
      filters ~= eq("category", c.args.opt("category"));
    if (filters.length)
      options["$filter"] = filters.join(" and ");
    return listOf(c, "LogEntries", options, ["createdAt", "severity", "category", "eventType", "actor", "message"]);
  }, ["severity", "category", "top"]);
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
