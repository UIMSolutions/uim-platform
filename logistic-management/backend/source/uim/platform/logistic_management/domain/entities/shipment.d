/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A shipment: goods that leave (outbound) or arrive at (inbound) a location
/// together, with a partner and a tracking number. Deliveries are assigned
/// to it; a shipment may travel with a freight order.
module uim.platform.logistic_management.domain.entities.shipment;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

struct Shipment {
  mixin TenantEntity!ShipmentId;

  string number; /// "SH-000001" (unique per tenant)
  string description;
  LogisticsDirection direction = LogisticsDirection.outbound;
  ShipmentStatus status = ShipmentStatus.created;
  FreightOrderId freightOrderId; /// optional
  LocationId locationId; /// the shipping (outbound) or receiving (inbound) location
  string partnerId; /// customer or supplier number
  string partnerName;
  string trackingNumber;
  long plannedDate;
  long actualDate; /// set when shipped (outbound) or delivered

  bool isChangeable() const {
    return status == ShipmentStatus.created || status == ShipmentStatus.inProgress;
  }

  void validate() const {
    requireId(id.value, "shipmentId");
    requireDocumentNumber(number);
    requireMaxLength(description, 2000, "description");
    if (locationId.isNull)
      throw LgmException.invalid("error.required", "@field.locationId");
    requireMaxLength(partnerId, 40, "partnerId");
    requireMaxLength(partnerName, 100, "partnerName");
    requireMaxLength(trackingNumber, 64, "trackingNumber");
  }
}

///
unittest {
  Shipment s;
  s.id = ShipmentId("s1");
  s.number = "SH-000001";
  assert(failsWith(LgmErrorKind.invalid, () { s.validate(); }));
  s.locationId = LocationId("wdf");
  s.validate();
  assert(s.isChangeable);
  s.status = ShipmentStatus.shipped;
  assert(!s.isChangeable);
}
