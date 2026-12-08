/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Transportation (Plan; status changes Execute, cancelling Plan): freight
/// orders and shipments.
///
/// Numbers are unique per tenant and drawn from the number ranges FO- and
/// SH- unless given. Planning a freight order needs an active carrier that
/// offers its transport mode and the planned departure and arrival; going in
/// transit and arriving record the actual times, and an arrived freight
/// order delivers its shipped shipments. A shipment ships when all of its
/// deliveries are packed (they ship with it) and delivers them on arrival.
/// Cancelling or deleting a document releases its assigned documents.
module uim.platform.logistic_management.application.usecases.transportation;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

class ManageFreightOrdersUseCase : ResourceInteractor!(FreightOrder, FreightOrderId, FreightOrderInput),
IManageFreightOrders {
  this(LgmRepositories repos, IClock clock, IAuditTrail audit, ILgmUnitOfWork unitOfWork, LgmPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ILgmRepository!(FreightOrder, FreightOrderId) store() {
    return repos.freightOrders;
  }

  protected override string term() {
    return "freightOrder";
  }

  protected override string eventPrefix() {
    return "freightOrder";
  }

  protected override string writeScope() {
    return planScope;
  }

  protected override string[] immutableAttributes() {
    return ["number"];
  }

  protected override FreightOrderInput toInput(const FreightOrder e) {
    return FreightOrderInput(e.number, e.description, e.originLocationId.value, e.destinationLocationId.value,
      e.carrierId.value, cast(string) e.transportMode, e.statusMessage, e.weightKg, e.volumeM3,
      validityText(e.plannedDeparture), validityText(e.plannedArrival));
  }

  protected override void fromInput(TenantId t, ref FreightOrder e, FreightOrderInput i, bool creating,
    const Caller caller) {
    if (creating)
      e.number = documentNumber(i.number, repos.freightOrders.findAll(t), "FO-");
    e.description = i.description.strip;
    e.originLocationId = activeLocationOf(t, i.originLocationId, e.originLocationId, "originLocationId").id;
    e.destinationLocationId = activeLocationOf(t, i.destinationLocationId, e.destinationLocationId,
      "destinationLocationId").id;
    if (i.carrierId.strip.length) {
      auto c = carrierOf(t, i.carrierId);
      if (!c.isActive && c.id != e.carrierId)
        throw LgmException.ruleViolation("rule.carrierInactive", c.id.value, cast(string) c.status);
      e.carrierId = c.id;
    } else
      e.carrierId = CarrierId.init;
    e.transportMode = parseDomainEnumOr!TransportMode(i.transportMode, TransportMode.road, "transportMode");
    e.statusMessage = i.statusMessage.strip;
    e.weightKg = i.weightKg;
    e.volumeM3 = i.volumeM3;
    e.plannedDeparture = validityTime(i.plannedDeparture, "plannedDeparture");
    e.plannedArrival = validityTime(i.plannedArrival, "plannedArrival");
  }

  protected override void beforeSave(TenantId t, ref FreightOrder e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueNumber(repos.freightOrders.findAll(t), e, "freightOrder");
    if (creating)
      return;
    requireChangeable(e.isChangeable, e.status, "freightOrder", e.id.value);
    if (e.status == FreightOrderStatus.planned)
      requirePlannable(t, e);
  }

  protected override Json beforeRemove(TenantId t, const FreightOrder e, const Caller caller) {
    requireDeletable(e.status, FreightOrderStatus.draft, FreightOrderStatus.cancelled, "freightOrder", e.id.value);
    return Json(["shipments": Json(releaseShipments(t, e.id, caller.user))]);
  }

  /// A carrier that is active and offers the mode, planned departure and arrival.
  protected void requirePlannable(TenantId t, const FreightOrder e) {
    if (e.carrierId.isNull)
      throw LgmException.ruleViolation("rule.planNeedsCarrier", e.id.value);
    auto c = carrierOf(t, e.carrierId.value);
    if (!c.isActive)
      throw LgmException.ruleViolation("rule.carrierInactive", c.id.value, cast(string) c.status);
    if (!c.offers(e.transportMode))
      throw LgmException.ruleViolation("rule.carrierMode", c.id.value, cast(string) e.transportMode);
    if (e.plannedDeparture == 0 || e.plannedArrival == 0)
      throw LgmException.ruleViolation("rule.planNeedsDates", e.id.value);
  }

  /// Unassign the shipments that are not yet on their way; returns the count.
  protected long releaseShipments(TenantId t, FreightOrderId id, UserId actor) {
    long n;
    auto at = now;
    foreach (s; repos.shipments.findByReference(t, "freightOrderId", id.value)) {
      s.freightOrderId = FreightOrderId.init;
      stampUpdated(s, actor, at);
      repos.shipments.save(s);
      n++;
    }
    return n;
  }

  FreightOrder setStatus(TenantId t, FreightOrderId id, string status, string message, const Caller caller) {
    auto to = parseDomainEnum!FreightOrderStatus(status, "status");
    caller.require(statusChangeScope(to));
    auto e = get(t, id, caller);
    if (e.status == to)
      return e;
    requireTransition(e.status, to, "freightOrder", id.value);
    auto from = e.status;
    auto at = now;
    e.status = to;
    if (message.strip.length)
      e.statusMessage = message.strip;
    requireMaxLength(e.statusMessage, 500, "statusMessage");
    long followUps;
    if (to == FreightOrderStatus.planned)
      requirePlannable(t, e);
    batch(() {
      final switch (to) {
      case FreightOrderStatus.inTransit:
        e.actualDeparture = at;
        break;
      case FreightOrderStatus.delivered:
        e.actualArrival = at;
        // the shipments travelling with it arrive too
        foreach (s; repos.shipments.findByReference(t, "freightOrderId", id.value))
          if (s.status == ShipmentStatus.shipped) {
            deliverShipment(repos, t, s, caller.user, at);
            followUps++;
          }
        break;
      case FreightOrderStatus.cancelled:
        followUps = releaseShipments(t, id, caller.user);
        break;
      case FreightOrderStatus.draft:
      case FreightOrderStatus.planned:
        break;
      }
      stampUpdated(e, caller.user, at);
      repos.freightOrders.save(e);
    });
    emit("freightOrder." ~ cast(string) to, t, caller.user, id.value, Json([
        "from": Json(cast(string) from), "to": Json(cast(string) to), "shipments": Json(followUps)
      ]));
    return e;
  }
}

/// Deliver a shipped shipment and its shipped deliveries (inside a batch).
void deliverShipment(LgmRepositories repos, TenantId t, ref Shipment s, UserId actor, long at) {
  foreach (d; repos.deliveries.findByReference(t, "shipmentId", s.id.value))
    if (d.status == DeliveryStatus.shipped) {
      d.status = DeliveryStatus.delivered;
      d.actualDate = at;
      stampUpdated(d, actor, at);
      repos.deliveries.save(d);
    }
  s.status = ShipmentStatus.delivered;
  s.actualDate = at;
  stampUpdated(s, actor, at);
  repos.shipments.save(s);
}

class ManageShipmentsUseCase : ResourceInteractor!(Shipment, ShipmentId, ShipmentInput), IManageShipments {
  this(LgmRepositories repos, IClock clock, IAuditTrail audit, ILgmUnitOfWork unitOfWork, LgmPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ILgmRepository!(Shipment, ShipmentId) store() {
    return repos.shipments;
  }

  protected override string term() {
    return "shipment";
  }

  protected override string eventPrefix() {
    return "shipment";
  }

  protected override string writeScope() {
    return planScope;
  }

  protected override string[] immutableAttributes() {
    return ["number"];
  }

  protected override ShipmentInput toInput(const Shipment e) {
    return ShipmentInput(e.number, e.description, cast(string) e.direction, e.freightOrderId.value, e.locationId.value,
      e.partnerId, e.partnerName, e.trackingNumber, validityText(e.plannedDate));
  }

  protected override void fromInput(TenantId t, ref Shipment e, ShipmentInput i, bool creating, const Caller caller) {
    if (creating)
      e.number = documentNumber(i.number, repos.shipments.findAll(t), "SH-");
    e.description = i.description.strip;
    e.direction = parseDomainEnumOr!LogisticsDirection(i.direction, LogisticsDirection.outbound, "direction");
    if (i.freightOrderId.strip.length) {
      auto f = freightOrderOf(t, i.freightOrderId);
      if (f.id != e.freightOrderId && !f.isChangeable)
        throw LgmException.ruleViolation("rule.freightOrderClosed", f.id.value, cast(string) f.status);
      e.freightOrderId = f.id;
    } else
      e.freightOrderId = FreightOrderId.init;
    e.locationId = activeLocationOf(t, i.locationId, e.locationId).id;
    e.partnerId = i.partnerId.strip;
    e.partnerName = i.partnerName.strip;
    e.trackingNumber = i.trackingNumber.strip;
    e.plannedDate = validityTime(i.plannedDate, "plannedDate");
  }

  protected override void beforeSave(TenantId t, ref Shipment e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueNumber(repos.shipments.findAll(t), e, "shipment");
    if (!creating)
      requireChangeable(e.isChangeable, e.status, "shipment", e.id.value);
  }

  protected override Json beforeRemove(TenantId t, const Shipment e, const Caller caller) {
    requireDeletable(e.status, ShipmentStatus.created, ShipmentStatus.cancelled, "shipment", e.id.value);
    return Json(["deliveries": Json(releaseDeliveries(t, e.id, caller.user))]);
  }

  protected long releaseDeliveries(TenantId t, ShipmentId id, UserId actor) {
    long n;
    auto at = now;
    foreach (d; repos.deliveries.findByReference(t, "shipmentId", id.value)) {
      d.shipmentId = ShipmentId.init;
      stampUpdated(d, actor, at);
      repos.deliveries.save(d);
      n++;
    }
    return n;
  }

  Shipment setStatus(TenantId t, ShipmentId id, string status, const Caller caller) {
    auto to = parseDomainEnum!ShipmentStatus(status, "status");
    caller.require(statusChangeScope(to));
    auto e = get(t, id, caller);
    if (e.status == to)
      return e;
    requireTransition(e.status, to, "shipment", id.value);
    auto from = e.status;
    auto at = now;
    auto deliveries = repos.deliveries.findByReference(t, "shipmentId", id.value)
      .filter!(d => d.status != DeliveryStatus.cancelled).array;
    if (to == ShipmentStatus.shipped) {
      if (deliveries.length == 0)
        throw LgmException.ruleViolation("rule.shipmentNeedsDeliveries", id.value);
      auto unpacked = deliveries.count!(d => d.status != DeliveryStatus.packed && d.status != DeliveryStatus.shipped);
      if (unpacked > 0)
        throw LgmException.ruleViolation("rule.deliveriesNotPacked", id.value, unpacked.to!string);
    }
    long followUps;
    batch(() {
      final switch (to) {
      case ShipmentStatus.shipped:
        foreach (d; deliveries)
          if (d.status == DeliveryStatus.packed) {
            d.status = DeliveryStatus.shipped;
            stampUpdated(d, caller.user, at);
            repos.deliveries.save(d);
            followUps++;
          }
        e.actualDate = at;
        break;
      case ShipmentStatus.delivered:
        followUps = deliveries.count!(d => d.status == DeliveryStatus.shipped);
        deliverShipment(repos, t, e, caller.user, at);
        break;
      case ShipmentStatus.cancelled:
        followUps = releaseDeliveries(t, id, caller.user);
        break;
      case ShipmentStatus.created:
      case ShipmentStatus.inProgress:
        break;
      }
      e.status = to;
      stampUpdated(e, caller.user, at);
      repos.shipments.save(e);
    });
    emit("shipment." ~ cast(string) to, t, caller.user, id.value, Json([
        "from": Json(cast(string) from), "to": Json(cast(string) to), "deliveries": Json(followUps)
      ]));
    return e;
  }
}
