/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Delivery (CI/CD):
///
///   pipelines    of active projects (Develop); one running job at a time;
///                running starts build job #n in the first stage
///   build jobs   the runner reports each stage (passed / failed); after
///                the last stage of a deploying pipeline the build is
///                deployed to the pipeline's target; jobs can be cancelled
///   deployments  Deploy: a succeeded build to a platform and landscape;
///                one active deployment per target (a newer one supersedes
///                it); production deployments wait for someone else with
///                Release (approve / reject); Release rolls back to the
///                previous deployment
module uim.platform.destination.application.usecases.delivery;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

class ManageDeploymentsUseCase : DstInteractor, IManageDeployments {
  this(DstRepositories repos, IClock clock, IAuditTrail audit, IDstUnitOfWork unitOfWork, DstPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  Deployment get(TenantId t, DeploymentId id, const Caller caller) {
    caller.require(readScope);
    return required(repos.deployments.findById(t, id), "deployment", id.value);
  }

  Deployment[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return repos.deployments.findAll(t);
  }

  Deployment deploy(DeployCommand c) {
    c.caller.require(deployScope);
    auto t = c.tenantId;
    auto job = required(repos.jobs.findById(t, BuildJobId(c.jobId.strip)), "job", c.jobId.strip);
    if (job.status != JobStatus.succeeded)
      throw DstException.ruleViolation("rule.jobNotSucceeded", job.id.value, cast(string) job.status);
    auto pipeline = repos.pipelines.findById(t, job.pipelineId);
    auto platform = parseDomainEnumOr!Platform(c.platform, pipeline.isNull ? Platform.cloudFoundry : pipeline.platform,
      "platform");
    auto landscape = parseDomainEnumOr!Landscape(c.landscape, pipeline.isNull ? Landscape.development
        : pipeline.landscape, "landscape");
    Deployment d;
    batch(() { d = deployJob(t, job, platform, landscape, c.note, c.caller.user); });
    return d;
  }

  /// Deploy a succeeded job without scope checks (the deploy stage of a
  /// pipeline): production deployments wait for the release decision.
  Deployment deployJob(TenantId t, const BuildJob job, Platform platform, Landscape landscape, string note, UserId actor) {
    auto project = activeProjectOf(t, job.projectId.value);
    Deployment d;
    stampCreated!(Deployment, DeploymentId)(d, t, actor, newResourceId(), nextTime);
    d.projectId = project.id;
    d.jobId = job.id;
    d.platform = platform;
    d.landscape = landscape;
    d.version_ = job.version_.length ? job.version_ : project.version_;
    d.note = note.strip;
    d.url = applicationUrl(t.value, project.name, platform, landscape);
    d.status = DeploymentStatus.pending;
    d.validate();
    if (isProduction(landscape))
      repos.deployments.save(d);
    else
      activate(t, d, actor);
    auto stored = repos.jobs.findById(t, job.id);
    if (!stored.isNull) {
      stored.deploymentId = d.id;
      repos.jobs.save(stored);
    }
    emit("deployment.created", t, actor, d.id.value, Json([
        "project": Json(project.id.value), "landscape": Json(cast(string) landscape),
        "version": Json(d.version_), "status": Json(cast(string) d.status)
      ]));
    return d;
  }

  /// d becomes the active deployment of its target; the active one is superseded.
  protected void activate(TenantId t, ref Deployment d, UserId actor) {
    auto at = nextTime;
    foreach (o; repos.deployments.findByReference(t, "projectId", d.projectId.value))
      if (o.id != d.id && o.isActive && o.target == d.target) {
        o.status = DeploymentStatus.superseded;
        stampUpdated(o, actor, at);
        repos.deployments.save(o);
      }
    d.status = DeploymentStatus.active;
    d.activatedAt = at;
    stampUpdated(d, actor, at);
    repos.deployments.save(d);
  }

  Deployment decide(TenantId t, DeploymentId id, string decision, string note, const Caller caller) {
    auto d = get(t, id, caller);
    caller.require(releaseScope);
    auto parsed = parseDomainEnum!DeploymentDecision(decision, "decision");
    if (!d.isPending)
      throw DstException.ruleViolation("rule.deploymentDecided", d.id.value, cast(string) d.status,
        "@decision." ~ cast(string) parsed);
    if (!caller.trusted && d.createdBy == caller.user)
      throw DstException.ruleViolation("rule.selfApproval");
    d.decidedBy = caller.user.value;
    d.decidedAt = now;
    if (note.strip.length)
      d.note = note.strip;
    batch(() {
      if (parsed == DeploymentDecision.approve)
        activate(t, d, caller.user);
      else {
        d.status = DeploymentStatus.rejected;
        stampUpdated(d, caller.user, now);
        repos.deployments.save(d);
      }
    });
    emit(parsed == DeploymentDecision.approve ? "deployment.approved" : "deployment.rejected", t, caller.user,
      d.id.value, Json(["project": Json(d.projectId.value), "version": Json(d.version_)]));
    return d;
  }

  Deployment rollback(TenantId t, DeploymentId id, string note, const Caller caller) {
    auto d = get(t, id, caller);
    caller.require(releaseScope);
    if (!d.isActive)
      throw DstException.ruleViolation("rule.deploymentDecided", d.id.value, cast(string) d.status, "@decision.rollback");
    auto previous = previousDeployment(repos.deployments.findByReference(t, "projectId", d.projectId.value), d);
    if (previous.isNull)
      throw DstException.ruleViolation("rule.noPrevious", d.id.value);
    batch(() {
      d.status = DeploymentStatus.rolledBack;
      d.decidedBy = caller.user.value;
      d.decidedAt = now;
      if (note.strip.length)
        d.note = note.strip;
      stampUpdated(d, caller.user, now);
      repos.deployments.save(d);
      previous.status = DeploymentStatus.active;
      stampUpdated(previous, caller.user, now);
      repos.deployments.save(previous);
    });
    emit("deployment.rolledBack", t, caller.user, d.id.value, Json([
        "project": Json(d.projectId.value), "version": Json(d.version_), "restored": Json(previous.version_)
      ]));
    return previous;
  }
}

class ManagePipelinesUseCase : ResourceInteractor!(Pipeline, PipelineId, PipelineInput), IManagePipelines {
  this(DstRepositories repos, IClock clock, IAuditTrail audit, IDstUnitOfWork unitOfWork, DstPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDstRepository!(Pipeline, PipelineId) store() {
    return repos.pipelines;
  }

  protected override string term() {
    return "pipeline";
  }

  protected override string eventPrefix() {
    return "pipeline";
  }

  protected override string writeScope() {
    return developScope;
  }

  protected override string[] immutableAttributes() {
    return ["projectId"];
  }

  protected override PipelineInput toInput(const Pipeline e) {
    return PipelineInput(e.projectId.value, e.name, e.branch, cast(string) e.trigger, e.intervalHours, e.stages.dup,
      cast(string) e.platform, cast(string) e.landscape, e.active);
  }

  protected override void fromInput(TenantId t, ref Pipeline e, PipelineInput i, bool creating, const Caller caller) {
    auto project = creating ? activeProjectOf(t, i.projectId) : projectOf(t, i.projectId);
    e.projectId = project.id;
    e.name = i.name.strip;
    e.branch = i.branch.strip.length ? i.branch.strip : project.branch;
    e.trigger = parseDomainEnumOr!PipelineTrigger(i.trigger, PipelineTrigger.manual, "trigger");
    e.intervalHours = e.trigger == PipelineTrigger.scheduled ? i.intervalHours : 0;
    e.stages = normalizeStages(i.stages, false);
    e.platform = parseDomainEnumOr!Platform(i.platform, Platform.cloudFoundry, "platform");
    e.landscape = parseDomainEnumOr!Landscape(i.landscape, Landscape.development, "landscape");
    e.active = i.active;
  }

  protected override void beforeSave(TenantId t, ref Pipeline e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.pipelines.findByReference(t, "projectId", e.projectId.value), e, "pipeline");
  }

