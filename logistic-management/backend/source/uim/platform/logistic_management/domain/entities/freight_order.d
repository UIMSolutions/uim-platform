/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A freight order: the transportation of goods from an origin to a
/// destination location by a carrier with one transport mode. Shipments are
/// assigned to it. Planning needs an active carrier offering the transport
/// mode and planned departure and arrival; the actual times are recorded by
/// the status changes (inTransit → departure, delivered → arrival).
module uim.platform.logistic_management.domain.entities.freight_order;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

struct FreightOrder {
  mixin TenantEntity!FreightOrderId;

  string number; /// "FO-000001" (unique per tenant)
  string description;
  LocationId originLocationId;
  LocationId destinationLocationId;
  CarrierId carrierId; /// optional while draft
  TransportMode transportMode = TransportMode.road;
  FreightOrderStatus status = FreightOrderStatus.draft;
  string statusMessage; /// last message of a status change ("Carrier confirmed")
  double weightKg = 0;
  double volumeM3 = 0;
  long plannedDeparture;
  long plannedArrival;
  long actualDeparture;
  long actualArrival;

  /// Planning data may change while draft or planned.
  bool isChangeable() const {
    return status == FreightOrderStatus.draft || status == FreightOrderStatus.planned;
  }

  bool isOpen() const {
    return status == FreightOrderStatus.draft || status == FreightOrderStatus.planned
      || status == FreightOrderStatus.inTransit;
  }

  void validate() const {
    requireId(id.value, "freightOrderId");
    requireDocumentNumber(number);
    requireMaxLength(description, 2000, "description");
    requireMaxLength(statusMessage, 500, "statusMessage");
    if (originLocationId.isNull)
      throw LgmException.invalid("error.required", "@field.originLocationId");
    if (destinationLocationId.isNull)
      throw LgmException.invalid("error.required", "@field.destinationLocationId");
    if (originLocationId == destinationLocationId)
      throw LgmException.ruleViolation("rule.sameLocation");
    requireAmount(weightKg, "weightKg");
    requireAmount(volumeM3, "volumeM3");
    requireDateOrder(plannedDeparture, plannedArrival, "plannedDeparture", "plannedArrival");
    requireDateOrder(actualDeparture, actualArrival, "actualDeparture", "actualArrival");
  }
}

/// Both set: the later one must not be before the earlier one.
void requireDateOrder(long earlier, long later, string earlierField, string laterField) {
  if (earlier > 0 && later > 0 && later < earlier)
    throw LgmException.ruleViolation("rule.dateOrder", "@field." ~ laterField, "@field." ~ earlierField);
}

///
unittest {
  FreightOrder f;
  f.id = FreightOrderId("fo1");
  f.number = "FO-000001";
  f.originLocationId = LocationId("wdf");
  assert(failsWith(LgmErrorKind.invalid, () { f.validate(); }));
  f.destinationLocationId = LocationId("wdf");
  assert(failsWith(LgmErrorKind.ruleViolation, () { f.validate(); }));
  f.destinationLocationId = LocationId("hh");
  f.plannedDeparture = 200;
  f.plannedArrival = 100;
  assert(failsWith(LgmErrorKind.ruleViolation, () { f.validate(); }));
  f.plannedArrival = 300;
  f.validate();
  assert(f.isChangeable && f.isOpen);
  f.weightKg = -1;
  assert(failsWith(LgmErrorKind.invalid, () { f.validate(); }));
}
