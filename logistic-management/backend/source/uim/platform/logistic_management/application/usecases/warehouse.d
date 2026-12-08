/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The warehouse (Plan; working on tasks Execute): warehouse orders and
/// their tasks.
///
/// A warehouse order belongs to a warehouse (or distribution center) —
/// given, or the location of its delivery. Releasing needs tasks and queues
/// them; tasks of a released order can start; the first started task puts
/// the order in progress, and the order completes when its last open task
/// is confirmed or cancelled. Cancelling an order cancels its open tasks;
/// deleting it deletes its tasks. Tasks change until they start, and only
/// while their order is new or released.
module uim.platform.logistic_management.application.usecases.warehouse;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

/// Derive the order status from its tasks (inside a batch); emits the change.
private void syncOrder(LgmInteractorContext c, TenantId t, WarehouseOrderId orderId, UserId actor,
  WarehouseTaskId excluded = WarehouseTaskId.init) {
  auto order = c.repos.warehouseOrders.findById(t, orderId);
  if (order.isNull)
    return;
  auto statuses = c.repos.warehouseTasks.findByReference(t, "warehouseOrderId", orderId.value)
    .filter!(x => x.id != excluded).map!(x => x.status).array;
  auto next = orderStatusAfterTasks(order.status, statuses);
  if (next == order.status)
    return;
  auto from = order.status;
  order.status = next;
  stampUpdated(order, actor, c.at);
  c.repos.warehouseOrders.save(order);
  c.emit("warehouseOrder." ~ cast(string) next, t, actor, orderId.value, Json([
      "from": Json(cast(string) from), "to": Json(cast(string) next), "automatic": Json(true)
    ]));
}

/// What syncOrder needs of an interactor.
private struct LgmInteractorContext {
  LgmRepositories repos;
  long at;
  void delegate(string, TenantId, UserId, string, Json) @safe emit;
}

