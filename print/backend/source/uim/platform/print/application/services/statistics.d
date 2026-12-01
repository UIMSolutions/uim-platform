/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.print.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.print;

mixin(ShowModule!());

@safe:

/// The numeric members of PrtStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!PrtStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class PrtStatisticsService : IPrtStatisticsService {
  protected PrtRepositories repos;
  protected IClock clock;
  protected PrtPolicy policy;

  this(PrtRepositories repos, IClock clock, PrtPolicy policy = PrtPolicy.init) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  PrtStatistics compute(TenantId t) {
    PrtStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    foreach (q; repos.queues.findAll(t)) {
      s.queues++;
      if (q.status == PrintQueueStatus.active)
        s.activeQueues++;
      else if (q.status == PrintQueueStatus.paused)
        s.pausedQueues++;
    }
    foreach (p; repos.printers.findAll(t)) {
      s.printers++;
      if (p.status == PrinterStatus.online)
        s.onlinePrinters++;
      else if (p.status != PrinterStatus.unknown)
        s.unavailablePrinters++;
    }
    foreach (c; repos.clients.findAll(t)) {
      s.clients++;
      if (c.status == PrintClientStatus.active && !c.isSilentAt(now, policy.clientTimeoutSeconds))
        s.activeClients++;
    }
    foreach (d; repos.documents.findAll(t)) {
      s.documents++;
      s.documentBytes += d.sizeBytes;
    }
    foreach (x; repos.tasks.findAll(t)) {
      s.tasks++;
      final switch (x.status) {
      case PrintTaskStatus.pending:
        s.pendingTasks++;
        break;
      case PrintTaskStatus.fetched:
      case PrintTaskStatus.processing:
        s.inProgressTasks++;
        break;
      case PrintTaskStatus.printed:
        s.printedTasks++;
        if (x.finishedAt >= since)
          s.printedLast24h++;
        break;
      case PrintTaskStatus.failed:
        s.failedTasks++;
        break;
      case PrintTaskStatus.cancelled:
        s.cancelledTasks++;
        break;
      }
    }
    auto users = repos.users.findAll(t);
    s.users = users.length;
    s.lockedUsers = users.count!(u => u.isLockedAt(now));
    s.roles = repos.roles.countAll(t);
    s.logEntriesLast24h = repos.logs.countSince(t, since);
    s.warningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames.length == 22 && statisticNames[0] == "queues");
}
