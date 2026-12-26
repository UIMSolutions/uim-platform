/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line adapter: the generic, model driven entity commands of
/// uim-platform:service (sets, metadata, list, count, get, create, update,
/// delete, invoke) plus service manager specific commands.
module uim.platform.service_manager.presentation.cli.commands;

import uim.service.presentation.cli;
import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

enum string cliProgram = "uim-service-manager-cli";

/// Options that select storage/configuration; read before the container is built.
enum string[] cliBootstrapOptions = ["storage", "data-file", "config-dir", "async", "lang"];

/// Reads a secret (default: the first line of the standard input, so that it
/// appears neither in the process list nor in the shell history).
alias CliSecretInput = string delegate() @safe;

CliApplication buildServiceManagerCli(ServiceManagerContainer container, CliOutput output = null, CliSecretInput secretInput = null) {
  auto engine = container.engine;
  auto ports = container.ports;
  auto config = container.config;

  auto app = new CliApplication(cliProgram,
    "Service Manager administration: platforms, brokers, catalog, instances, bindings, operations, labels", output);
  app.defaultTenant = config.defaultTenant;
  app.defaultUser = "cli";
  app.globalOption("tenant", "<id>", "tenant to operate on (default: " ~ app.defaultTenant ~ ")");
  app.globalOption("storage", "memory|file", "storage backend (default: " ~ config.storage ~ ")");
  app.globalOption("data-file", "<path>", "JSON snapshot shared with server and GUI (implies --storage=file)");
  app.globalOption("config-dir", "<dir>", "directory with default.json (default: config)");
  app.globalOption("lang", supportedLanguages.join("|"), "language of the messages (default: " ~ config.defaultLanguage ~ ")");
  app.globalOption("async", "", "asynchronous provisioning (operations stay inProgress)");

  registerEntityCommands(app, engine);

  app.command("stats", "", "Show the statistics of the tenant", (CliContext c) {
    auto row = engine.read(c.request, "Statistics", "");
    auto set = engine.model.find("Statistics");
    return c.emit(row, TextTable.keyValue(row, set.propertyNames, (string n) => set.labelOf(n)));
  }, []);

  app.command("sync-catalog", "<brokerId> | --all", "Fetch broker catalogs (OSB GET /v2/catalog) and reconcile offerings/plans",
    (CliContext c) {
    CatalogSyncResult[] results;
    auto t = TenantId(c.request.tenantId);
    auto actor = UserId(c.request.actor);
    if (c.args.flag("all"))
      results = translated!(CatalogSyncResult[])(() => ports.catalogSync.syncAll(t, actor));
    else
      results ~= translated!CatalogSyncResult(() => ports.catalogSync.syncCatalog(t,
        ServiceBrokerId(c.operand(0, "broker id (or --all)")), actor));

    auto data = Json.emptyArray;
    TextTable table;
    table.headers = ["Broker", "Result", "Offerings +/~/-", "Plans +/~"];
    foreach (r; results) {
      data ~= syncResultRow(r);
      table.rows ~= [r.brokerName, r.succeeded ? "ok" : "failed: " ~ r.error,
        format("%d/%d/%d", r.offeringsCreated, r.offeringsUpdated, r.offeringsRemoved),
        format("%d/%d", r.plansCreated, r.plansUpdated)];
    }
    c.emit(data, table);
    return results.any!(r => !r.succeeded) ? 1 : 0;
  }, ["all"]);

  app.command("complete-operation", "<operationId> [--failed] [--error=TEXT]",
    "Finish an in-progress operation (simulates the broker callback)", (CliContext c) {
    auto p = Json.emptyObject;
    p["operationId"] = c.operand(0, "operation id");
    p["succeeded"] = !c.args.flag("failed");
    if (c.args.has("error"))
      p["errorMessage"] = c.args.opt("error");
    auto result = engine.invoke(c.request, "CompleteOperation", p);
    return c.emit(result, TextTable.keyValue(result));
  }, ["failed", "error"]);

  app.command("seed", "", "Load demo platforms, a broker, catalog, an instance and a binding into an empty tenant",
    (CliContext c) {
    auto r = translated!DemoDataResult(() => seedDemoData(ports, TenantId(c.request.tenantId), UserId(c.request.actor)));
    auto data = Json.emptyObject;
    static foreach (name; ["platforms", "brokers", "offerings", "plans", "instances", "bindings", "labels"])
      data[name] = __traits(getMember, r, name);
    return c.done(data, format("Seeded tenant '%s': %d platforms, %d broker, %d offerings, %d plans, %d instance, %d binding",
      c.request.tenantId, r.platforms, r.brokers, r.offerings, r.plans, r.instances, r.bindings));
  }, []);

  app.command("upload", "<path> [--folder=F] [--description=TEXT] [--instance=ID]", "Store a file of this computer in the file storage",
    (CliContext c) @trusted {
    import std.file : read;

    auto path = c.operand(0, "path");
    FileInput input;
    input.name = path;
    input.folder = c.args.opt("folder", "");
    input.description = c.args.opt("description", "");
    input.instanceId = c.args.opt("instance", "");
    auto content = cast(const(ubyte)[]) read(path, cast(size_t) ports.files.maxFileBytes + 1);
    auto f = translated!StoredFile(() => ports.files.upload(FileUpload(TenantId(c.request.tenantId),
        Caller.system(c.request.actor), input, content)));
    return c.done(fileRow(f, ""), "Stored '" ~ f.path ~ "' (" ~ formatBytes(f.sizeBytes) ~ ") as " ~ f.id.value);
  }, ["folder", "description", "instance"]);

  app.command("download", "<fileId> <path>", "Write a file of the file storage to this computer (never overwrites)",
    (CliContext c) @trusted {
    import std.file : exists, write;

    auto path = c.operand(1, "path");
    auto content = translated!(immutable(ubyte)[])(() => ports.files.content(TenantId(c.request.tenantId),
        StoredFileId(c.operand(0, "file id")), Caller.system(c.request.actor)));
    enforce(!exists(path), "'" ~ path ~ "' already exists");
    write(path, content);
    return c.done(Json(["path": Json(path), "bytes": Json(content.length)]), "Wrote " ~ formatBytes(content.length) ~ " to '" ~ path ~ "'");
  }, []);

  app.command("passwd", "<user>",
    "Set the password of a user, read from standard input (creates the administrator of a tenant without users)",
    (CliContext c) {
    auto t = TenantId(c.request.tenantId);
    auto user = c.operand(0, "user");
    auto password = secretInput !is null ? secretInput() : readSecretLine();
    auto created = translated!bool(() {
      ports.roles.ensureBuiltInRoles(t);
      if (ports.users.ensureAdministrator(t, user, password))
        return true;
      UpdateUserRequest r;
      r.tenantId = t;
      r.actor = UserId(c.request.actor);
      r.id = user;
      r.password = password;
      ports.users.updateUser(r);
      return false;
    });
    return c.done(Json(["id": Json(user), "created": Json(created)]),
      created ? "Administrator '" ~ user ~ "' created" : "Password of '" ~ user ~ "' changed");
  }, []);

  app.command("unlock", "<user>", "Unlock a user account", (CliContext c) {
    auto user = c.operand(0, "user");
    engine.invoke(c.request, "UnlockUser", Json(["id": Json(user)]));
    return c.done(Json(["id": Json(user)]), "User '" ~ user ~ "' unlocked");
  }, []);

  app.command("config", "", "Show the effective configuration (secrets masked)", (CliContext c) {
    c.print(config.toMaskedJson().toPrettyString ~ "\n");
    return 0;
  }, []);

  return app;
}

