/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// App hosts (IManageAppHosts): unique names, plan quota, the plan fixed
/// after creation, suspend / resume by operators, the storage used.
module uim.platform.html_repository.application.usecases.hosts;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

class ManageAppHostsUseCase : ResourceInteractor!(AppHost, AppHostId, AppHostInput), IManageAppHosts {
  protected IContentCache cache;

  this(HtmlRepositoryRepositories repos, IClock clock, IAuditTrail audit, IHtmlRepositoryUnitOfWork unitOfWork,
    HtmlRepositoryPolicy policy, IContentCache cache = null) {
    super(repos, clock, audit, unitOfWork, policy);
    this.cache = cache !is null ? cache : new NullContentCache;
  }

  protected override IHtmlRepositoryRepository!(AppHost, AppHostId) store() {
    return repos.hosts;
  }

  protected override string term() {
    return "host";
  }

  protected override string eventPrefix() {
    return "host";
  }

  protected override string writeScope() {
    return manageScope;
  }

  /// An app-runtime host cannot become an owner of applications (and back).
  protected override string[] immutableAttributes() {
    return ["plan"];
  }

  protected override AppHostInput toInput(const AppHost e) {
    return inputOf!AppHostInput(e);
  }

  protected override void fromInput(TenantId t, ref AppHost e, AppHostInput i, bool creating, const Caller caller) {
    assignInput(e, i);
  }

  protected override void beforeSave(TenantId t, ref AppHost e, bool creating, const string[] changed, const Caller caller) {
    requireUniqueName(repos.hosts.findAll(t), e, "host");
    if (creating) {
      auto q = tenantQuotaOf(t);
      if (TenantQuota.exceeded(q.appHosts, repos.hosts.countAll(t)))
        throw HtmlRepositoryException.ruleViolation("rule.quotaAppHosts", t.value, q.appHosts.to!string);
    } else if (changed.canFind("sizeLimitMb") && repos.files.bytesByReference(t, "appHostId", e.id.value) > e.sizeLimitBytes)
      throw HtmlRepositoryException.ruleViolation("rule.hostSizeLimit", e.name, e.sizeLimitMb.to!string);
  }

  /// Refused while the host owns applications.
  protected override Json beforeRemove(TenantId t, const AppHost e, const Caller caller) {
    auto apps = repos.apps.countByReference(t, "appHostId", e.id.value);
    if (apps > 0)
      throw HtmlRepositoryException.ruleViolation("rule.hostHasApps", e.name, apps.to!string);
    return Json.emptyObject;
  }

  AppHost suspend(TenantId t, AppHostId id, string reason, const Caller caller) {
    caller.require(manageScope);
    auto h = get(t, id, caller);
    if (!h.isActive)
      throw HtmlRepositoryException.ruleViolation("rule.hostSuspended", h.name);
    requireMaxLength(reason, 1000, "statusMessage");
    h.status = AppHostStatus.suspended;
    h.statusMessage = reason.strip;
    auto result = switchState(t, h, "host.suspended", caller);
    cache.purgeTenant(t);
    return result;
  }

  AppHost resume(TenantId t, AppHostId id, const Caller caller) {
    caller.require(manageScope);
    auto h = get(t, id, caller);
    if (h.isActive)
      throw HtmlRepositoryException.ruleViolation("rule.hostNotSuspended", h.name);
    h.status = AppHostStatus.active;
    h.statusMessage = "";
    return switchState(t, h, "host.resumed", caller);
  }

  long usedBytes(TenantId t, AppHostId id, const Caller caller) {
    get(t, id, caller);
    caller.require(readScope);
    return repos.files.bytesByReference(t, "appHostId", id.value);
  }

  private AppHost switchState(TenantId t, AppHost h, string event, const Caller caller) {
    stampUpdated(h, caller.user, now);
    repos.hosts.save(h);
    emit(event, t, caller.user, h.id.value, auditData(h));
    return h;
  }
}
