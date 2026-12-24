/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// HTML5 applications (IManageApps): unique names per tenant, owned by a host
/// of plan app-host, the host fixed after creation. Deploying activates a
/// version atomically (zero downtime): the previous active version becomes
/// deprecated, the application points to the new one, a deployment record
/// tells the story. Versions that cannot go live (empty, no entry point, the
/// size limit of the host, a suspended host) are recorded as failed
/// deployments and refused.
module uim.platform.html_repository.application.usecases.apps;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

class ManageAppsUseCase : ResourceInteractor!(HtmlApp, HtmlAppId, AppInput), IManageApps {
  protected IContentCache cache;
  protected IFileContentStore contents;

  this(HtmlRepositoryRepositories repos, IClock clock, IAuditTrail audit, IHtmlRepositoryUnitOfWork unitOfWork,
    HtmlRepositoryPolicy policy, IFileContentStore contents, IContentCache cache = null) {
    super(repos, clock, audit, unitOfWork, policy);
    enforce(contents !is null, "ManageAppsUseCase needs a file content store");
    this.contents = contents;
    this.cache = cache !is null ? cache : new NullContentCache;
  }

  protected override IHtmlRepositoryRepository!(HtmlApp, HtmlAppId) store() {
    return repos.apps;
  }

  protected override string term() {
    return "app";
  }

  protected override string eventPrefix() {
    return "app";
  }

  protected override string writeScope() {
    return deployScope;
  }

  /// The name is the URL of the content; the files are stored in the host.
  protected override string[] immutableAttributes() {
    return ["appHostId", "name"];
  }

  protected override AppInput toInput(const HtmlApp e) {
    return inputOf!AppInput(e);
  }

  protected override void fromInput(TenantId t, ref HtmlApp e, AppInput i, bool creating, const Caller caller) {
    assignInput(e, i);
    if (e.title.length == 0)
      e.title = e.name;
    if (!creating)
      return;
    auto host = hostOf(t, e.appHostId.value);
    if (!host.ownsApps)
      throw HtmlRepositoryException.ruleViolation("rule.hostRuntime", host.name);
    if (!host.isActive)
      throw HtmlRepositoryException.ruleViolation("rule.hostSuspended", host.name);
    e.status = AppStatus.draft;
  }

  protected override void beforeSave(TenantId t, ref HtmlApp e, bool creating, const string[] changed, const Caller caller) {
    requireUniqueName(repos.apps.findAll(t), e, "app");
    if (creating) {
      auto q = tenantQuotaOf(t);
      if (TenantQuota.exceeded(q.apps, repos.apps.countAll(t)))
        throw HtmlRepositoryException.ruleViolation("rule.quotaApps", t.value, q.apps.to!string);
    }
  }

  /// Refused while deployed or routed; versions, files and deployment records go with it.
  protected override Json beforeRemove(TenantId t, const HtmlApp e, const Caller caller) {
    if (e.isDeployed)
      throw HtmlRepositoryException.ruleViolation("rule.appDeployed", e.name);
    auto routes = repos.routes.countByReference(t, "appId", e.id.value);
    if (routes > 0)
      throw HtmlRepositoryException.ruleViolation("rule.appHasRoutes", e.name, routes.to!string);
    auto files = repos.files.findByReference(t, "appId", e.id.value);
    foreach (f; files)
      contents.remove(t, f.id.value);
    repos.files.removeByReference(t, "appId", e.id.value);
    auto versions = repos.versions.removeByReference(t, "appId", e.id.value);
    auto deployments = repos.deployments.removeByReference(t, "appId", e.id.value);
    cache.purgeTenant(t);
    return Json(["versions": Json(versions), "files": Json(files.length), "deployments": Json(deployments)]);
  }

