/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line driving adapter. Generic over the resource registry, so every
/// resource supports the same verbs — exactly like the REST/OData/GUI adapters.
module uim.platform.kyma.presentation.cli.commands;

import std.file : readText, exists;
import uim.platform.kyma;
import uim.platform.kyma.presentation.cli.args;
import uim.platform.kyma.presentation.resources;
import uim.platform.kyma.presentation.tabular;

mixin(ShowModule!());

@safe:

enum cliUsage = `uim-kyma-cli — SAP BTP Kyma runtime administration

Usage: uim-kyma-cli <command> [arguments] [options]

Global options:
  --tenant=<id>        tenant (default: configured defaultTenant)
  --user=<id>          acting user (default: cli)
  --data-dir=<dir>     snapshot directory shared with server and GUI
  --storage=memory     volatile storage (testing)
  --json               machine readable JSON output

Commands:
  resources                              resource kinds, their input fields and actions
  stats                                  aggregated figures of the tenant
  reconcile                              run one reconciliation pass now
  config                                 effective service configuration (without secrets)

  users list | create <name> --roles=a,b [--displayName= --email= --language=en|de --password=@file]
  users reset-password <name> [--password=@file] | unlock <name> | delete <name>
  roles list
  tenants list | create <id> [--name= --adminUser=admin] | suspend <id> | activate <id> | delete <id>

  <resource> list   [--<field>=<value> ...]       filter by payload fields
  <resource> get    <id|name>
  <resource> create --<field>=<value> ... [--file=body.json]
  <resource> update <id|name> --<field>=<value> ...
  <resource> delete <id|name>
  <resource> manifest <id|name>                   Kubernetes custom resource (JSON)
  <resource> fields                               settable fields
  <resource> <action> <id|name> [--namespace=..]  e.g. event-subscriptions pause

Resources: %s

Values: lists "a,b" · labels/env vars "k=v,k2=v2" · structured fields as JSON ·
"@file" reads the value from a file · parents (environmentId, namespaceId,
serviceInstanceId) accept an id or a unique name · --kebab-case = --camelCase.

Example:
  uim-kyma-cli environments create --name=dev --plan=azure
  uim-kyma-cli namespaces create --environmentId=dev --name=shop
  uim-kyma-cli modules create --environmentId=dev --moduleType=serverless
  uim-kyma-cli functions create --namespaceId=shop --name=hello --sourceCode=@handler.js
  uim-kyma-cli reconcile
`;

/// Options that belong to the CLI itself, not to a resource payload.
enum string[] globalOptions = ["tenant", "user", "data-dir", "dataDir", "storage", "json", "help", "file", "yes", "wide"];

/// "namespace-id" → "namespaceId".
string camelCase(string option) pure {
  string result;
  bool upper;
  foreach (c; option) {
    if (c == '-') {
      upper = true;
      continue;
    }
    result ~= upper && c >= 'a' && c <= 'z' ? cast(char)(c - 32) : c;
    upper = false;
  }
  return result;
}

/// The command line adapter.
class KymaCli {
  protected ResourceRegistry registry;
  protected KymaConfig config;
  protected void delegate(string) @safe output;
  protected RequestIdentity who;
  protected bool json;

  this(ResourceRegistry registry, KymaConfig config, void delegate(string) @safe output) {
    this.registry = registry;
    this.config = config;
    this.output = output;
  }

  string usage() {
    return cliUsage.format(registry.adapters.map!(a => a.path).join(" "));
  }

