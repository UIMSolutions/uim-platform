/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// REST API under <root>/integration-suite (default /api/v1/integration-suite).
/// Every management call goes through the OData engine, so REST, OData,
/// CLI and GUI validate, authorize and answer alike.
///
///   GET    /<resource>[?$filter=…&$orderby=…&$top=…&$skip=…&$search=…]   → {count, resources}
///   GET    /<resource>/{id}
///   POST   /<resource>                                                  → 201
///   PUT    /<resource>/{id}      (also PATCH; partial update)
///   DELETE /<resource>/{id}                                             → 204
///
///   resources: packages, flows, mappings, messages (read and delete:
///   sending creates them), apis, products, queues, subscriptions,
///   partners, webhooks, accounts, tenants (provider tenant), users, roles,
///   logs (read only)
///
///   Runtime (Operate)
///   POST   /flows/{id}/deploy | /flows/{id}/undeploy
///   POST   /flows/{id}/messages  raw payload (any Content-Type; headers
///          X-Correlation-ID, X-Sender) → 201 the message log (the HTTP
///          sender endpoint of a flow)
///   POST   /messages/{id}/retry | /messages/{id}/cancel
///   POST   /events {topic, payload} → what the event mesh did
///   POST   /queues/{id}/purge
///   Configuration (Configure)
///   POST   /webhooks/{id}/test;  POST /accounts/{id}/secret → the new secret
///   Children
///   GET    /packages/{id}/flows | /packages/{id}/mappings | /flows/{id}/messages
///   GET    /queues/{id}/subscriptions
///   File storage (Read; upload: Develop; delete: uploader or Configure)
///   GET    /files[?folder=…]       → {count, resources}
///   POST   /files  raw content ?fileName=…&folder=…&packageId=…&description=… → 201
///   GET    /files/{id}  |  GET /files/{id}/content  |  DELETE /files/{id}
///   Operations
///   POST   /logs/purge | /housekeeping | /demo-data
///   Header of the UI
///   GET    /notifications          → {count, resources} in the caller's language
///   GET    /search?q=…&top=…       → {count, resources}
///   GET    /statistics | /capabilities | /meta
///
/// Errors answer {"error": {code, message, requestId, target}} with
/// 400/401/403/404/405/409/413/422/500; messages in the caller's language.
module uim.platform.integration_suite.presentation.http.controllers.api;

import std.uuid : randomUUID;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.stream.operations : readAllUTF8;
import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

/// REST resource path → entity set.
enum string[string] restResources = [
    "packages": "IntegrationPackages", "flows": "IntegrationFlows", "mappings": "MessageMappings",
    "messages": "MessageLogs", "apis": "ApiProxies", "products": "ApiProducts", "queues": "MessageQueues",
    "subscriptions": "TopicSubscriptions", "partners": "TradingPartners", "webhooks": "Webhooks",
    "accounts": "ServiceAccounts", "tenants": "Tenants", "users": "Users", "roles": "Roles", "logs": "LogEntries"
  ];

/// The state of one REST call.
struct ApiCall {
  RequestContext ctx;
  HTTPServerRequest req;
  HTTPServerResponse res;
  Json body;
  immutable(ubyte)[] raw; /// the raw body of POST /flows/{id}/messages
  int status = 200;

  string param(string name) @trusted {
    return req.params.get(name, "");
  }

  string header(string name) @trusted {
    return req.headers.get(name, "");
  }

  string query(string name, string fallback = "") @trusted {
    return req.query.get(name, fallback);
  }

  string[string] queryOptions() @trusted {
    string[string] o;
    foreach (k, v; req.query.byKeyValue)
      if (k.startsWith("$"))
        o[k] = v;
    return o;
  }
}

class IsuApiController {
  protected ODataEngine engine;
  protected IsuPorts ports;
  protected SecuritySetup security;
  protected string root;
  protected string serviceVersion;
  protected size_t maxBody;
  protected Json capabilities;

  this(ODataEngine engine, IsuPorts ports, SecuritySetup security, string apiPath = "/api/v1",
    string serviceVersion = "2.0.0", size_t maxBody = 16 * 1024 * 1024, Json capabilities = Json.emptyObject) {
    this.engine = engine;
    this.ports = ports;
    this.security = security;
    this.root = "/" ~ apiPath.strip("/") ~ "/integration-suite";
    this.serviceVersion = serviceVersion;
    this.maxBody = maxBody;
    this.capabilities = capabilities;
  }

