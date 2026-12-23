/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The analytics content: data connections and insight assets.
///
/// Connections (write: Manage) are unique by name per tenant, limited by the
/// plan quota and cannot be deleted while assets use them; a check records
/// the outcome (active / error). Assets (write: Manage) are unique by name
/// per folder, limited by the plan quota and copy the source system of their
/// connection; drafts and private assets are visible to their creator (and
/// administrators) only. Publish and unpublish need the Publish scope.
module uim.platform.analytics.application.usecases.resources;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

/// What the content interactors share: input mapping, scope and audit data.
abstract class ContentInteractor(TEntity, TId, TInput) : ResourceInteractor!(TEntity, TId, TInput) {
  this(AnalyticsRepositories repos, IClock clock, IAuditTrail audit, IAnalyticsUnitOfWork unitOfWork, AnalyticsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override string eventPrefix() {
    return term;
  }

  protected override string writeScope() {
    return manageScope;
  }

  protected override TInput toInput(const TEntity e) {
    return inputOf!TInput(e);
  }

  protected override void fromInput(TenantId t, ref TEntity e, TInput i, bool creating, const Caller caller) {
    caller.require(writeScope);
    copyInput(i, e);
  }

  /// The name of a deleted resource, for the audit log and the notifications.
  protected static Json nameData(const TEntity e) {
    return Json(["name": Json(e.name)]);
  }
}

class ManageConnectionsUseCase : ContentInteractor!(DataConnection, ConnectionId, ConnectionInput), IManageConnections {
  this(AnalyticsRepositories repos, IClock clock, IAuditTrail audit, IAnalyticsUnitOfWork unitOfWork, AnalyticsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IAnalyticsRepository!(DataConnection, ConnectionId) store() {
    return repos.connections;
  }

  protected override string term() {
    return "connection";
  }

  /// Assets were built for the type of source.
  protected override string[] immutableAttributes() {
    return ["connectionType"];
  }

  protected override void beforeSave(TenantId t, ref DataConnection e, bool creating, const string[] changed,
    const Caller caller) {
    auto others = repos.connections.findAll(t);
    requireUniqueName(others, e, term);
    auto quota = tenantQuotaOf(t);
    if (creating && TenantQuota.exceeded(quota.connections, others.length))
      throw AnalyticsException.ruleViolation("rule.quotaConnections", t.value, quota.connections.to!string);
    // a changed address or credential needs a new check
    if (["url", "technicalUser", "authentication", "status"].any!(f => changed.canFind(f)))
      e.lastError = "";
  }

  protected override Json beforeRemove(TenantId t, const DataConnection e, const Caller caller) {
    auto uses = repos.assets.countByReference(t, "connectionId", e.id.value);
    if (uses > 0)
      throw AnalyticsException.ruleViolation("rule.connectionInUse", e.name, uses.to!string);
    return nameData(e);
  }

  ConnectionCheckResult check(TenantId t, ConnectionId id, const Caller caller, string language = "en") {
    caller.require(manageScope);
    auto c = get(t, id, caller);
    auto r = recheck(t, c, caller.user);
    r.message = decodeMessage(language, c.lastError);
    return r;
  }

  /// Check and store the outcome (also used by the housekeeping).
  package ConnectionCheckResult recheck(TenantId t, ref DataConnection c, UserId actor) {
    auto problem = checkConnection(c);
    auto before = c.status;
    c.lastCheckedAt = now;
    c.lastError = problem;
    if (c.status != ConnectionStatus.inactive)
      c.status = problem.length ? ConnectionStatus.error : ConnectionStatus.active;
    stampUpdated(c, actor, now);
    repos.connections.save(c);
    if (before != c.status || problem.length)
      emit(problem.length ? "connection.check.failed" : "connection.checked", t, actor, c.id.value,
        Json(["name": Json(c.name), "status": Json(cast(string) c.status)]));
    return ConnectionCheckResult(c.id.value, problem.length == 0, cast(string) c.status);
  }
}

class ManageAssetsUseCase : ContentInteractor!(InsightAsset, AssetId, AssetInput), IManageAssets {
  this(AnalyticsRepositories repos, IClock clock, IAuditTrail audit, IAnalyticsUnitOfWork unitOfWork, AnalyticsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IAnalyticsRepository!(InsightAsset, AssetId) store() {
    return repos.assets;
  }

  protected override string term() {
    return "asset";
  }

  protected override bool visible(const InsightAsset e, const Caller caller) {
    return caller.trusted || e.visibleTo(caller.user, caller.has(adminScope));
  }

  protected override void fromInput(TenantId t, ref InsightAsset e, AssetInput i, bool creating, const Caller caller) {
    super.fromInput(t, e, i, creating, caller);
    e.dimensions = normalizeLabels(i.dimensions, "dimensions", maxLabels);
    e.measures = normalizeLabels(i.measures, "measures", maxLabels);
    e.tags = normalizeLabels(i.tags, "tags", maxLabels);
    if (e.folder.length > 1 && e.folder[$ - 1] == '/')
      e.folder = e.folder[0 .. $ - 1];
    if (!e.connectionId.isNull) {
      auto c = required(repos.connections.findById(t, e.connectionId), "connection", e.connectionId.value);
      if (e.sourceSystem.length == 0)
        e.sourceSystem = c.sourceSystem;
    }
  }

  protected override void beforeSave(TenantId t, ref InsightAsset e, bool creating, const string[] changed,
    const Caller caller) {
    if (!creating && e.status == AssetStatus.archived && changed.length)
      throw AnalyticsException.ruleViolation("rule.archivedReadOnly", e.name);
    auto siblings = repos.assets.findAll(t).filter!(o => o.folder == e.folder).array;
    requireUniqueName(siblings, e, term);
    auto quota = tenantQuotaOf(t);
    if (creating && TenantQuota.exceeded(quota.assets, repos.assets.countAll(t)))
      throw AnalyticsException.ruleViolation("rule.quotaAssets", t.value, quota.assets.to!string);
    // a published asset must stay publishable
    if (!creating && e.isPublished && (changed.canFind("measures") || changed.canFind("connectionId")))
      requirePublishable(e, connectionOf(t, e));
  }

  protected override Json beforeRemove(TenantId t, const InsightAsset e, const Caller caller) {
    if (e.isPublished && !caller.has(adminScope))
      throw AnalyticsException.ruleViolation("rule.deletePublished", e.name);
    return nameData(e);
  }

  private DataConnection connectionOf(TenantId t, const InsightAsset a) {
    return a.connectionId.isNull ? DataConnection.init : repos.connections.findById(t, a.connectionId);
  }

  InsightAsset transition(TenantId t, AssetId id, AssetAction action, const Caller caller) {
    caller.require(action == AssetAction.publish || action == AssetAction.unpublish ? publishScope : manageScope);
    auto a = get(t, id, caller);
    a.status = nextAssetStatus(a.status, action, a.name);
    auto at = now;
    if (action == AssetAction.publish) {
      requirePublishable(a, connectionOf(t, a));
      a.version_++;
      a.publishedAt = at;
      a.publishedBy = caller.user;
    }
    stampUpdated(a, caller.user, at);
    repos.assets.save(a);
    auto event = action == AssetAction.publish ? "published" : action == AssetAction.unpublish ? "unpublished"
      : action == AssetAction.archive ? "archived" : "restored";
    emit("asset." ~ event, t, caller.user, id.value, Json([
        "name": Json(a.name), "version": Json(a.version_)
      ]));
    return a;
  }

  InsightAsset copy(TenantId t, AssetId id, string name, const Caller caller) {
    caller.require(manageScope);
    auto source = get(t, id, caller);
    auto input = inputOf!AssetInput(source);
    input.name = name.strip.length ? name.strip : source.name ~ " (copy)";
    auto actor = Caller(caller.user, caller.scopes.dup, caller.trusted);
    return create(createCommand(t, actor, "", input));
  }

  long[AssetKind] countByKind(TenantId t, const Caller caller) {
    long[AssetKind] counts;
    foreach (a; list(t, caller))
      counts[a.kind]++;
    return counts;
  }
}
