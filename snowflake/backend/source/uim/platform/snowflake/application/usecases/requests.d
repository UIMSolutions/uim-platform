/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The provisioning workflow: request an account, process, complete, fail or cancel it.
module uim.platform.snowflake.application.usecases.requests;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

class ManageRequestsUseCase : LifecycleInteractor!(ProvisioningRequest, ProvisioningRequestId, RequestInput), IManageRequests {
  protected IManageAccounts accounts; /// completing a request creates its account

  this(SnowflakeRepositories repos, IClock clock, IAuditTrail audit, ISnowflakeUnitOfWork unitOfWork, SnowflakePolicy policy,
    IManageAccounts accounts) {
    super(repos, clock, audit, unitOfWork, policy);
    this.accounts = accounts;
  }

  protected override ISnowflakeRepository!(ProvisioningRequest, ProvisioningRequestId) store() {
    return repos.requests;
  }

  protected override string term() {
    return "request";
  }

  protected override string labelOf(const ProvisioningRequest e) {
    return e.accountName;
  }

  protected override Json auditData(const ProvisioningRequest e) {
    return Json(["name": Json(e.accountName), "region": Json(e.region)]);
  }

  /// Creating needs Operate; the operations check their own scopes.
  protected override string writeScope() {
    return operateScope;
  }

  protected override void fromInput(TenantId t, ref ProvisioningRequest e, RequestInput i, bool creating, const Caller caller) {
    super.fromInput(t, e, i, creating, caller);
    e.requestedBy = caller.user.value;
  }

  protected override void entering(TenantId t, ref ProvisioningRequest e, ProvisioningStatus to) {
    e.completedAt = to.isFinished ? now : 0;
    e.errorMessage = "";
  }

  override ProvisioningRequest update(UpdateCommand!RequestInput c) {
    throw SnowflakeException.ruleViolation("rule.requestFixed");
  }

  override void remove(TenantId t, ProvisioningRequestId id, const Caller caller) {
    caller.require(manageScope);
    super.remove(t, id, caller);
  }

  ProvisioningRequest process(TenantId t, ProvisioningRequestId id, const Caller caller) {
    return switchTo(t, id, ProvisioningStatus.processing, "processing", manageScope, caller);
  }

  ProvisioningRequest complete(TenantId t, ProvisioningRequestId id, string accountId, const Caller caller) @trusted {
    caller.require(manageScope);
    auto e = get(t, id, caller);
    auto from = e.status;
    enter(t, e, ProvisioningStatus.completed);
    batch(() {
      if (accountId.strip.length)
        e.resultAccountId = accountOf(t, accountId.strip).id;
      else {
        AccountInput a;
        a.name = e.accountName;
        a.region = e.region;
        a.adminEmail = e.adminEmail;
        a.adminFirstName = e.adminFirstName;
        a.adminLastName = e.adminLastName;
        a.metadata = e.metadata;
        e.resultAccountId = accounts.create(createCommand(t, Caller(caller.user, caller.scopes.dup, caller.trusted), "", a)).id;
      }
      e = saveOperation(t, e, from, "completed", caller);
    });
    return e;
  }

  ProvisioningRequest fail(TenantId t, ProvisioningRequestId id, string errorMessage, const Caller caller) {
    caller.require(manageScope);
    requireText(errorMessage, "errorMessage");
    auto e = get(t, id, caller);
    auto from = e.status;
    enter(t, e, ProvisioningStatus.failed);
    e.errorMessage = errorMessage.strip;
    return saveOperation(t, e, from, "failed", caller);
  }

  ProvisioningRequest cancel(TenantId t, ProvisioningRequestId id, const Caller caller) {
    auto e = get(t, id, caller);
    return switchTo(t, id, ProvisioningStatus.cancelled, "cancelled", e.requestedBy == caller.user.value ? operateScope
        : manageScope, caller);
  }
}