  /// Run one command. Returns the process exit code (0 ok, 1 failure, 2 usage).
  int run(const string[] argv) {
    auto a = CliArgs.parse(argv);
    who = RequestIdentity.local(a.opt("tenant", config.defaultTenant), a.opt("user", "cli"));
    json = a.flag("json");

    try {
      if (a.positional.length == 0 || a.flag("help") || a.arg(0) == "help") {
        output(usage);
        return a.positional.length == 0 && !a.flag("help") ? 2 : 0;
      }
      switch (a.arg(0)) {
      case "resources":
        return resources();
      case "stats":
        auto s = registry.statistics(who.tenantId);
        return emit(s, detailTable(s).render);
      case "reconcile":
        auto r = registry.reconcile(who);
        return emit(r, "%d resource(s) examined, %d advanced\n%s".format(r["examined"].get!long,
            r["advanced"].get!long, r["changes"].get!(Json[]).map!(c => "  " ~ c.get!string ~ "\n").join));
      case "users", "roles", "tenants":
        return administration(a);
      case "config":
        return emit(config.toJson, config.toJson.toPrettyString ~ "\n");
      default:
        auto adapter = registry.byPath(a.arg(0));
        if (adapter is null)
          throw new CliUsageError("unknown command '" ~ a.arg(0) ~ "'");
        return resource(adapter, a);
      }
    } catch (CliUsageError e) {
      output("error: " ~ e.msg ~ "\nRun 'uim-kyma-cli help' for usage.\n");
      return 2;
    } catch (ResourceError e) {
      output("error %d (%s): %s\n".format(e.status, e.code, e.msg));
      return 1;
    } catch (KymaException e) {
      output("error %d (%s): %s\n".format(e.status, errorCode(e), e.msg));
      return 1;
    } catch (Exception e) {
      output("error: " ~ e.msg ~ "\n");
      return 1;
    }
  }

  // ── commands ───────────────────────────────────────────────────────────

  protected int resources() {
    Table t;
    t.headers = ["Resource", "Title", "Parent", "Actions"];
    foreach (a; registry.adapters)
      t.rows ~= [a.path, a.title, a.parentField, a.actions.map!(x => x.name).join(", ")];
    auto arr = Json.emptyArray;
    foreach (a; registry.adapters)
      arr ~= Json(a.path);
    return emit(arr, t.render);
  }

  protected int resource(IResourceAdapter adapter, CliArgs a) {
    auto verb = a.arg(1);
    switch (verb) {
    case "", "list":
      string[string] filters;
      foreach (k, v; a.options)
        if (!globalOptions.canFind(k))
          filters[camelCase(k)] = v;
      return emitRows(adapter, adapter.list(who.tenantId, filters));
    case "get":
      auto row = adapter.get(who.tenantId, resolveId(adapter, a.requireArg(2, "id or name")));
      return emit(row, detailTable(row).render);
    case "create":
      return emitChange(adapter, "created", adapter.create(who, payload(adapter, a, true)));
    case "update":
      auto id = resolveId(adapter, a.requireArg(2, "id or name"));
      return emitChange(adapter, "updated", adapter.update(who, id, payload(adapter, a, false)));
    case "delete":
      auto id = resolveId(adapter, a.requireArg(2, "id or name"));
      adapter.remove(who, id);
      return emit(Json.emptyObject.set("deleted", id), adapter.typeName ~ " " ~ id ~ " deleted\n");
    case "manifest":
      auto m = adapter.manifest(who.tenantId, resolveId(adapter, a.requireArg(2, "id or name")));
      if (m.type == Json.Type.null_)
        throw new ResourceError(404, "NotFound", adapter.typeName ~ " has no manifest");
      output(m.toPrettyString ~ "\n");
      return 0;
    case "fields":
      Table t;
      t.headers = ["Field", "Kind", "Options"];
      foreach (f; adapter.inputFields)
        t.rows ~= [f.name, enumText(f.kind) ~ (f.recordType.length ? " (" ~ f.recordType ~ ")" : ""), f.options.join("|")];
      return emit(Json(adapter.inputFields.map!(f => f.name).join(",")), t.render);
    default:
      auto action = adapter.actions.filter!(x => x.name == verb);
      if (action.empty)
        throw new CliUsageError(adapter.path ~ ": unknown verb '" ~ verb ~ "' (actions: "
            ~ adapter.actions.map!(x => x.name).join(", ") ~ ")");
      auto id = resolveId(adapter, a.requireArg(2, "id or name"));
      auto params = Json.emptyObject;
      foreach (p; action.front.parameters)
        params[p] = a.requireOpt(p);
      return emitChange(adapter, verb, adapter.invoke(who, id, verb, params));
    }
  }

