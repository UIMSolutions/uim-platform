/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action):
///
///   1. running or waiting executions beyond their deadline time out
///   2. due schedules start their command (trigger "schedule"); a failed
///      start (quota, deleted input set, invalid input) is recorded and
///      the schedule moves on to its next run
///   3. finished executions beyond executionRetentionDays are purged
///   4. audit log entries beyond the log retention are purged
module uim.platform.customer_identity.application.usecases.housekeeping;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : CidInteractor, IHousekeeping {
  protected ManageExecutionsUseCase executions;
  protected ManageSchedulesUseCase schedules;

  this(CidRepositories repos, IClock clock, IAuditTrail audit, ICidUnitOfWork unitOfWork, CidPolicy policy,
    ManageExecutionsUseCase executions, ManageSchedulesUseCase schedules) {
    super(repos, clock, audit, unitOfWork, policy);
    this.executions = executions;
    this.schedules = schedules;
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    batch(() {
      foreach (e; repos.executions.findAll(t))
        if (!e.isFinished && e.deadline > 0 && e.deadline <= at) {
          executions.finishAs(t, e, ExecutionStatus.timedOut, "timed out at the deadline of the command", actor);
          r.timedOutExecutions++;
        }
      foreach (s; repos.schedules.findAll(t)) {
        if (!s.isDueAt(at))
          continue;
        ExecuteCommand c;
        c.tenantId = t;
        c.caller = Caller.system(actor.value);
        c.commandId = s.commandId;
        c.inputSetId = s.inputSetId;
        c.input = s.input.dup;
        c.trigger = ExecutionTrigger.schedule;
        c.scheduleId = s.id.value;
        c.note = s.name;
        try {
          auto e = executions.execute(c);
          schedules.recordRun(t, s, e, actor);
          r.scheduledRuns++;
        } catch (CustomerIdentityException ex)
          schedules.recordFailure(t, s, ex.localized("en"), actor);
      }
      if (policy.executionRetentionDays > 0) {
        auto cutoff = plusDays(at, -policy.executionRetentionDays);
        foreach (e; repos.executions.findAll(t))
          if (e.isFinished && e.finishedAt > 0 && e.finishedAt < cutoff) {
            repos.executions.removeById(t, e.id);
            r.purgedExecutions++;
          }
      }
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
