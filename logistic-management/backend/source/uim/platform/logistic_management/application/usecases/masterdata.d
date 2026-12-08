/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Master data (Configure): carriers with their transport modes and status,
/// and the locations of the logistics network.
///
/// Codes are unique per tenant. A carrier cannot be deleted while freight
/// orders use it; a location cannot be deleted while documents use it.
module uim.platform.logistic_management.application.usecases.masterdata;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

class ManageCarriersUseCase : ResourceInteractor!(Carrier, CarrierId, CarrierInput), IManageCarriers {
  this(LgmRepositories repos, IClock clock, IAuditTrail audit, ILgmUnitOfWork unitOfWork, LgmPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ILgmRepository!(Carrier, CarrierId) store() {
    return repos.carriers;
  }

  protected override string term() {
    return "carrier";
  }

  protected override string eventPrefix() {
    return "carrier";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override string[] immutableAttributes() {
    return ["status"];
  }

  protected override CarrierInput toInput(const Carrier e) {
    return CarrierInput(e.name, e.description, e.code, cast(string) e.status, e.transportModes.dup, e.contactEmail,
      e.contactPhone, e.street, e.postalCode, e.city, e.country, e.taxId);
  }

  protected override void fromInput(TenantId t, ref Carrier e, CarrierInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.code = i.code.strip.toUpper;
    if (creating)
      e.status = parseDomainEnumOr!CarrierStatus(i.status, CarrierStatus.active, "status");
    string[] modes;
    foreach (m; cleanList(i.transportModes)) {
      auto mode = cast(string) parseDomainEnum!TransportMode(m, "transportModes");
      if (!modes.canFind(mode))
        modes ~= mode;
    }
    e.transportModes = modes;
    e.contactEmail = i.contactEmail.strip;
    e.contactPhone = i.contactPhone.strip;
    e.street = i.street.strip;
    e.postalCode = i.postalCode.strip;
    e.city = i.city.strip;
    e.country = i.country.strip.toUpper;
    e.taxId = i.taxId.strip;
  }

  protected override void beforeSave(TenantId t, ref Carrier e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueCode(repos.carriers.findAll(t), e, "carrier");
    if (creating || !changed.canFind("transportModes"))
      return;
    // planned and running freight orders keep a mode the carrier offers
    foreach (f; repos.freightOrders.findByReference(t, "carrierId", e.id.value))
      if ((f.status == FreightOrderStatus.planned || f.status == FreightOrderStatus.inTransit) && !e.offers(f.transportMode))
        throw LgmException.ruleViolation("rule.carrierMode", e.id.value, cast(string) f.transportMode);
  }

  protected override Json beforeRemove(TenantId t, const Carrier e, const Caller caller) {
    auto used = repos.freightOrders.countByReference(t, "carrierId", e.id.value);
    if (used > 0)
      throw LgmException.ruleViolation("rule.carrierInUse", e.id.value, used.to!string);
    return Json.emptyObject;
  }

  Carrier setStatus(TenantId t, CarrierId id, string status, const Caller caller) {
    caller.require(configureScope);
    auto e = get(t, id, caller);
    auto to = parseDomainEnum!CarrierStatus(status, "status");
    if (e.status == to)
      return e;
    auto from = e.status;
    e.status = to;
    stampUpdated(e, caller.user, now);
    repos.carriers.save(e);
    emit("carrier." ~ (to == CarrierStatus.active ? "activated" : to == CarrierStatus.inactive ? "deactivated" : "suspended"),
      t, caller.user, id.value, Json(["from": Json(cast(string) from), "to": Json(cast(string) to)]));
    return e;
  }
}

class ManageLocationsUseCase : ResourceInteractor!(Location, LocationId, LocationInput), IManageLocations {
  this(LgmRepositories repos, IClock clock, IAuditTrail audit, ILgmUnitOfWork unitOfWork, LgmPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ILgmRepository!(Location, LocationId) store() {
    return repos.locations;
  }

  protected override string term() {
    return "location";
  }

  protected override string eventPrefix() {
    return "location";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override LocationInput toInput(const Location e) {
    return LocationInput(e.name, e.description, e.code, cast(string) e.locationType, cast(string) e.status, e.street,
      e.postalCode, e.city, e.country);
  }

  protected override void fromInput(TenantId t, ref Location e, LocationInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.code = i.code.strip.toUpper;
    e.locationType = parseDomainEnumOr!LocationType(i.locationType, LocationType.warehouse, "locationType");
    e.status = parseDomainEnumOr!LocationStatus(i.status, LocationStatus.active, "status");
    e.street = i.street.strip;
    e.postalCode = i.postalCode.strip;
    e.city = i.city.strip;
    e.country = i.country.strip.toUpper;
  }

  protected override void beforeSave(TenantId t, ref Location e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueCode(repos.locations.findAll(t), e, "location");
    // a location with warehouse orders stays a warehouse
    if (!creating && changed.canFind("locationType") && !e.isWarehouse
      && repos.warehouseOrders.countByReference(t, "locationId", e.id.value) > 0)
      throw LgmException.ruleViolation("rule.notWarehouse", e.id.value);
  }

  protected override Json beforeRemove(TenantId t, const Location e, const Caller caller) {
    auto id = e.id.value;
    auto used = repos.freightOrders.countByReference(t, "originLocationId", id)
      + repos.freightOrders.countByReference(t, "destinationLocationId", id)
      + repos.shipments.countByReference(t, "locationId", id) + repos.deliveries.countByReference(t, "locationId", id)
      + repos.warehouseOrders.countByReference(t, "locationId", id);
    if (used > 0)
      throw LgmException.ruleViolation("rule.locationInUse", id, used.to!string);
    return Json.emptyObject;
  }
}
