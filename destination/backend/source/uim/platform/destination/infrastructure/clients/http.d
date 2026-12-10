/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The HTTP gateway (IHttpGateway) over the vibe.d HTTP client: connection
/// checks and token requests. Redirects are not followed; at most 16 KB of
/// a response body are read; every failure (DNS, TLS, timeout, refused)
/// comes back as an outcome, never as an exception.
module uim.platform.destination.infrastructure.clients.http;

import core.time : msecs;
import vibe.http.client : HTTPClientRequest, HTTPClientResponse, HTTPClientSettings, requestHTTP;
import vibe.http.common : HTTPMethod;
import uim.platform.destination;

mixin(ShowModule!());

@safe:

enum size_t maxResponseBytes = 16 * 1024;

class VibeHttpGateway : IHttpGateway {
  HttpOutcome send(HttpExchange x) @trusted nothrow {
    import std.datetime.stopwatch : StopWatch, AutoStart;

    HttpOutcome o;
    auto sw = StopWatch(AutoStart.yes);
    try {
      auto settings = new HTTPClientSettings;
      settings.connectTimeout = x.timeoutMs.msecs;
      settings.readTimeout = x.timeoutMs.msecs;
      requestHTTP(x.url, (scope HTTPClientRequest req) {
        req.method = x.method == "POST" ? HTTPMethod.POST : x.method == "HEAD" ? HTTPMethod.HEAD : HTTPMethod.GET;
        req.headers["User-Agent"] = "uim-destination";
        foreach (k, v; x.headers)
          req.headers[k] = v;
        if (x.body.length)
          req.writeBody(cast(const(ubyte)[]) x.body, x.headers.get("Content-Type", "application/octet-stream"));
      }, (scope HTTPClientResponse res) {
        o.reached = true;
        o.status = res.statusCode;
        ubyte[] data;
        ubyte[4096] buf;
        while (!res.bodyReader.empty && data.length < maxResponseBytes) {
          auto n = min(cast(size_t) res.bodyReader.leastSize, buf.length, maxResponseBytes - data.length);
          res.bodyReader.read(buf[0 .. n]);
          data ~= buf[0 .. n];
        }
        o.body = cast(string) data.idup;
      }, settings);
    } catch (Exception e) {
      if (!o.reached)
        o.error = e.msg.length > 300 ? e.msg[0 .. 300] : e.msg;
    }
    o.durationMs = sw.peek.total!"msecs";
    return o;
  }
}
