/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The subscription of the tenant to a solution another tenant provides.
module uim.platform.solution_lifecycle.domain.entities.mta_subscription;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

struct MtaSubscription {
  mixin TenantEntity!MtaSubscriptionId;

  string mtaId;
  string mtaVersion; /// the version of the provider when the subscription finished
  TenantId providerTenantId;
  string providerSpaceId;
  MtaId providerSolutionId;
  SubscriptionStatus status = SubscriptionStatus.subscribing;
  string statusMessage;
  string extensionDescriptor;
  MtaOperationId lastOperationId;
  long subscribedAt; /// 0 = never subscribed successfully

  bool isBusy() const {
    return status == SubscriptionStatus.subscribing || status == SubscriptionStatus.unsubscribing;
  }

  /// Does it use the provider's solution (then the provider cannot undeploy it)?
  /// A failed unsubscription still does.
  bool isInUse() const {
    return status != SubscriptionStatus.failed || subscribedAt > 0;
  }

  void validate() const {
    requireMtaId(mtaId, "providerMtaId");
    requireId(providerTenantId.value, "providerTenantId");
    requireMaxLength(statusMessage, 1000, "statusMessage");
  }
}

///
unittest {
  MtaSubscription s;
  assert(s.isBusy && s.isInUse);
  s.status = SubscriptionStatus.failed;
  assert(!s.isInUse);
  s.subscribedAt = 1;
  assert(s.isInUse);
}
