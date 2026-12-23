/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.health_fhir.presentation.cli.commands;

import uim.platform.health_fhir;
import uim.service.presentation.cli;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-health-fhir-cli";

CliApplication buildHealthFhirCli(HealthFhirContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Health FHIR: patients, their records, master data, tenants, users, roles and the audit log",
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
  enum string[string] filterAttributes = ["patient": "patientId"];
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

  app.command("seed", "", "Create the demo data in an empty tenant", (CliContext c) {
    auto r = invoke(c, "SeedDemoData", Json.emptyObject);
    return c.done(r, format("Seeded tenant '%s': %d patients, %d records, %d practitioners, %d organizations, %d medications",
      c.request.tenantId, r["patients"].get!long, r["records"].get!long, r["practitioners"].get!long,
      r["organizations"].get!long, r["medications"].get!long));
  }, []);

  // ── patients, records and master data ────────────────────────────────────
  app.command("patients", "[--gender=<gender>] [--active=<true|false>]", "List the patients", (CliContext c) =>
    listOf(c, "Patients", filtered(c, ["$orderby": "displayName"], "gender", "active"), ["id", "displayName", "birthDate",
      "gender", "identifier", "city", "active"]), ["gender", "active"]);
  app.command("encounters", "[--patient=<id>] [--status=<status>]", "List the encounters (newest first)", (CliContext c) =>
    listOf(c, "Encounters", filtered(c, ["$orderby": "startsAt desc"], "patient", "status"), ["id", "startsAt", "patientName",
      "encounterClass", "encounterType", "status", "practitionerName"]), ["patient", "status"]);
  app.command("conditions", "[--patient=<id>] [--current=<true|false>]", "List the conditions", (CliContext c) =>
    listOf(c, "Conditions", filtered(c, ["$orderby": "patientName"], "patient", "current"), ["id", "patientName", "displayName",
      "code", "clinicalStatus", "verificationStatus", "onsetAt"]), ["patient", "current"]);
  app.command("observations", "[--patient=<id>] [--critical=<true|false>] [--abnormal=<true|false>] [--top=<n>]",
    "List the observations (newest first)", (CliContext c) => listOf(c, "Observations", filtered(c, [
      "$orderby": "effectiveAt desc", "$top": c.args.opt("top", "50")
    ], "patient", "critical", "abnormal"), ["id", "effectiveAt", "patientName", "displayName", "result", "interpretation",
      "status"]), ["patient", "critical", "abnormal", "top"]);
  app.command("prescriptions", "[--patient=<id>] [--status=<status>]", "List the medication requests (newest first)",
    (CliContext c) => listOf(c, "MedicationRequests", filtered(c, ["$orderby": "authoredAt desc"], "patient", "status"), ["id",
      "authoredAt", "patientName", "displayName", "doNotPerform", "dosage", "status"]), ["patient", "status"]);
  app.command("practitioners", "", "List the practitioners", (CliContext c) => listOf(c, "Practitioners", [
      "$orderby": "displayName"
    ], ["id", "displayName", "qualification", "identifier", "active"]), []);
  app.command("organizations", "", "List the organizations", (CliContext c) => listOf(c, "Organizations", [
      "$orderby": "displayName"
    ], ["id", "displayName", "organizationType", "partOfName", "city", "active"]), []);
  app.command("medications", "[--expired=<true|false>]", "List the medications", (CliContext c) => listOf(c, "Medications",
      filtered(c, ["$orderby": "displayName"], "expired"), ["id", "displayName", "code", "form", "lotNumber", "expiresAt",
      "expired", "status"]), ["expired"]);

  // ── FHIR ────────────────────────────────────────────────────────────────
  IFhirResource resourceOf(string type) {
    if (auto port = type in container.ports.fhir)
      return *port;
    throw HealthFhirException.invalid("error.unknownType", type, fhirTypes.join(", "));
  }

  app.command("fhir", "<type>[/<id>] [\"<search>\"]", "Print resources as FHIR JSON (search: \"patient=john&code=2823-3\")",
    (CliContext c) @trusted {
    auto parts = c.operand(0, "type").split("/");
    auto t = TenantId(c.request.tenantId);
    auto me = Caller.system(c.request.actor);
    auto j = translated!Json(() {
      auto port = resourceOf(parts[0]);
      if (parts.length > 1)
        return port.read(t, parts[1], me).resource;
      auto r = port.search(t, fhirParametersOf(c.operands.length > 1 ? c.operands[1] : ""), false, 1000, me);
      return searchBundle("", port.resourceType, r);
    });
    c.print(j.toPrettyString ~ "\n");
    return 0;
  }, []);
  app.command("import", "<file>", "Create or replace the resources of a FHIR JSON file (a resource or a Bundle)",
    (CliContext c) @trusted {
    import std.file : readText;

    auto j = parseJsonString(readText(c.operand(0, "file")));
    Json[] resources = [j];
    if (memberOfJson(j, "resourceType") == "Bundle")
      resources = "entry" in j ? j["entry"].get!(Json[]).map!(e => e["resource"]).array : null;
    auto t = TenantId(c.request.tenantId);
    auto me = Caller.system(c.request.actor);
    int created, updated;
    foreach (resource; importOrder(resources))
      translated!void(() {
        auto port = resourceOf(memberOfJson(resource, "resourceType"));
        auto id = memberOfJson(resource, "id");
        auto r = id.length ? port.saveResource(t, id, resource, "", me) : port.createResource(t, resource, me);
        (r.created ? created : updated)++;
      });
    return c.done(Json(["created": Json(created), "updated": Json(updated)]), format("%d resources created, %d replaced", created,
      updated));
  }, []);

  // ── tenants ─────────────────────────────────────────────────────────────
  app.command("tenants", "", "List the tenants (provider tenant only)", (CliContext c) => listOf(c, "Tenants", [
      "$orderby": "id"
    ], ["id", "name", "plan", "status", "patients", "patientQuota", "users", "userQuota"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (critical results, expired medications, quotas, locked users)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search patients, their records, the master data, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "Remove old audit log entries",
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

private string memberOfJson(Json j, string key) {
  return j.isObject && key in j && j[key].type == Json.Type.string ? j[key].get!string : "";
}

/// Referenced types first, so that the references of an import exist.
private Json[] importOrder(Json[] resources) {
  enum order = ["Organization", "Practitioner", "Medication", "Patient", "Encounter"];
  long rank(Json r) {
    auto i = order.countUntil(memberOfJson(r, "resourceType"));
    return i < 0 ? order.length : i;
  }

  import std.algorithm.mutation : SwapStrategy;

  resources.sort!((a, b) => rank(a) < rank(b), SwapStrategy.stable);
  return resources;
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
