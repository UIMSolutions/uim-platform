/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Services of the app header and of the mobile clients:
///   GET    {base}/search?q=…&top=…
///   GET    {base}/notifications
///   POST   {base}/notifications/read     {ids: […]} (empty = all)
///   DELETE {base}/notifications/:id      hide for the caller
///   GET    {base}/client/:deviceId       configuration of an Agentry client
module uim.platform.agentry.presentation.http.controllers.shell;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class ShellController {
  protected AgentryPorts ports;
  protected string base;

  this(AgentryPorts ports, string apiPath) {
    this.ports = ports;
    this.base = apiPath.stripRight("/");
  }

  void registerRoutes(URLRouter router) {
    router.get(base ~ "/search", &search);
    router.get(base ~ "/notifications", &notifications);
    router.post(base ~ "/notifications/read", &markRead);
    router.delete_(base ~ "/notifications/:id", &dismiss);
    router.get(base ~ "/client/:id", &clientConfiguration);
  }

  void search(HTTPServerRequest req, HTTPServerResponse res) {
    auto caller = identityOf(req);
    size_t top = 20;
    try
      top = min(100, max(1, req.query.get("top", "20").to!int));
    catch (Exception)
      return writeErrorBody(res, 400, "InvalidQuery", "top must be a number");
    auto hits = Json.emptyArray;
    foreach (h; ports.search.search(caller.tenantId, req.query.get("q", ""), top, caller.scopes))
      hits ~= Json.emptyObject.set("type", h.type).set("id", h.id).set("title", h.title).set("description", h.description);
    res.writeJsonBody(Json.emptyObject.set("hits", hits));
  }

  void notifications(HTTPServerRequest req, HTTPServerResponse res) {
    auto caller = identityOf(req);
    auto user = caller.userId.idText;
    auto items = Json.emptyArray;
    size_t unread;
    foreach (n; ports.notifications.list(caller.tenantId, user, caller.scopes)) {
      auto read = n.readBy.canFind(user);
      if (!read)
        unread++;
      items ~= Json.emptyObject.set("id", n.id.value).set("kind", n.kind).set("priority", enumValue(n.priority))
        .set("subject", n.subject).set("detail", n.detail).set("targetType", n.targetType).set("targetId", n.targetId)
        .set("createdAt", odataTime(n.createdAt)).set("read", read);
    }
    res.writeJsonBody(Json.emptyObject.set("unread", unread).set("items", items));
  }

  void markRead(HTTPServerRequest req, HTTPServerResponse res) {
    auto caller = identityOf(req);
    string[] ids;
    try
      ids = req.json.type == Json.Type.object ? req.json.fieldStrings("ids") : null;
    catch (Exception)
      return writeErrorBody(res, 400, "InvalidPayload", "Request body is not valid JSON");
    auto n = ports.notifications.markRead(caller.tenantId, caller.userId.idText, caller.scopes, ids);
    res.writeJsonBody(Json.emptyObject.set("changed", n));
  }

  void dismiss(HTTPServerRequest req, HTTPServerResponse res) {
    auto caller = identityOf(req);
    if (!ports.notifications.dismiss(caller.tenantId, caller.userId.idText, caller.scopes, req.params["id"]))
      return writeErrorBody(res, 404, "NotFound", "Notification not found");
    res.writeJsonBody(Json.emptyObject.set("changed", 1));
  }

  void clientConfiguration(HTTPServerRequest req, HTTPServerResponse res) {
    auto r = ports.clientConfiguration.configurationOf(identityOf(req).tenantId, DeviceId(req.params["id"]));
    if (!r.isSuccess)
      return writeErrorBody(res, httpStatusOf(r), "Rejected", r.message);
    res.writeJsonBody(r.data);
  }
}