  /// Users, roles and tenants. Missing passwords are generated and shown once.
  protected int administration(CliArgs a) {
    auto ports = registry.ports;
    auto directory = ports.tenantDirectory;
    // make sure that the provider tenant and its roles exist
    auto generated = directory.bootstrap(config.adminUser, config.adminPassword);
    if (generated.length > 0)
      output("Created the administrator '%s' of tenant '%s', initial password: %s\n".format(config.adminUser,
          config.defaultTenant, generated));

    auto caller = who.caller;
    auto secret = a.opt("password");
    if (secret.length > 1 && secret[0] == '@')
      secret = readFile(secret[1 .. $]).strip;
    auto body = Json.emptyObject;
    foreach (k, v; a.options)
      if (!globalOptions.canFind(k) && k != "password")
        body[camelCase(k)] = v;

    auto verb = a.arg(1).length > 0 ? a.arg(1) : "list";
    switch (a.arg(0) ~ " " ~ verb) {
    case "users list":
      return emitTable(["User", "Name", "Roles", "Locked"], ports.users.list(caller).map!(u => userJson(u)).array,
        ["id", "displayName", "roles", "locked"]);
    case "users create":
      string initial;
      auto user = ports.users.create(caller, a.requireArg(2, "user name"), decode!UserSpec(body), secret, initial);
      return emit(userJson(user).set("initialPassword", initial),
        "User '%s' created, initial password: %s\n".format(user.id.value, initial));
    case "users reset-password":
      auto id = a.requireArg(2, "user name");
      auto initial = ports.users.resetPassword(caller, UserAccountId(id), secret);
      return emit(Json.emptyObject.set("initialPassword", initial),
        "User '%s' has to change the initial password: %s\n".format(id, initial));
    case "users unlock":
      auto user = ports.users.unlock(caller, UserAccountId(a.requireArg(2, "user name")));
      return emit(userJson(user), "User '" ~ user.id.value ~ "' unlocked\n");
    case "users delete":
      auto id = a.requireArg(2, "user name");
      ports.users.remove(caller, UserAccountId(id));
      return emit(Json.emptyObject.set("deleted", id), "User '" ~ id ~ "' deleted\n");
    case "roles list":
      return emitTable(["Role", "Description", "Scopes", "Delivered"],
        ports.roles.list(caller).map!(r => encode(r, true)).array, ["id", "description", "scopes", "builtIn"]);
    case "tenants list":
      return emitTable(["Tenant", "Name", "Status"],
        ports.tenants.list(caller).map!(t => encode(t, true)).array, ["id", "name", "status"]);
    case "tenants create":
      body["id"] = a.requireArg(2, "tenant id");
      auto request = decode!CreateTenantRequest(body);
      request.adminPassword = secret;
      string initial;
      auto entry = ports.tenants.create(caller, request, initial);
      return emit(encode(entry, true).set("initialPassword", initial),
        "Tenant '%s' created, administrator '%s', initial password: %s\n".format(entry.id.value,
          request.adminUser, initial));
    case "tenants suspend", "tenants activate":
      auto entry = ports.tenants.setStatus(caller, TenantEntryId(a.requireArg(2, "tenant id")),
        verb == "suspend" ? TenantStatus.suspended : TenantStatus.active);
      return emit(encode(entry, true), "Tenant '%s' is %s\n".format(entry.id.value, enumText(entry.status)));
    case "tenants delete":
      auto id = a.requireArg(2, "tenant id");
      ports.tenants.remove(caller, TenantEntryId(id));
      return emit(Json.emptyObject.set("deleted", id), "Tenant '" ~ id ~ "' and all its data deleted\n");
    default:
      throw new CliUsageError(a.arg(0) ~ ": unknown verb '" ~ verb ~ "'");
    }
  }

  protected int emitTable(string[] headers, Json[] rows, string[] fields) {
    ResourceColumn[] columns;
    foreach (i, h; headers)
      columns ~= ResourceColumn(h, fields[i]);
    auto arr = Json.emptyArray;
    foreach (r; rows)
      arr ~= r;
    return emit(arr, tableOf(columns, rows).render);
  }

  // ── input ──────────────────────────────────────────────────────────────

