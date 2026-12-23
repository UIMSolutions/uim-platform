/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// REST API under <root>/build-apps (default /api/v1/build-apps).
/// Every management call goes through the OData engine, so REST, OData
/// and the CLI validate, authorize and answer alike.
///
///   GET    /<resource>[?$filter=…&$orderby=…&$top=…&$skip=…&$search=…]   → {count, resources}
///   GET    /<resource>/{id}
///   POST   /<resource>                                                  → 201
///   PUT    /<resource>/{id}      (also PATCH; partial update)
///   DELETE /<resource>/{id}                                             → 204
///
///   resources: applications, pages, ui-components, data-entities,
///   data-connections, logic-flows, project-members, app-builds (read +
///   delete), tenants (provider tenant), users, roles, logs (read only)
///
///   Applications
///   GET    /applications/{id}/<content>   pages, data-entities, data-connections,
///                                         logic-flows, project-members, app-builds
///   GET    /applications/{id}/check       {valid, errors, warnings, findings}
///   POST   /applications/{id}/build       {buildTarget?, version?, name?, description?, buildConfig?} → the build (201)
///   POST   /app-builds                    {applicationId, …}                                        → the build (201)
///   POST   /app-builds/{id}/deploy        {deployUrl?} release it
///   POST   /app-builds/{id}/withdraw
///   GET    /app-builds/{id}/artifact      the bundle as download
///   Operations
///   POST   /users/{id}/unlock | /logs/purge | /housekeeping | /demo-data
///   Header of the UI
///   GET    /notifications          → {count, resources} in the caller's language
///   GET    /search?q=…&top=…       → {count, resources}
///   GET    /statistics | /capabilities | /meta
///
/// Errors answer {"error": {code, message, requestId, target}} with
/// 400/401/403/404/405/409/413/422/500; messages in the caller's language.
module uim.platform.build_apps.presentation.http.controllers.api;

import std.uuid : randomUUID;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.stream.operations : readAllUTF8;
import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

/// REST resource path → entity set.
enum string[string] restResources = [
    "applications": "Applications", "pages": "Pages", "ui-components": "Components", "data-entities": "DataEntities",
    "data-connections": "Connections", "logic-flows": "Flows", "project-members": "Members", "app-builds": "Builds",
    "tenants": "Tenants", "users": "Users", "roles": "Roles", "logs": "LogEntries"
  ];

/// The content of an application (sub-resources, filtered by applicationId) → default order.
private enum string[string] applicationContent = [
    "pages": "sortOrder", "data-entities": "name", "data-connections": "name", "logic-flows": "name",
    "project-members": "createdAt", "app-builds": "startedAt desc"
  ];

/// The state of one REST call.
struct ApiCall {
  RequestContext ctx;
  HTTPServerRequest req;
  HTTPServerResponse res;
  Json body;
  int status = 200;
  /// A file answer instead of JSON (status 200).
  const(ubyte)[] file;
  string fileType;
  string fileName;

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

class BuildAppsApiController {
  protected ODataEngine engine;
  protected BuildAppsPorts ports;
  protected SecuritySetup security;
  protected string root;
  protected string serviceVersion;
  protected size_t maxBody;
  protected Json capabilities;

