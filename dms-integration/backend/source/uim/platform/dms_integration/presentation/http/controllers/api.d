/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// REST API under <root>/dms-integration (default /api/v1/dms-integration).
/// Every management call goes through the OData engine, so REST, OData
/// and the CLI validate, authorize and answer alike.
///
///   GET    /<resource>[?$filter=…&$orderby=…&$top=…&$skip=…&$search=…]   → {count, resources}
///   GET    /<resource>/{id}
///   POST   /<resource>                                                  → 201
///   PUT    /<resource>/{id}      (also PATCH; partial update)
///   DELETE /<resource>/{id}                                             → 204
///
///   resources: repositories, folders, documents, versions (read only),
///   permissions, tenants (provider tenant), users, roles, logs (read only)
///
///   Document management
///   POST   /repositories/{id}/check                 → {repositoryId, ok, status, message}
///   GET    /repositories/{id}/folders | /documents  → the content of the repository
///   GET    /folders/{id}/folders | /documents       → the sub folders and documents
///   POST   /documents/{id}/checkout | cancel-checkout          → the document
///   POST   /documents/{id}/checkin {major?, comment?}         → the document
///   POST   /documents/{id}/activate | obsolete | archive | restore → the document
///   PUT    /documents/{id}/content  raw body ?fileName=…        → the document
///   GET    /documents/{id}/content                             → the current content
///   GET    /documents/{id}/versions | /permissions             → its versions and permissions
///   GET    /versions/{id}/content                              → the content of a version
///   File storage (Read; upload: Write; delete: uploader or Admin)
///   GET    /files[?folder=…]        → {count, resources}
///   POST   /files  raw content ?fileName=…&folder=…&documentId=…&description=… → 201
///   GET    /files/{id}  |  GET /files/{id}/content  |  DELETE /files/{id}
///   Operations
///   POST   /users/{id}/unlock | /logs/purge | /housekeeping | /demo-data
///   Header of the UI
///   GET    /notifications          → {count, resources} in the caller's language
///   GET    /search?q=…&top=…       → {count, resources}
///   GET    /statistics | /capabilities | /meta
///
/// Errors answer {"error": {code, message, requestId, target}} with
/// 400/401/403/404/405/409/413/422/500; messages in the caller's language.
module uim.platform.dms_integration.presentation.http.controllers.api;

import std.uuid : randomUUID;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.stream.operations : readAll, readAllUTF8;
import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

