/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
///   GET {base}/monitoring   request metrics and recent log (administrators of the provider tenant)
module uim.platform.agentry.presentation.http.controllers.monitoring;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class MonitoringController {
  protected RequestMetrics metrics;
  protected RecentLog log;
  protected ITenantDirectory tenants;
  protected string path;

  this(RequestMetrics metrics, RecentLog log, ITenantDirectory tenants, string apiPath) {
    this.metrics = metrics;
    this.log = log;
    this.tenants = tenants;
    this.path = apiPath.stripRight("/") ~ "/monitoring";
  }

  void registerRoutes(URLRouter router) {
    router.get(path, &show);
  }

  void show(HTTPServerRequest req, HTTPServerResponse res) {
    // the log spans all tenants
    if (!tenants.isProvider(identityOf(req).tenantId))
      return writeErrorBody(res, 403, "Forbidden", "The monitoring belongs to the provider tenant");
    auto lines = Json.emptyArray;
    foreach (e; log.recent)
      lines ~= Json.emptyObject.set("at", odataTime(e.at)).set("level", e.level).set("text", e.text);
    res.writeJsonBody(metrics.toJson.set("log", lines));
  }
}
