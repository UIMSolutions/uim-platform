/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// REST API under <root>/health-fhir (default /api/v1/health-fhir).
/// Every management call goes through the OData engine, so REST, OData
/// and the CLI validate, authorize and answer alike.
///
///   GET    /<resource>[?$filter=…&$orderby=…&$top=…&$skip=…&$search=…]   → {count, resources}
///   GET    /<resource>/{id}
///   POST   /<resource>                                                  → 201
///   PUT    /<resource>/{id}      (also PATCH; partial update)
///   DELETE /<resource>/{id}                                             → 204
///
///   resources: patients, encounters, conditions, observations,
///   medication-requests, practitioners, organizations, medications, tenants
///   (provider tenant), users, roles, logs (read only)
///
///   GET    /patients/{id}/<records>   encounters, conditions, observations, medication-requests
///   Operations
///   POST   /users/{id}/unlock | /logs/purge | /housekeeping | /demo-data
///   File storage (documents of patients and the tenant)
///   GET    /files[?folder=…&patientId=…]  → {count, resources}
///   POST   /files  raw content ?fileName=…&folder=…&patientId=…&description=… → 201 (Write)
///   GET    /files/{id}  |  GET /files/{id}/content  |  DELETE /files/{id}
///   GET    /patients/{id}/files
///   Header of the UI
///   GET    /notifications          → {count, resources} in the caller's language
///   GET    /search?q=…&top=…       → {count, resources}
///   GET    /statistics | /capabilities | /meta
///
/// Errors answer {"error": {code, message, requestId, target}} with
/// 400/401/403/404/405/409/413/422/500; messages in the caller's language.
module uim.platform.health_fhir.presentation.http.controllers.api;

import std.uuid : randomUUID;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.stream.operations : readAllUTF8;
import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

/// REST resource path → entity set.
enum string[string] restResources = [
    "patients": "Patients", "practitioners": "Practitioners", "organizations": "Organizations", "encounters": "Encounters",
    "conditions": "Conditions", "observations": "Observations", "medications": "Medications",
    "medication-requests": "MedicationRequests", "tenants": "Tenants", "users": "Users", "roles": "Roles",
    "logs": "LogEntries"
  ];

/// The records of a patient (sub-resources, filtered by patientId) → default order.
private enum string[string] patientRecords = [
    "encounters": "startsAt desc", "conditions": "recordedAt desc", "observations": "effectiveAt desc",
    "medication-requests": "authoredAt desc"
  ];

/// The state of one REST call.
struct ApiCall {
  RequestContext ctx;
  HTTPServerRequest req;
  HTTPServerResponse res;
  Json body;
  immutable(ubyte)[] raw; /// the request body of raw routes (file uploads)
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

class HealthFhirApiController {
  protected ODataEngine engine;
  protected HealthFhirPorts ports;
  protected SecuritySetup security;
  protected string root;
  protected string serviceVersion;
  protected size_t maxBody;
  protected Json capabilities;
  size_t maxFileBody = maxStoredFileBytes; /// largest raw upload (POST /files)

