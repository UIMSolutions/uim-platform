/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Development (Develop; templates: Admin):
///
///   projects     unique names; created from a template they get its type,
///                tech stack, service bindings and a CI pipeline; archiving
///                and deleting need Release; deleting removes pipelines,
///                jobs, deployments, bindings and generations
///   templates    unique names; used templates cannot be deleted
///   dev spaces   personal (owner or administrator), started and stopped;
///                at most maxRunningDevSpaces running per user
///   bindings     BTP service instances of a project (unique names)
///   generations  Joule turns a prompt into CAP artifacts; applied or discarded
///
/// Quotas of the tenant's plan limit projects, dev spaces and generations.
module uim.platform.destination.application.usecases.development;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

class ManageProjectsUseCase : ResourceInteractor!(Project, ProjectId, ProjectInput), IManageProjects {
  this(DstRepositories repos, IClock clock, IAuditTrail audit, IDstUnitOfWork unitOfWork, DstPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDstRepository!(Project, ProjectId) store() {
    return repos.projects;
  }

  protected override string term() {
    return "project";
  }

  protected override string eventPrefix() {
    return "project";
  }

  protected override string writeScope() {
    return developScope;
  }

  protected override string[] immutableAttributes() {
    return ["templateId"];
  }

  protected override ProjectInput toInput(const Project e) {
    return ProjectInput(e.name, e.description, cast(string) e.projectType, cast(string) e.techStack, e.templateId.value,
      e.repository, e.branch, e.version_, e.owner, cast(string) e.status, e.labels.dup);
  }

  protected override void fromInput(TenantId t, ref Project e, ProjectInput i, bool creating, const Caller caller) {
    ProjectTemplate tpl;
    if (creating && i.templateId.strip.length) {
      tpl = required(repos.templates.findById(t, TemplateId(i.templateId.strip)), "template", i.templateId.strip);
      if (tpl.deprecated_)
        throw DstException.ruleViolation("rule.templateDeprecated", tpl.id.value);
      e.templateId = tpl.id;
    }
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.projectType = parseDomainEnumOr!ProjectType(i.projectType, tpl.isNull ? ProjectType.cap : tpl.projectType,
      "projectType");
    e.techStack = parseDomainEnumOr!TechStack(i.techStack, tpl.isNull ? TechStack.capNodejs : tpl.techStack, "techStack");
    e.repository = i.repository.strip;
    e.branch = i.branch.strip.length ? i.branch.strip : "main";
    e.version_ = i.version_.strip.length ? i.version_.strip : "1.0.0";
    e.owner = i.owner.strip.length ? i.owner.strip : (creating ? caller.user.value : "");
    e.status = parseDomainEnumOr!ProjectStatus(i.status, ProjectStatus.active, "status");
    e.labels = cleanList(i.labels);
  }

  protected override void beforeSave(TenantId t, ref Project e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.projects.findAll(t), e, "project");
    if (creating) {
      auto limit = tenantQuotaOf(t).projects;
      if (TenantQuota.exceeded(limit, repos.projects.countAll(t)))
        throw DstException.ruleViolation("rule.quotaProjects", t.value, limit.to!string);
      if (!e.isActive)
        caller.require(releaseScope);
      return;
    }
    if (changed.canFind("status"))
      caller.require(releaseScope);
    else if (!e.isActive && changed.length)
      throw DstException.ruleViolation("rule.projectArchived", e.id.value);
  }

  /// A project from a template: its services are bound and its stages
  /// become the CI pipeline.
  protected override void afterCreate(TenantId t, ref Project e, const Caller caller) {
    if (e.templateId.isNull)
      return;
    auto tpl = repos.templates.findById(t, e.templateId);
    foreach (s; tpl.services) {
      ServiceBinding b;
      stampCreated!(ServiceBinding, BindingId)(b, t, caller.user, newResourceId(), nextTime);
      b.projectId = e.id;
      b.service = parseDomainEnum!ServiceKind(s, "services");
      b.plan = defaultPlan(b.service);
      b.instanceName = slugOf(e.id.value) ~ "-" ~ s;
      b.validate();
      repos.bindings.save(b);
    }
    if (tpl.stages.length) {
      Pipeline p;
      stampCreated!(Pipeline, PipelineId)(p, t, caller.user, newResourceId(), nextTime);
      p.projectId = e.id;
      p.name = "CI";
      p.branch = e.branch;
      p.trigger = PipelineTrigger.push;
      p.stages = tpl.stages.dup;
      p.validate();
      repos.pipelines.save(p);
    }
  }

