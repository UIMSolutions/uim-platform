/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Maintain, enroll and revoke zero-copy connectors.
module uim.platform.snowflake.application.usecases.connectors;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

class ManageConnectorsUseCase : LifecycleInteractor!(ZerocopyConnector, ZerocopyConnectorId, ConnectorInput), IManageConnectors {
  this(SnowflakeRepositories repos, IClock clock, IAuditTrail audit, ISnowflakeUnitOfWork unitOfWork, SnowflakePolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ISnowflakeRepository!(ZerocopyConnector, ZerocopyConnectorId) store() {
    return repos.connectors;
  }

  protected override string term() {
    return "connector";
  }

  protected override void entering(TenantId t, ref ZerocopyConnector e, ConnectorStatus to) {
    if (to == ConnectorStatus.active || to == ConnectorStatus.enrolling)
      activeAccountOf(t, e.accountId.value);
    if (to == ConnectorStatus.active) {
      requireText(e.bdcTenantId, "bdcTenantId");
      e.enrolledAt = now;
    }
  }

  protected override void beforeSave(TenantId t, ref ZerocopyConnector e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.connectors.findByReference(t, "accountId", e.accountId.value), e, "connector");
  }

  /// Shares through a revoked connector are revoked, too.
  protected override void afterUpdate(TenantId t, const ZerocopyConnector e, const Caller caller) {
    if (e.status != ConnectorStatus.revoked)
      return;
    foreach (s; repos.shares.findByReference(t, "connectorId", e.id.value))
      if (s.status != ShareStatus.revoked) {
        s.status = ShareStatus.revoked;
        stampUpdated(s, caller.user, now);
        repos.shares.save(s);
      }
  }

  protected override Json beforeRemove(TenantId t, const ZerocopyConnector e, const Caller caller) {
    auto used = repos.shares.countByReference(t, "connectorId", e.id.value);
    if (used > 0)
      throw SnowflakeException.ruleViolation("rule.connectorInUse", e.name, used.to!string);
    return Json.emptyObject;
  }

  ZerocopyConnector enroll(TenantId t, ZerocopyConnectorId id, string bdcTenantId, const Caller caller) {
    caller.require(manageScope);
    auto e = get(t, id, caller);
    auto from = e.status;
    if (bdcTenantId.strip.length)
      e.bdcTenantId = bdcTenantId.strip;
    enter(t, e, ConnectorStatus.active);
    return saveOperation(t, e, from, "enrolled", caller);
  }

  ZerocopyConnector revoke(TenantId t, ZerocopyConnectorId id, const Caller caller) {
    return switchTo(t, id, ConnectorStatus.revoked, "revoked", manageScope, caller);
  }
}
