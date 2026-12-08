/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A warehouse order: a bundle of warehouse tasks of one warehouse (for a
/// delivery or an internal movement), assigned to a resource or person.
/// Released orders can be worked on; the order completes when its last open
/// task is confirmed or cancelled.
module uim.platform.logistic_management.domain.entities.warehouse_order;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

struct WarehouseOrder {
  mixin TenantEntity!WarehouseOrderId;

  string number; /// "WO-000001" (unique per tenant)
  string description;
  WarehouseOrderStatus status = WarehouseOrderStatus.created;
  DeliveryId deliveryId; /// optional
  LocationId locationId; /// the warehouse
  string assignedTo; /// user or resource ("FORKLIFT-07")
  long dueAt;

  bool isChangeable() const {
    return status == WarehouseOrderStatus.created || status == WarehouseOrderStatus.released;
  }

  bool isOpen() const {
    return status != WarehouseOrderStatus.completed && status != WarehouseOrderStatus.cancelled;
  }

  void validate() const {
    requireId(id.value, "warehouseOrderId");
    requireDocumentNumber(number);
    requireMaxLength(description, 2000, "description");
    if (locationId.isNull)
      throw LgmException.invalid("error.required", "@field.locationId");
    requireMaxLength(assignedTo, 64, "assignedTo");
  }
}

///
unittest {
  WarehouseOrder o;
  o.id = WarehouseOrderId("wo1");
  o.number = "WO-000001";
  assert(failsWith(LgmErrorKind.invalid, () { o.validate(); }));
  o.locationId = LocationId("wdf");
  o.validate();
  assert(o.isChangeable && o.isOpen);
  o.status = WarehouseOrderStatus.completed;
  assert(!o.isChangeable && !o.isOpen);
}
