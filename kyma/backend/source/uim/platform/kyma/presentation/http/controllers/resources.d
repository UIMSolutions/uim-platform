/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// REST driving adapter (JSON over HTTP) for every resource of the registry.
///
///   GET    /api/v1/<resource>[?<field>=<value>…]     → { "items": [...], "count": n }
///   POST   /api/v1/<resource>                        → 201 created resource
///   GET    /api/v1/<resource>/<id>
///   PATCH  /api/v1/<resource>/<id>   (PUT accepted)  partial update
///   DELETE /api/v1/<resource>/<id>                   → 204
///   GET    /api/v1/<resource>/<id>/manifest          Kubernetes custom resource
///   POST   /api/v1/<resource>/<id>/<action>          e.g. /event-subscriptions/<id>/pause
///   GET    /api/v1/statistics · POST /api/v1/reconcile · GET /api/v1/resources
///
/// Errors: { "error": { "code": "...", "message": "..." } } with 400/401/403/404/409/422/500.
/// Tenant, user and permissions come from the SecurityGate.
module uim.platform.kyma.presentation.http.controllers.resources;

import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import uim.platform.kyma;
import uim.platform.kyma.presentation.resources;

mixin(ShowModule!());

@safe:

class KymaRestController {
  protected ResourceRegistry registry;
  protected SecurityGate gate;
  protected string prefix;

  this(ResourceRegistry registry, SecurityGate gate, string prefix = "/api/v1") {
    this.registry = registry;
    this.gate = gate;
    this.prefix = prefix;
  }

  void registerRoutes(URLRouter router) {
    router.get(prefix ~ "/resources", (req, res) => respond(res, () {
      gate.identify(req);
      handleCatalog(req, res);
    }));
    router.get(prefix ~ "/statistics", (req, res) => respond(res, () {
      writeJson(res, 200, registry.statistics(gate.identify(req).tenantId));
    }));
    router.post(prefix ~ "/reconcile", (req, res) => respond(res, () {
      writeJson(res, 200, registry.reconcile(gate.identify(req)));
    }));
    foreach (adapter; registry.adapters)
      registerResource(router, adapter);
  }

  /// One function call per adapter, so each closure captures its own adapter.
  protected void registerResource(URLRouter router, IResourceAdapter adapter) {
    auto base = prefix ~ "/" ~ adapter.path;

    router.get(base, (req, res) => respond(res, () {
      string[string] filters;
      foreach (key, value; req.query.byKeyValue)
        if (!key.startsWith("$"))
          filters[key] = value;
      auto items = adapter.list(gate.identify(req).tenantId, filters);
      writeJson(res, 200, itemsJson(items));
    }));

    router.post(base, (req, res) => respond(res, () {
      auto created = adapter.create(gate.identify(req), jsonBody(req));
      res.headers["Location"] = base ~ "/" ~ created["id"].get!string;
      writeJson(res, 201, created);
    }));

    router.get(base ~ "/:id", (req, res) => respond(res, () {
      auto row = adapter.get(gate.identify(req).tenantId, req.params["id"]);
      if (row.type == Json.Type.null_)
        throw new ResourceError(404, "NotFound", adapter.typeName ~ " '" ~ req.params["id"] ~ "' not found");
      writeJson(res, 200, row);
    }));

    auto updateHandler = (HTTPServerRequest req, HTTPServerResponse res) => respond(res, () {
      writeJson(res, 200, adapter.update(gate.identify(req), req.params["id"], jsonBody(req)));
    });
    router.patch(base ~ "/:id", updateHandler);
    router.put(base ~ "/:id", updateHandler);

    router.delete_(base ~ "/:id", (req, res) => respond(res, () {
      adapter.remove(gate.identify(req), req.params["id"]);
      writeNothing(res);
    }));

    router.get(base ~ "/:id/manifest", (req, res) => respond(res, () {
      auto m = adapter.manifest(gate.identify(req).tenantId, req.params["id"]);
      if (m.type == Json.Type.null_)
        throw new ResourceError(404, "NotFound", "No manifest for " ~ adapter.typeName ~ " '" ~ req.params["id"] ~ "'");
      writeJson(res, 200, m);
    }));

    router.post(base ~ "/:id/:action", (req, res) => respond(res, () {
      auto params = req.contentType == "application/json" ? jsonBody(req) : Json.emptyObject;
      writeJson(res, 200, adapter.invoke(gate.identify(req), req.params["id"], req.params["action"], params));
    }));
  }

  /// GET /api/v1/resources — the catalogue (paths, fields, actions).
  void handleCatalog(HTTPServerRequest req, HTTPServerResponse res) {
    auto list = Json.emptyArray;
    foreach (a; registry.adapters) {
      auto fields = Json.emptyArray;
      foreach (f; a.inputFields) {
        auto j = Json.emptyObject;
        j["name"] = f.name;
        j["kind"] = enumText(f.kind);
        if (f.options.length) {
          auto opts = Json.emptyArray;
          foreach (o; f.options)
            opts ~= Json(o);
          j["options"] = opts;
        }
        fields ~= j;
      }
      auto actions = Json.emptyArray;
      foreach (act; a.actions)
        actions ~= Json(act.name);
      list ~= Json.emptyObject
        .set("path", prefix ~ "/" ~ a.path)
        .set("title", a.title)
        .set("odataEntitySet", a.setName)
        .set("parentField", a.parentField)
        .set("inputFields", fields)
        .set("actions", actions);
    }
    writeJson(res, 200, Json.emptyObject.set("items", list));
  }
}
