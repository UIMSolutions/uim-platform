/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.presentation.http.controllers.resource;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// REST adapter of a generic resource:
///   GET/POST {base}/<resource>   GET/PUT/DELETE {base}/<resource>/:id
class ResourceController {
  protected IResourceAdapter adapter;
  protected string basePath;

  this(IResourceAdapter adapter, string apiPath, string segment) {
    this.adapter = adapter;
    this.basePath = apiPath.stripRight("/") ~ "/" ~ segment;
  }

  void registerRoutes(URLRouter router) {
    router.get(basePath, &list);
    router.post(basePath, &create);
    router.get(basePath ~ "/:id", &get);
    router.put(basePath ~ "/:id", &update);
    router.delete_(basePath ~ "/:id", &remove);
  }

  void list(HTTPServerRequest req, HTTPServerResponse res) {
    answer(res, (caller) {
      auto rows = adapter.rows(caller.tenantId);
      return successResponse("Retrieved", 200, Json.emptyObject.set("count", rows.length).set("resources", Json(rows)));
    }, req);
  }

  void get(HTTPServerRequest req, HTTPServerResponse res) {
    answer(res, (caller) {
      auto row = adapter.one(caller.tenantId, req.params["id"]);
      return row.type == Json.Type.null_ ? errorResponse("Not found", 404) : successResponse("Retrieved", 200, row);
    }, req);
  }

  void create(HTTPServerRequest req, HTTPServerResponse res) {
    answer(res, caller => outcome(adapter.create(caller.tenantId, caller.userId, req.json), 201), req);
  }

  void update(HTTPServerRequest req, HTTPServerResponse res) {
    answer(res, caller => outcome(adapter.update(caller.tenantId, req.params["id"], caller.userId, req.json), 200), req);
  }

  void remove(HTTPServerRequest req, HTTPServerResponse res) {
    answer(res, caller => outcome(adapter.remove(caller.tenantId, req.params["id"], caller.userId), 200), req);
  }

  protected static Json outcome(UsecaseResult r, int status) {
    return r.isSuccess ? successResponse(r.message, status, Json.emptyObject.set("id", r.id))
      : errorResponse(r.message, httpStatusOf(r));
  }

  protected static void answer(HTTPServerResponse res, scope Json delegate(RequestIdentity) @safe action, HTTPServerRequest req) {
    Json body;
    try
      body = action(identityOf(req));
    catch (AccessDeniedException e)
      body = errorResponse(e.msg, 403);
    catch (PayloadException e)
      body = errorResponse(e.msg, 400);
    catch (JSONException)
      body = errorResponse("Request body is not valid JSON", 400);
    catch (Exception e) {
      logError("agentry rest: %s", e.msg);
      body = errorResponse("Internal error", 500);
    }
    res.writeJsonBody(body, body.code);
  }
}