  /// Deleting needs Release; pipelines, jobs, deployments, bindings and
  /// generations go with the project, dev spaces are detached.
  protected override Json beforeRemove(TenantId t, const Project e, const Caller caller) {
    caller.require(releaseScope);
    auto id = e.id.value;
    foreach (d; repos.devSpaces.findByReference(t, "projectId", id)) {
      d.projectId = ProjectId.init;
      repos.devSpaces.save(d);
    }
    return Json([
      "pipelines": Json(repos.pipelines.removeByReference(t, "projectId", id)),
      "jobs": Json(repos.jobs.removeByReference(t, "projectId", id)),
      "deployments": Json(repos.deployments.removeByReference(t, "projectId", id)),
      "bindings": Json(repos.bindings.removeByReference(t, "projectId", id)),
      "generations": Json(repos.generations.removeByReference(t, "projectId", id))
    ]);
  }

  override Project get(TenantId t, ProjectId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override Project[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }
}

class ManageTemplatesUseCase : ResourceInteractor!(ProjectTemplate, TemplateId, TemplateInput), IManageTemplates {
  this(DstRepositories repos, IClock clock, IAuditTrail audit, IDstUnitOfWork unitOfWork, DstPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDstRepository!(ProjectTemplate, TemplateId) store() {
    return repos.templates;
  }

  protected override string term() {
    return "template";
  }

  protected override string eventPrefix() {
    return "template";
  }

  protected override string writeScope() {
    return adminScope;
  }

  protected override TemplateInput toInput(const ProjectTemplate e) {
    return TemplateInput(e.name, e.description, cast(string) e.projectType, cast(string) e.techStack, e.version_,
      e.stages.dup, e.services.dup, e.deprecated_);
  }

  protected override void fromInput(TenantId t, ref ProjectTemplate e, TemplateInput i, bool creating,
    const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.projectType = parseDomainEnumOr!ProjectType(i.projectType, ProjectType.cap, "projectType");
    e.techStack = parseDomainEnumOr!TechStack(i.techStack, TechStack.capNodejs, "techStack");
    e.version_ = i.version_.strip.length ? i.version_.strip : "1.0.0";
    e.stages = normalizeStages(i.stages, true);
    string[] services;
    foreach (s; cleanList(i.services))
      services ~= cast(string) parseDomainEnum!ServiceKind(s, "services");
    e.services = services;
    e.deprecated_ = i.deprecated_;
  }

  protected override void beforeSave(TenantId t, ref ProjectTemplate e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.templates.findAll(t), e, "template");
  }

  protected override Json beforeRemove(TenantId t, const ProjectTemplate e, const Caller caller) {
    auto used = repos.projects.countByReference(t, "templateId", e.id.value);
    if (used > 0)
      throw DstException.ruleViolation("rule.templateInUse", e.id.value, used.to!string);
    return Json.emptyObject;
  }

