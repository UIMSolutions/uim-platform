/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.application.usecases.manage.client_transactions;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class ManageClientTransactionsUseCase : ResourceUseCase!ClientTransaction, IManageClientTransactions {
  protected IDeviceRepository devices;
  protected IAgentryEventPublisher events;

  this(IEntityRepository!ClientTransaction repo, IDeviceRepository devices, IAgentryEventPublisher events) {
    super(repo);
    this.devices = devices;
    this.events = events;
  }

  protected override string label() {
    return "Client transaction";
  }

  protected override void prepare(ref ClientTransaction next, const ClientTransaction previous, UserId by, ref string[] errors) {
    if (next.deviceId.isNull)
      errors ~= "deviceId is required";
    if (next.transactionName.length == 0)
      errors ~= "transactionName is required";
    if (next.operation != TransactionOperation.add && next.objectKey.length == 0)
      errors ~= "objectKey is required to edit or delete an object";
    try {
      if (parseJsonString(next.payload.length ? next.payload : "{}").type != Json.Type.object)
        errors ~= "payload must be a JSON object";
    } catch (Exception)
      errors ~= "payload is not valid JSON";
    if (errors.length)
      return;
    if (!previous.isNull && previous.status != TransactionStatus.queued && previous.status != TransactionStatus.failed)
      throw new BusinessRuleException("An " ~ enumValue(previous.status) ~ " transaction cannot be changed");
    auto device = devices.findById(next.tenantId, next.deviceId);
    if (device.isNull)
      throw new BusinessRuleException("Device '" ~ next.deviceId.value ~ "' is not enrolled");
    if (device.status == DeviceStatus.suspended || device.status == DeviceStatus.removed)
      throw new BusinessRuleException("Device '" ~ device.deviceName ~ "' is " ~ enumValue(device.status));
    next.applicationId = device.mobileApplicationId;
  }

  protected override void beforeRemove(const ClientTransaction entity, UserId by) {
    if (!isTerminal(entity.status))
      throw new BusinessRuleException("Discard the transaction before deleting it");
  }

  UsecaseResult apply(TenantId tenantId, string id, UserId by) {
    return change(tenantId, id, TransactionStatus.applied, "", by);
  }

  UsecaseResult fail(TenantId tenantId, string id, string errorMessage, UserId by) {
    auto message = errorMessage.length ? errorMessage : "Rejected by the backend";
    auto result = change(tenantId, id, TransactionStatus.failed, message, by);
    if (result.isSuccess)
      events.publish(AgentryTopics.transactionFailed, Json.emptyObject
          .set("tenantId", tenantId.idText).set("id", id).set("error", message));
    return result;
  }

  UsecaseResult retry(TenantId tenantId, string id, UserId by) {
    return change(tenantId, id, TransactionStatus.queued, "", by);
  }

  UsecaseResult discard(TenantId tenantId, string id, UserId by) {
    return change(tenantId, id, TransactionStatus.discarded, "", by);
  }

  protected UsecaseResult change(TenantId tenantId, string id, TransactionStatus to, string error, UserId by) {
    return guarded(() {
      auto tx = get(tenantId, id);
      if (tx.isNull)
        return notFound(label, id);
      if (tx.status == to)
        return rejected("The transaction is already " ~ enumValue(to), id);
      ensureTransition("ClientTransaction", tx.status, to);
      tx.status = to;
      if (to == TransactionStatus.applied || to == TransactionStatus.failed)
        tx.attempts++;
      if (to != TransactionStatus.discarded) // keep the reason why it was given up
        tx.errorMessage = error;
      tx.processedAt = to == TransactionStatus.queued ? 0 : nowStdTime();
      touch(tx, by);
      repo.update(tx);
      return succeeded(id, "Transaction " ~ enumValue(to));
    });
  }
}

///
unittest {
  mixin(ShowTest!("ManageClientTransactionsUseCase"));

  auto t = TenantId("t1");
  auto by = UserId("op");
  auto devices = new DeviceRepository();
  auto d = MobileDevice(t, DeviceId("d1"));
  d.mobileApplicationId = MobileApplicationId("app");
  devices.save(d);
  auto uc = new ManageClientTransactionsUseCase(new EntityRepository!ClientTransaction(), devices, new NullEventPublisher);
  ClientTransaction x;
  x.tenantId = t;
  x.deviceId = d.id;
  x.transactionName = "EditOrder";
  assert(uc.create(x, by).code == 400); // objectKey missing
  x.objectKey = "4711";
  auto id = uc.create(x, by).id;
  assert(uc.get(t, id).applicationId.value == "app");
  assert(uc.remove(t, id, by).code == 422);
  assert(uc.fail(t, id, "Locked by user", by).isSuccess && uc.get(t, id).errorMessage == "Locked by user");
  assert(uc.apply(t, id, by).code == 422); // retry first
  assert(uc.retry(t, id, by).isSuccess && uc.apply(t, id, by).isSuccess);
  assert(uc.get(t, id).attempts == 2 && uc.discard(t, id, by).code == 422);
  assert(uc.remove(t, id, by).isSuccess);
}