  void registerRoutes(URLRouter router) {
    route(router, "GET", "/meta", (ref ApiCall c) => meta());
    route(router, "GET", "/capabilities", (ref ApiCall c) => capabilities);
    route(router, "GET", "/statistics", (ref ApiCall c) => engine.read(c.ctx, "Statistics", ""));
    route(router, "POST", "/demo-data", (ref ApiCall c) => engine.invoke(c.ctx, "SeedDemoData", Json.emptyObject));
    route(router, "POST", "/logs/purge", (ref ApiCall c) => engine.invoke(c.ctx, "PurgeLogs", Json.emptyObject));
    route(router, "POST", "/housekeeping", (ref ApiCall c) => engine.invoke(c.ctx, "RunHousekeeping", Json.emptyObject));
    // runtime
    rawRoute(router, "/flows/:id/messages", (ref ApiCall c) => sendRaw(c));
    route(router, "POST", "/events", (ref ApiCall c) => engine.invoke(c.ctx, "PublishEvent",
      pick(c.body, "topic", "payload")));
    // header of the UI
    route(router, "GET", "/notifications", (ref ApiCall c) => list(ports.notifications.list(tenantOf(c.ctx), caller(c),
      currentLanguage).map!(n => notificationRow(n)).array));
    route(router, "GET", "/search", (ref ApiCall c) {
      size_t top = 20;
      try
        top = c.query("top", "20").to!size_t;
      catch (Exception) {
      }
      return list(ports.search.search(tenantOf(c.ctx), c.query("q"), top, caller(c)).map!(h => searchHitRow(h)).array);
    });
    // operations
    operation(router, "flows", "deploy", "DeployFlow");
    operation(router, "flows", "undeploy", "UndeployFlow");
    operation(router, "messages", "retry", "RetryMessage");
    operation(router, "messages", "cancel", "CancelMessage");
    operation(router, "queues", "purge", "PurgeQueue");
    operation(router, "webhooks", "test", "TestWebhook");
    operation(router, "accounts", "secret", "RotateSecret");
    operation(router, "users", "unlock", "UnlockUser");
    // children
    children(router, "packages", "flows", "IntegrationFlows", "packageId", "name");
    children(router, "packages", "mappings", "MessageMappings", "packageId", "name");
    children(router, "flows", "messages", "MessageLogs", "flowId", "processedAt desc");
    children(router, "queues", "subscriptions", "TopicSubscriptions", "queueId", "name");
    // file storage (integration artifacts)
    route(router, "GET", "/files", (ref ApiCall c) => list(ports.files.list(tenantOf(c.ctx), caller(c),
      "folder" in c.req.query ? c.query("folder") : null).map!(f => storedFileJson(f)).array));
    rawRoute(router, "/files", (ref ApiCall c) => uploadFile(c));
    route(router, "GET", "/files/:id", (ref ApiCall c) => storedFileJson(ports.files.get(tenantOf(c.ctx),
      StoredFileId(c.param("id")), caller(c))));
    route(router, "DELETE", "/files/:id", (ref ApiCall c) {
      ports.files.remove(tenantOf(c.ctx), StoredFileId(c.param("id")), caller(c));
      c.status = 204;
      return Json(null);
    });
    router.get(root ~ "/files/:id/content", &downloadFile);
    // CRUD of every resource
    foreach (path, set; restResources)
      resource(router, path, set);
  }

  // ── building blocks ───────────────────────────────────────────────────────

  protected void resource(URLRouter router, string path, string set) {
    route(router, "GET", "/" ~ path, (ref ApiCall c) => page(engine.query(c.ctx, set, c.queryOptions)));
    route(router, "GET", "/" ~ path ~ "/:id", (ref ApiCall c) => engine.read(c.ctx, set, c.param("id")));
    route(router, "POST", "/" ~ path, (ref ApiCall c) {
      c.status = 201;
      return engine.create(c.ctx, set, c.body);
    });
    route(router, "PUT", "/" ~ path ~ "/:id", (ref ApiCall c) => engine.update(c.ctx, set, c.param("id"), c.body));
    route(router, "PATCH", "/" ~ path ~ "/:id", (ref ApiCall c) => engine.update(c.ctx, set, c.param("id"), c.body));
    route(router, "DELETE", "/" ~ path ~ "/:id", (ref ApiCall c) {
      engine.remove(c.ctx, set, c.param("id"));
      c.status = 204;
      return Json(null);
    });
  }