  this(ODataEngine engine, HealthFhirPorts ports, SecuritySetup security, string apiPath = "/api/v1",
    string serviceVersion = "3.0.0", size_t maxBody = 4 * 1024 * 1024, Json capabilities = Json.emptyObject) {
    this.engine = engine;
    this.ports = ports;
    this.security = security;
    this.root = "/" ~ apiPath.strip("/") ~ "/health-fhir";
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
    route(router, "GET", "/files", (ref ApiCall c) @trusted {
      auto t = tenantOf(c.ctx);
      auto patient = c.query("patientId");
      auto files = patient.length ? ports.files.ofPatient(t, patient, caller(c))
        : ports.files.list(t, caller(c), "folder" in c.req.query ? c.query("folder") : null);
      return list(files.map!(f => storedFileJson(f)).array);
    });
    router.post(root ~ "/files", (HTTPServerRequest req, HTTPServerResponse res) @safe {
      serve(req, res, true, (ref ApiCall c) => uploadFile(c), true);
    });
    route(router, "GET", "/files/:id", (ref ApiCall c) => storedFileJson(ports.files.get(tenantOf(c.ctx),
      StoredFileId(c.param("id")), caller(c))));
    route(router, "DELETE", "/files/:id", (ref ApiCall c) {
      ports.files.remove(tenantOf(c.ctx), StoredFileId(c.param("id")), caller(c));
      c.status = 204;
      return Json(null);
    });
    router.get(root ~ "/files/:id/content", &downloadFile);
    route(router, "GET", "/patients/:id/files", (ref ApiCall c) @trusted {
      auto id = c.param("id");
      ports.patients.get(tenantOf(c.ctx), PatientId(id), caller(c)); // 404 for unknown patients
      return list(ports.files.ofPatient(tenantOf(c.ctx), id, caller(c)).map!(f => storedFileJson(f)).array);
    });
    // operations
    operation(router, "users", "unlock", "UnlockUser");
    // children
    foreach (child, order; patientRecords)
      children(router, "patients", child, restResources[child], "patientId", order);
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
      if (!isValidFhirId(id))
        throw HealthFhirException.notFound("patient", id);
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

  protected static Json page(ODataPage p) {
    return Json(["count": Json(p.total), "resources": Json(p.rows)]);
  }

  protected Json meta() {
    auto j = Json.emptyObject;
    j["service"] = "uim-health-fhir";
    j["version"] = serviceVersion;
    j["security"] = security.mode;
    j["language"] = currentLanguage;
    j["resources"] = texts(restResources.keys.sort.array);
    j["values"] = valueListsJson();
    j["scopes"] = texts(knownScopes);
    j["kpis"] = texts(statisticNames);
    return j;
  }

  /// POST /files: the raw body is the file.
  protected Json uploadFile(ref ApiCall c) @trusted {
    UploadFileCommand cmd;
    cmd.tenantId = tenantOf(c.ctx);
    cmd.caller = caller(c);
    cmd.fileName = c.query("fileName", c.header("X-File-Name"));
    if (cmd.fileName.length == 0)
      cmd.fileName = "upload.bin";
    cmd.folder = c.query("folder");
    cmd.patientId = c.query("patientId");
    cmd.description = c.query("description");
    cmd.content = c.raw;
    cmd.channel = "api";
    auto f = ports.files.upload(cmd);
    c.status = 201;
    return storedFileJson(f);
  }

  /// GET /files/{id}/content: the bytes as attachment.
  protected void downloadFile(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    void fail(int status, string message) {
      res.writeJsonBody(errorBody(status.to!string, message, randomUUID.toString, req.requestPath.toString), status);
    }

    auto ctx = security.resolve(req, "rest");
    if (security.requireAuthentication && !ctx.authenticated) {
      fail(401, localizedMessage(new Exception("A valid bearer token is required")));
      return;
    }
    try {
      auto c = callerOf(ctx, engine.enforceScopes);
      auto id = StoredFileId(req.params.get("id", ""));
      auto f = ports.files.get(tenantOf(ctx), id, c);
      writeFileDownload(res, f, ports.files.content(tenantOf(ctx), id, c));
    } catch (HealthFhirException e)
      fail(statusOf(e.kind), localizedMessage(e));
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
    scope Json delegate(ref ApiCall) @safe action, bool rawBody = false) @trusted {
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
        if (rawBody) {
          import vibe.stream.operations : readAll;

          try
            c.raw = cast(immutable(ubyte)[]) req.bodyReader.readAll(maxFileBody);
          catch (Exception e)
            throw new EntitySetException(413, "PayloadTooLarge", "The request body exceeds " ~ maxFileBody.to!string ~ " bytes");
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
      }
    } catch (EntitySetException e) {
      status = e.status;
      body = errorBody(e.status.to!string, localizedMessage(e), requestId, target);
    } catch (HealthFhirException e) {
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
    if (jsonDepth(text) > maxJsonDepth) // the parser is recursive
      throw HealthFhirException.invalid("error.jsonDepth", "JSON", maxJsonDepth.to!string);
    Json j;
    try
      j = parseJsonString(text);
    catch (Exception e)
      throw HealthFhirException.invalid("error.requestJson");
    if (!j.isObject)
      throw HealthFhirException.invalid("error.requestObject");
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