  /// Build the payload from --file and the resource options.
  protected Json payload(IResourceAdapter adapter, CliArgs a, bool creating) {
    auto body = Json.emptyObject;
    if (a.has("file"))
      body = parseJsonString(readFile(a.opt("file")));
    foreach (k, v; a.options) {
      if (globalOptions.canFind(k))
        continue;
      body[camelCase(k)] = v.length > 1 && v[0] == '@' ? readFile(v[1 .. $]) : v;
    }
    auto parent = adapter.parentField;
    if (creating && parent.length > 0) {
      if (fieldString(body, parent).length == 0)
        throw new CliUsageError(adapter.path ~ " create needs --" ~ parent);
      body[parent] = resolveParent(parent, fieldString(body, parent));
    }
    return body;
  }

  protected static string readFile(string path) @trusted {
    if (!path.exists)
      throw new CliUsageError("file not found: " ~ path);
    return readText(path);
  }

  protected string resolveId(IResourceAdapter adapter, string idOrName) {
    return registry.resolve(adapter, who.tenantId, idOrName);
  }

  protected string resolveParent(string field, string value) {
    return registry.resolveParent(field, who.tenantId, value);
  }

  // ── output ─────────────────────────────────────────────────────────────

  protected int emit(Json data, lazy string text) {
    output(json ? data.toPrettyString ~ "\n" : text);
    return 0;
  }

  protected int emitRows(IResourceAdapter adapter, Json[] rows) {
    auto arr = Json.emptyArray;
    foreach (r; rows)
      arr ~= r;
    auto table = tableOf(adapter.columns, rows);
    return emit(arr, table.render ~ "%d %s\n".format(table.length, adapter.path));
  }

  protected int emitChange(IResourceAdapter adapter, string verb, Json row) {
    return emit(row, "%s '%s' %s (id %s, status %s)\n".format(adapter.typeName,
        fieldString(row, "name"), verb, fieldString(row, "id"), fieldString(row, "status")));
  }
}

///
unittest {
  mixin(ShowTest!("KymaCli"));

  KymaConfig cfg;
  cfg.storage = "memory";
  cfg.defaultTenant = "t1";
  cfg.passwordIterations = 1000;
  string out_;
  auto cli = new KymaCli(new ResourceRegistry(buildContainer(cfg).ports), cfg, (s) { out_ ~= s; });

  assert(cli.run([]) == 2);
  assert(cli.run(["environments", "create", "--name=dev", "--plan=aws", "--auto-scaler-max=10"]) == 0, out_);
  assert(out_.canFind("created"));
  assert(cli.run(["namespaces", "create", "--environment-id=dev", "--name=shop", "--labels=team=a"]) == 0, out_);
  assert(cli.run(["modules", "create", "--environmentId=dev", "--moduleType=serverless"]) == 0, out_);
  assert(cli.run(["functions", "create", "--namespaceId=shop", "--name=hello", "--sourceCode=x"]) == 0, out_);
  assert(cli.run(["reconcile"]) == 0);
  out_ = "";
  assert(cli.run(["functions", "list", "--namespaceName=shop"]) == 0);
  assert(out_.canFind("hello") && out_.canFind("1 functions"));
  out_ = "";
  assert(cli.run(["functions", "manifest", "hello"]) == 0 && out_.canFind(`"Function"`));
  assert(cli.run(["environments", "stop", "dev"]) == 0, out_);
  assert(cli.run(["functions", "get", "nope"]) == 1);
  assert(cli.run(["functions", "fly", "hello"]) == 2);
  assert(cli.run(["namespaces", "delete", "shop"]) == 0);
  assert(camelCase("service-instance-id") == "serviceInstanceId");

  out_ = "";
  assert(cli.run(["users", "list"]) == 0 && out_.canFind("initial password") && out_.canFind("admin"), out_);
  assert(cli.run(["users", "create", "bob", "--roles=Viewer"]) == 0, out_);
  assert(cli.run(["users", "create", "eve", "--roles=Nope"]) == 1);
  assert(cli.run(["users", "reset-password", "bob"]) == 0 && cli.run(["users", "delete", "bob"]) == 0, out_);
  assert(cli.run(["tenants", "create", "acme", "--name=ACME"]) == 0, out_);
  assert(cli.run(["tenants", "delete", "acme"]) == 1, "active tenants cannot be deleted");
  assert(cli.run(["tenants", "suspend", "acme"]) == 0 && cli.run(["tenants", "delete", "acme"]) == 0, out_);
}
