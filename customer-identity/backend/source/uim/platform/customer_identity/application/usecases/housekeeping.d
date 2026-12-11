/// Housekeeping of a tenant (worker, CLI, OData action), by the rules of
/// the active site policy:
///
///   1. active sessions beyond their lifetime expire
///   2. sessions that ended more than sessionRetentionDays ago are removed
///   3. customers still unverified after pendingDays are removed with their data
///   4. customer activity beyond eventRetentionDays is purged
///   5. audit log entries beyond the log retention are purged
module uim.platform.customer_identity.application.usecases.housekeeping;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : CidInteractor, IHousekeeping {
  this(CidRepositories repos, IClock clock, IAuditTrail audit, ICidUnitOfWork unitOfWork, CidPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    auto site = activePolicyOf(t);
    batch(() {
      auto sessionCutoff = plusDays(at, -policy.sessionRetentionDays);
      foreach (s; repos.sessions.findAll(t)) {
        if (s.status == SessionStatus.active && s.expiresAt <= at) {
          s.end(SessionStatus.expired, at, "lifetime");
          repos.sessions.save(s);
          r.expiredSessions++;
        }
        if (s.status != SessionStatus.active && s.endedAt > 0 && s.endedAt < sessionCutoff
          && repos.sessions.removeById(t, s.id))
          r.purgedSessions++;
      }
      if (site.pendingDays > 0) {
        auto cutoff = plusDays(at, -site.pendingDays);
        foreach (c; repos.customers.findAll(t))
          if (c.status == CustomerStatus.pending && !c.emailVerified && c.createdAt.toStdTime < cutoff) {
            eraseCustomerData(repos, t, c.id);
            repos.customers.removeById(t, c.id);
            emit("customer.expired", t, actor, c.id.value);
            r.removedPendingCustomers++;
          }
      }
      r.customerEvents = repos.events.removeBefore(t, plusDays(at, -site.eventRetentionDays));
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
