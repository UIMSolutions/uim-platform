/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Outbound HTTP of the http steps (driven port). The default adapter
/// simulates the calls (no network); with allowOutboundHttp it sends them.
module uim.platform.automation_pilot.ports.gateways.http;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

interface IHttpGateway {
  HttpReply send(HttpCall call);
}