  /// POST /<path>/{id}/<verb> → action(id, picked body members)
  protected void operation(URLRouter router, string path, string verb, string action, string[] members...) {
    operation(router, path, verb, action, 200, members);
  }

  /// POST /<path>/{id}/<verb> → action(id, picked body members), answering with status.
  protected void operation(URLRouter router, string path, string verb, string action, int status, string[] members...) {
    auto names = members.dup;
    route(router, "POST", "/" ~ path ~ "/:id/" ~ verb, (ref ApiCall c) {
      auto p = pick(c.body, names);
      p["id"] = c.param("id");
      c.status = status;
      return engine.invoke(c.ctx, action, p);
    });
  }

  /// GET /<path>/{id}/<child> → the child set filtered by its reference.
  protected void children(URLRouter router, string path, string child, string set, string reference, string orderBy) {
    route(router, "GET", "/" ~ path ~ "/:id/" ~ child, (ref ApiCall c) {
      auto id = c.param("id");
      if (!isValidId(id))
        throw IsuException.notFound("resource", id);
      engine.read(c.ctx, restResources[path], id); // 404 for unknown parents
      auto options = c.queryOptions;
      auto filter = reference ~ " eq '" ~ id ~ "'";
      options["$filter"] = "$filter" in options ? "(" ~ options["$filter"] ~ ") and " ~ filter : filter;
      if ("$orderby" !in options)
        options["$orderby"] = orderBy;
      return page(engine.query(c.ctx, set, options));
    });
  }

  /// POST /flows/{id}/messages: the raw body is the payload (the HTTP
  /// sender endpoint of the flow); X-Correlation-ID and X-Sender are optional.
  protected Json sendRaw(ref ApiCall c) @trusted {
    auto p = Json.emptyObject;
    p["flowId"] = c.param("id");
    p["payload"] = cast(string) c.raw;
    p["correlationId"] = c.header("X-Correlation-ID");
    p["sender"] = c.header("X-Sender");
    p["channel"] = "api";
    c.status = 201;
    return engine.invoke(c.ctx, "SendMessage", p);
  }

  /// POST /files: the raw body is the file (?fileName=…&folder=…&packageId=…&description=…).
  protected Json uploadFile(ref ApiCall c) @trusted {
    UploadFileCommand cmd;
    cmd.tenantId = tenantOf(c.ctx);
    cmd.caller = caller(c);
    cmd.fileName = c.query("fileName", c.header("X-File-Name"));
    if (cmd.fileName.length == 0)
      cmd.fileName = "upload.bin";
    cmd.folder = c.query("folder");
    cmd.packageId = c.query("packageId");
    cmd.description = c.query("description");
    cmd.content = c.raw;
    cmd.channel = "api";
    auto f = ports.files.upload(cmd);
    c.status = 201;
    return storedFileJson(f);
  }

  /// GET /files/{id}/content: the bytes as attachment.
  protected void downloadFile(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto ctx = security.resolve(req, "rest");
    try {
      if (security.requireAuthentication && !ctx.authenticated)
        throw IsuException.unauthorized("auth.tokenRequired");
      auto c = callerOf(ctx, engine.enforceScopes);
      auto id = StoredFileId(req.params.get("id", ""));
      auto f = ports.files.get(tenantOf(ctx), id, c);
      writeFileDownload(res, f, ports.files.content(tenantOf(ctx), id, c));
    } catch (IntegrationSuiteException e) {
      auto status = statusOf(e.kind);
      res.writeJsonBody(errorBody(status.to!string, localizedMessage(e), randomUUID.toString,
        req.requestPath.toString), status);
    }
  }

  /// A POST route whose body is raw bytes (not JSON).
  protected void rawRoute(URLRouter router, string path, Json delegate(ref ApiCall) @safe action) {
    router.post(root ~ path, (HTTPServerRequest req, HTTPServerResponse res) @safe {
      serve(req, res, false, action, true);
    });
  }

  /// The use case caller of a direct port call (like the engine: the token
  /// scopes with authentication, else a trusted caller).
  protected Caller caller(ref ApiCall c) {
    return callerOf(c.ctx, engine.enforceScopes);
  }

  protected static Json list(Json[] rows) {
    return Json(["count": Json(rows.length), "resources": Json(rows)]);
  }

  protected static Json page(ODataPage p) {
    return Json(["count": Json(p.total), "resources": Json(p.rows)]);
  }

