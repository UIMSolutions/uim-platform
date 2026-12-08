/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action), all in one batch:
/// the audit log retention, and documents cancelled longer than the
/// cancelled retention ago — warehouse orders with their tasks, deliveries
/// with their items (unless a remaining warehouse order still refers to
/// them), shipments and freight orders. A retention of 0 keeps them.
module uim.platform.logistic_management.application.usecases.housekeeping;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : LgmInteractor, IHousekeeping {
  this(LgmRepositories repos, IClock clock, IAuditTrail audit, ILgmUnitOfWork unitOfWork, LgmPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    batch(() {
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
      if (policy.cancelledRetentionDays <= 0)
        return;
      auto cutoff = plusDays(at, -policy.cancelledRetentionDays);
      bool old(E)(const E e) {
        return (cast(string) e.status) == "cancelled" && e.updatedAt < cutoff;
      }

      void removed(string type, string id) {
        r.cancelledDocuments++;
        emit(type ~ ".removed", t, actor, id);
      }

      foreach (o; repos.warehouseOrders.findAll(t))
        if (old(o)) {
          repos.warehouseTasks.removeByReference(t, "warehouseOrderId", o.id.value);
          repos.warehouseOrders.removeById(t, o.id);
          removed("warehouseOrder", o.id.value);
        }
      foreach (d; repos.deliveries.findAll(t))
        if (old(d) && repos.warehouseOrders.countByReference(t, "deliveryId", d.id.value) == 0) {
          repos.deliveryItems.removeByReference(t, "deliveryId", d.id.value);
          repos.deliveries.removeById(t, d.id);
          removed("delivery", d.id.value);
        }
      foreach (s; repos.shipments.findAll(t))
        if (old(s) && repos.deliveries.countByReference(t, "shipmentId", s.id.value) == 0) {
          repos.shipments.removeById(t, s.id);
          removed("shipment", s.id.value);
        }
      foreach (f; repos.freightOrders.findAll(t))
        if (old(f) && repos.shipments.countByReference(t, "freightOrderId", f.id.value) == 0) {
          repos.freightOrders.removeById(t, f.id);
          removed("freightOrder", f.id.value);
        }
    });
    if (r.logEntries + r.cancelledDocuments > 0)
      emit("housekeeping.done", t, actor, t.value, Json([
          "logEntries": Json(r.logEntries), "cancelledDocuments": Json(r.cancelledDocuments)
        ]));
    return r;
  }
}
