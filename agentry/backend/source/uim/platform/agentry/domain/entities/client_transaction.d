/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.domain.entities.client_transaction;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// A transaction captured (possibly offline) on a client and waiting to be
/// applied to the backend. Failed ones stay in the queue until they are
/// retried or discarded, so no field data gets lost silently.
struct ClientTransaction {
  mixin TenantEntity!(ClientTransactionId);

  DeviceId deviceId;
  SyncSessionId sessionId; /// session that transmitted it (optional)
  @readOnly MobileApplicationId applicationId; /// from the device
  string transactionName;
  TransactionOperation operation = TransactionOperation.edit;
  string objectType;
  string objectKey;
  string payload = "{}"; /// JSON object with the captured values
  @readOnly TransactionStatus status = TransactionStatus.queued;
  @readOnly int attempts;
  @readOnly string errorMessage;
  @readOnly long processedAt;
}
