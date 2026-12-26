/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Plain REST/JSON adapter (/api/v1/service-manager) over the same engine as
/// OData, so both protocols share validation, scopes and error semantics.
///
///   GET    <root>/<resource>[?filter=&orderby=&select=&search=&top=&skip=]  → {items, totalCount}
///   POST   <root>/<resource>                                               → 201 entity
///   GET    <root>/<resource>/:id                                           → entity
///   PUT    <root>/<resource>/:id   (merge, also PATCH)                     → entity
///   DELETE <root>/<resource>/:id                                           → 204
///   GET    <root>/statistics
///   POST   <root>/service-brokers/:id/sync
///   POST   <root>/operations/:id/complete   {"succeeded": bool, "errorMessage": "..."}
///   GET    <root>/notifications                                            → {items, totalCount} for the caller
///   GET    <root>/search?q=...&top=...                                     → {items, totalCount}, best first
///   POST   <root>/users/:id/unlock
///   POST   <root>/logs/purge
///
/// Files are uploaded and downloaded by the FileController (<root>/files, <root>/files/:id/content).
/// Administration (Admin): tenants (provider tenant), users, roles, logs (read only).
///
/// Errors: {"error": {"code": "...", "message": "..."}} with the HTTP status.
module uim.platform.service_manager.presentation.http.controllers.rest;

import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.stream.operations : readAllUTF8;
import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

/// Deepest accepted nesting of a request body.
enum size_t maxJsonDepth = 64;

/// Nesting depth of objects and arrays in a JSON text (brackets in strings do not count).
size_t nestingDepth(string text) pure nothrow @nogc {
  size_t depth, deepest;
  bool quoted, escaped;
  foreach (char c; text) {
    if (escaped)
      escaped = false;
    else if (quoted) {
      if (c == '\\')
        escaped = true;
      else if (c == '"')
        quoted = false;
    } else if (c == '"')
      quoted = true;
    else if (c == '{' || c == '[') {
      if (++depth > deepest)
        deepest = depth;
    } else if ((c == '}' || c == ']') && depth > 0)
      depth--;
  }
  return deepest;
}

///
unittest {
  assert(nestingDepth(`{"a":[1,{"b":"[[["}]}`) == 3 && nestingDepth("") == 0);
}

/// REST path segment → entity set.
immutable string[2][] restResources = [
  ["platforms", "Platforms"], ["service-brokers", "ServiceBrokers"],
  ["service-offerings", "ServiceOfferings"], ["service-plans", "ServicePlans"],
  ["service-instances", "ServiceInstances"], ["service-bindings", "ServiceBindings"],
  ["operations", "Operations"], ["labels", "Labels"], ["files", "Files"],
  ["tenants", "Tenants"], ["users", "Users"], ["roles", "Roles"], ["logs", "LogEntries"]
];

class ServiceManagerRestController {
  protected ODataEngine engine;
  protected ServiceManagerPorts ports;
  protected SecuritySetup security;
  protected string root;
  protected size_t maxBody;

  this(ODataEngine engine, ServiceManagerPorts ports, SecuritySetup security, string root = "/api/v1/service-manager",
    size_t maxBody = 4 * 1024 * 1024) {
    this.engine = engine;
    this.ports = ports;
    this.maxBody = maxBody;
    this.security = security;
    this.root = "/" ~ root.strip("/");
  }

  void registerRoutes(URLRouter router) {
    router.get(root ~ "/notifications", (HTTPServerRequest req, HTTPServerResponse res) {
      handle(req, res, 200, (const RequestContext ctx) => listed(ports.notifications.list(tenantOf(ctx),
          security.callerOf(ctx), currentLanguage).map!(n => notificationRow(n)).array));
    });
    router.get(root ~ "/search", (HTTPServerRequest req, HTTPServerResponse res) {
      size_t top;
      try
        top = req.query.get("top", "0").to!size_t;
      catch (Exception) { // not a number: the default
      }
      handle(req, res, 200, (const RequestContext ctx) => listed(ports.search.search(tenantOf(ctx), req.query.get("q", ""), top,
          security.callerOf(ctx)).map!(h => searchHitRow(h)).array));
    });
    router.post(root ~ "/users/:id/unlock", (HTTPServerRequest req, HTTPServerResponse res) {
      handle(req, res, 200, (const RequestContext ctx) => engine.invoke(ctx, "UnlockUser", Json(["id": Json(req.params["id"])])));
    });
    router.post(root ~ "/logs/purge", (HTTPServerRequest req, HTTPServerResponse res) {
      handle(req, res, 200, (const RequestContext ctx) => engine.invoke(ctx, "PurgeLogs", Json.emptyObject));
    });
    foreach (r; restResources)
      mount(router, r[0], r[1]);

    router.get(root ~ "/statistics", (HTTPServerRequest req, HTTPServerResponse res) {
      handle(req, res, 200, (const RequestContext ctx) => engine.read(ctx, "Statistics", ""));
    });
    router.post(root ~ "/service-brokers/:id/sync", (HTTPServerRequest req, HTTPServerResponse res) {
      handle(req, res, 200, (const RequestContext ctx) {
        auto p = Json.emptyObject;
        p["brokerId"] = req.params["id"];
        return engine.invoke(ctx, "SyncBrokerCatalog", p);
      });
    });
    router.post(root ~ "/operations/:id/complete", (HTTPServerRequest req, HTTPServerResponse res) {
      handle(req, res, 200, (const RequestContext ctx) {
        auto p = bodyOf(req);
        p["operationId"] = req.params["id"];
        if ("succeeded" !in p)
          p["succeeded"] = true;
        return engine.invoke(ctx, "CompleteOperation", p);
      });
    });
  }

