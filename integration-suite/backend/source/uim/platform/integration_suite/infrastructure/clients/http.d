/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Adapters of the outbound HTTP port (IHttpGateway).
///
///   SimulatedHttpGateway  no network (default): URLs containing
///                         "unhealthy", "/fail" or "down" answer 503, the
///                         others 200 with a JSON echo of the request
///   VibeHttpGateway       real requests with vibe.d (allowOutboundHttp);
///                         bodies are cut at 64 KB
module uim.platform.integration_suite.infrastructure.clients.http;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

class SimulatedHttpGateway : IHttpGateway {
  HttpReply send(HttpCall call) @trusted {
    auto failing = ["unhealthy", "/fail", "down"].any!(x => call.url.canFind(x));
    auto body_ = Json([
      "simulated": Json(true), "method": Json(call.method), "url": Json(call.url),
      "state": Json(failing ? "DOWN" : "UP")
    ]);
    return HttpReply(failing ? 503 : 200, body_.toString);
  }
}

class VibeHttpGateway : IHttpGateway {
  private uint timeoutSeconds;

  this(uint timeoutSeconds = 30) {
    this.timeoutSeconds = timeoutSeconds;
  }

  HttpReply send(HttpCall call) @trusted {
    import vibe.http.client : requestHTTP, HTTPClientSettings, HTTPClientRequest, HTTPClientResponse;
    import vibe.http.common : httpMethodFromString;
    import vibe.stream.operations : readAllUTF8;
    import core.time : seconds;

    HttpReply reply;
    try {
      auto settings = new HTTPClientSettings;
      settings.connectTimeout = timeoutSeconds.seconds;
      settings.readTimeout = timeoutSeconds.seconds;
      requestHTTP(call.url, (scope HTTPClientRequest req) {
        req.method = httpMethodFromString(call.method);
        foreach (k, v; call.headers)
          req.headers[k] = v;
        if (call.body_.length && call.method != "GET" && call.method != "HEAD")
          req.writeBody(cast(const(ubyte)[]) call.body_, call.headers.get("Content-Type", "application/json"));
      }, (scope HTTPClientResponse res) {
        reply.status = res.statusCode;
        auto text = res.bodyReader.readAllUTF8();
        reply.body_ = text.length > 64 * 1024 ? text[0 .. 64 * 1024] : text;
      }, settings);
    } catch (Exception e)
      reply.error = e.msg;
    return reply;
  }
}

///
unittest {
  auto g = new SimulatedHttpGateway;
  assert(g.send(HttpCall("GET", "https://shop.example.com/health")).status == 200);
  auto r = g.send(HttpCall("POST", "https://legacy.example.com/unhealthy"));
  assert(r.status == 503 && r.body_.canFind("DOWN") && r.error.length == 0);
}
