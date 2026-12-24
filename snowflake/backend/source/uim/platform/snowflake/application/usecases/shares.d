/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Maintain, synchronize and revoke data product shares.
module uim.platform.snowflake.application.usecases.shares;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

class ManageSharesUseCase : LifecycleInteractor!(DataProductShare, DataProductShareId, ShareInput), IManageShares {
  this(SnowflakeRepositories repos, IClock clock, IAuditTrail audit, ISnowflakeUnitOfWork unitOfWork, SnowflakePolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ISnowflakeRepository!(DataProductShare, DataProductShareId) store() {
    return repos.shares;
  }

  protected override string term() {
    return "share";
  }

  protected override string labelOf(const DataProductShare e) {
    return e.shareName;
  }

  protected override Json auditData(const DataProductShare e) {
    return Json(["name": Json(e.shareName), "accountId": Json(e.accountId.value)]);
  }

  protected override void entering(TenantId t, ref DataProductShare e, ShareStatus to) {
    if (to != ShareStatus.active && to != ShareStatus.sharing && to != ShareStatus.syncing)
      return;
    requireShareable(t, e);
    if (to == ShareStatus.active)
      stampSync(e);
  }

  protected override void beforeSave(TenantId t, ref DataProductShare e, bool creating, const string[] changed,
    const Caller caller) {
    foreach (o; repos.shares.findByReference(t, "accountId", e.accountId.value))
      if (o.id != e.id && sameName(o.shareName, e.shareName))
        throw SnowflakeException.conflict("rule.nameExists", "@term.share", e.shareName);
    if ((creating || changed.canFind("connectorId")) && !e.connectorId.isNull) {
      auto c = repos.connectors.findById(t, e.connectorId).required("connector", e.connectorId.value);
      if (c.accountId != e.accountId)
        throw SnowflakeException.ruleViolation("rule.connectorAccount", c.name);
    }
  }

  DataProductShare sync(TenantId t, DataProductShareId id, const Caller caller) {
    caller.require(operateScope);
    auto e = get(t, id, caller);
    auto from = e.status;
    if (e.isActive) { // synchronized again
      requireShareable(t, e);
      stampSync(e);
    } else
      enter(t, e, ShareStatus.active);
    return saveOperation(t, e, from, "synchronized", caller);
  }

  DataProductShare revoke(TenantId t, DataProductShareId id, const Caller caller) {
    return switchTo(t, id, ShareStatus.revoked, "revoked", manageScope, caller);
  }

  private void stampSync(ref DataProductShare e) {
    e.lastSyncAt = now;
    if (e.sharedAt == 0)
      e.sharedAt = e.lastSyncAt;
  }

  /// The account and the connector of the share must be active.
  private void requireShareable(TenantId t, const DataProductShare e) {
    activeAccountOf(t, e.accountId.value);
    if (e.connectorId.isNull)
      return;
    auto c = repos.connectors.findById(t, ZerocopyConnectorId(e.connectorId.value)).required("connector", e.connectorId.value);
    if (!c.isActive)
      throw SnowflakeException.ruleViolation("rule.connectorInactive", c.name);
  }
}
