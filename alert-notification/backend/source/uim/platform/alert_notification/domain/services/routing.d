/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Routing outcome of an event, derived from its deliveries.
module uim.platform.alert_notification.domain.services.routing;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

/// Status and counters of an event from its deliveries (tests excluded).
void summarizeDeliveries(ref AlertEvent e, const Delivery[] deliveries) {
  e.deliveryCount = e.deliveredCount = e.pendingCount = e.failedCount = 0;
  foreach (d; deliveries) {
    if (d.test)
      continue;
    e.deliveryCount++;
    final switch (d.status) {
    case DeliveryStatus.delivered:
      e.deliveredCount++;
      break;
    case DeliveryStatus.pending:
      e.pendingCount++;
      break;
    case DeliveryStatus.failed:
      e.failedCount++;
      break;
    }
  }
  e.status = eventStatusOf(e.deliveryCount, e.deliveredCount, e.pendingCount, e.failedCount);
}

EventStatus eventStatusOf(long total, long delivered, long pending, long failed) pure {
  if (total == 0)
    return EventStatus.unmatched;
  if (pending > 0)
    return EventStatus.pending;
  if (failed == 0)
    return EventStatus.delivered;
  return delivered > 0 ? EventStatus.partial : EventStatus.undelivered;
}

/// The fallback of a failed delivery: the enabled fallback action of its
/// action, unless the delivery is a fallback or a test already (one level,
/// no loops). Returns Action.init (isNull) if there is none.
Action fallbackFor(const Delivery d, Action[string] actions) {
  if (d.viaFallback || d.test || d.status != DeliveryStatus.failed)
    return Action.init;
  auto a = d.actionId.value in actions;
  if (a is null || a.fallbackActionId.length == 0)
    return Action.init;
  auto f = a.fallbackActionId in actions;
  if (f is null || !f.isEnabled || f.id == d.actionId)
    return Action.init;
  return *f;
}

///
unittest {
  with (EventStatus) {
    assert(eventStatusOf(0, 0, 0, 0) == unmatched && eventStatusOf(2, 2, 0, 0) == delivered);
    assert(eventStatusOf(2, 1, 1, 0) == pending && eventStatusOf(2, 1, 0, 1) == partial);
    assert(eventStatusOf(2, 0, 0, 2) == undelivered);
  }
  Delivery ok, bad, probe;
  ok.status = DeliveryStatus.delivered;
  bad.status = DeliveryStatus.failed;
  probe.test = true;
  AlertEvent e;
  summarizeDeliveries(e, [ok, bad, probe]);
  assert(e.status == EventStatus.partial && e.deliveryCount == 2 && e.failedCount == 1);

  Action hook, mail, off;
  hook.id = ActionId("hook");
  hook.fallbackActionId = "mail";
  mail.id = ActionId("mail");
  off.id = ActionId("off");
  off.state = ResourceState.disabled;
  Action[string] actions = ["hook": hook, "mail": mail, "off": off];
  bad.actionId = ActionId("hook");
  assert(fallbackFor(bad, actions).id == ActionId("mail"));
  bad.viaFallback = true;
  assert(fallbackFor(bad, actions).isNull, "one level");
  bad.viaFallback = false;
  actions["hook"].fallbackActionId = "off";
  assert(fallbackFor(bad, actions).isNull, "disabled fallback");
}
