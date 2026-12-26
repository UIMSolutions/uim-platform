/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// OData v4 endpoint for SAP Fiori / UI5 (sap.ui.model.odata.v4.ODataModel).
///
///   GET    <base>/                         service document
///   GET    <base>/$metadata                CSDL (EDMX)
///   GET    <base>/<Set>[?$filter&$orderby&$select&$top&$skip&$count&$search]
///   GET    <base>/<Set>/$count
///   GET    <base>/<Set>('<key>')
///   POST   <base>/<Set>
///   PATCH  <base>/<Set>('<key>')
///   DELETE <base>/<Set>('<key>')
///   GET    <base>/Statistics               singleton
///   POST   <base>/<Action>                 unbound actions, JSON body {"id": ..., ...}
///
/// $batch is not supported — configure the UI5 model with groupId "$direct".
module uim.platform.agentry.presentation.odata.controller;

import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.http.common : HTTPMethod;
import vibe.textfilter.urlencode : urlDecode;
import uim.platform.agentry;
import uim.platform.agentry.presentation.odata.model;
import uim.platform.agentry.presentation.odata.metadata;
import uim.platform.agentry.presentation.odata.query;

mixin(ShowModule!());

@safe:

/// The parsed resource path (after the service root).
struct ODataResource {
  string name; /// entity set, singleton or action
  string key; /// entity key, if addressed
  bool hasKey;
  bool countOnly; /// <Set>/$count
}

/// Parse "Devices", "Devices/$count", "Devices('a')", "Devices(id='a')".
ODataResource parseResourcePath(string path) {
  ODataResource r;
  auto p = path.strip("/");
  if (p.endsWith("/$count")) {
    r.countOnly = true;
    p = p[0 .. $ - "/$count".length];
  }
  if (p.canFind("/"))
    throw new OperationError(400, "UnsupportedPath", "Navigation paths are not supported: " ~ path);

  auto open = p.indexOf('(');
  if (open < 0) {
    r.name = p;
    return r;
  }
  if (!p.endsWith(")"))
    throw new OperationError(400, "InvalidKey", "Invalid key in " ~ path);

  r.name = p[0 .. open];
  auto key = p[open + 1 .. $ - 1];
  auto eq = key.indexOf('=');
  if (eq >= 0)
    key = key[eq + 1 .. $];
  if (key.length >= 2 && key[0] == '\'' && key[$ - 1] == '\'')
    key = key[1 .. $ - 1].replace("''", "'");
  r.key = key;
  r.hasKey = r.key.length > 0; // "Action()" is a call, not a key
  return r;
}

class AgentryODataController : EntityOperations {
  protected string basePath;
  protected string metadataXml;

  this(AgentryPorts ports, string basePath) {
    super(ports);
    this.basePath = basePath.stripRight("/");
    this.metadataXml = buildMetadataXml(model);
  }

  void registerRoutes(URLRouter router) {
    router.get(basePath, &handleServiceDocument);
    router.get(basePath ~ "/", &handleServiceDocument);
    router.get(basePath ~ "/$metadata", &handleMetadata);
    router.any(basePath ~ "/*", &handle);
  }

  // ── Endpoints ───────────────────────────────────────────────────────────

  void handleServiceDocument(HTTPServerRequest req, HTTPServerResponse res) {
    writeJson(res, 200, buildServiceDocument(model, basePath ~ "/$metadata"));
  }

  void handleMetadata(HTTPServerRequest req, HTTPServerResponse res) {
    res.headers["OData-Version"] = "4.0";
    res.writeBody(metadataXml, 200, "application/xml");
  }

