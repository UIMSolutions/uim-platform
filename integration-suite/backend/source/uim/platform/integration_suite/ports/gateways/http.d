/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Outbound HTTP of the webhooks (driven port). The default adapter
/// simulates the calls (no network); with allowOutboundHttp it sends them.
module uim.platform.integration_suite.ports.gateways.http;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct HttpCall {
  string method = "POST";
  string url;
  string body_;
  string[string] headers;
}

struct HttpReply {
  int status;
  string body_;
  string error; /// transport error (no status)
}

interface IHttpGateway {
  HttpReply send(HttpCall call);
}