class ManageWarehouseOrdersUseCase : ResourceInteractor!(WarehouseOrder, WarehouseOrderId, WarehouseOrderInput),
IManageWarehouseOrders {
  this(LgmRepositories repos, IClock clock, IAuditTrail audit, ILgmUnitOfWork unitOfWork, LgmPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ILgmRepository!(WarehouseOrder, WarehouseOrderId) store() {
    return repos.warehouseOrders;
  }

  protected override string term() {
    return "warehouseOrder";
  }

  protected override string eventPrefix() {
    return "warehouseOrder";
  }

  protected override string writeScope() {
    return planScope;
  }

  protected override string[] immutableAttributes() {
    return ["number"];
  }

  protected override WarehouseOrderInput toInput(const WarehouseOrder e) {
    return WarehouseOrderInput(e.number, e.description, e.deliveryId.value, e.locationId.value, e.assignedTo,
      validityText(e.dueAt, true));
  }

  protected override void fromInput(TenantId t, ref WarehouseOrder e, WarehouseOrderInput i, bool creating,
    const Caller caller) {
    if (creating)
      e.number = documentNumber(i.number, repos.warehouseOrders.findAll(t), "WO-");
    e.description = i.description.strip;
    string location = i.locationId.strip;
    if (i.deliveryId.strip.length) {
      auto d = deliveryOf(t, i.deliveryId);
      if (d.id != e.deliveryId && !d.isOpen)
        throw LgmException.ruleViolation("rule.deliveryClosed", d.id.value, cast(string) d.status);
      e.deliveryId = d.id;
      if (location.length == 0)
        location = d.locationId.value;
    } else
      e.deliveryId = DeliveryId.init;
    auto l = activeLocationOf(t, location, e.locationId);
    if (!l.isWarehouse)
      throw LgmException.ruleViolation("rule.notWarehouse", l.id.value);
    e.locationId = l.id;
    e.assignedTo = i.assignedTo.strip;
    e.dueAt = validityTime(i.dueAt, "dueAt", true);
  }

  protected override void beforeSave(TenantId t, ref WarehouseOrder e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueNumber(repos.warehouseOrders.findAll(t), e, "warehouseOrder");
    if (creating)
      return;
    requireChangeable(e.isChangeable, e.status, "warehouseOrder", e.id.value);
    if (!changed.canFind("locationId") && !changed.canFind("deliveryId"))
      return;
    // the tasks move with their order
    auto location = e.locationId;
    auto at = now;
    batch(() {
      foreach (task; repos.warehouseTasks.findByReference(t, "warehouseOrderId", e.id.value))
        if (task.locationId != location) {
          task.locationId = location;
          stampUpdated(task, caller.user, at);
          repos.warehouseTasks.save(task);
        }
    });
  }

  protected override Json beforeRemove(TenantId t, const WarehouseOrder e, const Caller caller) {
    requireDeletable(e.status, WarehouseOrderStatus.created, WarehouseOrderStatus.cancelled, "warehouseOrder",
      e.id.value);
    auto tasks = repos.warehouseTasks.removeByReference(t, "warehouseOrderId", e.id.value);
    return Json(["tasks": Json(tasks)]);
  }

  WarehouseOrder setStatus(TenantId t, WarehouseOrderId id, string status, const Caller caller) {
    caller.require(planScope);
    auto e = get(t, id, caller);
    auto to = parseDomainEnum!WarehouseOrderStatus(status, "status");
    if (e.status == to)
      return e;
    requireTransition(e.status, to, "warehouseOrder", id.value);
    auto tasks = repos.warehouseTasks.findByReference(t, "warehouseOrderId", id.value);
    if (to == WarehouseOrderStatus.released && tasks.length == 0)
      throw LgmException.ruleViolation("rule.orderNeedsTasks", id.value);
    if (to == WarehouseOrderStatus.completed) {
      auto open = tasks.count!(x => x.isOpen);
      if (open > 0)
        throw LgmException.ruleViolation("rule.openTasks", id.value, open.to!string);
    }
    auto from = e.status;
    auto at = now;
    long followUps;
    batch(() {
      foreach (task; tasks) {
        auto next = task.status;
        if (to == WarehouseOrderStatus.released && task.status == WarehouseTaskStatus.created)
          next = WarehouseTaskStatus.queued;
        else if (to == WarehouseOrderStatus.cancelled && task.isOpen)
          next = WarehouseTaskStatus.cancelled;
        if (next != task.status) {
          task.status = next;
          stampUpdated(task, caller.user, at);
          repos.warehouseTasks.save(task);
          followUps++;
        }
      }
      e.status = to;
      stampUpdated(e, caller.user, at);
      repos.warehouseOrders.save(e);
    });
    emit("warehouseOrder." ~ cast(string) to, t, caller.user, id.value, Json([
        "from": Json(cast(string) from), "to": Json(cast(string) to), "tasks": Json(followUps)
      ]));
    return e;
  }
}

class ManageWarehouseTasksUseCase : ResourceInteractor!(WarehouseTask, WarehouseTaskId, WarehouseTaskInput),
IManageWarehouseTasks {
  this(LgmRepositories repos, IClock clock, IAuditTrail audit, ILgmUnitOfWork unitOfWork, LgmPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ILgmRepository!(WarehouseTask, WarehouseTaskId) store() {
    return repos.warehouseTasks;
  }

  protected override string term() {
    return "warehouseTask";
  }

  protected override string eventPrefix() {
    return "warehouseTask";
  }

  protected override string writeScope() {
    return planScope;
  }

  protected override string[] immutableAttributes() {
    return ["number", "warehouseOrderId"];
  }

  protected override WarehouseTaskInput toInput(const WarehouseTask e) {
    return WarehouseTaskInput(e.number, cast(string) e.taskType, e.warehouseOrderId.value, e.sourceBin,
      e.destinationBin, e.productId, e.productDescription, e.quantity, e.unit, e.assignedTo);
  }

  protected override void fromInput(TenantId t, ref WarehouseTask e, WarehouseTaskInput i, bool creating,
    const Caller caller) {
    auto order = warehouseOrderOf(t, i.warehouseOrderId);
    if (!order.isChangeable)
      throw LgmException.ruleViolation("rule.orderLocked", order.id.value, cast(string) order.status);
    if (creating) {
      e.number = documentNumber(i.number, repos.warehouseTasks.findAll(t), "WT-");
      // tasks of a released order are ready at once
      e.status = order.status == WarehouseOrderStatus.released ? WarehouseTaskStatus.queued : WarehouseTaskStatus.created;
    }
    e.warehouseOrderId = order.id;
    e.locationId = order.locationId;
    e.taskType = parseDomainEnumOr!WarehouseTaskType(i.taskType, WarehouseTaskType.picking, "taskType");
    e.sourceBin = i.sourceBin.strip.toUpper;
    e.destinationBin = i.destinationBin.strip.toUpper;
    e.productId = i.productId.strip;
    e.productDescription = i.productDescription.strip;
    e.quantity = i.quantity;
    e.unit = i.unit.strip.length ? i.unit.strip.toUpper : defaultUnit;
    e.assignedTo = i.assignedTo.strip.length || !creating ? i.assignedTo.strip : order.assignedTo;
  }

  protected override void beforeSave(TenantId t, ref WarehouseTask e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueNumber(repos.warehouseTasks.findAll(t), e, "warehouseTask");
    if (!creating && !e.isChangeable)
      throw LgmException.ruleViolation("rule.taskLocked", e.id.value, cast(string) e.status);
  }

  protected override Json beforeRemove(TenantId t, const WarehouseTask e, const Caller caller) {
    if (!e.isChangeable)
      throw LgmException.ruleViolation("rule.taskLocked", e.id.value, cast(string) e.status);
    auto order = repos.warehouseOrders.findById(t, e.warehouseOrderId);
    if (!order.isNull && !order.isChangeable)
      throw LgmException.ruleViolation("rule.orderLocked", order.id.value, cast(string) order.status);
    return Json(["warehouseOrder": Json(e.warehouseOrderId.value)]);
  }

  protected LgmInteractorContext context(long at) {
    return LgmInteractorContext(repos, at, &emit);
  }

  WarehouseTask setStatus(TenantId t, WarehouseTaskId id, string status, const Caller caller) {
    auto to = parseDomainEnum!WarehouseTaskStatus(status, "status");
    if (to == WarehouseTaskStatus.confirmed) {
      ConfirmTaskRequest r;
      r.tenantId = t;
      r.caller = Caller(caller.user, caller.scopes.dup, caller.trusted);
      r.id = id.value;
      return confirm(r);
    }
    caller.require(statusChangeScope(to));
    auto e = get(t, id, caller);
    if (e.status == to)
      return e;
    requireTransition(e.status, to, "warehouseTask", id.value);
    if (to == WarehouseTaskStatus.inProgress || to == WarehouseTaskStatus.queued) {
      auto order = warehouseOrderOf(t, e.warehouseOrderId.value);
      if (order.status != WarehouseOrderStatus.released && order.status != WarehouseOrderStatus.inProgress)
        throw LgmException.ruleViolation("rule.orderNotReleased", order.id.value);
    }
    auto from = e.status;
    auto at = now;
    batch(() {
      e.status = to;
      stampUpdated(e, caller.user, at);
      repos.warehouseTasks.save(e);
      syncOrder(context(at), t, e.warehouseOrderId, caller.user);
    });
    emit("warehouseTask." ~ cast(string) to, t, caller.user, id.value, Json([
        "from": Json(cast(string) from), "to": Json(cast(string) to)
      ]));
    return e;
  }

  WarehouseTask confirm(ConfirmTaskRequest r) {
    import std.math : isNaN;

    r.caller.require(executeScope);
    auto e = get(r.tenantId, WarehouseTaskId(r.id), r.caller);
    // A queued task is confirmed in one step (scan and confirm): its order
    // is released, so it may start; created and final tasks may not.
    auto from = e.status == WarehouseTaskStatus.queued ? WarehouseTaskStatus.inProgress : e.status;
    requireTransition(from, WarehouseTaskStatus.confirmed, "warehouseTask", r.id);
    auto quantity = isNaN(r.quantity) ? e.quantity : r.quantity;
    requireAmount(quantity, "confirmedQuantity");
    auto bin = r.destinationBin.strip.toUpper;
    if (bin.length) {
      requireOptionalBin(bin, "destinationBin");
      requireBins(e.taskType, e.sourceBin, bin);
      e.destinationBin = bin;
    }
    auto at = now;
    e.status = WarehouseTaskStatus.confirmed;
    e.confirmedQuantity = quantity;
    e.confirmedAt = at;
    batch(() {
      stampUpdated(e, r.caller.user, at);
      repos.warehouseTasks.save(e);
      syncOrder(context(at), r.tenantId, e.warehouseOrderId, r.caller.user);
    });
    auto data = Json(["quantity": Json(e.quantity), "confirmedQuantity": Json(quantity)]);
    emit("warehouseTask.confirmed", r.tenantId, r.caller.user, r.id, data);
    if (quantity != e.quantity)
      emit("warehouseTask.difference", r.tenantId, r.caller.user, r.id, data);
    return e;
  }
}
