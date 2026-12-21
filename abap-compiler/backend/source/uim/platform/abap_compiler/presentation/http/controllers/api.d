/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// REST API under <root>/abap (default /api/v1/abap).
/// Every management call goes through the OData engine, so REST, OData
/// and the CLI validate, authorize and answer alike.
///
///   GET    /<resource>[?$filter=…&$orderby=…&$top=…&$skip=…&$search=…]   → {count, resources}
///   GET    /<resource>/{id}
///   POST   /<resource>                                                  → 201
///   PUT    /<resource>/{id}      (also PATCH; partial update)
///   DELETE /<resource>/{id}                                             → 204
///
///   resources: programs, jobs (read + delete), tenants (provider tenant),
///   users, roles, logs (read only)
///
///   Compiler
///   POST   /compile                 {sourceCode, programType?, programName?, checkOnly?}
///          or {programId, checkOnly?}  → the compilation job (201)
///   POST   /programs/{id}/compile   {checkOnly?}   → the job (201)
///   POST   /programs/{id}/check     syntax check   → the job (201)
///   GET    /programs/{id}/jobs      the jobs of a program (newest first)
///   GET    /programs/{id}/source    the source as text/plain download
///   GET    /jobs/{id}/diagnostics   → {count, resources} in the caller's language
///   Operations
///   POST   /users/{id}/unlock | /logs/purge | /housekeeping | /demo-data
///   File storage (Read; upload: Develop; delete: uploader or Admin)
///   GET    /files[?folder=…]        → {count, resources}
///   POST   /files  raw content ?fileName=…&folder=…&programId=…&description=… → 201
///   GET    /files/{id}  |  GET /files/{id}/content  |  DELETE /files/{id}
///   Header of the UI
///   GET    /notifications          → {count, resources} in the caller's language
///   GET    /search?q=…&top=…       → {count, resources}
///   GET    /statistics | /capabilities | /meta
///
/// Errors answer {"error": {code, message, requestId, target}} with
/// 400/401/403/404/405/409/413/422/500; messages in the caller's language.
module uim.platform.abap_compiler.presentation.http.controllers.api;

import std.uuid : randomUUID;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.stream.operations : readAll, readAllUTF8;
import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

/// REST resource path → entity set.
enum string[string] restResources = [
    "programs": "Programs", "jobs": "Jobs", "tenants": "Tenants", "users": "Users", "roles": "Roles",
    "logs": "LogEntries"
  ];

/// The state of one REST call.
struct ApiCall {
  RequestContext ctx;
  HTTPServerRequest req;
  HTTPServerResponse res;
  Json body;
  immutable(ubyte)[] raw; /// the request body of raw routes (file uploads)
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

class AbapApiController {
  protected ODataEngine engine;
  protected AbapPorts ports;
  protected SecuritySetup security;
  protected string root;
  protected string serviceVersion;
  protected size_t maxBody;
  protected Json capabilities;

