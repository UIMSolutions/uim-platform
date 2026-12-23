/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Applications (IManageApplications). The creator (or the given owner) becomes
/// the first member; only owners delete an application, with all its content.
module uim.platform.build_apps.application.usecases.applications;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

class ManageApplicationsUseCase : ResourceInteractor!(Application, ApplicationId, ApplicationInput), IManageApplications {
  this(BuildAppsRepositories repos, IClock clock, IAuditTrail audit, IBuildAppsUnitOfWork unitOfWork, BuildAppsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IBuildAppsRepository!(Application, ApplicationId) store() {
    return repos.applications;
  }

  protected override string term() {
    return "application";
  }

  protected override string eventPrefix() {
    return "application";
  }

  protected override string writeScope() {
    return designScope;
  }

  protected override string[] immutableAttributes() {
    return ["owner"];
  }

  protected override ApplicationInput toInput(const Application e) {
    return inputOf!ApplicationInput(e);
  }

  protected override void fromInput(TenantId t, ref Application e, ApplicationInput i, bool creating, const Caller caller) {
    assignInput(e, i);
    if (e.version_.length == 0)
      e.version_ = "1.0.0";
    if (e.defaultLanguage.length == 0)
      e.defaultLanguage = "en";
    if (!e.supportedLanguages.canFind(e.defaultLanguage))
      e.supportedLanguages = e.defaultLanguage ~ e.supportedLanguages;
    if (creating && e.owner.isNull)
      e.owner = caller.user;
  }

  protected override void authorizeWrite(TenantId t, const Application e, const Caller caller) {
    caller.require(designScope);
    if (repos.applications.existsById(t, e.id)) // not while it is created
      requireProjectRole(t, e, caller, editorRoles);
  }

  protected override void beforeSave(TenantId t, ref Application e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.applications.findAll(t), e, "application");
    if (creating) {
      auto q = tenantQuotaOf(t);
      if (TenantQuota.exceeded(q.applications, repos.applications.countAll(t)))
        throw BuildAppsException.ruleViolation("rule.quotaApplications", t.value, q.applications.to!string);
    } else if (!changed.canFind("status"))
      requireChangeable(e);
    if (e.status == AppStatus.published && (creating || changed.canFind("status")) && !hasDeployedBuild(t, e))
      throw BuildAppsException.ruleViolation("rule.publishByDeploy", e.name);
    if (!creating && changed.any!(f => f != "status" && f != "description") && e.buildState != BuildState.notBuilt)
      e.buildState = BuildState.notBuilt;
  }

  protected bool hasDeployedBuild(TenantId t, const Application e) {
    return repos.builds.findByReference(t, "applicationId", e.id.value).any!(b => b.isDeployed);
  }

  /// The owner joins the project.
  protected override void afterCreate(TenantId t, ref Application e, const Caller caller) {
    ProjectMember m;
    auto at = nextTime;
    stampCreated!(ProjectMember, ProjectMemberId)(m, t, caller.user, newResourceId(), at);
    m.applicationId = e.id;
    m.userId = e.owner;
    m.role = ProjectRole.owner;
    m.joinedAt = at;
    auto account = repos.users.findById(t, UserAccountId(e.owner.value));
    m.displayName = account.displayName;
    m.email = account.email;
    m.validate();
    repos.members.save(m);
  }

  protected override Json beforeRemove(TenantId t, const Application e, const Caller caller) {
    requireProjectRole(t, e, caller, ownerRoles);
    size_t n;
    n += repos.pages.removeByReference(t, "applicationId", e.id.value);
    n += repos.entities.removeByReference(t, "applicationId", e.id.value);
    n += repos.connections.removeByReference(t, "applicationId", e.id.value);
    n += repos.flows.removeByReference(t, "applicationId", e.id.value);
    n += repos.builds.removeByReference(t, "applicationId", e.id.value);
    n += repos.members.removeByReference(t, "applicationId", e.id.value);
    return Json(["content": Json(n)]);
  }
}