  this(ODataEngine engine, BuildAppsPorts ports, SecuritySetup security, string apiPath = "/api/v1",
    string serviceVersion = "3.0.0", size_t maxBody = 4 * 1024 * 1024, Json capabilities = Json.emptyObject) {
    this.engine = engine;
    this.ports = ports;
    this.security = security;
    this.root = "/" ~ apiPath.strip("/") ~ "/build-apps";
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
    // applications and builds
    route(router, "GET", "/applications/:id/check", (ref ApiCall c) => withFindings(engine.invoke(c.ctx, "CheckApplication",
        Json(["id": Json(c.param("id"))]))));
    route(router, "POST", "/applications/:id/build", (ref ApiCall c) {
      c.body["applicationId"] = c.param("id");
      return startBuild(c);
    });
    route(router, "POST", "/app-builds", (ref ApiCall c) => startBuild(c));
    route(router, "GET", "/app-builds/:id/artifact", (ref ApiCall c) @trusted {
      auto b = ports.builds.get(tenantOf(c.ctx), AppBuildId(c.param("id")), caller(c));
      if (b.artifact.length == 0)
        throw BuildAppsException.ruleViolation("rule.noArtifact", b.name);
      c.file = cast(const(ubyte)[]) b.artifact;
      c.fileType = "application/json; charset=UTF-8";
      auto slug = slugOf(b.applicationName);
      c.fileName = (slug.length ? slug : "application") ~ "-" ~ b.version_ ~ "-" ~ (cast(string) b.buildTarget).toLower ~ ".json";
      return Json(null);
    });
    operation(router, "app-builds", "deploy", "DeployBuild", "deployUrl");
    operation(router, "app-builds", "withdraw", "WithdrawBuild");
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
    operation(router, "users", "unlock", "UnlockUser");
    // children
    foreach (child, order; applicationContent)
      children(router, "applications", child, restResources[child], "applicationId", order);
    // CRUD of every resource
    foreach (path, set; restResources)
      resource(router, path, set);
  }

  // ── building blocks ───────────────────────────────────────────────────────

  protected void resource(URLRouter router, string path, string set) {
    route(router, "GET", "/" ~ path, (ref ApiCall c) => page(engine.query(c.ctx, set, c.queryOptions)));
    route(router, "GET", "/" ~ path ~ "/:id", (ref ApiCall c) => engine.read(c.ctx, set, c.param("id")));
    if (path != "app-builds") // POST /app-builds starts a build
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
        throw BuildAppsException.notFound("resource", id);
      engine.read(c.ctx, restResources[path], id); // 404 for unknown parents
      auto options = c.queryOptions;
      auto filter = reference ~ " eq '" ~ id ~ "'";
      options["$filter"] = "$filter" in options ? "(" ~ options["$filter"] ~ ") and " ~ filter : filter;
      if ("$orderby" !in options)
        options["$orderby"] = orderBy;
      return page(engine.query(c.ctx, set, options));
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

  /// A row with its findings as JSON again (the OData type carries them as text).
  protected static Json withFindings(Json row) @trusted {
    if ("findings" in row && row["findings"].type == Json.Type.string)
      row["findings"] = parseJsonString(row["findings"].get!string);
    return row;
  }

  protected Json startBuild(ref ApiCall c) {
    c.status = 201;
    return withFindings(engine.invoke(c.ctx, "StartBuild", pick(c.body, "applicationId", "name", "description",
        "buildTarget", "version", "buildConfig")));
  }

  protected static Json page(ODataPage p) {
    return Json(["count": Json(p.total), "resources": Json(p.rows)]);
  }

  protected Json meta() {
    auto j = Json.emptyObject;
    j["service"] = "uim-build-apps";
    j["version"] = serviceVersion;
    j["security"] = security.mode;
    j["language"] = currentLanguage;
    j["resources"] = texts(restResources.keys.sort.array);
    j["values"] = valueListsJson();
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
    const(ubyte)[] fileOf;
    string fileType, fileName;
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
        fileOf = c.file;
        fileType = c.fileType;
        fileName = c.fileName;
      }
    } catch (EntitySetException e) {
      status = e.status;
      body = errorBody(e.status.to!string, localizedMessage(e), requestId, target);
    } catch (BuildAppsException e) {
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
    if (status == 200 && fileOf.length) {
      res.headers["Content-Disposition"] = `attachment; filename="` ~ fileName.replace(`"`, "") ~ `"`;
      res.writeBody(fileOf, fileType);
    } else if (status == 204 || status == 304) {
      res.statusCode = status;
      res.writeVoidBody();
    } else
      res.writeJsonBody(body, status);
  }

  static Json parseBody(string text) @trusted {
    if (text.strip.length == 0)
      return Json.emptyObject;
    if (jsonDepth(text) > maxJsonDepth) // the parser is recursive
      throw BuildAppsException.invalid("error.jsonDepth", "JSON", maxJsonDepth.to!string);
    Json j;
    try
      j = parseJsonString(text);
    catch (Exception e)
      throw BuildAppsException.invalid("error.requestJson");
    if (!j.isObject)
      throw BuildAppsException.invalid("error.requestObject");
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
