/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
///   GET /api/v1/monitoring   request metrics and the recent log
///
/// The log spans all tenants, so only provider administrators may read it.
module uim.platform.kyma.presentation.http.controllers.monitoring;

import vibe.http.router : URLRouter;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class MonitoringController {
  protected SecurityGate gate;
  protected RequestMetrics metrics;
  protected RecentLog log;

  this(SecurityGate gate, RequestMetrics metrics, RecentLog log) {
    this.gate = gate;
    this.metrics = metrics;
    this.log = log;
  }

  void registerRoutes(URLRouter router, string prefix = "/api/v1") {
    router.get(prefix ~ "/monitoring", (req, res) => respond(res, () {
      gate.identify(req).require(tenantAdminScope); // only effective in the provider tenant
      auto lines = Json.emptyArray;
      foreach (e; log.recent)
        lines ~= Json.emptyObject.set("at", isoTime(e.at)).set("level", e.level).set("text", e.text);
      writeJson(res, 200, metrics.toJson.set("log", lines));
    }));
  }
}
