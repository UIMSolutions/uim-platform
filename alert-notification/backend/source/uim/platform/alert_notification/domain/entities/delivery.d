/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A delivery: one event to one action (via the first subscription that
/// matched it, or as fallback of a failed delivery, or as a test). Failed
/// attempts are retried with growing delays until maxDeliveryAttempts;
/// then the delivery fails for good and the fallback action gets the event.
/// Delivered deliveries of store actions are the stored events of the
/// consumer API, failed ones its undelivered events. The event's type,
/// severity and subject are copied for lists.
module uim.platform.alert_notification.domain.entities.delivery;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

struct Delivery {
  mixin TenantEntity!DeliveryId;

  AlertEventId eventId;
  SubscriptionId subscriptionId; /// null for tests
  ActionId actionId;
  ActionType actionType = ActionType.store;
  DeliveryStatus status = DeliveryStatus.pending;
  string eventType;
  EventSeverity severity = EventSeverity.info;
  string subject;
  int attempts;
  long lastAttemptAt;
  long nextAttemptAt; /// next retry (pending)
  long deliveredAt;
  string message; /// outcome of the last attempt
  bool viaFallback; /// sent to the fallback action of a failed delivery
  bool test; /// a test notification of the action

  bool isDue(long now) const {
    return status == DeliveryStatus.pending && nextAttemptAt <= now;
  }

  /// A stored event of the consumer API.
  bool isStored() const {
    return actionType == ActionType.store && status == DeliveryStatus.delivered;
  }

  /// Record an attempt: success → delivered; failure → a retry after
  /// retryDelay, or failed after maxAttempts.
  void recordAttempt(bool success, string outcome, long now, int maxAttempts, long baseDelaySeconds) {
    attempts++;
    lastAttemptAt = now;
    message = outcome;
    if (success) {
      status = DeliveryStatus.delivered;
      deliveredAt = now;
      nextAttemptAt = 0;
    } else if (attempts >= maxAttempts) {
      status = DeliveryStatus.failed;
      nextAttemptAt = 0;
    } else {
      status = DeliveryStatus.pending;
      nextAttemptAt = plusSeconds(now, retryDelaySeconds(attempts, baseDelaySeconds));
    }
  }

  void validate() const {
    requireId(id.value, "deliveryId");
    if (eventId.isNull)
      throw AnsException.invalid("error.required", "@field.eventId");
    if (actionId.isNull)
      throw AnsException.invalid("error.required", "@field.actionId");
    requireMaxLength(message, 1000, "message");
  }
}

/// Delay before the next attempt: base · 2^(attempts-1), at most a day.
long retryDelaySeconds(int attempts, long baseSeconds) pure {
  long delay = baseSeconds > 0 ? baseSeconds : 60;
  foreach (_; 1 .. attempts) {
    delay *= 2;
    if (delay >= 86_400)
      return 86_400;
  }
  return delay < 86_400 ? delay : 86_400;
}

///
unittest {
  assert(retryDelaySeconds(1, 60) == 60 && retryDelaySeconds(3, 60) == 240 && retryDelaySeconds(30, 60) == 86_400);
  Delivery d;
  d.id = DeliveryId("d1");
  d.actionType = ActionType.webhook;
  assert(failsWith(AnsErrorKind.invalid, () { d.validate(); }));
  d.eventId = AlertEventId("e1");
  d.actionId = ActionId("a1");
  d.validate();
  d.recordAttempt(false, "timeout", 100, 3, 60);
  assert(d.status == DeliveryStatus.pending && d.nextAttemptAt == plusSeconds(100, 60) && !d.isDue(100));
  d.recordAttempt(false, "timeout", d.nextAttemptAt, 3, 60);
  assert(d.status == DeliveryStatus.pending && d.attempts == 2);
  d.recordAttempt(false, "timeout", d.nextAttemptAt, 3, 60);
  assert(d.status == DeliveryStatus.failed && d.nextAttemptAt == 0);
  d.status = DeliveryStatus.pending;
  d.recordAttempt(true, "ok", 500, 3, 60);
  assert(d.status == DeliveryStatus.delivered && d.deliveredAt == 500 && !d.isStored);
  d.actionType = ActionType.store;
  assert(d.isStored);
}
