/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The routing engine shared by the use cases (sending events, test
/// notifications, retries, housekeeping):
///
///   1. the active subscriptions whose conditions match the event are found
///      (domain.services.matching)
///   2. each enabled action of them gets one delivery (an action reached by
///      several subscriptions is notified once, via the first one)
///   3. every delivery is attempted through the delivery channel; a failure
///      is retried later with growing delays; after maxDeliveryAttempts it
///      fails for good and the fallback action of its action gets the event
///   4. the status and counters of the event and of the actions follow
module uim.platform.alert_notification.application.services.dispatcher;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

/// What attempting deliveries did.
struct DispatchCounts {
  long attempted;
  long delivered;
  long failed; /// failed for good
  long fallbacks;
}

class DeliveryDispatcher {
  protected AnsRepositories repos;
  protected IClock clock;
  protected IAuditTrail audit;
  protected IDeliveryChannel channel;
  protected AnsPolicy policy;
  private long lastTime;

  this(AnsRepositories repos, IClock clock, IAuditTrail audit, IDeliveryChannel channel, AnsPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.audit = audit !is null ? audit : new NullAuditTrail;
    this.channel = channel;
    this.policy = policy;
  }

  /// A creation time after the previous one (stable order of deliveries).
  protected long nextTime() {
    auto at = clock.now;
    if (at <= lastTime)
      at = lastTime + 1;
    lastTime = at;
    return at;
  }

  /// The actions of the tenant by id.
  Action[string] actionsOf(TenantId t) {
    Action[string] actions;
    foreach (a; repos.actions.findAll(t))
      actions[a.id.value] = a;
    return actions;
  }

  /// The active subscriptions that route the event, in creation order.
  Subscription[] matchingSubscriptions(TenantId t, const AlertEvent e) {
    Condition[string] conditions;
    foreach (c; repos.conditions.findAll(t))
      conditions[c.id.value] = c;
    auto now = clock.now;
    return repos.subscriptions.findAll(t).filter!(s => subscriptionMatches(s, conditions, e, now)).array;
  }

  /// Subscriptions and actions an event would reach (no side effects).
  RoutingPreview preview(TenantId t, const AlertEvent e) {
    RoutingPreview p;
    auto actions = actionsOf(t);
    string[] subscriptionNames, actionNames;
    foreach (s; matchingSubscriptions(t, e)) {
      p.subscriptionIds ~= s.id.value;
      subscriptionNames ~= s.name;
      foreach (id; s.actionIds)
        if (auto a = id in actions)
          if (a.isEnabled && !p.actionIds.canFind(id)) {
            p.actionIds ~= id;
            actionNames ~= a.name;
          }
    }
    p.subscriptionsText = subscriptionNames.join(", ");
    p.actionsText = actionNames.join(", ");
    return p;
  }

  /// Route a new (saved) event: deliveries for the matching subscriptions,
  /// attempted at once; the event gets its status and counters (saved).
  DispatchCounts route(TenantId t, UserId actor, ref AlertEvent e) {
    DispatchCounts counts;
    auto actions = actionsOf(t);
    auto at = clock.now;
    Delivery[] deliveries;
    string[] reached;
    foreach (s; matchingSubscriptions(t, e)) {
      e.subscriptionIds ~= s.id.value;
      s.matchedCount++;
      s.lastMatchedAt = at;
      repos.subscriptions.save(s);
      foreach (id; s.actionIds) {
        auto a = id in actions;
        if (a is null || !a.isEnabled || reached.canFind(id))
          continue;
        reached ~= id;
        auto d = newDelivery(t, actor, e, *a, s.id, false, false);
        deliveries ~= attempt(t, actor, d, actions, e, counts);
      }
    }
    summarizeDeliveries(e, deliveries);
    repos.events.save(e);
    return counts;
  }

  /// A test notification through one action (it does not change an event).
  Delivery sendTest(TenantId t, UserId actor, Action action, const AlertEvent probe) {
    DispatchCounts counts;
    auto d = newDelivery(t, actor, probe, action, SubscriptionId.init, false, true);
    Action[string] none;
    auto result = attempt(t, actor, d, none, probe, counts);
    return result[0];
  }

  /// Attempt a stored delivery again (a due retry or a manual retry); the
  /// event is updated. Returns the delivery after the attempt.
  Delivery reattempt(TenantId t, UserId actor, Delivery d, ref DispatchCounts counts) {
    auto e = repos.events.findById(t, d.eventId);
    if (e.isNull) { // removed by the retention (tests have no stored event)
      d.status = DeliveryStatus.failed;
      d.message = "Event removed";
      d.nextAttemptAt = 0;
      repos.deliveries.save(d);
      counts.failed++;
      return d;
    }
    auto actions = actionsOf(t);
    auto action = d.actionId.value in actions;
    if (action is null || !action.isEnabled) {
      d.attempts++;
      d.lastAttemptAt = clock.now;
      d.status = DeliveryStatus.failed;
      d.message = action is null ? "Action removed" : "Action disabled";
      d.nextAttemptAt = 0;
      repos.deliveries.save(d);
      counts.attempted++;
      counts.failed++;
      refreshEvent(t, e);
      return d;
    }
    auto result = attempt(t, actor, d, actions, e, counts);
    refreshEvent(t, e);
    return result[0];
  }

  /// Status and counters of the event from its deliveries (saved).
  void refreshEvent(TenantId t, ref AlertEvent e) {
    summarizeDeliveries(e, repos.deliveries.findByReference(t, "eventId", e.id.value));
    repos.events.save(e);
  }

  protected Delivery newDelivery(TenantId t, UserId actor, const AlertEvent e, const Action a,
    SubscriptionId subscription, bool viaFallback, bool test) {
    Delivery d;
    stampCreated!(Delivery, DeliveryId)(d, t, actor, newResourceId(), nextTime);
    d.eventId = e.id;
    d.subscriptionId = subscription;
    d.actionId = a.id;
    d.actionType = a.type_;
    d.eventType = e.eventType;
    d.severity = e.severity;
    d.subject = e.subject;
    d.viaFallback = viaFallback;
    d.test = test;
    return d;
  }

  /// One attempt (saved); a final failure hands the event to the fallback
  /// action. Returns the delivery and, if any, the fallback delivery.
  protected Delivery[] attempt(TenantId t, UserId actor, ref Delivery d, Action[string] actions,
    const AlertEvent e, ref DispatchCounts counts) {
    auto action = d.actionId.value in actions;
    Action a = action !is null ? *action : repos.actions.findById(t, d.actionId);
    auto outcome = channel.send(a, e);
    auto at = clock.now;
    // a test is a single attempt: it reports the endpoint as it is now
    d.recordAttempt(outcome.success, outcome.message, at, d.test ? 1 : policy.maxDeliveryAttempts,
      policy.retryDelaySeconds);
    stampUpdated(d, actor, at);
    repos.deliveries.save(d);
    counts.attempted++;
    // action counters (not for tests)
    if (!d.test && (d.status == DeliveryStatus.delivered || d.status == DeliveryStatus.failed)) {
      if (d.status == DeliveryStatus.delivered) {
        a.deliveredCount++;
        a.lastDeliveredAt = at;
      } else {
        a.failedCount++;
        a.lastFailedAt = at;
      }
      repos.actions.save(a);
      if (action !is null)
        *action = a;
    }
    Delivery[] result = [d];
    if (d.status == DeliveryStatus.delivered)
      counts.delivered++;
    else if (d.status == DeliveryStatus.failed) {
      counts.failed++;
      audit.record("delivery.failed", t, actor, d.id.value, Json([
          "eventId": Json(d.eventId.value), "actionId": Json(d.actionId.value), "attempts": Json(d.attempts),
          "message": Json(d.message)
        ]));
      auto fallback = fallbackFor(d, actions);
      if (!fallback.isNull) {
        auto f = newDelivery(t, actor, e, fallback, d.subscriptionId, true, false);
        counts.fallbacks++;
        audit.record("delivery.fallback", t, actor, f.id.value, Json([
            "failedDelivery": Json(d.id.value), "actionId": Json(fallback.id.value)
          ]));
        result ~= attempt(t, actor, f, actions, e, counts);
      }
    }
    return result;
  }
}

///
unittest {
  assert(DispatchCounts.init.attempted == 0);
}
