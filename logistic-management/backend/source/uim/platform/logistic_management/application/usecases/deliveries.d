/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Deliveries and their items (Plan; status changes Execute, cancelling
/// Plan).
///
/// Numbers come from the number range DL- unless given; item numbers count
/// in steps of ten per delivery. Items change while the delivery is new.
/// Picking needs items; a delivery with open warehouse orders cannot be
/// cancelled or deleted. Deleting a delivery deletes its items.
module uim.platform.logistic_management.application.usecases.deliveries;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

class ManageDeliveriesUseCase : ResourceInteractor!(Delivery, DeliveryId, DeliveryInput), IManageDeliveries {
  this(LgmRepositories repos, IClock clock, IAuditTrail audit, ILgmUnitOfWork unitOfWork, LgmPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ILgmRepository!(Delivery, DeliveryId) store() {
    return repos.deliveries;
  }

  protected override string term() {
    return "delivery";
  }

  protected override string eventPrefix() {
    return "delivery";
  }

  protected override string writeScope() {
    return planScope;
  }

  protected override string[] immutableAttributes() {
    return ["number"];
  }

  protected override DeliveryInput toInput(const Delivery e) {
    return DeliveryInput(e.number, e.description, cast(string) e.direction, e.shipmentId.value, e.locationId.value,
      e.partnerId, e.partnerName, e.deliveryAddress, validityText(e.plannedDate));
  }

  protected override void fromInput(TenantId t, ref Delivery e, DeliveryInput i, bool creating, const Caller caller) {
    if (creating)
      e.number = documentNumber(i.number, repos.deliveries.findAll(t), "DL-");
    e.description = i.description.strip;
    e.direction = parseDomainEnumOr!LogisticsDirection(i.direction, LogisticsDirection.outbound, "direction");
    if (i.shipmentId.strip.length) {
      auto s = shipmentOf(t, i.shipmentId);
      if (s.id != e.shipmentId && !s.isChangeable)
        throw LgmException.ruleViolation("rule.shipmentClosed", s.id.value, cast(string) s.status);
      e.shipmentId = s.id;
    } else
      e.shipmentId = ShipmentId.init;
    e.locationId = activeLocationOf(t, i.locationId, e.locationId).id;
    e.partnerId = i.partnerId.strip;
    e.partnerName = i.partnerName.strip;
    e.deliveryAddress = i.deliveryAddress.strip;
    e.plannedDate = validityTime(i.plannedDate, "plannedDate");
  }

  protected override void beforeSave(TenantId t, ref Delivery e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueNumber(repos.deliveries.findAll(t), e, "delivery");
    if (!creating)
      requireChangeable(e.isChangeable, e.status, "delivery", e.id.value);
  }

  protected override Json beforeRemove(TenantId t, const Delivery e, const Caller caller) {
    requireDeletable(e.status, DeliveryStatus.created, DeliveryStatus.cancelled, "delivery", e.id.value);
    auto orders = repos.warehouseOrders.countByReference(t, "deliveryId", e.id.value);
    if (orders > 0)
      throw LgmException.ruleViolation("rule.deliveryInUse", e.id.value, orders.to!string);
    auto items = repos.deliveryItems.removeByReference(t, "deliveryId", e.id.value);
    return Json(["items": Json(items)]);
  }

  Delivery setStatus(TenantId t, DeliveryId id, string status, const Caller caller) {
    auto to = parseDomainEnum!DeliveryStatus(status, "status");
    caller.require(statusChangeScope(to));
    auto e = get(t, id, caller);
    if (e.status == to)
      return e;
    requireTransition(e.status, to, "delivery", id.value);
    if (to == DeliveryStatus.picking && repos.deliveryItems.countByReference(t, "deliveryId", id.value) == 0)
      throw LgmException.ruleViolation("rule.deliveryNeedsItems", id.value);
    if (to == DeliveryStatus.cancelled) {
      auto open = repos.warehouseOrders.findByReference(t, "deliveryId", id.value).count!(o => o.isOpen);
      if (open > 0)
        throw LgmException.ruleViolation("rule.deliveryInUse", id.value, open.to!string);
    }
    auto from = e.status;
    auto at = now;
    e.status = to;
    if (to == DeliveryStatus.delivered)
      e.actualDate = at;
    stampUpdated(e, caller.user, at);
    repos.deliveries.save(e);
    emit("delivery." ~ cast(string) to, t, caller.user, id.value, Json([
        "from": Json(cast(string) from), "to": Json(cast(string) to)
      ]));
    return e;
  }
}

class ManageDeliveryItemsUseCase : ResourceInteractor!(DeliveryItem, DeliveryItemId, DeliveryItemInput),
IManageDeliveryItems {
  this(LgmRepositories repos, IClock clock, IAuditTrail audit, ILgmUnitOfWork unitOfWork, LgmPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ILgmRepository!(DeliveryItem, DeliveryItemId) store() {
    return repos.deliveryItems;
  }

  protected override string term() {
    return "deliveryItem";
  }

  protected override string eventPrefix() {
    return "deliveryItem";
  }

  protected override string writeScope() {
    return planScope;
  }

  protected override string[] immutableAttributes() {
    return ["deliveryId"];
  }

  protected override DeliveryItemInput toInput(const DeliveryItem e) {
    return DeliveryItemInput(e.deliveryId.value, e.itemNumber, e.productId, e.productDescription, e.quantity, e.unit,
      e.weightKg, e.volumeM3);
  }

  protected override void fromInput(TenantId t, ref DeliveryItem e, DeliveryItemInput i, bool creating,
    const Caller caller) {
    auto d = deliveryOf(t, i.deliveryId);
    requireNewDelivery(d);
    e.deliveryId = d.id;
    auto number = i.itemNumber.strip;
    if (number.length == 0)
      number = nextItemNumber(repos.deliveryItems.findByReference(t, "deliveryId", d.id.value).map!(x => x.itemNumber)
          .array);
    e.itemNumber = number;
    e.productId = i.productId.strip;
    e.productDescription = i.productDescription.strip;
    e.quantity = i.quantity;
    e.unit = i.unit.strip.length ? i.unit.strip.toUpper : defaultUnit;
    e.weightKg = i.weightKg;
    e.volumeM3 = i.volumeM3;
  }

  protected override void beforeSave(TenantId t, ref DeliveryItem e, bool creating, const string[] changed,
    const Caller caller) {
    foreach (o; repos.deliveryItems.findByReference(t, "deliveryId", e.deliveryId.value))
      if (o.id != e.id && o.itemNumber == e.itemNumber)
        throw LgmException.conflict("rule.numberExists", "@term.deliveryItem", e.itemNumber);
  }

  protected override Json beforeRemove(TenantId t, const DeliveryItem e, const Caller caller) {
    requireNewDelivery(repos.deliveries.findById(t, e.deliveryId));
    return Json(["delivery": Json(e.deliveryId.value)]);
  }

  /// Items change only while the delivery is new (a removed delivery has no items left).
  protected void requireNewDelivery(const Delivery d) {
    if (!d.isNull && d.status != DeliveryStatus.created)
      throw LgmException.ruleViolation("rule.deliveryLocked", d.id.value, cast(string) d.status);
  }
}
