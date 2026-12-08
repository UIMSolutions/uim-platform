/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An alert event sent by a producer (an application, a pipeline, a
/// platform component): what happened (event type, category, severity,
/// subject, body), where (region, the affected resource) and free tags.
/// The routing stores which subscriptions matched it and the outcome of its
/// deliveries (status and counters, kept up to date by retries).
module uim.platform.alert_notification.domain.entities.alert_event;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

struct AlertEvent {
  mixin TenantEntity!AlertEventId;

  string eventType;
  EventCategory category = EventCategory.notification;
  EventSeverity severity = EventSeverity.info;
  string subject;
  string body;
  string region;
  string resourceName;
  string resourceType;
  string resourceInstance;
  string[] tags; /// "key=value", unique keys, sorted
  long eventTimestamp; /// when it happened (producer); std time
  string[] subscriptionIds; /// matched subscriptions
  EventStatus status = EventStatus.unmatched;
  long deliveryCount;
  long deliveredCount;
  long pendingCount;
  long failedCount;

  void validate() const {
    requireId(id.value, "eventId");
    requireEventType(eventType);
    requireText(subject, "subject");
    requireMaxLength(subject, 256, "subject");
    requireMaxLength(body, 8000, "body");
    requireRegion(region);
    requireMaxLength(resourceName, 256, "resourceName");
    requireMaxLength(resourceType, 256, "resourceType");
    requireMaxLength(resourceInstance, 256, "resourceInstance");
    if (tags.length > maxTags)
      throw AnsException.invalid("error.tooManyTags", maxTags.to!string);
  }
}

///
unittest {
  AlertEvent e;
  e.id = AlertEventId("e1");
  e.eventType = "DeploymentFailed";
  assert(failsWith(AnsErrorKind.invalid, () { e.validate(); }), "subject required");
  e.subject = "Deployment of orders failed";
  e.validate();
  e.region = "EU 10";
  assert(failsWith(AnsErrorKind.invalid, () { e.validate(); }));
}
