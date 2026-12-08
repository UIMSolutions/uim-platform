/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A location of the logistics network: a warehouse or distribution center
/// (which runs warehouse orders), a plant, hub, port, or a customer or
/// supplier site. Freight orders run from an origin to a destination
/// location; shipments, deliveries and warehouse orders belong to a location.
module uim.platform.logistic_management.domain.entities.location;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

struct Location {
  mixin TenantEntity!LocationId;

  string name;
  string description;
  string code; /// unique short code ("WH-WDF")
  LocationType locationType = LocationType.warehouse;
  LocationStatus status = LocationStatus.active;
  string street;
  string postalCode;
  string city;
  string country; /// ISO 3166 alpha-2

  bool isActive() const {
    return status == LocationStatus.active;
  }

  /// Warehouses and distribution centers run warehouse orders.
  bool isWarehouse() const {
    return locationType == LocationType.warehouse || locationType == LocationType.distributionCenter;
  }

  /// "Walldorf, DE"
  string place() const {
    return [city, country].filter!(s => s.length > 0).join(", ");
  }

  void validate() const {
    requireId(id.value, "locationId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 2000, "description");
    requireCode(code);
    requireMaxLength(street, 100, "street");
    requireMaxLength(postalCode, 16, "postalCode");
    requireMaxLength(city, 60, "city");
    requireOptionalCountry(country);
  }
}

///
unittest {
  Location l;
  l.id = LocationId("wdf");
  l.name = "Warehouse Walldorf";
  l.code = "WH-WDF";
  l.city = "Walldorf";
  l.country = "DE";
  l.validate();
  assert(l.isWarehouse && l.place == "Walldorf, DE");
  l.locationType = LocationType.customer;
  assert(!l.isWarehouse);
  l.code = "";
  assert(failsWith(LgmErrorKind.invalid, () { l.validate(); }));
}
