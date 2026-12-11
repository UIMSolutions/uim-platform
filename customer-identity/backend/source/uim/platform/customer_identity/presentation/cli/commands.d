/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.customer_identity.presentation.cli.commands;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-customer-identity-cli";

CliApplication buildCidCli(CidContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Customer Identity: customers, sessions, consents, identity providers, screen sets, site policies, applications, tenants, users, roles and the audit log",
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
  enum string[string] filterAttributes = ["customer": "customerId", "provider": "providerId", "statement": "statementId"];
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

  app.command("seed", "", "Create the demo content in a tenant without customers", (CliContext c) {
    auto r = invoke(c, "SeedDemoData", Json.emptyObject);
    return c.done(r, format("Seeded tenant '%s': %d consent statements, %d identity providers, %d screen sets, "
      ~ "%d customers, %d linked identities, %d consents, %d sessions, %d applications", c.request.tenantId,
      r["statements"].get!long, r["providers"].get!long, r["screenSets"].get!long, r["customers"].get!long,
      r["identities"].get!long, r["consents"].get!long, r["sessions"].get!long, r["applications"].get!long));
  }, []);

  // ── customers ───────────────────────────────────────────────────────────
  string customerLine(Json r) {
    return format("customer %s <%s>: %s", r["id"].get!string, r["email"].get!string, r["status"].get!string);
  }

  app.command("customers", "[--status=<status>] [--country=<code>] [--top=<n>]", "List the customers",
    (CliContext c) => listOf(c, "Customers", filtered(c, ["$orderby": "email", "$top": c.args.opt("top", "100")],
      "status", "country"), ["id", "email", "fullName", "country", "status", "emailVerified", "lastLoginAt"]),
    ["status", "country", "top"]);
  app.command("customer", "<customer>", "Show a customer with the state of every consent", (CliContext c) {
    auto id = c.operand(0, "customer");
    auto row = translated!Json(() => engine.read(c.request, "Customers", id));
    auto consents = engine.query(c.request, "Consents", ["$filter": eq("customerId", id)]).rows;
    c.emit(row, TextTable.keyValue(row, ["id", "email", "fullName", "status", "emailVerified", "source", "country",
        "locale", "segmentsText", "loginCount", "lastLoginAt", "activeSessions", "identityCount"]));
    if (!c.json && consents.length)
      c.print(TextTable.fromRows(consents, ["statementName", "statementVersion", "state", "grantedAt"]).render);
    return 0;
  }, []);
  app.command("register", "<email> <password> [--first=<name>] [--last=<name>] [--consents=<id,id>]",
    "Register a customer as the site would (Authenticate)", (CliContext c) {
    auto r = invoke(c, "RegisterCustomer", Json(["email": Json(c.operand(0, "email")),
        "password": Json(c.operand(1, "password")), "firstName": Json(c.args.opt("first", "")),
        "lastName": Json(c.args.opt("last", "")), "consents": Json(c.args.opt("consents", "terms,privacy")),
        "ipAddress": Json("127.0.0.1"), "userAgent": Json(cliProgram)]));
    return c.done(r, format("customer %s registered (%s)%s", r["customerId"].get!string, r["status"].get!string,
      r["code"].type == Json.Type.string ? ", verification code " ~ r["code"].get!string : ""));
  }, ["first", "last", "consents"]);
  app.command("login", "<email> <password>", "Log a customer in (Authenticate): prints the session token",
    (CliContext c) {
    auto r = invoke(c, "LoginCustomer", Json(["email": Json(c.operand(0, "email")),
        "password": Json(c.operand(1, "password")), "ipAddress": Json("127.0.0.1"), "userAgent": Json(cliProgram)]));
    return c.done(r, r["token"].get!string);
  }, []);
  void careCommand(string command, string action, string description, bool withReason = false) {
    app.command(command, "<customer>" ~ (withReason ? " [--reason=<text>]" : ""), description, (CliContext c) {
      auto p = Json(["id": Json(c.operand(0, "customer"))]);
      if (withReason)
        p["reason"] = c.args.opt("reason", "");
      auto r = invoke(c, action, p);
      return c.done(r, "id" in r ? customerLine(r) : r.toString);
    }, withReason ? ["reason"] : []);
  }

  careCommand("lock", "LockCustomer", "Lock a customer and end the sessions (Support)", true);
  careCommand("unlock-customer", "UnlockCustomer", "Unlock a customer (Support)");
  careCommand("verify", "VerifyCustomer", "Confirm the e-mail address of a customer (Support)");
  careCommand("reset", "SendPasswordReset", "Send a password reset code to a customer (Support)");
  careCommand("revoke", "RevokeCustomerSessions", "End every session of a customer (Support)", true);
  app.command("export", "<customer>", "Print all data of a customer (right of access)", (CliContext c) @trusted {
    auto r = invoke(c, "ExportCustomer", Json(["id": Json(c.operand(0, "customer"))]));
    c.print(r["content"].get!string ~ "\n");
    return 0;
  }, []);
  app.command("erase", "<customer>", "Erase a customer with all data (right to erasure)", (CliContext c) {
    auto id = c.operand(0, "customer");
    translated!void(() { engine.remove(c.request, "Customers", id); });
    return c.done(Json(["id": Json(id)]), "customer " ~ id ~ " erased");
  }, []);
  app.command("sessions", "[--customer=<id>] [--status=<status>]", "List the customer sessions (newest first)",
    (CliContext c) => listOf(c, "Sessions", filtered(c, ["$orderby": "startedAt desc", "$top": "100"], "customer",
      "status"), ["id", "customerEmail", "method", "device", "ipAddress", "status", "startedAt"]),
    ["customer", "status"]);
  app.command("activity", "[--customer=<id>] [--top=<n>]", "Show the customer activity (newest first)",
    (CliContext c) => listOf(c, "CustomerEvents", filtered(c, ["$orderby": "createdAt desc",
      "$top": c.args.opt("top", "30")], "customer"), ["createdAt", "customerEmail", "action", "success", "ipAddress",
      "details"]), ["customer", "top"]);
  app.command("consents", "[--customer=<id>] [--statement=<id>] [--state=<state>]", "List the consent records",
    (CliContext c) => listOf(c, "Consents", filtered(c, ["$orderby": "statementId"], "customer", "statement", "state"),
      ["customerEmail", "statementName", "statementVersion", "state", "source", "grantedAt", "withdrawnAt"]),
    ["customer", "statement", "state"]);

  // ── configuration ───────────────────────────────────────────────────────
  app.command("statements", "", "List the consent statements", (CliContext c) => listOf(c, "ConsentStatements", [
      "$orderby": "name"
    ], ["id", "name", "consentType", "version", "required", "active", "granted", "outdated"]), []);
  app.command("providers", "", "List the identity providers", (CliContext c) => listOf(c, "IdentityProviders", [
      "$orderby": "name"
    ], ["id", "name", "providerType", "status", "allowRegistration", "linkedIdentities", "lastLoginAt"]), []);
  app.command("screensets", "", "List the screen sets", (CliContext c) => listOf(c, "ScreenSets", [
      "$orderby": "name"
    ], ["id", "name", "flow", "version", "status", "publishedAt"]), []);
  app.command("publish", "<screen set>", "Publish a screen set", (CliContext c) =>
    show(c, invoke(c, "PublishScreenSet", Json(["id": Json(c.operand(0, "screen set"))]))), []);
  app.command("policies", "", "List the site policies", (CliContext c) => listOf(c, "SitePolicies", [
      "$orderby": "name"
    ], ["id", "name", "active", "passwordMinLength", "passwordStrength", "mfaRequired", "sessionMinutes"]), []);
  app.command("activate", "<policy>", "Activate a site policy", (CliContext c) =>
    show(c, invoke(c, "ActivatePolicy", Json(["id": Json(c.operand(0, "policy"))]))), []);
  app.command("applications", "", "List the applications (client credentials)", (CliContext c) => listOf(c,
      "ServiceAccounts", ["$orderby": "id"], ["id", "name", "scopesText", "status", "expiresAt", "lastUsedAt"]), []);
  app.command("secret", "<application>", "Create a new secret for an application (shown once)", (CliContext c) {
    auto r = invoke(c, "RotateSecret", Json(["id": Json(c.operand(0, "application"))]));
    return c.done(r, r["secret"].get!string);
  }, []);

  // ── tenants ─────────────────────────────────────────────────────────────
  app.command("tenants", "", "List the tenants (provider tenant only)", (CliContext c) => listOf(c, "Tenants", [
      "$orderby": "id"
    ], ["id", "name", "plan", "status", "customers", "customerQuota", "providers", "users"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (locked customers, failed logins, outdated consents, quotas)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search customers, identities, providers, screen sets, policies, statements, applications, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "Expire sessions, remove unverified registrations, purge old activity and log entries",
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
