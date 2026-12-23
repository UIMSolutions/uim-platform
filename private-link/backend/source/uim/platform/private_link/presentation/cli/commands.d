/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.private_link.presentation.cli.commands;

import uim.platform.private_link;
import uim.service.presentation.cli;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-private-link-cli";

CliApplication buildPrivateLinkCli(PrivateLinkContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Private Link: service instances, private endpoints, bindings, tenants, users, roles and the audit log",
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
  enum string[string] filterAttributes = ["provider": "iaasProvider", "instance": "serviceInstanceId",
    "app": "applicationId"];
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
    return c.done(r, format("Seeded tenant '%s': %d service instances, %d private endpoints, %d bindings",
      c.request.tenantId, r["instances"].get!long, r["endpoints"].get!long, r["bindings"].get!long));
  }, []);

  // ── connectivity ────────────────────────────────────────────────────────
  app.command("instances", "[--provider=<azure|aws|gcp>] [--status=<status>]", "List the service instances",
    (CliContext c) => listOf(c, "ServiceInstances", filtered(c, ["$orderby": "name"], "provider", "status"), ["id", "name",
      "iaasProvider", "region", "plan", "status", "endpoints", "activeBindings"]), ["provider", "status"]);
  app.command("endpoints", "[--instance=<id>] [--status=<status>]", "List the private endpoints", (CliContext c) =>
    listOf(c, "PrivateEndpoints", filtered(c, ["$orderby": "createdAt"], "instance", "status"), ["id", "name",
      "serviceInstanceName", "status", "privateIpAddress", "hostname", "port"]), ["instance", "status"]);
  app.command("bindings", "[--instance=<id>] [--app=<application id>] [--status=<active|revoked>]",
    "List the bindings (newest first)", (CliContext c) => listOf(c, "ServiceBindings", filtered(c, [
      "$orderby": "createdAt desc"
    ], "instance", "app", "status"), ["id", "name", "applicationId", "serviceInstanceName", "hostname", "port", "status"]),
    ["instance", "app", "status"]);
  app.command("approve", "<endpoint id> [--ip=<address>] [--host=<name>] [--port=<n>] [--provider-id=<id>]",
    "Approve the connection request of a private endpoint", (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "endpoint id"))]);
    foreach (option, parameter; ["ip": "privateIpAddress", "host": "hostname", "provider-id": "providerEndpointId",
        "message": "message"])
      if (c.args.has(option))
        p[parameter] = c.args.opt(option);
    if (c.args.has("port"))
      p["port"] = c.args.opt("port");
    auto e = invoke(c, "ApproveEndpoint", p);
    return c.done(e, "Private endpoint '" ~ e["name"].get!string ~ "' approved");
  }, ["ip", "host", "port", "provider-id", "message"]);
  app.command("reject", "<endpoint id> [--message=<text>]", "Reject the connection request of a private endpoint",
    (CliContext c) {
    auto e = invoke(c, "RejectEndpoint", Json(["id": Json(c.operand(0, "endpoint id")), "message": Json(c.args.opt("message",
      ""))]));
    return c.done(e, "Private endpoint '" ~ e["name"].get!string ~ "' rejected");
  }, ["message"]);
  app.command("endpoint-status", "<endpoint id> <status> [--message=<text>]",
    "Change the state of a private endpoint (ready, disconnected, failed, pendingAcceptance)", (CliContext c) {
    auto e = invoke(c, "SetEndpointStatus", Json(["id": Json(c.operand(0, "endpoint id")), "status": Json(c.operand(1,
      "status")), "message": Json(c.args.opt("message", ""))]));
    return c.done(e, "Private endpoint '" ~ e["name"].get!string ~ "' is " ~ e["status"].get!string);
  }, ["message"]);
  app.command("suspend", "<instance id> [--reason=<text>]", "Suspend a service instance", (CliContext c) {
    auto i = invoke(c, "SuspendInstance", Json(["id": Json(c.operand(0, "instance id")), "reason": Json(c.args.opt("reason",
      ""))]));
    return c.done(i, "Service instance '" ~ i["name"].get!string ~ "' suspended");
  }, ["reason"]);
  app.command("resume", "<instance id>", "Resume a suspended service instance", (CliContext c) {
    auto i = invoke(c, "ResumeInstance", Json(["id": Json(c.operand(0, "instance id"))]));
    return c.done(i, "Service instance '" ~ i["name"].get!string ~ "' is " ~ i["status"].get!string);
  }, []);
  app.command("resolve", "<instance id>", "Host name, IP address and port of the ready endpoint (exit code 1 if none)",
    (CliContext c) {
    auto e = invoke(c, "ResolveInstance", Json(["id": Json(c.operand(0, "instance id"))]));
    return c.done(e, format("%s %s:%d", e["hostname"].get!string, e["privateIpAddress"].get!string, e["port"].get!long));
  }, []);
  app.command("bind", "<instance id> <application id> [--name=<name>]", "Bind an application to a ready service instance",
    (CliContext c) {
    auto p = Json(["serviceInstanceId": Json(c.operand(0, "instance id")), "applicationId": Json(c.operand(1,
      "application id"))]);
    if (c.args.has("name"))
      p["name"] = c.args.opt("name");
    auto b = translated!Json(() => engine.create(c.request, "ServiceBindings", p));
    return c.done(b, "Bound '" ~ b["applicationId"].get!string ~ "': " ~ b["credentials"].get!string);
  }, ["name"]);
  app.command("revoke", "<binding id>", "Revoke a binding", (CliContext c) {
    auto b = invoke(c, "RevokeBinding", Json(["id": Json(c.operand(0, "binding id"))]));
    return c.done(b, "Binding '" ~ b["name"].get!string ~ "' revoked");
  }, []);

  // ── tenants ─────────────────────────────────────────────────────────────
  app.command("tenants", "", "List the tenants (provider tenant only)", (CliContext c) => listOf(c, "Tenants", [
      "$orderby": "id"
    ], ["id", "name", "plan", "status", "instances", "instanceQuota", "users", "userQuota"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (broken or pending endpoints, quotas, locked users)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search service instances, private endpoints, bindings, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "Remove old revoked bindings and audit log entries",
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
