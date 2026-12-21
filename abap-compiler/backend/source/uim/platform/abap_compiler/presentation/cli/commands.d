/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.abap_compiler.presentation.cli.commands;

import uim.platform.abap_compiler;
import uim.service.presentation.cli;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-abap-compiler-cli";

CliApplication buildAbapCli(AbapContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "ABAP compiler: programs, compilation jobs, syntax checks, tenants, users, roles and the audit log",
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
  enum string[string] filterAttributes = ["type": "programType", "state": "compileState", "package": "packageName",
    "program": "programId"];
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
    return c.done(r, format("Seeded tenant '%s': %d programs, %d compilation jobs", c.request.tenantId,
      r["programs"].get!long, r["jobs"].get!long));
  }, []);

  // ── programs and the compiler ────────────────────────────────────────────
  app.command("programs", "[--type=<type>] [--state=<notCompiled|succeeded|failed>] [--package=<name>]",
    "List the programs", (CliContext c) => listOf(c, "Programs", filtered(c, ["$orderby": "name"], "type", "state",
      "package"), ["id", "name", "title", "programType", "packageName", "sourceLines", "compileState", "errors",
      "warnings"]), ["type", "state", "package"]);
  app.command("jobs", "[--program=<id>] [--status=<succeeded|failed>] [--top=<n>]",
    "List the compilation jobs (newest first)", (CliContext c) => listOf(c, "Jobs", filtered(c, [
      "$orderby": "startedAt desc", "$top": c.args.opt("top", "30")
    ], "program", "status"), ["id", "startedAt", "programName", "status", "errors", "warnings", "statements",
      "durationMicros"]), ["program", "status", "top"]);

  /// Print a job: its diagnostics in the caller's language, optionally the IR.
  int report(CliContext c, Json job, bool withCode) @trusted {
    auto diagnostics = parseJsonString(job["diagnostics"].get!string);
    string text = format("%s: %s — %d error(s), %d warning(s), %d statement(s), %d µs\n",
      job["programName"].type == Json.Type.string ? job["programName"].get!string : "(source)",
      job["status"].get!string, job["errors"].get!long, job["warnings"].get!long, job["statements"].get!long,
      job["durationMicros"].get!long);
    foreach (d; diagnostics)
      text ~= format("  %s %s line %d:%d  %s\n", d["severity"].get!string, d["code"].get!string,
        d["line"].get!long, d["column"].get!long, d["message"].get!string);
    if (withCode && job["generatedCode"].get!string.length)
      text ~= job["generatedCode"].get!string ~ "\n";
    job["diagnostics"] = diagnostics;
    c.done(job, text.stripRight);
    return job["status"].get!string == "succeeded" ? 0 : 1;
  }

  /// The source of a file operand.
  string sourceOf(CliContext c) @trusted {
    import std.file : readText;

    auto file = c.operand(0, "file");
    return readText(file);
  }

  app.command("compile", "<file> [--type=<type>] [--name=<name>] [--ir]",
    "Compile an ABAP source file (exit code 1 on errors); --ir prints the intermediate code", (CliContext c) {
    auto p = Json(["sourceCode": Json(sourceOf(c))]);
    if (c.args.has("type"))
      p["programType"] = c.args.opt("type");
    if (c.args.has("name"))
      p["programName"] = c.args.opt("name");
    return report(c, invoke(c, "Compile", p), c.args.has("ir"));
  }, ["type", "name", "ir"]);
  app.command("check", "<file> [--type=<type>]", "Syntax check of an ABAP source file (exit code 1 on errors)",
    (CliContext c) {
    auto p = Json(["sourceCode": Json(sourceOf(c)), "checkOnly": Json(true)]);
    if (c.args.has("type"))
      p["programType"] = c.args.opt("type");
    return report(c, invoke(c, "Compile", p), false);
  }, ["type"]);
  app.command("build", "<program id> [--check] [--ir]", "Compile a program of the repository", (CliContext c) =>
    report(c, invoke(c, "Compile", Json(["programId": Json(c.operand(0, "program id")),
      "checkOnly": Json(c.args.has("check"))])), c.args.has("ir")), ["check", "ir"]);
  app.command("import", "<file> [--name=<name>] [--title=<text>] [--type=<type>] [--package=<name>]",
    "Store an ABAP source file as a program (name from the file unless given)", (CliContext c) @trusted {
    import std.path : baseName, stripExtension;

    auto p = Json.emptyObject;
    p["name"] = c.args.opt("name", c.operand(0, "file").baseName.stripExtension.toUpper);
    p["sourceCode"] = sourceOf(c);
    foreach (option, member; ["title": "title", "type": "programType", "package": "packageName"])
      if (c.args.has(option))
        p[member] = c.args.opt(option);
    auto r = translated!Json(() => engine.create(c.request, "Programs", p));
    return c.done(r, format("Program '%s' stored: %s", r["name"].get!string, r["id"].get!string));
  }, ["name", "title", "type", "package"]);

  // ── tenants ─────────────────────────────────────────────────────────────
  app.command("tenants", "", "List the tenants (provider tenant only)", (CliContext c) => listOf(c, "Tenants", [
      "$orderby": "id"
    ], ["id", "name", "plan", "status", "programs", "programQuota", "users", "userQuota"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (failed compilations, quotas, locked users)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search programs (names, titles, source), jobs, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "Remove old compilation jobs and audit log entries",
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