/// REST resource path → entity set.
enum string[string] restResources = [
    "repositories": "Repositories", "folders": "Folders", "documents": "Documents", "versions": "DocumentVersions",
    "permissions": "Permissions", "tenants": "Tenants", "users": "Users", "roles": "Roles", "logs": "LogEntries"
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

class DmsApiController {
  protected ODataEngine engine;
  protected DmsPorts ports;
  protected SecuritySetup security;
  protected string root;
  protected string serviceVersion;
  protected size_t maxBody;
  protected Json capabilities;

  this(ODataEngine engine, DmsPorts ports, SecuritySetup security, string apiPath = "/api/v1",
    string serviceVersion = "2.0.0", size_t maxBody = 16 * 1024 * 1024, Json capabilities = Json.emptyObject) {
    this.engine = engine;
    this.ports = ports;
    this.security = security;
    this.root = "/" ~ apiPath.strip("/") ~ "/dms-integration";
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
    // document management
    operation(router, "repositories", "check", "CheckRepository");
    operation(router, "documents", "checkout", "CheckOutDocument");
    operation(router, "documents", "cancel-checkout", "CancelCheckOut");
    operation(router, "documents", "checkin", "CheckInDocument", "major", "comment");
    operation(router, "documents", "activate", "ActivateDocument");
    operation(router, "documents", "obsolete", "ObsoleteDocument");
    operation(router, "documents", "archive", "ArchiveDocument");
    operation(router, "documents", "restore", "RestoreDocument");
    router.put(root ~ "/documents/:id/content", (HTTPServerRequest req, HTTPServerResponse res) @safe {
      serve(req, res, true, (ref ApiCall c) => uploadContent(c), true);
    });
    router.get(root ~ "/documents/:id/content", (HTTPServerRequest req, HTTPServerResponse res) @safe {
      download(req, res, (const RequestContext ctx, Caller who, string id) => ports.documents.content(tenantOf(ctx),
        DocumentId(id), who));
    });
    router.get(root ~ "/versions/:id/content", (HTTPServerRequest req, HTTPServerResponse res) @safe {
      download(req, res, (const RequestContext ctx, Caller who, string id) => ports.documents.versionContent(
        tenantOf(ctx), DocumentVersionId(id), who));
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
      "folder" in c.req.query ? c.query("folder") : null, c.query("q")).map!(f => storedFileJson(f)).array));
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
    // operations
    operation(router, "users", "unlock", "UnlockUser");
    // children
    children(router, "repositories", "folders", "Folders", "repositoryId", "path");
    children(router, "repositories", "documents", "Documents", "repositoryId", "name");
    children(router, "repositories", "permissions", "Permissions", "repositoryId", "principalId");
    children(router, "folders", "folders", "Folders", "parentFolderId", "name");
    children(router, "folders", "documents", "Documents", "folderId", "name");
    children(router, "folders", "permissions", "Permissions", "folderId", "principalId");
    children(router, "documents", "versions", "DocumentVersions", "documentId", "createdAt desc");
    children(router, "documents", "permissions", "Permissions", "documentId", "principalId");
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
        throw DmsException.notFound("resource", id);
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
    j["service"] = "uim-dms-integration";
    j["version"] = serviceVersion;
    j["security"] = security.mode;
    j["language"] = currentLanguage;
    j["resources"] = texts(restResources.keys.sort.array);
    j["documentTypes"] = texts(domainEnumValues!DocumentType);
    j["repositoryTypes"] = texts(domainEnumValues!RepositoryType);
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

  /// POST /files: the raw body is the file.
  protected Json uploadFile(ref ApiCall c) @trusted {
    UploadFileCommand cmd;
    cmd.tenantId = tenantOf(c.ctx);
    cmd.caller = caller(c);
    cmd.fileName = c.query("fileName", c.header("X-File-Name"));
    if (cmd.fileName.length == 0)
      cmd.fileName = "upload.bin";
    cmd.folder = c.query("folder");
    cmd.documentId = c.query("documentId");
    cmd.description = c.query("description");
    cmd.content = c.raw;
    cmd.channel = "api";
    auto f = ports.files.upload(cmd);
    c.status = 201;
    return storedFileJson(f);
  }

  /// PUT /documents/{id}/content: the raw body is the new content.
  protected Json uploadContent(ref ApiCall c) @trusted {
    auto t = tenantOf(c.ctx);
    auto input = ContentInput(c.query("fileName", c.header("X-File-Name")), c.raw, "api");
    auto d = ports.documents.setContent(t, DocumentId(c.param("id")), input, caller(c));
    return engine.read(c.ctx, "Documents", d.id.value);
  }

  /// GET …/content of a document or version.
  protected void download(HTTPServerRequest req, HTTPServerResponse res,
    ContentResult delegate(const RequestContext, Caller, string) @safe fetch) @trusted {
    void fail(int status, string message) {
      res.writeJsonBody(errorBody(status.to!string, message, randomUUID.toString, req.requestPath.toString), status);
    }

    auto ctx = security.resolve(req, "rest");
    if (security.requireAuthentication && !ctx.authenticated) {
      fail(401, localizedMessage(new Exception("A valid bearer token is required")));
      return;
    }
    try
      writeContentDownload(res, fetch(ctx, callerOf(ctx, engine.enforceScopes), req.params.get("id", "")));
    catch (DmsException e)
      fail(statusOf(e.kind), localizedMessage(e));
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
    } catch (DmsException e)
      fail(statusOf(e.kind), localizedMessage(e));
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
      }
    } catch (EntitySetException e) {
      status = e.status;
      body = errorBody(e.status.to!string, localizedMessage(e), requestId, target);
    } catch (DmsException e) {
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
      throw DmsException.invalid("error.requestJson");
    if (!j.isObject)
      throw DmsException.invalid("error.requestObject");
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
