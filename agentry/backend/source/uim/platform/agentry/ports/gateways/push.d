/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.ports.gateways.push;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

struct PushResult {
  bool accepted;
  string message;
}

/// Driven port: deliver a push message to a device (APNs, FCM, WNS, SAP Mobile Services …).
interface IPushGateway {
  bool isConfigured();
  PushResult push(const MobileDevice device, const PushMessage message);
}