  void handle(HTTPServerRequest req, HTTPServerResponse res) {
    try {
      auto path = urlDecode(req.requestPath.toString[basePath.length .. $]);
      auto resource = parseResourcePath(path);
      if (resource.name == "$metadata")
        return handleMetadata(req, res);
      if (resource.name.length == 0)
        return handleServiceDocument(req, res);
      if (resource.name == "$batch")
        throw new OperationError(501, "NotImplemented", "$batch is not supported — use groupId $direct");

      auto identity = identityOf(req);
      auto ieee754 = ieee754Compatible(req);

      if (model.hasAction(resource.name)) {
        if (req.method != HTTPMethod.POST)
          throw new OperationError(405, "MethodNotAllowed", resource.name ~ " must be invoked with POST");
        require(identity, scopeOfAction(resource.name));
        auto action = model.findAction(resource.name);
        auto set = model.find(action.returnEntitySet);
        auto result = invokeAction(action.name, identity, optionalBody(req));
        return writeEntity(res, 200, "$metadata#" ~ set.name ~ "/$entity", adapt(result, set, ieee754));
      }

      if (!model.has(resource.name))
        throw new OperationError(404, "NotFound", "Unknown resource '" ~ resource.name ~ "'");
      auto set = model.find(resource.name);
      auto isRead = req.method == HTTPMethod.GET || req.method == HTTPMethod.HEAD;
      require(identity, isRead ? accessTo(set.name).read : req.method == HTTPMethod.DELETE ? accessTo(set.name).remove
          : accessTo(set.name).write);

      switch (req.method) {
      case HTTPMethod.GET:
        if (set.singleton)
          return writeEntity(res, 200, "$metadata#" ~ set.name, adapt(singletonOf(set, identity), set, ieee754));
        if (resource.hasKey)
          return writeEntity(res, 200, "$metadata#" ~ set.name ~ "/$entity",
            adapt(requireEntity(set, identity.tenantId, resource.key), set, ieee754));
        return readCollection(req, res, set, identity, resource.countOnly, ieee754);

      case HTTPMethod.POST:
        if (!set.insertable || resource.hasKey)
          throw new OperationError(405, "MethodNotAllowed", set.name ~ " does not support POST here");
        auto created = createEntity(set, identity, requestBody(req));
        res.headers["Location"] = basePath ~ "/" ~ set.name ~ "('" ~ created["id"].get!string ~ "')";
        return writeEntity(res, 201, "$metadata#" ~ set.name ~ "/$entity", adapt(created, set, ieee754));

      case HTTPMethod.PATCH, HTTPMethod.PUT:
        if (!set.updatable || !resource.hasKey)
          throw new OperationError(405, "MethodNotAllowed", set.name ~ " does not support updates");
        return writeEntity(res, 200, "$metadata#" ~ set.name ~ "/$entity",
          adapt(updateEntity(set, identity, resource.key, requestBody(req)), set, ieee754));

      case HTTPMethod.DELETE:
        if (!set.deletable || !resource.hasKey)
          throw new OperationError(405, "MethodNotAllowed", set.name ~ " does not support DELETE");
        deleteEntity(set, identity, resource.key);
        res.headers["OData-Version"] = "4.0";
        res.statusCode = 204;
        res.writeVoidBody();
        return;

      default:
        throw new OperationError(405, "MethodNotAllowed", "Method not allowed");
      }
    } catch (OperationError e) {
      writeError(res, e.status, e.code, e.msg);
    } catch (ODataQueryException e) {
      writeError(res, 400, "InvalidQuery", e.msg);
    } catch (PayloadException e) {
      writeError(res, 400, "InvalidPayload", e.msg);
    } catch (AccessDeniedException e) {
      writeError(res, 403, "Forbidden", e.msg);
    } catch (Exception e) {
      logError("agentry odata: %s", e.msg);
      writeError(res, 500, "InternalError", "Internal error");
    }
  }

  // ── Reading ─────────────────────────────────────────────────────────────

