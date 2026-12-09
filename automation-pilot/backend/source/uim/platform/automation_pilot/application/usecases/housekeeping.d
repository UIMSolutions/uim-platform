/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action):
///
///   1. running build jobs older than jobTimeoutMinutes fail ("timeout")
///   2. running dev spaces with auto-stop older than devSpaceAutoStopHours stop
///   3. due scheduled pipelines start a job (trigger "scheduled"; pipelines
///      with a running job wait for the next run)
///   4. audit log entries beyond the log retention are purged
module uim.platform.automation_pilot.application.usecases.housekeeping;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : AplInteractor, IHousekeeping {
  protected ManageJobsUseCase jobs;
  protected ManageDevSpacesUseCase devSpaces;
  protected ManagePipelinesUseCase pipelines;

  this(AplRepositories repos, IClock clock, IAuditTrail audit, IAplUnitOfWork unitOfWork, AplPolicy policy,
    ManageJobsUseCase jobs, ManageDevSpacesUseCase devSpaces, ManagePipelinesUseCase pipelines) {
    super(repos, clock, audit, unitOfWork, policy);
    this.jobs = jobs;
    this.devSpaces = devSpaces;
    this.pipelines = pipelines;
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    batch(() {
      auto timeout = plusSeconds(at, -policy.jobTimeoutMinutes * 60);
      foreach (j; repos.jobs.findAll(t))
        if (j.isRunning && j.startedAt <= timeout) {
          jobs.finish(t, j, JobStatus.failed, "timeout after " ~ policy.jobTimeoutMinutes.to!string ~ " minutes",
            actor, "job.timedOut");
          r.timedOutJobs++;
        }
      foreach (d; repos.devSpaces.findAll(t))
        if (d.isIdleAt(at, policy.devSpaceAutoStopHours)) {
          devSpaces.stopDevSpace(t, d, actor, "devspace.autoStopped");
          r.stoppedDevSpaces++;
        }
      foreach (p; repos.pipelines.findAll(t)) {
        if (!p.isDueAt(at))
          continue;
        try {
          pipelines.start(t, p, "", PipelineTrigger.scheduled, actor);
          r.scheduledRuns++;
        } catch (AutomationPilotException) {
          // archived project or a running job: the next run tries again
        }
      }
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