  override ProjectTemplate get(TenantId t, TemplateId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override ProjectTemplate[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }

  size_t loadCatalog(TenantId t, const Caller caller) {
    caller.require(adminScope);
    size_t added;
    batch(() {
      foreach (entry; templateCatalog) {
        if (repos.templates.existsById(t, TemplateId(entry.id)))
          continue;
        auto e = create(createCommand(t, caller.copy, entry.id, entry.input));
        e.builtIn = true;
        repos.templates.save(e);
        added++;
      }
    });
    return added;
  }
}

class ManageDevSpacesUseCase : ResourceInteractor!(DevSpace, DevSpaceId, DevSpaceInput), IManageDevSpaces {
  this(DstRepositories repos, IClock clock, IAuditTrail audit, IDstUnitOfWork unitOfWork, DstPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDstRepository!(DevSpace, DevSpaceId) store() {
    return repos.devSpaces;
  }

  protected override string term() {
    return "devSpace";
  }

  protected override string eventPrefix() {
    return "devspace";
  }

  protected override string writeScope() {
    return developScope;
  }

  protected override DevSpaceInput toInput(const DevSpace e) {
    return DevSpaceInput(e.name, e.projectId.value, e.owner, cast(string) e.kind, cast(string) e.size,
      e.extensions.dup, e.autoStop);
  }

  protected override void fromInput(TenantId t, ref DevSpace e, DevSpaceInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    auto project = i.projectId.strip;
    e.projectId = project.length ? projectOf(t, project).id : ProjectId.init;
    e.owner = i.owner.strip.length ? i.owner.strip : (creating ? caller.user.value : e.owner);
    e.kind = parseDomainEnumOr!DevSpaceKind(i.kind, DevSpaceKind.fullStack, "kind");
    e.size = parseDomainEnumOr!DevSpaceSize(i.size, DevSpaceSize.medium, "size");
    e.extensions = cleanList(i.extensions);
    e.autoStop = i.autoStop;
  }

  /// Develop, and only the owner or an administrator.
  protected override void authorizeWrite(TenantId t, const DevSpace e, const Caller caller) {
    caller.require(developScope);
    if (e.owner.length && e.owner != caller.user.value && !caller.has(adminScope))
      throw DstException.forbidden("rule.devSpaceOwner", e.owner);
  }

  protected override void beforeSave(TenantId t, ref DevSpace e, bool creating, const string[] changed,
    const Caller caller) {
    if (!creating)
      return;
    auto limit = tenantQuotaOf(t).devSpaces;
    if (TenantQuota.exceeded(limit, repos.devSpaces.countAll(t)))
      throw DstException.ruleViolation("rule.quotaDevSpaces", t.value, limit.to!string);
  }

  protected override Json beforeRemove(TenantId t, const DevSpace e, const Caller caller) {
    if (e.isRunning)
      throw DstException.ruleViolation("rule.devSpaceRunning", e.name);
    return Json.emptyObject;
  }

  override DevSpace get(TenantId t, DevSpaceId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override DevSpace[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }

  DevSpace start(TenantId t, DevSpaceId id, const Caller caller) {
    auto d = get(t, id, caller);
    authorizeWrite(t, d, caller);
    if (d.isRunning)
      throw DstException.ruleViolation("rule.devSpaceState", d.name, cast(string) d.status);
    auto running = repos.devSpaces.findByReference(t, "owner", d.owner).count!(x => x.isRunning);
    if (policy.maxRunningDevSpaces > 0 && running >= policy.maxRunningDevSpaces)
      throw DstException.ruleViolation("rule.runningDevSpaces", policy.maxRunningDevSpaces.to!string);
    d.status = DevSpaceStatus.running;
    d.lastStartedAt = now;
    stampUpdated(d, caller.user, now);
    repos.devSpaces.save(d);
    emit("devspace.started", t, caller.user, d.id.value);
    return d;
  }

  DevSpace stop(TenantId t, DevSpaceId id, const Caller caller) {
    auto d = get(t, id, caller);
    authorizeWrite(t, d, caller);
    if (!d.isRunning)
      throw DstException.ruleViolation("rule.devSpaceState", d.name, cast(string) d.status);
    stopDevSpace(t, d, caller.user, "devspace.stopped");
    return d;
  }

  /// Stop without checks (housekeeping: auto-stop).
  void stopDevSpace(TenantId t, ref DevSpace d, UserId actor, string event) {
    d.status = DevSpaceStatus.stopped;
    d.lastStoppedAt = now;
    stampUpdated(d, actor, now);
    repos.devSpaces.save(d);
    emit(event, t, actor, d.id.value);
  }
}

class ManageBindingsUseCase : ResourceInteractor!(ServiceBinding, BindingId, BindingInput), IManageBindings {
  this(DstRepositories repos, IClock clock, IAuditTrail audit, IDstUnitOfWork unitOfWork, DstPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDstRepository!(ServiceBinding, BindingId) store() {
    return repos.bindings;
  }

  protected override string term() {
    return "binding";
  }

  protected override string eventPrefix() {
    return "binding";
  }

  protected override string writeScope() {
    return developScope;
  }

  protected override string[] immutableAttributes() {
    return ["projectId", "service"];
  }

  protected override BindingInput toInput(const ServiceBinding e) {
    return BindingInput(e.projectId.value, cast(string) e.service, e.plan, e.instanceName, cast(string) e.status,
      e.description);
  }

  protected override void fromInput(TenantId t, ref ServiceBinding e, BindingInput i, bool creating,
    const Caller caller) {
    e.projectId = (creating ? activeProjectOf(t, i.projectId) : projectOf(t, i.projectId)).id;
    e.service = parseDomainEnumOr!ServiceKind(i.service, ServiceKind.hana, "service");
    e.plan = i.plan.strip.length ? i.plan.strip : defaultPlan(e.service);
    e.instanceName = i.instanceName.strip.length ? i.instanceName.strip
      : slugOf(e.projectId.value) ~ "-" ~ cast(string) e.service;
    e.status = parseDomainEnumOr!BindingStatus(i.status, BindingStatus.active, "status");
    e.description = i.description.strip;
  }

  protected override void beforeSave(TenantId t, ref ServiceBinding e, bool creating, const string[] changed,
    const Caller caller) {
    foreach (o; repos.bindings.findByReference(t, "projectId", e.projectId.value))
      if (o.id != e.id && o.instanceName == e.instanceName)
        throw DstException.conflict("rule.instanceExists", e.projectId.value, e.instanceName);
  }

  override ServiceBinding get(TenantId t, BindingId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override ServiceBinding[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }
}

/// Joule: creating a generation generates the artifact from the prompt.
class ManageGenerationsUseCase : ResourceInteractor!(Generation, GenerationId, GenerationInput), IManageGenerations {
  this(DstRepositories repos, IClock clock, IAuditTrail audit, IDstUnitOfWork unitOfWork, DstPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDstRepository!(Generation, GenerationId) store() {
    return repos.generations;
  }

  protected override string term() {
    return "generation";
  }

  protected override string eventPrefix() {
    return "generation";
  }

  protected override string writeScope() {
    return developScope;
  }

  /// A generation is a record of what Joule produced: nothing changes.
  protected override string[] immutableAttributes() {
    return ["projectId", "generationType", "prompt"];
  }

  protected override GenerationInput toInput(const Generation e) {
    return GenerationInput(e.projectId.value, cast(string) e.generationType, e.prompt);
  }

  protected override void fromInput(TenantId t, ref Generation e, GenerationInput i, bool creating,
    const Caller caller) {
    if (!creating)
      return;
    auto project = activeProjectOf(t, i.projectId);
    e.projectId = project.id;
    e.generationType = parseDomainEnumOr!GenerationType(i.generationType, GenerationType.dataModel, "generationType");
    e.prompt = i.prompt.strip;
    requireText(e.prompt, "prompt");
    auto o = generateArtifact(e.generationType, e.prompt, project.name);
    e.status = o.ok ? GenerationStatus.completed : GenerationStatus.failed;
    e.artifact = o.artifact;
    e.result = o.result;
    e.entities = o.entities.join(", ");
    e.tokens = o.tokens;
  }

  protected override void beforeSave(TenantId t, ref Generation e, bool creating, const string[] changed,
    const Caller caller) {
    if (!creating)
      return;
    auto limit = tenantQuotaOf(t).generationsPerDay;
    auto since = plusDays(now, -1);
    auto today = repos.generations.findAll(t).count!(g => g.createdAt.toStdTime >= since);
    if (TenantQuota.exceeded(limit, today))
      throw DstException.ruleViolation("rule.quotaGenerations", t.value, limit.to!string);
  }

  override Generation get(TenantId t, GenerationId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override Generation[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }

  Generation decide(TenantId t, GenerationId id, string decision, const Caller caller) {
    auto g = get(t, id, caller);
    caller.require(developScope);
    auto d = decision.strip.toLower;
    if (d != "apply" && d != "discard")
      throw DstException.invalid("error.invalidValue", "@field.decision", decision, "apply, discard");
    if (g.status != GenerationStatus.completed)
      throw DstException.ruleViolation("rule.generationDecided", g.id.value, cast(string) g.status);
    g.status = d == "apply" ? GenerationStatus.applied : GenerationStatus.discarded;
    stampUpdated(g, caller.user, now);
    repos.generations.save(g);
    emit(d == "apply" ? "generation.applied" : "generation.discarded", t, caller.user, g.id.value,
      Json(["project": Json(g.projectId.value)]));
    return g;
  }
}
