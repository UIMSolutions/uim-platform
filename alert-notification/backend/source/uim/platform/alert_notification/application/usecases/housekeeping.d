/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action), in one batch:
///
///   1. due deliveries are attempted again (a final failure hands the event
///      to the fallback action); the events follow
///   2. pauses of snoozed subscriptions that have ended are cleared
///   3. events older than the event retention are removed with their
///      deliveries
///   4. audit log entries beyond the log retention are purged
module uim.platform.alert_notification.application.usecases.housekeeping;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : AnsInteractor, IHousekeeping {
  protected DeliveryDispatcher dispatcher;

  this(AnsRepositories repos, IClock clock, IAuditTrail audit, IAnsUnitOfWork unitOfWork, AnsPolicy policy,
    DeliveryDispatcher dispatcher) {
    super(repos, clock, audit, unitOfWork, policy);
    this.dispatcher = dispatcher;
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    batch(() {
      retryDue(t, actor, at, r);
      endSnoozes(t, actor, at, r);
      expireEvents(t, at, r);
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }

  protected void retryDue(TenantId t, UserId actor, long at, ref HousekeepingResult r) {
    DispatchCounts counts;
    foreach (d; repos.deliveries.findDue(t, at)) {
      auto after = dispatcher.reattempt(t, actor, d, counts);
      r.retriedDeliveries++;
      if (after.status == DeliveryStatus.delivered)
        r.recoveredDeliveries++;
    }
    r.failedDeliveries = counts.failed;
    r.fallbackDeliveries = counts.fallbacks;
  }

  protected void endSnoozes(TenantId t, UserId actor, long at, ref HousekeepingResult r) {
    foreach (s; repos.subscriptions.findAll(t))
      if (s.snoozedUntil > 0 && s.snoozedUntil <= at) {
        s.snoozedUntil = 0;
        stampUpdated(s, actor, at);
        repos.subscriptions.save(s);
        r.endedSnoozes++;
        emit("subscription.resumed", t, actor, s.id.value, Json(["automatic": Json(true)]));
      }
  }

  protected void expireEvents(TenantId t, long at, ref HousekeepingResult r) {
    auto cutoff = plusDays(at, -policy.eventRetentionDays);
    foreach (e; repos.events.findBefore(t, cutoff)) {
      repos.deliveries.removeByReference(t, "eventId", e.id.value);
      repos.events.removeById(t, e.id);
      r.expiredEvents++;
    }
    // test deliveries have no stored event: they expire alike
    foreach (d; repos.deliveries.findAll(t))
      if (d.test && d.createdAt < cutoff)
        repos.deliveries.removeById(t, d.id);
  }
}
