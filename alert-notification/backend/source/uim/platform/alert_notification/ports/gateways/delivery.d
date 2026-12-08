/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven port of the delivery channels: hands an event to the endpoint of
/// an action (the store, a mail relay, an http(s) endpoint). The adapter in
/// infrastructure/clients decides about success; retries, fallbacks and
/// bookkeeping are business logic (application.services.dispatcher).
module uim.platform.alert_notification.ports.gateways.delivery;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

struct DeliveryOutcome {
  bool success;
  string message; /// "HTTP 200 from hooks.example.com", "Host … not reachable"
}

interface IDeliveryChannel {
  /// Send the event to the destination of the action; never throws.
  DeliveryOutcome send(const Action action, const AlertEvent event) nothrow;
}
