/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A delivery: the goods (items) for one partner from (outbound) or to
/// (inbound) a location. Picking starts the warehouse work; a delivery is
/// packed before its shipment leaves. Overdue: planned date passed (a date:
/// its day passed) and not yet delivered or cancelled.
module uim.platform.logistic_management.domain.entities.delivery;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

struct Delivery {
  mixin TenantEntity!DeliveryId;

  string number; /// "DL-000001" (unique per tenant)
  string description;
  LogisticsDirection direction = LogisticsDirection.outbound;
  DeliveryStatus status = DeliveryStatus.created;
  ShipmentId shipmentId; /// optional
  LocationId locationId;
  string partnerId;
  string partnerName;
  string deliveryAddress;
  long plannedDate;
  long actualDate; /// set when delivered

  /// Header data may change until it is packed.
  bool isChangeable() const {
    return status == DeliveryStatus.created || status == DeliveryStatus.picking;
  }

  bool isOpen() const {
    return status != DeliveryStatus.delivered && status != DeliveryStatus.cancelled;
  }

  /// A whole-day planned date is due at the end of that day.
  bool isOverdueAt(long now) const {
    if (!isOpen || plannedDate <= 0)
      return false;
    auto due = plannedDate % hnsecsPerDayL == 0 ? plusDays(plannedDate, 1) : plannedDate;
    return due <= now;
  }

  void validate() const {
    requireId(id.value, "deliveryId");
    requireDocumentNumber(number);
    requireMaxLength(description, 2000, "description");
    if (locationId.isNull)
      throw LgmException.invalid("error.required", "@field.locationId");
    requireMaxLength(partnerId, 40, "partnerId");
    requireMaxLength(partnerName, 100, "partnerName");
    requireMaxLength(deliveryAddress, 500, "deliveryAddress");
  }
}

///
unittest {
  Delivery d;
  d.id = DeliveryId("d1");
  d.number = "DL-000001";
  d.locationId = LocationId("wdf");
  d.validate();
  d.plannedDate = 100;
  assert(d.isOverdueAt(200) && !d.isOverdueAt(50));
  d.plannedDate = parseIsoTime("2026-12-08");
  assert(!d.isOverdueAt(parseIsoTime("2026-12-08T18:00:00Z")) && d.isOverdueAt(parseIsoTime("2026-12-09")));
  d.status = DeliveryStatus.delivered;
  assert(!d.isOverdueAt(200) && !d.isChangeable);
}