  protected Json meta() {
    auto j = Json.emptyObject;
    j["service"] = "uim-integration-suite";
    j["version"] = serviceVersion;
    j["security"] = security.mode;
    j["language"] = currentLanguage;
    j["resources"] = texts(restResources.keys.sort.array);
    j["runtimeStatuses"] = texts(domainEnumValues!RuntimeStatus);
    j["messageStatuses"] = texts(domainEnumValues!MessageStatus);
    j["webhookEvents"] = texts(webhookEvents);
    j["scopes"] = texts(knownScopes);
    j["kpis"] = texts(statisticNames);
    return j;
  }

  /// The listed members of a body (unknown ones would be refused by the engine).
  protected static Json pick(Json body, string[] names...) {
    auto j = Json.emptyObject;
    foreach (n; names)
      if (n in body && body[n].type != Json.Type.null_)
        j[n] = body[n];
    return j;
  }

  // ── routing ───────────────────────────────────────────────────────────────
  protected void route(URLRouter router, string method, string path, Json delegate(ref ApiCall) @safe action) {
    auto full = root ~ path;
    auto withBody = method == "POST" || method == "PUT" || method == "PATCH";
    auto handler = (HTTPServerRequest req, HTTPServerResponse res) @safe { serve(req, res, withBody, action); };
    switch (method) {
    case "GET":
      router.get(full, handler);
      break;
    case "POST":
      router.post(full, handler);
      break;
    case "PUT":
      router.put(full, handler);
      break;
    case "PATCH":
      router.patch(full, handler);
      break;
    case "DELETE":
      router.delete_(full, handler);
      break;
    default:
      assert(false, method);
    }
  }

  protected void serve(HTTPServerRequest req, HTTPServerResponse res, bool withBody,
    scope Json delegate(ref ApiCall) @safe action, bool raw = false) @trusted {
    Json body;
    int status;
    auto requestId = randomUUID.toString;
    auto target = req.requestPath.toString;
    try {
      ApiCall c;
      c.req = req;
      c.res = res;
      c.ctx = security.resolve(req, "rest");
      if (security.requireAuthentication && !c.ctx.authenticated) {
        status = 401;
        body = errorBody("401", localizedMessage(new Exception("A valid bearer token is required")), requestId, target);
      } else {
        if (withBody) {
          string text;
          try
            text = req.bodyReader.readAllUTF8(false, maxBody);
          catch (Exception e)
            throw new EntitySetException(413, "PayloadTooLarge", "The request body exceeds " ~ maxBody.to!string ~ " bytes");
          c.body = parseBody(text);
        } else if (raw) {
          import vibe.stream.operations : readAll;

          try
            c.raw = req.bodyReader.readAll(maxBody).idup;
          catch (Exception e)
            throw new EntitySetException(413, "PayloadTooLarge", "The request body exceeds " ~ maxBody.to!string ~ " bytes");
          c.body = Json.emptyObject;
        } else
          c.body = Json.emptyObject;
        body = action(c);
        status = c.status;
      }
    } catch (EntitySetException e) {
      status = e.status;
      body = errorBody(e.status.to!string, localizedMessage(e), requestId, target);
    } catch (IntegrationSuiteException e) {
      status = statusOf(e.kind);
      body = errorBody(status.to!string, localizedMessage(e), requestId, target);
    } catch (Exception e) {
      status = 500;
      body = errorBody("500", localizedMessage(new Exception("Internal error")), requestId, target);
      logServiceEvent("error", "unhandled REST error", Json([
          "path": Json(target), "error": Json(e.msg), "requestId": Json(requestId)
        ]));
    }
    res.headers["Cache-Control"] = "no-store";
    if (status == 204 || status == 304) {
      res.statusCode = status;
      res.writeVoidBody();
    } else
      res.writeJsonBody(body, status);
  }

  static Json parseBody(string text) @trusted {
    if (text.strip.length == 0)
      return Json.emptyObject;
    Json j;
    try
      j = parseJsonString(text);
    catch (Exception e)
      throw IsuException.invalid("error.requestJson");
    if (!j.isObject)
      throw IsuException.invalid("error.requestObject");
    return j;
  }

  static Json errorBody(string code, string message, string requestId, string target) {
    auto e = Json.emptyObject;
    e["code"] = code;
    e["message"] = message;
    e["requestId"] = requestId;
    e["target"] = target;
    return Json(["error": e]);
  }
}