  this(ODataEngine engine, AbapPorts ports, SecuritySetup security, string apiPath = "/api/v1",
    string serviceVersion = "3.0.0", size_t maxBody = 16 * 1024 * 1024, Json capabilities = Json.emptyObject) {
    this.engine = engine;
    this.ports = ports;
    this.security = security;
    this.root = "/" ~ apiPath.strip("/") ~ "/abap";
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
    // compiler
    route(router, "POST", "/compile", (ref ApiCall c) {
      c.status = 201;
      return diagnosed(engine.invoke(c.ctx, "Compile", pick(c.body, "programId", "sourceCode", "programType",
        "programName", "checkOnly")));
    });
    route(router, "POST", "/programs/:id/compile", (ref ApiCall c) {
      auto p = pick(c.body, "checkOnly");
      p["programId"] = c.param("id");
      c.status = 201;
      return diagnosed(engine.invoke(c.ctx, "Compile", p));
    });
    route(router, "POST", "/programs/:id/check", (ref ApiCall c) {
      c.status = 201;
      return diagnosed(engine.invoke(c.ctx, "Compile", Json(["programId": Json(c.param("id")), "checkOnly": Json(true)])));
    });
    route(router, "GET", "/programs/:id/source", (ref ApiCall c) @trusted {
      auto row = engine.read(c.ctx, "Programs", c.param("id"));
      c.file = cast(const(ubyte)[]) row["sourceCode"].get!string;
      c.fileType = "text/plain; charset=UTF-8";
      c.fileName = row["name"].get!string.replace("/", "_").toLower ~ ".abap";
      return Json(null);
    });
    route(router, "GET", "/jobs/:id/diagnostics", (ref ApiCall c) @trusted {
      auto row = diagnosed(engine.read(c.ctx, "Jobs", c.param("id")));
      Json[] rows;
      foreach (d; row["diagnostics"])
        rows ~= d;
      return list(rows);
    });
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
    // file storage
    route(router, "GET", "/files", (ref ApiCall c) @trusted => list(ports.files.list(tenantOf(c.ctx), caller(c),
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
    // operations
    operation(router, "users", "unlock", "UnlockUser");
    // children
    children(router, "programs", "jobs", "Jobs", "programId", "startedAt desc");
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
        throw AbapException.notFound("resource", id);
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

  /// A job row with its diagnostics as JSON again (the OData type carries them as text).
  protected static Json diagnosed(Json row) @trusted {
    if ("diagnostics" in row && row["diagnostics"].type == Json.Type.string)
      row["diagnostics"] = parseJsonString(row["diagnostics"].get!string);
    return row;
  }

  protected static Json page(ODataPage p) {
    return Json(["count": Json(p.total), "resources": Json(p.rows)]);
  }

  protected Json meta() {
    auto j = Json.emptyObject;
    j["service"] = "uim-abap-compiler";
    j["version"] = serviceVersion;
    j["security"] = security.mode;
    j["language"] = currentLanguage;
    j["resources"] = texts(restResources.keys.sort.array);
    j["programTypes"] = texts(domainEnumValues!ProgramType);
    j["compileStates"] = texts(domainEnumValues!CompileState);
    j["jobStatus"] = texts(domainEnumValues!CompilationStatus);
    j["maxSourceBytes"] = maxSourceBytes;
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

  /// POST /files: the raw body is the file (?fileName=…&folder=…&programId=…&description=…).
  protected Json uploadFile(ref ApiCall c) @trusted {
    UploadFileCommand cmd;
    cmd.tenantId = tenantOf(c.ctx);
    cmd.caller = caller(c);
    cmd.fileName = c.query("fileName", c.header("X-File-Name"));
    if (cmd.fileName.length == 0)
      cmd.fileName = "upload.bin";
    cmd.folder = c.query("folder");
    cmd.programId = c.query("programId");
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
        throw AbapException.unauthorized("auth.tokenRequired");
      auto c = callerOf(ctx, engine.enforceScopes);
      auto id = StoredFileId(req.params.get("id", ""));
      auto f = ports.files.get(tenantOf(ctx), id, c);
      writeFileDownload(res, f, ports.files.content(tenantOf(ctx), id, c));
    } catch (AbapException e) {
      auto status = statusOf(e.kind);
      res.writeJsonBody(errorBody(status.to!string, localizedMessage(e), randomUUID.toString,
        req.requestPath.toString), status);
    }
  }

  // ── routing ───────────────────────────────────────────────────────────────

  /// POST route whose body is not JSON but raw bytes (ApiCall.raw).
  protected void rawRoute(URLRouter router, string path, Json delegate(ref ApiCall) @safe action) {
    router.post(root ~ path, (HTTPServerRequest req, HTTPServerResponse res) @safe {
      serve(req, res, true, action, true);
    });
  }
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
    scope Json delegate(ref ApiCall) @safe action, bool rawBody = false) @trusted {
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
        if (rawBody) {
          try
            c.raw = cast(immutable(ubyte)[]) req.bodyReader.readAll(maxBody);
          catch (Exception e)
            throw new EntitySetException(413, "PayloadTooLarge", "The request body exceeds " ~ maxBody.to!string ~ " bytes");
          c.body = Json.emptyObject;
        } else if (withBody) {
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
    } catch (AbapException e) {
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
    Json j;
    try
      j = parseJsonString(text);
    catch (Exception e)
      throw AbapException.invalid("error.requestJson");
    if (!j.isObject)
      throw AbapException.invalid("error.requestObject");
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
