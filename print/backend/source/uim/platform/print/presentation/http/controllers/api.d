/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// REST API under <root>/print (default /api/v1/print). Every management
/// call goes through the OData engine, so REST, OData, CLI and GUI validate,
/// authorize and answer alike.
///
///   GET    /<resource>[?$filter=…&$orderby=…&$top=…&$skip=…&$search=…]   → {count, resources}
///   GET    /<resource>/{id}
///   POST   /<resource>                                                  → 201
///   PUT    /<resource>/{id}      (also PATCH; partial update)
///   DELETE /<resource>/{id}                                             → 204
///
///   resources: queues, printers, documents, clients, tasks, users, roles,
///   logs (read only)
///
///   POST   /print                           upload a document and submit a task → 201
///   GET    /documents/{id}/content          the document (binary, its MIME type)
///   GET    /queues/{id}/tasks | /documents/{id}/tasks | /clients/{id}/printers
///   POST   /queues/{id}/pause | resume | deactivate
///   POST   /printers/{id}/status {status}
///   POST   /tasks/{id}/cancel | retry
///   POST   /tasks/{id}/status {status, errorMessage?}
///   POST   /clients/{id}/token              issue a client token (shown once)
///   POST   /users/{id}/unlock
///   POST   /logs/purge | /housekeeping | /demo-data
///   GET    /statistics | /capabilities | /meta
///
/// Errors answer {"error": {code, message, requestId, target}} with
/// 400/401/403/404/405/409/413/422/500; messages in the caller's language.
module uim.platform.print.presentation.http.controllers.api;

import std.uuid : randomUUID;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.stream.operations : readAllUTF8;
import uim.platform.print;

mixin(ShowModule!());

@safe:

/// REST resource path → entity set.
enum string[string] restResources = [
    "queues": "Queues", "printers": "Printers", "documents": "Documents", "clients": "Clients", "tasks": "Tasks",
    "users": "Users", "roles": "Roles", "logs": "LogEntries"
  ];

/// The state of one REST call.
struct ApiCall {
  RequestContext ctx;
  HTTPServerRequest req;
  HTTPServerResponse res;
  Json body;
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

class PrtApiController {
  protected ODataEngine engine;
  protected PrtPorts ports;
  protected SecuritySetup security;
  protected string root;
  protected string serviceVersion;
  protected size_t maxBody;
  protected Json capabilities;

  this(ODataEngine engine, PrtPorts ports, SecuritySetup security, string apiPath = "/api/v1",
    string serviceVersion = "2.0.0", size_t maxBody = 16 * 1024 * 1024, Json capabilities = Json.emptyObject) {
    this.engine = engine;
    this.ports = ports;
    this.security = security;
    this.root = "/" ~ apiPath.strip("/") ~ "/print";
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

    // one-step printing: document + task
    route(router, "POST", "/print", (ref ApiCall c) {
      c.status = 201;
      return engine.invoke(c.ctx, "SubmitPrintJob", c.body);
    });

    // the document itself (binary)
    router.get(root ~ "/documents/:id/content", &downloadContent);

    // queues, printers, tasks, clients, users: operations
    foreach (verb, status; ["pause": "paused", "resume": "active", "deactivate": "inactive"]) {
      auto s = status;
      route(router, "POST", "/queues/:id/" ~ verb, (ref ApiCall c) => engine.invoke(c.ctx, "SetQueueStatus",
          Json(["id": Json(c.param("id")), "status": Json(s)])));
    }
    operation(router, "printers", "status", "SetPrinterStatus", "status");
    operation(router, "tasks", "cancel", "CancelTask");
    operation(router, "tasks", "retry", "RetryTask");
    operation(router, "tasks", "status", "SetTaskStatus", "status", "errorMessage");
    operation(router, "clients", "token", "IssueClientToken");
    operation(router, "users", "unlock", "UnlockUser");

    // children
    children(router, "queues", "tasks", "Tasks", "queueId", "createdAt desc");
    children(router, "documents", "tasks", "Tasks", "documentId", "createdAt desc");
    children(router, "clients", "printers", "Printers", "clientId", "name");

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
    auto names = members.dup;
    route(router, "POST", "/" ~ path ~ "/:id/" ~ verb, (ref ApiCall c) {
      auto p = pick(c.body, names);
      p["id"] = c.param("id");
      return engine.invoke(c.ctx, action, p);
    });
  }

  /// GET /<path>/{id}/<child> → the child set filtered by its reference.
  protected void children(URLRouter router, string path, string child, string set, string reference, string orderBy) {
    route(router, "GET", "/" ~ path ~ "/:id/" ~ child, (ref ApiCall c) {
      auto id = c.param("id");
      if (!isValidId(id))
        throw PrtException.notFound("resource", id);
      engine.read(c.ctx, restResources[path], id); // 404 for unknown parents
      auto options = c.queryOptions;
      auto filter = reference ~ " eq '" ~ id ~ "'";
      options["$filter"] = "$filter" in options ? "(" ~ options["$filter"] ~ ") and " ~ filter : filter;
      if ("$orderby" !in options)
        options["$orderby"] = orderBy;
      return page(engine.query(c.ctx, set, options));
    });
  }

  /// GET /documents/{id}/content: the decoded document (Read).
  protected void downloadContent(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto requestId = randomUUID.toString;
    auto target = req.requestPath.toString;
    int status;
    string message;
    try {
      auto ctx = security.resolve(req, "rest");
      if (security.requireAuthentication && !ctx.authenticated)
        throw PrtException.unauthorized("auth.tokenRequired");
      if (!security.permits(ctx, readScope))
        throw PrtException.forbidden("error.missingScope", readScope);
      auto content = ports.documents.content(tenantOf(ctx), PrintDocumentId(req.params.get("id", "")),
        callerOf(ctx, engine.enforceScopes));
      if (content.bytes.length == 0 && content.storageUri.length) {
        res.redirect(content.storageUri, 303);
        return;
      }
      res.headers["Cache-Control"] = "no-store";
      res.headers["Content-Disposition"] = "attachment; filename=\"" ~ content.fileName.replace("\"", "") ~ "\"";
      res.headers["X-Content-Type-Options"] = "nosniff";
      res.writeBody(content.bytes, content.mimeType);
      return;
    } catch (PrintException e) {
      status = statusOf(e.kind);
      message = localizedMessage(e);
    } catch (Exception e) {
      status = 500;
      message = localizedMessage(new Exception("Internal error"));
      logServiceEvent("error", "document download failed", Json(["error": Json(e.msg), "requestId": Json(requestId)]));
    }
    res.headers["Cache-Control"] = "no-store";
    res.writeJsonBody(errorBody(status.to!string, message, requestId, target), status);
  }

  protected static Json page(ODataPage p) {
    return Json(["count": Json(p.total), "resources": Json(p.rows)]);
  }

  protected Json meta() {
    auto j = Json.emptyObject;
    j["service"] = "uim-print";
    j["version"] = serviceVersion;
    j["security"] = security.mode;
    j["language"] = currentLanguage;
    j["resources"] = texts(restResources.keys.sort.array);
    j["taskStatuses"] = texts(domainEnumValues!PrintTaskStatus);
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
    scope Json delegate(ref ApiCall) @safe action) @trusted {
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
        } else
          c.body = Json.emptyObject;
        body = action(c);
        status = c.status;
      }
    } catch (EntitySetException e) {
      status = e.status;
      body = errorBody(e.status.to!string, localizedMessage(e), requestId, target);
    } catch (PrintException e) {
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
      throw PrtException.invalid("error.requestJson");
    if (!j.isObject)
      throw PrtException.invalid("error.requestObject");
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
