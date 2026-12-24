/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// REST API under <root>/datasphere-composer (default /api/v1/datasphere-composer).
/// Every management call goes through the OData engine, so REST, OData
/// and the CLI validate, authorize and answer alike.
///
///   GET    /<resource>[?$filter=…&$orderby=…&$top=…&$skip=…&$search=…]   → {count, resources}
///   GET    /<resource>/{id}
///   POST   /<resource>                                                  → 201
///   PUT    /<resource>/{id}      (also PATCH; partial update)
///   DELETE /<resource>/{id}                                             → 204
///
///   resources: providers, data-products, unification-rules, source-configs,
///   attribute-mappings, source-records, customer-profiles (read + delete),
///   composition-runs (read + delete), tenants (provider tenant), users,
///   roles, logs (read only)
///
///   Children
///   GET    /providers/{id}/data-products
///   GET    /data-products/{id}/source-configs | /source-records
///   GET    /source-configs/{id}/attribute-mappings
///   Composition
///   GET    /check[?dataProductIds=a,b]        {valid, errors, warnings, findings}
///   POST   /composition-runs                  {name?, description?, dataProductIds?} → the run (201)
///   POST   /data-products/{id}/ingest         {records: [...], externalIdAttribute?} → {records} (201)
///   Operations
///   POST   /users/{id}/unlock | /logs/purge | /housekeeping | /demo-data
///   Header of the UI
///   GET    /notifications          → {count, resources} in the caller's language
///   GET    /search?q=…&top=…       → {count, resources}
///   GET    /statistics | /capabilities | /meta
///   Role and right management
///   GET    /rights                 → {count, resources: [{scope, label, description, implies}]}
///   File storage (Read: list, download; Configure: upload, change, delete)
///   GET    /files[?folder=…&q=…]   → {count, resources, usage}
///   GET    /files/folders          → {count, resources}
///   POST   /files                  multipart/form-data (file, folder?, description?, id?) or the raw
///                                  content with ?name=…&folder=…&description=… → the file (201)
///   GET    /files/{id}             the metadata
///   GET    /files/{id}/content     the content (?inline=true for safe types)
///   PATCH  /files/{id}             {name?, folder?, description?}
///   DELETE /files/{id}                                                  → 204
///
/// Errors answer {"error": {code, message, requestId, target}} with
/// 400/401/403/404/405/409/413/422/500; messages in the caller's language.
module uim.platform.datasphere_composer.presentation.http.controllers.api;

import std.uuid : randomUUID;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.stream.operations : readAllUTF8;
import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// REST resource path → entity set.
enum string[string] restResources = [
    "providers": "Providers", "data-products": "Products", "unification-rules": "Rules",
    "source-configs": "Configs", "attribute-mappings": "Mappings", "source-records": "Records",
    "customer-profiles": "Profiles", "composition-runs": "Runs", "tenants": "Tenants", "users": "Users",
    "roles": "Roles", "logs": "LogEntries"
  ];

/// A child collection of a resource: parent path, child path, reference attribute, default order.
private struct ChildRoute {
  string parent;
  string child;
  string reference;
  string orderBy;
}

private enum ChildRoute[] childRoutes = [
    ChildRoute("providers", "data-products", "providerId", "name"),
    ChildRoute("data-products", "source-configs", "dataProductId", "name"),
    ChildRoute("data-products", "source-records", "dataProductId", "createdAt"),
    ChildRoute("source-configs", "attribute-mappings", "configId", "sortOrder")
  ];

/// Resources created by actions instead of POST.
private enum string[] readOnlyCollections = ["composition-runs", "customer-profiles", "logs"];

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
  bool fileInline; /// Content-Disposition inline instead of attachment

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

class ComposerApiController {
  protected ODataEngine engine;
  protected ComposerPorts ports;
  protected SecuritySetup security;
  protected string root;
  protected string serviceVersion;
  protected size_t maxBody;
  long maxFileBytes = 25 * 1024 * 1024; /// largest upload (file storage)
  protected Json capabilities;

