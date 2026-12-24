/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Maintain, activate and suspend the Snowflake accounts of a tenant.
module uim.platform.snowflake.application.usecases.accounts;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

class ManageAccountsUseCase : LifecycleInteractor!(SnowflakeAccount, SnowflakeAccountId, AccountInput), IManageAccounts {
  this(SnowflakeRepositories repos, IClock clock, IAuditTrail audit, ISnowflakeUnitOfWork unitOfWork, SnowflakePolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ISnowflakeRepository!(SnowflakeAccount, SnowflakeAccountId) store() {
    return repos.accounts;
  }

  protected override string term() {
    return "account";
  }

  protected override void entering(TenantId t, ref SnowflakeAccount e, AccountStatus to) {
    if (to == AccountStatus.active && e.activatedAt == 0)
      e.activatedAt = now;
  }

  protected override void beforeSave(TenantId t, ref SnowflakeAccount e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.accounts.findAll(t), e, "account");
    if (creating) {
      auto q = tenantQuotaOf(t);
      if (TenantQuota.exceeded(q.accounts, repos.accounts.countAll(t)))
        throw SnowflakeException.ruleViolation("rule.quotaAccounts", t.value, q.accounts.to!string);
    }
  }

  /// Nothing runs in an account that is not active.
  protected override void afterUpdate(TenantId t, const SnowflakeAccount e, const Caller caller) {
    if (e.isActive)
      return;
    foreach (w; repos.warehouses.findByReference(t, "accountId", e.id.value))
      if (w.status != WarehouseStatus.suspended) {
        w.status = WarehouseStatus.suspended;
        stampUpdated(w, caller.user, now);
        repos.warehouses.save(w);
      }
  }

  protected override Json beforeRemove(TenantId t, const SnowflakeAccount e, const Caller caller) {
    auto id = e.id.value;
    auto busy = repos.warehouses.findByReference(t, "accountId", id).count!(w => w.status.isRunning)
      + repos.connectors.findByReference(t, "accountId", id).count!(c => c.isActive)
      + repos.shares.findByReference(t, "accountId", id).count!(s => s.isActive);
    if (busy > 0)
      throw SnowflakeException.ruleViolation("rule.accountInUse", e.name, busy.to!string);
    auto removed = repos.shares.removeByReference(t, "accountId", id) + repos.connectors.removeByReference(t, "accountId", id)
      + repos.warehouses.removeByReference(t, "accountId", id) + repos.databases.removeByReference(t, "accountId", id)
      + repos.snowflakeRoles.removeByReference(t, "accountId", id);
    return Json(["removed": Json(removed)]);
  }

  SnowflakeAccount activate(TenantId t, SnowflakeAccountId id, string organizationUrl, string activationUrl,
    const Caller caller) {
    caller.require(manageScope);
    auto e = get(t, id, caller);
    auto from = e.status;
    enter(t, e, AccountStatus.active);
    if (organizationUrl.strip.length)
      e.organizationUrl = organizationUrl.strip;
    if (activationUrl.strip.length)
      e.activationUrl = activationUrl.strip;
    return saveOperation(t, e, from, "activated", caller);
  }

  SnowflakeAccount suspend(TenantId t, SnowflakeAccountId id, const Caller caller) {
    return switchTo(t, id, AccountStatus.suspended, "suspended", manageScope, caller);
  }
}