  protected override Json beforeRemove(TenantId t, const Pipeline e, const Caller caller) {
    if (repos.jobs.findByReference(t, "pipelineId", e.id.value).any!(j => j.isRunning))
      throw DstException.ruleViolation("rule.jobsRemain", e.id.value);
    return Json(["jobs": Json(repos.jobs.removeByReference(t, "pipelineId", e.id.value))]);
  }

  override Pipeline get(TenantId t, PipelineId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override Pipeline[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }

  BuildJob run(TenantId t, PipelineId id, string commitId, PipelineTrigger trigger, const Caller caller) {
    caller.require(developScope);
    auto p = get(t, id, caller);
    return start(t, p, commitId, trigger, caller.user);
  }

  /// Start build job #n of a pipeline (also the housekeeping for scheduled pipelines).
  BuildJob start(TenantId t, Pipeline p, string commitId, PipelineTrigger trigger, UserId actor) {
    if (!p.active)
      throw DstException.ruleViolation("rule.pipelineInactive", p.id.value);
    auto project = activeProjectOf(t, p.projectId.value);
    if (repos.jobs.findByReference(t, "pipelineId", p.id.value).any!(j => j.isRunning))
      throw DstException.ruleViolation("rule.pipelineRunning", p.id.value);
    requireCommit(commitId.strip);
    BuildJob j;
    auto at = nextTime;
    stampCreated!(BuildJob, BuildJobId)(j, t, actor, newResourceId(), at);
    j.pipelineId = p.id;
    j.projectId = project.id;
    j.number = p.runs + 1;
    j.trigger = trigger;
    j.status = JobStatus.running;
    j.branch = p.branch;
    j.commitId = commitId.strip;
    j.version_ = project.version_;
    j.stages = p.stages.dup;
    j.currentStage = p.stages.length ? p.stages[0] : "";
    j.startedAt = at;
    j.validate();
    p.runs = j.number;
    p.lastRunAt = at;
    batch(() {
      repos.jobs.save(j);
      repos.pipelines.save(p);
    });
    emit("job.started", t, actor, j.id.value, Json([
        "pipeline": Json(p.id.value), "number": Json(j.number), "trigger": Json(cast(string) trigger)
      ]));
    return j;
  }
}

class ManageJobsUseCase : DstInteractor, IManageJobs {
  protected ManageDeploymentsUseCase deployments;