private string readSecretLine() @trusted {
  import std.stdio : stderr, stdin;
  import std.string : chomp;

  stderr.write("New password: ");
  stderr.flush();
  return stdin.readln().chomp;
}

/// Configuration overrides from the bootstrap options.
Json[string] cliOverrides(CliArgs a) {
  Json[string] o;
  if (a.has("data-file")) {
    o["storage"] = "file";
    o["dataFile"] = a.opt("data-file");
  }
  if (a.has("storage"))
    o["storage"] = a.opt("storage");
  if (a.flag("async"))
    o["syncProvisioning"] = false;
  if (a.has("lang"))
    o["defaultLanguage"] = normalizeLanguage(a.opt("lang"), "en");
  return o;
}

///
unittest {
  Json[string] o;
  o["storage"] = "memory";
  auto container = new ServiceManagerContainer(loadServiceManagerConfig(o, "/nonexistent"));
  string out_;
  container.audit.log = false;
  auto cli = buildServiceManagerCli(container, (string s) @safe { out_ ~= s; }, () => "a new admin password");

  assert(cli.run(["seed"]) == 0, out_);
  assert(cli.run(["seed"]) == 1); // tenant not empty → conflict
  out_ = "";
  assert(cli.run(["list", "ServiceOfferings", "--filter=category eq 'data'", "--json"]) == 0, out_);
  assert(parseJsonString(out_)["value"].length == 1);
  out_ = "";
  assert(cli.run(["stats", "--json"]) == 0);
  auto stats = parseJsonString(out_);
  assert(stats["instances"].get!long == 1 && stats["bindings"].get!long == 1 && stats["plans"].get!long == 6);

  out_ = "";
  assert(cli.run(["list", "ServiceInstances", "--json"]) == 0);
  auto instanceId = parseJsonString(out_)["value"][0]["id"].get!string;
  assert(cli.run(["delete", "ServiceInstances", instanceId, "--yes"]) == 1); // still bound → 422
  assert(cli.run(["sets"]) == 0 && cli.run(["metadata"]) == 0);
  assert(cli.run(["stats", "--tenant=empty", "--json"]) == 0);

  () @trusted {
    import std.file : read, remove, tempDir, write;
    import std.path : buildPath;

    auto path = buildPath(tempDir, "uim-sm-" ~ newResourceId() ~ ".txt"), copy = path ~ ".copy";
    write(path, "hello");
    scope (exit) {
      remove(path);
      remove(copy);
    }
    out_ = "";
    assert(cli.run(["upload", path, "--folder=docs", "--json"]) == 0, out_);
    auto id = parseJsonString(out_)["id"].get!string;
    assert(cli.run(["download", id, copy]) == 0 && cast(string) read(copy) == "hello");
    assert(cli.run(["download", id, copy]) != 0, "never overwrites");
    assert(cli.run(["delete", "Files", id, "--yes"]) == 0);
  }();

  assert(cli.run(["passwd", "root"]) == 0, out_); // first user: the administrator
  assert(cli.run(["passwd", "root"]) == 0 && cli.run(["unlock", "root"]) == 0, out_);
  assert(cli.run(["passwd", "nobody"]) == 1);
  assert(!container.audit.types.canFind("login.failed") && container.audit.types.canFind("user.updated"));
}
