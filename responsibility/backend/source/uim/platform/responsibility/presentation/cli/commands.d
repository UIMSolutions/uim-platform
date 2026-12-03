/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.responsibility.presentation.cli.commands;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-responsibility-cli";

CliApplication buildRspCli(RspContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Responsibility management: teams, members, functions, contexts, rules, definitions, agent determination, users, roles and the audit log",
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

  /// Filters of the --team / --context / --status options.
  string[string] filtered(CliContext c, string[string] options, string[] names...) {
    string[] filters;
    foreach (n; names)
      if (c.args.has(n))
        filters ~= eq(n == "team" ? "teamId" : n == "context" ? "contextId" : n, c.args.opt(n));
    if (filters.length)
      options["$filter"] = filters.join(" and ");
    return options;
  }

  /// "ada (Ada Ap) · responsible · approver · ap" per agent.
  int determined(CliContext c, Json r) {
    auto status = r["status"].get!string;
    string text = format("%s: %s", status, r["message"].type == Json.Type.string ? r["message"].get!string : "");
    if (r["agentDetailsText"].type == Json.Type.string && r["agentDetailsText"].get!string.length)
      text ~= "\n  " ~ r["agentDetailsText"].get!string.replace("\n", "\n  ");
    if (r["simulated"].type == Json.Type.bool_ && !r["simulated"].get!bool)
      text ~= "\n(logged as '" ~ r["id"].get!string ~ "')";
    c.done(r, text);
    return status == "success" ? 0 : 3;
  }

  /// Parameters of determine / simulate.
  Json determination(CliContext c, bool simulate) {
    auto p = Json.emptyObject;
    auto target = c.operand(0, "context or object type");
    if (isValidObjectType(target) && target.canFind('.'))
      p["objectType"] = target;
    else
      p["contextId"] = target;
    if (c.args.has("object"))
      p["objectId"] = c.args.opt("object");
    if (c.args.has("attributes"))
      p["attributes"] = c.args.opt("attributes");
    if (c.args.has("roles"))
      p["roles"] = c.args.opt("roles");
    if (simulate && c.args.has("at"))
      p["at"] = c.args.opt("at");
    if (!simulate)
      p["callerApp"] = c.args.opt("caller", "cli");
    return p;
  }

  app.command("stats", "", "Show the statistics of the tenant", (CliContext c) {
    auto row = engine.read(c.request, "Statistics", "");
    auto set = engine.model.find("Statistics");
    return c.emit(row, TextTable.keyValue(row, set.propertyNames, (string n) => set.labelOf(n)));
  }, []);
  app.command("seed", "", "Create the demo content in an empty tenant", (CliContext c) {
    auto r = invoke(c, "SeedDemoData", Json.emptyObject);
    return c.done(r, format("Seeded tenant '%s': %d categories, %d team types, %d teams, %d members, %d functions, %d contexts, %d rules, %d definitions, %d determinations",
      c.request.tenantId, r["categories"].get!long, r["teamTypes"].get!long, r["teams"].get!long,
      r["members"].get!long, r["functions"].get!long, r["contexts"].get!long, r["rules"].get!long,
      r["definitions"].get!long, r["determinations"].get!long));
  }, []);
  app.command("teams", "[--status=<status>]", "List the teams with their hierarchy", (CliContext c) =>
    listOf(c, "Teams", filtered(c, ["$orderby": "path"], "status"), [
      "id", "path", "status", "teamTypeName", "scope", "scopeValue", "validMemberCount"
    ]), ["status"]);
  app.command("team-status", "<team> <active|inactive|archived>", "Set the status of a team", (CliContext c) {
    auto r = invoke(c, "SetTeamStatus", Json(["id": Json(c.operand(0, "team")), "status": Json(c.operand(1, "status"))]));
    return c.done(r, format("team '%s' is %s", r["id"].get!string, r["status"].get!string));
  }, []);
  app.command("members", "[--team=<id>] [--role=<raci role>]", "List the team members", (CliContext c) =>
    listOf(c, "Members", filtered(c, ["$orderby": "teamId,displayName"], "team", "role"), [
      "id", "teamId", "userId", "displayName", "role", "functionName", "validTo", "valid"
    ]), ["team", "role"]);
  app.command("add-member", "<team> <user> [--role=<raci role>] [--function=<id>] [--name=<display name>] [--valid-to=<date>]",
    "Add a user to a team", (CliContext c) {
    auto p = Json(["teamId": Json(c.operand(0, "team")), "userId": Json(c.operand(1, "user"))]);
    foreach (option, member; ["role": "role", "function": "functionId", "name": "displayName", "valid-to": "validTo",
        "valid-from": "validFrom", "email": "email"])
      if (c.args.has(option))
        p[member] = c.args.opt(option);
    auto r = translated!Json(() => engine.create(c.request, "Members", p));
    return c.done(r, format("'%s' is %s in team '%s' (%s)", r["userId"].get!string, r["role"].get!string,
      r["teamId"].get!string, r["id"].get!string));
  }, ["role", "function", "name", "valid-to", "valid-from", "email"]);
  app.command("functions", "", "List the member functions", (CliContext c) =>
    listOf(c, "Functions", ["$orderby": "name"], ["id", "name", "code", "status", "memberCount"]), []);
  app.command("contexts", "", "List the responsibility contexts", (CliContext c) =>
    listOf(c, "Contexts", ["$orderby": "name"], [
      "id", "name", "objectType", "status", "ruleCount", "definitionCount", "determinationCount"
    ]), []);
  app.command("rules", "[--context=<id>]", "List the responsibility rules (by priority)", (CliContext c) =>
    listOf(c, "Rules", filtered(c, ["$orderby": "contextId,priority"], "context", "status"), [
      "id", "contextId", "priority", "ruleType", "status", "teamName", "agentsText", "expression"
    ]), ["context", "status"]);
  app.command("rule-status", "<rule> <active|inactive|draft>", "Set the status of a rule", (CliContext c) {
    auto r = invoke(c, "SetRuleStatus", Json(["id": Json(c.operand(0, "rule")), "status": Json(c.operand(1, "status"))]));
    return c.done(r, format("rule '%s' is %s", r["id"].get!string, r["status"].get!string));
  }, []);
  app.command("definitions", "[--context=<id>]", "List the responsibility definitions", (CliContext c) =>
    listOf(c, "Definitions", filtered(c, ["$orderby": "contextId,priority"], "context", "status"), [
      "id", "contextId", "scope", "scopeValue", "ruleName", "teamName", "validFrom", "validTo", "effective"
    ]), ["context", "status"]);
  app.command("determine", "<context | object type> [--object=<id>] [--attributes=<json>] [--roles=<r1,r2>] [--caller=<app>]",
    "Determine the responsible agents of a business object (logged; exit code 3 without agents)", (CliContext c) =>
    determined(c, invoke(c, "DetermineAgents", determination(c, false))), ["object", "attributes", "roles", "caller"]);
  app.command("simulate", "<context | object type> [--object=<id>] [--attributes=<json>] [--roles=<r1,r2>] [--at=<date>]",
    "Simulate a determination (nothing is logged)", (CliContext c) =>
    determined(c, invoke(c, "SimulateDetermination", determination(c, true))), ["object", "attributes", "roles", "at"]);
  app.command("determinations", "[--context=<id>] [--status=<status>] [--top=<n>]",
    "Show the determination log (newest first)", (CliContext c) =>
    listOf(c, "DeterminationLogs", filtered(c, ["$orderby": "createdAt desc", "$top": c.args.opt("top", "30")],
      "context", "status"), ["createdAt", "contextId", "objectId", "status", "agentsText", "ruleId", "callerApp"]),
    ["context", "status", "top"]);
  app.command("purge-determinations", "", "Remove determinations beyond the retention", (CliContext c) =>
    show(c, invoke(c, "PurgeDeterminationLogs", Json.emptyObject)), []);
  app.command("housekeeping", "", "Purge old log entries and determinations, remove expired memberships and definitions", (CliContext c) =>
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
