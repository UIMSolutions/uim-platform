/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Delivery channel adapter (driven port IDeliveryChannel). It simulates
/// the endpoints deterministically, so the service runs self-contained in
/// development, tests and demos:
///
///   store                 always succeeds (the delivery is the stored event)
///   email                 succeeds for valid recipients
///   http(s) actions       succeed, unless the host is in the reserved
///                         ".invalid" domain (RFC 2606): then the host
///                         counts as unreachable
///
/// A real adapter (SMTP relay, HTTP client with timeouts) implements the
/// same port; the business logic (retries, fallbacks) stays unchanged.
module uim.platform.alert_notification.infrastructure.clients.delivery;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

class SimulatedDeliveryChannel : IDeliveryChannel {
  /// Every attempt (newest last; diagnostics and tests).
  string[] journal;

  DeliveryOutcome send(const Action action, const AlertEvent event) nothrow {
    try {
      auto outcome = decide(action);
      journal ~= cast(string) action.type_ ~ " " ~ action.id.value ~ " " ~ event.id.value ~ ": "
        ~ (outcome.success ? "ok" : "failed");
      return outcome;
    } catch (Exception e)
      return DeliveryOutcome(false, "Channel error");
  }

  protected DeliveryOutcome decide(const Action action) {
    final switch (action.type_) {
    case ActionType.store:
      return DeliveryOutcome(true, "Stored for the consumer API");
    case ActionType.email:
      auto recipients = emailList(action.destination);
      if (recipients.length == 0 || !recipients.all!(r => isValidEmail(r)))
        return DeliveryOutcome(false, "No valid recipient");
      return DeliveryOutcome(true, "Mail sent to " ~ recipients.length.to!string ~ " recipient"
          ~ (recipients.length == 1 ? "" : "s"));
    case ActionType.webhook:
    case ActionType.slack:
    case ActionType.msTeams:
    case ActionType.serviceNow:
    case ActionType.pagerDuty:
    case ActionType.jira:
      auto host = urlHost(action.destination);
      if (host.length == 0)
        return DeliveryOutcome(false, "Invalid URL");
      if (host == "invalid" || host.endsWith(".invalid"))
        return DeliveryOutcome(false, "Host " ~ host ~ " is not reachable");
      return DeliveryOutcome(true, "HTTP 200 from " ~ host);
    }
  }
}

///
unittest {
  auto c = new SimulatedDeliveryChannel;
  Action a;
  AlertEvent e;
  assert(c.send(a, e).success, "store");
  a.type_ = ActionType.email;
  a.destination = "ops@example.com";
  assert(c.send(a, e).message == "Mail sent to 1 recipient");
  a.type_ = ActionType.webhook;
  a.destination = "https://hooks.example.com/x";
  assert(c.send(a, e).message == "HTTP 200 from hooks.example.com");
  a.destination = "https://monitoring.legacy.invalid/x";
  assert(!c.send(a, e).success && c.journal.length == 4);
}