  this(DstRepositories repos, IClock clock, IAuditTrail audit, IDstUnitOfWork unitOfWork, DstPolicy policy,
    ManageDeploymentsUseCase deployments) {
    super(repos, clock, audit, unitOfWork, policy);
    this.deployments = deployments;
  }

  BuildJob get(TenantId t, BuildJobId id, const Caller caller) {
    caller.require(readScope);
    return required(repos.jobs.findById(t, id), "job", id.value);
  }

  BuildJob[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return repos.jobs.findAll(t);
  }

  BuildJob report(TenantId t, BuildJobId id, string outcome, string message, const Caller caller) {
    auto j = get(t, id, caller);
    caller.require(developScope);
    auto parsed = parseDomainEnum!StageOutcome(outcome, "outcome");
    requireMaxLength(message, 2000, "message");
    if (!j.isRunning)
      throw DstException.ruleViolation("rule.jobNotRunning", j.id.value, cast(string) j.status);
    auto stage = j.currentStage;
    auto finished = applyStageReport(j, parsed, message, now);
    stampUpdated(j, caller.user, now);
    batch(() {
      repos.jobs.save(j);
      if (finished && j.status == JobStatus.succeeded && j.stages.canFind(cast(string) PipelineStage.deploy)) {
        auto p = repos.pipelines.findById(t, j.pipelineId);
        auto platform = p.isNull ? Platform.cloudFoundry : p.platform;
        auto landscape = p.isNull ? Landscape.development : p.landscape;
        auto d = deployments.deployJob(t, j, platform, landscape, "", caller.user);
        j.deploymentId = d.id;
      }
    });
    if (finished)
      emit(j.status == JobStatus.succeeded ? "job.succeeded" : "job.failed", t, caller.user, j.id.value, Json([
          "pipeline": Json(j.pipelineId.value), "number": Json(j.number), "stage": Json(stage)
        ]));
    else
      emit("job.stagePassed", t, caller.user, j.id.value, Json(["stage": Json(stage)]));
    return j;
  }

  BuildJob cancel(TenantId t, BuildJobId id, string message, const Caller caller) {
    auto j = get(t, id, caller);
    caller.require(developScope);
    if (!j.isRunning)
      throw DstException.ruleViolation("rule.jobNotRunning", j.id.value, cast(string) j.status);
    finish(t, j, JobStatus.cancelled, message.strip, caller.user, "job.cancelled");
    return j;
  }

  /// End a running job (cancel, housekeeping timeout).
  void finish(TenantId t, ref BuildJob j, JobStatus status, string message, UserId actor, string event) {
    j.status = status;
    j.finishedAt = now;
    j.message = message;
    stampUpdated(j, actor, now);
    repos.jobs.save(j);
    emit(event, t, actor, j.id.value, Json(["pipeline": Json(j.pipelineId.value), "number": Json(j.number)]));
  }
}
