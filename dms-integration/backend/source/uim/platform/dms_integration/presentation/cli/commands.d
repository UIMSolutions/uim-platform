/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.dms_integration.presentation.cli.commands;

import uim.platform.dms_integration;
import uim.service.presentation.cli;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-dms-integration-cli";

CliApplication buildDmsCli(DmsContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "Document management: repositories, folders, documents, versions, permissions, tenants, users, roles and the audit log",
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
  enum string[string] filterAttributes = ["repository": "repositoryId", "folder": "folderId", "document": "documentId"];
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
    return c.done(r, format("Seeded tenant '%s': %d repositories, %d folders, %d documents (%d versions), %d permissions",
      c.request.tenantId, r["repositories"].get!long, r["folders"].get!long, r["documents"].get!long,
      r["versions"].get!long, r["permissions"].get!long));
  }, []);

  // ── document management ──────────────────────────────────────────────
  app.command("repositories", "[--status=<status>] [--repositoryType=<type>]", "List the repositories",
    (CliContext c) => listOf(c, "Repositories", filtered(c, ["$orderby": "name"], "status", "repositoryType"), ["id",
      "name", "repositoryType", "status", "isDefault", "folders", "documents", "usedBytes", "lastCheckedAt"]),
    ["status", "repositoryType"]);
  app.command("check", "<repository>", "Check a repository (exit code 1 if it fails)", (CliContext c) {
    auto r = invoke(c, "CheckRepository", Json(["id": Json(c.operand(0, "repository"))]));
    c.done(r, r["ok"].get!bool ? "OK (" ~ r["status"].get!string ~ ")" : r["message"].get!string);
    return r["ok"].get!bool ? 0 : 1;
  }, []);
  app.command("folders", "[--repository=<id>]", "List the folders (by path)", (CliContext c) => listOf(c, "Folders",
      filtered(c, ["$orderby": "path"], "repository"), ["id", "path", "repositoryName", "folderType", "subFolders",
      "documents"]), ["repository"]);
  app.command("documents", "[--repository=<id>] [--folder=<id>] [--status=<status>] [--documentType=<type>]",
    "List the documents", (CliContext c) => listOf(c, "Documents", filtered(c, ["$orderby": "name"], "repository",
      "folder", "status", "documentType"), ["id", "name", "documentType", "status", "versionLabel", "folderPath",
      "checkedOutBy", "sizeBytes"]), ["repository", "folder", "status", "documentType"]);
  app.command("versions", "<document>", "List the versions of a document (newest first)", (CliContext c) =>
    listOf(c, "DocumentVersions", ["$filter": eq("documentId", c.operand(0, "document"))],
      ["id", "versionLabel", "isMajorVersion", "comment", "fileName", "sizeBytes", "createdAt", "createdBy"]), []);
  app.command("permissions", "[--repository=<id>] [--folder=<id>] [--document=<id>]", "List the permissions",
    (CliContext c) => listOf(c, "Permissions", filtered(c, ["$orderby": "principalId"], "repository", "folder",
      "document"), ["id", "principalType", "principalId", "level", "targetKind", "targetName", "validTo"]),
    ["repository", "folder", "document"]);
  void documentAction(string verb, string action, string help) {
    app.command(verb, "<document>", help, (CliContext c) => show(c, invoke(c, action,
        Json(["id": Json(c.operand(0, "document"))]))), []);
  }

  documentAction("checkout", "CheckOutDocument", "Check out a document (reserve it for the user)");
  documentAction("cancel-checkout", "CancelCheckOut", "Cancel the check-out of a document");
  documentAction("activate", "ActivateDocument", "Release a document (needs content)");
  documentAction("obsolete", "ObsoleteDocument", "Mark an active document obsolete");
  documentAction("archive", "ArchiveDocument", "Archive a document (read-only)");
  documentAction("restore", "RestoreDocument", "Restore an archived document as draft");
  app.command("checkin", "<document> [--major] [--comment=<text>]", "Check in a document as a new version",
    (CliContext c) {
    auto p = Json(["id": Json(c.operand(0, "document"))]);
    p["major"] = c.args.has("major");
    if (c.args.has("comment"))
      p["comment"] = c.args.opt("comment");
    return show(c, invoke(c, "CheckInDocument", p));
  }, ["major", "comment"]);
  app.command("upload", "<document> <file>", "Upload a file as the new content of a document", (CliContext c) @trusted {
    import std.file : read;
    import std.path : baseName;

    auto path = c.operand(1, "file");
    auto bytes = cast(immutable(ubyte)[]) read(path);
    auto d = translated!Document(() => container.ports.documents.setContent(TenantId(c.request.tenantId),
      DocumentId(c.operand(0, "document")), ContentInput(baseName(path), bytes, "cli"), Caller.system(c.request.actor)));
    return show(c, engine.read(c.request, "Documents", d.id.value));
  }, []);
  app.command("download", "<document> [--version=<id>] [--out=<file>]",
    "Save the content of a document (or of one version)", (CliContext c) @trusted {
    import std.file : write;

    auto t = TenantId(c.request.tenantId);
    auto who = Caller.system(c.request.actor);
    auto r = translated!ContentResult(() => c.args.has("version")
      ? container.ports.documents.versionContent(t, DocumentVersionId(c.args.opt("version")), who)
      : container.ports.documents.content(t, DocumentId(c.operand(0, "document")), who));
    auto target = c.args.opt("out", r.fileName);
    write(target, r.content);
    return c.done(Json(["file": Json(target), "bytes": Json(r.content.length)]),
      format("Saved %d bytes to %s", r.content.length, target));
  }, ["version", "out"]);

  // ── tenants ─────────────────────────────────────────────────────────────
  app.command("tenants", "", "List the tenants (provider tenant only)", (CliContext c) => listOf(c, "Tenants", [
      "$orderby": "id"
    ], ["id", "name", "plan", "status", "repositories", "repositoryQuota", "documents", "documentQuota", "users",
      "userQuota"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (failing repositories, expiring documents, long check-outs, quotas, locked users)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search repositories, folders, documents, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "Check repositories, expire documents and permissions, purge old audit log entries",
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
