/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim.service (sets, metadata, list, count, get, create, update, delete,
/// invoke) plus the platform and administration commands. Messages in
/// English or German (--lang=de, or LANG=de_DE…).
module uim.platform.html_repository.presentation.cli.commands;

import uim.platform.html_repository;
import uim.service.presentation.cli;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-html-repository-cli";

CliApplication buildHtmlRepositoryCli(HtmlRepositoryContainer container, CliOutput output = null) {
  auto engine = container.engine;
  auto config = container.config;
  auto app = new CliApplication(cliProgram,
    "HTML5 Application Repository: app hosts, applications, versions, files, routes, deployments, tenants, users, roles and the audit log",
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
  enum string[string] filterAttributes = ["host": "appHostId", "app": "appId", "version": "versionId",
    "operation": "operation"];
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
    return c.done(r, format("Seeded tenant '%s': %d app hosts, %d applications, %d versions, %d files, %d routes, %d deployments",
      c.request.tenantId, r["hosts"].get!long, r["apps"].get!long, r["versions"].get!long, r["files"].get!long,
      r["routes"].get!long, r["deployments"].get!long));
  }, []);

  // ── repository ──────────────────────────────────────────────────────────
  app.command("hosts", "[--status=<active|suspended>]", "List the app hosts",
    (CliContext c) => listOf(c, "AppHosts", filtered(c, ["$orderby": "name"], "status"), ["id", "name", "plan", "status",
      "apps", "usedBytes", "usagePercent", "sizeLimitMb"]), ["status"]);
  app.command("apps", "[--host=<id>] [--status=<draft|deployed|undeployed>]", "List the applications",
    (CliContext c) => listOf(c, "Apps", filtered(c, ["$orderby": "name"], "host", "status"), ["id", "name", "title",
      "appHostName", "status", "activeVersionCode", "visibility", "contentPath"]), ["host", "status"]);
  app.command("versions", "[--app=<id>] [--status=<draft|active|deprecated|archived>]", "List the versions (newest first)",
    (CliContext c) => listOf(c, "AppVersions", filtered(c, ["$orderby": "createdAt desc"], "app", "status"), ["id",
      "appName", "versionCode", "status", "fileCount", "totalBytes", "activatedAt"]), ["app", "status"]);
  app.command("files", "<version id>", "List the files of a version", (CliContext c) => listOf(c, "AppFiles", [
      "$filter": eq("versionId", c.operand(0, "version id")), "$orderby": "path"
    ], ["id", "path", "contentType", "size", "etag"]), []);
  app.command("routes", "", "List the routes of the application router", (CliContext c) => listOf(c, "AppRoutes", [
      "$orderby": "source"
    ], ["id", "source", "name", "appName", "target", "authenticationType", "priority", "enabled", "live"]), []);
  app.command("deployments", "[--app=<id>] [--operation=<deploy|rollback|undeploy>] [--status=<succeeded|failed>]",
    "Show the deployment history (newest first)", (CliContext c) => listOf(c, "Deployments", filtered(c, [
      "$orderby": "createdAt desc"
    ], "app", "operation", "status"), ["createdAt", "appName", "operation", "versionCode", "previousVersionCode", "status",
      "createdBy", "message"]), ["app", "operation", "status"]);
  app.command("upload", "<version id> <local file> [--path=<path in the version>]",
    "Upload a file (or a .zip archive: every file in it) into a draft version", (CliContext c) @trusted {
    import std.file : read;

    auto versionId = c.operand(0, "version id");
    auto local = c.operand(1, "local file");
    auto data = cast(const(ubyte)[]) read(local);
    auto caller = Caller.system(c.request.actor);
    auto t = TenantId(c.request.tenantId);
    if (local.toLower.endsWith(".zip") && !c.args.has("path")) {
      UploadArchiveRequest r;
      r.tenantId = t;
      r.caller = caller;
      r.versionId = versionId;
      r.content = data;
      auto result = translated!ArchiveResult(() => container.ports.files.uploadArchive(r));
      return c.done(resultJson(result), format("%d files (%d replaced, %s) uploaded%s", result.files, result.replaced,
        humanSize(result.bytes), result.strippedRoot.length ? " from " ~ result.strippedRoot ~ "/" : ""));
    }
    UploadFileRequest r;
    r.tenantId = t;
    r.caller = caller;
    r.versionId = versionId;
    r.path = c.args.opt("path", baseFileName(local));
    r.content = data;
    auto f = translated!AppFile(() => container.ports.files.upload(r));
    return c.done(fileRow(f), "Uploaded '" ~ f.path ~ "' (" ~ humanSize(f.size) ~ ", " ~ f.contentType ~ ")");
  }, ["path"]);
  app.command("deploy", "<app id> <version id> [--message=<text>]",
    "Activate a version (draft: deploy, deprecated: rollback)", (CliContext c) {
    auto d = invoke(c, "DeployApp", Json(["id": Json(c.operand(0, "app id")), "versionId": Json(c.operand(1, "version id")),
      "message": Json(c.args.opt("message", ""))]));
    return c.done(d, format("%s %s: %s (was %s)", d["operation"].get!string, d["appName"].get!string,
      d["versionCode"].get!string, d["previousVersionCode"].get!string.length ? d["previousVersionCode"].get!string : "-"));
  }, ["message"]);
  app.command("undeploy", "<app id> [--message=<text>]", "Take the active version of an application down",
    (CliContext c) {
    auto d = invoke(c, "UndeployApp", Json(["id": Json(c.operand(0, "app id")), "message": Json(c.args.opt("message", ""))]));
    return c.done(d, "Undeployed " ~ d["appName"].get!string ~ " " ~ d["previousVersionCode"].get!string);
  }, ["message"]);
  app.command("archive", "<version id>", "Archive a draft or deprecated version", (CliContext c) {
    auto v = invoke(c, "ArchiveVersion", Json(["id": Json(c.operand(0, "version id"))]));
    return c.done(v, "Version " ~ v["versionCode"].get!string ~ " archived");
  }, []);
  app.command("copy-version", "<version id> <new version code>", "A new draft with the files of a version",
    (CliContext c) {
    auto v = invoke(c, "CopyVersion", Json(["id": Json(c.operand(0, "version id")), "versionCode": Json(c.operand(1,
      "new version code"))]));
    return c.done(v, format("Draft %s (%s) with %d files", v["versionCode"].get!string, v["id"].get!string,
      v["fileCount"].get!long));
  }, []);
  app.command("resolve", "<path>", "Which route, application, version and file answer a request path (exit code 1 if none)",
    (CliContext c) {
    auto r = invoke(c, "ResolveRoute", Json(["path": Json(c.operand(0, "path"))]));
    if (!r["found"].get!bool) {
      c.print(renderMessage(currentLanguage, r["reason"].get!string, [r["path"].get!string]) ~ "\n");
      return 1;
    }
    return c.done(r, format("%s → %s %s / %s", r["path"].get!string, r["appName"].get!string, r["versionCode"].get!string,
      r["filePath"].get!string));
  }, []);
  app.command("suspend", "<host id> [--reason=<text>]", "Suspend an app host (its content is not served)", (CliContext c) {
    auto h = invoke(c, "SuspendHost", Json(["id": Json(c.operand(0, "host id")), "reason": Json(c.args.opt("reason", ""))]));
    return c.done(h, "App host '" ~ h["name"].get!string ~ "' suspended");
  }, ["reason"]);
  app.command("resume", "<host id>", "Resume a suspended app host", (CliContext c) {
    auto h = invoke(c, "ResumeHost", Json(["id": Json(c.operand(0, "host id"))]));
    return c.done(h, "App host '" ~ h["name"].get!string ~ "' is " ~ h["status"].get!string);
  }, []);
  app.command("purge-cache", "", "Empty the content cache of the tenant", (CliContext c) =>
    show(c, invoke(c, "PurgeContentCache", Json.emptyObject)), []);

  // ── tenants ─────────────────────────────────────────────────────────────
  app.command("tenants", "", "List the tenants (provider tenant only)", (CliContext c) => listOf(c, "Tenants", [
      "$orderby": "id"
    ], ["id", "name", "plan", "status", "appHosts", "hostQuota", "apps", "appQuota", "users", "userQuota"]), []);

  // ── header ──────────────────────────────────────────────────────────────
  app.command("notifications", "", "What needs attention (failed deployments, broken routes, full or suspended hosts, quotas, locked users)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto rows = translated!(Json[])(() => container.ports.notifications.list(t, Caller.system(c.request.actor),
      currentLanguage).map!(n => notificationRow(n)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["createdAt", "priority", "title", "description"]));
  }, []);
  app.command("search", "<term>", "Search app hosts, applications, versions, files, routes, users and roles",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto term = c.operand(0, "term");
    auto rows = translated!(Json[])(() => container.ports.search.search(t, term, 50, Caller.system(c.request.actor))
      .map!(h => searchHitRow(h)).array);
    return c.emit(Json(rows), TextTable.fromRows(rows, ["type", "id", "title", "description"]));
  }, []);
  app.command("housekeeping", "", "Remove old archived versions, deployment records and audit log entries",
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
