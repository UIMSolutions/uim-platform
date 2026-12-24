/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.situation_automation.presentation.cli.commands;

import uim.platform.situation_automation;
import uim.service.presentation.cli;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-situation-automation-cli";

CliApplication buildSituationAutomationCli(SituationAutomationContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Situation Automation: situation templates, situations, actions, automation rules, tenants, users, roles and the audit log",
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
  enum string[string] filterAttributes = ["template": "situationTemplateId", "assignee": "assignedTo",
    "action": "actionId", "type": "actionType"];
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
    return c.done(r, format("Seeded tenant '%s': %d templates, %d situations, %d actions, %d rules",
      c.request.tenantId, r["templates"].get!long, r["situations"].get!long, r["actions"].get!long, r["rules"].get!long));
  }, []);

  // ── automation ──────────────────────────────────────────────────────────
  app.command("templates", "[--category=<category>] [--status=<draft|active|inactive>]", "List the situation templates",
    (CliContext c) => listOf(c, "SituationTemplates", filtered(c, ["$orderby": "name"], "category", "status"), ["id",
      "name", "category", "severity", "status", "openSituations", "rules", "automationPercent"]), ["category", "status"]);
  app.command("situations", "[--template=<id>] [--status=<status>] [--severity=<severity>] [--assignee=<user>]",
    "List the situations (newest first)", (CliContext c) => listOf(c, "Situations", filtered(c, [
      "$orderby": "createdAt desc"
    ], "template", "status", "severity", "assignee"), ["id", "name", "situationTemplateName", "severity", "status",
      "assignedTo", "dueAt"]), ["template", "status", "severity", "assignee"]);
  app.command("actions", "[--type=<action type>] [--status=<active|inactive>]", "List the action catalog",
    (CliContext c) => listOf(c, "SituationActions", filtered(c, ["$orderby": "name"], "type", "status"), ["id", "name",
      "actionType", "target", "status", "rules", "executions"]), ["type", "status"]);
  app.command("rules", "[--template=<id>] [--action=<id>] [--status=<active|inactive>]", "List the automation rules",
    (CliContext c) => listOf(c, "AutomationRules", filtered(c, ["$orderby": "priority"], "template", "action", "status"),
      ["id", "name", "situationTemplateName", "condition", "actionName", "priority", "autoResolve", "status", "executions"]),
    ["template", "action", "status"]);
  app.command("activate", "<template id>", "Activate a situation template", (CliContext c) {
    auto e = invoke(c, "ActivateTemplate", Json(["id": Json(c.operand(0, "template id"))]));
    return c.done(e, "Situation template '" ~ e["name"].get!string ~ "' is " ~ e["status"].get!string);
  }, []);
  app.command("deactivate", "<template id>", "Deactivate a situation template", (CliContext c) {
    auto e = invoke(c, "DeactivateTemplate", Json(["id": Json(c.operand(0, "template id"))]));
    return c.done(e, "Situation template '" ~ e["name"].get!string ~ "' is " ~ e["status"].get!string);
  }, []);
  app.command("report", "<template id> <title> [--entity=<key>] [--context=<json>] [--severity=<severity>]",
    "Report a situation (the rules of the template run at once)", (CliContext c) {
    auto p = Json(["situationTemplateId": Json(c.operand(0, "template id")), "name": Json(c.operand(1, "title"))]);
    foreach (option, member; ["entity": "entityId", "context": "contextData", "severity": "severity"])
      if (c.args.has(option))
        p[member] = c.args.opt(option);
    auto e = translated!Json(() => engine.create(c.request, "Situations", p));
    return c.done(e, "Situation '" ~ e["id"].get!string ~ "' is " ~ e["status"].get!string);
  }, ["entity", "context", "severity"]);
  app.command("assign", "<situation id> <user>", "Assign a situation to a processor", (CliContext c) {
    auto e = invoke(c, "AssignSituation", Json(["id": Json(c.operand(0, "situation id")), "user": Json(c.operand(1,
      "user"))]));
    return c.done(e, "Situation '" ~ e["name"].get!string ~ "' assigned to " ~ e["assignedTo"].get!string);
  }, []);
  app.command("resolve", "<situation id> [--action=<action id>] [--message=<text>]",
    "Resolve a situation, optionally running an action", (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "situation id")), "message": Json(c.args.opt("message", ""))]);
    if (c.args.has("action"))
      p["actionId"] = c.args.opt("action");
    auto e = invoke(c, "ResolveSituation", p);
    return c.done(e, "Situation '" ~ e["name"].get!string ~ "' resolved");
  }, ["action", "message"]);
  app.command("dismiss", "<situation id> [--message=<text>]", "Dismiss a situation", (CliContext c) {
    auto e = invoke(c, "DismissSituation", Json(["id": Json(c.operand(0, "situation id")), "message": Json(c.args.opt(
      "message", ""))]));
    return c.done(e, "Situation '" ~ e["name"].get!string ~ "' dismissed");
  }, ["message"]);
  app.command("escalate", "<situation id> [--message=<text>]", "Escalate a situation", (CliContext c) {
    auto e = invoke(c, "EscalateSituation", Json(["id": Json(c.operand(0, "situation id")), "message": Json(c.args.opt(
      "message", ""))]));
    return c.done(e, "Situation '" ~ e["name"].get!string ~ "' escalated");
  }, ["message"]);
  app.command("situation-status", "<situation id> <status> [--message=<text>]",
    "Change the state of a situation (open, inProgress, escalated, resolved, dismissed)", (CliContext c) {
    auto e = invoke(c, "SetSituationStatus", Json(["id": Json(c.operand(0, "situation id")), "status": Json(c.operand(1,
      "status")), "message": Json(c.args.opt("message", ""))]));
    return c.done(e, "Situation '" ~ e["name"].get!string ~ "' is " ~ e["status"].get!string);
  }, ["message"]);
  app.command("apply-rules", "<situation id>", "Run the first matching automation rule on a situation", (CliContext c) {
    auto e = invoke(c, "ApplyRules", Json(["id": Json(c.operand(0, "situation id"))]));
    return c.done(e, "Situation '" ~ e["name"].get!string ~ "' is " ~ e["status"].get!string ~ " (rule: "
      ~ (e["ruleName"].type == Json.Type.string ? e["ruleName"].get!string : "-") ~ ")");
  }, []);

  // ── tenants ─────────────────────────────────────────────────────────────
  app.command("tenants", "", "List the tenants (provider tenant only)", (CliContext c) => listOf(c, "Tenants", [
      "$orderby": "id"
    ], ["id", "name", "plan", "status", "templates", "templateQuota", "users", "userQuota"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (escalated, overdue and critical situations, quotas, locked users)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search templates, situations, actions, rules, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "Escalate overdue situations; remove old closed situations and audit log entries",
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
