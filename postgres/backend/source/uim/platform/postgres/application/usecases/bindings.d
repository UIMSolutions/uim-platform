/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Bind applications to instances and revoke the access again.
module uim.platform.postgres.application.usecases.bindings;

import std.uuid : randomUUID;
import uim.platform.postgres;

mixin(ShowModule!());

@safe:

class ManageBindingsUseCase : LifecycleInteractor!(ServiceBinding, ServiceBindingId, BindingInput), IManageBindings {
  this(PostgresRepositories repos, IClock clock, IAuditTrail audit, IPostgresUnitOfWork unitOfWork, PostgresPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IPostgresRepository!(ServiceBinding, ServiceBindingId) store() {
    return repos.bindings;
  }

  protected override string term() {
    return "binding";
  }

  protected override string[] immutableAttributes() {
    return ["instanceId", "appId"];
  }

  protected override void entering(TenantId t, ref ServiceBinding e, BindingStatus to) {
    if (to != BindingStatus.active)
      return;
    requireUsable(t, e);
    if (e.status.isEnded)
      requireQuota(t);
  }

  protected override void beforeSave(TenantId t, ref ServiceBinding e, bool creating, const string[] changed,
    const Caller caller) {
    auto others = repos.bindings.findByReference(t, "instanceId", e.instanceId.value).filter!(b => !b.status.isEnded).array;
    if (!e.status.isEnded)
      requireUniqueName(others, e, "binding");
    if (creating) {
      requireUsable(t, e);
      requireQuota(t);
      e.username = "app_" ~ randomUUID.toString.replace("-", "")[0 .. 16];
    } else if (changed.canFind("expiresAt") && e.isActive && e.isExpired(now))
      throw PostgresException.ruleViolation("rule.bindingExpired", e.name);
    if ((creating || changed.canFind("sslMode")) && e.sslMode.needsSsl && !instanceOf(t, e.instanceId.value).sslEnabled)
      throw PostgresException.ruleViolation("rule.sslDisabled", instanceOf(t, e.instanceId.value).name, cast(string) e.sslMode);
  }

  /// Access needs an active instance and an expiry in the future.
  private void requireUsable(TenantId t, const ServiceBinding e) {
    activeInstanceOf(t, e.instanceId.value);
    if (e.isExpired(now))
      throw PostgresException.ruleViolation("rule.bindingExpired", e.name);
  }

  /// Ended bindings do not count.
  private void requireQuota(TenantId t) {
    auto q = tenantQuotaOf(t);
    if (TenantQuota.exceeded(q.bindings, repos.bindings.findAll(t).count!(b => !b.status.isEnded)))
      throw PostgresException.ruleViolation("rule.quotaBindings", t.value, q.bindings.to!string);
  }

  ServiceBinding revoke(TenantId t, ServiceBindingId id, const Caller caller) {
    return switchTo(t, id, BindingStatus.revoked, "revoked", manageScope, caller);
  }
}