  Deployment deploy(DeployRequest r) {
    r.caller.require(deployScope);
    auto t = r.tenantId;
    auto app = get(t, HtmlAppId(r.appId), r.caller);
    auto ver = versionOf(t, r.versionId);
    if (ver.appId != app.id)
      throw HtmlRepositoryException.ruleViolation("rule.versionOfApp", ver.versionCode, app.name);
    if (!canTransition(ver.status, VersionStatus.active))
      throw HtmlRepositoryException.ruleViolation("rule.versionTransition", ver.versionCode,
        "@versionStatus." ~ cast(string) ver.status, "@versionStatus.active");
    requireMaxLength(r.message, 2000, "message");
    auto operation = operationOf(ver.status);
    auto host = hostOf(t, app.appHostId.value);
    auto files = repos.files.findByReference(t, "versionId", ver.id.value);

    Deployment d = record(t, app, ver, operation, r.caller.user, r.message);
    d.fileCount = files.length;
    d.totalBytes = files.map!(f => f.size).sum;
    auto blocker = deployBlocker(ver, files, host, hostBytesWithout(t, host.id, app.id) + otherVersionsBytes(t, app, ver));
    if (blocker.length) {
      string[] args = blocker == "rule.hostSuspended" ? [host.name] : blocker == "rule.hostSizeLimit"
        ? [host.name, host.sizeLimitMb.to!string] : blocker == "rule.entryPointMissing"
        ? [ver.versionCode, ver.entryPoint] : [ver.versionCode];
      d.status = DeploymentStatus.failed;
      d.message = renderMessage("en", blocker, args);
      repos.deployments.save(d);
      emit("deployment.failed", t, r.caller.user, d.id.value, deploymentData(d));
      throw HtmlRepositoryException.ruleViolation(blocker, args);
    }

    auto at = now;
    batch(() {
      // the switch: old active → deprecated, the version → active, the app points to it
      if (!app.activeVersionId.isNull && app.activeVersionId != ver.id) {
        auto previous = repos.versions.findById(t, app.activeVersionId);
        if (!previous.isNull && previous.isActive) {
          previous.status = VersionStatus.deprecated_;
          previous.statusChangedAt = at;
          stampUpdated(previous, r.caller.user, at);
          repos.versions.save(previous);
        }
      }
      ver.status = VersionStatus.active;
      ver.activatedAt = at;
      ver.statusChangedAt = at;
      stampUpdated(ver, r.caller.user, at);
      repos.versions.save(ver);
      app.status = AppStatus.deployed;
      app.activeVersionId = ver.id;
      app.activeVersionCode = ver.versionCode;
      app.deployedAt = at;
      stampUpdated(app, r.caller.user, at);
      repos.apps.save(app);
      repos.deployments.save(d);
    });
    emit(operation == DeploymentOperation.rollback ? "app.rolledBack" : "app.deployed", t, r.caller.user, app.id.value,
      deploymentData(d));
    return d;
  }

  Deployment undeploy(TenantId t, HtmlAppId id, string message, const Caller caller) {
    caller.require(deployScope);
    auto app = get(t, id, caller);
    if (!app.isDeployed)
      throw HtmlRepositoryException.ruleViolation("rule.appNotDeployed", app.name);
    requireMaxLength(message, 2000, "message");
    auto ver = repos.versions.findById(t, app.activeVersionId);
    Deployment d = record(t, app, ver, DeploymentOperation.undeploy, caller.user, message);
    auto at = now;
    batch(() {
      if (!ver.isNull) {
        ver.status = VersionStatus.deprecated_;
        ver.statusChangedAt = at;
        stampUpdated(ver, caller.user, at);
        repos.versions.save(ver);
      }
      app.status = AppStatus.undeployed;
      app.activeVersionId = AppVersionId.init;
      app.activeVersionCode = "";
      stampUpdated(app, caller.user, at);
      repos.apps.save(app);
      repos.deployments.save(d);
    });
    emit("app.undeployed", t, caller.user, app.id.value, deploymentData(d));
    return d;
  }

  // ── helpers ───────────────────────────────────────────────────────────────

  /// A deployment record of the application (succeeded until told otherwise).
  private Deployment record(TenantId t, const HtmlApp app, const AppVersion ver, DeploymentOperation operation,
    UserId actor, string message) {
    Deployment d;
    stampCreated!(Deployment, DeploymentId)(d, t, actor, newResourceId(), nextTime);
    d.appId = app.id;
    d.appName = app.name;
    d.operation = operation;
    d.message = message.strip;
    if (operation == DeploymentOperation.undeploy) {
      d.previousVersionId = app.activeVersionId;
      d.previousVersionCode = app.activeVersionCode;
    } else {
      d.versionId = ver.id;
      d.versionCode = ver.versionCode;
      d.previousVersionId = app.activeVersionId;
      d.previousVersionCode = app.activeVersionCode;
    }
    return d;
  }

  /// Bytes of the application's other versions (they stay stored in the host).
  private long otherVersionsBytes(TenantId t, const HtmlApp app, const AppVersion ver) {
    return repos.files.bytesByReference(t, "appId", app.id.value) - repos.files.bytesByReference(t, "versionId",
      ver.id.value);
  }

  private static Json deploymentData(const Deployment d) {
    return Json(["name": Json(d.appName), "appId": Json(d.appId.value), "versionCode": Json(d.versionCode),
      "previousVersionCode": Json(d.previousVersionCode), "operation": Json(cast(string) d.operation),
      "status": Json(cast(string) d.status), "files": Json(d.fileCount), "bytes": Json(d.totalBytes)]);
  }
}
