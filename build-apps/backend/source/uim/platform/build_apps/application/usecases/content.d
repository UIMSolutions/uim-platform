/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The content of applications: pages, data entities, connections and flows.
module uim.platform.build_apps.application.usecases.content;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

/// Base class: the application is fixed, changes need Design and the project
/// role owner or editor, names are unique within the application, and a change
/// makes its last build outdated.
abstract class ContentInteractor(TEntity, TId, TInput) : ResourceInteractor!(TEntity, TId, TInput) {
  this(BuildAppsRepositories repos, IClock clock, IAuditTrail audit, IBuildAppsUnitOfWork unitOfWork, BuildAppsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override string writeScope() {
    return designScope;
  }

  protected override string[] immutableAttributes() {
    return ["applicationId"];
  }

  protected override void authorizeWrite(TenantId t, const TEntity e, const Caller caller) {
    caller.require(designScope);
    auto a = applicationOf(t, e.applicationId.value);
    requireProjectRole(t, a, caller, editorRoles);
    requireChangeable(a);
  }

  /// The other entities of the same application, in creation order.
  protected TEntity[] siblings(TenantId t, const TEntity e) {
    return store.findByReference(t, "applicationId", e.applicationId.value).filter!(o => o.id != e.id).array;
  }

  protected override void beforeSave(TenantId t, ref TEntity e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(siblings(t, e), e, term);
    outdateBuild(t, e.applicationId, caller);
  }

  protected override Json beforeRemove(TenantId t, const TEntity e, const Caller caller) {
    outdateBuild(t, e.applicationId, caller);
    return Json.emptyObject;
  }

  /// The content changed: the last build no longer matches.
  protected void outdateBuild(TenantId t, const ApplicationId id, const Caller caller) {
    auto a = applicationOf(t, id.value);
    a.buildState = BuildState.notBuilt;
    stampUpdated(a, caller.user, now);
    repos.applications.save(a);
  }
}

class ManagePagesUseCase : ContentInteractor!(Page, PageId, PageInput), IManagePages {
  this(BuildAppsRepositories repos, IClock clock, IAuditTrail audit, IBuildAppsUnitOfWork unitOfWork, BuildAppsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IBuildAppsRepository!(Page, PageId) store() {
    return repos.pages;
  }

  protected override string term() {
    return "page";
  }

  protected override string eventPrefix() {
    return "page";
  }

  protected override PageInput toInput(const Page e) {
    return inputOf!(PageInput)(e);
  }

  protected override void fromInput(TenantId t, ref Page e, PageInput i, bool creating, const Caller caller) {
    assignInput(e, i);
    if (creating && e.sortOrder == 0)
      e.sortOrder = siblings(t, e).map!(p => p.sortOrder).maxElement(0) + 1;
    if (e.route.length == 0)
      e.route = freeRoute(t, e);
  }

  /// "/" for the first page, else from the name ("/orders", "/orders-2").
  protected string freeRoute(TenantId t, const Page e) {
    auto used = siblings(t, e).map!(p => p.route.toLower).array;
    if (used.length == 0)
      return "/";
    auto slug = slugOf(e.name);
    auto base = "/" ~ (slug.length ? slug : e.id.value);
    auto route = base;
    for (int n = 2; used.canFind(route.toLower); n++)
      route = base ~ "-" ~ n.to!string;
    return route;
  }

  protected override void beforeSave(TenantId t, ref Page e, bool creating, const string[] changed, const Caller caller) {
    super.beforeSave(t, e, creating, changed, caller);
    auto others = siblings(t, e);
    foreach (o; others)
      if (sameName(o.route, e.route))
        throw BuildAppsException.conflict("rule.routeExists", e.route, o.name);
    if (creating && others.length == 0)
      e.isStartPage = true;
    if (e.isStartPage)
      foreach (o; others)
        if (o.isStartPage) {
          o.isStartPage = false;
          repos.pages.save(o);
        }
  }

  /// The flows of the page go with it; the next page becomes the start page.
  protected override Json beforeRemove(TenantId t, const Page e, const Caller caller) {
    super.beforeRemove(t, e, caller);
    auto flows = repos.flows.removeByReference(t, "pageId", e.id.value);
    auto others = siblings(t, e);
    if (e.isStartPage && others.length) {
      auto next = others.minElement!(p => p.sortOrder);
      next.isStartPage = true;
      repos.pages.save(next);
    }
    return Json(["flows": Json(flows)]);
  }
}

class ManageEntitiesUseCase : ContentInteractor!(DataEntity, DataEntityId, EntityInput), IManageEntities {
  this(BuildAppsRepositories repos, IClock clock, IAuditTrail audit, IBuildAppsUnitOfWork unitOfWork, BuildAppsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IBuildAppsRepository!(DataEntity, DataEntityId) store() {
    return repos.entities;
  }

  protected override string term() {
    return "entity";
  }

  protected override string eventPrefix() {
    return "entity";
  }

  protected override EntityInput toInput(const DataEntity e) {
    return inputOf!(EntityInput)(e);
  }

  protected override void fromInput(TenantId t, ref DataEntity e, EntityInput i, bool creating, const Caller caller) {
    assignInput(e, i);
  }
}

class ManageConnectionsUseCase : ContentInteractor!(DataConnection, DataConnectionId, ConnectionInput), IManageConnections {
  protected ISecretCipher cipher;

  this(BuildAppsRepositories repos, IClock clock, IAuditTrail audit, IBuildAppsUnitOfWork unitOfWork, BuildAppsPolicy policy,
    ISecretCipher cipher) {
    super(repos, clock, audit, unitOfWork, policy);
    this.cipher = cipher;
  }

  protected override IBuildAppsRepository!(DataConnection, DataConnectionId) store() {
    return repos.connections;
  }

  protected override string term() {
    return "connection";
  }

  protected override string eventPrefix() {
    return "connection";
  }

  protected override ConnectionInput toInput(const DataConnection e) {
    return inputOf!(ConnectionInput, ["credentials"])(e);
  }

  protected override void fromInput(TenantId t, ref DataConnection e, ConnectionInput i, bool creating, const Caller caller) {
    assignInput!(["credentials"])(e, i);
    if (!e.needsCredentials)
      e.credentials = "";
    else if (i.credentials.strip.length) {
      requireMaxLength(i.credentials, 8000, "credentials");
      e.credentials = cipher.seal(i.credentials);
    }
  }
}

class ManageFlowsUseCase : ContentInteractor!(LogicFlow, LogicFlowId, FlowInput), IManageFlows {
  this(BuildAppsRepositories repos, IClock clock, IAuditTrail audit, IBuildAppsUnitOfWork unitOfWork, BuildAppsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IBuildAppsRepository!(LogicFlow, LogicFlowId) store() {
    return repos.flows;
  }

  protected override string term() {
    return "flow";
  }

  protected override string eventPrefix() {
    return "flow";
  }

  protected override FlowInput toInput(const LogicFlow e) {
    return inputOf!(FlowInput)(e);
  }

  protected override void fromInput(TenantId t, ref LogicFlow e, FlowInput i, bool creating, const Caller caller) {
    assignInput(e, i);
    if (e.pageId.isNull)
      return;
    auto page = repos.pages.findById(t, e.pageId).required("page", e.pageId.value);
    if (page.applicationId != e.applicationId)
      throw BuildAppsException.notFound("page", e.pageId.value);
  }
}