  protected void readCollection(HTTPServerRequest req, HTTPServerResponse res,
      const ODataEntitySetDef set, RequestIdentity identity, bool countOnly, bool ieee754) {
    auto names = set.properties.map!(p => p.name).array;
    auto query = parseQuery((name) => req.query.get(name, ""), names, set.key);

    size_t total;
    auto page = query.apply(rowsOf(set, identity.tenantId), total);

    if (countOnly) {
      res.headers["OData-Version"] = "4.0";
      res.writeBody(total.to!string, 200, "text/plain");
      return;
    }

    auto context = "$metadata#" ~ set.name;
    if (query.select.length > 0)
      context ~= "(" ~ query.select.join(",") ~ ")";

    auto payload = Json.emptyObject;
    payload["@odata.context"] = context;
    if (query.count)
      payload["@odata.count"] = ieee754 ? Json(total.to!string) : Json(total);
    auto value = Json.emptyArray;
    foreach (row; page)
      value ~= adapt(row, set, ieee754);
    payload["value"] = value;
    writeJson(res, 200, payload);
  }

  // ── Helpers ─────────────────────────────────────────────────────────────

  /// IEEE754Compatible=true: Edm.Int64 values are sent as strings (UI5 default).
  protected static Json adapt(Json row, const ODataEntitySetDef set, bool ieee754) {
    if (!ieee754 || row.type != Json.Type.object)
      return row;
    foreach (name; set.propertiesOfType(cast(string) Edm.int64))
      if (auto v = name in row)
        if (v.type == Json.Type.int_)
          row[name] = v.get!long.to!string;
    return row;
  }

  protected Json requestBody(HTTPServerRequest req) {
    Json body;
    try
      body = req.json;
    catch (Exception e)
      throw new OperationError(400, "InvalidPayload", "Request body is not valid JSON: " ~ e.msg);
    if (body.type != Json.Type.object)
      throw new OperationError(400, "InvalidPayload", "Request body must be a JSON object");
    return body;
  }

  /// Actions without parameters may be posted with an empty body.
  protected Json optionalBody(HTTPServerRequest req) {
    Json body;
    try
      body = req.json;
    catch (Exception e)
      throw new OperationError(400, "InvalidPayload", "Request body is not valid JSON: " ~ e.msg);
    return body.type == Json.Type.object ? body : Json.emptyObject;
  }

  protected static bool ieee754Compatible(HTTPServerRequest req) {
    return req.headers.get("Accept", "").canFind("IEEE754Compatible=true")
      || req.headers.get("Content-Type", "").canFind("IEEE754Compatible=true");
  }

  protected void writeEntity(HTTPServerResponse res, int status, string context, Json entity) {
    auto payload = Json.emptyObject;
    payload["@odata.context"] = context;
    foreach (k, v; entity.get!(Json[string]))
      payload[k] = v;
    writeJson(res, status, payload);
  }

  protected static void writeJson(HTTPServerResponse res, int status, Json payload) {
    res.headers["OData-Version"] = "4.0";
    res.writeBody(payload.toString, status, "application/json;odata.metadata=minimal");
  }

  protected static void writeError(HTTPServerResponse res, int status, string code, string message) {
    auto err = Json.emptyObject;
    err["code"] = code;
    err["message"] = message;
    auto payload = Json.emptyObject;
    payload["error"] = err;
    writeJson(res, status, payload);
  }
}

///
unittest {
  mixin(ShowTest!("parseResourcePath"));

  auto r = parseResourcePath("/Devices");
  assert(r.name == "Devices" && !r.hasKey && !r.countOnly);

  r = parseResourcePath("Devices('a''b')");
  assert(r.name == "Devices" && r.hasKey && r.key == "a'b");

  r = parseResourcePath("Deployments(id='x')");
  assert(r.key == "x");

  r = parseResourcePath("SyncSessions/$count");
  assert(r.countOnly && r.name == "SyncSessions");

  r = parseResourcePath("PublishAppVersion()");
  assert(r.name == "PublishAppVersion" && !r.hasKey);
}
