/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The application shell (header of the Fiori app):
///
///   GET  /api/v1/notifications             newest first, with the number of unread entries
///   POST /api/v1/notifications/read        mark all as read
///   POST /api/v1/notifications/:id/read
///   GET  /api/v1/search?q=<text>[&limit=n] central search
module uim.platform.kyma.presentation.http.controllers.shell;

import vibe.http.router : URLRouter;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class ShellController {
  protected SecurityGate gate;
  protected KymaPorts ports;

  this(SecurityGate gate, KymaPorts ports) {
    this.gate = gate;
    this.ports = ports;
  }

  void registerRoutes(URLRouter router, string prefix = "/api/v1") {
    router.get(prefix ~ "/notifications", (req, res) => respond(res, () {
      auto items = ports.notifications.list(gate.identify(req).caller);
      writeJson(res, 200, itemsJson(items.map!(n => encode(n, true)).array)
        .set("unread", items.count!(n => !n.read)));
    }));
    router.post(prefix ~ "/notifications/read", (req, res) => respond(res, () {
      ports.notifications.markAllRead(gate.identify(req).caller);
      writeNothing(res);
    }));
    router.post(prefix ~ "/notifications/:id/read", (req, res) => respond(res, () {
      ports.notifications.markRead(gate.identify(req).caller, NotificationId(req.params["id"]));
      writeNothing(res);
    }));
    router.get(prefix ~ "/search", (req, res) => respond(res, () {
      auto limit = jsonLong(Json(req.query.get("limit", "50")), 50);
      auto hits = ports.search.search(gate.identify(req).caller, req.query.get("q", ""),
        cast(size_t) max(1L, min(limit, 200L)));
      writeJson(res, 200, itemsJson(hits.map!(h => encode(h)).array));
    }));
  }
}