  protected static Json listed(Json[] rows) {
    return Json(["items": Json(rows), "totalCount": Json(rows.length)]);
  }

  protected void mount(URLRouter router, string segment, string set) {
    auto base = root ~ "/" ~ segment;
    router.get(base, (HTTPServerRequest req, HTTPServerResponse res) {
      handle(req, res, 200, (const RequestContext ctx) {
        auto page = engine.query(ctx, set, queryOptions(req));
        auto j = Json.emptyObject;
        j["items"] = Json(page.rows);
        j["totalCount"] = page.total;
        if (page.nextSkip > 0)
          j["nextSkip"] = page.nextSkip;
        return j;
      });
    });
    router.post(base, (HTTPServerRequest req, HTTPServerResponse res) {
      handle(req, res, 201, (const RequestContext ctx) => engine.create(ctx, set, bodyOf(req)));
    });
    router.get(base ~ "/:id", (HTTPServerRequest req, HTTPServerResponse res) {
      handle(req, res, 200, (const RequestContext ctx) => engine.read(ctx, set, req.params["id"]));
    });
    auto update = (HTTPServerRequest req, HTTPServerResponse res) {
      handle(req, res, 200, (const RequestContext ctx) => engine.update(ctx, set, req.params["id"], bodyOf(req)));
    };
    router.put(base ~ "/:id", update);
    router.patch(base ~ "/:id", update);
    router.delete_(base ~ "/:id", (HTTPServerRequest req, HTTPServerResponse res) {
      handle(req, res, 204, (const RequestContext ctx) {
        engine.remove(ctx, set, req.params["id"]);
        return Json(null);
      });
    });
  }

  /// filter / $filter etc. → OData system query options.
  static string[string] queryOptions(HTTPServerRequest req) @trusted {
    string[string] options;
    foreach (name; ["filter", "orderby", "select", "search", "top", "skip"]) {
      auto value = req.query.get("$" ~ name, req.query.get(name, ""));
      if (value.length > 0)
        options["$" ~ name] = value;
    }
    return options;
  }

  Json bodyOf(HTTPServerRequest req) @trusted {
    return readJsonBody(req, maxBody);
  }

  /// The JSON object of a request body ({} if empty). Refuses bodies that are
  /// too large (413) or nested too deeply (the parser is recursive).
  static Json readJsonBody(HTTPServerRequest req, size_t maxBytes) @trusted {
    string text;
    try
      text = req.bodyReader.readAllUTF8(false, maxBytes);
    catch (Exception)
      throw new EntitySetException(413, "PayloadTooLarge", "The request body exceeds " ~ maxBytes.to!string ~ " bytes");
    if (text.strip.length == 0)
      return Json.emptyObject;
    if (nestingDepth(text) > maxJsonDepth)
      throw ServiceManagerException.invalid("error.jsonDepth", "JSON", maxJsonDepth.to!string);
    Json j;
    try
      j = parseJsonString(text);
    catch (Exception)
      throw ServiceManagerException.invalid("error.requestJson");
    if (!j.isObject)
      throw ServiceManagerException.invalid("error.requestObject");
    return j;
  }

  protected void handle(HTTPServerRequest req, HTTPServerResponse res, int okStatus,
    scope Json delegate(const RequestContext) @safe action) @trusted {
    int status = okStatus;
    Json body;
    try {
      auto ctx = security.resolve(req, "rest");
      if (security.requireAuthentication && !ctx.authenticated) {
        status = 401;
        body = errorBody("Unauthorized", localizedMessage(new Exception("A valid bearer token is required")));
      } else
        body = action(ctx);
    } catch (EntitySetException e) {
      status = e.status;
      body = errorBody(e.code, e.msg);
    } catch (ServiceManagerException e) {
      auto t = toEntitySetException(e);
      status = t.status;
      body = errorBody(t.code, t.msg);
    } catch (ODataQueryException e) {
      status = 400;
      body = errorBody("BadRequest", "Invalid query: " ~ e.msg);
    } catch (Exception e) {
      status = 500;
      body = errorBody("InternalError", localizedMessage(new Exception("Internal error")));
      logServiceEvent("error", "unhandled REST error", Json([
            "path": Json(req.requestPath.toString), "error": Json(e.msg)
          ]));
    }
    res.headers["Cache-Control"] = "no-store";
    if (status == 204) {
      res.statusCode = 204;
      res.writeVoidBody();
    } else
      res.writeJsonBody(body, status);
  }

  static Json errorBody(string code, string message) {
    auto e = Json.emptyObject;
    e["code"] = code;
    e["message"] = message;
    auto j = Json.emptyObject;
    j["error"] = e;
    return j;
  }
}