  this(ODataEngine engine, ComposerPorts ports, SecuritySetup security, string apiPath = "/api/v1",
    string serviceVersion = "3.0.0", size_t maxBody = 4 * 1024 * 1024, Json capabilities = Json.emptyObject) {
    this.engine = engine;
    this.ports = ports;
    this.security = security;
    this.root = "/" ~ apiPath.strip("/") ~ "/datasphere-composer";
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
    // composition
    route(router, "GET", "/check", (ref ApiCall c) => withFindings(engine.invoke(c.ctx, "CheckComposition",
        Json(["dataProductIds": Json(c.query("dataProductIds"))]))));
    route(router, "POST", "/composition-runs", (ref ApiCall c) {
      c.status = 201;
      return withFindings(engine.invoke(c.ctx, "StartRun", pick(c.body, "name", "description", "dataProductIds")));
    });
    route(router, "POST", "/data-products/:id/ingest", (ref ApiCall c) {
      auto p = pick(c.body, "records", "externalIdAttribute");
      if ("records" in p && p["records"].type == Json.Type.array)
        p["records"] = p["records"].toString; // the action takes the records as JSON text
      p["dataProductId"] = c.param("id");
      c.status = 201;
      return engine.invoke(c.ctx, "IngestRecords", p);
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
    // role and right management
    route(router, "GET", "/rights", (ref ApiCall c) => list(rightDefinitions.map!(d => rightRow(d, currentLanguage)).array));
    // file storage
    fileRoutes(router);
    // operations
    operation(router, "users", "unlock", "UnlockUser");
    // children
    foreach (r; childRoutes)
      children(router, r.parent, r.child, restResources[r.child], r.reference, r.orderBy);
    // CRUD of every resource
    foreach (path, set; restResources)
      resource(router, path, set);
  }

  // ── file storage ──────────────────────────────────────────────────────────

  protected void fileRoutes(URLRouter router) {
    route(router, "GET", "/files", (ref ApiCall c) {
      auto rows = ports.files.list(tenantOf(c.ctx), caller(c), c.query("folder"), c.query("q")).map!(f => fileRow(f)).array;
      auto j = list(rows);
      auto u = ports.files.usage(tenantOf(c.ctx), caller(c));
      j["usage"] = Json(["files": Json(u.files), "bytes": Json(u.bytes), "maxFileBytes": Json(u.maxFileBytes),
          "quotaBytes": Json(u.quotaBytes)]);
      return j;
    });
    route(router, "GET", "/files/folders", (ref ApiCall c) => list(ports.files.folders(tenantOf(c.ctx), caller(c))
      .map!(f => Json(f)).array));
    route(router, "POST", "/files", (ref ApiCall c) @trusted {
      auto r = uploadRequest(c);
      c.status = 201;
      return fileRow(ports.files.upload(r));
    }, false);
    route(router, "GET", "/files/:id", (ref ApiCall c) => fileRow(ports.files.get(tenantOf(c.ctx),
      StoredFileId(c.param("id")), caller(c))));
    route(router, "GET", "/files/:id/content", (ref ApiCall c) {
      auto d = ports.files.download(tenantOf(c.ctx), StoredFileId(c.param("id")), caller(c));
      c.file = d.content;
      c.fileType = d.file.contentType;
      c.fileName = d.file.name;
      c.fileInline = c.query("inline") == "true" && isInlineSafe(d.file.contentType);
      return Json(null);
    });
    auto change = (ref ApiCall c) {
      UpdateFileRequest r;
      r.tenantId = tenantOf(c.ctx);
      r.caller = caller(c);
      r.id = c.param("id");
      foreach (k; ["name", "folder", "description"])
        if (k in c.body && c.body[k].type == Json.Type.string) {
          auto v = c.body[k].get!string;
          final switch (k) {
          case "name":
            r.name = v;
            break;
          case "folder":
            r.folder = v;
            break;
          case "description":
            r.description = v;
            break;
          }
        }
      return fileRow(ports.files.update(r));
    };
    route(router, "PATCH", "/files/:id", change);
    route(router, "PUT", "/files/:id", change);
    route(router, "DELETE", "/files/:id", (ref ApiCall c) {
      ports.files.remove(tenantOf(c.ctx), StoredFileId(c.param("id")), caller(c));
      c.status = 204;
      return Json(null);
    });
  }

  /// An upload: multipart/form-data with a "file" part, or the raw body.
  protected UploadFileRequest uploadRequest(ref ApiCall c) @trusted {
    import std.file : read;
    import vibe.stream.operations : readAll;

    UploadFileRequest r;
    r.tenantId = tenantOf(c.ctx);
    r.caller = caller(c);
    auto limit = cast(size_t) maxFileBytes + 1;
    if (c.header("Content-Type").startsWith("multipart/form-data")) {
      auto part = "file" in c.req.files;
      if (part is null)
        throw ComposerException.invalid("error.required", "@field.content");
      r.name = part.filename.name;
      auto declared = part.headers.get("Content-Type", "");
      r.contentType = declared == "application/octet-stream" ? "" : declared;
      r.content = cast(const(ubyte)[]) read(part.tempPath.toString);
      r.folder = c.req.form.get("folder", "");
      r.description = c.req.form.get("description", "");
      r.id = c.req.form.get("id", "");
      auto name = c.req.form.get("name", "");
      if (name.length)
        r.name = name;
    } else {
      r.name = c.query("name");
      r.folder = c.query("folder");
      r.description = c.query("description");
      r.id = c.query("id");
      auto declared = c.header("Content-Type");
      r.contentType = declared == "application/octet-stream" ? "" : declared;
      try
        r.content = c.req.bodyReader.readAll(limit);
      catch (Exception)
        throw ComposerException.invalid("error.tooLarge", "@term.file", maxFileBytes.to!string);
    }
    return r;
  }

  static Json fileRow(const StoredFile f) {
    auto j = Json.emptyObject;
    j["id"] = f.id.value;
    j["name"] = f.name;
    j["folder"] = f.folder;
    j["description"] = f.description;
    j["contentType"] = f.contentType;
    j["size"] = f.size;
    j["checksum"] = f.checksum;
    j["createdAt"] = isoTimeText(f.createdAt.toStdTime);
    j["createdBy"] = f.createdBy.value;
    j["updatedAt"] = isoTimeText(f.updatedAt.toStdTime);
    j["updatedBy"] = f.updatedBy.value;
    return j;
  }

  static Json rightRow(const RightDefinition d, string language) {
    auto j = Json.emptyObject;
    j["scope"] = d.scope_;
    j["label"] = rightLabel(language, d.scope_);
    j["description"] = rightDescription(language, d.scope_);
    j["implies"] = texts(d.implies);
    return j;
  }

  // ── building blocks ───────────────────────────────────────────────────────

  protected void resource(URLRouter router, string path, string set) {
    route(router, "GET", "/" ~ path, (ref ApiCall c) => page(engine.query(c.ctx, set, c.queryOptions)));
    route(router, "GET", "/" ~ path ~ "/:id", (ref ApiCall c) => engine.read(c.ctx, set, c.param("id")));
    if (!readOnlyCollections.canFind(path)) // POST /composition-runs starts a run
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
        throw ComposerException.notFound("resource", id);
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

  protected static Json page(ODataPage p) {
    return Json(["count": Json(p.total), "resources": Json(p.rows)]);
  }

  protected Json meta() {
    auto j = Json.emptyObject;
    j["service"] = "uim-datasphere-composer";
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
    route(router, method, path, action, method == "POST" || method == "PUT" || method == "PATCH");
  }

  /// withBody = false: the action reads the request body itself (uploads).
  protected void route(URLRouter router, string method, string path, Json delegate(ref ApiCall) @safe action,
    bool withBody) {
    auto full = root ~ path;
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
    bool fileInline;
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
        fileInline = c.fileInline;
      }
    } catch (EntitySetException e) {
      status = e.status;
      body = errorBody(e.status.to!string, localizedMessage(e), requestId, target);
    } catch (ComposerException e) {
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
      res.headers["Content-Disposition"] = contentDisposition(fileName, fileInline);
      res.headers["X-Content-Type-Options"] = "nosniff";
      res.writeBody(fileOf, fileType);
    } else if (status == 204 || status == 304) {
      res.statusCode = status;
      res.writeVoidBody();
    } else
      res.writeJsonBody(body, status);
  }

  /// Content-Disposition with an ASCII fallback and the UTF-8 name (RFC 6266 / 5987).
  static string contentDisposition(string fileName, bool inline = false) {
    import std.uri : encodeComponent;

    auto ascii = fileName.map!(c => c < 0x20 || c >= 0x7F || c == '"' || c == '\\' ? '_' : cast(char) c).to!string;
    return (inline ? "inline" : "attachment") ~ `; filename="` ~ ascii ~ `"; filename*=UTF-8''` ~ encodeComponent(fileName);
  }

  static Json parseBody(string text) @trusted {
    if (text.strip.length == 0)
      return Json.emptyObject;
    if (jsonDepth(text) > maxJsonDepth) // the parser is recursive
      throw ComposerException.invalid("error.jsonDepth", "JSON", maxJsonDepth.to!string);
    Json j;
    try
      j = parseJsonString(text);
    catch (Exception e)
      throw ComposerException.invalid("error.requestJson");
    if (!j.isObject)
      throw ComposerException.invalid("error.requestObject");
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
