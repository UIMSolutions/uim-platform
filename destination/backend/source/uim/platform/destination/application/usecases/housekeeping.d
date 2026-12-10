/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action):
///
///   1. certificates past their validity or within certificateWarningDays
///      are counted (the notifications report them)
///   2. active HTTP destinations checked longer than recheckHours ago are
///      checked again (recheckHours 0: never)
///   3. audit log entries beyond the log retention are purged
module uim.platform.destination.application.usecases.housekeeping;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : DstInteractor, IHousekeeping {
  protected ManageDestinationsUseCase destinations;

  this(DstRepositories repos, IClock clock, IAuditTrail audit, IDstUnitOfWork unitOfWork, DstPolicy policy,
    ManageDestinationsUseCase destinations) {
    super(repos, clock, audit, unitOfWork, policy);
    this.destinations = destinations;
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    foreach (c; repos.certificates.findAll(t)) {
      auto s = c.statusAt(at, policy.certificateWarningDays);
      if (s == CertificateStatus.expired)
        r.expiredCertificates++;
      else if (s == CertificateStatus.expiring)
        r.expiringCertificates++;
    }
    batch(() {
      if (policy.recheckHours > 0 && policy.allowOutbound) {
        auto due = plusSeconds(at, -policy.recheckHours * 3600);
        foreach (d; repos.destinations.findAll(t))
          if (d.isActive && d.destinationType == DestinationType.http && d.proxyType != ProxyType.onPremise
            && d.checkedAt <= due) {
            destinations.runCheck(t, d, actor);
            r.checkedDestinations++;
          }
      }
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
