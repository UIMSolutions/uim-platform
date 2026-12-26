/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Counts and times all requests per area (console, rest, odata …).
module uim.platform.service_manager.infrastructure.monitoring.metrics;

import vibe.http.server : HTTPServerRequest, HTTPServerResponse, HTTPServerRequestDelegate;
import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

struct AreaMetrics {
  string area;
  long requests;
  long clientErrors; /// status 4xx
  long serverErrors; /// status 5xx
  double totalMs = 0;
  double maxMs = 0;

  double averageMs() const {
    return requests ? totalMs / requests : 0;
  }
}

class RequestMetrics {
  protected string[2][] prefixes; /// [area, path prefix]
  protected AreaMetrics[string] byArea;
  long startedAt; /// stdTime

  /// Areas by path prefix, the first match counts; other paths are "other".
  this(string[2][] prefixes) {
    this.prefixes = prefixes;
    this.startedAt = nowStdTime();
  }

  void record(string path, int status, double ms) {
    auto area = areaOf(path);
    auto m = byArea.get(area, AreaMetrics(area));
    m.requests++;
    if (status >= 500)
      m.serverErrors++;
    else if (status >= 400)
      m.clientErrors++;
    m.totalMs += ms;
    m.maxMs = max(m.maxMs, ms);
    byArea[area] = m;
  }

  string areaOf(string path) const {
    foreach (p; prefixes)
      if (p[1].length && (path == p[1] || path.startsWith(p[1] ~ "/")))
        return p[0];
    return "other";
  }

  AreaMetrics[] areas() const {
    AreaMetrics[] all;
    foreach (m; byArea.byValue)
      all ~= m;
    return all.sort!((a, b) => a.area < b.area).array;
  }

  /// Measure every request of a handler.
  HTTPServerRequestDelegate measured(HTTPServerRequestDelegate inner) {
    return (HTTPServerRequest req, HTTPServerResponse res) @safe {
      auto start = MonoTime.currTime;
      auto path = req.requestPath.toString;
      scope (success)
        record(path, res.headerWritten ? res.statusCode : 404, millisecondsSince(start));
      scope (failure)
        record(path, 500, millisecondsSince(start));
      inner(req, res);
    };
  }

  protected static double millisecondsSince(MonoTime start) {
    return (MonoTime.currTime - start).total!"usecs" / 1000.0;
  }

  Json toJson() const {
    auto list = Json.emptyArray;
    foreach (m; areas)
      list ~= Json([
          "area": Json(m.area), "requests": Json(m.requests), "clientErrors": Json(m.clientErrors),
          "serverErrors": Json(m.serverErrors), "averageMs": Json(m.averageMs), "maxMs": Json(m.maxMs)
        ]);
    return Json(["startedAt": Json(isoTimeText(startedAt)), "areas": list]);
  }
}

///
unittest {
  auto m = new RequestMetrics([["console", "/ui"], ["rest", "/api"]]);
  m.record("/ui/files", 200, 2);
  m.record("/ui", 404, 4);
  m.record("/uix", 500, 1);
  auto a = m.areas;
  assert(a.length == 2 && a[0].area == "console" && a[0].requests == 2 && a[0].clientErrors == 1);
  assert(a[0].averageMs == 3 && a[0].maxMs == 4 && a[1].area == "other" && a[1].serverErrors == 1);
}
