/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The check, the builds and the releases of applications (IBuild).
module uim.platform.build_apps.application.usecases.builds;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

class BuildUseCase : BuildAppsInteractor, IBuild {
  this(BuildAppsRepositories repos, IClock clock, IAuditTrail audit, IBuildAppsUnitOfWork unitOfWork, BuildAppsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  Finding[] check(TenantId t, ApplicationId id, const Caller caller) {
    caller.require(readScope);
    return checkApplication(snapshot(t, applicationOf(t, id.value)));
  }

  AppBuild start(StartBuildRequest r) {
    r.caller.require(buildScope);
    auto t = r.tenantId;
    auto app = applicationOf(t, r.applicationId);
    requireProjectRole(t, app, r.caller, builderRoles);
    requireChangeable(app);
    auto target = parseDomainEnumOr!BuildTarget(r.buildTarget, defaultTarget(app.appType), "buildTarget");
    if (!supportsTarget(app.appType, target))
      throw BuildAppsException.ruleViolation("rule.buildTarget", app.name, "@appType." ~ cast(string) app.appType,
        cast(string) target);
    auto q = tenantQuotaOf(t);
    if (TenantQuota.exceeded(q.buildsPerDay, repos.builds.countSince(t, plusDays(now, -1))))
      throw BuildAppsException.ruleViolation("rule.quotaBuilds", t.value, q.buildsPerDay.to!string);

    AppBuild b;
    auto at = nextTime;
    stampCreated!(AppBuild, AppBuildId)(b, t, r.caller.user, newResourceId(), at);
    b.applicationId = app.id;
    b.applicationName = app.name;
    b.buildTarget = target;
    b.version_ = r.version_.strip.length ? r.version_.strip : app.version_;
    b.name = r.name.strip.length ? r.name.strip : app.name ~ " " ~ b.version_;
    b.description = r.description.strip;
    b.buildConfig = r.buildConfig.strip;
    b.startedAt = at;
    b.validate();

    auto s = snapshot(t, app);
    void log(string line) {
      b.buildLog ~= isoTimeText(clock.now) ~ " " ~ line;
    }

    log(format("build of '%s' %s for %s", app.name, b.version_, cast(string) target));
    log(format("%d pages, %d entities, %d connections, %d flows", s.pages.length, s.entities.length, s.connections.length,
        s.flows.length));
    b.findings = checkApplication(s);
    foreach (f; b.findings)
      log(cast(string) f.severity ~ ": " ~ f.message("en"));
    b.errors = countOf(b.findings, FindingSeverity.error);
    b.warnings = countOf(b.findings, FindingSeverity.warning);
    if (b.errors == 0) {
      b.artifact = bundleOf(s, target, b.version_, b.buildConfig, at).toString;
      b.buildStatus = BuildStatus.succeeded;
      log(format("bundle of %d bytes", b.artifact.length));
    }
    log(b.succeeded ? "succeeded" : format("failed: %d errors", b.errors));
    b.finishedAt = max(clock.now, at);
    batch(() {
      repos.builds.save(b);
      app.recordBuild(b);
      repos.applications.save(app);
    });
    emit(b.succeeded ? "build.succeeded" : "build.failed", t, r.caller.user, b.id.value, auditData(b));
    return b;
  }

  AppBuild get(TenantId t, AppBuildId id, const Caller caller) {
    caller.require(readScope);
    return repos.builds.findById(t, id).required("build", id.value);
  }

  AppBuild[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    auto all = repos.builds.findAll(t);
    all.reverse();
    return all;
  }

  AppBuild deploy(TenantId t, AppBuildId id, string deployUrl, const Caller caller) {
    auto b = get(t, id, caller);
    auto app = releasable(t, b, caller);
    if (!b.succeeded)
      throw BuildAppsException.ruleViolation("rule.deployFailedBuild", b.name);
    b.deployUrl = deployUrl.strip;
    b.deployStatus = DeployStatus.deployed;
    b.lastDeployAt = now;
    b.validate();
    stampUpdated(b, caller.user, now);
    batch(() {
      foreach (o; repos.builds.findByReference(t, "applicationId", app.id.value))
        if (o.id != b.id && o.isDeployed && o.buildTarget == b.buildTarget) {
          o.deployStatus = DeployStatus.notDeployed;
          repos.builds.save(o);
        }
      repos.builds.save(b);
      app.status = AppStatus.published;
      stampUpdated(app, caller.user, now);
      repos.applications.save(app);
    });
    emit("build.deployed", t, caller.user, b.id.value, auditData(b));
    return b;
  }

  AppBuild withdraw(TenantId t, AppBuildId id, const Caller caller) {
    auto b = get(t, id, caller);
    auto app = releasable(t, b, caller);
    if (!b.isDeployed)
      throw BuildAppsException.ruleViolation("rule.notDeployed", b.name);
    b.deployStatus = DeployStatus.notDeployed;
    stampUpdated(b, caller.user, now);
    batch(() {
      repos.builds.save(b);
      if (!repos.builds.findByReference(t, "applicationId", app.id.value).any!(o => o.isDeployed)) {
        app.status = AppStatus.active;
        stampUpdated(app, caller.user, now);
        repos.applications.save(app);
      }
    });
    emit("build.withdrawn", t, caller.user, b.id.value, auditData(b));
    return b;
  }

  void remove(TenantId t, AppBuildId id, const Caller caller) {
    auto b = get(t, id, caller);
    releasable(t, b, caller);
    if (b.isDeployed)
      throw BuildAppsException.ruleViolation("rule.deleteDeployed", b.name);
    repos.builds.removeById(t, id);
    emit("build.deleted", t, caller.user, id.value, auditData(b));
  }

  /// The application of a build the caller may release or delete.
  private Application releasable(TenantId t, const AppBuild b, const Caller caller) {
    caller.require(designScope);
    auto app = applicationOf(t, b.applicationId.value);
    requireProjectRole(t, app, caller, editorRoles);
    requireChangeable(app);
    return app;
  }

  private ApplicationSnapshot snapshot(TenantId t, Application app) {
    ApplicationSnapshot s;
    auto id = app.id.value;
    s.application = app;
    s.pages = repos.pages.findByReference(t, "applicationId", id);
    s.pages.sort!((a, b) => a.sortOrder < b.sortOrder, SwapStrategy.stable);
    s.entities = repos.entities.findByReference(t, "applicationId", id);
    s.connections = repos.connections.findByReference(t, "applicationId", id);
    s.flows = repos.flows.findByReference(t, "applicationId", id);
    s.components = repos.components.findAll(t);
    return s;
  }

  private static BuildTarget defaultTarget(AppType type) pure {
    return type == AppType.mobile ? BuildTarget.ios : type == AppType.web ? BuildTarget.web : BuildTarget.webAndMobile;
  }

  private static Json auditData(const AppBuild b) {
    auto j = Json.emptyObject;
    j["name"] = b.name;
    j["applicationId"] = b.applicationId.value;
    j["target"] = cast(string) b.buildTarget;
    j["errors"] = b.errors;
    return j;
  }
}
