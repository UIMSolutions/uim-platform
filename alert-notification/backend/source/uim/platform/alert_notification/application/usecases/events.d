/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Events (Produce: send; Read: read and preview; Configure: delete) and
/// their deliveries (Read; retry: Operate).
///
/// A sent event is validated (event type, subject, tags, an event time at
/// most an hour ahead), stored and routed at once (application.services.
/// dispatcher); the answer carries its status and delivery counters. Events
/// never change afterwards; deleting one removes its deliveries.
module uim.platform.alert_notification.application.usecases.events;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

/// How far ahead a producer's event time may be (clock skew).
enum long maxEventFutureSeconds = 3600;

class ManageEventsUseCase : ResourceInteractor!(AlertEvent, AlertEventId, EventInput), IManageEvents {
  protected DeliveryDispatcher dispatcher;

  this(AnsRepositories repos, IClock clock, IAuditTrail audit, IAnsUnitOfWork unitOfWork, AnsPolicy policy,
    DeliveryDispatcher dispatcher) {
    super(repos, clock, audit, unitOfWork, policy);
    this.dispatcher = dispatcher;
  }

  protected override IAnsRepository!(AlertEvent, AlertEventId) store() {
    return repos.events;
  }

  protected override string term() {
    return "event";
  }

  protected override string eventPrefix() {
    return "event";
  }

  protected override string writeScope() {
    return produceScope;
  }

  protected override EventInput toInput(const AlertEvent e) {
    return EventInput(e.eventType, cast(string) e.category, cast(string) e.severity, e.subject, e.body, e.region,
      e.resourceName, e.resourceType, e.resourceInstance, e.tags.dup, isoTimeText(e.eventTimestamp));
  }

  protected override void fromInput(TenantId t, ref AlertEvent e, EventInput i, bool creating, const Caller caller) {
    mapEvent(e, i, now);
  }

  /// The routing of the new event, in the batch of its creation.
  protected override void afterCreate(TenantId t, ref AlertEvent e, const Caller caller) {
    dispatcher.route(t, caller.user, e);
  }

  /// Events are immutable.
  override AlertEvent update(UpdateCommand!EventInput c) {
    get(c.tenantId, AlertEventId(c.id), c.caller);
    throw AnsException.ruleViolation("rule.eventImmutable");
  }

  /// Deleting needs Configure and removes the deliveries.
  override void remove(TenantId t, AlertEventId id, const Caller caller) {
    caller.require(configureScope);
    super.remove(t, id, caller);
  }

  protected override Json beforeRemove(TenantId t, const AlertEvent e, const Caller caller) {
    return Json(["deliveries": Json(repos.deliveries.removeByReference(t, "eventId", e.id.value))]);
  }

  RoutingPreview preview(CreateCommand!EventInput c) {
    c.caller.require(readScope);
    EventInput input;
    c.input.applyTo(input);
    AlertEvent e;
    e.id = AlertEventId("preview");
    e.tenantId = c.tenantId;
    mapEvent(e, input, now);
    e.validate();
    return dispatcher.preview(c.tenantId, e);
  }
}

/// Map and normalize an event input (category, severity, tags, time).
void mapEvent(ref AlertEvent e, EventInput i, long now) {
  e.eventType = i.eventType.strip;
  e.category = parseDomainEnumOr!EventCategory(i.category, EventCategory.notification, "category");
  e.severity = parseDomainEnumOr!EventSeverity(i.severity, EventSeverity.info, "severity");
  e.subject = i.subject.strip;
  e.body = i.body;
  e.region = i.region.strip.toLower;
  e.resourceName = i.resourceName.strip;
  e.resourceType = i.resourceType.strip;
  e.resourceInstance = i.resourceInstance.strip;
  e.tags = normalizeTags(i.tags);
  auto at = parseIsoTime(i.eventTimestamp, "eventTimestamp");
  if (at > plusSeconds(now, maxEventFutureSeconds))
    throw AnsException.invalid("error.eventTimeFuture");
  e.eventTimestamp = at > 0 ? at : now;
}

class ManageDeliveriesUseCase : AnsInteractor, IManageDeliveries {
  protected DeliveryDispatcher dispatcher;

  this(AnsRepositories repos, IClock clock, IAuditTrail audit, IAnsUnitOfWork unitOfWork, AnsPolicy policy,
    DeliveryDispatcher dispatcher) {
    super(repos, clock, audit, unitOfWork, policy);
    this.dispatcher = dispatcher;
  }

  Delivery[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return repos.deliveries.findAll(t);
  }

  Delivery get(TenantId t, DeliveryId id, const Caller caller) {
    caller.require(readScope);
    return required(repos.deliveries.findById(t, id), "delivery", id.value);
  }

  Delivery retry(TenantId t, DeliveryId id, const Caller caller) {
    caller.require(operateScope);
    auto d = get(t, id, caller);
    if (d.status != DeliveryStatus.failed)
      throw AnsException.ruleViolation("rule.deliveryNotFailed", id.value, cast(string) d.status);
    requireTransition(d.status, DeliveryStatus.pending, "delivery", id.value);
    d.status = DeliveryStatus.pending;
    d.attempts = 0; // a manual retry starts over
    DispatchCounts counts;
    Delivery result;
    batch(() { result = dispatcher.reattempt(t, caller.user, d, counts); });
    emit("delivery.retried", t, caller.user, id.value, Json([
        "status": Json(cast(string) result.status), "message": Json(result.message)
      ]));
    return result;
  }
}
